# # Configure the Kernel Launch
#
# The projectors of CTOperators.jl run as kernels: small functions that the device executes for
# every ray or voxel, with many threads at once. How the rays and voxels are distributed over the
# threads affects the computing time, and the fastest distribution depends on the device. The
# defaults work on every device. This guide shows how to set the distribution and how to compare
# several settings on your own device.

using CTReco

geometry = circular_cone_beam(; angles=range(0, 2pi, 61)[1:60], dso=200, dsd=400, nu=64, nv=32, du=2.0)
data = CTScan(rand(Float32, datasize(geometry)), geometry);

# ## Setting the launch
#
# Every plan has the parameter `launch`, which takes a `LaunchConfig` of CTOperators.jl with two
# optional settings:
#
# - `layout` is the part of the work that stays together. Its meaning depends on the projector.
# - `workgroupsize` is the number of threads in a workgroup, a group of threads that run together
#   on one part of the device.
#
# A setting that is left out keeps its default.
#
# The back projection of FDK is voxel-driven. Its layout `(R,)` gives each thread a run of `R`
# neighboring voxels along `x`:

x = reconstruct("fdk", data; recoSize=(48, 48, 24), launch=LaunchConfig(; layout=(4,)));

# The iterative plans use the `JosephProjector` by default. Like the `SiddonProjector` and the
# `DistanceDrivenProjector`, it computes one ray per thread. The layout `(tu, tv)` of these
# projectors groups the rays into tiles of `tu × tv` detector cells, so that neighboring threads
# read neighboring voxels. With `()`, the threads take the rays in the order of the data:

x = reconstruct("ossart", data; recoSize=(48, 48, 24), iterations=2, launch=LaunchConfig(; layout=(8, 4)));

# If `workgroupsize` is not given, each tile is one workgroup, as long as the device allows
# workgroups of this size. With `projector=VoxelDrivenProjector`, the iterative plans take the
# layout `(R,)`. A layout that does not fit the projector throws an error.
#
# ## Comparing settings
#
# The launch changes the computing time, but not the image apart from rounding. To choose a
# setting, time the reconstruction with each candidate. The first call compiles the code and is not
# timed, and the minimum over several calls is the least affected by other programs:

function besttime(plan, data; repeats=3, kwargs...)
  reconstruct(plan, data; kwargs...)
  return minimum(@elapsed(reconstruct(plan, data; kwargs...)) for _ in 1:repeats)
end

layouts = [(), (2,), (4,), (8,)]
times = [besttime("fdk", data; recoSize=(48, 48, 24), launch=LaunchConfig(; layout)) for layout in layouts]
fastest = LaunchConfig(; layout=layouts[argmin(times)])
x = reconstruct("fdk", data; recoSize=(48, 48, 24), launch=fastest);

# For a GPU, add its array type, for example `arrayType=CuArray`, to both calls. The times are
# complete there too, because `reconstruct` returns the image on the CPU and therefore waits for
# the GPU. Candidates for the iterative plans are tiles such as `(4, 4)`, `(8, 8)` and `(16, 8)`.
#
# Use an image and a scan of the size you want to reconstruct, because the fastest setting can
# depend on it. It also depends on the device and the projector, so compare again when one of them
# changes.
#
# [Workgroups, Ray Order and Runs of Voxels](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/explanation/launch/)
# of CTOperators.jl explains why the launch affects the computing time. The docstring of
# `LaunchConfig` lists the defaults.
