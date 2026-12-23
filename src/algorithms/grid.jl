# The grid of the image, from the choices of the user and the scan.

"""
    AbstractImageGridParameters <: AbstractCTRecoParameters

Supertype of the parameters that choose the grid of the image, such as [`ImageGridParameters`](@ref).
A subtype implements

    (params)(::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData) -> GridGeometry
"""
abstract type AbstractImageGridParameters <: AbstractCTRecoParameters end

"""
    ImageGridParameters(; recoSize, fov=nothing, spacing=nothing, center=nothing, space=nothing)

The grid of the image, `recoSize` voxels along the axes `x`, `y` and, for a volume, `z` of the
coordinates in which the geometry of the scan is given. Two sizes give a slice. The other parameters
are derived from the data if they are `nothing`, separately for every scan that is reconstructed:

* `fov`: the extent of the image along each axis; by default the region that the scan measures,
  `fov(scangeometry(data))`. Scans without a default, such as helical ones, need `fov` or `spacing`.
* `spacing`: the voxel size along each axis, instead of `fov`; by default `fov ./ recoSize`
* `center`: the position of the center of the image; by default `fov_center(scangeometry(data))`, a
  point on the rotation axis
* `space`: the space of the image; by default that of the data, `space(data)`, which is
  [`CTScanner`](@ref)`()` unless the type of the data says otherwise. It names the coordinates in
  which the geometry is given and converts nothing.

Lengths are in the unit of the geometry. `fov`, `spacing` and `center` are tuples with one entry per
axis. Throws an `ArgumentError` if a value is needed for which the scan has no default.

```julia
reconstruct("fdk", data; recoSize=(128, 128, 64))
reconstruct("fdk", data; recoSize=(128, 128, 64), spacing=(0.5, 0.5, 0.5), center=(0, 0, 10))
```
"""
@parameter struct ImageGridParameters{N<:Tuple{Vararg{Integer}},F<:Union{Nothing,Tuple{Vararg{Real}}},
                                      D<:Union{Nothing,Tuple{Vararg{Real}}},C<:Union{Nothing,Tuple{Vararg{Real}}},
                                      S<:Union{Nothing,AbstractSpace}} <: AbstractImageGridParameters
  recoSize::N
  fov::F = nothing
  spacing::D = nothing
  center::C = nothing
  space::S = nothing

  @validate begin
    @assert length(recoSize) in (2, 3) && all(>(0), recoSize) "recoSize must be 2 or 3 positive numbers of voxels"
    @assert isnothing(fov) || isnothing(spacing) "give either fov or spacing, not both"
    @assert isnothing(fov) || length(fov) == length(recoSize) && all(>(0), fov) (
      "fov needs a positive length per axis of recoSize")
    @assert isnothing(spacing) || length(spacing) == length(recoSize) && all(>(0), spacing) (
      "spacing needs a positive length per axis of recoSize")
    @assert isnothing(center) || length(center) == length(recoSize) "center needs a coordinate per axis of recoSize"
  end
end

function (params::ImageGridParameters)(::Type{<:AbstractCTRecoAlgorithm}, data::AbstractCTData)
  n = params.recoSize
  g = scangeometry(data)
  alongaxes(v) = ntuple(d -> v[d], length(n))
  spacing = @something params.spacing @something(params.fov, alongaxes(fov(g))) ./ n
  center = @something params.center alongaxes(fov_center(g))
  GridGeometry(n; spacing, center, space=@something(params.space, space(data)))
end
