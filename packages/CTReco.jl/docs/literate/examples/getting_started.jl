# # Getting Started
#
# This page reconstructs the 3D Shepp-Logan phantom from a simulated circular cone-beam scan. We
# define the scan, simulate its data and reconstruct the image with the plan `"fdk"`.

using CTReco, ImagePhantoms
using CTReco.Tomograms: axiscoords
using ImagePhantoms: ellipsoid_parameters
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
include(joinpath(pkgdir(CTReco), "docs", "utils", "scans.jl")) #hide
nothing #hide

# ## Describing the scan
#
# The geometry of a scan describes the positions of the source and the detector in each view, that
# is, for each measured projection. We use a circular scan with a flat detector and 180 views over
# one turn. The source is 200 mm from the rotation axis, and the detector is 400 mm from the source.
# The detector has 112 × 64 cells of 2 mm. All lengths are in mm. The function `circular_cone_beam`
# comes from CTOperators.jl, whose names CTReco exports:

geometry = circular_cone_beam(; angles=range(0, 2pi, 181)[1:180], dso=200, dsd=400, nu=112, nv=64, du=2.0)

# ## Simulating the measurement
#
# The phantom is defined on a grid of 64 × 64 × 48 voxels of 1 mm. Its line integrals, the integrals
# of the image along the rays, are computed by the forward projection with Joseph's method. The
# result has one value per detector cell and view.

image = GridGeometry((64, 64, 48); center=(0, 0, 0))
ellipsoids = ellipsoid(ellipsoid_parameters(; fovs=(64, 64, 48)))
x_true = Float32.(phantom(axiscoords(image, 1), axiscoords(image, 2), axiscoords(image, 3), ellipsoids, 2))
y = JosephProjector(image, geometry) * x_true
size(y)

# The figure shows the scan in 3D, with the source (orange dot) on its path around the image grid
# (gray box), and the detector of the first view (blue) with some of its rays:

fig = cone_scans_figure([("view 1", geometry, 1)], image) #hide
save("getting_started_scan.png", fig) #hide
nothing #hide
# ![The first view of the circular scan](getting_started_scan.png)

# The input of a reconstruction is a data object. Here we use a [`CTScan`](@ref), which contains the
# values and the geometry of the scan and by default treats the values as line integrals. For data
# from a file, a custom type can implement the interface [`AbstractCTData`](@ref) instead.

data = CTScan(y, geometry)

# ## Reconstructing with FDK
#
# The plan `"fdk"` reconstructs with [`FDK`](@ref), the method of Feldkamp, Davis and Kress for
# circular cone-beam scans. It filters the data and back projects them into the image. The voxels of
# the image are parameters of the reconstruction. `recoSize` is their number along `x`, `y` and `z`
# and has to be given. We also set their size, `spacing`, to that of the phantom. The image is
# centered on the rotation axis ([Choose the Image Grid](@ref)). The result is a `Tomogram`, the
# values together with their grid:

grid = (; recoSize=(64, 64, 48), spacing=(1, 1, 1))
x = reconstruct("fdk", data; grid...)
typeof(x)

# The figure shows the axial slice through the middle and the sagittal slice through the axis. The
# gray scale from 0.95 to 1.05 makes the small contrasts inside the skull visible:

fig = slices_figure([("phantom", x_true), ("FDK", x)]; z=25, x=33, colorrange=(0.95, 1.05)) #hide
save("getting_started.png", fig) #hide
nothing #hide
# ![Axial and sagittal slices of the phantom and the FDK reconstruction](getting_started.png)

# The plan has the parameters of its two steps, [`LineIntegralParameters`](@ref) and
# [`FDKParameters`](@ref). For example, the window of the filter can be changed:

x_ramp = reconstruct("fdk", data; grid..., window=:ramp);

# If the data are measured intensities, the plan first converts them into line integrals. To show
# this, we simulate intensities. The values of the phantom are relative, so we multiply them by 0.02
# per mm, about the attenuation coefficient of water. Without the object, each cell measures 10^4
# photons, and these intensities are the flat field. The reconstruction is 0.02 times the one above,
# up to rounding:

intensities = 1.0f4 .* exp.(-0.02f0 .* y)
flat = fill(1.0f4, 112, 64)
x_intensities = reconstruct("fdk", CTScan(intensities, geometry; kind=Intensities(), flatfield=flat); grid...)
maximum(abs, parent(x_intensities) ./ 0.02f0 .- parent(x))

# ## Next steps
#
# - [Circular Cone Beam](@ref) compares FDK with an iterative reconstruction of this scan, and the
#   other tutorials reconstruct other kinds of scans.
# - [From Raw Intensities](@ref) corrects measured intensities step by step.
# - [Configure a Reconstruction with Plans](@ref) describes the plans and their parameters.
# - [Analytic or Iterative?](@ref) explains when to use which kind of reconstruction.
