# # From Raw Intensities
#
# A scanner does not measure line integrals directly. Each detector cell counts photons with its own
# gain, and its electronics add an offset. In addition, the tube does not emit exactly the same
# number of photons in every view. This tutorial simulates such raw intensities, first reconstructs
# them with a conversion to line integrals that ignores these effects, and then corrects the
# artifacts step by step with the preprocessing parameters of CTReco.
# [What a CT Scanner Measures](@ref) explains the steps.

using CTReco, ImagePhantoms, Random
using CTReco.Tomograms: axiscoords
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
include(joinpath(pkgdir(CTReco), "docs", "utils", "scans.jl")) #hide
nothing #hide

# ## Setting up the scan
#
# We use the Shepp-Logan phantom on 128 × 128 pixels of 1 mm. Its values are multiplied by 0.1 to
# obtain an attenuation per mm. The skull then has 0.1 per mm, and the inside 0.02 to 0.03 per mm,
# which is about the attenuation of water. The parallel-beam scan has 180 views and 192 cells of 1
# mm. The detector is wider than the object, so the object never shadows the 16 cells at each edge.

grid = (; recoSize=(128, 128), spacing=(1, 1))
image = GridGeometry(grid.recoSize; grid.spacing, center=(0, 0))
fine = GridGeometry((256, 256); spacing=(0.5, 0.5), center=(0, 0))
shepp = shepp_logan(SheppLoganToft(); fovs=(128, 128))
mu(grid) = 0.1f0 .* Float32.(phantom(axiscoords(grid, 1), axiscoords(grid, 2), shepp, 2))
x_true = mu(image)
geometry = parallel_beam(; angles=range(0, pi, 181)[1:180], nu=192, nv=1, du=1.0)
p = JosephProjector(fine, geometry) * mu(fine);   # the line integrals

# ## Simulating raw counts
#
# Without the object a cell would count `I0 = 10^4` photons. Every cell has its own gain, within ±5
# %, and an offset of about 100 counts. The output of the tube drifts by up to 3 % over the scan.
# The counts contain Poisson noise, whose standard deviation is the square root of the expected
# count. Here we approximate it by a normal distribution.

Random.seed!(1)
I0 = 1.0f4
gain = 1 .+ 0.05f0 .* (2 .* rand(Float32, 192, 1) .- 1)
offset = 100 .+ 10 .* randn(Float32, 192, 1)
drift = reshape(1 .+ 0.03f0 .* sin.(range(0, 3, 180)), 1, 1, 180)
expected = gain .* I0 .* drift .* exp.(-p) .+ offset
counts = expected .+ sqrt.(expected) .* randn(Float32, size(expected));

# Before the scan, the scanner measures a dark field with the tube off, and a flat field (an air
# scan) with the tube on and no object. Each is the mean of many frames and therefore contains
# little noise.

dark = offset
flat = gain .* I0 .+ offset
data = CTScan(counts, geometry; kind=Intensities(), darkfield=dark, flatfield=flat)

# The figure shows the counts and the line integrals of the object. The object absorbs photons, so
# it is dark in the counts. The different gains of the cells cause horizontal stripes:

fig = sinograms_figure([("raw intensities", "counts", counts), ("line integrals", "line integral", p)]) #hide
save("raw_intensities_counts.png", fig) #hide
nothing #hide
# ![Raw counts and line integrals of the scan](raw_intensities_counts.png)

# ## Correcting step by step
#
# [`LineIntegralParameters`](@ref) turn intensities into line integrals, `-log((I - D) / (F - D))`.
# They have three exchangeable parts: the offset `D` (`dark`), the intensity without the object
# and without the offset, `F - D` (`flat`) and the drift of the tube (`drift`). These parts are parameters of every plan. We
# compare four reconstructions with filtered back projection, which use the following corrections:
#
# 1. no offset and the same intensity `I0` for every cell, as if the detector were ideal;
# 2. the dark field of the data as the offset, and still `I0` for every cell;
# 3. the dark and the flat field of the data, the defaults;
# 4. additionally the drift, from the cells at the edges of the detector ([`ReferenceCells`](@ref)).

edges = [1:16; 177:192]
x_ideal = reconstruct("fbp", data; grid..., dark=NoDarkField(), flat=ConstantFlatField(I0))
x_dark = reconstruct("fbp", data; grid..., flat=ConstantFlatField(I0))
x_flat = reconstruct("fbp", data; grid...)
x_drift = reconstruct("fbp", data; grid..., drift=ReferenceCells(; columns=edges));

# The images are shown in a gray scale from 0 to 0.04 per mm. The titles show the relative error and
# the structural similarity (SSIM) of the image as shown ([Reading the error](@ref)):

fig = images_figure([("1: no offset, no gain", x_ideal), ("2: dark field", x_dark), #hide
                     ("3: dark and flat field", x_flat), ("4: and drift", x_drift)]; #hide
                    colorrange=(0, 0.04), truth=x_true, rows=2, label="attenuation per mm") #hide
save("raw_intensities_images.png", fig) #hide
nothing #hide
# ![Reconstructions with the four preprocessings](raw_intensities_images.png)

# 1. Without the corrections, the gain of a cell causes the same error in every view, and each cell
#    causes a ring about the center.
# 2. The dark field removes the offset, but the rings remain.
# 3. The flat field contains the gain of every cell, and dividing by it removes the rings.
# 4. The drift changes all cells of a view by the same factor. The cells at the edges measure the
#    beam without the object, so their transmitted fraction should be 1. The correction divides each
#    view by their mean. In this example, a drift of 3 % has hardly any visible effect. The
#    correction does not change the error, and the SSIM is slightly lower. Larger drifts are
#    corrected in the same way.
#
# The remaining errors come from the noise of the counts and the blur of the filter.
#
# ## Next steps
#
# - [Correct Dark Field, Flat Field and Drift](@ref) lists the options of each step, for example a
#   flat field taken with another tube current.
# - [Add Parameters of Your Own](@ref) shows how to write a custom correction, with a drift
#   correction from a measured tube current as the example.
