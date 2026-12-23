"""
    CTData

The measured data that the reconstructions of CTReco take: the interface [`AbstractCTData`](@ref)
and [`CTScan`](@ref), data held in memory. A file format, or the data of another package, becomes
an input of CTReco by implementing the interface; CTReco never takes bare arrays.
"""
module CTData

using CTOperators: CTOperators, AbstractProjectionGeometry, AbstractDetectorGeometry, datasize, detectorsize,
  projection_geometry
using Tomograms: Tomograms, AbstractSpace

export AbstractCTData, CTScan, CTScanner
export AbstractDataKind, Intensities, LineIntegrals
export projections, scangeometry, datakind, darkfield, flatfield

"""
    AbstractCTData

Supertype of measured CT data, the input of the reconstructions of CTReco. A subtype implements

* [`projections`](@ref)`(data)`: the measured values, an array of the data size of the geometry
* [`scangeometry`](@ref)`(data)`: the geometry of the scan, an `AbstractProjectionGeometry` of
  CTOperators.jl
* [`datakind`](@ref)`(data)`: what the values are, [`Intensities`](@ref) or [`LineIntegrals`](@ref)

and, for intensities, optionally

* [`darkfield`](@ref)`(data)` and [`flatfield`](@ref)`(data)`: the reference images without and
  with the beam and without an object; `nothing` (the default) if the data has none

and, for data that states the coordinates of its geometry,

* `Tomograms.space(data)`: the space of these coordinates, and so of the images;
  [`CTScanner`](@ref)`()` by default

Everything else that a reconstruction needs, such as the image grid, corrections of the geometry
or the filter, is a parameter of the reconstruction, not part of the data.
"""
abstract type AbstractCTData end

"""
    AbstractDataKind

What the values of [`AbstractCTData`](@ref) are: [`Intensities`](@ref) or [`LineIntegrals`](@ref),
returned by [`datakind`](@ref).
"""
abstract type AbstractDataKind end

"""
    Intensities()

The values are intensities measured behind the object, with the dark and flat fields of
[`darkfield`](@ref) and [`flatfield`](@ref), if given.
"""
struct Intensities <: AbstractDataKind end

"""
    LineIntegrals()

The values are line integrals of the attenuation along the rays, `-log(I / I0)` of the
intensities `I` and the intensities `I0` without the object.
"""
struct LineIntegrals <: AbstractDataKind end

"""
    projections(data::AbstractCTData) -> AbstractArray

The measured values of `data`, an array of size `datasize(scangeometry(data))`.
"""
function projections end

"""
    scangeometry(data::AbstractCTData) -> AbstractProjectionGeometry

The geometry of the scan of `data`, an `AbstractProjectionGeometry` of CTOperators.jl: the rays
of the measured values.
"""
function scangeometry end

"""
    datakind(data::AbstractCTData) -> AbstractDataKind

What the values of `data` are, [`Intensities`](@ref)`()` or [`LineIntegrals`](@ref)`()`.
"""
function datakind end

"""
    darkfield(data::AbstractCTData)

The intensities measured without the beam, or `nothing` if `data` has none (the default). An
array of the size of the detector, `detectorsize(scangeometry(data))`, or of the projections.
"""
darkfield(::AbstractCTData) = nothing

"""
    flatfield(data::AbstractCTData)

The intensities measured with the beam and without the object, or `nothing` if `data` has none
(the default). An array of the size of the detector, `detectorsize(scangeometry(data))`, or of the
projections.
"""
flatfield(::AbstractCTData) = nothing

"""
    CTScanner() <: AbstractSpace

The space of the coordinates in which the geometry of a scan gives the source and the detector, the
default space of [`AbstractCTData`](@ref) and of its images. It says nothing about the patient or the
table. Scans of different scanners have the same `CTScanner()`; data that has to tell them apart
defines a space of its own.
"""
struct CTScanner <: AbstractSpace end

"""
    space(data::AbstractCTData)

The space of the coordinates in which `scangeometry(data)` is given, [`CTScanner`](@ref)`()` by
default: the method of `Tomograms.space` for data. A type of data that knows its space, such as the
patient coordinates `LPS()`, adds a method for itself. The images take this space.
"""
Tomograms.space(::AbstractCTData) = CTScanner()

"""
    CTScan(projections, geometry; kind=LineIntegrals(), darkfield=nothing, flatfield=nothing)

Measured CT data in memory: the values `projections` of the scan `geometry`, an
`AbstractProjectionGeometry` of CTOperators.jl or a geometry that `projection_geometry` converts
to one (such as those of Sinograms.jl). `kind` says what the values are, see
[`AbstractDataKind`](@ref). Intensities can come with their dark and flat fields, arrays of the
size of the detector or of the projections.

Throws a `DimensionMismatch` if the projections do not have the data size of the geometry, or the
fields neither that size nor the size of the detector, and an `ArgumentError` for fields of line
integrals.

# Example

```julia
geometry = circular_cone_beam(; angles=range(0, 2pi, 361)[1:360], dso=500, dsd=1000, nu=256, nv=128)
data = CTScan(y, geometry)    # y: line integrals of size (256, 128, 360)
```
"""
struct CTScan{A<:AbstractArray,G<:AbstractProjectionGeometry,K<:AbstractDataKind,D,F} <: AbstractCTData
  projections::A
  geometry::G
  kind::K
  darkfield::D
  flatfield::F
  function CTScan(projections::A, geometry::G, kind::K, darkfield::D,
                  flatfield::F) where {A<:AbstractArray,G<:AbstractProjectionGeometry,K<:AbstractDataKind,D,F}
    dims = datasize(geometry)
    size(projections) == dims ||
      throw(DimensionMismatch("the projections have size $(size(projections)), the geometry the data size $dims"))
    kind isa LineIntegrals && (darkfield !== nothing || flatfield !== nothing) &&
      throw(ArgumentError("dark and flat fields belong to intensities, not to line integrals"))
    check_field(darkfield, "dark field", geometry, dims)
    check_field(flatfield, "flat field", geometry, dims)
    new{A,G,K,D,F}(projections, geometry, kind, darkfield, flatfield)
  end
end

CTScan(projections::AbstractArray, geometry; kind::AbstractDataKind=LineIntegrals(), darkfield=nothing,
       flatfield=nothing) =
  CTScan(projections, projection_geometry(geometry), kind, darkfield, flatfield)

check_field(::Nothing, what, geometry, dims) = nothing

function check_field(field::AbstractArray, what, geometry, dims)
  size(field) == dims && return nothing
  geometry isa AbstractDetectorGeometry && size(field) == detectorsize(geometry) && return nothing
  sizes = geometry isa AbstractDetectorGeometry ? "$(detectorsize(geometry)) or $dims" : "$dims"
  throw(DimensionMismatch("the $what has size $(size(field)), expected $sizes"))
end

projections(data::CTScan) = data.projections
scangeometry(data::CTScan) = data.geometry
datakind(data::CTScan) = data.kind
darkfield(data::CTScan) = data.darkfield
flatfield(data::CTScan) = data.flatfield

function Base.show(io::IO, data::CTScan)
  print(io, "CTScan of ", nameof(typeof(data.kind)), " ", join(size(data.projections), " x "), ", ",
        nameof(typeof(data.geometry)))
end

end
