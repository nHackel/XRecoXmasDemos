# Desktop integration: files, keyboard shortcuts, menus and clipboard. In a native window
# (`ctx.native`) files go through the system's dialogs and are read and written by Julia; in a
# browser they go through upload and download, so the same app code works in both.

# --- native dialogs ----------------------------------------------------------------------

applescript_str(s) = "\"" * replace(string(s), "\\" => "\\\\", "\"" => "\\\"") * "\""
powershell_str(s) = "'" * replace(string(s), "'" => "''") * "'"

"""Run a dialog command; `nothing` when the user cancels or no dialog tool is available."""
function dialog_output(cmd::Cmd)
    out = IOBuffer()
    success(pipeline(cmd; stdout = out, stderr = devnull)) || return nothing
    lines = filter(!isempty, strip.(split(String(take!(out)), '\n')))
    return isempty(lines) ? nothing : String.(lines)
end

function zenity_or_kdialog(zenity_args, kdialog_args)
    Sys.which("zenity") !== nothing && return dialog_output(`zenity $zenity_args`)
    Sys.which("kdialog") !== nothing && return dialog_output(`kdialog $kdialog_args`)
    @warn "no file dialog available: install zenity or kdialog"
    return nothing
end

function mac_open_script(title, types, multiple)
    typ = types === nothing ? "" : " of type {" * join(applescript_str.(types), ", ") * "}"
    mul = multiple ? " with multiple selections allowed" : ""
    return """
        activate
        set fs to choose file with prompt $(applescript_str(title))$typ$mul
        if class of fs is not list then set fs to {fs}
        set out to ""
        repeat with f in fs
            set out to out & POSIX path of f & linefeed
        end repeat
        return out"""
end

mac_folder_script(title) = "activate\nPOSIX path of (choose folder with prompt $(applescript_str(title)))"
mac_save_script(title, name) =
    "activate\nPOSIX path of (choose file name with prompt $(applescript_str(title)) default name $(applescript_str(name)))"

"""
    pick_files(; title = "Open", types = nothing, multiple = true) -> Vector{String} or nothing

System dialog to choose files; `types` is a list of extensions such as `["csv", "txt"]`.
Blocks until the dialog is closed, so call it from a task (`detached`), not from a handler
that the browser waits for.
"""
function pick_files(; title = "Open", types = nothing, multiple = true)
    if Sys.isapple()
        return dialog_output(`osascript -e $(mac_open_script(title, types, multiple))`)
    elseif Sys.iswindows()
        filt = types === nothing ? "All files|*.*" : join(("$t|*.$t" for t in types), "|")
        ps = """Add-Type -AssemblyName System.Windows.Forms
            \$d = New-Object System.Windows.Forms.OpenFileDialog
            \$d.Title = $(powershell_str(title)); \$d.Filter = $(powershell_str(filt)); \$d.Multiselect = \$$(multiple)
            if (\$d.ShowDialog() -eq 'OK') { \$d.FileNames -join "`n" }"""
        return dialog_output(`powershell -NoProfile -STA -Command $ps`)
    else
        filt = types === nothing ? String[] : ["--file-filter=" * join(("*.$t" for t in types), " ")]
        return zenity_or_kdialog(["--file-selection", "--title=$title", (multiple ? ["--multiple", "--separator=\n"] : [])..., filt...],
                                 ["--getopenfilename", ".", types === nothing ? "" : join(("*.$t" for t in types), " "),
                                  (multiple ? ["--multiple", "--separate-output"] : [])...])
    end
end

"""Like `pick_files` for a single file; returns the path or `nothing`."""
function pick_file(; title = "Open", types = nothing)
    r = pick_files(; title, types, multiple = false)
    return r === nothing ? nothing : first(r)
end

"""System dialog to choose a folder; returns the path or `nothing`."""
function pick_folder(; title = "Choose folder")
    r = if Sys.isapple()
        dialog_output(`osascript -e $(mac_folder_script(title))`)
    elseif Sys.iswindows()
        ps = """Add-Type -AssemblyName System.Windows.Forms
            \$d = New-Object System.Windows.Forms.FolderBrowserDialog; \$d.Description = $(powershell_str(title))
            if (\$d.ShowDialog() -eq 'OK') { \$d.SelectedPath }"""
        dialog_output(`powershell -NoProfile -STA -Command $ps`)
    else
        zenity_or_kdialog(["--file-selection", "--directory", "--title=$title"], ["--getexistingdirectory", "."])
    end
    return r === nothing ? nothing : first(r)
end

"""System dialog for a file name to save to; returns the path or `nothing`."""
function pick_save_path(; title = "Save", name = "untitled")
    r = if Sys.isapple()
        dialog_output(`osascript -e $(mac_save_script(title, name))`)
    elseif Sys.iswindows()
        ps = """Add-Type -AssemblyName System.Windows.Forms
            \$d = New-Object System.Windows.Forms.SaveFileDialog; \$d.Title = $(powershell_str(title)); \$d.FileName = $(powershell_str(name))
            if (\$d.ShowDialog() -eq 'OK') { \$d.FileName }"""
        dialog_output(`powershell -NoProfile -STA -Command $ps`)
    else
        zenity_or_kdialog(["--file-selection", "--save", "--confirm-overwrite", "--title=$title", "--filename=$name"],
                          ["--getsavefilename", name])
    end
    return r === nothing ? nothing : first(r)
end

# --- files: one API for window and browser -------------------------------------------------

"""A file chosen by the user: name, contents and, in a native window, its path."""
struct FileData
    name::String
    bytes::Vector{UInt8}
    path::Union{Nothing, String}
end

Base.show(io::IO, f::FileData) = print(io, "FileData(\"", f.name, "\", ", length(f.bytes), " bytes)")

"""
    openbutton(session, ctx, label, on_file; types = nothing, multiple = false, kw...)

Button that lets the user choose files and calls `on_file(::FileData)` for each. In a native
window this is the system dialog (and `FileData.path` is set), in a browser the upload
picker. Further keywords (`class`, `ic`, `disabled`) as for `button`.
"""
function openbutton(session, ctx::ViewContext, label, on_file; types = nothing, multiple = false,
                    class = "at-btn", ic = :upload, disabled = false)
    if ctx.native
        clicked = Observable(false)
        on(detached() do _
            paths = pick_files(; types, multiple)
            paths === nothing && return
            foreach(p -> on_file(FileData(basename(p), read(p), p)), paths)
        end, clicked)
        return button(label, clicked; class, ic, disabled)
    end
    received = Observable{Any}(nothing)
    on(logerrors(r -> r === nothing || on_file(FileData(String(r[1]), base64decode(r[2]), nothing))), received)
    accept = types === nothing ? "" : join(("." * t for t in types), ",")
    attrs = multiple ? (; multiple = true) : (;)
    input = DOM.input(; type = "file", accept, attrs..., style = "display: none",
                      onchange = js"""event => {
                          const input = event.target;
                          for (const f of input.files) {
                              const reader = new FileReader();
                              reader.onload = () => $(received).notify([f.name, reader.result.split(',')[1] || '']);
                              reader.readAsDataURL(f);
                          }
                          setTimeout(() => { input.value = ''; }, 0); }""")
    return disable(DOM.label(ic === nothing ? DOM.span() : icon(ic), label, input; class), disabled)
end

"""
    send_download(session, data, filename; mime = "application/octet-stream")

Hand `data` (bytes or a string) to the browser as a download.
"""
function send_download(session, data, filename; mime = "application/octet-stream")
    bytes = data isa AbstractString ? Vector{UInt8}(codeunits(data)) : Vector{UInt8}(data)
    evaljs(session, js"""(() => {
        const url = URL.createObjectURL(new Blob([$(bytes)], { type: $(mime) }));
        const a = document.createElement('a'); a.href = url; a.download = $(filename);
        document.body.appendChild(a); a.click(); a.remove();
        setTimeout(() => URL.revokeObjectURL(url), 10000); })()""")
    return nothing
end

"""
    savebutton(session, ctx, label, content; kw...)

Button that saves what `content()` returns as `(filename, data)`, with `data` bytes or a
string: through the system's save dialog in a native window, as a download in a browser.
`on_saved(path)` is called after writing in a native window.
"""
function savebutton(session, ctx::ViewContext, label, content; on_saved = p -> nothing,
                    class = "at-btn", ic = :file, disabled = false)
    clicked = Observable(false)
    on(detached() do _
        name, data = content()
        if ctx.native
            path = pick_save_path(; name)
            path === nothing && return
            write(path, data)
            on_saved(path)
        else
            send_download(session, data, name)
        end
    end, clicked)
    return button(label, clicked; class, ic, disabled)
end

# --- clipboard ---------------------------------------------------------------------------

"""Copy `text` to the clipboard (Julia's own clipboard in a native window, the browser's otherwise)."""
function copy_to_clipboard(session, ctx::ViewContext, text)
    if ctx.native
        clipboard(string(text))
    else
        evaljs(session, js"navigator.clipboard && navigator.clipboard.writeText($(string(text)))")
    end
    return nothing
end

# --- keyboard shortcuts ------------------------------------------------------------------

const MAC_KEYS = Dict("Mod" => "⌘", "Meta" => "⌘", "Ctrl" => "⌃", "Alt" => "⌥", "Shift" => "⇧")

"""
Display form of a shortcut such as `"Mod+S"`: `⌘S` on macOS, `Ctrl+S` elsewhere. Uses the
platform of the Julia process, which is the user's in a native window.
"""
function shortcut_label(combo::AbstractString)
    parts = split(combo, '+')
    key = length(last(parts)) == 1 ? uppercase(last(parts)) : last(parts)
    if Sys.isapple()
        return join(get(MAC_KEYS, p, p) for p in parts[1:end-1]) * key
    else
        return join([replace.(parts[1:end-1], "Mod" => "Ctrl"); key], "+")
    end
end

"""
    keymap(session, "Mod+S" => target, "Escape" => target, …)

Keyboard shortcuts while the returned (invisible) element is part of the page; put it into
the view that owns the shortcuts. `target` is an `Observable` (notified with `true`) or a
function. Modifiers: `Mod` (⌘ on macOS, Ctrl elsewhere), `Ctrl`, `Alt`, `Shift`, `Meta`.
Plain keys without modifier are ignored while the user types in a text field.
"""
function keymap(session, bindings::Pair...)
    id = "at-keymap-" * string(rand(UInt32); base = 16)
    combos = String[]
    fired = Observable(0)
    targets = Any[]
    for (combo, target) in bindings
        push!(combos, combo)
        push!(targets, target)
    end
    on(logerrors(i -> (t = targets[i]; t isa Observable ? t[] = true : t())), fired)
    script = js"""(() => {
        const id = $(id), combos = $(combos);
        const mac = /Mac|iPhone|iPad/.test(navigator.platform);
        const parsed = combos.map(c => { const p = c.split('+'); const key = p.pop().toLowerCase();
            const m = new Set(p.map(x => x === 'Mod' ? (mac ? 'Meta' : 'Ctrl') : x)); return { key, m }; });
        let seen = false;
        const handler = e => {
            if (!document.getElementById(id)) { if (seen) document.removeEventListener('keydown', handler); return; }
            seen = true;
            if (document.getElementById(id).closest('.at-page-hidden')) return;
            const typing = ['INPUT', 'TEXTAREA', 'SELECT'].includes(e.target.tagName) || e.target.isContentEditable;
            for (let i = 0; i < parsed.length; i++) {
                const { key, m } = parsed[i];
                if (e.key.toLowerCase() !== key) continue;
                if (m.has('Ctrl') !== e.ctrlKey || m.has('Meta') !== e.metaKey ||
                    m.has('Alt') !== e.altKey || m.has('Shift') !== e.shiftKey) continue;
                if (typing && m.size === 0) return;
                e.preventDefault(); $(fired).notify(i + 1); return;
            }
        };
        document.addEventListener('keydown', handler);
    })()"""
    # Registered with the rendering session, so the handler goes when the page is left.
    return OnRender() do s
        evaljs(s, script)
        DOM.span(; id, style = "display: none")
    end
end

# --- menus -------------------------------------------------------------------------------

"""Buttons for menu items (see `menu`), shared by drop-down and context menus."""
function menu_entries(items)
    return map(items) do it
        it === :sep && return DOM.div(; class = "at-menu-sep")
        text, spec = it
        target, combo = spec isa Tuple ? spec : (spec, nothing)
        obs = target isa Observable ? target : (o = Observable(false); on(logerrors(_ -> target()), o); o)
        DOM.button(DOM.span(text), combo === nothing ? DOM.span() : DOM.span(shortcut_label(combo); class = "at-kbd");
                   class = "at-menu-item",
                   onclick = js"""event => { event.stopPropagation(); $(obs).notify(true);
                       const ctx = event.currentTarget.closest('.at-ctx'); if (ctx) ctx.classList.remove('open');
                       document.activeElement && document.activeElement.blur(); }""")
    end
end

"""
    menu(label, items; ic = nothing)

Drop-down menu. `items` holds `"Label" => target`, `"Label" => (target, "Mod+S")` to show a
shortcut (register it separately with `keymap`), or `:sep` for a separator; `target` is an
`Observable` or a function.
"""
function menu(label, items; ic = nothing)
    entries = menu_entries(items)
    return DOM.div(DOM.button(ic === nothing ? DOM.span() : icon(ic), DOM.span(label), DOM.span("▾"; class = "at-caret");
                              class = "at-menu-btn"),
                   DOM.div(entries...; class = "at-menu-list");
                   class = "at-menu", tabindex = "-1")
end
