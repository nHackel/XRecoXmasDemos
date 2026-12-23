# The reconstruction algorithms of CTReco on AbstractImageReconstruction.jl: abstract types, the
# modality CT with its plans, and the values of plan files.

"""
    AbstractCTRecoAlgorithm <: AbstractImageReconstructionAlgorithm

Supertype of the reconstruction algorithms of CTReco. An algorithm reconstructs
[`AbstractCTData`](@ref) with `reconstruct(algo, data)` and returns a `Tomogram`.
"""
abstract type AbstractCTRecoAlgorithm <: AbstractImageReconstructionAlgorithm end

"""
    AbstractCTRecoParameters <: AbstractImageReconstructionParameters

Supertype of the parameters of the reconstruction algorithms of CTReco.
"""
abstract type AbstractCTRecoParameters <: AbstractImageReconstructionParameters end

"""
    AbstractCTModality <: AbstractModality

Supertype of the modalities of CT (AbstractImageReconstruction.jl). CTReco saves and loads the values of plan files
for all of them. A package with plans and algorithms of its own defines its own modality,
`struct MyCT <: AbstractCTModality end`, with its own registry.
"""
abstract type AbstractCTModality <: AbstractModality end

"""
    CT() <: AbstractCTModality

The modality of CTReco (AbstractImageReconstruction.jl): its registry holds the plans of CTReco, found
by name in `reconstruct(name, data)` and `RecoPlan(CT(), name)`, and the modules whose types plan files
name. Plan files are saved and loaded with it, `savePlan(file, plan, CT())` and `loadPlan(file, CT())`.
`addplans!(CT(), folder)` adds a folder of plans of your own, searched first,
`addmodule!(CT(), module)` a module with parameters of your own, and `plannames(CT())` lists the plans.
"""
struct CT <: AbstractCTModality end

AbstractImageReconstruction.modality(::Type{<:AbstractCTRecoAlgorithm}) = CT()

include("plans.jl")
include("preprocessing.jl")
include("grid.jl")
include("analytic.jl")
include("iterative.jl")
