# # Add Parameters of Your Own
#
# The steps of a reconstruction are parameters with abstract supertypes, and a new subtype can be
# used in every plan that has such a step. As an example, this guide implements a drift correction
# that uses the measured tube current. It then uses the correction in a plan and explains how to
# refer to it in plan files.

using CTReco

# ## Writing a drift correction
#
# Some scanners record the tube current of every view. The intensity is proportional to the current.
# To correct the drift, the transmitted fractions of a view are divided by the ratio of its current
# to that of the flat field (air scan). A drift correction is a subtype of
# [`AbstractDriftParameters`](@ref). It receives the transmitted fractions as an array of the size
# of the projections and returns the corrected fractions. Parameters are declared with `@parameter`
# of AbstractImageReconstruction.jl, which also defines a keyword constructor:

@parameter struct TubeCurrent <: AbstractDriftParameters
  current::Vector{Float64}   # the tube current of every view
  air::Float64               # the tube current of the air scan
end

function (params::TubeCurrent)(::Type{<:AbstractCTRecoAlgorithm}, ::AbstractCTData, ratio)
  T = eltype(ratio)
  ratio ./= reshape(T.(params.current ./ params.air), 1, 1, :)
end

# ## Using it in a plan
#
# We simulate a scan without an object, whose intensity follows the tube current:

geometry = parallel_beam(; angles=range(0, pi, 61)[1:60], nu=48, nv=1, du=1.0)
current = 1 .+ 0.1 .* sin.(range(0, 2pi, 60))
counts = 1.0f4 .* reshape(Float32.(current), 1, 1, :) .* ones(Float32, 48, 1, 60)
data = CTScan(counts, geometry; kind=Intensities(), flatfield=fill(1.0f4, 48, 1));

# The correction is used like the parameters of CTReco and set by the name of its step, `drift`. We
# compare the smallest and largest line integrals without and with the correction:

lines(drift) = projections(LineIntegralParameters(; drift)(AnalyticReconstruction, data))
extrema(lines(NoDriftCorrection())), extrema(lines(TubeCurrent(; current, air=1.0)))

#-

x = reconstruct("fbp", data; recoSize=(32, 32), drift=TubeCurrent(; current, air=1.0));

# ## Replacing other steps
#
# Every step can be replaced in this way:
#
# | step | supertype | implements |
# |:-----|:----------|:-----------|
# | the offset (`dark`) | [`AbstractDarkFieldParameters`](@ref) | `(params)(algo, data, T)`, the offset in type `T` |
# | the intensity without the object, after the offset (`flat`) | [`AbstractFlatFieldParameters`](@ref) | `(params)(algo, data, dark)`, `F - D` |
# | the drift (`drift`) | [`AbstractDriftParameters`](@ref) | `(params)(algo, data, ratio)`, the corrected fractions |
# | the whole preprocessing (`preprocessing`) | [`AbstractPreprocessingParameters`](@ref) | `(params)(algo, data)`, data of line integrals |
# | the image grid (`grid`) | [`AbstractImageGridParameters`](@ref) | `(params)(algo, data)`, a `GridGeometry` |
# | the analytic step (`reconstruction`) | [`AbstractAnalyticParameters`](@ref) | `(params)(algo, data)`, a `Tomogram` |
# | the projector (`projection`) | [`AbstractProjectionParameters`](@ref) | `(params)(algo, data)`, an operator for [`CTProblem`](@ref) |
#
# A new redundancy weighting of FDK is a subtype of [`AbstractRedundancy`](@ref) instead, see
# [Write FDK Windows and Weights](@ref). Running the steps in a different order requires a new
# algorithm, see [Add a Reconstruction Algorithm](@ref).
#
# ## Naming it in plan files
#
# Plan files contain the type of each parameter and the module that defines it. To store or load a
# plan with the new type, register its module with the modality [`CT`](@ref), for example
# `addmodule!(CT(), MyCorrections)` for a package `MyCorrections` that defines `TubeCurrent`.
