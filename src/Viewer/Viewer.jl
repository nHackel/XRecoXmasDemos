"""
A viewer for images with three dimensions and time, with overlays. It shows layers of plain arrays with their position in
space. `tomograms.jl` makes layers of the images of Tomograms.jl.
"""
module Viewer

using Atelier, WGLMakie
using LinearAlgebra: norm
using Meshing: MarchingCubes, isosurface
using WGLMakie: Makie
using WGLMakie.Makie.GeometryBasics: GeometryBasics, GLTriangleFace
using Atelier.Bonito: DOM, Observables

export PlacedVolume, Layer, layer, place, tomogramviewer, ViewerState
export REDS, GOLDS, XMAS
export AbstractView, drawview!, viewfigure, SurfaceView, VolumeView, SlicesView, ProfileView, TimeView

include("layers.jl")
include("view.jl")
include("views.jl")
include("tomograms.jl")

end
