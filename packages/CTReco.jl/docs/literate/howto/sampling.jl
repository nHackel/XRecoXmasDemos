# # Sample the Detector Cells
#
# A detector cell measures the radiation over its whole area, but the projectors trace one ray
# through its center. When the cells are large compared to the voxels, the rays miss parts of the
# voxels, and the reconstruction shows a pattern. With the keyword `detector`, the iterative plans
# trace several rays per cell and average them. This guide reconstructs data of large cells with one
# and with four rays per cell.

using CTReco, ImagePhantoms
using CTReco.Tomograms: axiscoords
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
include(joinpath(pkgdir(CTReco), "docs", "utils", "scans.jl")) #hide
nothing #hide

# ## Simulating large cells
#
# The example uses the Shepp-Logan phantom on 128 × 128 pixels of 0.5 mm and a parallel-beam scan
# with 180 views and 48 cells of 2 mm, so that a cell is as wide as four pixels. A real cell
# averages over its area. To simulate this, the data average 16 rays per cell through the phantom on
# a grid twice as fine:

grid = (; recoSize=(128, 128), spacing=(0.5, 0.5))
image = GridGeometry(grid.recoSize; grid.spacing, center=(0, 0))
fine = GridGeometry((256, 256); spacing=(0.25, 0.25), center=(0, 0))
shepp = shepp_logan(SheppLoganToft(); fovs=(64, 64))
voxelized(grid) = Float32.(phantom(axiscoords(grid, 1), axiscoords(grid, 2), shepp, 2))
x_true = voxelized(image)
geometry = parallel_beam(; angles=range(0, pi, 181)[1:180], nu=48, nv=1, du=2.0)
cells = DetectorSampling(RegularPoints(16, 1))
data = CTScan(sampled(JosephProjector(fine, geometry); detector=cells) * voxelized(fine), geometry);

# ## Tracing four rays per cell
#
# The figure shows the rays (orange) of three neighboring cells (blue) through the pixels of the
# image (gray). With one ray per cell, whole columns of pixels lie between the rays of a view:

fig = cell_rays_figure((1, 4); du=2.0, dx=0.5) #hide
save("sampling_rays.png", fig) #hide
nothing #hide
# ![Rays of three detector cells, one and four per cell](sampling_rays.png)

# We reconstruct with 10 passes of SART and a positivity constraint, first with one ray per cell and
# then with four. `RegularPoints(4, 1)` divides each cell into four subcells and places a ray at the
# center of each one. In 2D, all rays stay in the plane of the image:

x_one = reconstruct("sart", data; grid..., iterations=10, constraints=[PositiveProjection()])
x_four = reconstruct("sart", data; grid..., iterations=10, constraints=[PositiveProjection()],
                     detector=DetectorSampling(RegularPoints(4, 1)));

# The images are shown in a gray scale from 0 to 0.4. The titles show the relative error and the
# structural similarity (SSIM) of the image as shown ([Reading the error](@ref)):

fig = images_figure([("phantom", x_true), ("one ray per cell", x_one), ("four rays per cell", x_four)]; #hide
                    colorrange=(0, 0.4), truth=x_true) #hide
save("sampling_images.png", fig) #hide
nothing #hide
# ![Reconstructions with one and with four rays per cell](sampling_images.png)

# With one ray per cell, the reconstruction shows rings. With four rays per cell, the rings are
# weaker. In both cases, the cell size of 2 mm limits the resolution.
#
# ## Placing and weighting the rays
#
# - The positions of the rays are set by the point strategies of CTOperators.jl:
#   - `RegularPoints(su, sv)` places them on a regular grid of subcells.
#   - `JitteredPoints(su, sv)` moves them randomly within their subcells. The positions are fixed
#     per view and the same in every call.
#   - `RandomPoints(K)` places them anywhere in the cell.
#   - `GaussianPoints(K, σ)` distributes them normally about the center.
# - `weights=GaussianWeights(σ)` weights the rays by their distance from the center.
# - Siddon's and Joseph's methods trace all rays of a cell in one projection. The voxel-driven
#   projector runs one projection per ray and needs points that are the same in every cell
#   (`RegularPoints`, `Points`). The distance-driven projector already averages over the cell and
#   does not accept the keyword.
# - The computation time grows with the number of rays.
# - The rays of a view do not depend on the choice of the ordered subsets.
#
# Analytic reconstructions (`"fdk"`, `"fbp"`) do not support the keyword, because their filter
# assumes data with one ray per cell.
#
# [Sampling the Detector Cells](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/explanation/sampling/)
# of CTOperators.jl explains the choices of points and weights.
