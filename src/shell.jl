# App shell: sidebar navigation with grouped pages, header, status bar, theme switcher, one
# route per page, and a native window through Electron.

"""
    AtelierPage(id, group, title, lede, icon, build)

One view of a `AtelierApp`. `build(session, ctx::ViewContext)` returns its DOM. It runs when
the page is first shown; the page then stays in place while other pages are shown, with its
figures, scroll state and inputs. It runs again after a theme change, and when the page was
dropped to stay within `keep_pages`.
"""
struct AtelierPage
    id::String
    group::String
    title::String
    lede::String
    icon::Symbol
    build::Function
end

"""
State handed to a page. `store`, `goto`, `theme` and `layout` are shared by all pages of a window;
`cleanup` and `active` belong to the page.

- `store`: state that survives rebuilding a page (logs, selections, wizard progress)
- `cleanup`: callbacks run when the page is dropped (theme change, `keep_pages`, window closed)
- `active`: true while the page is the one shown
- `goto`: id of the page to show; pages may set it to hand over to another page
- `theme`: active theme; read it while building (`palette(ctx)`, `makie_theme(ctx.theme[])`)
- `native`: true in a native window (`run_window`), false in a browser; decides between system
  dialogs and upload/download
- `layout`: the frame the page is shown in (`:sidebar`, `:topnav`, `:menubar`, `:single`)
"""
struct ViewContext
    store::Dict{Symbol, Any}
    cleanup::Vector{Function}
    goto::Observable{String}
    theme::Observable{AtelierTheme}
    native::Bool
    layout::Symbol
    active::Observable{Bool}
end

"""Color tokens of the active theme."""
palette(ctx::ViewContext) = ctx.theme[].palette

# --- listeners of a page ------------------------------------------------------------------
#
# Observables in `ctx.store` (and `ctx.theme`, `ctx.goto`) outlive the page. Every `on` or `map`
# a page builds on them adds a listener whose closure holds on to that page: its DOM, its
# figures, its data. Without removal each visit leaves a copy behind. The listeners a build
# adds to these observables are therefore removed again when the page is left.

"""Observables reachable from `x` (fields, elements, values), at most `depth` levels deep."""
function reachable_observables!(acc::IdDict{Observable, Nothing}, x, depth = 4)
    depth < 0 && return acc
    if x isa Observable
        haskey(acc, x) && return acc
        acc[x] = nothing
        reachable_observables!(acc, x[], depth - 1)
    elseif x isa AbstractDict
        foreach(v -> reachable_observables!(acc, v, depth - 1), values(x))
    elseif x isa Union{AbstractArray, Tuple, NamedTuple}
        eltype(x) <: Union{Number, AbstractString, Symbol, Char} && return acc
        foreach(v -> reachable_observables!(acc, v, depth - 1), x)
    elseif isstructtype(typeof(x)) && !(x isa Union{Module, Function, Type, AbstractString, Number, Symbol})
        for f in fieldnames(typeof(x))
            isdefined(x, f) && reachable_observables!(acc, getfield(x, f), depth - 1)
        end
    end
    return acc
end

listener_set(o::Observable) = IdDict{Any, Nothing}(f => nothing for (_, f) in Observables.listeners(o))

"""Build page `p` and register the removal of the listeners it adds to long-lived observables."""
function build_tracked(p::AtelierPage, session, ctx::ViewContext)
    lasting() = reachable_observables!(IdDict{Observable, Nothing}(), (ctx.store, ctx.theme, ctx.goto))
    before = IdDict{Observable, IdDict{Any, Nothing}}(o => listener_set(o) for o in keys(lasting()))
    dom = p.build(session, ctx)
    now = lasting()                        # includes observables the build put into the store
    added = Pair{Observable, Any}[]
    for o in keys(now)
        known = get(before, o, nothing)
        for (_, f) in Observables.listeners(o)
            known !== nothing && haskey(known, f) && continue
            # `map` links between stored observables are part of the store, not of the page.
            f isa Observables.MapCallback && haskey(now, f.result) && continue
            push!(added, o => f)
        end
    end
    push!(ctx.cleanup, () -> foreach(((o, f),) -> Observables.off(o, f), added))
    return dom
end

"""Flag that turns false when the page is dropped; background work of the page polls it."""
function live_flag(ctx::ViewContext)
    alive = Ref(true)
    push!(ctx.cleanup, () -> alive[] = false)
    return alive
end

generating_output() = ccall(:jl_generating_output, Cint, ()) == 1

"""Run `f()` every `dt` seconds while the page is shown; it pauses while another page is shown."""
function live_loop(f, session, ctx::ViewContext, dt)
    alive = live_flag(ctx)
    if generating_output()                       # no background tasks while precompiling
        WORKLOAD_LOOPS[] === nothing || push!(WORKLOAD_LOOPS[], f)
        return alive
    end
    @async begin
        Bonito.wait_for_ready(session; timeout = 60) == :success || return
        while alive[] && isopen(session)
            try
                ctx.active[] && f()
            catch e
                @error "live update failed" exception = (e, catch_backtrace())
                break
            end
            sleep(dt)
        end
    end
    return alive
end

"""
    AtelierApp(pages; title, subtitle = "", layout = :sidebar, themes = [theme_neutral()],
               dark_mode = true, css = "", status = "", version = "", header = nothing,
               menus = nothing, toolbar = nothing, density = :regular, unified_toolbar = false)

- `layout`: the frame around the pages (see `LAYOUTS`):
  - `:activitybar`: a narrow column of page icons on the left and a slim title bar, as in VS Code
    or Teams; leaves the most room for the content
  - `:sidebar`: navigation column on the left, as in instrument software with many views; a button
    at its foot collapses it to the page icons
  - `:topnav`: navigation bar at the top, as on a web site
  - `:menubar`: menu bar, toolbar and page tabs, as in a classic desktop program
  - `:single`: one page without navigation, for tools and dashboards
- `themes`: the first one is active at start; with more than one, the header shows a switcher
- `dark_mode`: show a light/dark toggle; the dark variants are derived with `dark(theme)`
- `css`: additional page CSS of the app, may use the theme variables (`var(--primary)` …)
- `status`: text in the sidebar foot, e.g. the connected device
- `header`: optional `(session, ctx) -> DOM` shown in the header, e.g. a `keymap` with
  app-wide shortcuts
- `menus`: optional `(session, ctx) -> [menu(…), …]`; the menu bar of `:menubar`, placed in the
  header in the other layouts
- `toolbar`: optional `(session, ctx) -> DOM`; a toolbar row below the menu bar in `:menubar`,
  above the page in the other layouts
- `unified_toolbar`: in `:activitybar`, one row at the top instead of title bar and toolbar: the page
  name (its description as tooltip), then the toolbar; theme and light/dark move to the status bar
- `layout_switch`: show buttons that reload the app in another layout (`?layout=…` in the URL);
  meant for demos, page state is lost on the switch
- `log`: a [`LogBuffer`](@ref) (filled by [`capture_logs!`](@ref)); the status bar then shows the
  warning and error counts, and a click opens the messages
- `keep_pages`: how many visited pages stay in place; the one shown longest ago is dropped
  beyond that. Each WebGL figure holds a browser context, and browsers allow about 16.
- `density`: `:regular`, or `:compact` for dense instruments: narrow page margins, panels with a
  one-line head, smaller controls and tables. Views that fill the window subtract
  `var(--content-pad)`, the vertical padding of the page content, in either density.
"""
struct AtelierApp
    pages::Vector{AtelierPage}
    title::String
    subtitle::String
    themes::Vector{AtelierTheme}
    dark_mode::Bool
    css::String
    status::String
    version::String
    header::Union{Nothing, Function}
    layout::Symbol
    menus::Union{Nothing, Function}
    toolbar::Union{Nothing, Function}
    layout_switch::Bool
    keep_pages::Int
    log::Union{Nothing, LogBuffer}
    density::Symbol
    unified_toolbar::Bool
end

"""Frames an `AtelierApp` can be shown in; see its `layout` keyword."""
const LAYOUTS = (:activitybar, :sidebar, :topnav, :menubar, :single)

"""Spacings an `AtelierApp` can use; see its `density` keyword."""
const DENSITIES = (:regular, :compact)

function AtelierApp(pages; title, subtitle = "", layout = :sidebar, themes = [theme_neutral()],
                    dark_mode = true, css = "", status = "", version = "", header = nothing,
                    menus = nothing, toolbar = nothing, layout_switch = false, keep_pages = 6, log = nothing,
                    density = :regular, unified_toolbar = false)
    layout in LAYOUTS || throw(ArgumentError("layout must be one of $(join(LAYOUTS, ", ")), got :$layout"))
    density in DENSITIES || throw(ArgumentError("density must be one of $(join(DENSITIES, ", ")), got :$density"))
    pages = pages isa AtelierPage ? [pages] : collect(AtelierPage, pages)
    return AtelierApp(pages, title, subtitle, collect(AtelierTheme, themes), dark_mode, css, status, version,
                      header, layout, menus, toolbar, layout_switch, max(1, keep_pages), log, density, unified_toolbar)
end

"""Same app in another layout, e.g. `with_layout(app, :menubar)`."""
with_layout(app::AtelierApp, layout::Symbol) =
    AtelierApp(app.pages; app.title, app.subtitle, layout, app.themes, app.dark_mode, app.css,
               app.status, app.version, app.header, app.menus, app.toolbar, app.layout_switch, app.keep_pages, app.log,
               app.density, app.unified_toolbar)

page(app::AtelierApp, id) = app.pages[something(findfirst(p -> p.id == id, app.pages), 1)]

function nav_item(p::AtelierPage, current::Observable{String})
    return DOM.div(icon(p.icon), DOM.span(p.title); title = p.title,
        class = map(c -> c == p.id ? "at-nav-item active" : "at-nav-item", current),
        onclick = js"event => $(current).notify($(p.id))")
end

logo_view(app::AtelierApp, theme) = map(theme) do t
    uri = logo_uri(t)
    uri === nothing ? DOM.div(icon(:wave), DOM.span(app.title); class = "at-wordmark") :
                      DOM.img(; src = uri, alt = t.label, class = "at-logo")
end

function sidebar(app::AtelierApp, current, theme, collapsed::Observable{Bool})
    groups = unique(p.group for p in app.pages)
    nav = [DOM.div(DOM.div(g; class = "at-nav-section"),
                   (nav_item(p, current) for p in app.pages if p.group == g)...) for g in groups]
    return DOM.div(
        DOM.div(logo_view(app, theme); class = "at-logo-box"),
        DOM.div(DOM.div(app.title; class = "at-brand-title"),
                DOM.div(app.subtitle; class = "at-brand-sub"); class = "at-brand"),
        nav...,
        DOM.div(; class = "spacer"),
        isempty(app.status) ? DOM.span() : DOM.div(DOM.span(; class = "at-status-dot"), app.status; class = "at-device"),
        DOM.button(icon(:back); class = "at-collapse",
                   title = map(c -> c ? "Expand sidebar" : "Collapse sidebar", collapsed),
                   onclick = js"event => $(collapsed).notify(!$(collapsed).value)");
        class = "at-sidebar")
end

"""The `Bonito.App` of a `AtelierApp`, starting on page `start`."""
function app_view(app::AtelierApp, start = first(app.pages).id; native = false)
    return App(title = app.title) do session, request
        layout = requested_layout(app, request)
        theme_id = Observable(first(app.themes).id)
        darkmode = Observable(false)
        variants = Dict((t.id, d) => d ? dark(t) : t for t in app.themes for d in (false, true))
        theme = map((id, d) -> variants[(id, d)], theme_id, darkmode)
        # Context of the shell parts (header, menus, toolbar); pages get their own, see `pages_view`.
        ctx = ViewContext(Dict{Symbol, Any}(), Function[], Observable(page(app, start).id), theme, native,
                          layout, Observable(true))
        current = ctx.goto
        content = pages_view(app, session, ctx)
        on(session.on_close) do _
            foreach(f -> f(), ctx.cleanup)
        end
        # Escape closes the topmost open modal, wherever the focus is.
        evaljs(session, js"""document.addEventListener('keydown', e => {
            if (e.key !== 'Escape') return;
            const open = [...document.querySelectorAll('.at-backdrop.open')].filter(m => !m.closest('.at-page-hidden'));
            if (open.length) { e.preventDefault(); open[open.length - 1].querySelector('.at-x').click(); } })""")
        # Inline variables on <html> override the :root defaults of the first theme.
        onjs(session, map(t -> [[k, v] for (k, v) in css_vars(t)], theme),
             js"vars => { const s = document.documentElement.style; for (const [k, v] of vars) s.setProperty(k, v); }")

        pg = map(id -> page(app, id), current)
        toggle = !app.dark_mode ? DOM.span() :
            DOM.button(map(d -> d ? icon(:sun) : icon(:moon), darkmode); class = "at-mode-toggle",
                       title = "Light / dark", onclick = js"event => $(darkmode).notify(!$(darkmode).value)")
        # The bar layouts have little room, and with the layout switch the header gets crowded:
        # theme and layout become drop-downs then.
        compact = layout in (:topnav, :menubar, :activitybar) || app.layout_switch
        themes_el = length(app.themes) < 2 ? DOM.span() :
            compact ? select(session, theme_id, [t.id => t.label for t in app.themes]; class = "at-input compact-select themes") :
                      DOM.span(DOM.span("Theme"), segmented(theme_id, [t.id => t.label for t in app.themes]);
                               class = "at-theme-switch themes")
        switcher = DOM.div(themes_el, layout_buttons(app, layout, compact), toggle; class = "at-row at-switcher")
        parts = (
            content,
            switcher,
            extra = app.header === nothing ? DOM.span() : app.header(session, ctx),
            menus = app.menus === nothing ? Any[] : collect(Any, app.menus(session, ctx)),
            toolbar = app.toolbar === nothing ? nothing : app.toolbar(session, ctx),     # may return nothing
            titles = DOM.div(DOM.div(map(p -> p.group, pg), DOM.span("/"), map(p -> p.title, pg); class = "at-crumbs"),
                             DOM.h1(map(p -> p.title, pg)),
                             DOM.p(map(p -> p.lede, pg); class = "at-lede"); class = "titles"),
            # In the sidebar layout the status sits in the sidebar foot; the other layouts show it here.
            statusbar = DOM.div(layout == :sidebar || isempty(app.status) ? DOM.span("Backend: Julia $(Base.VERSION)") :
                                    DOM.span(DOM.span(; class = "at-status-dot"), app.status),
                                DOM.span(map(p -> p.title, pg)),
                                DOM.span(app.version; class = "right"),
                                unified(app) ? switcher : DOM.span(),
                                app.log === nothing ? DOM.span() : log_badge(session, ctx, app.log); class = "at-statusbar"),
            current, theme, pg)
        css = join((font_face_css(t) for t in app.themes), "\n") * "\n" *
              css_root(first(app.themes)) * "\n" * KIT_CSS * "\n" * app.css
        return DOM.div(DOM.style(css), frame(Val(layout), app, parts); class = app.density == :compact ? "at-compact" : "")
    end
end

"""
All pages of a window, each in its own slot. A page is built when it is first shown and then
hidden instead of removed, so its figures and inputs stay as they are. Only the `keep_pages`
pages shown most recently are kept, and a theme change rebuilds a page when it is shown next.
"""
function pages_view(app::AtelierApp, session, shell::ViewContext)
    current, theme = shell.goto, shell.theme
    slots = Dict(p.id => Observable{Any}(DOM.span()) for p in app.pages)
    mounted = Dict{String, ViewContext}()
    built_with = Dict{String, AtelierTheme}()
    recent = String[]                                  # shown longest ago first

    # `clear = false` when new content replaces the slot right away: two replacements of a slot
    # in quick succession can leave it empty in the browser.
    function drop!(id; clear = true)
        pctx = pop!(mounted, id)
        foreach(f -> f(), pctx.cleanup)
        empty!(pctx.cleanup)
        filter!(!=(id), recent)
        clear && (slots[id][] = DOM.span())
    end
    function show!(id)
        t = theme[]
        haskey(mounted, id) && built_with[id] !== t && drop!(id; clear = false)
        if !haskey(mounted, id)
            pctx = ViewContext(shell.store, Function[], current, theme, shell.native, shell.layout, Observable(true))
            mounted[id] = pctx
            built_with[id] = t
            slots[id][] = try
                build_tracked(page(app, id), session, pctx)
            catch e
                @error "building page $id failed" exception = (e, catch_backtrace())
                DOM.div(DOM.div("This view failed to load: $(sprint(showerror, e))"; class = "at-callout warn"))
            end
        end
        for (k, c) in mounted
            c.active[] == (k == id) || (c.active[] = k == id)
        end
        filter!(!=(id), recent)
        push!(recent, id)
        while length(recent) > app.keep_pages
            drop!(first(recent))
        end
    end
    show!(current[])
    onany((id, _) -> show!(id), current, theme)
    on(session.on_close) do _
        foreach(drop!, collect(keys(mounted)))
    end

    pages = (DOM.div(slots[p.id]; class = map(c -> c == p.id ? "at-page" : "at-page at-page-hidden", current))
             for p in app.pages)
    el = DOM.div(pages...; class = "at-content")
    # A newly shown page starts at the top; the scroll container is shared by all pages.
    onjs(session, current, js"_ => { const m = $(el).closest('.at-main'); if (m) m.scrollTop = 0; }")
    return el
end

"""Layout from `?layout=…` when the app allows switching, otherwise the app's own."""
function requested_layout(app::AtelierApp, request)
    app.layout_switch && request !== nothing || return app.layout
    q = try
        Bonito.HTTP.URIs.queryparams(Bonito.HTTP.URI(request.target))
    catch
        Dict{String, String}()
    end
    l = Symbol(get(q, "layout", string(app.layout)))
    return l in LAYOUTS ? l : app.layout
end

function layout_buttons(app::AtelierApp, layout, compact = false)
    app.layout_switch || return DOM.span()
    go = js"l => { const u = new URL(location.href); u.searchParams.set('layout', l); location.href = u.href; }"
    if compact
        opts = (DOM.option("Layout: $l"; value = string(l), selected = l == layout) for l in LAYOUTS)
        return DOM.select(opts...; class = "at-input compact-select layouts", onchange = js"event => ($(go))(event.target.value)")
    end
    btns = (DOM.button(string(l); class = l == layout ? "active" : "", onclick = js"event => ($(go))($(string(l)))")
            for l in LAYOUTS)
    return DOM.span(DOM.span("Layout"), DOM.div(btns...; class = "at-seg"); class = "at-theme-switch layouts")
end

menus_row(parts) = isempty(parts.menus) ? DOM.span() : DOM.div(parts.menus...; class = "at-menus")
# Title bar and toolbar in one row, theme and light/dark in the status bar (`:activitybar` only).
unified(app::AtelierApp) = app.unified_toolbar && app.layout == :activitybar

toolbar_row(parts) = parts.toolbar === nothing ? DOM.span() : DOM.div(parts.toolbar; class = "at-apptoolbar")

function frame(::Val{:activitybar}, app, parts)
    groups = unique(p.group for p in app.pages)
    items = Any[]
    for (k, g) in enumerate(groups)
        k > 1 && push!(items, DOM.div(; class = "at-ab-sep"))
        for p in app.pages
            p.group == g || continue
            push!(items, DOM.div(icon(p.icon); title = isempty(g) ? p.title : "$(p.title) ($g)",
                                 class = map(c -> c == p.id ? "at-ab-item active" : "at-ab-item", parts.current),
                                 onclick = js"event => $(parts.current).notify($(p.id))"))
        end
    end
    bar = DOM.div(items..., DOM.div(; class = "spacer"); class = "at-activitybar")
    pg = parts.pg
    if unified(app)
        tools = parts.toolbar === nothing ? DOM.span(; class = "at-grow") : DOM.div(parts.toolbar; class = "at-tb-tools")
        top = DOM.div(DOM.span(map(p -> p.title, pg); class = "at-tb-page", title = map(p -> p.lede, pg)),
                      tools, menus_row(parts), parts.extra; class = "at-titlebar unified")
        return DOM.div(top, bar, DOM.div(parts.content; class = "at-main"), parts.statusbar;
                       class = "at-app at-layout-activitybar")
    end
    top = DOM.div(DOM.span(app.title; class = "at-tb-app"),
                  DOM.span(map(p -> p.title, pg); class = "at-tb-page"),
                  DOM.span(map(p -> p.lede, pg); class = "at-tb-lede"),
                  DOM.span(; class = "at-grow"), menus_row(parts), parts.extra, parts.switcher; class = "at-titlebar")
    return DOM.div(top, bar, DOM.div(toolbar_row(parts), parts.content; class = "at-main"), parts.statusbar;
                   class = "at-app at-layout-activitybar")
end

# The button at the foot of the sidebar collapses it to a column of page icons.
function frame(::Val{:sidebar}, app, parts)
    header = DOM.div(parts.titles, menus_row(parts), parts.extra, parts.switcher; class = "at-header")
    collapsed = Observable(false)
    return DOM.div(sidebar(app, parts.current, parts.theme, collapsed),
                   DOM.div(header, toolbar_row(parts), parts.content; class = "at-main"),
                   parts.statusbar;
                   class = map(c -> c ? "at-app at-layout-sidebar collapsed" : "at-app at-layout-sidebar", collapsed))
end

function frame(::Val{:topnav}, app, parts)
    links = (DOM.div(DOM.span(p.title);
                     class = map(c -> c == p.id ? "at-tn-item active" : "at-tn-item", parts.current),
                     onclick = js"event => $(parts.current).notify($(p.id))") for p in app.pages)
    bar = DOM.div(DOM.div(logo_view(app, parts.theme); class = "at-tn-logo"), DOM.nav(links...; class = "at-tn-links"),
                  DOM.span(; class = "at-grow"), parts.switcher; class = "at-topnav")
    # Menus and header content go into the title row: the bar is reserved for the page links.
    head = DOM.div(parts.titles, menus_row(parts), parts.extra; class = "at-header compact")
    return DOM.div(bar, DOM.div(head, toolbar_row(parts), parts.content; class = "at-main"), parts.statusbar;
                   class = "at-app at-layout-topnav")
end

function frame(::Val{:menubar}, app, parts)
    # "View" lists the pages and goes before the last menu (usually Help), as in desktop programs.
    menus = copy(parts.menus)
    if length(app.pages) > 1
        view_menu = menu("View", [p.title => (() -> parts.current[] = p.id) for p in app.pages])
        insert!(menus, length(menus) >= 2 ? length(menus) : length(menus) + 1, view_menu)
    end
    bar = DOM.div(DOM.span(app.title; class = "mb-title"), menus...,
                  DOM.span(; class = "at-grow"), parts.extra, parts.switcher; class = "at-menubar")
    tabsrow = length(app.pages) < 2 ? DOM.span() :
        DOM.div((DOM.button(icon(p.icon), p.title; class = map(c -> c == p.id ? "at-mb-tab active" : "at-mb-tab", parts.current),
                            onclick = js"event => $(parts.current).notify($(p.id))") for p in app.pages)...;
                class = "at-mb-tabs")
    return DOM.div(bar, toolbar_row(parts), tabsrow, DOM.div(parts.content; class = "at-main"), parts.statusbar;
                   class = "at-app at-layout-menubar")
end

function frame(::Val{:single}, app, parts)
    head = DOM.div(DOM.div(DOM.div(logo_view(app, parts.theme); class = "at-tn-logo"),
                           DOM.div(DOM.h1(app.title), DOM.p(isempty(app.subtitle) ? first(app.pages).lede : app.subtitle;
                                                          class = "at-lede"); class = "titles");
                           class = "at-row", style = "gap: 20px; flex: 1; min-width: 0"),
                   menus_row(parts), parts.extra, parts.switcher; class = "at-header compact")
    return DOM.div(head, toolbar_row(parts), DOM.div(parts.content; class = "at-main"), parts.statusbar;
                   class = "at-app at-layout-single")
end

"""
    atelier_style(theme = theme_neutral())

Styles of Atelier (fonts, theme variables, widget CSS) as a `<style>` element. Put it into any
Bonito app to use Atelier widgets without the app shell:

    App() do session
        DOM.div(atelier_style(theme_uzl()), panel("Gain", body(knob(Observable(0.5)))))
    end
"""
atelier_style(theme::AtelierTheme = theme_neutral()) =
    DOM.style(font_face_css(theme) * "\n" * css_root(theme) * "\n" * KIT_CSS)

"""
Server with the app at `/` and each page directly at `/<id>`. `native = true` tells the pages
that a native window shows them (system dialogs instead of upload/download).
"""
function serve(app::AtelierApp; host = "127.0.0.1", port = 8080, native = false)
    server = Bonito.Server(app_view(app; native), host, port)
    for p in app.pages
        Bonito.route!(server, "/" * p.id => app_view(app, p.id; native))
    end
    return server
end

"""
    set_icon(win::Electron.Window, png::AbstractString)

Show the image `png` as the icon of the window's application: in the Dock on macOS, on the window
and in the task bar elsewhere. The application keeps its name (the Electron bundle's).
"""
function set_icon(win::Electron.Window, png::AbstractString)
    run(win.app, """{ const p = $(repr(abspath(png)));
                      if (app.dock) app.dock.setIcon(p);
                      if (process.platform !== "darwin") BrowserWindow.fromId($(win.id)).setIcon(p); }""")
    return nothing
end

function free_port()
    port, sock = listenany(ip"127.0.0.1", 49152)
    close(sock)
    return Int(port)
end

"""
    run_window(app::AtelierApp; size = (1440, 900), window = nothing, page = nothing, icon = nothing)

Open the app in a native window (Electron), on the page with id `page` (default: the first);
blocks until the window is closed. `window`: an `Electron.Window` that is already open, e.g. a
splash screen shown while the packages load; it is resized to `size`, centred and shows the app.
`icon`: path of a PNG for the Dock (macOS) and the window and task bar (Windows, Linux).
"""
function run_window(app::AtelierApp; size = (1440, 900), window = nothing, page = nothing, icon = nothing)
    server = serve(app; port = free_port(), native = true)
    eapp = window === nothing ? Electron.Application() : window.app
    try
        url = Bonito.online_url(server, page === nothing ? "/" : "/" * string(page))
        if window === nothing
            opts = Dict{String,Any}("width" => size[1], "height" => size[2], "title" => app.title)
            win = Electron.Window(eapp, Electron.URI(url); options = opts)
        else
            win = window
            run(eapp, """{ const w = BrowserWindow.fromId($(win.id)); w.setResizable(true);
                          w.setSize($(size[1]), $(size[2])); w.center(); w.setTitle($(repr(app.title))); }""")
            Electron.load(win, Electron.URI(url))
        end
        icon === nothing || set_icon(win, icon)
        while isopen(win) && isopen(eapp)
            sleep(0.2)
        end
    finally
        isopen(eapp) && close(eapp)
        close(server)
    end
    return nothing
end
