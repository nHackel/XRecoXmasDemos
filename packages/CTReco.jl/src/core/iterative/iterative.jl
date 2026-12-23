"""
    CTReco.Iterative

The least-squares problem of CT for TomographicProblems.jl: [`CTProblem`](@ref) states it for an operator of
CTOperators.jl and line integrals, [`OrderedSubsets`](@ref) splits the operator into subsets of the
views, and `solve` of TomographicProblems solves the problem. [`IntensityModel`](@ref) is the nonlinear model of
detector cells that average intensities, with its derivatives. The module does not use AbstractImageReconstruction; the
reconstruction step `IterativeParameters` wraps it. CTReco exports its names.
"""
module Iterative

using Compat: @compat
using LinearAlgebra: LinearAlgebra, mul!
using LinearOperators: LinearOperators
using KernelAbstractions: KernelAbstractions as KA
using Tomograms
using CTOperators
using CTOperators: CTOperators, AbstractSampling, sample_weights
using TomographicProblems
using LinearOperatorCollection: RowBlockOp, normalOperator

export CTProblem, OrderedSubsets, IntensityModel, IntensityGradient
@compat public viewsubsets, jacobian, gradient!

include("subsets.jl")
include("problem.jl")
include("intensity.jl")

end
