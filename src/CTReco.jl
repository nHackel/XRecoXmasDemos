"""
    CTReco

Reconstruction of computed tomography (CT) data, on the projectors of
[CTOperators.jl](https://github.com/JuliaImageRecon/CTOperators.jl) and the reconstruction plans of
[AbstractImageReconstruction.jl](https://github.com/JuliaImageRecon/AbstractImageReconstruction.jl).
The input is measured data that implements [`AbstractCTData`](@ref) (module `CTReco.CTData`), the
output a `Tomogram` of [Tomograms.jl](https://github.com/JuliaImageRecon/Tomograms.jl).

Code layout: `CTData/` (module `CTData`, the input), `core/` (the methods as modules of their own,
without AbstractImageReconstruction: `Analytic` with FDK, `Iterative` with the least-squares problem
for [TomographicProblems.jl](https://github.com/JuliaImageRecon/TomographicProblems.jl) and the intensity model) and
`algorithms/` (the reconstruction steps and plans that wrap them).
"""
module CTReco

using Reexport
@reexport using AbstractImageReconstruction
@reexport using CTOperators
@reexport using Tomograms
@reexport using TomographicProblems

using Adapt
using KernelAbstractions
using RelocatableFolders
using Compat: @compat
using AbstractImageReconstruction.StructUtils
using RegularizedLeastSquares: RegularizedLeastSquares, AbstractRegularizationNormalization, NoNormalization,
  MeasurementBasedNormalization, SystemMatrixBasedNormalization
using TomographicProblems: solverspec
using LinearOperatorCollection: LinearOperatorCollection
const KA = KernelAbstractions

include("CTData/CTData.jl")
@reexport using .CTData
include("core/core.jl")
@reexport using .Analytic
@reexport using .Iterative
using .Iterative: jacobian, gradient!, xyzdomain
using .Analytic: CircularScan, redundancy_weights, redundancy_weight, fdk, circular_scan

export AbstractCTRecoAlgorithm, AbstractCTRecoParameters, AbstractCTModality, CT
export AbstractPreprocessingParameters, LineIntegralParameters, AbstractDarkFieldParameters, DarkField,
       ConstantDarkField, NoDarkField, AbstractFlatFieldParameters, FlatField, ConstantFlatField,
       AbstractDriftParameters, NoDriftCorrection, ReferenceCells
export AbstractImageGridParameters, ImageGridParameters
export AbstractAnalyticParameters, AnalyticReconstruction, FDKParameters
export AbstractProjectionParameters, ProjectorParameters, OrderedSubsetsParameters, RegularizationParameters,
       LeastSquaresSolverParameter, IterativeReconstruction
export CTRecoPlan

# not exported, but part of the interface: for redundancy weightings of other packages
@compat public CircularScan, redundancy_weights, redundancy_weight, fdk
# not exported: the derivatives of IntensityModel
@compat public jacobian, gradient!

include("algorithms/algorithms.jl")

__init__() = addplans!(CT(), DEFAULT_PLANS_PATH)

end
