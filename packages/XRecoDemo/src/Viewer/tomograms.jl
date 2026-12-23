# Layers of the images of Tomograms.jl: grid, axes and spaces come from the image

import Tomograms
using Tomograms: AbstractTomogram, GridGeometry, geometry, spacing, transform_geometry

"""
    place(image::AbstractTomogram; transform = nothing, selection...)

The `image` as a [`PlacedVolume`](@ref), with the dimensions of its grid and `:time`. `transform` maps the space of the image to that of
the viewer. `selection` chooses an entry of each further dimension, such as `contrast = 1`. The axes of the grid must be
parallel to those of the viewer; `resample` brings other images to such a grid.
"""
function place(image::AbstractTomogram; transform = nothing, selection...)
  names = Tomograms.dims(image)
  data = Array(parent(image))[map(name -> get(selection, name, Colon()), names)...]
  kept = [name for name in names if !haskey(selection, name)]
  # The dimensions of the grid can have any name
  shown = [names[d] for d in Tomograms.griddims(image)]
  :time in kept && push!(shown, :time)
  extra = setdiff(kept, shown)
  isempty(extra) || throw(ArgumentError("choose an entry of the dimensions $(join(extra, ", "))"))
  data = permutedims(data, indexin(shown, kept))

  grid = geometry(image)
  isnothing(transform) || (grid = transform_geometry(grid, transform))
  direction = Tomograms.direction(grid)
  # the axis of the array for each axis of the viewer
  axes = ntuple(d -> argmax(abs.(direction[d, :])), 3)
  if !allunique(axes) || any(d -> abs(direction[d, axes[d]]) < 1 - 1e-4, 1:3)
    throw(ArgumentError("the axes of the image are not parallel to those of the viewer; resample it first"))
  end
  data = permutedims(data, (axes..., (4:ndims(data))...))
  steps = ntuple(d -> Float64(spacing(grid)[axes[d]]), 3)
  origin = Float64.(Tuple(Tomograms.origin(grid)))
  for d in 1:3
    direction[d, axes[d]] < 0 || continue
    data = reverse(data; dims = d)
    origin = Base.setindex(origin, origin[d] - (size(data, d) - 1) * steps[d], d)
  end
  return PlacedVolume(data; spacing = steps, origin)
end

layer(name, image::AbstractTomogram; transform = nothing, selection = (;), kwargs...) =
  Layer(name, place(image; transform, selection...); kwargs...)
