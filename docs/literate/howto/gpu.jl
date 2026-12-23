# # Run a Reconstruction on the GPU
#
# The projectors of CTOperators.jl, and with them FDK and the iterative reconstructions, run on the
# CPU and on GPUs from the same code. The parameter `arrayType` selects the device. It is the array
# type of the GPU package.
#
# ## Choosing the device
#
# Load the GPU package and pass its array type:
#
# ```julia
# using CTReco, CUDA
# x = reconstruct("fdk", data; recoSize=(256, 256, 128), arrayType=CuArray)
# x = reconstruct("ossart", data; recoSize=(256, 256, 128), arrayType=CuArray)
# ```
#
# For AMD GPUs use `ROCArray` (AMDGPU.jl), for Apple GPUs `MtlArray` (Metal.jl). The data can stay
# on the CPU, because the reconstruction copies them to the device. The result is a `Tomogram` on
# the CPU.
#
# The example on this page runs on the CPU. It uses `JLArray` of JLArrays.jl, an array type that
# behaves like a GPU array:

using CTReco, JLArrays

geometry = parallel_beam(; angles=range(0, pi, 91)[1:90], nu=64, nv=1, du=1.0)
data = CTScan(rand(Float32, 64, 1, 90), geometry)
x = reconstruct("ossart", data; recoSize=(48, 48), arrayType=JLArray, iterations=2)
typeof(parent(x))

# ## Choosing the precision
#
# The reconstruction computes in the floating-point type of the data, so `Float32` data give a
# `Float32` image. GPUs compute much faster in `Float32` than in `Float64`, and Apple GPUs do not
# support `Float64` at all. Integer counts should be converted to `Float32` before the data object
# is created, for example with `CTScan(Float32.(counts), geometry; kind=Intensities())`.
#
# ## Moving penalties to the device
#
# Penalties and constraints of TomographicProblems.jl that contain arrays, such as a weighting, need these
# arrays on the device too. For this purpose, a penalty can be given as a function of the context of
# the problem, which provides the array type; see `RegularizationParameters` and
# `TomographicProblem` of TomographicProblems.jl.
#
# ## Selecting a GPU
#
# The projectors run on the GPU that is active when the reconstruction is built (`device!` of the
# GPU package). The memory of the GPU must hold the image, the data, the geometry and the buffers of
# the solver. For an iterative reconstruction, the buffers are a few copies of the image and of the
# data. See
# [Run on a GPU](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/howto/gpu/) of
# CTOperators.jl for using the projectors without CTReco.
