# The pages of the demo

demostate(ctx) = ctx.store[:demo]::DemoState

# Settings in a narrow column that scrolls on its own, the results in the rest of the page
sidebyside(settings, content) =
  DOM.div(DOM.div(settings; style = "max-height: calc(100vh - var(--chrome-h) - 28px); overflow: hidden auto; scrollbar-width: thin"), content;
          style = "display: grid; grid-template-columns: 250px minmax(0, 1fr); gap: 14px; align-items: start")

# Runs `f` in the background and shows errors as a message
function background(f, toasts)
  @async try
    f()
  catch e
    @error "a step of the demo failed" exception = (e, catch_backtrace())
    toast!(toasts, errortext(e); kind = "err", seconds = 10)
  end
end

function status(step::Step)
  return map(step.running, step.outdated, step.result) do running, outdated, result
    running ? chip("Running", "info") : isnothing(result) ? chip("Not run yet") :
    outdated ? chip("Settings changed", "warn") : chip("Up to date", "ok")
  end
end

function runbutton(label, step::Step, toasts; class = "at-btn primary block")
  clicked = Observable(false)
  on(_ -> background(() -> update!(step), toasts), clicked)
  return button(label, clicked; class, ic = :play, disabled = step.running)
end

# The scene is shown at once, without a button
function follow(state, toasts)
  refresh() = background(() -> update!(state.scene), toasts)
  on(outdated -> outdated && refresh(), state.scene.outdated)
  state.scene.outdated[] && refresh()
end

# The plots with the surfaces first
surfacesfirst() = sort(Viewer.defaultviews(); by = ((name, _),) -> name != "Surfaces")

function treepage(session, ctx)
  state, toasts = demostate(ctx), Toasts()
  follow(state, toasts)
  form = state.forms[:tree]
  buttons = map(TREES) do (name, tree)
    clicked = Observable(false)
    on(_ -> setAll!(form.plan; tree...), clicked)
    button(name, clicked; class = "at-btn")
  end
  presets = DOM.div(buttons...; style = "display: grid; grid-template-columns: 1fr 1fr; gap: 6px")
  viewer = tomogramviewer(session, ctx, [state.layers[:scene]]; state = state.view, views = surfacesfirst())
  settings = column(panel("Choose a tree", body(presets)), panel("Your tree", body(formview(session, form))))
  return column(sidebyside(settings, viewer), toast_area(toasts))
end

function ornamentpage(session, ctx)
  state, toasts = demostate(ctx), Toasts()
  follow(state, toasts)
  form = state.forms[:ornaments]
  layers = [state.layers[name] for name in (:scene, :scene1, :scene2)]
  viewer = tomogramviewer(session, ctx, layers; state = state.view, views = surfacesfirst())
  buttons = map(PULSES) do (name, pulse)
    clicked = Observable(false)
    on(_ -> form.plan.ornaments = pulse(form.plan.ornaments), clicked)
    button(name, clicked; class = "at-btn")
  end
  presets = DOM.div(buttons...; style = "display: grid; grid-template-columns: 1fr 1fr; gap: 6px")
  settings = column(panel("Pulses", body(presets)), panel("Ornament", body(ornamenteditor(session, form.plan, state.view))),
                    panel("All ornaments", body(formview(session, form))))
  return column(sidebyside(settings, viewer), toast_area(toasts))
end

const TRACERNAMES = ["0" => "None", "1" => "Tracer 1", "2" => "Tracer 2"]
# The settings of one ornament. Choosing it moves the crosshair to it.
function ornamenteditor(session, plan::RecoPlan, view::ViewerState)
  chosen, tracer, pulses, start = Observable("1"), Observable("1"), Observable(1), Observable(0)
  current() = plan.ornaments[parse(Int, chosen[])]
  reading = Ref(false)
  function read()
    o = current()
    # The inputs change one after the other, which must not be written back
    reading[] = true
    tracer[], pulses[], start[] = string(o.tracer), o.pulses, round(Int, 100 * o.start)
    reading[] = false
  end
  function write()
    reading[] && return
    ornaments = copy(plan.ornaments)
    ornaments[parse(Int, chosen[])] = Ornament(current(); tracer = parse(Int, tracer[]), pulses = pulses[], start = start[] / 100)
    plan.ornaments = ornaments
  end
  read()
  foreach(input -> on(_ -> write(), input), (tracer, pulses, start))
  on(_ -> read(), plan, "ornaments")
  on(chosen) do _
    read()
    view.position[] = center(build(plan), current())
  end
  names = [string(k) => "Ornament $k" for k in eachindex(plan.ornaments)]
  return column(select(session, chosen, names), field("Tracer", select(session, tracer, TRACERNAMES)),
                field("Pulses during the scan", slider(session, pulses, 0:4); value = pulses),
                field("Start within a pulse", slider(session, start, 0:99); value = map(s -> "$s %", start),
                      help = "Ornaments that start one after the other make a wave."))
end

function ctscanpage(session, ctx)
  state, toasts = demostate(ctx), Toasts()
  view = Observable(1)
  empty = (; image = zeros(Float32, 116, 124), sinogram = zeros(Float32, 116, 180), du = 1.0)
  shown = Observable{Any}(empty)
  function show()
    data = state.ctscan.result[]
    isnothing(data) && return shown[] = empty
    lines = -log.(CTReco.projections(data) ./ CTReco.flatfield(data))
    nu, nv, views = size(lines)
    v = clamp(view[], 1, views)
    shown[] = (; image = lines[:, :, v], sinogram = lines[:, nv ÷ 2, :], du = 116 / nu)
  end
  foreach(o -> on(_ -> show(), o), (view, state.ctscan.result))
  show()

  fig = with_theme(viewer_theme(ctx.theme[])) do
    fig = Figure()
    edges(n, du) = (-n * du / 2, n * du / 2)
    ax = Axis(fig[1, 1]; aspect = DataAspect(), title = "Projection", xlabel = "u (mm)", ylabel = "v (mm)")
    colorrange = (0, 0.8)
    image!(ax, map(s -> edges(size(s.image, 1), s.du), shown), map(s -> edges(size(s.image, 2), s.du), shown),
           map(s -> s.image, shown); colorrange, interpolate = false)
    ax2 = Axis(fig[1, 2]; title = "Sinogram of the middle row", xlabel = "u (mm)", ylabel = "Angle (degrees)",
               limits = (nothing, (0, 360)))
    plt = image!(ax2, map(s -> edges(size(s.sinogram, 1), s.du), shown), (0, 360), map(s -> s.sinogram, shown);
                 colorrange, interpolate = false)
    Colorbar(fig[1, 3], plt; label = "Line integral of the attenuation")
    fig
  end
  slot = map(state.ctscan.result) do data
    views = isnothing(data) ? 1 : size(CTReco.projections(data), 3)
    row(DOM.span("Projection"), DOM.div(slider(session, view, 1:views); style = "flex: 1"),
        DOM.span(map(v -> "$v of $views", view); class = "at-muted"))
  end
  settings = panel("CT scan", body(column(formview(session, state.forms[:ctscan]),
                                          runbutton("Simulate the scan", state.ctscan, toasts))); extra = status(state.ctscan))
  content = column(DOM.div(figbox(fig; height = VIEWHEIGHT); class = "at-viewport"), slot)
  return column(sidebyside(settings, content), toast_area(toasts))
end

const VIEWHEIGHT = "calc(100vh - var(--chrome-h) - 80px)"

const CHANNELS = ["1" => "x", "2" => "y", "3" => "z"]

function mpisettings(session, state, toasts)
  return panel("MPI scan", body(column(formview(session, state.forms[:mpiscan]),
                                       runbutton("Simulate the scan", state.mpiscan, toasts))); extra = status(state.mpiscan))
end

# The voltage and its spectrum for one frame
function mpiscanpage(session, ctx)
  state, toasts = demostate(ctx), Toasts()
  frame, channel = Observable(1), Observable("1")
  times = 1e3 .* (0:(NUMSAMPLES - 1)) .* 4 ./ BASEFREQUENCY
  shown = Observable((voltage = zeros(Float32, NUMSAMPLES), spectrum = ones(Float32, length(BAND))))
  function show()
    scan = state.mpiscan.result[]
    isnothing(scan) && return
    k, c = clamp(frame[], 1, size(scan.signal, 3)), parse(Int, channel[])
    # Limits of the logarithmic axis for a signal without noise
    floor = max(1f-6 * maximum(abs, scan.signal), 1f-12)
    shown[] = (voltage = voltage(scan, c, k), spectrum = max.(abs.(view(scan.signal, :, c, k)), floor))
  end
  foreach(o -> on(_ -> show(), o), (frame, channel, state.mpiscan.result))
  show()
  fig = with_theme(makie_theme(ctx.theme[])) do
    fig = Figure()
    ax = Axis(fig[1, 1]; title = "Time domain", xlabel = "Time (ms)", ylabel = "Voltage (a.u.)",
              limits = (extrema(times), (-1, 1)))
    lines!(ax, times, map(s -> s.voltage, shown); color = "#B3202C", linewidth = 0.8)
    ax2 = Axis(fig[2, 1]; title = "Frequency domain", xlabel = "Frequency (kHz)", ylabel = "Voltage (a.u.)", yscale = log10,
               limits = (extrema(FREQUENCIES) ./ 1e3, (1e-3, 10)))
    lines!(ax2, FREQUENCIES ./ 1e3, map(s -> s.spectrum, shown); color = "#1E6B3C", linewidth = 0.8)
    # The limits stay the same over the frames, so that the pulses can be seen
    onany(state.mpiscan.result, channel; update = true) do scan, c
      isnothing(scan) && return
      signal = view(scan.signal, :, parse(Int, c), :)
      top = max(maximum(abs, signal), 1f-12)
      ylims!(ax2, max(1f-6 * top, Statistics.quantile(vec(abs.(signal)), 0.01) / 2), 2top)
      peak = max(maximum(k -> maximum(abs, voltage(scan, parse(Int, c), k)), axes(signal, 2)), 1f-12)
      ylims!(ax, -1.05 * peak, 1.05 * peak)
    end
    fig
  end
  slot = map(state.mpiscan.result) do scan
    frames = isnothing(scan) ? 1 : size(scan.signal, 3)
    row(DOM.span("Frame"), DOM.div(slider(session, frame, 1:frames); style = "flex: 1"),
        DOM.span(map(f -> "$f of $frames", frame); class = "at-muted"))
  end
  bar = row(DOM.span("Receive channel"), segmented(channel, CHANNELS),
            DOM.span("Drag a rectangle to zoom, Ctrl and click to reset"; class = "at-muted"))
  content = column(bar, figbox(fig; height = "calc(100vh - var(--chrome-h) - 128px)"), slot; gap = 10)
  return column(sidebyside(mpisettings(session, state, toasts), content), toast_area(toasts))
end

# The complex values as colors: the hue is the phase, the brightness the amplitude
function phasecolors(image)
  colors = Makie.to_colormap(:phase)
  top = max(maximum(abs, image), 1f-12)
  return map(image) do z
    c = colors[clamp(round(Int, (angle(z) + pi) / 2pi * (length(colors) - 1)) + 1, 1, length(colors))]
    abs(z) / top * RGBf(c.r, c.g, c.b)
  end
end

# The strength of the frequency components, and the pattern of one of them
function matrixpage(session, ctx)
  state, toasts = demostate(ctx), Toasts()
  tracer, channel, number = Observable("1"), Observable("1"), Observable(1)
  black = fill(RGBf(0, 0, 0), size(MPI_GRID))
  # A logarithmic axis fails for points of the same height
  shown = Observable((strengths = Point2f[(100, 1), (300, 0.1)], marker = Point2f(100, 1), colors = black, title = ""))
  # The components of the chosen channel and tracer, the strongest first
  chosen = map(state.mpiscan.result, channel, tracer) do scan, c, t
    isnothing(scan) ? Int[] : components(scan, parse(Int, c), parse(Int, t))
  end
  strengths = map(chosen) do rows
    scan, t = state.mpiscan.result[], parse(Int, tracer[])
    Point2f[(FREQUENCIES[mod1(scan.rows[row], length(BAND))] / 1e3, norm(pattern(scan, row, t))) for row in rows]
  end
  function show()
    scan, rows = state.mpiscan.result[], chosen[]
    isempty(rows) && return
    k = clamp(number[], 1, length(rows))
    bin = BAND[mod1(scan.rows[rows[k]], length(BAND))] - 1
    title = "$(round(strengths[][k][1]; digits = 1)) kHz, mixing orders $(join(mixingorders(bin), ", "))"
    shown[] = (; strengths = sort(strengths[]; by = first), marker = strengths[][k],
               colors = phasecolors(pattern(scan, rows[k], parse(Int, tracer[]))), title)
  end
  foreach(o -> on(_ -> show(), o), (strengths, number))
  show()

  fig = with_theme(viewer_theme(ctx.theme[])) do
    fig = Figure()
    n = size(MPI_GRID)
    edges(d) = 1e3 .* (index_to_world(MPI_GRID, ntuple(e -> e == d ? 0.5 : 1, 3))[d],
                       index_to_world(MPI_GRID, ntuple(e -> e == d ? n[d] + 0.5 : 1, 3))[d])
    slices = fig[1, 1] = GridLayout()
    Label(slices[0, 1:3], map(s -> s.title, shown); fontsize = 15)
    for k in 1:n[3]
      z = round(Int, 1e3 * index_to_world(MPI_GRID, (1, 1, k))[3])
      i, j = fldmod1(k, 3)
      ax = Axis(slices[i, j]; aspect = DataAspect(), title = "z = $z mm")
      hidedecorations!(ax)
      image!(ax, edges(1), edges(2), map(s -> s.colors[:, :, k], shown); interpolate = false)
    end
    rowgap!(slices, 6)
    colgap!(slices, 6)
    right = fig[1, 2] = GridLayout()
    ax = Axis(right[1, 1]; title = "Strength of the components", xlabel = "Frequency (kHz)", ylabel = "Norm (a.u.)", yscale = log10)
    scatter!(ax, map(s -> s.strengths, shown); markersize = 4, color = "#8FBF9F")
    scatter!(ax, map(s -> [s.marker], shown); markersize = 13, color = :transparent, strokecolor = "#FF5A5F", strokewidth = 2)
    on(_ -> autolimits!(ax), strengths)
    Colorbar(right[2, 1]; colormap = :phase, limits = (-180, 180), ticks = -180:90:180, vertical = false,
             label = "Phase (degrees), brightness shows the amplitude")
    colsize!(fig.layout, 1, Relative(0.58))
    fig
  end
  slot = map(chosen) do rows
    last = max(1, length(rows))
    row(DOM.span("Component"), DOM.div(slider(session, number, 1:last); style = "flex: 1"),
        DOM.span(map(k -> "$(min(k, last)) of $last, strongest first", number); class = "at-muted"))
  end
  bar = row(segmented(tracer, ["1" => "Tracer 1", "2" => "Tracer 2"]), DOM.span("Receive channel"), segmented(channel, CHANNELS))
  content = column(bar, DOM.div(figbox(fig; height = "calc(100vh - var(--chrome-h) - 128px)"); class = "at-viewport"), slot; gap = 10)
  return column(sidebyside(mpisettings(session, state, toasts), content), toast_area(toasts))
end

# The call that gives the image of the form, updated with every setting
function callview(form::RecoForm)
  text = Observable(script(form))
  foreach(e -> on(_ -> text[] = script(form), form.plan, e.path), form.entries)
  return DOM.pre(text; style = "margin: 0; white-space: pre-wrap; overflow-wrap: anywhere; font-size: 11px")
end

function recopage(session, ctx, step, layers, settings; kwargs...)
  state, toasts = demostate(ctx), Toasts()
  viewer = tomogramviewer(session, ctx, [state.layers[name] for name in layers]; state = state.view, kwargs...)
  forms = column(panel("Reconstruction", body(column(settings, runbutton("Reconstruct", step, toasts))); extra = status(step)))
  return column(sidebyside(forms, viewer), toast_area(toasts))
end

function ctrecopage(session, ctx)
  state = demostate(ctx)
  # Both forms stay in the page, the other one is hidden
  function show(name)
    form = state.forms[Symbol(name)]
    DOM.div(column(formview(session, form), callview(form)); style = map(p -> p == name ? "" : "display: none", state.ctplan))
  end
  plans = segmented(state.ctplan, ["fdk" => "FDK", "ossart" => "OS-SART"]; block = true)
  return recopage(session, ctx, state.ctreco, (:ct,), column(plans, show("fdk"), show("ossart")))
end

function mpirecopage(session, ctx)
  state = demostate(ctx)
  form = state.forms[:mpireco]
  # The heatmaps cover each other, so one tracer is shown at a time
  tracer = Observable(state.layers[:mpi1].visible[] ? "1" : "2")
  on(tracer) do t
    foreach(k -> state.layers[Symbol(:mpi, k)].visible[] = t == string(k), 1:2)
  end
  toolbar = [segmented(tracer, ["1" => "Tracer 1", "2" => "Tracer 2"])]
  return recopage(session, ctx, state.mpireco, (:mpi1, :mpi2), column(formview(session, form), callview(form)); toolbar)
end

# Brings both reconstructions and the overlay up to date
function overlaybutton(state, toasts)
  clicked = Observable(false)
  on(_ -> background(() -> update!(state.overlay), toasts), clicked)
  changed = map(|, state.ctreco.outdated, state.mpireco.outdated, state.overlay.outdated)
  text = map((running, changed) -> running ? "Running" : changed ? "Update" : "Up to date", state.overlay.running, changed)
  return button(text, clicked; class = "at-btn primary", ic = :play, title = "Run every step whose settings changed",
                disabled = state.overlay.running)
end

function overlaypage(session, ctx)
  state, toasts = demostate(ctx), Toasts()
  # Another resampling is fast, so it is shown at once if there are images
  on(state.resampling) do _
    state.ctreco.outdated[] || state.mpireco.outdated[] || background(() -> update!(state.overlay), toasts)
  end
  resampling = segmented(state.resampling, ["none" => "Original voxels", "linear" => "Linear", "cubic" => "Cubic"])
  toolbar = [DOM.div(resampling; title = "How the tracer images are resampled to the grid of the CT image"),
             overlaybutton(state, toasts)]
  layers = [state.layers[name] for name in (:overlayct, :overlay1, :overlay2)]
  return column(tomogramviewer(session, ctx, layers; state = state.view, toolbar), toast_area(toasts))
end

function displaypage(session, ctx)
  state, toasts = demostate(ctx), Toasts()
  layers(names...) = [state.layers[name] for name in names]
  views = [(SurfaceView(), layers(:treect, :tree1, :tree2)), (VolumeView(), layers(:overlayct, :overlay1, :overlay2))]
  bar = row(overlaybutton(state, toasts),
            DOM.span("Left the surfaces of the reconstructed images, right the overlay. Drag to rotate, scroll to zoom."; class = "at-muted"))
  return column(bar, viewfigure(session, ctx, views; state = state.view), toast_area(toasts); gap = 10)
end

"""
    demo_app(state = DemoState())

The app, with pages for the tree, its ornaments, the simulations with the system matrix, the reconstructions, the overlay and
the decorated tree.
"""
function demo_app(state = DemoState())
  # The state belongs to the app, so that it survives a reload of the page. Atelier.jl removes the listeners of a page when it
  # is closed. It must know the state before the page is built, or it also removes the listeners of the state.
  store = Dict{Symbol, Any}(:demo => state, :layers => collect(values(state.layers)))
  function page(id, group, title, lede, icon, build)
    inner = AtelierPage(id, group, title, lede, icon, build)
    context(ctx) = Atelier.ViewContext(store, ctx.cleanup, ctx.goto, ctx.theme, ctx.native, ctx.layout, ctx.active)
    return AtelierPage(id, group, title, lede, icon, (session, ctx) -> Atelier.build_tracked(inner, session, context(ctx)))
  end
  return AtelierApp([
      page("tree", "Tree", "Choose a tree", "The object of the CT scan.", :cube, treepage),
      page("ornaments", "Tree", "Ornaments", "Balls filled with two tracers, which only MPI sees.", :sun, ornamentpage),
      page("ctscan", "Simulation", "CT scan", "Cone-beam projections of the tree with photon noise.", :scan, ctscanpage),
      page("mpiscan", "Simulation", "MPI scan", "The voltage that the ornaments induce in the receive coils.", :wave, mpiscanpage),
      page("matrix", "Simulation", "System matrix", "The signal of a small sample at each position, for one frequency.",
           :grid, matrixpage),
      page("ctreco", "Reconstruction", "CT reconstruction", "The attenuation from the projections, with CTReco.jl.",
           :grid, ctrecopage),
      page("mpireco", "Reconstruction", "MPI reconstruction",
           "The concentration of both tracers over time, with MPIReco.jl.", :flask, mpirecopage),
      page("overlay", "Display", "Overlay", "The tracers on top of the CT image.", :compare, overlaypage),
      page("display", "Display", "Decorated tree", "The reconstructed tree and its ornaments, next to the overlay.", :play, displaypage)];
    title = "XReco Xmas Demo", subtitle = "CT and MPI of a Christmas tree", layout = :sidebar, keep_pages = 9,
    themes = [theme_christmas()], css = CHRISTMASCSS)
end

"Open the demo in a window. Returns when the window is closed."
run_demo(; kwargs...) = run_window(demo_app(); kwargs...)

"Serve the demo at `http://localhost:port`. Returns the server, `close` stops it."
serve_demo(; port = 8080) = serve(demo_app(); port)
