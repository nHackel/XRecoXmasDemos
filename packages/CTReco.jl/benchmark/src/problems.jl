# Benchmark problems, shared by all workers: image geometry, projection geometry and a phantom.
# Generated deterministically, so every worker process sees the same problem.

using CTOperators, LinearAlgebra
using ImagePhantoms: ellipsoid, phantom
using Tomograms: axiscoords

struct Problem
  name::String
  image::GridGeometry
  geometry::AbstractProjectionGeometry
end

# A full circular scan with a flat detector, 360 views, 256 x 128 cells of 2 mm (1 mm at the axis),
# the source 500 mm from the axis, a volume of 128³ voxels of 1 mm. Sinograms.jl's
# CtFanFlat(; ns=256, nt=128, ds=2, dt=2, na=360, dsd=1000, dod=500) is the same geometry (checked
# by its adapter).
fdk_volume() = GridGeometry((128, 128, 128); spacing=(1.0f0, 1.0f0, 1.0f0), center=(0.0f0, 0.0f0, 0.0f0))
fdk_scan() = circular_cone_beam(; angles=range(0, 2pi, 361)[1:360], dso=500, dsd=1000, nu=256, nv=128, du=2.0)

const PROBLEMS = Dict("fdk128" => () -> Problem("fdk128", fdk_volume(), fdk_scan()))

# Three ellipsoids inside the volume (radius n/2): body, an inner structure, a small dense insert.
function phantom_objects(n)
  r = n / 2
  [ellipsoid((0.0, 0.0, 0.0), (0.8r, 0.65r, 0.85r), (0.0, 0.0, 0.0), 1.0),
   ellipsoid((0.2r, -0.1r, 0.1r), (0.3r, 0.2r, 0.35r), (0.4, 0.0, 0.0), 0.5),
   ellipsoid((-0.3r, 0.25r, -0.2r), (0.08r, 0.1r, 0.12r), (0.0, 0.0, 0.0), 2.0)]
end

# the phantom on the image grid (voxel averages of 2³ samples), Float32
function phantom_image(p::Problem)
  objects = phantom_objects(size(p.image, 1))
  Float32.(phantom(axiscoords(p.image, 1), axiscoords(p.image, 2), axiscoords(p.image, 3), objects, 2))
end

# The data of a reconstruction: the forward projection of the phantom with Joseph's method, Float32,
# on the CPU (the same for every library).
projection_data(p::Problem) = JosephProjector(p.image, p.geometry) * phantom_image(p)
