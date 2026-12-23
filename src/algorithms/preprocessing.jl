# Preprocessing: the measured data as line integrals, the input of the reconstructions.

"""
    AbstractPreprocessingParameters <: AbstractCTRecoParameters

Supertype of the preprocessing of the data before a reconstruction. A subtype implements

    (params)(::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData) -> AbstractCTData

and returns the data the reconstruction takes, usually [`LineIntegrals`](@ref).
"""
abstract type AbstractPreprocessingParameters <: AbstractCTRecoParameters end

# --- The offset: what a cell measures without X-rays --------------------------------------------

"""
    AbstractDarkFieldParameters <: AbstractCTRecoParameters

Supertype of the offset of the detector in [`LineIntegralParameters`](@ref): what a cell measures
with the tube off. A subtype implements

    (params)(algo, data::AbstractCTData, T) -> D

with `D` a number or an array of the size of the detector or of the projections, in the element type
`T`; it is subtracted from the intensities and from the flat field.
"""
abstract type AbstractDarkFieldParameters <: AbstractCTRecoParameters end

"""
    DarkField()

The dark field of the data ([`darkfield`](@ref)) as the offset, or no offset if the data has none.
"""
@parameter struct DarkField <: AbstractDarkFieldParameters end
function (::DarkField)(::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData, ::Type{T}) where {T}
  dark = darkfield(data)
  dark === nothing ? zero(T) : T.(dark)
end

"""
    ConstantDarkField(; value)

A known offset `value` of every cell, instead of the dark field of the data.
"""
@parameter struct ConstantDarkField <: AbstractDarkFieldParameters
  value::Float64
end
(params::ConstantDarkField)(::Type{<:AbstractCTRecoAlgorithm}, ::AbstractCTData, ::Type{T}) where {T} = T(params.value)

"""
    NoDarkField()

No offset: for detectors that subtract it themselves. A dark field of the data is ignored.
"""
@parameter struct NoDarkField <: AbstractDarkFieldParameters end
(::NoDarkField)(::Type{<:AbstractCTRecoAlgorithm}, ::AbstractCTData, ::Type{T}) where {T} = zero(T)

# --- The unattenuated intensity ------------------------------------------------------------------

"""
    AbstractFlatFieldParameters <: AbstractCTRecoParameters

Supertype of the intensity without the object in [`LineIntegralParameters`](@ref). A subtype
implements

    (params)(algo, data::AbstractCTData, D) -> F - D

the intensity without the object after the offset `D` is subtracted, in the element type of `D`: a
number or an array of the size of the detector or of the projections.
"""
abstract type AbstractFlatFieldParameters <: AbstractCTRecoParameters end

"""
    FlatField(; scale=1.0)

The flat field of the data ([`flatfield`](@ref)), the air scan, times `scale`: `scale (F - D)`. If
the air scan was taken with another tube current or exposure time than the object scan, `scale` is
their ratio, for example the current-time product (mAs) of the object scan over that of the air scan.
Data without a flat field need [`ConstantFlatField`](@ref).
"""
@parameter struct FlatField <: AbstractFlatFieldParameters
  scale::Float64 = 1.0
end
function (params::FlatField)(::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData, dark)
  flat = flatfield(data)
  flat === nothing &&
    throw(ArgumentError("the data have no flat field: give the intensity without the object with ConstantFlatField"))
  T = eltype(dark)
  @. T(params.scale) * (T(flat) - dark)
end

"""
    ConstantFlatField(; value)

The same intensity `value` without the object in every cell, as measured, before the offset is
subtracted: for data without a flat field, such as simulated counts.
"""
@parameter struct ConstantFlatField <: AbstractFlatFieldParameters
  value::Float64
end
(params::ConstantFlatField)(::Type{<:AbstractCTRecoAlgorithm}, ::AbstractCTData, dark) = eltype(dark)(params.value) .- dark

# --- The drift of the tube -----------------------------------------------------------------------

"""
    AbstractDriftParameters <: AbstractCTRecoParameters

Supertype of the correction of the output of the tube over the scan in
[`LineIntegralParameters`](@ref). A subtype implements

    (params)(algo, data::AbstractCTData, ratio) -> ratio

on the transmitted fraction `ratio = (I - D) / (F - D)` of every cell, of the size of the
projections; it may change `ratio` in place.
"""
abstract type AbstractDriftParameters <: AbstractCTRecoParameters end

"""
    NoDriftCorrection()

No correction: the tube output is the same in every view and in the air scan.
"""
@parameter struct NoDriftCorrection <: AbstractDriftParameters end
(::NoDriftCorrection)(::Type{<:AbstractCTRecoAlgorithm}, ::AbstractCTData, ratio) = ratio

"""
    ReferenceCells(; columns, rows=nothing)

The drift of the tube from cells that the object never shadows, such as columns at the edge of the
detector: every view is divided by the mean transmitted fraction of its cells in the detector
`columns` (indices `u`) and `rows` (indices `v`, all rows with `nothing`), which is 1 without drift.
"""
@parameter struct ReferenceCells{C,R} <: AbstractDriftParameters
  columns::C
  rows::R = nothing
end
function (params::ReferenceCells)(::Type{<:AbstractCTRecoAlgorithm}, ::AbstractCTData, ratio)
  rows = something(params.rows, axes(ratio, 2))
  reference = ratio[params.columns, rows, :]
  ratio ./= sum(reference; dims=(1, 2)) ./ (size(reference, 1) * size(reference, 2))
end

# --- Line integrals ------------------------------------------------------------------------------

"""
    LineIntegralParameters(; dark=DarkField(), flat=FlatField(), drift=NoDriftCorrection(), floor=1e-6)

The data as line integrals: [`Intensities`](@ref) `I` become `-log((I - D) / (F - D))`, by
Beer-Lambert the integral of the attenuation along each ray. The steps are interchangeable:

* `dark`: the offset `D`, an [`AbstractDarkFieldParameters`](@ref): [`DarkField`](@ref),
  [`ConstantDarkField`](@ref) or [`NoDarkField`](@ref)
* `flat`: the intensity without the object `F - D`, an [`AbstractFlatFieldParameters`](@ref):
  [`FlatField`](@ref) or [`ConstantFlatField`](@ref)
* `drift`: the correction of the tube output per view, an [`AbstractDriftParameters`](@ref):
  [`NoDriftCorrection`](@ref) or [`ReferenceCells`](@ref)

Transmitted fractions below `floor`, from cells that measured nothing or less than the offset, are set
to `floor`. [`LineIntegrals`](@ref) pass unchanged.

Returns the data with the line integrals as values, in the floating-point type of the intensities, on
the device of the projections; the geometry and the space are those of `data`.

```julia
reconstruct("fdk", data; recoSize, flat=FlatField(scale=2.0), drift=ReferenceCells(columns=1:8))
```
"""
@parameter struct LineIntegralParameters{D<:AbstractDarkFieldParameters,F<:AbstractFlatFieldParameters,
                                         R<:AbstractDriftParameters} <: AbstractPreprocessingParameters
  dark::D = DarkField()
  flat::F = FlatField()
  drift::R = NoDriftCorrection()
  floor::Float64 = 1e-6
end

(params::LineIntegralParameters)(algo::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData) =
  params(algo, data, datakind(data))

(params::LineIntegralParameters)(::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData, ::LineIntegrals) = data

function (params::LineIntegralParameters)(algo::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData, ::Intensities)
  intensities = projections(data)
  T = float(eltype(intensities))
  dark = params.dark(algo, data, T)
  unattenuated = params.flat(algo, data, dark)
  ratio = params.drift(algo, data, @. (T(intensities) - dark) / unattenuated)
  lower = T(params.floor)
  ConvertedData(data, @.(-log(max(ratio, lower))))
end

# `data` with other values, line integrals. A type of its own, as a CTScan would lose what the type
# of the data states, such as its space.
struct ConvertedData{D<:AbstractCTData,A<:AbstractArray} <: AbstractCTData
  data::D
  projections::A
end
CTData.projections(c::ConvertedData) = c.projections
CTData.scangeometry(c::ConvertedData) = scangeometry(c.data)
CTData.datakind(::ConvertedData) = LineIntegrals()
Tomograms.space(c::ConvertedData) = space(c.data)
