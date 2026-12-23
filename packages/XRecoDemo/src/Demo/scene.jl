# The scene: a small Christmas tree with ornaments, in the coordinates of the CT scanner. Lengths in mm, `z` points up.

"""
    Ornament(angle, height, radius, tracer, pulses, start)

A ball that hangs on the tree, filled with the tracer of the number `tracer`; 0 is an ornament that is not there. `angle` is
its direction from the axis of the tree in degrees, with -90 at the front, and `height` and `radius` are in mm. Its
concentration pulses `pulses` times during the scan, and `start` is where in a pulse it begins, from 0 to 1.
"""
struct Ornament
  angle::Float64
  height::Float64
  radius::Float64
  tracer::Int
  pulses::Int
  start::Float64
end
Ornament(o::Ornament; tracer = o.tracer, pulses = o.pulses, start = o.start) =
  Ornament(o.angle, o.height, o.radius, tracer, pulses, start)

"""
    SceneParameters(; layers = 3, width = 40.0, stumpwidth = 6.0, greenery = 0.015, stump = 0.04, frames = 16,
                    amplitude = 0.45, radiusscale = 1.0, ornaments)

The tree, which only CT sees, and its ornaments, which only MPI sees. The concentration in an ornament is
`0.55 + amplitude * sin(2 pi * (pulses * frame / frames + start))`, with the `pulses` and the `start` of the ornament.
"""
@parameter struct SceneParameters <: AbstractImageReconstructionParameters
  "Layers of branches"
  layers::Int = 3
  "Width of the tree at the lowest branches in mm"
  width::Float64 = 40.0
  "Width of the stump in mm"
  stumpwidth::Float64 = 6.0
  "Attenuation of the greenery in 1/mm. Water has about 0.02."
  greenery::Float64 = 0.015
  "Attenuation of the stump in 1/mm. Water has about 0.02."
  stump::Float64 = 0.04
  "Frames of the MPI scan"
  frames::Int = 16
  "Strength of the pulse"
  amplitude::Float64 = 0.45
  "Scaling of the radius of the ornaments"
  radiusscale::Float64 = 1.0
  ornaments::Vector{Ornament} = wave(ORNAMENTS)

  @validate begin
    @assert layers > 0 "the tree needs at least one layer"
    @assert width > 0 && stumpwidth > 0 "the tree and its stump need a positive width"
    @assert greenery >= 0 && stump >= 0 "an attenuation is not negative"
    @assert frames > 0 "at least one frame is needed"
    @assert 0 <= amplitude <= 0.55 "the strength of the pulse lies between 0 and 0.55"
  end
end

const ORNAMENTS = [Ornament(-150, -16, 3.4, 1, 1, 0), Ornament(-90, -17, 3.4, 2, 1, 0), Ornament(-30, -16, 3.4, 1, 1, 0),
                   Ornament(40, -15.5, 3.2, 2, 1, 0), Ornament(130, -15, 3.2, 1, 1, 0), Ornament(-160, -3, 3.2, 2, 1, 0),
                   Ornament(-90, -4, 3.2, 1, 1, 0), Ornament(-20, -3, 3.2, 2, 1, 0), Ornament(80, -2, 3, 1, 1, 0),
                   Ornament(-140, 8.5, 3, 1, 1, 0), Ornament(-40, 8, 3, 2, 1, 0), Ornament(0, 20, 3, 1, 1, 0)]

# Pulses to choose from. The wave climbs the tree.
wave(ornaments) = [Ornament(o; pulses = 1, start = round(mod((BOTTOM - o.height) / (TOP - BOTTOM), 1); digits = 2)) for o in ornaments]
together(ornaments) = [Ornament(o; pulses = 1, start = 0) for o in ornaments]
inturn(ornaments) = [Ornament(o; pulses = 1, start = o.tracer == 2 ? 0.5 : 0) for o in ornaments]
twinkle(ornaments) = [Ornament(o; pulses = mod1(k, 3), start = mod(0.35k, 1)) for (k, o) in enumerate(ornaments)]
const PULSES = ["Wave" => wave, "Twinkle" => twinkle, "In turn" => inturn, "Together" => together]

# The greenery reaches from BOTTOM to TOP, the stump from below it into the lowest branches
const BOTTOM, TOP = -20.0, 21.0
const STUMPBOTTOM, STUMPTOP = -26.0, -14.0
# The tree is flat along `y`
const DEPTH = 0.55
# Region of the scene that the images show, in mm
const SCENE_FOV = (48.0, 28.0, 56.0)

# The layers are cones on top of each other, each reaches into the next one
function ingreenery(s::SceneParameters, x, y, z)
  r = hypot(x, y / DEPTH)
  step = 38 / s.layers
  return any(0:(s.layers - 1)) do k
    base = BOTTOM + k * step
    height = min(1.9 * step, TOP - base)
    base <= z < base + height && r < s.width / 2 * (1 - k / (s.layers + 1)) * (1 - (z - base) / height)
  end
end

"The attenuation in 1/mm at a point"
function attenuation(s::SceneParameters, x, y, z)
  STUMPBOTTOM < z < STUMPTOP && hypot(x, y) < s.stumpwidth / 2 && return Float32(s.stump)
  return ingreenery(s, x, y, z) ? Float32(s.greenery) : 0.0f0
end

"The center of an ornament in mm, just inside the tips of the branches"
function center(s::SceneParameters, o::Ornament)
  r = 0.85 * s.width / 2 * (TOP - o.height) / (TOP - BOTTOM)
  return (r * cosd(o.angle), DEPTH * r * sind(o.angle), o.height)
end

"The concentration in an ornament in each frame"
concentration(s::SceneParameters, o::Ornament) =
  [Float32(0.55 + s.amplitude * sin(2pi * (o.pulses * (frame - 1) / s.frames + o.start))) for frame in 1:s.frames]

"The fraction of each voxel of `grid`, positions in mm in the CT scanner, that an ornament fills"
function filling(s::SceneParameters, grid::GridGeometry{3}, o::Ornament; oversample = 3)
  middle, radius = center(s, o), s.radiusscale * o.radius
  distance(p) = norm(Tuple(p) .- middle)
  steps = ((1:oversample) .- (oversample + 1) / 2) ./ oversample
  return map(CartesianIndices(size(grid))) do i
    # Most voxels are too far away
    distance(index_to_world(grid, Tuple(i))) > radius + norm(Tomograms.spacing(grid)) && return 0.0f0
    count(shift -> distance(index_to_world(grid, Tuple(i) .+ shift)) < radius, Iterators.product(steps, steps, steps)) /
      Float32(oversample^3)
  end
end

"The concentration of `tracer` in each voxel of `grid` and each frame"
function tracerimage(s::SceneParameters, grid::GridGeometry{3}, tracer)
  image = zeros(Float32, size(grid)..., s.frames)
  for o in s.ornaments
    o.tracer == tracer && (image .+= filling(s, grid, o) .* reshape(concentration(s, o), 1, 1, 1, :))
  end
  return image
end
