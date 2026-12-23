# # Averaging over a Detector Cell
#
# Many rays reach a detector cell, and the cell sums their photons before the logarithm is taken. This
# page compares the resulting intensity model with the mean of the line integrals, which a linear
# projector computes. [What a CT Scanner Measures](@ref) explains how intensities become line
# integrals, and [Use the Intensity Model](@ref) shows how to reconstruct with the model.

using CTReco, ImagePhantoms, CairoMakie
using CTReco.Tomograms: axiscoords

# ## Two models
#
# The photons that reach one cell come along many rays, each with its own line integral ``p_k``.
# [`DetectorSampling`](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/explanation/sampling/)
# of CTOperators.jl places such rays and weights them with ``w_k`` (normalized, ``\sum_k w_k = 1``). The cell cannot tell along which ray a
# photon came; it counts all of them,
#
# ```math
# I = I_0 \sum_k w_k \exp(-p_k),
# ```
#
# and the logarithm is taken only after this sum:
#
# ```math
# p = -\log \sum_k w_k \exp(-p_k).
# ```
#
# This is the **intensity model**, [`IntensityModel`](@ref). The **linear model**, `sampled` of CTOperators.jl,
# averages the line integrals instead, ``\bar p = \sum_k w_k p_k``. The two agree when all rays of
# the data element see the same line integral. Otherwise the intensity model is smaller: ``\exp`` is
# convex, so by Jensen's inequality ``\sum_k w_k \exp(-p_k) \ge \exp(-\bar p)``. The rays with the
# smaller line integrals bring more photons, and they dominate the count.
#
# For small differences ``d_k = p_k - \bar p``, expanding ``\exp(-d_k) \approx 1 - d_k + d_k^2 / 2``
# gives ``\sum_k w_k \exp(-d_k) \approx 1 + \sigma^2 / 2``, with the weighted variance
# ``\sigma^2 = \sum_k w_k d_k^2``, and
#
# ```math
# p \approx \bar p - \frac{\sigma^2}{2}.
# ```
#
# The gap is half the variance of the line integrals within the data element: small where the
# object varies little across the rays, large at edges of dense objects. For a data element whose two
# halves see ``0`` and ``P`` (variance ``P^2 / 4``):

two_halves(P) = (P=P, linear=P / 2, intensity=round(-log((1 + exp(-P)) / 2); digits=4),
                 approximation=P / 2 - P^2 / 8)
[two_halves(P) for P in (0.1, 1.0, 4.0)]

# At ``P = 0.1`` the two models differ by 2.5 %, at ``P = 1`` by 24 %, and at ``P = 4`` the intensity
# model gives 0.68 instead of 2. There the expansion fails, since the differences are not small.
#
# ## At an edge
#
# A disk of radius 20 mm with ``\mu = 0.1`` per mm (on 256 × 256 pixels of 0.25 mm), one
# parallel-beam view with cells of 4 mm, and 32 rays per cell. The line integral through the center
# of the disk is 4:

image = GridGeometry((256, 256); spacing=(0.25, 0.25), center=(0, 0))
x = Float32.(phantom(axiscoords(image, 1), axiscoords(image, 2), [circle((0.0, 0.0), 20.0, 0.1)], 4))
view = parallel_beam(; angles=[0.0], nu=16, nv=1, du=4.0)
rays = DetectorSampling(RegularPoints(32, 1))
op = JosephProjector(image, view)
p_linear = (sampled(op; detector=rays) * x)[:, 1, 1]
p_intensity = IntensityModel(op; detector=rays)(x)[:, 1, 1];

# The figure shows the line integrals of single rays across the detector (a view with cells of
# 0.125 mm), and the value of every 4 mm cell in the two models. The cell boundaries are the gray
# lines.

fine = parallel_beam(; angles=[0.0], nu=512, nv=1, du=0.125) #hide
p_rays = (JosephProjector(image, fine) * x)[:, 1, 1] #hide
u_cells = 4.0 .* ((1:16) .- 8.5) #hide
fig = Figure(size=(820, 340)) #hide
ax = Axis(fig[1, 1]; xlabel="u (mm)", ylabel="line integral") #hide
vlines!(ax, 4.0 .* ((0:16) .- 8); color=:gray85) #hide
lines!(ax, 0.125 .* ((1:512) .- 256.5), p_rays; color=:gray40, label="single rays") #hide
scatter!(ax, u_cells, p_linear; marker=:hline, markersize=24, strokewidth=0, color=:steelblue, label="linear model") #hide
scatter!(ax, u_cells, p_intensity; marker=:circle, markersize=8, color=:darkorange, label="intensity model") #hide
xlims!(ax, -32, 32) #hide
axislegend(ax; position=:cb) #hide
save("intensities_edge.png", fig) #hide
nothing #hide
# ![Line integrals of single rays across a disk and the values of the cells in both models](intensities_edge.png)

# The cells of the left half, with the variance of the line integrals of the 32 rays of each cell
# (`stacked` of CTOperators.jl returns them side by side):

P = stacked(op; detector=rays) * x
variance(i) = sum(abs2, P[i, 1, 1, :] .- p_linear[i]) / 32
[(cell=i, linear=round(p_linear[i]; digits=4), intensity=round(p_intensity[i]; digits=4),
  approximation=round(p_linear[i] - variance(i) / 2; digits=4)) for i in 3:8]

# Inside the disk the line integrals change little across a cell, and the models differ in the third
# or fourth digit. The edge of the disk crosses cell 4: some of its rays miss the disk, others pass
# through it, and the intensity model is 0.17 lower than the linear one. A reconstruction from such
# data with the linear model puts the difference into the image.
#
# De Man et al. (1999) simulate the detector cells this way: they sample them finely and take the
# logarithm of the summed photon flux, "the correct simulation procedure". The
# mean of the line integrals over the same samples removes the exponential edge-gradient effect
# (EEGE), which they identify as an important cause of metal streak artifacts.
#
# ## The intensity model as an operator
#
# The intensity model is nonlinear in the image. [`IntensityModel`](@ref)`(op; detector)`
# takes the same samples as `sampled` and evaluates ``p(x)`` per data element, with a stable
# log-sum-exp. Its derivative, [`CTReco.jacobian`](@ref), is a weighted sum of the projectors of
# the samples,
#
# ```math
# J = \sum_k \mathrm{diag}(\pi_k) \, A_k, \qquad
# \pi_{ik} = \frac{w_{ik} \exp(-p_{ik})}{\sum_l w_{il} \exp(-p_{il})},
# ```
#
# with weights per data element that sum to 1: the share of the photons of the data element that
# came along ray ``k``. At ``x = 0`` all line integrals are 0, ``\pi_{ik} = w_{ik}``, and ``J`` is the
# linear model.
#
# A reconstruction fits ``p(x)`` to the data ``y`` by minimizing ``\|p(x) - y\|^2 / 2``. Its gradient
# is ``J^T (p(x) - y)`` ([`CTReco.gradient!`](@ref), or [`IntensityGradient`](@ref) as an
# operator). The objective is in general not convex: the result can depend on where the iteration
# starts. [Use the Intensity Model](@ref) starts from the reconstruction with the linear model.
#
# ## References
#
# - B. De Man, J. Nuyts, P. Dupont, G. Marchal, P. Suetens, "Metal streak artifacts in X-ray computed
#   tomography: a simulation study", IEEE Transactions on Nuclear Science 46(3), 691–696, 1999.
