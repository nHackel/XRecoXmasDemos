# # Add a Reconstruction Algorithm
#
# The plans of CTReco run either an analytic or an iterative reconstruction. A custom algorithm can
# combine the steps in another way. It is used like the built-in ones, by its name and with
# parameters set as keywords. This guide adds an algorithm that first reconstructs with FDK and then
# improves the result with an iterative solver.
#
# An algorithm consists of
#
# - an algorithm type whose fields are the steps,
# - a method that runs the steps,
# - a plan file, to call it by name.

using CTReco, ImagePhantoms
using CTReco.Tomograms: axiscoords
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
nothing #hide

# ## Writing the algorithm
#
# Each field of the algorithm is a step of CTReco: the preprocessing, the FDK reconstruction that
# computes the start image, the projector and the solver. Because the fields have abstract type
# bounds, each step can be replaced by another one of the same kind. `@reconstruction` comes from
# AbstractImageReconstruction.jl and makes the struct an algorithm with keyword constructor;
# `reconstruct(algo, data)` runs its method `perform`.
#
# `perform` calls every step in the same way, with the type of the algorithm and the input of the
# step. It converts the data to line integrals, reconstructs them with FDK and passes the FDK image
# to [`CTProblem`](@ref) as the start image `x0`.
#
# The types are defined in a module, as they would be in a package, because plan files refer to
# types by their module.

module StartedReconstructions

using CTReco
export StartedReconstruction

@reconstruction struct StartedReconstruction{P<:AbstractPreprocessingParameters,A<:AbstractAnalyticParameters,
                                             O<:AbstractProjectionParameters,S<:LeastSquaresSolverParameter} <:
                       AbstractCTRecoAlgorithm
  preprocessing::P = LineIntegralParameters()
  start::A
  projection::O
  solverParams::S = LeastSquaresSolverParameter()
end

function AbstractImageReconstruction.perform(algo::StartedReconstruction, data::AbstractCTData)
  lines = algo.preprocessing(StartedReconstruction, data)
  x0 = algo.start(StartedReconstruction, lines)
  A = algo.projection(StartedReconstruction, lines)
  spec, penalties, constraints = algo.solverParams(StartedReconstruction)
  solve(CTProblem(A, projections(lines); x0, penalties, constraints), spec)
end

end
using .StartedReconstructions

# ## Reconstructing with it
#
# To test the algorithm, we use the Shepp-Logan phantom on 128 × 128 pixels and a parallel beam with
# 180 views. The data are simulated on a grid twice as fine.

grid = (; recoSize=(128, 128), spacing=(1, 1))
image = GridGeometry(grid.recoSize; grid.spacing, center=(0, 0))
fine = GridGeometry((256, 256); spacing=(0.5, 0.5), center=(0, 0))
shepp = shepp_logan(SheppLoganToft(); fovs=(128, 128))
voxelized(grid) = Float32.(phantom(axiscoords(grid, 1), axiscoords(grid, 2), shepp, 2))
x_true = voxelized(image)
geometry = parallel_beam(; angles=range(0, pi, 181)[1:180], nu=192, nv=1, du=1.0)
data = CTScan(JosephProjector(fine, geometry) * voxelized(fine), geometry);

# The algorithm is constructed from its steps:

voxels = ImageGridParameters(; grid...)
algo = StartedReconstruction(; start=FDKParameters(; grid=voxels), projection=ProjectorParameters(; grid=voxels),
                             solverParams=LeastSquaresSolverParameter(; iterations=3))
x = reconstruct(algo, data);

# ## Calling it by name
#
# A plan file contains the structure of the algorithm, that is, the type of each step, and the
# values that are set. Parameters that are not in the file keep their defaults or have to be set when
# the plan is used. We save the plan of the algorithm without its values, `clear!` removes them.
# Plan files name types by their module, so the module of the new types is registered with the
# modality [`CT`](@ref) first:

addmodule!(CT(), StartedReconstructions)
plan = toPlan(algo)
clear!(plan)
dir = mktempdir()
savePlan(joinpath(dir, "started.toml"), plan, CT())
print(read(joinpath(dir, "started.toml"), String))

# CTReco looks for plans in the folders of the registry of `CT`. A package adds its folder and its
# module in its `__init__` function:

addplans!(CT(), dir)

# The algorithm then works like the plans of CTReco. A keyword sets the parameter in every step that
# has it. Here, `recoSize` and `spacing` set the image grid of FDK and of the projector.

x_started = reconstruct("started", data; grid..., iterations=3)
x_fdk = reconstruct("fdk", data; grid...)
x_zero = reconstruct("iterative", data; grid..., iterations=3);

# We compare FDK alone, 3 iterations of CGNR from zero and 3 iterations of CGNR from the FDK image,
# in a gray scale from 0 to 0.4. The titles show the relative error and the structural similarity
# (SSIM) of the image as shown ([Reading the error](@ref)):

fig = images_figure([("phantom", x_true), ("FDK", x_fdk), ("CGNR from zero", x_zero), ("CGNR from FDK", x_started)]; #hide
                    colorrange=(0, 0.4), truth=x_true) #hide
save("own_algorithm_images.png", fig) #hide
nothing #hide
# ![Reconstructions with FDK, CGNR from zero and CGNR from the FDK image](own_algorithm_images.png)

# After 3 iterations, CGNR from zero is still blurred. CGNR from the FDK image reaches the lowest
# error of the three, while FDK alone has the highest SSIM.

# ## Next steps
#
# - [Add Parameters of Your Own](@ref) shows how to replace a single step of an existing algorithm.
# - [Reconstruction as an Inverse Problem](@ref) explains the optimization problem and its solvers.
# - [Configure a Reconstruction with Plans](@ref) describes plans in more detail.
