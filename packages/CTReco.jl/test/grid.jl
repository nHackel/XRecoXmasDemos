@testitem "Image grid: defaults from the scan" tags = [:plans] begin
  g = circular_cone_beam(; angles=range(0, 2pi, 25)[1:24], dso=60, dsd=100, nu=24, nv=12, du=1.2, offset_v=2)
  data = CTScan(rand(Float32, datasize(g)), g)
  algo = AnalyticReconstruction
  n = (16, 18, 8)
  image = ImageGridParameters(; recoSize=n)(algo, data)
  @test size(image) == n && space(image) == CTScanner()
  @test fov(image) ≈ fov(g) && fov_center(image) ≈ fov_center(g)
  # the choices of the user
  image = ImageGridParameters(; recoSize=n, fov=(8, 9, 2), center=(1, 2, 3))(algo, data)
  @test Tuple(spacing(image)) == (0.5, 0.5, 0.25) && fov_center(image) ≈ [1, 2, 3]
  image = ImageGridParameters(; recoSize=n, spacing=(1, 2, 3), space=LPS())(algo, data)
  @test Tuple(spacing(image)) == (1, 2, 3) && space(image) == LPS() && fov_center(image) ≈ fov_center(g)
  # a slice, with the extent along x and y only
  fan = parallel_beam(; angles=range(0, pi, 31)[1:30], nu=24, nv=1, du=0.5)
  slice = ImageGridParameters(; recoSize=(16, 16))
  @test fov(slice(algo, CTScan(rand(datasize(fan)...), fan))) ≈ [12, 12]
  # one algorithm for several scans: each gets its own grid, in any order
  algorithm = build(CTRecoPlan("fbp"; recoSize=(16, 16)))
  wide = parallel_beam(; angles=range(0, pi, 31)[1:30], nu=24, nv=1, du=2.0)
  for (h, width) in ((fan, 12), (wide, 48), (fan, 12))
    @test fov(reconstruct(algorithm, CTScan(rand(datasize(h)...), h)) |> geometry) ≈ [width, width]
  end
  # a helix has a center but no extent
  helix = helical_cone_beam(; angles=range(0, 4pi, 49), pitch=10, dso=60, dsd=100, nu=24, nv=12, du=1.2)
  scan = CTScan(rand(Float32, datasize(helix)), helix)
  @test_throws ArgumentError ImageGridParameters(; recoSize=n)(algo, scan)
  @test fov_center(ImageGridParameters(; recoSize=n, spacing=(1, 1, 1))(algo, scan)) ≈ [0, 0, 10]
  # rays without a detector: everything has to be given
  rays = CTScan(rand(5), RayList(rand(3, 5), rand(3, 5) .+ 2))
  @test_throws ArgumentError ImageGridParameters(; recoSize=n, spacing=(1, 1, 1))(algo, rays)
  @test size(ImageGridParameters(; recoSize=n, spacing=(1, 1, 1), center=(0, 0, 0))(algo, rays)) == n
end

@testitem "Image grid: invalid choices" tags = [:plans] begin
  @test_throws UndefKeywordError ImageGridParameters()
  @test_throws AssertionError ImageGridParameters(; recoSize=(16,))
  @test_throws AssertionError ImageGridParameters(; recoSize=(16, 0))
  @test_throws AssertionError ImageGridParameters(; recoSize=(16, 16), fov=(1, 1), spacing=(1, 1))
  @test_throws AssertionError ImageGridParameters(; recoSize=(16, 16), fov=(1, 1, 1))
  @test_throws AssertionError ImageGridParameters(; recoSize=(16, 16), spacing=(1, 0))
  @test_throws AssertionError ImageGridParameters(; recoSize=(16, 16), center=(1, 0, 0))
end

@testitem "Image grid: space" tags = [:plans, :data] begin
  # a type of data that states its space, as intensities: the preprocessing keeps the space
  struct PatientData <: AbstractCTData
    values::Array{Float64,3}
    geometry::ParallelBeam{Float64,Matrix{Float64}}
  end
  CTReco.CTData.projections(d::PatientData) = d.values
  CTReco.CTData.scangeometry(d::PatientData) = d.geometry
  CTReco.CTData.datakind(::PatientData) = Intensities()
  CTReco.Tomograms.space(::PatientData) = LPS()
  g = parallel_beam(; angles=range(0, pi, 31)[1:30], nu=24, nv=1, du=1.0)
  y = rand(datasize(g)...)
  flat = ConstantFlatField(1.0)
  for name in ("fbp", "ossart")
    reference = reconstruct(name, CTScan(y, g); recoSize=(16, 16))
    x = reconstruct(name, PatientData(exp.(-y), g); recoSize=(16, 16), flat)
    @test space(reference) == CTScanner() && space(x) == LPS() && parent(x) ≈ parent(reference)
    # the parameter over the space of the data; it names the space and changes no value
    x = reconstruct(name, CTScan(y, g); recoSize=(16, 16), space=RAS())
    @test space(x) == RAS() && parent(x) ≈ parent(reference)
  end
end
