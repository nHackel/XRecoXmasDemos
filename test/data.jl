@testitem "CTData: CTScan" tags = [:data] begin
  g = circular_cone_beam(; angles=range(0, 2pi, 9)[1:8], dso=50, dsd=100, nu=6, nv=4, du=1.0)
  y = rand(Float32, 6, 4, 8)
  data = CTScan(y, g)
  @test data isa AbstractCTData
  @test projections(data) === y && scangeometry(data) === g
  @test datakind(data) === LineIntegrals()
  @test darkfield(data) === nothing && flatfield(data) === nothing
  # intensities with fields of the size of the detector or of the projections
  flat, dark = fill(100.0f0, 6, 4), zeros(Float32, 6, 4, 8)
  data = CTScan(y, g; kind=Intensities(), flatfield=flat, darkfield=dark)
  @test datakind(data) === Intensities() && flatfield(data) === flat && darkfield(data) === dark
  @test_throws DimensionMismatch CTScan(rand(6, 4, 7), g)
  @test_throws DimensionMismatch CTScan(y, g; kind=Intensities(), flatfield=ones(4, 6))
  @test_throws ArgumentError CTScan(y, g; flatfield=flat)
  # rays without a detector: fields of the size of the projections only
  rays = RayList(rand(3, 5), rand(3, 5) .+ 2)
  @test_throws DimensionMismatch CTScan(rand(5), rays; kind=Intensities(), flatfield=ones(6, 4))
  @test size(projections(CTScan(rand(5), rays; kind=Intensities(), flatfield=ones(5)))) == (5,)
  @test occursin("CTScan of LineIntegrals 6 x 4 x 8, ConeBeam", sprint(show, CTScan(y, g)))
end

# A package's own data: the interface functions are all a reconstruction needs.
@testitem "CTData: own data type" tags = [:data, :plans] begin
  struct OwnData <: AbstractCTData
    values::Array{Float64,3}
    geometry::ParallelBeam{Float64,Matrix{Float64}}
  end
  CTReco.CTData.projections(d::OwnData) = d.values
  CTReco.CTData.scangeometry(d::OwnData) = d.geometry
  CTReco.CTData.datakind(::OwnData) = LineIntegrals()
  g = parallel_beam(; angles=range(0, pi, 31)[1:30], nu=24, nv=1, du=1.0)
  grid = (; recoSize=(16, 16), spacing=(1, 1), center=(0, 0))
  image = GridGeometry((16, 16); center=(0, 0), space=CTScanner())
  y = rand(datasize(g)...)
  x = reconstruct("fdk", OwnData(y, g); grid...)
  @test parent(x) == FDK(image, g; eltype=Float64) * y
end
