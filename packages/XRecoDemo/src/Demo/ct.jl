# The CT scan of the scene, by forward projection

"""
    CTSimulation(; views = 180, photons = 1e5, du = 1.0)

A circular cone-beam scan of the scene: `views` over one turn, `photons` per detector cell without an object and cells of
`du` mm.
"""
@parameter struct CTSimulation <: AbstractImageReconstructionParameters
  "Projections over one turn"
  views::Int = 180
  "Photons per detector cell without the object. Fewer photons give more noise."
  photons::Float64 = 1e5
  "Width of a detector cell in mm"
  du::Float64 = 1.0

  @validate begin
    @assert views > 0 "at least one view is needed"
    @assert photons > 0 "the number of photons must be positive"
    @assert du > 0 "the detector cells need a positive width"
  end
end

function simulate(params::CTSimulation, scene::SceneParameters)
  # A finer grid than that of the reconstructions
  grid = GridGeometry(round.(Int, SCENE_FOV ./ 0.35); spacing = (0.35, 0.35, 0.35), center = (0, 0, 0))
  image = map(i -> attenuation(scene, index_to_world(grid, Tuple(i))...), CartesianIndices(size(grid)))
  nu, nv = ceil(Int, 116 / params.du), ceil(Int, 124 / params.du)
  geometry = circular_cone_beam(; angles = range(0, 2pi, params.views + 1)[1:(end - 1)], dso = 200, dsd = 400, nu, nv,
                                params.du)
  lines = JosephProjector(grid, geometry) * image
  # Photon noise, as a normal distribution with the variance of the counts
  rng = Xoshiro(1)
  counts = map(p -> (n = Float32(params.photons) * exp(-p); max(n + sqrt(n) * randn(rng, Float32), 1.0f0)), lines)
  return CTScan(counts, geometry; kind = Intensities(), flatfield = fill(Float32(params.photons), nu, nv))
end
