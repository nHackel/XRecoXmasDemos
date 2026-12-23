# The steps of the demo and what they need. A changed setting marks its step and all later ones as outdated.

"""
    Step(compute, inputs = Step[])

A step with a result. `compute(results...)` gets the results of `inputs`, which are updated first if they are outdated.
"""
struct Step
  compute::Function
  inputs::Vector{Step}
  outputs::Vector{Step}
  result::Observable{Any}
  outdated::Observable{Bool}
  running::Observable{Bool}
  lock::ReentrantLock
  function Step(compute, inputs = Step[])
    step = new(compute, inputs, Step[], Observable{Any}(nothing), Observable(true), Observable(false), ReentrantLock())
    foreach(input -> push!(input.outputs, step), inputs)
    return step
  end
end

function outdate!(step::Step)
  step.outdated[] = true
  foreach(outdate!, step.outputs)
end

"Bring `step` up to date. The computation runs on another thread, so that the window stays responsive."
function update!(step::Step)
  lock(step.lock) do
    step.outdated[] || return
    step.running[] = true
    try
      foreach(update!, step.inputs)
      results = map(input -> input.result[], step.inputs)
      # Settings that change from here on make the step outdated again
      step.outdated[] = false
      step.result[] = fetch(Threads.@spawn step.compute(results...))
    catch e
      step.outdated[] = true
      rethrow(e isa TaskFailedException ? e.task.exception : e)
    finally
      step.running[] = false
    end
  end
  return step.result[]
end

"Mark `step` as outdated whenever a setting of `form` changes"
follow!(step::Step, form::RecoForm) = foreach(e -> on(_ -> outdate!(step), form.plan, e.path), form.entries)

struct DemoState
  forms::Dict{Symbol, RecoForm}
  ctplan::Observable{String}
  resampling::Observable{String}
  scene::Step
  ctscan::Step
  mpiscan::Step
  ctreco::Step
  mpireco::Step
  overlay::Step
  layers::Dict{Symbol, Layer}
  view::ViewerState
end

const VOXELSIZES = ["1 mm" => (48, 28, 56), "0.7 mm" => (68, 40, 80), "0.5 mm" => (96, 56, 112)]
gridentry(prefix) = FormEntry(:recoSize, prefix * "grid.recoSize"; label = "Voxel size", choices = VOXELSIZES,
                              help = "Smaller voxels show thinner shells and take longer.")

# Trees to choose from
const TREES = ["Classic" => (layers = 3, width = 40.0, stumpwidth = 6.0), "Slim" => (layers = 5, width = 28.0, stumpwidth = 4.0),
               "Bushy" => (layers = 2, width = 44.0, stumpwidth = 10.0), "Cone" => (layers = 1, width = 36.0, stumpwidth = 8.0)]

# Two forms for the parameters of the scene
function treeform(plan)
  densities = ["Light" => 0.008, "Normal" => 0.015, "Dense" => 0.025, "Very dense" => 0.04, "Bone" => 0.06]
  return RecoForm(plan, "tree", [
    FormEntry(:layers; label = "Layers of branches", limits = (1, 6)),
    FormEntry(:width; label = "Width of the tree", unit = "mm", limits = (20, 44), step = 2),
    FormEntry(:stumpwidth; label = "Width of the stump", unit = "mm", limits = (2, 16), step = 1),
    FormEntry(:greenery; label = "Density of the greenery", choices = densities),
    FormEntry(:stump; label = "Density of the stump", choices = densities)])
end
function ornamentform(plan)
  return RecoForm(plan, "ornaments", [
    FormEntry(:amplitude; label = "Strength of the pulse", limits = (0, 0.55), step = 0.05),
    FormEntry(:frames; label = "Frames", limits = (1, 32)),
    FormEntry(:radiusscale; label = "Size of the ornaments", limits = (0.6, 1.3), step = 0.05)])
end

function ctscanform()
  plan = toPlan(CTSimulation())
  return RecoForm(plan, "CT scan", [
    FormEntry(:views; label = "Projections", limits = (10, 360), step = 10),
    FormEntry(:photons; label = "Photons per cell", choices = ["1,000" => 1e3, "10,000" => 1e4, "100,000" => 1e5, "1,000,000" => 1e6]),
    FormEntry(:du; label = "Detector cell", unit = "mm", limits = (0.8, 4), step = 0.2)])
end

function mpiscanform()
  plan = toPlan(MPISimulation())
  cores = ["$d nm" => Float64(d) for d in (18, 20, 22, 24, 26, 28)]
  return RecoForm(plan, "MPI scan", [
    FormEntry(:core1; label = "Core of tracer 1", choices = cores),
    FormEntry(:core2; label = "Core of tracer 2", choices = cores),
    FormEntry(:relaxation1; label = "Relaxation of tracer 1", unit = "µs", limits = (0, 10), step = 0.5),
    FormEntry(:relaxation2; label = "Relaxation of tracer 2", unit = "µs", limits = (0, 10), step = 0.5),
    FormEntry(:noise; label = "Noise", unit = "%", limits = (0, 10), step = 0.1)])
end

function fdkform()
  plan = RecoPlan(CT(), "fdk"; recoSize = (68, 40, 80), fov = SCENE_FOV, center = (0, 0, 0), window = :hann, cutoff = 1.0)
  windows = ["Hann" => :hann, "Hamming" => :hamming, "Cosine" => :cosine, "Shepp-Logan" => :shepplogan, "None" => :ramp]
  return RecoForm(plan, "fdk", [
    gridentry("reconstruction."),
    FormEntry(:window, "reconstruction.window"; label = "Window of the filter", choices = windows,
              help = "Hann gives the smoothest image, no window the sharpest and noisiest."),
    FormEntry(:cutoff, "reconstruction.cutoff"; label = "Cutoff", limits = (0.1, 1), step = 0.1,
              help = "The highest frequency that is kept, as a fraction of the highest one of the detector.")])
end

function ossartform()
  plan = RecoPlan(CT(), "ossart"; recoSize = (68, 40, 80), fov = SCENE_FOV, center = (0, 0, 0), iterations = 3,
                  relaxation = 1.0, constraints = [PositiveProjection()])
  return RecoForm(plan, "ossart", [
    gridentry("projection.projection."),
    FormEntry(:iterations, "solverParams.iterations"; label = "Iterations", limits = (1, 20),
              help = "Passes through all projections"),
    FormEntry(:subsets, "projection.subsets"; label = "Subsets", limits = (1, 20),
              help = "Each update uses one subset of the projections. More subsets converge in fewer iterations."),
    FormEntry(:relaxation, "solverParams.relaxation"; label = "Relaxation", limits = (0.1, 1.9), step = 0.1,
              help = "The size of an update. Smaller values suppress noise."),
    FormEntry(:constraints, "solverParams.regParams.constraints"; label = "Values",
              choices = ["Not negative" => [PositiveProjection()], "Any" => []])])
end

function lowlevelform()
  plan = RecoPlan(MPI(), "LowLevel"; iterations = 20, penalties = L2(1f-2), solver = Kaczmarz)
  weights = ["None" => L2(0f0), "0.001" => L2(1f-3), "0.01" => L2(1f-2), "0.1" => L2(1f-1), "1" => L2(1f0)]
  return RecoForm(plan, "LowLevel", [
    FormEntry(:iterations, "reco.iterations"; label = "Iterations", limits = (1, 100)),
    FormEntry(:penalties, "reco.regParams.penalties"; label = "Tikhonov regularization", choices = weights,
              help = "Larger weights give a smoother image with less noise and smaller values."),
    FormEntry(:solver, "reco.solver"; label = "Solver", choices = ["Kaczmarz" => Kaczmarz, "CGNR" => CGNR])])
end

# The scene as images: the attenuation, and the concentration of both tracers over the frames
function sceneimages(scene::SceneParameters)
  grid(step) = GridGeometry(round.(Int, SCENE_FOV ./ step); spacing = (step, step, step), center = (0, 0, 0))
  volume(image, g) = PlacedVolume(image; spacing = Tuple(Tomograms.spacing(g)), origin = Tuple(Tomograms.origin(g)))
  fine, coarse = grid(0.5), grid(1.0)
  anatomy = map(i -> attenuation(scene, index_to_world(fine, Tuple(i))...), CartesianIndices(size(fine)))
  tracers = map((1, 2)) do tracer
    volume(tracerimage(scene, coarse, tracer), coarse)
  end
  return (volume(anatomy, fine), tracers...)
end

# The tracer images for the overlay: with their own voxels, or resampled to the grid of the CT image
onctgrid(::Val{:none}, mpi, ct) = [place(mpi; transform = MPI_TO_CT, contrast) for contrast in 1:2]
onctgrid(::Val{:linear}, mpi, ct) = onctgrid(LinearResampler(), mpi, ct)
onctgrid(::Val{:cubic}, mpi, ct) = onctgrid(BSplineResampler(3), mpi, ct)
function onctgrid(resampler::Tomograms.AbstractResampler, mpi, ct)
  image = resample(resampler, mpi, geometry(ct), inv(MPI_TO_CT))
  return [place(image; contrast) for contrast in 1:2]
end

function DemoState()
  sceneplan = toPlan(SceneParameters())
  forms = Dict{Symbol, RecoForm}(:tree => treeform(sceneplan), :ornaments => ornamentform(sceneplan), :ctscan => ctscanform(), :mpiscan => mpiscanform(),
                                 :fdk => fdkform(), :ossart => ossartform(), :mpireco => lowlevelform())
  ctplan = Observable("fdk")
  scene = Step() do
    parameters = build(sceneplan)
    (; scene = parameters, images = sceneimages(parameters))
  end
  ctscan = Step(s -> simulate(build(forms[:ctscan].plan), s.scene), [scene])
  mpiscan = Step(s -> simulate(build(forms[:mpiscan].plan), s.scene), [scene])
  ctreco = Step(data -> reconstruct(build(forms[Symbol(ctplan[])].plan), data), [ctscan])
  mpireco = Step([mpiscan]) do scan
    plan = forms[:mpireco].plan
    setAll!(plan; scan.S, scan.grid)
    reconstruct(build(plan), selecteddata(scan))
  end
  resampling = Observable("linear")
  overlay = Step((ct, mpi) -> (ct, onctgrid(Val(Symbol(resampling[])), mpi, ct)...), [ctreco, mpireco])
  foreach(((step, form),) -> follow!(step, forms[form]),
          (scene => :tree, scene => :ornaments, ctscan => :ctscan, mpiscan => :mpiscan, ctreco => :fdk, ctreco => :ossart, mpireco => :mpireco))
  on(_ -> outdate!(scene), sceneplan, "ornaments")
  on(_ -> outdate!(ctreco), ctplan)
  on(_ -> outdate!(overlay), resampling)

  # Layers start with an empty image, so that a viewer can be shown before there is a result
  empty = PlacedVolume(zeros(Float32, 24, 14, 28); spacing = (2, 2, 2))
  anatomy(name; kwargs...) = Layer(name, empty; kwargs...)
  tracer(k; kwargs...) = Layer("Tracer $k", empty; color = (:red, :gold)[k], kwargs...)
  colored(k) = tracer(k; colormap = (REDS, GOLDS)[k], threshold = 0.25, opacity = 0.9)
  ball(k) = tracer(k; colormap = (REDS, GOLDS)[k], threshold = 0.28, brightest = 0.7)
  layers = Dict(:scene => anatomy("Tree"; colormap = XMAS), :scene1 => colored(1), :scene2 => colored(2), :ct => anatomy("CT"),
                :mpi1 => tracer(1; colormap = :viridis), :mpi2 => tracer(2; colormap = :viridis),
                :overlayct => anatomy("CT"), :overlay1 => colored(1), :overlay2 => colored(2),
                :treect => anatomy("Tree"; colormap = XMAS), :tree1 => ball(1), :tree2 => ball(2))
  # One tracer at a time, since the heatmaps cover each other
  layers[:mpi2].visible[] = false
  on(scene.result) do r
    foreach((name, image) -> layers[name].volume[] = image, (:scene, :scene1, :scene2), r.images)
  end
  on(ctreco.result) do image
    layers[:ct].volume[] = place(image)
  end
  on(mpireco.result) do image
    for contrast in 1:2
      layers[Symbol(:mpi, contrast)].volume[] = place(image; transform = MPI_TO_CT, contrast)
    end
  end
  on(overlay.result) do (ct, tracers...)
    volumes = (place(ct), tracers...)
    for names in ((:overlayct, :overlay1, :overlay2), (:treect, :tree1, :tree2))
      foreach((name, volume) -> layers[name].volume[] = volume, names, volumes)
    end
  end
  # Through the ornament at the front
  view = ViewerState(; position = (0, -4, -4))
  return DemoState(forms, ctplan, resampling, scene, ctscan, mpiscan, ctreco, mpireco, overlay, layers, view)
end
