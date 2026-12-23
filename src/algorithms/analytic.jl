# Analytic reconstruction: one pass of filtering and back projection.

"""
    AbstractAnalyticParameters <: AbstractCTRecoParameters

Supertype of the parameters of an analytic reconstruction step, such as [`FDKParameters`](@ref). A
subtype implements

    (params)(::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData) -> Tomogram

for data of [`LineIntegrals`](@ref).
"""
abstract type AbstractAnalyticParameters <: AbstractCTRecoParameters end

"""
    AnalyticReconstruction(; preprocessing=LineIntegralParameters(), reconstruction)

A reconstruction in one pass, without iterations: the `preprocessing` of the data, an
[`AbstractPreprocessingParameters`](@ref), and the `reconstruction` of the image from the line
integrals, an [`AbstractAnalyticParameters`](@ref). The plans `"fdk"` and `"fbp"` hold it with
[`LineIntegralParameters`](@ref) and [`FDKParameters`](@ref). Their parameters are set by name:

```julia
x = reconstruct("fdk", data; recoSize=(128, 128, 64), window=:ramp, flat=ConstantFlatField(1e5))
```
"""
@reconstruction struct AnalyticReconstruction{P<:AbstractPreprocessingParameters,R<:AbstractAnalyticParameters} <:
                       AbstractCTRecoAlgorithm
  preprocessing::P = LineIntegralParameters()
  reconstruction::R
end

AbstractImageReconstruction.perform(algo::AnalyticReconstruction, data::AbstractCTData) =
  algo.reconstruction(AnalyticReconstruction, algo.preprocessing(AnalyticReconstruction, data))

"""
    FDKParameters(; grid, imagemask=nothing, redundancy=FullScan(), window=:hann, cutoff=1.0,
                  arrayType=Array, launch=nothing)

[`FDK`](@ref) as the reconstruction step of an [`AnalyticReconstruction`](@ref): FDK for circular
cone beams, filtered back projection for parallel beams. `grid` chooses the grid of the image, an
[`AbstractImageGridParameters`](@ref) such as [`ImageGridParameters`](@ref), and `arrayType` is the
array type that selects the device; the other parameters are the keywords of [`FDK`](@ref).

The data must be [`LineIntegrals`](@ref). The result is a `Tomogram` in host memory, in the
floating-point type of the data. The `FDK` plan, with its filter and buffers, is kept by the
algorithm and used again for data of the same scan geometry and element type.
"""
@parameter struct FDKParameters{G<:AbstractImageGridParameters,M,R<:AbstractRedundancy,W,AT,L} <:
                  AbstractAnalyticParameters
  grid::G
  imagemask::M = nothing
  redundancy::R = FullScan()
  window::W = :hann
  cutoff::Float64 = 1.0
  arrayType::Type{AT} = Array
  launch::L = nothing
end

function (params::FDKParameters)(algo::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData)
  kind = datakind(data)
  kind isa LineIntegrals ||
    throw(ArgumentError("FDK reconstructs line integrals, the data are $(nameof(typeof(kind)))"))
  y = projections(data)
  image = params.grid(algo, data)
  # masks and redundancy weights may be arrays too large to read for the key
  plan = @cached :algorithm FDK(image, scangeometry(data); imagemask=byidentity(params.imagemask),
                                redundancy=byidentity(params.redundancy), params.window, params.cutoff,
                                eltype=float(eltype(y)), storage=params.arrayType, params.launch)
  x = plan * adapt(params.arrayType, y)
  Tomogram(adapt(Array, reshape(x, imagesize(plan))), xyzdomain(image))
end
