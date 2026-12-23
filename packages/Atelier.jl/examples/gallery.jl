# Widget gallery: every Atelier widget, with all built-in themes.
#
#     julia --project=examples examples/gallery.jl            # native window
#     julia --project=examples examples/gallery.jl --browser  # http://127.0.0.1:8080
#
# The header has a layout switch; http://127.0.0.1:8080/?layout=menubar opens a layout directly.

using Atelier, WGLMakie
using Atelier: DOM, Observable
using Atelier.Bonito: evaljs, @js_str
using Random: MersenneTwister

"""
    beacon(state::Observable{String}, label; disabled = false)

Example of an own component following the widget contract: state in an Observable, styling
through theme variables, `disabled` routed through `disable`.
"""
function beacon(state::Observable{String}, label; disabled = false)
    color(s) = s == "ok" ? "var(--accent)" : s == "warn" ? "var(--warn)" : s == "err" ? "var(--danger)" : "var(--neutral)"
    dot = DOM.span(; style = map(s -> "display: inline-block; width: 14px; height: 14px; border-radius: 50%; " *
                                      "background: $(color(s)); box-shadow: 0 0 0 4px color-mix(in srgb, $(color(s)) 20%, transparent)", state))
    return disable(row(dot, DOM.span(label); gap = 12), disabled)
end

function forms(session, ctx)
    name = Observable(""); sample = Observable(""); dose = Observable(1.0)
    locked = Observable(false); start = Observable(false); t = Toasts()
    name_err = validation(v -> length(strip(v)) >= 2 || "Enter at least two characters", name)
    sample_err = validation(v -> occursin(r"^S-\d{4}$", v) || "Format S-1234", sample)
    dose_err = validation(v -> v <= 5 || "Above 5 µl the probe overflows", dose)
    ok = allvalid(name_err, sample_err, dose_err)
    blocked = map((o, l) -> !o || l, ok, locked)
    on(_ -> toast!(t, "Started for $(sample[]) by $(name[])"; kind = "ok"), start)
    state = map((o, l) -> l ? "off" : o ? "ok" : "warn", ok, locked)
    return grid(
        panel("Validation", body(
            field("Operator", textinput(name; placeholder = "Your name", disabled = locked); error = name_err),
            field("Sample", textinput(sample; placeholder = "S-0000", disabled = locked); error = sample_err,
                  hint = "Sample number from the lab journal"),
            field("Tracer volume", numberinput(session, dose; min = 0, max = 10, step = 0.5, unit = "µl", disabled = locked);
                  error = dose_err),
            row(button("Start", start; class = "at-btn primary", ic = :play, disabled = blocked),
                switch(locked, "Lock form"); gap = 24))),
        panel("Own component", body(column(
            beacon(state, map(s -> s == "ok" ? "Ready to start" : s == "warn" ? "Form incomplete" : "Locked", state)),
            beacon(Observable("err"), "Interlock open"),
            beacon(Observable("ok"), "Disabled beacon"; disabled = true),
            DOM.p("`beacon` is ten lines in examples/gallery.jl: an Observable for the state, theme " *
                  "variables for the colors and `disable` for the contract."; class = "at-muted at-small"); gap = 14))),
        toast_area(t); minwidth = 340)
end

function inputs(session, ctx)
    gain = Observable(12); freq = Observable(2.5); avg = Observable(4)
    lo, hi = Observable(20), Observable(80)
    mode = Observable("cont"); window = Observable("hann"); name = Observable("")
    filt = Observable(true); log = Observable(false); live = Observable(true)
    return grid(
        panel("Numbers", body(
            field("Gain", numberinput(session, gain; min = 0, max = 40, unit = "dB")),
            field("Drive frequency", numberinput(session, freq; min = 0.5, max = 25, step = 0.1, unit = "kHz")),
            field("Averages", slider(session, avg, 1:1:32); value = avg),
            field("Window", range_slider(session, lo, hi, 0:1:100); value = map((l, h) -> "$l – $h %", lo, hi)))),
        panel("Choices", body(
            field("Acquisition", segmented(mode, ["single" => "Single", "cont" => "Continuous", "trig" => "Triggered"]; block = true)),
            field("Window function", radio(window, ["rect" => "Rectangular", "hann" => "Hann", "flat" => "Flat top"])),
            field("Same value as drop-down", select(session, window, ["rect" => "Rectangular", "hann" => "Hann", "flat" => "Flat top"])))),
        panel("Toggles & text", body(
            column(checkbox(filt, "Low-pass filter"), checkbox(log, "Log to file"), switch(live, "Live preview"); gap = 6),
            field("Operator", textinput(name; placeholder = "Your name")),
            DOM.div(map((n, f) -> "Hello $(isempty(n) ? "…" : n), filter $(f ? "on" : "off")", name, filt);
                    class = "at-callout info")));
        minwidth = 300)
end

function containers(session, ctx)
    open = Observable(false); confirm = Observable(false); t = Toasts()
    on(_ -> toast!(t, "Measurement started"; kind = "ok"), confirm)
    on(confirm) do _
        open[] = false
    end
    say(kind, msg) = (o = Observable(false); on(_ -> toast!(t, msg; kind), o); o)
    return column(
        panel("Tabs", body(tabs([
            "Overview" => DOM.p("Panes stay in the page and are only hidden, so plots keep their state."),
            "Parameters" => kv([("Grid", "21³"), ("Averages", "10"), ("Duration", "8 min")]),
            "Log" => DOM.div(chip("done", "ok"), " ", chip("running", "info"), " ", chip("warning", "warn"), " ", chip("failed", "err"))]))),
        grid(
            panel("Dialog", body(row(button("Start measurement …", open; class = "at-btn primary", ic = :play)))),
            panel("Notifications", body(row(button("Info", say("info", "Calibration loaded")),
                                            button("Success", say("ok", "Scan finished")),
                                            button("Warning", say("warn", "Coil temperature 38 °C")),
                                            button("Error", say("err", "Interlock open")); wrap = true))),
            panel("Tooltips", body(row(hovertip(button("Hover me", Observable(false)), "Tooltips work on any element"),
                                       hovertip(DOM.span(icon(:warn); class = "at-ico"), "Below"; placement = "bottom"))));
            minwidth = 300),
        modal(open, "Start measurement", DOM.p("The robot moves through 9261 positions. This takes about 8 minutes."),
              DOM.div("Make sure the bore is empty."; class = "at-callout warn");
              actions = DOM.div(button("Cancel", open), button("Start", confirm; class = "at-btn primary"); class = "at-row")),
        toast_area(t); gap = 24)
end

function desktop(session, ctx)
    t = Toasts()
    file = Observable{Any}(nothing)
    notes = Observable("Gain 12 dB, 2.5 kHz, 4 averages")
    on(f -> toast!(t, "Loaded $(f.name) ($(length(f.bytes)) bytes)"; kind = "ok"), file)
    csv() = ("measurement.csv", "t,signal\n" * join(("$(i / 10),$(round(sin(i / 5); digits = 4))" for i in 0:50), "\n"))
    save = Observable(false); copy = Observable(false); about = Observable(false)
    on(detached() do _
        name, data = csv()
        if ctx.native
            path = pick_save_path(; name)
            path === nothing || (write(path, data); toast!(t, "Saved $(path)"; kind = "ok"))
        else
            send_download(session, data, name)
        end
    end, save)
    on(_ -> (copy_to_clipboard(session, ctx, notes[]); toast!(t, "Copied to clipboard")), copy)
    preview = map(file) do f
        f === nothing && return DOM.div("No file loaded yet."; class = "at-empty")
        text = String(f.bytes[1:min(end, 600)])
        DOM.div(kv([("Name", f.name), ("Size", "$(length(f.bytes)) bytes"),
                    ("Path", something(f.path, "– (browser upload)"))]),
                DOM.pre(isvalid(text) ? text : "(binary)"; class = "at-pre"); class = "at-stack-sm")
    end
    mode = ctx.native ? "Native window: files go through the system dialogs." :
                        "Browser: files go through upload and download."
    return column(
        keymap(session, "Mod+S" => save, "Mod+Shift+C" => copy, "?" => about),
        row(menu("File", ["Save CSV" => (save, "Mod+S"), "Copy notes" => (copy, "Mod+Shift+C"), :sep,
                          "About shortcuts" => (about, "?")]; ic = :file),
            DOM.span(mode; class = "at-muted"); gap = 16),
        grid(
            panel("Open", body(column(
                openbutton(session, ctx, "Open text or CSV …", f -> (file[] = f); types = ["csv", "txt", "jl", "md"]),
                preview; gap = 16))),
            panel("Save & clipboard", body(column(
                savebutton(session, ctx, "Save CSV …", csv; on_saved = p -> toast!(t, "Saved $p"; kind = "ok")),
                field("Notes", textinput(notes)),
                row(button("Copy notes", copy; ic = :file), DOM.span(shortcut_label("Mod+Shift+C"); class = "at-kbd")),
                DOM.p("Shortcuts: $(shortcut_label("Mod+S")) saves, $(shortcut_label("Mod+Shift+C")) copies, ? shows them."; class = "at-muted at-small");
                gap = 14))); minwidth = 340),
        modal(about, "Keyboard shortcuts",
              kv([(shortcut_label("Mod+S"), "Save CSV"), (shortcut_label("Mod+Shift+C"), "Copy notes"), ("?", "This list")])),
        toast_area(t); gap = 20)
end

const PROJECTS = ["Phantom study" => ["S-0101", "S-0102", "S-0103"],
                  "In-vivo mouse" => ["M12", "M14"],
                  "Tracer batch" => ["P-24", "P-25", "P-26"]]

function measurements()
    rng = MersenneTwister(7)
    rows = NamedTuple[]
    n = 0
    for (project, samples) in PROJECTS, sample in samples, k in 1:rand(rng, 6:14)
        n += 1
        push!(rows, (id = "E$(lpad(n, 3, '0'))", project, sample,
                     method = rand(rng, ["MPI", "MPS", "MRI"]), day = rand(rng, 1:28),
                     duration = round(rand(rng) * 600 + 30; digits = 1), snr = round(18 + 22rand(rng); digits = 1),
                     status = rand(rng, ["done", "done", "done", "failed", "review"])))
    end
    return rows
end

function data(session, ctx)
    all_rows = get!(() -> Observable(measurements()), ctx.store, :gallery_rows)
    node = Observable("all")
    selected = Observable{Any}(nothing)
    t = Toasts()
    shown = map(all_rows, node) do rs, n
        n == "all" ? rs : filter(r -> r.project == n || r.sample == n, rs)
    end
    status_text(s) = s == "done" ? "✓ done" : s == "failed" ? "✗ failed" : "● review"
    columns = [Column("ID", r -> r.id; width = 70),
               Column("Sample", r -> r.sample),
               Column("Method", r -> r.method; width = 80),
               Column("Day", r -> r.day; format = d -> "Nov $d", align = :right),
               Column("Duration", r -> r.duration; format = d -> "$(round(Int, d)) s", align = :right),
               Column("SNR", r -> r.snr; format = v -> "$v dB", align = :right),
               Column("Status", r -> r.status; format = status_text)]
    menu_items(r) = ["Copy ID" => () -> (copy_to_clipboard(session, ctx, r.id); toast!(t, "Copied $(r.id)")),
                     "Mark as reviewed" => () -> (all_rows[] = [x === r ? merge(x, (status = "done",)) : x for x in all_rows[]];
                                                  toast!(t, "$(r.id) marked as done"; kind = "ok")),
                     :sep,
                     "Delete" => () -> (all_rows[] = filter(x -> x !== r, all_rows[]);
                                        toast!(t, "Deleted $(r.id)"; kind = "warn"))]
    nodes = [TreeNode("all", "All measurements"; icon = :grid, badge = length(all_rows[]),
                      children = [TreeNode(p, p; icon = :folder, badge = count(r -> r.project == p, all_rows[]),
                                           children = [TreeNode(smp, smp; icon = :flask, badge = count(r -> r.sample == smp, all_rows[]))
                                                       for smp in samples])
                                  for (p, samples) in PROJECTS])]
    details = map(selected) do r
        r === nothing && return DOM.div("Select a measurement in the table."; class = "at-empty")
        rng = MersenneTwister(hash(r.id))
        fig = with_theme(makie_theme(ctx.theme[])) do
            f = Figure(size = (420, 220))
            ax = Axis(f[1, 1]; title = "Harmonic spectrum", xlabel = "k", ylabel = "dB")
            k = 1:25
            lines!(ax, k, -2.2 .* k .+ randn(rng, 25) .* (40 / r.snr)); f
        end
        accordion(["Summary" => kv([("Measurement", r.id), ("Sample", "$(r.sample) · $(r.project)"),
                                    ("Method", r.method), ("SNR", "$(r.snr) dB"), ("Status", status_text(r.status))]),
                   "Spectrum" => figbox(fig; height = "240px", minheight = "200px"),
                   "Notes" => DOM.p("Right-click a row for more actions. Sorting, search and selection all live in Julia Observables.";
                                    class = "at-muted at-small")];
                  open = ["Summary", "Spectrum"])
    end
    left = panel("Store", tree(nodes, node))
    table = panel("Measurements", body(datatable(shown, columns; selected, menu_items, height = "calc(100vh - 410px)")))
    return column(
        splitter(left, splitter(table, panel("Details", body(details)); initial = 0.62, min = 280);
                 initial = 0.2, min = 180, height = "calc(100vh - 230px)"),
        toast_area(t))
end

function instruments(session, ctx)
    freq = Observable(2.5); amp = Observable(0.8); noise = Observable(0.05); harm = Observable(0.3)
    temp = Observable(24.0); flow = Observable(4.1); load = [Observable(0.3) for _ in 1:3]
    fs = 200_000.0
    signal = Observable(zeros(4000))
    phase = Ref(0.0)
    live_loop(session, ctx, 0.1) do
        t = (0:3999) ./ fs
        f = 1000freq[]
        x = amp[] .* (sin.(2π * f .* t .+ phase[]) .+ harm[] .* sin.(2π * 3f .* t .+ 3phase[])) .+ noise[] .* randn(4000)
        phase[] = mod(phase[] + 2π * f * 4000 / fs * 0.37, 2π)
        signal[] = x
        temp[] = clamp(temp[] + 0.3 * (22 + 18amp[] - temp[]) * 0.2 + 0.2randn(), 15, 60)
        flow[] = clamp(4.1 - 1.8 * noise[] / 0.5 + 0.05randn(), 0, 5)
        for (i, l) in enumerate(load)
            l[] = clamp(amp[] * (0.55 + 0.2i) + 0.03randn(), 0, 1)
        end
    end
    state = map((t, f) -> t >= 44 || f <= 2.5 ? "err" : t >= 38 || f <= 3.2 ? "warn" : "ok", temp, flow)
    return column(
        grid(
            panel("Signal generator", body(row(
                knob(freq; min = 0.5, max = 10, step = 0.1, unit = "kHz", label = "Frequency"),
                knob(amp; min = 0, max = 2, step = 0.05, unit = "V", label = "Amplitude"),
                knob(harm; min = 0, max = 1, step = 0.05, label = "3rd harmonic"),
                knob(noise; min = 0, max = 0.5, step = 0.01, unit = "V", label = "Noise"); gap = 18, wrap = true))),
            panel("Cooling", body(row(
                gauge(temp; min = 15, max = 60, unit = "°C", label = "Coil temperature", warn = 38, alarm = 44),
                gauge(flow; min = 0, max = 5, unit = "l/min", label = "Cooling flow", warn = -3.2, alarm = -2.5, digits = 2);
                gap = 10, wrap = true)));
            minwidth = 420),
        grid(
            DOM.div(scope(session, ctx, signal; fs, label = "RX", height = "330px"); style = "grid-column: span 2"),
            panel("Status", body(column(
                row(lamp(state, map(s -> s == "ok" ? "System ready" : s == "warn" ? "Check cooling" : "Interlock", state)),
                    lamp("info", "Simulation"); gap = 24, wrap = true),
                readout(temp; label = "Coil temperature", unit = "°C", warn = 38, alarm = 44, history = 60),
                row((levelmeter(l; warn = 0.8, alarm = 0.95, label = ax, length = 110) for (l, ax) in zip(load, ("X", "Y", "Z")))...;
                    gap = 22); gap = 16)));
            cols = 3))
end

function procedures(session, ctx)
    t = Toasts()
    checked = [Observable(false) for _ in 1:3]
    operator = Observable("")
    grid_size = Observable("21")
    progress = Observable(0.0)
    steps = [
        WizardStep("Prepare", column(DOM.p("Bring the scanner into a safe state."),
                                     checkbox(checked[1], "Scanner in standby"), checkbox(checked[2], "Bore is empty"),
                                     checkbox(checked[3], "Cooling running"));
                   subtitle = "Checklist", ready = map((a...) -> all(a), checked...)),
        WizardStep("Parameters", column(field("Grid", segmented(grid_size, ["15" => "15³", "21" => "21³", "31" => "31³"]; block = true)),
                                        field("Operator", textinput(operator; placeholder = "Your name")));
                   subtitle = "Grid and operator", ready = map(o -> length(strip(o)) >= 2, operator)),
        WizardStep("Run", () -> begin
                       start = Observable(false)
                       on(detached() do _
                           for i in 1:40
                               progress[] = i / 40; sleep(0.05)
                           end
                       end, start)
                       column(button("Start scan", start; class = "at-btn primary", ic = :play), progressbar(progress),
                              DOM.div(map(p -> p >= 1 ? "Scan complete" : "$(round(Int, 100p)) %", progress); class = "at-status-line"))
                   end; subtitle = "Robot scan", ready = map(>=(1), progress))]
    queue = Observable(["Background", "System matrix 21³", "Phantom: resolution", "Phantom: sensitivity", "Background"])
    return column(
        DOM.div(wizard(steps; on_finish = () -> toast!(t, "Calibration finished by $(operator[])"; kind = "ok"))),
        panel("Measurement queue", body(column(
            DOM.p("Drag the handles to reorder; the order lives in an Observable."; class = "at-muted at-small"),
            sortablelist(queue, x -> DOM.span(x)),
            DOM.div(map(q -> "Next: " * first(q), queue); class = "at-callout info"); gap = 12)); class = "at-narrow"),
        toast_area(t); gap = 20)
end

function plots(session, ctx)
    T = ctx.theme[]
    k = Observable(3)
    fig = with_theme(makie_theme(T)) do
        f = Figure()
        ax = Axis(f[1, 1]; title = "Harmonics", xlabel = "t (ms)", ylabel = "V")
        for (i, a) in enumerate((1.0, 0.6, 0.35))
            lines!(ax, 0:0.01:4, map(k -> a .* sin.(i * k .* (0:0.01:4)), k); linewidth = 2)
        end
        f
    end
    img = with_theme(viewer_theme(T)) do
        f = Figure()
        ax = Axis(f[1, 1]; title = "Signed signal", aspect = DataAspect())
        heatmap!(ax, [sin(x / 6) * cos(y / 9) for x in 1:64, y in 1:64]; colormap = T.signal_colormap)
        f
    end
    return grid(
        panel("Makie on a light panel", body(field("k", slider(session, k, 1:1:8); value = k), figbox(fig; height = "320px"))),
        panel("Viewer theme", DOM.div(figbox(img; height = "380px"); class = "at-viewport")),
        panel("Without WebGL", body(column(
            (DOM.img(; src = sparkline_uri(cumsum(randn(60)); color = c), style = "width: 100%; height: 40px")
             for c in T.series[1:4])...))); minwidth = 340)
end

"""
Workspace of BonitoWidgets.jl inside an Atelier page: drag tabs to split, out of the area to
float. Panels are moved, never rebuilt, so the plots keep zoom and camera. Arrangement and
`k` live in the store, so they survive the rebuild after a theme change.
"""
function workspace(session, ctx)
    T = ctx.theme[]
    k = get!(() -> Observable(3), ctx.store, :ws_k)
    arrangement = get!(ctx.store, :ws_layout) do
        Observable(workspacelayout(hsplit(tabgroup("controls"), vsplit(tabgroup("signal", "spectrum"), tabgroup("field"));
                                          fractions = [0.28, 0.72])))
    end
    t = 0:0.005:4
    signal = map(k -> sin.(2π .* t) .+ sin.(2π * k .* t) ./ k, k)
    sig = with_theme(makie_theme(T)) do
        f = Figure()
        lines(f[1, 1], t, signal; linewidth = 2, axis = (xlabel = "t (ms)", ylabel = "V", limits = (nothing, (-2.1, 2.1))))
        f
    end
    spec = with_theme(makie_theme(T)) do
        f = Figure()
        stem(f[1, 1], map(k -> [1.0, Float64(k)], k), map(k -> [1.0, 1 / k], k);
             axis = (xlabel = "f (kHz)", ylabel = "amplitude", limits = (0, 10, 0, 1.1)))
        f
    end
    field_fig = with_theme(viewer_theme(T)) do
        f = Figure()
        heatmap(f[1, 1], [sin(x / 6) * cos(y / 9) for x in 1:64, y in 1:64];
                colormap = T.signal_colormap, axis = (aspect = DataAspect(),))
        f
    end
    controls = body(column(field("Harmonic k", slider(session, k, 1:1:9); value = k),
                           DOM.p("Drag a tab to the edge of another group to split it, or out of the area to float it. The plots keep their zoom.";
                                 class = "at-muted at-small")))
    ws = Workspace([Panel("controls", controls; label = "Controls"),
                    Panel("signal", figbox(sig; height = "100%", minheight = "0"); label = "Signal"),
                    Panel("spectrum", figbox(spec; height = "100%", minheight = "0"); label = "Spectrum"),
                    Panel("field", DOM.div(figbox(field_fig; height = "100%", minheight = "0");
                                           class = "at-viewport", style = "height: 100%"); label = "Field")];
                   layout = arrangement)
    return DOM.div(ws; style = "height: calc(100vh - var(--chrome-h) - 62px); min-height: 480px")
end

function gallery_menus(session, ctx)
    go(id) = () -> (ctx.goto[] = id)
    docs() = evaljs(session, js"window.open('https://tknopp.github.io/Atelier.jl/dev/', '_blank')")
    return [menu("File", ["Open …" => go("desktop"), "Save CSV …" => (go("desktop"), "Mod+S")]),
            menu("Instruments", ["Front panel" => go("instruments"), "Procedures" => go("procedures")]),
            menu("Help", ["Documentation" => docs])]
end

"""Toolbar of the menu-bar layout; the other layouts have their navigation elsewhere."""
function gallery_toolbar(session, ctx)
    ctx.layout == :menubar || return nothing
    running = get!(() -> Observable(true), ctx.store, :gallery_running)
    run, stop, open = Observable(false), Observable(false), Observable(false)
    on(_ -> running[] = true, run); on(_ -> running[] = false, stop); on(_ -> ctx.goto[] = "desktop", open)
    return row(button("Run", run; ic = :play, disabled = running),
               button("Stop", stop; ic = :pause, disabled = map(!, running)),
               DOM.span(; style = "width: 1px; height: 22px; background: var(--border); margin: 0 6px"),
               button("Open …", open; ic = :upload),
               DOM.span(; class = "at-grow"), lamp(map(r -> r ? "ok" : "off", running), "Simulation running"); gap = 6)
end

const GALLERY = AtelierApp([
        AtelierPage("inputs", "Widgets", "Inputs", "Numbers, choices, toggles and text, all bound to Observables.", :grid, inputs),
        AtelierPage("instruments", "Instruments", "Front panel", "Knobs, gauges, lamps, readouts, level meters and an oscilloscope on a live signal.", :gauge, instruments),
        AtelierPage("procedures", "Instruments", "Procedures", "A step-by-step wizard and a reorderable measurement queue.", :steps, procedures),
        AtelierPage("data", "Widgets", "Data", "Tree, sortable and searchable table, context menu, accordion and splitters.", :folder, data),
        AtelierPage("forms", "Widgets", "Forms", "Validation, disabled state and an own component built on the same contract.", :check, forms),
        AtelierPage("desktop", "Widgets", "Desktop", "Files, clipboard, menus and keyboard shortcuts, in a window and in the browser.", :file, desktop),
        AtelierPage("containers", "Widgets", "Containers", "Tabs, dialogs, notifications and tooltips.", :steps, containers),
        AtelierPage("plots", "Graphics", "Plots", "Makie figures and light-weight graphics follow the theme.", :wave, plots),
        AtelierPage("workspace", "Graphics", "Workspace", "Dockable panels from BonitoWidgets.jl in the Atelier theme.", :grid, workspace)];
    title = "Atelier", subtitle = "Widget gallery", themes = [theme_neutral(), theme_uzl(), theme_tuhh()],
    version = "Atelier v$(pkgversion(Atelier))", status = "Simulation", layout_switch = true,
    menus = gallery_menus, toolbar = gallery_toolbar)

if abspath(PROGRAM_FILE) == @__FILE__
    if "--browser" in ARGS
        server = serve(GALLERY; port = 8080)
        println("Gallery at http://127.0.0.1:8080")
        wait(server)
    else
        run_window(GALLERY)
    end
end
