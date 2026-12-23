# # Filtered Back Projection
#
# A projector maps an image to line integrals. Its adjoint, the back projection, maps line integrals
# back to an image. Every data element adds its value to the voxels along its ray, with the weights
# of its row of the
# [system matrix](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/explanation/system_matrix/).
# The back projection alone does not recover the image, because it blurs it. Filtered back
# projection (FBP) first filters the projection of every view (its data) with the ramp filter, and
# the back projection of the filtered data recovers the image. This page shows why, using the image
# of a single point in 2D with parallel beams. It then explains what changes for fan beams and cone
# beams. For cone beams the method is called FDK ([Reconstruct with FDK](@ref)).

using CTReco, CairoMakie, LinearAlgebra

# ## Back projecting a point
#
# The image has 129 × 129 pixels of 1 mm. The middle pixel has the value 1 and all others are 0. The
# scan uses a parallel beam with views evenly spread over half a circle and a detector of 183 cells
# of 1 mm. The data are the forward projection with the voxel-driven projector of CTOperators.jl
# (see its
# [Voxel-Driven Method](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/explanation/voxeldriven/)),
# whose adjoint is the back projection used by FBP.

image = GridGeometry((129, 129); center=(0, 0))
x_point = zeros(Float32, 129, 129)
x_point[65, 65] = 1
scan(n) = parallel_beam(; angles=range(0, pi, n + 1)[1:n], nu=183, nv=1, du=1.0)

# We compute the back projection `op' * y` and the filtered back projection with [`FDK`](@ref),
# which is FBP for parallel beams. The option `window=:ramp` selects the ramp filter without a
# window:

function reconstructions(n)
  op = VoxelDrivenProjector(image, scan(n))
  y = op * x_point
  op' * y, FDK(image, scan(n); window=:ramp) * y
end
views = (2, 8, 32, 180)
results = Dict(n => reconstructions(n) for n in views);

# The figure shows both for 2, 8, 32 and 180 views, each divided by its value at the point. The
# narrow gray scale, in which values above 0.1 are white, shows the surroundings of the point:

fig = Figure(size=(820, 440)) #hide
for (j, n) in enumerate(views) #hide
  for (i, name) in enumerate(("back projection", "filtered back projection")) #hide
    x = results[n][i] #hide
    ax = Axis(fig[i, j]; aspect=DataAspect(), title=i == 1 ? "$n views" : "", xticksvisible=false, yticksvisible=false, #hide
              xticklabelsvisible=false, yticklabelsvisible=false, ylabel=j == 1 ? name : "") #hide
    heatmap!(ax, x ./ x[65, 65]; colormap=:grays, colorrange=(-0.1, 0.1)) #hide
  end #hide
end #hide
save("fbp_point.png", fig) #hide
nothing #hide
# ![Back projection and filtered back projection of a point](fbp_point.png)

# The back projection spreads the projection of the point in each view over a line through the
# point. With few views, the result is a star of streaks, and with many views it is a blur around
# the point. The filtered back projection also shows streaks with few views, but they cancel with
# more views. With 180 views, little more than the point remains.
#
# ## Why back projection blurs
#
# A pixel away from the point only receives a contribution from the views in which its ray passes
# close to the point. The farther away the pixel is, the fewer such views there are. The back
# projection therefore falls off like ``1/r`` with the distance ``r`` from the point. The left plot
# shows the profile along `x` through the point for 180 views, divided by the value at the point,
# with the filtered back projection for comparison. The right plot shows the back projection times
# ``r``, which stays within about 10 % of 60:

b, f = results[180] #hide
r = 1:60 #hide
fig = Figure(size=(820, 320)) #hide
ax = Axis(fig[1, 1]; xlabel="x (mm)", ylabel="value / value at the point") #hide
lines!(ax, -64:64, b[:, 65] ./ b[65, 65]; label="back projection") #hide
lines!(ax, -64:64, f[:, 65] ./ f[65, 65]; label="filtered back projection") #hide
xlims!(ax, -30, 30) #hide
axislegend(ax; position=:rc) #hide
ax = Axis(fig[1, 2]; xlabel="distance r (mm)", ylabel="back projection times r") #hide
scatterlines!(ax, r, [b[65+k, 65] * k for k in r]; markersize=5) #hide
ylims!(ax, 0, nothing) #hide
save("fbp_blur.png", fig) #hide
nothing #hide
# ![Profile through the point and the back projection times the distance](fbp_blur.png)

# Every point of an image is blurred the same way, so the back projection of the data of an image is
# the image convolved with ``1/r``. In 2D the Fourier transform of ``1/r`` is ``1/|k|`` up to a
# constant factor, where ``k`` is the spatial frequency. The back projection therefore damps high
# frequencies. Dividing by ``1/|k|``, that is, multiplying by ``|k|``, reverses this. By the Fourier
# slice theorem this multiplication can be done on each projection, along the detector, before the
# back projection. The factor ``|k|`` is the ramp filter.
#
# ## Removing the blur with a ramp filter
#
# The ramp filter is applied as a convolution along each detector row. Its kernel is positive at the
# center and negative on both sides (see [Reconstruct with FDK](@ref) for the windows that lower it
# at high frequencies). The figure shows the projection of the point in one view. After the filter
# it has negative side lobes:

plan = FDK(image, scan(180); window=:ramp) #hide
y = VoxelDrivenProjector(image, scan(180)) * x_point #hide
plan * y #hide
fig = Figure(size=(820, 280)) #hide
ax = Axis(fig[1, 1]; xlabel="u (mm)", ylabel="value", title="projection") #hide
cells = -91:91 #hide
lines!(ax, cells, y[:, 1, 1]) #hide
ax = Axis(fig[1, 2]; xlabel="u (mm)", ylabel="value", title="filtered projection") #hide
lines!(ax, cells, plan.filtered[:, 1, 1]) #hide
xlims!.(fig.content[1:2], -12, 12) #hide
save("fbp_filter.png", fig) #hide
nothing #hide
# ![A projection of the point before and after the ramp filter](fbp_filter.png)

# In the back projection, the positive center of each filtered projection lands on the point, and
# the negative side lobes land next to it, along the line of the view. With many views, the side
# lobes of all views add up to cancel the blur that the positive parts leave around the point. With
# few views they do not cancel it completely, and the streaks of the first figure remain.
#
# ## Extending it to fan and cone beams
#
# For a fan beam the rays of a view are not parallel, and FBP needs weights in addition to the ramp
# filter (Feldkamp et al. 1984, Section 2, derive them for a flat detector):
#
# - Before the filter, every data element is weighted by the cosine of the angle between its ray and
#   the central ray of the view.
# - In the back projection, every pixel is weighted by the square of its magnification in the view.
#   This is the distance from the source to the detector divided by the distance from the source to
#   the pixel. For a flat detector, both distances are measured along the central ray. For a
#   detector on an arc, [`FDK`](@ref) measures both within the plane of the orbit.
# - Lines that the scan measures more than once are weighted so that each line counts once in total.
#   This is the redundancy weighting ([`AbstractRedundancy`](@ref)).
#
# Feldkamp, Davis & Kress (1984) extend this method to a circular cone beam. Each detector row is
# filtered like the row of a fan beam, and the cosine weight includes the angle of the row. The
# resulting method is FDK. In the plane of the source orbit it is identical to fan-beam FBP, and
# away from this plane it is an approximation. The voxel-driven back projection is well suited for
# these steps. For every voxel, it computes the position on the detector onto which the voxel is
# projected, and the magnification there. [`FDK`](@ref) implements all of these steps. For parallel
# beams, the cosine weight and the magnification are 1. [Reconstruct with FDK](@ref) shows how to
# use it.
#
# References:
#
# - L. A. Feldkamp, L. C. Davis, J. W. Kress, "Practical cone-beam algorithm", J. Opt. Soc. Am. A
#   1(6), 612–619, 1984.
#
# See also:
#
# - A. C. Kak, M. Slaney, "Principles of Computerized Tomographic Imaging", IEEE Press, 1988,
#   chapter 3.
