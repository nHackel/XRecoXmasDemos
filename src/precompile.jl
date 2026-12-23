# An app with the common widgets, a scope and a Makie figure, served once through the path a window or
# browser takes, so the first display of an Atelier app does not compile. A computer can switch
# this off with the preference `precompile_workloads = false` of Atelier (PrecompileTools).
using PrecompileTools: @setup_workload, @compile_workload

# Figures shown with `figbox`, and bodies of `live_loop`s, while `precompile_app` runs; `nothing` otherwise.
const WORKLOAD_FIGURES = Ref{Union{Nothing, Vector{Any}}}(nothing)
const WORKLOAD_LOOPS = Ref{Union{Nothing, Vector{Any}}}(nothing)

"""
    precompile_app(app::AtelierApp; steps = 0, before_step = () -> nothing)

Serve every page of `app` once without a browser, run the bodies of the pages' `live_loop`s `steps`
times (`before_step()` before each round, e.g. to wait for new data), then serialize each figure the
pages show with `figbox`. For the `@compile_workload` of a package with an Atelier app: while
precompiling, `live_loop` starts no task, and WGLMakie serializes a scene only after a browser round
trip, so without this the live updates and the figures' plot types compile on first use.
A failure only means less is compiled: it is logged at debug level and never thrown.
"""
function precompile_app(app::AtelierApp; steps::Integer = 0, before_step = () -> nothing)
    figures = WORKLOAD_FIGURES[] = Any[]
    loops = WORKLOAD_LOOPS[] = Any[]
    try
        for p in app.pages
            Bonito.serve_workload(app_view(app, p.id))
        end
        for _ in 1:steps
            before_step()
            for f in loops
                try
                    f()
                catch e
                    @debug "precompile_app: live loop" exception = (e, catch_backtrace())
                end
            end
        end
        for fig in figures
            Makie.second_resolve(fig, :wgl_renderobject)
            WGLMakie.serialize_scene(Makie.get_scene(fig))
        end
    catch e
        @debug "precompile_app" exception = (e, catch_backtrace())
    finally
        WORKLOAD_FIGURES[] = nothing
        WORKLOAD_LOOPS[] = nothing
    end
    return nothing
end

@setup_workload begin
    function workload_widgets(session, ctx)
        x = Observable(1.0); k = Observable(3); s = Observable("a"); b = Observable(true); t = Observable(""); go = Observable(false)
        lo, hi = Observable(2), Observable(8)
        signal = Observable(sin.(range(0, 20; length = 2000)))
        fig = with_theme(makie_theme(ctx.theme[])) do
            f = Figure()
            lines!(Axis(f[1, 1]), 1:10, cumsum(ones(10)))
            heatmap!(Axis(f[1, 2]), [sin(i / 3) * cos(j / 4) for i in 1:8, j in 1:8])
            f
        end
        return column(
            grid(panel("Inputs", body(
                     field("Number", numberinput(session, x; min = 0, max = 10, unit = "V")),
                     field("Slider", slider(session, k, 1:1:10); value = k),
                     field("Range", range_slider(session, lo, hi, 0:1:10)),
                     field("Segmented", segmented(s, ["a" => "A", "b" => "B"])),
                     field("Select", select(session, s, ["a" => "A", "b" => "B"])),
                     radio(s, ["a" => "A", "b" => "B"]), checkbox(b, "Check"), switch(b, "Switch"),
                     field("Text", textinput(t; placeholder = "…")),
                     row(button("Go", go; ic = :play), chip("ok", "ok"), hovertip(icon(:warn), "Tooltip")))),
                 panel("Instruments", body(row(knob(x; min = 0, max = 10), gauge(x; min = 0, max = 10), lamp("ok", "Ready"),
                                               readout(x; unit = "V"), levelmeter(Observable(0.4))))),
                 panel("Data", body(tabs(["A" => kv([("Key", "Value")]), "B" => DOM.p("B")]),
                                    datatable(Observable([(name = "a", n = 1), (name = "b", n = 2)]),
                                              [Column("Name", r -> r.name), Column("n", r -> string(r.n))])))),
            scope(session, ctx, signal; fs = 1000.0, label = "RX"),
            figbox(fig; height = "300px"),
            modal(Observable(false), "Dialog", DOM.p("Text")), toast_area(Toasts()))
    end
    @compile_workload begin
        app = AtelierApp([AtelierPage("widgets", "Group", "Widgets", "Common widgets.", :grid, workload_widgets),
                          AtelierPage("plain", "Group", "Plain", "A plain page.", :file,
                                      (session, ctx) -> panel("Panel", body(DOM.p("Text"))))];
                         title = "precompile", layout = :activitybar, unified_toolbar = true,
                         themes = [theme_neutral(), theme_uzl(), theme_tuhh(), theme_imte()], log = LogBuffer(),
                         toolbar = (session, ctx) -> row(button("Toolbar", Observable(false))))
        precompile_app(app; steps = 2)
    end
end
