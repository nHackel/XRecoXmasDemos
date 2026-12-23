# Page lifetime test with a heavy page (widgets on stored observables, a Makie figure, an
# oscilloscope with a live loop, a BonitoWidgets workspace with a figure and a stored
# arrangement) and a light page, switched in one browser session:
#
# 1. With `keep_pages = 1` every switch drops the other page; over 40 rounds nothing may
#    accumulate: listeners on stored observables, objects in the Bonito session, figures of
#    dropped pages, Julia heap.
# 2. With the default the heavy page is built once and stays; its live loop is idle while the
#    light page is shown.
#
#     julia --project=examples test/browser/leak.jl        (needs Chrome and Node.js)
using Atelier, WGLMakie, Test
using Atelier: DOM, Observable, Bonito
const Observables = Bonito.Observables

const SESSION = Ref{Any}(nothing)
const STORE = Ref{Any}(nothing)
const FIGS = WeakRef[]
const BUILDS = Ref(0)
const TICKS = Ref(0)

function heavy(session, ctx)
    SESSION[] = session; STORE[] = ctx.store; BUILDS[] += 1
    k = get!(() -> Observable(3), ctx.store, :k)
    rows = get!(() -> Observable([(x = i, y = string(i)) for i in 1:50]), ctx.store, :rows)
    node = get!(() -> Observable("a"), ctx.store, :node)
    on(v -> nothing, k)
    fig = with_theme(makie_theme(ctx.theme[])) do
        f = Figure(); lines(f[1, 1], map(k -> sin.(k .* (0:0.05:2π)), k)); f
    end
    push!(FIGS, WeakRef(fig))
    wsfig = with_theme(makie_theme(ctx.theme[])) do
        f = Figure(); heatmap(f[1, 1], map(k -> [sin(k * x / 9) * cos(y / 7) for x in 1:40, y in 1:40], k)); f
    end
    push!(FIGS, WeakRef(wsfig))
    arrangement = get!(() -> Observable(workspacelayout(hsplit(tabgroup("a"), tabgroup("b")))), ctx.store, :arrangement)
    ws = Workspace([Panel("a", DOM.p("controls"); label = "A"),
                    Panel("b", figbox(wsfig; height = "100%", minheight = "0"); label = "B")]; layout = arrangement)
    buf = Observable(zeros(1000))
    live_loop(() -> (TICKS[] += 1; buf[] = randn(1000)), session, ctx, 0.1)
    return column(row(slider(session, k, 1:1:8), knob(k; min = 1, max = 8, step = 1),
                      numberinput(session, k; min = 1, max = 8)),
                  datatable(rows, [Column("X", r -> r.x), Column("Y", r -> r.y)]),
                  tree([TreeNode("a", "A"; children = [TreeNode("b", "B")])], node),
                  keymap(session, "Mod+K" => () -> nothing),
                  figbox(fig; height = "300px"), scope(session, ctx, buf; fs = 1e5, height = "250px"),
                  DOM.div(ws; style = "height: 300px"))
end

pages = [AtelierPage("heavy", "T", "Heavy", "", :grid, heavy),
         AtelierPage("light", "T", "Light", "", :file, (s, c) -> DOM.p("light"))]

function snapshot()
    GC.gc(); GC.gc()
    s, st = SESSION[], STORE[]
    return (objects = length(s.session_objects),
            listeners = sum(length(Observables.listeners(st[x])) for x in (:k, :rows, :node, :arrangement)),
            figures = count(w -> w.value !== nothing, FIGS),
            heap = Base.gc_live_bytes() / 2^20)
end

"""Serve `app`, drive it through `batches` of rounds, call `at(i)` after batch `i` and `on_light()` at the end."""
function drive(app, batches; at = i -> nothing, on_light = () -> nothing)
    dir = mktempdir()
    port = Atelier.free_port()
    server = serve(app; port)
    driver = joinpath(@__DIR__, "leak_driver.mjs")
    proc = run(Cmd(`node $driver http://127.0.0.1:$port/ $batches $dir`; dir = @__DIR__); wait = false)
    waitfor(f) = (t = time(); while !isfile(joinpath(dir, f)); time() - t > 600 && error("driver timed out"); sleep(0.2); end)
    for i in eachindex(batches)
        waitfor("batch-$(i - 1).done"); at(i); touch(joinpath(dir, "batch-$(i - 1).go"))
    end
    waitfor("light.done"); on_light(); touch(joinpath(dir, "light.go"))
    wait(proc); close(server)
end

snaps = Any[]
drive(AtelierApp(pages; title = "Leak test", keep_pages = 1), [10, 30]; at = i -> push!(snaps, snapshot()))
a, b = snaps
println("dropping every page, after 10 rounds: ", a, "\nafter 40 rounds: ", b)
@testset "no accumulation when pages are dropped" begin
    @test b.objects == a.objects
    @test b.listeners == a.listeners
    @test b.figures <= 4                     # two of the shown page, two of the page Bonito keeps for a render
    @test b.heap - a.heap < 25               # MB over 30 further switches
end

BUILDS[] = 0
idle = Ref(-1)
drive(AtelierApp(pages; title = "Keep test"), [10];
      on_light = () -> (sleep(0.5); t = TICKS[]; sleep(2); idle[] = TICKS[] - t))
println("keeping pages: $(BUILDS[]) build(s) of the heavy page, $(idle[]) live tick(s) in 2 s while hidden")
@testset "pages stay and pause while hidden" begin
    @test BUILDS[] == 1
    @test idle[] == 0
end
