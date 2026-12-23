using XRecoDemo, Test
using XRecoDemo: AbstractImageReconstruction, Tomograms, CTReco
using XRecoDemo.RecoForms, XRecoDemo.Viewer
using XRecoDemo.Viewer: valueat, slice, bounds
using Tomograms: Tomogram, GridGeometry, AffineTransform, DefaultSpace
using AbstractImageReconstruction: RecoPlan
using CTReco: CT

@testset "Forms" begin
  plan = RecoPlan(CT(), "ossart"; recoSize = (8, 8, 8), iterations = 3)
  form = RecoForm(plan, "ossart", [FormEntry(:iterations, "solverParams.iterations"; limits = (1, 20)),
                                   FormEntry(:relaxation, "solverParams.relaxation")])
  form[:iterations] = 5
  @test plan.solverParams.iterations == 5
  @test form[:iterations] == 5
  @test_throws ArgumentError form[:iterations] = 21
  @test_throws ArgumentError form[:iteration] = 2
  @test_throws AbstractImageReconstruction.PlanError RecoForm(plan, "ossart", [FormEntry(:a, "solverParams.a")])
  @test_throws ArgumentError RecoForm(plan, "ossart", [FormEntry(:a, "solverParams"), FormEntry(:a, "projection")])

  saved = settings(form)
  form[:iterations] = 1
  @test apply!(form, [saved; "solverParams.old" => 1]) == ["solverParams.old"]
  @test form[:iterations] == 5
  @test occursin("iterations = 5", script(form))
  @test "solverParams.iterations" in map(e -> e.path, RecoForm(plan, "ossart").entries)
end

@testset "Viewer" begin
  data = reshape(Float32.(1:24), 2, 3, 4)
  v = PlacedVolume(data; spacing = (1, 2, 3), origin = (0, 0, 0))
  @test bounds(v, 2) == (-1, 5)
  @test valueat(v, (1, 2, 3), 1) == data[2, 2, 2]
  @test isnothing(valueat(v, (5, 0, 0), 1))
  @test slice(v, 3, 3.2, 1) == data[:, :, 2]
  @test size(slice(v, 1, 100, 1)) == (3, 4) && all(isnan, slice(v, 1, 100, 1))
  @test_throws ArgumentError PlacedVolume(zeros(2, 2))

  # The positions stay the same for a permutation of the axes, a reflection and a scaling
  grid = GridGeometry((2, 3, 4); spacing = (1, 2, 3), origin = (1, 2, 3))
  image = Tomogram(data, grid)
  t = AffineTransform([0 -10 0; 0 0 10; 10 0 0], [1, 2, 3]; source = DefaultSpace(), target = DefaultSpace())
  placed = place(image; transform = t)
  for i in CartesianIndices(data)
    @test valueat(placed, t(Tomograms.index_to_world(grid, Tuple(i))), 1) == data[i]
  end
  rotated = AffineTransform([cosd(30) -sind(30) 0; sind(30) cosd(30) 0; 0 0 1], [0, 0, 0]; source = DefaultSpace(), target = DefaultSpace())
  @test_throws ArgumentError place(image; transform = rotated)
end

@testset "Surface" begin
  r = [sqrt(x^2 + y^2 + z^2) for x in -10:10, y in -10:10, z in -10:10]
  v = PlacedVolume(max.(0, 8 .- r); spacing = (1, 1, 1))
  shape, values = XRecoDemo.Viewer.surface(v, 1, 3)
  points = XRecoDemo.Viewer.GeometryBasics.coordinates(shape)
  @test all(p -> isapprox(sqrt(sum(abs2, p)), 5; atol = 0.1), points)
  @test all(isapprox(5; atol = 0.2), values)
  @test all(((p, n),) -> sum(p .* n) > 4.8, zip(points, XRecoDemo.Viewer.GeometryBasics.normals(shape)))
  empty, values = XRecoDemo.Viewer.surface(v, 1, 100)
  @test length(values) == length(XRecoDemo.Viewer.GeometryBasics.coordinates(empty)) && all(iszero, values)
end

@testset "Linked cameras" begin
  Makie = XRecoDemo.Makie
  figure = Makie.Figure()
  scenes = [XRecoDemo.Viewer.scene3d(figure[1, k], ((-1.0, 1.0), (-1.0, 1.0), (-1.0, 1.0))) for k in 1:2]
  XRecoDemo.Viewer.linkcameras!(scenes...)
  eye(k) = scenes[k].scene.camera_controls.eyeposition[]
  for (from, to, position) in ((1, 2, (5, 0, 0)), (2, 1, (0, 6, 1)))
    Makie.update_cam!(scenes[from].scene, Makie.Vec3d(position), Makie.Vec3d(0), Makie.Vec3d(0, 0, 1))
    @test eye(to) == eye(from) == Makie.Vec3d(position)
  end
end

@testset "Demo" begin
  state = XRecoDemo.DemoState()
  # All pages are open before there is a result, and follow the steps
  steps = (state.scene, state.ctscan, state.mpiscan, state.ctreco, state.mpireco, state.overlay)
  listeners() = map(step -> length(step.result.listeners), steps)
  own = listeners()
  Atelier = XRecoDemo.Atelier
  app = XRecoDemo.demo_app(state)
  open = map(app.pages) do page
    ctx = Atelier.ViewContext(Dict{Symbol, Any}(), Function[], Atelier.Observable(page.id), Atelier.Observable(first(app.themes)),
                              false, :sidebar, Atelier.Observable(true))
    Atelier.build_tracked(page, Atelier.Bonito.Session(), ctx)
    ctx
  end
  @test all(listeners() .>= own) && listeners() != own
  XRecoDemo.update!(state.ctreco)
  XRecoDemo.update!(state.mpireco)
  # Closed pages leave only the listeners of the state
  foreach(ctx -> foreach(f -> f(), ctx.cleanup), open)
  @test listeners() == own
  @test !state.ctreco.outdated[] && !state.mpireco.outdated[]
  scene = state.scene.result[].scene
  at(name, o, frame) = valueat(state.layers[name].volume[], XRecoDemo.center(scene, o), frame)
  for o in scene.ornaments
    peak = argmax(XRecoDemo.concentration(scene, o))
    values = [at(name, o, peak) for name in (:mpi1, :mpi2)]
    # Each tracer is found in its own image
    @test values[o.tracer] > 0.08 && values[3 - o.tracer] < 0.3 * values[o.tracer]
  end
  # CT shows the tree with both densities and no ornaments
  ct(p) = valueat(state.layers[:ct].volume[], p, 1)
  @test ct((0, 0, -8)) ≈ 0.015 atol = 0.002
  # The stump reaches into the greenery
  @test ct((0, 0, -17)) ≈ 0.04 atol = 0.006
  @test ct((0, 0, -23)) ≈ 0.04 atol = 0.006
  @test ct((-20, -8, -10)) ≈ 0 atol = 0.002
  # The resampled tracers have the grid of the CT image and stay at their place
  XRecoDemo.update!(state.overlay)
  @test size(state.layers[:overlay1].volume[].data)[1:3] == size(state.layers[:overlayct].volume[].data)[1:3]
  o = scene.ornaments[1]
  @test at(:overlay1, o, argmax(XRecoDemo.concentration(scene, o))) > 0.2
  state.resampling[] = "none"
  @test state.overlay.outdated[] && !state.ctreco.outdated[]

  state.forms[:ctscan][:views] = 90
  @test state.ctreco.outdated[] && !state.mpireco.outdated[]
  state.forms[:ornaments][:frames] = 6
  @test state.mpireco.outdated[]

  # Other pulses of the ornaments change MPI and not the grid
  XRecoDemo.update!(state.scene)
  state.forms[:ornaments].plan.ornaments = XRecoDemo.twinkle(scene.ornaments)
  @test state.scene.outdated[]
  @test XRecoDemo.update!(state.scene).scene.ornaments[2].pulses == 2
end

@testset "MPI scan" begin
  scene = XRecoDemo.SceneParameters(; frames = 2)
  scan = XRecoDemo.simulate(XRecoDemo.MPISimulation(; noise = 0.0), scene)
  # The signal is the system matrix times the concentration
  grid = Tomograms.transform_geometry(XRecoDemo.MPI_GRID, XRecoDemo.MPI_TO_CT)
  image = reduce(vcat, [reshape(XRecoDemo.tracerimage(scene, grid, tracer), :, 2) for tracer in 1:2])
  @test XRecoDemo.selecteddata(scan) ≈ scan.S * image rtol = 1e-3
  @test length(XRecoDemo.voltage(scan, 1, 1)) == XRecoDemo.NUMSAMPLES
  rows = XRecoDemo.components(scan, 2, 1)
  strengths = [sum(abs2, XRecoDemo.pattern(scan, row, 1)) for row in rows]
  @test issorted(strengths; rev = true)
  fx, fy, fz = XRecoDemo.CYCLE .÷ XRecoDemo.DIVIDERS
  @test XRecoDemo.mixingorders(3fx) == (3, 0, 0)
  @test XRecoDemo.mixingorders(2fx + fz) == (2, 0, 1)
end
