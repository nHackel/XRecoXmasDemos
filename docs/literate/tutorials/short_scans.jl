# # Short Scans
#
# In a full turn, every line through the object is measured twice, once from each side. The fan
# angle is the angle between the outermost rays of a view. Half a turn plus the fan angle is enough
# to measure every line at least once. Such a short scan is faster and needs less dose. This
# tutorial reconstructs a slice from a full turn, a short scan and half a turn, with FDK and with an
# iterative plan. It also shows the weights that FDK needs for the lines measured twice.
#
# The scanner uses a fan beam and a curved detector.

using CTReco, ImagePhantoms
using CTReco.Tomograms: axiscoords
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
include(joinpath(pkgdir(CTReco), "docs", "utils", "scans.jl")) #hide
nothing #hide

# ## Choosing how far to turn
#
# We use the Shepp-Logan phantom on 128 × 128 pixels of 1 mm and simulate the data on a grid twice
# as fine. The detector is a single row of 192 cells of 2 mm on an arc 400 mm from the source. The
# source is 200 mm from the center. All lengths are in mm. The angle between the
# central ray and the ray to the outermost cell is half the fan angle:

grid = (; recoSize=(128, 128), spacing=(1, 1))
image = GridGeometry(grid.recoSize; grid.spacing, center=(0, 0))
fine = GridGeometry((256, 256); spacing=(0.5, 0.5), center=(0, 0))
shepp = shepp_logan(SheppLoganToft(); fovs=(128, 128))
x_true = Float32.(phantom(axiscoords(image, 1), axiscoords(image, 2), shepp, 2))
x_fine = Float32.(phantom(axiscoords(fine, 1), axiscoords(fine, 2), shepp, 2))
dsd, nu, du = 400, 192, 2.0
fan = (nu - 1) / 2 * du / dsd   # half the fan angle, in radians
rad2deg(fan)

# We compare three scans with views 1° apart. They cover a full turn, half a turn plus the fan angle
# (a short scan) and half a turn:

scan(arc) = circular_cone_beam(; angles=range(0, arc, round(Int, rad2deg(arc)) + 1), dso=200, dsd, nu, nv=1, du,
                               detector=:arc)
scans = [("full turn", scan(2pi - deg2rad(1))), ("short scan", scan(pi + 2fan)), ("half turn", scan(pi))]
data = [(name, CTScan(JosephProjector(fine, g) * x_fine, g)) for (name, g) in scans];

# The figure shows the scans from above. The gray dots are the source positions of all views. For
# the first view, it also shows the source (orange dot), some of the rays and the detector (blue).
# The gray square is the image.

fig = topview_figure([(name, g) for (name, g) in scans], image; limits=(-270, 270, -270, 270)) #hide
save("short_scans_orbits.png", fig) #hide
nothing #hide
# ![The three scans from above](short_scans_orbits.png)

# The next figure shows the line integrals of the full turn and of the short scan, with one column
# per view. In the full turn, the curves of the first half appear again in the second half, but
# mirrored, because the same lines are measured from the other side. The short scan stops as soon as
# every line has been measured once.

fig = sinograms_figure([(name, "line integral", projections(d)) for (name, d) in data[1:2]]) #hide
save("short_scans_sinograms.png", fig) #hide
nothing #hide
# ![Line integrals of the full turn and of the short scan](short_scans_sinograms.png)

# ## Weighting lines measured twice
#
# FDK back projects every measurement. A line that is measured twice would count twice, so each of its
# two measurements must have half the weight, or other weights that add up to 1. The keyword
# `redundancy` sets this weighting. The default, [`FullScan`](@ref), weights every view with half
# its angle step. It requires a full turn and rejects the other two scans:

try #hide
  reconstruct("fdk", data[2][2]; grid...)
catch err #hide
  showerror(stdout, err) #hide
end #hide

# [`ParkerWeights`](@ref) (Parker 1982) weight the views of a short scan smoothly so that every line
# counts once in total. The figure shows the weights for every cell and view. The first views have
# small weights for the cells on one side of the detector, and the last views for those on the other
# side.

g_short = scans[2][2] #hide
w, _ = CTReco.redundancy_weights(ParkerWeights(), CTReco.circular_scan(g_short), g_short) #hide
weights = [CTReco.redundancy_weight(w, g_short, iu, 1, k) for iu in 1:nu, k in 1:nviews(g_short)] #hide
fig = Figure(size=(700, 300)) #hide
ax = Axis(fig[1, 1]; xlabel="view", ylabel="cell (u)") #hide
hm = heatmap!(ax, permutedims(weights); colormap=:grays, colorrange=(0, 1)) #hide
Colorbar(fig[1, 2], hm; label="weight") #hide
save("short_scans_parker.png", fig) #hide
nothing #hide
# ![Parker weights of the short scan](short_scans_parker.png)

# Parker weights need at least half a turn plus the fan angle. CTReco has no FDK weighting for a fan
# beam over only half a turn, so we use FDK for the first two scans.

x_full = reconstruct("fdk", data[1][2]; grid...)
x_short = reconstruct("fdk", data[2][2]; grid..., redundancy=ParkerWeights());

# ## Reconstructing without weights
#
# An iterative reconstruction fits the image to the measured line integrals. A line that is measured
# twice adds two equations to this fit, and no weights are needed. We reconstruct all three scans
# with 10 passes of OS-SART with 10 subsets of the views and a positivity constraint:

x_ossart = [reconstruct("ossart", d; grid..., iterations=10, constraints=[PositiveProjection()]) for (_, d) in data];

# The reconstructions are shown in a gray scale from 0 to 0.4, in which the soft tissue is visible.
# The titles show the relative error and the structural similarity (SSIM) of the image as shown
# ([Reading the error](@ref) explains both):

fig = images_figure([("FDK, full turn", x_full), ("FDK, short scan", x_short), ("phantom", x_true), #hide
                     [("OS-SART, $name", x) for ((name, _), x) in zip(scans, x_ossart)]...]; #hide
                    colorrange=(0, 0.4), truth=x_true, rows=2) #hide
save("short_scans_images.png", fig) #hide
nothing #hide
# ![FDK and OS-SART reconstructions of the three scans](short_scans_images.png)

# With Parker weights, FDK reconstructs the short scan about as well as the full turn in this
# example. OS-SART reconstructs all three scans without weights. Half a turn does not measure all
# lines, and this causes errors at the right edge of the object.
#
# [Fan Beam with a Curved Detector](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/tutorials/fan_beam/)
# of CTOperators.jl shows how to create such scans with the projectors.
#
# References:
#
# - D. L. Parker, "Optimal short scan convolution reconstruction for fanbeam CT", Med. Phys. 9(2),
#   254–257, 1982.
