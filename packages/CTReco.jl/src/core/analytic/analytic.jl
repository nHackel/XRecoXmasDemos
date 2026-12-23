"""
    CTReco.Analytic

Reconstruction in one pass, without iterations: [`FDK`](@ref) for circular cone beams and filtered
back projection for parallel beams, with the scan detection, the ramp filter and the redundancy
weightings. It works on a geometry and line integrals and does not use AbstractImageReconstruction;
the reconstruction step `FDKParameters` wraps it. CTReco exports its names.
"""
module Analytic

using LinearAlgebra
using StaticArrays
using Adapt
using KernelAbstractions
using Compat: @compat
using Tomograms
using CTOperators
using CTOperators: AbstractVoxelScale, VoxelGrid, cell_ray, device_geometry, one_layer, storage_array
import FFTL
const KA = KernelAbstractions

export FDK, AbstractRedundancy, FullScan, ParkerWeights, ArrayRedundancy
# not exported, but part of the interface: for redundancy weightings of other packages
@compat public CircularScan, redundancy_weights, redundancy_weight, fdk

include("utils.jl")
include("scan.jl")
include("filter.jl")
include("redundancy.jl")
include("plan.jl")

end
