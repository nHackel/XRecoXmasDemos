"""
A proof of concept: CT of a small Christmas tree and MPI of its ornaments, with forms for the settings and a viewer for the
images. `run_demo()` opens it in a window, `serve_demo()` in a browser.
"""
module XRecoDemo

using AbstractImageReconstruction, CTReco, MPIReco, MPIFiles, MNPDynamics, Tomograms, TomographicProblems
using CTReco: CTScanner
using RegularizedLeastSquares: Kaczmarz, CGNR
using FFTW, LinearAlgebra, Logging, Random, Serialization, StaticArrays, Statistics
using Atelier, WGLMakie
using WGLMakie: Axis
# DSP, which MPIReco exports, has another `resample`
using Tomograms: resample
using Atelier.Bonito: DOM
using WGLMakie: Makie
using PrecompileTools: @setup_workload, @compile_workload

export run_demo, serve_demo

include("RecoForms/RecoForms.jl")
include("Viewer/Viewer.jl")
using .RecoForms, .Viewer

include("Demo/scene.jl")
include("Demo/ct.jl")
include("Demo/mpi.jl")
include("Demo/formview.jl")
include("Demo/state.jl")
include("Demo/theme.jl")
include("Demo/pages.jl")
include("precompile.jl")

end
