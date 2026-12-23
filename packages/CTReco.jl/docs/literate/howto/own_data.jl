# # Implement the Data Interface
#
# Data from a file format or from another package can be used in every reconstruction of CTReco if
# their type implements [`AbstractCTData`](@ref). The interface has three required functions, which
# return the values, the geometry and the kind of the values. Two optional functions return the dark
# and the flat field of intensities. The data can be read from the file when the reconstruction
# needs them.

using CTReco

# ## Defining a data type
#
# As an example, we use a scan that is stored as raw `Float32` counts in a binary file. The scanner
# is described by a few numbers. The type contains the path and this description, and the values are
# read when `projections` is called.

struct RawScan <: AbstractCTData
  path::String
  angles::Vector{Float64}
  dso::Float64
  dsd::Float64
  nu::Int
  nv::Int
  du::Float64
  air::Float64   # the counts without the object, measured at installation
end

# The three required functions belong to the module `CTReco.CTData`, which CTReco exports:

CTReco.CTData.scangeometry(s::RawScan) =
  circular_cone_beam(; angles=s.angles, s.dso, s.dsd, s.nu, s.nv, s.du)
CTReco.CTData.projections(s::RawScan) =
  reshape(reinterpret(Float32, read(s.path)), s.nu, s.nv, length(s.angles))
CTReco.CTData.datakind(::RawScan) = Intensities()

# The optional functions, [`darkfield`](@ref) and [`flatfield`](@ref), return `nothing` by default.
# Here the flat field is the same for every cell:

CTReco.CTData.flatfield(s::RawScan) = fill(s.air, s.nu, s.nv)

# ## Reconstructing from the file
#
# To try it out, we write a file with the counts of a scan without an object:

path = tempname()
angles = range(0, 2pi, 91)[1:90]
write(path, fill(1.0f4, 64, 32, 90))
scan = RawScan(path, angles, 200, 400, 64, 32, 2.0, 1e4)

# The scan is passed to the plans like any other data:

x = reconstruct("fdk", scan; recoSize=(32, 32, 16))
maximum(abs, x)

# ## Stating the space of the geometry
#
# The geometry of this scanner is given in coordinates of its own, and the images are in the space
# [`CTScanner`](@ref), the default. If a format gives the positions of the source and the detector in
# patient coordinates, the type can state this with a method of `Tomograms.space`, and all images of
# such data are then in this space ([Image Grid and Coordinate Spaces](@ref)):
#
# ```julia
# CTReco.Tomograms.space(::RawScan) = LPS()
# ```
#
# ## Deciding what belongs to the data
#
# The data object describes what was measured, that is, the values, the geometry of the scan and the
# dark and flat fields. Everything else that a reconstruction needs, such as the image grid, the
# filter, the solver or corrections of the geometry, is a parameter of the reconstruction. This way,
# the same data can be reconstructed in different ways.
#
# The values can be any array, including a memory-mapped one (`Mmap.mmap`) for files larger than the
# memory. The reconstruction copies them to its device. The geometry can be any
# `AbstractProjectionGeometry` of CTOperators.jl. The types `ConeBeam`, `ArcConeBeam` and
# `ParallelBeam` describe each view separately and support any trajectory of the source.
