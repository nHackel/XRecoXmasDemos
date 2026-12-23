# # Circular Cone Beam
#
# In a circular cone-beam scan, source and detector turn once around the object, and every view
# measures a whole volume at once. The method of Feldkamp, Davis and Kress (FDK) was developed for
# this scan (Feldkamp, Davis & Kress 1984). This tutorial reconstructs such a scan with the analytic
# plan `"fdk"` and with the iterative plan `"ossart"`.
#
# The two images have different kinds of errors, and the last section shows how to read them.

using CTReco, ImagePhantoms
using CTReco.Tomograms: axiscoords
using ImagePhantoms: ellipsoid_parameters
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
include(joinpath(pkgdir(CTReco), "docs", "utils", "scans.jl")) #hide
nothing #hide

# ## Simulating a circular scan
#
# We use the 3D Shepp-Logan phantom of 64 × 64 × 48 mm along `x`, `y` and `z`, as in
# [Getting Started](@ref). The scan has 180 views over one turn. The source is 200 mm from the
# rotation axis, and a flat detector of 112 × 64 cells of 2 mm is 400 mm from the source. All
# lengths are in mm.

geometry = circular_cone_beam(; angles=range(0, 2pi, 181)[1:180], dso=200, dsd=400, nu=112, nv=64, du=2.0)
ellipsoids = ellipsoid(ellipsoid_parameters(; fovs=(64, 64, 48)))
voxelized(grid) = Float32.(phantom(axiscoords(grid, 1), axiscoords(grid, 2), axiscoords(grid, 3), ellipsoids, 2))
nothing #hide

# The image is reconstructed on voxels of 1 mm. `grid` holds the parameters that choose them
# ([Choose the Image Grid](@ref)), and `image` is the same grid for the phantom. The data are simulated on a grid twice as fine, so
# that the iterative reconstruction does not use the same model as the simulation:

grid = (; recoSize=(64, 64, 48), spacing=(1, 1, 1))
image = GridGeometry(grid.recoSize; grid.spacing, center=(0, 0, 0))
fine = GridGeometry((128, 128, 96); spacing=(0.5, 0.5, 0.5), center=(0, 0, 0))
y = JosephProjector(fine, geometry) * voxelized(fine)
data = CTScan(y, geometry)
x_true = voxelized(image);

# The figure shows two views of the scan, a quarter turn apart. The source (orange dot) moves on a
# circle (orange line) around the image grid (gray box), and the detector (blue) stays opposite to
# it:

fig = cone_scans_figure([("view 1", geometry, 1), ("view 46", geometry, 46)], image) #hide
save("cone_beam_scan.png", fig) #hide
nothing #hide
# ![Two views of the circular scan](cone_beam_scan.png)

# ## Reconstructing with FDK and OS-SART
#
# FDK computes the image in one pass. OS-SART is an iterative method that updates the image from one
# subset of the views at a time. Here it makes 10 passes through the views in 10 subsets, and a
# constraint keeps the image positive. [Analytic or Iterative?](@ref) compares the two kinds of
# methods.

x_fdk = reconstruct("fdk", data; grid...)
x_ossart = reconstruct("ossart", data; grid..., iterations=10, constraints=[PositiveProjection()]);

# The figure shows the axial slice through the middle and the sagittal slice through the axis. The
# gray scale from 0.95 to 1.05 makes the small contrasts inside the skull visible. The titles show
# the relative error of the whole volume and the structural similarity (SSIM) of the slices. Both
# measures are explained below.

fig = slices_figure([("phantom", x_true), ("FDK", x_fdk), ("OS-SART", x_ossart)]; z=25, x=33, #hide
                    colorrange=(0.95, 1.05), truth=x_true) #hide
save("cone_beam_slices.png", fig) #hide
nothing #hide
# ![Axial and sagittal slices of the phantom and of both reconstructions](cone_beam_slices.png)

# The parameters of both plans are set by name. Examples are the window of the filter for FDK
# (`window=:ramp`), the subsets and passes for OS-SART, and penalties such as `TV(λ)` for any
# iterative plan. FDK needs one filtering and one back projection, while OS-SART needs 10
# projections and back projections of all views in this example.
#
# ## Reading the error
#
# OS-SART has the lower relative error, `‖x − x_true‖ / ‖x_true‖`, but FDK looks cleaner. The
# difference between each image and the phantom shows why. It is displayed in a wider scale from
# -0.5 to 0.5:

fig = slices_figure([("FDK - phantom", parent(x_fdk) .- x_true), ("OS-SART - phantom", parent(x_ossart) .- x_true)]; #hide
                    z=25, x=33, colorrange=(-0.5, 0.5), colormap=:balance, label="difference") #hide
save("cone_beam_differences.png", fig) #hide
nothing #hide
# ![Differences of both reconstructions from the phantom](cone_beam_differences.png)

# The largest differences are at the skull. Its value is 2, so the gray scale above shows it as
# white in every image and hides these errors. The relative error sums the squares of all
# differences, and the skull dominates it. The Hann window of FDK blurs the edges of the skull,
# while OS-SART keeps them sharper. Inside the head, at least two voxels away from other tissue, the
# root mean square errors of the two are close:

(FDK=interior_error(x_fdk, x_true), OSSART=interior_error(x_ossart, x_true))

# In this region, the errors of OS-SART alternate from voxel to voxel, which the narrow gray scale
# makes visible as a pattern. The SSIM (Wang et al. 2004) compares the mean, the contrast and the
# structure of small neighborhoods, and is 1 for equal images. The titles show the SSIM of the
# slices as displayed, with the values cut off at the ends of the gray scale. It is therefore
# affected by the visible pattern, and FDK has the higher value. In a gray scale from 0 to 2, which
# includes the skull, OS-SART has the higher value:

(FDK=round(ssim(parent(x_fdk)[:, :, 25], x_true[:, :, 25], (0, 2)); digits=2),
 OSSART=round(ssim(parent(x_ossart)[:, :, 25], x_true[:, :, 25], (0, 2)); digits=2))

# Neither of the two numbers alone describes the quality of an image. The tutorials and guides
# therefore show both, and always compute the SSIM in the gray scale of the figure.
#
# ## Next steps
#
# - [Reconstruct with FDK](@ref) shows how to set the window of the filter and the redundancy
#   weighting.
# - [Short Scans](@ref) reconstructs scans that cover less than a full turn.
# - [Helical Scans](@ref) reconstructs a scan in which the source also moves along the axis, so that
#   FDK cannot be used.
# - [Circular Cone-Beam CT](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/tutorials/cone_beam/)
#   of CTOperators.jl shows which information a circular orbit does not measure away from its plane.
#
# References:
#
# - L. A. Feldkamp, L. C. Davis, J. W. Kress, "Practical cone-beam algorithm", J. Opt. Soc. Am. A
#   1(6), 612–619, 1984.
# - Z. Wang, A. C. Bovik, H. R. Sheikh, E. P. Simoncelli, "Image quality assessment: from error
#   visibility to structural similarity", IEEE Transactions on Image Processing 13(4), 600–612, 2004.
