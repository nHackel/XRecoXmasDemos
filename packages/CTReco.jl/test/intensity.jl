# The intensity model (src/core/iterative/intensity.jl): its values, derivatives and devices.

@testsnippet SamplingProblem begin
  using LinearAlgebra, Adapt
  sampling_image() = GridGeometry((16, 14, 12); spacing=(1.0, 1.1, 0.9), center=(0, 0, 0))
  sampling_scan(detector) = circular_cone_beam(; angles=range(0, 2pi, 6)[1:5], dso=40, dsd=80, nu=24, nv=20, du=1.5,
                                               detector)
  rel(a, b) = norm(a - b) / norm(b)
end

# On every device and element type under test: the model gives the values of the Float64 model on the
# CPU within the Float32 rounding of the projectors (sqrt(eps(T))), on the device of the projector,
# and its gradient runs as the operator of a solver.
@testitem "Intensity model: devices" tags = [:intensity, :gpu] setup = [Backends, SamplingProblem] begin
  using RegularizedLeastSquares: FISTA, solve!
  image = sampling_image()
  x = 0.05 .* rand(size(image)...)
  cell = DetectorSampling(RegularPoints(2); weights=GaussianWeights(0.5))
  for arrayType in arrayTypes, T in floatTypes, detector in (:flat, :arc),
      P in (JosephProjector, VoxelDrivenProjector)
    @testset "$P, $detector, $arrayType{$T}" begin
      g = sampling_scan(detector)
      m = IntensityModel(P(image, g; eltype=T, storage=arrayType); detector=cell)
      mref = IntensityModel(P(image, g; eltype=Float64); detector=cell)
      xd = adapt(arrayType{T}, x)
      p = m(xd)
      @test p isa arrayType && isapprox(Array(p), mref(x); rtol=sqrt(eps(T)))
      # a step of FISTA from x on data y = 0 is x - rho * gradient
      G, Gref = IntensityGradient(m, zero(p)), IntensityGradient(mref, zeros(datasize(mref)))
      rho = 1e-4
      z = solve!(FISTA(; AHA=G, rho=T(rho), iterations=1), zero(vec(xd)); x0=vec(xd))
      @test z isa arrayType && isapprox(Array(z), vec(x) .- rho .* (Gref * vec(x)); rtol=sqrt(eps(T)))
    end
  end
end

# The intensity model p(x) = -log sum_k w_k exp(-(A_k x)): never above the mean of the line
# integrals (Jensen, up to rounding); its second-order term is half the weighted variance of the
# samples; its Jacobian at 0 is the linear model, elsewhere the derivative of p (finite
# differences); the gradient is J(x)ᵀ (p(x) - y).
@testitem "Intensity model: values and derivatives" tags = [:intensity] setup = [SamplingProblem] begin
  using CTReco: jacobian, gradient!
  using CTOperators: sample_weights
  image = sampling_image()
  op = JosephProjector(image, sampling_scan(:flat); eltype=Float64)
  cell = DetectorSampling(RegularPoints(2); weights=GaussianWeights(0.6))
  m = IntensityModel(op; detector=cell)
  lin = sampled(op; detector=cell, execution=:sequential)
  x = 0.05 .* rand(size(image)...)       # line integrals of order 1
  p = m(x)
  @test size(p) == datasize(op) && all(p .<= lin * x .+ 1e-14 .* abs.(lin * x))
  @test any(p .< lin * x .- 1e-6)        # the effect is there
  @test vec(p) == m(vec(x))

  # p_lin - p = Var/2 - kappa3/6 + O(eps^4) for the projections eps q of the samples, so
  # (p_lin - p)/eps^2 - Var/2 is at most eps * max|q - mean|^3 / 6 in magnitude, plus rounding: the
  # log-sum-exp forms p as -(M + log S) with M and log S of the size of |log w|, so p is off by a
  # few eps(Float64) * (|log w| + 1), divided by eps^2
  e = 1e-3
  B = stacked(op; detector=cell)
  q = B * x
  w = cat((reshape(v, 1, 1, :) for v in sample_weights(B))...; dims=4)
  mean = sum(w .* q; dims=4)
  var = dropdims(sum(w .* (q .- mean) .^ 2; dims=4); dims=4)
  dev = dropdims(maximum(abs.(q .- mean); dims=4); dims=4)
  lhs = (lin * (e .* x) .- m(e .* x)) ./ e^2
  logw = maximum(abs, log.(w))
  @test all(abs.(lhs .- var ./ 2) .<= e .* dev .^ 3 ./ 6 .+ 8 * eps() * (logw + 1) / e^2)

  @test isapprox(jacobian(m, zero(x)) * x, lin * x; rtol=1e-14)
  # central differences: truncation h^2/6 |p'''| with |p'''| <= max_k |A_k v|^3 (derivatives of a
  # log-sum-exp of linear forms), rounding about 4 eps |p| / h
  v = 0.05 .* randn(size(image)...)
  h = 1e-4
  Jv = jacobian(m, x) * v
  av = maximum(abs, B * v)
  fd = (m(x .+ h .* v) .- m(x .- h .* v)) ./ (2h)
  @test maximum(abs.(fd .- Jv)) <= h^2 / 6 * av^3 + 4 * eps() * maximum(abs, p) / h
  # the Jacobian is an exact adjoint pair; the gradient is its adjoint applied to the residual
  J = jacobian(m, x)
  yd = rand(datasize(op)...)
  @test isapprox(dot(J * v, yd), dot(v, adjoint(J) * yd); rtol=1e-12)
  y = lin * x
  g = similar(x)
  gradient!(g, m, x, y)
  @test isapprox(g, adjoint(J) * (p .- y); rtol=1e-12)
  G = IntensityGradient(m, y)
  @test size(G) == (prod(size(image)), prod(size(image))) && eltype(G) == Float64
  @test isapprox(G * vec(x), vec(g); rtol=1e-14)
  # any points that are the same in every cell; jittered points need a projector that stacks them
  # in its kernel
  @test IntensityModel(op; detector=DetectorSampling(Points([-0.25 0.25; 0.0 0.0])))(x) isa Array{Float64,3}
  @test_throws ArgumentError IntensityModel(op; detector=DetectorSampling(JitteredPoints(2)))
end
