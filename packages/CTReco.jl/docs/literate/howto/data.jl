# # Create Data from Arrays
#
# The input of a reconstruction in CTReco is a data object. It contains the measured values, the
# geometry of the scan and the kind of the values. [`CTScan`](@ref) holds such data in memory. This
# guide creates it from line integrals and from intensities with their dark and flat fields, and
# shows how to use a geometry of Sinograms.jl. [Implement the Data Interface](@ref) shows how to use
# data from a file format.

using CTReco, Sinograms

# ## Wrapping line integrals
#
# The geometry of the scan comes from CTOperators.jl (exported by CTReco), for example a circular
# cone-beam scan with 360 views and a detector of 256 × 128 cells. The array of values must have the
# data size of the geometry, that is, the number of cells in a detector row (along `u`), the number
# of cells in a detector column (along `v`) and the number of views.

geometry = circular_cone_beam(; angles=range(0, 2pi, 361)[1:360], dso=500, dsd=1000, nu=256, nv=128, du=1.0)
datasize(geometry)

#-

y = rand(Float32, 256, 128, 360)   # line integrals, for example from a file
data = CTScan(y, geometry)

# By default the values are line integrals, [`LineIntegrals`](@ref). The reconstruction uses the
# element type of the values, so `Float64` values give a `Float64` image.
#
# ## Adding dark and flat fields
#
# Measured counts are [`Intensities`](@ref). The dark field is measured with the tube off, and the
# flat field with the tube on and no object. Both are arrays with either one value per cell (the
# size of the detector) or one value per cell and view (the size of the projections):

counts = rand(Float32, 256, 128, 360)
dark = fill(100.0f0, 256, 128)
flat = fill(1.0f4, 256, 128)
data = CTScan(counts, geometry; kind=Intensities(), darkfield=dark, flatfield=flat)

# The plans convert intensities to line integrals before the reconstruction. By default, they use
# the dark and the flat field of the data. [Correct Dark Field, Flat Field and Drift](@ref) shows
# the options. If the data contain no such fields, they are set as parameters. For example,
# `flat=ConstantFlatField(1e4)` sets a known intensity without the object.
#
# ## Catching wrong sizes
#
# Sizes are checked when the data are created:

try #hide
  CTScan(rand(Float32, 256, 128, 359), geometry)
catch err #hide
  showerror(stdout, err) #hide
end #hide

# ## Using a geometry of Sinograms.jl
#
# Geometries that `projection_geometry` of CTOperators.jl can convert, such as those of
# Sinograms.jl, can be passed directly. The example is a fan beam with an arc detector:

rg = SinoFanArc(; nb=128, d=1.0f0, na=180, dsd=400.0f0, dod=200.0f0)
data = CTScan(rand(Float32, 128, 1, 180), rg)
scangeometry(data)

# 2D data of Sinograms.jl have the size `(nb, na)`. CTReco needs an additional dimension of length 1
# for the single detector row, which `reshape(sino, nb, 1, na)` adds. See
# [Use Geometries of Sinograms.jl](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/howto/sinograms/)
# of CTOperators.jl for the conversion.
