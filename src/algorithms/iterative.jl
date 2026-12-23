# Iterative reconstruction: the least-squares problem of CTReco.Iterative, solved with TomographicProblems.jl.

"""
    AbstractProjectionParameters <: AbstractCTRecoParameters

Supertype of the parameters that build the forward operator of an [`IterativeReconstruction`](@ref),
such as [`ProjectorParameters`](@ref) and [`OrderedSubsetsParameters`](@ref). A subtype implements

    (params)(::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData) -> operator

for data of [`LineIntegrals`](@ref); the operator is one that [`CTProblem`](@ref) takes.
"""
abstract type AbstractProjectionParameters <: AbstractCTRecoParameters end

"""
    ProjectorParameters(; grid, projector=JosephProjector, detector=nothing, imagemask=nothing,
                        arrayType=Array, launch=nothing)

The projector of CTOperators.jl as the forward operator. `grid` chooses the grid of the image, an
[`AbstractImageGridParameters`](@ref) such as [`ImageGridParameters`](@ref). `projector` is the type
of the projector (`JosephProjector`, `SiddonProjector`, `DistanceDrivenProjector` or
`VoxelDrivenProjector`), and `arrayType` the array type that selects the device. `detector`, a `DetectorSampling`, traces several rays per detector cell and averages their
line integrals; `nothing` traces one ray per cell. `imagemask` and `launch` are keywords of the
projector. The operator has the floating-point type of the data; the algorithm keeps the projector and
uses it again for data of the same scan geometry and element type.
"""
@parameter struct ProjectorParameters{G<:AbstractImageGridParameters,O,D,M,AT,L} <: AbstractProjectionParameters
  grid::G
  projector::Type{O} = JosephProjector
  detector::D = nothing
  imagemask::M = nothing
  arrayType::Type{AT} = Array
  launch::L = nothing
end

function (params::ProjectorParameters)(algo::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData)
  kind = datakind(data)
  kind isa LineIntegrals ||
    throw(ArgumentError("the projector takes line integrals, the data are $(nameof(typeof(kind)))"))
  op = @cached :algorithm params.projector(params.grid(algo, data), projection_geometry(scangeometry(data));
                                           imagemask=byidentity(params.imagemask),
                                           eltype=float(eltype(projections(data))), storage=params.arrayType,
                                           params.launch)
  sampled(op; params.detector)
end

"""
    OrderedSubsetsParameters(; projection, subsets=10)

The forward operator of `projection`, an [`AbstractProjectionParameters`](@ref), split into
[`OrderedSubsets`](@ref). `subsets` is the number of subsets of the views, or `:views` for a subset
per view. The plans `"sirt"`, `"sart"` and `"ossart"` use it.
"""
@parameter struct OrderedSubsetsParameters{P<:AbstractProjectionParameters} <: AbstractProjectionParameters
  projection::P
  subsets::Union{Int,Symbol} = 10
end

(params::OrderedSubsetsParameters)(algo::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData) =
  OrderedSubsets(params.projection(algo, data), params.subsets)

"""
    RegularizationParameters(; penalties=[], constraints=[])

The penalties and constraints of an iterative reconstruction, as terms of TomographicProblems.jl: penalties such
as `L2(λ)`, `L1(λ)`, `TV(λ)` or `Transformed(W, L1(λ))`, constraints such as `PositiveProjection()`.
Each is a vector, or a function of the `Context` of TomographicProblems that builds the vector for the storage of the
problem (see `TomographicProblem`).

```julia
RegularizationParameters(penalties=[TV(1e-3)], constraints=[PositiveProjection()])
```
"""
@parameter struct RegularizationParameters{P,C} <: AbstractCTRecoParameters
  penalties::P = []
  constraints::C = []
end

"""
    LeastSquaresSolverParameter(; solver=CGNRSpec, regParams=RegularizationParameters(), normalizeReg=NoNormalization(),
                           iterations=10, relaxation=nothing, rho=nothing, iterationsInner=nothing,
                           iterationsCG=nothing, absTol=nothing, relTol=nothing, tolInner=nothing,
                           verbose=false, restart=nothing, vary_rho=nothing)

The solver of an [`IterativeReconstruction`](@ref), its options and its
[`RegularizationParameters`](@ref). `solver` is a solver spec type of TomographicProblems.jl, such as
`OSSARTSpec`, `CGNRSpec` or `FISTASpec`, or a solver type of RegularizedLeastSquares.jl. Except for
`solver` and `regParams`, a field is an option of the solver of the same name; options that are
`nothing` and options the solver does not have are left out, and the solver uses its own default (see
`TomographicProblems.solverspec`).

* `normalizeReg`: the scaling of the weights of the penalties, `NoNormalization()`,
  `MeasurementBasedNormalization()` or `SystemMatrixBasedNormalization()`
* `iterations`: the iterations; for OSSART the passes through all subsets, for SplitBregman the
  outer iterations
* `relaxation`: the relaxation of OSSART, in (0, 2)
* `rho`: the penalty parameter of ADMM and SplitBregman, the step size of FISTA, POGM and OptISTA
* `iterationsInner`: the inner iterations of SplitBregman
* `iterationsCG`: the CG iterations of ADMM and SplitBregman
* `absTol`, `relTol`, `tolInner`: the absolute and relative tolerances, and that of the CG iterations
  of ADMM and SplitBregman
* `verbose`: print the iterations of the solvers that support it
* `restart`: the restart of FISTA and POGM, `:none` or `:gradient`
* `vary_rho`: the adaptation of `rho` in ADMM, `:none`, `:balance` or `:PnP`
"""
@parameter struct LeastSquaresSolverParameter{SL,R<:RegularizationParameters,N<:AbstractRegularizationNormalization} <:
                  AbstractCTRecoParameters
  solver::Type{SL} = CGNRSpec
  regParams::R = RegularizationParameters()
  normalizeReg::N = NoNormalization()
  iterations::Int = 10
  relaxation::Union{Float64,Nothing} = nothing
  rho::Union{Float64,Nothing} = nothing
  iterationsInner::Union{Int,Nothing} = nothing
  iterationsCG::Union{Int,Nothing} = nothing
  absTol::Union{Float64,Nothing} = nothing
  relTol::Union{Float64,Nothing} = nothing
  tolInner::Union{Float64,Nothing} = nothing
  verbose::Bool = false
  restart::Union{Symbol,Nothing} = nothing
  vary_rho::Union{Symbol,Nothing} = nothing

  @validate begin
    @assert iterations > 0 "iterations must be positive"
    @assert isnothing(relaxation) || 0 < relaxation < 2 "relaxation must lie in (0, 2)"
  end
end

"""
    (params::LeastSquaresSolverParameter)(algo) -> (spec, penalties, constraints)

The solver spec of TomographicProblems.jl with the options of `params`, and the penalties and constraints of its
`regParams`.
"""
function (params::LeastSquaresSolverParameter{SL})(::Type{<:AbstractCTRecoAlgorithm}) where {SL}
  spec = solverspec(SL; params.normalizeReg, params.iterations, params.relaxation, params.rho, params.iterationsInner,
                    params.iterationsCG, params.absTol, params.relTol, params.tolInner, params.verbose,
                    params.restart, params.vary_rho)
  spec, params.regParams.penalties, params.regParams.constraints
end

"""
    IterativeReconstruction(; preprocessing=LineIntegralParameters(), projection,
                            solverParams=LeastSquaresSolverParameter())

A reconstruction that solves the least-squares problem of a projector ([`CTProblem`](@ref)) with
TomographicProblems.jl: the `preprocessing` of the data, an [`AbstractPreprocessingParameters`](@ref),
the `projection`, an [`AbstractProjectionParameters`](@ref), that builds the forward operator, and the
`solverParams`, [`LeastSquaresSolverParameter`](@ref), that solve it. The plan `"iterative"` holds its
steps with their defaults, `"sirt"`, `"sart"` and `"ossart"` choose OSSART with one subset, a subset
per view and 10 subsets. Parameters are set by name:

```julia
x = reconstruct("ossart", data; recoSize=(128, 128, 64), subsets=20, iterations=5, constraints=[PositiveProjection()])
x = reconstruct("iterative", data; recoSize=(128, 128), solver=FISTASpec, penalties=[TV(1e-3)])
```

The result is a `Tomogram` in host memory, in the floating-point type of the data.
"""
@reconstruction struct IterativeReconstruction{P<:AbstractPreprocessingParameters,O<:AbstractProjectionParameters,
                                               S<:LeastSquaresSolverParameter} <: AbstractCTRecoAlgorithm
  preprocessing::P = LineIntegralParameters()
  projection::O
  solverParams::S = LeastSquaresSolverParameter()
end

function AbstractImageReconstruction.perform(algo::IterativeReconstruction, data::AbstractCTData)
  spec, penalties, constraints = algo.solverParams(IterativeReconstruction)
  lines = algo.preprocessing(IterativeReconstruction, data)
  problem = CTProblem(algo.projection(IterativeReconstruction, lines), projections(lines); penalties, constraints)
  solve(problem, spec)
end
