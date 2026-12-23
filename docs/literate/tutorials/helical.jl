# # Helical Scans
#
# A circular scan covers only the height that the detector sees at the rotation axis. A longer
# object, such as a patient, does not fit into one such scan. A helical scan moves the source along
# the rotation axis while it turns, so that it passes every height of the object. FDK requires a source that moves on a circle and cannot be used for
# such a scan, but an iterative reconstruction works for any geometry. This tutorial reconstructs a
# long object from a helical scan with the plan `"ossart"`.

using CTReco, ImagePhantoms
using CTReco.Tomograms: axiscoords
using ImagePhantoms: ellipsoid_parameters
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
include(joinpath(pkgdir(CTReco), "docs", "utils", "scans.jl")) #hide
nothing #hide

# ## Simulating an object longer than the detector
#
# We stretch the 3D Shepp-Logan phantom to 96 mm along `z` and reconstruct it on 48 × 48 × 64 voxels
# of 1.5 mm. The data are simulated on a grid twice as fine. All lengths are in mm:

grid = (; recoSize=(48, 48, 64), spacing=(1.5, 1.5, 1.5))
image = GridGeometry(grid.recoSize; grid.spacing, center=(0, 0, 0))
fine = GridGeometry((96, 96, 128); spacing=(0.75, 0.75, 0.75), center=(0, 0, 0))
ellipsoids = ellipsoid(ellipsoid_parameters(; fovs=(72, 72, 96)))
voxelized(grid) = Float32.(phantom(axiscoords(grid, 1), axiscoords(grid, 2), axiscoords(grid, 3), ellipsoids, 2))
x_true = voxelized(image);

# ## Moving the source along the axis
#
# The source is 150 mm from the axis, and a flat detector of 96 × 32 cells of 2 mm is 300 mm from
# the source. At the axis, the detector covers 32 mm along `z`, a third of the object. We compare
# two scans with 120 views per turn. The first is a circular scan in the middle of the object. The
# second is a helix over 6 turns, from 72 mm below the center to 72 mm above it. Its pitch, the
# distance that the source moves along the axis per turn, is 24 mm:

circle = circular_cone_beam(; angles=range(0, 2pi, 121)[1:120], dso=150, dsd=300, nu=96, nv=32, du=2.0)
helix = helical_cone_beam(; angles=range(0, 12pi, 721)[1:720], pitch=24, z0=-72, dso=150, dsd=300, nu=96, nv=32,
                          du=2.0)
data_circle = CTScan(JosephProjector(fine, circle) * voxelized(fine), circle)
data_helix = CTScan(JosephProjector(fine, helix) * voxelized(fine), helix);

# The figure shows one view of each scan, with the path of the source (orange line). The detector
# (blue) covers only a part of the object (gray box) in each view, and only in the helical scan does
# it move along the whole object:

fig = cone_scans_figure([("circular scan, view 1", circle, 1), ("helical scan, view 361", helix, 361)], image) #hide
save("helical_scans.png", fig) #hide
nothing #hide
# ![A view of the circular and of the helical scan](helical_scans.png)

# ## Trying FDK on the helix
#
# FDK checks that the source moves on a circle, and rejects the helix with an error:

try #hide
  reconstruct("fdk", data_helix; grid...)
catch err #hide
  showerror(stdout, err) #hide
end #hide

# For the circular scan, FDK reconstructs the slices that the detector covers:

x_fdk = reconstruct("fdk", data_circle; grid...);

# ## Reconstructing the helix with OS-SART
#
# An iterative reconstruction uses the geometry of each view separately, so the source can move
# along any path. We use 5 passes of OS-SART, which updates the image from one subset of the views
# at a time, with 20 subsets and a positivity constraint.

x_helix = reconstruct("ossart", data_helix; grid..., subsets=20, iterations=5, constraints=[PositiveProjection()]);

# The figure shows the axial slice through the middle and the sagittal slice through the axis, in a
# gray scale from 0.95 to 1.05. The titles show the relative error of the whole volume and the
# structural similarity (SSIM) of the slices as shown ([Reading the error](@ref)):

fig = slices_figure([("phantom", x_true), ("FDK, circular scan", x_fdk), ("OS-SART, helical scan", x_helix)]; #hide
                    z=33, x=25, colorrange=(0.95, 1.05), truth=x_true) #hide
save("helical_slices.png", fig) #hide
nothing #hide
# ![Axial and sagittal slices of the phantom, of FDK of the circular scan and of OS-SART of the helix](helical_slices.png)

# The circular scan only covers a band of slices around its orbit. The helix measures the whole
# object, and OS-SART reconstructs all of it. In this narrow gray scale, its image shows a fine
# pattern of the voxel grid.
#
# There are also analytic methods for helical scans. The method of Katsevich (2002) is exact, and
# many scanners use approximate methods that rebin the data, that is, resample them to a simpler
# geometry. CTReco reconstructs helical scans iteratively.
# [Helical Cone-Beam CT](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/tutorials/helical/)
# of CTOperators.jl compares helical scans of different pitches.
#
# References:
#
# - A. Katsevich, "Theoretically exact filtered backprojection-type inversion algorithm for spiral
#   CT", SIAM J. Appl. Math. 62(6), 2012–2026, 2002.
