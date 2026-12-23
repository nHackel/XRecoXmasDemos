# # Configure a Reconstruction with Plans
#
# A reconstruction of CTReco is an algorithm of
# [AbstractImageReconstruction.jl](https://github.com/JuliaImageRecon/AbstractImageReconstruction.jl)
# whose parameters are grouped into steps. A plan describes such an algorithm, but some of its
# parameters have no value yet. The plans of CTReco are TOML files with names such as `"fdk"` or
# `"ossart"`. This guide shows how to set the parameters of a plan, reuse an algorithm for several
# data sets, replace a step and store a new plan.

using CTReco

# The examples reconstruct a small parallel-beam scan:

geometry = parallel_beam(; angles=range(0, pi, 91)[1:90], nu=64, nv=1, du=1.0)
data = CTScan(rand(Float32, 64, 1, 90), geometry);

# ## Finding a plan
#
# The plans belong to the modality [`CT`](@ref) of CTReco. `plannames` lists them:

plannames(CT())

# `"fdk"` and `"fbp"` are two names of the analytic reconstruction. `"iterative"` contains the steps
# of the iterative reconstruction with their defaults, and `"sirt"`, `"sart"` and `"ossart"`
# configure it for the solver OS-SART ([Use Ordered Subsets](@ref)).
#
# ## Setting parameters by name
#
# `reconstruct(name, data; kwargs...)` loads the plan, sets the parameters, builds the algorithm and
# runs the reconstruction. Each parameter is set by its name, regardless of the step it belongs to:

x = reconstruct("ossart", data; recoSize=(48, 48), iterations=5, constraints=[PositiveProjection()]);

# [`CTRecoPlan`](@ref) returns the plan itself. Displaying it lists the steps and their
# parameters, including those that are not set:

plan = CTRecoPlan("ossart"; recoSize=(48, 48))

# Parameters can also be set directly in a step of the plan:

plan.solverParams.iterations = 3
plan.projection.subsets = 6;

# ## Reusing an algorithm
#
# `build` turns the plan into the algorithm. The algorithm can be applied to several data sets with
# the same parameters. It keeps the projector, and uses it again for data of the same scan:

algo = build(plan)
x1 = reconstruct(algo, data)
x2 = reconstruct(algo, CTScan(rand(Float32, 64, 1, 90), geometry));

# ## Replacing a step
#
# A step is a set of parameters, and it can be replaced by another object of the right type. The
# example replaces the solver of the iterative plan by FISTA with a total variation penalty:

solver = LeastSquaresSolverParameter(; solver=FISTASpec, iterations=50,
                                     regParams=RegularizationParameters(; penalties=[TV(0.01)]))
x = reconstruct("iterative", data; recoSize=(48, 48), solverParams=solver);

# ## Storing your own plan
#
# A plan file is a TOML file that contains the structure of the algorithm and the values of the
# parameters that are set. This is the plan `"ossart"` of CTReco:

print(read(joinpath(pkgdir(CTReco), "reco_plans", "ossart.toml"), String))

# A new plan can start from an existing one. Here we change it to 20 subsets and 4 passes and save it
# with `savePlan`; `loadPlan(file, CT())` reads such a file:

plan = CTRecoPlan("ossart")
plan.projection.subsets = 20
plan.solverParams.iterations = 4
dir = mktempdir()
savePlan(joinpath(dir, "fastossart.toml"), plan, CT())

# `addplans!` adds the folder to those in which plans are looked up. The new folder is searched
# first, so a plan with the same name as a plan of CTReco replaces it:

addplans!(CT(), dir)
plan = CTRecoPlan("fastossart"; recoSize=(48, 48))
plan.projection.subsets, plan.solverParams.iterations

# A plan file can also be given by its path, for example
# `reconstruct(joinpath(dir, "fastossart.toml"), data; recoSize=(48, 48))`. Plan files refer to types by their
# module. `addmodule!(CT(), mod)` registers a module so that plan files can use its types, for
# example a module with custom parameters (see [Add Parameters of Your Own](@ref)).

