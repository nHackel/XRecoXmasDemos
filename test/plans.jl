@testitem "Penalties and constraints in plan files" tags = [:terms] begin
  using AbstractImageReconstruction
  using TomographicProblems: L2, L1, TV, L21, Nuclear, LLR, OnPart, RealProjection, PositiveProjection, Transformed

  struct TermModality <: AbstractModality end
  const REGISTRY = PlanRegistry(modules = [@__MODULE__, TomographicProblems])
  AbstractImageReconstruction.registry(::TermModality) = REGISTRY
  @parameter struct TermParameters <: AbstractImageReconstructionParameters
    penalties::Vector{Any} = []
    constraints::Vector{Any} = []
  end

  function roundtrip(plan)
    io = IOBuffer()
    savePlan(io, plan, TermModality())
    return loadPlan(seekstart(io), TermModality())
  end

  penalties = [L2(0.5), L1(0.1f0), TV(0.1), TV(0.2; dims = (:x, :y), iterationsTV = 5), L21(0.3; dims = :contrast),
               Nuclear(0.1; dims = :contrast), LLR(0.1; block = (x = 4, y = 2), randshift = false),
               OnPart(:particles, L2(0.1))]
  constraints = [RealProjection(), PositiveProjection(), OnPart((:particles, :background), PositiveProjection())]
  loaded = roundtrip(RecoPlan(TermParameters; penalties, constraints))
  @test loaded.penalties == penalties
  @test map(typeof, loaded.penalties) == map(typeof, penalties)
  @test loaded.constraints == constraints

  # Only the listed types are written: not a term with an operator, nor a penalty of another package
  @test_throws ArgumentError roundtrip(RecoPlan(TermParameters; penalties = [Transformed(ones(2, 2), L1(0.1))]))
  struct OtherPenalty <: TomographicProblems.AbstractPenalty
    λ::Float64
  end
  @test_throws ArgumentError roundtrip(RecoPlan(TermParameters; penalties = [OtherPenalty(0.1)]))
end
