"""
    PlacedVolume(data; spacing = (1, 1, 1), origin = nothing)

An array with the dimensions x, y, z and optionally time in the coordinates of the viewer: voxel `(1, 1, 1)` has its center at
`origin`, by default so that the image is centered at 0. The axes of the array are those of the viewer.
"""
struct PlacedVolume
  data::Array{Float32, 4}
  origin::NTuple{3, Float64}
  spacing::NTuple{3, Float64}
end
function PlacedVolume(data::AbstractArray{<:Real}; spacing = (1, 1, 1), origin = nothing)
  ndims(data) in (3, 4) || throw(ArgumentError("an image has the dimensions x, y, z and time, got $(ndims(data)) dimensions"))
  all(>(0), spacing) || throw(ArgumentError("the spacing must be positive, got $spacing"))
  origin = something(origin, .-(size(data)[1:3] .- 1) .* spacing ./ 2)
  return PlacedVolume(Float32.(reshape(data, size(data)[1:3]..., :)), Float64.(Tuple(origin)), Float64.(Tuple(spacing)))
end

numframes(v::PlacedVolume) = size(v.data, 4)
frameindex(v::PlacedVolume, frame) = clamp(frame, 1, numframes(v))
# The outer edges of the voxels along axis `d`
bounds(v::PlacedVolume, d) = (v.origin[d] - v.spacing[d] / 2, v.origin[d] + (size(v.data, d) - 0.5) * v.spacing[d])
voxelindex(v::PlacedVolume, d, position) = round(Int, (position - v.origin[d]) / v.spacing[d]) + 1
valuerange(v::PlacedVolume) = isempty(v.data) ? (0.0f0, 1.0f0) : extrema(v.data)

# Colormaps for tracers on a dark background, and one for a tree: green for low and brown for high values
const REDS = [RGBf(0.35, 0, 0.02), RGBf(0.85, 0.06, 0.08), RGBf(1, 0.25, 0.22)]
const GOLDS = [RGBf(0.35, 0.22, 0), RGBf(0.92, 0.65, 0.03), RGBf(1, 0.87, 0.25)]
const XMAS = [RGBf(0, 0, 0), RGBf(0.03, 0.4, 0.1), RGBf(0.1, 0.52, 0.14), RGBf(0.4, 0.32, 0.12), RGBf(0.45, 0.26, 0.1)]
const COLORMAPS = Pair{String, Any}["Gray" => :grays, "Viridis" => :viridis, "Red" => REDS, "Gold" => GOLDS, "Christmas" => XMAS]

"The value at `position`, or `nothing` outside of the image"
function valueat(v::PlacedVolume, position, frame)
  index = ntuple(d -> voxelindex(v, d, position[d]), 3)
  return checkbounds(Bool, v.data, index..., 1) ? v.data[index..., frameindex(v, frame)] : nothing
end

"The slice perpendicular to axis `d` at `position`, without values outside of the image"
function slice(v::PlacedVolume, d, position, frame)
  k = voxelindex(v, d, position)
  1 <= k <= size(v.data, d) || return fill(NaN32, size(v.data)[setdiff(1:3, d)]...)
  return Array(selectdim(view(v.data, :, :, :, frameindex(v, frame)), d, k))
end

"""
    Layer(name, volume; colormap = :grays, range = nothing, threshold = 0.0, opacity = 1.0, brightest = 1.0, color)

An image in the viewer. All settings are Observables, so a new image or range is shown at once.

* `volume`: a [`PlacedVolume`](@ref)
* `range`: the values of the first and last color, by default from 0 to the maximum
* `brightest`: the fraction of the range that has the last color
* `threshold`: values below this fraction of the range are not drawn
* `color`: the color of the lines in profiles, by default the middle of the colormap
"""
struct Layer
  name::String
  volume::Observable{PlacedVolume}
  colormap::Observable{Any}
  range::Observable{Tuple{Float64, Float64}}
  brightest::Observable{Float64}
  threshold::Observable{Float64}
  opacity::Observable{Float64}
  visible::Observable{Bool}
  color::RGBf
end
function Layer(name, volume::Observable{PlacedVolume}; colormap = :grays, range = nothing, threshold = 0.0, opacity = 1.0, brightest = 1.0,
               color = Makie.resample_cmap(Makie.to_colormap(colormap), 5)[3])
  limits(v) = (0.0, max(Float64(last(valuerange(v))), eps()))
  layer = Layer(name, volume, Observable{Any}(colormap), Observable(something(range, limits(volume[]))),
                Observable(Float64(brightest)), Observable(Float64(threshold)), Observable(Float64(opacity)), Observable(true), RGBf(Makie.to_color(color)))
  isnothing(range) && on(v -> layer.range[] = limits(v), volume)
  return layer
end
Layer(name, volume::PlacedVolume; kwargs...) = Layer(name, Observable(volume); kwargs...)

"""
    layer(name, data::AbstractArray; spacing, origin, kwargs...)

A [`Layer`](@ref) of an array with its metadata, see [`PlacedVolume`](@ref).
"""
layer(name, data::AbstractArray{<:Real}; spacing = (1, 1, 1), origin = nothing, kwargs...) =
  Layer(name, PlacedVolume(data; spacing, origin); kwargs...)
