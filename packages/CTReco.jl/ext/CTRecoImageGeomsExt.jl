# Image grids of ImageGeoms.jl for FDK: an `ImageGeom` gives the grid (converted by the ImageGeoms
# extension of Tomograms.jl) and its mask the default image mask.
module CTRecoImageGeomsExt

using CTReco, ImageGeoms
using Tomograms: GridGeometry

CTReco.FDK(image::ImageGeom, geometry; imagemask=image.mask, kwargs...) =
  CTReco.FDK(GridGeometry(image), geometry; imagemask, kwargs...)

CTReco.fdk(image::ImageGeom, geometry, y; imagemask=image.mask, kwargs...) =
  CTReco.fdk(GridGeometry(image), geometry, y; imagemask, kwargs...)

end
