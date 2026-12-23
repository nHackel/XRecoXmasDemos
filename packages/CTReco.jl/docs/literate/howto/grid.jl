# # Choose the Image Grid
#
# A scanner measures line integrals, and the voxels of the image are a choice of the user. Every
# plan of CTReco takes the same parameters for them. Only the number of voxels, `recoSize`, has to
# be given. This guide shows how to set the size and the position of the voxels, and what happens if
# the image is too small or the voxels are too large or too small.
# [Image Grid and Coordinate Spaces](@ref) explains the defaults and the parameter `space`.

using CTReco, ImagePhantoms
using CTReco.Tomograms: axiscoords
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
nothing #hide

# The printed lengths are rounded:

rounded(v) = Tuple(round.(v; digits=3) .+ 0.0);

# The example is a slice of the Shepp-Logan phantom, 96 mm wide, and a parallel-beam scan with 120
# views and 128 cells of 1 mm:

shepp = shepp_logan(SheppLoganToft(); fovs=(96, 96))
voxelized(grid) = Float32.(phantom(axiscoords(grid, 1), axiscoords(grid, 2), shepp, 2))
fine = GridGeometry((256, 256); spacing=(0.5, 0.5), center=(0, 0))
scan = parallel_beam(; angles=range(0, pi, 121)[1:120], nu=128, nv=1, du=1.0)
data = CTScan(JosephProjector(fine, scan) * voxelized(fine), scan);

# ## Setting the number of voxels
#
# With `recoSize` alone, the image covers the region that the scan measures. Here it is as wide as
# the detector, 128 mm, so 128 pixels have a spacing of 1 mm:

x_128 = reconstruct("fbp", data; recoSize=(128, 128))
(fov=rounded(fov(geometry(x_128))), spacing=rounded(spacing(geometry(x_128))))

# `recoSize` has three entries for a volume and two for a slice. With fewer pixels, the same region
# is divided into larger ones:

x_32 = reconstruct("fbp", data; recoSize=(32, 32))
rounded(spacing(geometry(x_32)))

# ## Setting the size of the voxels
#
# The size of the voxels is set either directly with `spacing` or through the extent of the image
# with `fov`. These two calls give the same image:

x_object = reconstruct("fbp", data; recoSize=(96, 96), spacing=(1, 1))
x_same = reconstruct("fbp", data; recoSize=(96, 96), fov=(96, 96))
parent(x_object) == parent(x_same)

# ## Moving the image
#
# The image is centered on the rotation axis. `center` moves it. Together with a smaller spacing, it
# selects a part of the object:

x_part = reconstruct("fbp", data; recoSize=(64, 64), spacing=(0.5, 0.5), center=(0, -28));

# The figure shows the four images at their positions, in a gray scale from 0 to 0.4:

fig = grids_figure([("32 × 32, whole region", x_32), ("128 × 128, whole region", x_128), #hide
                    ("96 × 96, 1 mm", x_object), ("64 × 64, 0.5 mm, moved", x_part)]; #hide
                   colorrange=(0, 0.4), limits=(-64, 64, -64, 64), rows=2) #hide
save("grid_images.png", fig) #hide
nothing #hide
# ![The same scan reconstructed on four grids](grid_images.png)

# ## Covering the object in iterative reconstructions
#
# FDK and filtered back projection compute every voxel separately, so the image may show any part of
# the object. An iterative reconstruction is different. It explains the measured values with the
# voxels of the image, so the attenuation outside the image is moved into it. We reconstruct the
# middle 48 mm of the object with both methods, and once the whole object with OS-SART:

small = (; recoSize=(48, 48), spacing=(1, 1))
x_fbp = reconstruct("fbp", data; small...)
x_small = reconstruct("ossart", data; small..., constraints=[PositiveProjection()])
x_whole = reconstruct("ossart", data; recoSize=(96, 96), spacing=(1, 1), constraints=[PositiveProjection()]);

fig = grids_figure([("FBP, 48 mm", x_fbp), ("OS-SART, 48 mm", x_small), ("OS-SART, 96 mm", x_whole)]; #hide
                   colorrange=(0, 0.4), limits=(-48, 48, -48, 48)) #hide
save("grid_truncated.png", fig) #hide
nothing #hide
# ![A part of the object with FBP and OS-SART, and the whole object with OS-SART](grid_truncated.png)

# The small image of OS-SART is wrong, while that of filtered back projection shows the middle of the
# object. For an iterative reconstruction, choose an image that contains everything in the beam,
# including the table, and cut out the part of interest afterwards:

x_cut = x_whole[25:72, 25:72]
rounded(fov(geometry(x_cut)))

# ## Choosing a sensible spacing
#
# The detector limits the detail in the image. A natural voxel size is the width of a detector cell
# scaled to the rotation axis, `du * dso / dsd` for a cone beam and `du` for a parallel beam. Larger
# voxels lose detail, as in the first image above. Much smaller ones add computation but no detail.
#
# The number of voxels grows quickly. Half the spacing means 4 times the pixels in a slice and 8
# times the voxels in a volume:

[(recoSize=(n, n, n), megabytes=round(Int, sizeof(Float32) * n^3 / 2^20)) for n in (128, 256, 512, 1024)]

# This is the memory of one image in `Float32`. An iterative solver stores several images of this
# size. It helps to find the parameters of a reconstruction with a small `recoSize` first.
#
# ## Reconstructing scans without a default
#
# For a helical scan, the extent along the axis is not derived, and `fov` or `spacing` has to be
# given:

helix = helical_cone_beam(; angles=range(0, 4pi, 49), pitch=10, dso=100, dsd=200, nu=32, nv=8, du=2.0)
data_helix = CTScan(zeros(Float32, datasize(helix)), helix)
try #hide
  reconstruct("ossart", data_helix; recoSize=(16, 16, 16))
catch err #hide
  showerror(stdout, err) #hide
end #hide

# With a spacing, the image is centered at the middle of the path of the source:

x = reconstruct("ossart", data_helix; recoSize=(16, 16, 16), spacing=(2, 2, 2), iterations=1)
rounded(fov_center(geometry(x)))

# A list of rays (`RayList`) has no rotation axis either, and `center` is needed as well.
#
# ## Reusing the choices for several scans
#
# An algorithm derives open parameters from each scan separately. Two scans with detectors of
# different width therefore give images with different spacing:

algorithm = build(CTRecoPlan("fbp"; recoSize=(64, 64)))
wide = parallel_beam(; angles=range(0, pi, 121)[1:120], nu=128, nv=1, du=2.0)
data_wide = CTScan(JosephProjector(fine, wide) * voxelized(fine), wide)
[rounded(spacing(geometry(reconstruct(algorithm, d)))) for d in (data, data_wide)]

# To compare images voxel by voxel, for example of a series of scans, set `spacing` or `fov`, and
# `center`.
