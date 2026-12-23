@testsnippet Blocks begin
  # a slice with two steps of attenuation, and its parallel-beam scan
  g = parallel_beam(; angles=range(0, pi, 61)[1:60], nu=48, nv=1, du=1.0)
  grid = (; recoSize=(32, 32), spacing=(1, 1), center=(0, 0))
  image = GridGeometry((32, 32); center=(0, 0), space=CTScanner())
  truth = zeros(Float32, 32, 32)
  truth[10:22, 12:24] .= 1
  truth[14:16, 15:18] .= 2
  y = JosephProjector(image, g) * truth
  data = CTScan(y, g)
  relerror(x) = sqrt(sum(abs2, parent(x) .- truth) / sum(abs2, truth))
end

@testitem "Iterative: plans" tags = [:iterative] setup = [Blocks] begin
  fbp = relerror(reconstruct("fbp", data; grid...))
  # with positivity, every plan improves on filtered back projection on noise-free data (measured:
  # fbp 0.23, iterative (CGNR, 10 iterations) 0.048, sirt 0.098, sart 0.026, ossart 0.045)
  for name in ("iterative", "sirt", "sart", "ossart")
    x = reconstruct(name, data; grid..., constraints=[PositiveProjection()])
    @test x isa Tomogram && geometry(x) == image && parent(x) isa Array{Float32}
    @test relerror(x) < fbp / 2
  end
  @test build(CTRecoPlan("sart"; grid...)).projection.subsets === :views
  @test build(CTRecoPlan("ossart"; grid...)).solverParams.solver === OSSARTSpec
  # parameters by name: the projector, the subsets, the solver, its options and the penalties
  @test relerror(reconstruct("ossart", data; grid..., subsets=6, iterations=20, projector=SiddonProjector)) < 0.1
  x = reconstruct("iterative", data; grid..., solver=FISTASpec, iterations=100, penalties=[TV(1e-3)],
                  constraints=[PositiveProjection()])
  @test relerror(x) < 0.02   # measured 0.0097
  # the element type of the data
  @test eltype(reconstruct("iterative", CTScan(Float64.(y), g); grid...)) == Float64
  @test_throws Exception reconstruct("iterative", data; grid..., iterations=0)
end

@testitem "Iterative: problem" tags = [:iterative] setup = [Blocks] begin
  A = JosephProjector(image, g)
  problem = CTProblem(A, y)
  @test problem isa TomographicProblem && size(problem.xdomain) == size(image)
  @test problem.data.A === A && problem.data.AHA !== nothing && problem.data.b == vec(y)
  # the data in the order of the rows of the operator, for any subsets
  for subsets in (1, 4, 7, :views)
    problem = CTProblem(OrderedSubsets(A, subsets), y)
    @test size(problem.xdomain) == size(image)
    @test problem.data.A * vec(truth) ≈ problem.data.b
  end
  term = CTProblem(OrderedSubsets(A, 4), y).data
  @test length(term.A.ops) == 4 && term.A.rows[2] == 48*15+1:48*30
  @test CTReco.Iterative.viewsubsets(3, 7) == [1:3:7, 2:3:7, 3:3:7]
  @test sprint(show, OrderedSubsets(A, 4)) == "OrderedSubsets(JosephProjector, 4 subsets)"
  @test_throws ArgumentError OrderedSubsets(A, 0)
  @test_throws ArgumentError OrderedSubsets(A, 61)
  @test_throws ArgumentError OrderedSubsets(A, :rows)
  @test_throws DimensionMismatch CTProblem(A, y[1:end-1])
  @test_throws DimensionMismatch CTProblem(OrderedSubsets(A, 4), y[1:end-1])
  # the element type of the operator
  @test eltype(CTProblem(A, Float64.(y)).data.b) == Float32
  # the start image: one iteration from near the truth stays near it, from zero it does not get there
  for (op, spec) in ((A, CGNRSpec(; iterations=1)), (OrderedSubsets(A, 4), OSSARTSpec(; iterations=1)))
    for x0 in (0.99f0 .* truth, Tomogram(0.99f0 .* truth, image))
      @test relerror(solve(CTProblem(op, y; x0), spec)) < 0.01
    end
    @test relerror(solve(CTProblem(op, y), spec)) > 0.1
  end
  @test_throws DimensionMismatch CTProblem(A, y; x0=truth[1:end-1])
  # the steps give the operators, from line integrals only
  algo = IterativeReconstruction
  projection = ProjectorParameters(; grid=ImageGridParameters(; grid...))
  @test projection(algo, data) isa JosephProjector
  subsets = OrderedSubsetsParameters(; projection, subsets=4)(algo, data)
  @test subsets isa OrderedSubsets && length(subsets.views) == 4
  @test_throws ArgumentError projection(algo, CTScan(y, g; kind=Intensities()))
  # the solver, its options and the penalties
  solver = LeastSquaresSolverParameter(; solver=FISTASpec, iterations=7, relaxation=0.5,
                                  regParams=RegularizationParameters(; penalties=[TV(0.1)]))
  spec, penalties, constraints = solver(algo)
  @test spec == FISTASpec(; iterations=7) && penalties == [TV(0.1)] && isempty(constraints)
  @test first(LeastSquaresSolverParameter(; solver=OSSARTSpec, relaxation=0.5)(algo)) == OSSARTSpec(; relaxation=0.5)
  @test first(LeastSquaresSolverParameter()(algo)) == CGNRSpec()
end

@testitem "Iterative: detector sampling" tags = [:iterative] setup = [Blocks] begin
  # the blocks of the subsets are the rows of the operator of all views: with random positions per
  # view, the data of the sampled operator are matched by every subset (sampling the subsets
  # instead would number their views anew and place the rays elsewhere)
  for (projector, detector) in ((JosephProjector, DetectorSampling(JitteredPoints(2, 1; seed=4))),
                                (SiddonProjector, DetectorSampling(RegularPoints(3, 1); weights=GaussianWeights(0.5))),
                                (VoxelDrivenProjector, DetectorSampling(RegularPoints(2, 1))))
    ys = sampled(projector(image, g); detector) * truth
    for subsets in (1, 4, :views)
      A = OrderedSubsets(sampled(projector(image, g); detector), subsets)
      term = CTProblem(A, ys).data
      @test term.A * vec(truth) ≈ term.b
    end
  end
  projection(projector) = ProjectorParameters(; grid=ImageGridParameters(; grid...), projector,
                                              detector=DetectorSampling(RegularPoints(2, 1)))
  @test projection(JosephProjector)(IterativeReconstruction, data) isa JosephProjector
  @test projection(VoxelDrivenProjector)(IterativeReconstruction, data) isa SampleSum
  @test_throws ArgumentError projection(DistanceDrivenProjector)(IterativeReconstruction, data)
  # as a parameter of the plans: data of cells with 4 rays, reconstructed with the same model
  # (measured 0.040; 0.071 with one ray per cell)
  detector = DetectorSampling(RegularPoints(4, 1))
  cells = CTScan(sampled(JosephProjector(image, g); detector) * truth, g)
  x = reconstruct("sart", cells; grid..., detector, constraints=[PositiveProjection()])
  @test relerror(x) < 0.05
  @test build(CTRecoPlan("ossart"; grid..., detector)).projection.projection.detector == detector
end

@testitem "Iterative: cone beam from intensities" tags = [:iterative] begin
  g = circular_cone_beam(; angles=range(0, 2pi, 41)[1:40], dso=60, dsd=100, nu=32, nv=16, du=1.5)
  grid = (; recoSize=(16, 16, 8), spacing=(1.5, 1.5, 1.5), center=(0, 0, 0))
  image = GridGeometry((16, 16, 8); spacing=(1.5, 1.5, 1.5), center=(0, 0, 0))
  truth = zeros(Float32, 16, 16, 8)
  truth[5:12, 6:11, 3:6] .= 0.05f0
  y = JosephProjector(image, g) * truth
  x = reconstruct("ossart", CTScan(y, g); grid..., iterations=20)
  @test Tomograms.dims(x) == (:x, :y, :z)[1:ndims(x)]
  @test sqrt(sum(abs2, parent(x) .- truth) / sum(abs2, truth)) < 0.2
  # the same from intensities with a flat field
  counts = CTScan(1.0f4 .* exp.(-y), g; kind=Intensities(), flatfield=fill(1.0f4, 32, 16))
  @test parent(reconstruct("ossart", counts; grid..., iterations=20)) ≈ parent(x) rtol = 1e-3
end

@testitem "Iterative: devices" tags = [:iterative, :gpu] setup = [Backends, Blocks] begin
  # on the device against the CPU: the same steps, in another order of the sums
  for name in ("iterative", "ossart"), arrayType in arrayTypes
    reference = parent(reconstruct(name, data; grid...))
    x = reconstruct(name, data; grid..., arrayType)
    @test parent(x) isa Array{Float32}
    @test parent(x) ≈ reference rtol = 1e-4
  end
  # the analytic plans return the image in host memory too
  for arrayType in arrayTypes
    x = reconstruct("fbp", data; grid..., arrayType)
    @test parent(x) isa Array{Float32}
    @test parent(x) ≈ parent(reconstruct("fbp", data; grid...)) rtol = 1e-4
  end
  # a start image from the host
  for arrayType in arrayTypes
    A = OrderedSubsets(JosephProjector(image, g; storage=arrayType), 4)
    @test relerror(solve(CTProblem(A, y; x0=truth), OSSARTSpec(; iterations=1))) < 1e-4
  end
  detector = DetectorSampling(JitteredPoints(2, 1; seed=4))
  for arrayType in arrayTypes
    reference = parent(reconstruct("ossart", data; grid..., detector))
    @test parent(reconstruct("ossart", data; grid..., detector, arrayType)) ≈ reference rtol = 1e-4
  end
end
