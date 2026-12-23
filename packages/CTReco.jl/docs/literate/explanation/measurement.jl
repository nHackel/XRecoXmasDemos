# # What a CT Scanner Measures
#
# The reconstructions compute the attenuation of the object from line integrals, but a scanner
# measures intensities. This page explains how intensities are converted to line integrals and which
# properties of the detector and the tube have to be corrected. It also shows how the noise of the
# measured counts affects the line integrals.

using CTReco, CairoMakie, ImagePhantoms, Random
using CTReco.Tomograms: axiscoords
include(joinpath(pkgdir(CTReco), "docs", "utils", "scans.jl")) #hide
nothing #hide

# ## Turning intensities into line integrals
#
# X-rays are attenuated exponentially along a ray. If the intensity `I_0` enters an object with the
# attenuation coefficient `μ`, the intensity behind the object is
#
# ```math
# I = I_0 \exp\left(-\int \mu \, \mathrm{d}s\right)
# ```
#
# This is the Beer-Lambert law. The negative logarithm of the transmitted fraction `I / I_0` is the
# line integral of the attenuation, `p = -log(I / I_0)`. The line integrals depend linearly on the
# attenuation, and the projectors of CTOperators.jl compute them.
# [Averaging over a Detector Cell](@ref) explains what happens when a cell averages over rays of
# different line integrals, and
# [From Intensities to Line Integrals](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/explanation/intensities/)
# of CTOperators.jl lists the assumptions of this law.
#
# ## What the detector adds
#
# The signal of a real detector cell differs from `I` for several reasons:
#
# - **Offset**: the electronics of the cell add a signal `D` even without X-rays. It includes the
#   dark current of the cell. It is measured with the tube off, and this measurement is called the dark field.
# - **Gain**: every cell converts photons into a signal with its own efficiency, and the beam is not
#   equally bright across the detector. Both effects multiply the signal of each cell by a factor.
#   Together with the offset, they are measured with the tube on and no object. This measurement is
#   the flat field `F`, also called the air scan.
# - **Drift**: the tube does not emit exactly the same intensity in every view. A change of the
#   tube output multiplies all cells of a view alike.
#
# For a cell with the gain `g`, the signal is ``I = g I_0 \exp(-p) + D``. With the flat field
# ``F = g I_0 + D``, the gain and the intensity `I_0` cancel in the transmitted fraction:
#
# ```math
# \frac{I - D}{F - D} = \exp(-p), \qquad p = -\log \frac{I - D}{F - D}.
# ```
#
# [`LineIntegralParameters`](@ref) computes this expression, with exchangeable steps for `D`, `F`
# and the drift ([Correct Dark Field, Flat Field and Drift](@ref)).

# ## Following one view through the corrections
#
# We simulate the signal of a parallel-beam scan of the Shepp-Logan phantom, with 10^4 photons per
# cell without the object. Every cell has its own gain, within ±10 %, and an offset of about 1000. To
# show only the effects of the detector, the simulation contains no noise and no drift.

Random.seed!(1)
grid = GridGeometry((128, 128); spacing=(1, 1), center=(0, 0))
shepp = shepp_logan(SheppLoganToft(); fovs=(128, 128))
mu = 0.1f0 .* Float32.(phantom(axiscoords(grid, 1), axiscoords(grid, 2), shepp, 2))   # per mm
scan = parallel_beam(; angles=range(0, pi, 181)[1:180], nu=192, nv=1, du=1.0)
integrals = JosephProjector(grid, scan) * mu
I0 = 1.0f4
gain = 1 .+ 0.1f0 .* (2 .* rand(Float32, 192, 1) .- 1)
D = 1000 .+ 50 .* randn(Float32, 192, 1)   # the dark field
F = gain .* I0 .+ D                        # the flat field
I = gain .* I0 .* exp.(-integrals) .+ D    # the signal behind the object
fraction = (I .- D) ./ (F .- D);

# The figure shows one step per row. The left column shows all views. The colored line marks one view,
# and the right column shows this view as a curve of the same color. The labels between the columns
# belong to both the colorbar and the curves. The dark field and the flat field hold one value per
# cell, so they are strips above the signal:

fig = corrections_figure(; I, D, F, I0, fraction, integrals, view=45) #hide
save("measurement_corrections.png", fig) #hide
nothing #hide
# ![Signal, transmitted fraction and line integrals of all views and of one view](measurement_corrections.png)

# 1. **Signal**: the object appears dark, because it absorbs photons. The different gains of the cells
#    cause vertical stripes, as a cell keeps its gain in every view. Beside the object, the signal is
#    equal to the flat field, including the jagged pattern of the gains. Behind the object it drops
#    towards the dark field, which is the lowest signal a cell can have without noise.
# 2. **Transmitted fraction**: the correction maps the dark field to 0 and the flat field to 1. The
#    pattern of the gains cancels: the stripes are gone, and the fraction beside the object is 1.
# 3. **Line integrals**: the logarithm turns the fraction into the line integral, which is 0 beside
#    the object and equal to the true one behind it. Without the corrections, the pattern of the gains
#    remains, and the offset makes the line integrals too small. The error is largest behind the
#    object, where the offset is a large part of the signal.

# ## Why the order of corrections matters
#
# The offset is added to the signal, and the gain multiplies it. The offset must therefore be
# subtracted before the division by the gain, and both corrections must be applied before the
# logarithm. If the gain of a cell is not corrected, it adds `-log g` to all line integrals of that
# cell in every view. In the reconstruction, each such cell causes a ring about the rotation axis,
# as [From Raw Intensities](@ref) shows. A drift of the view adds the same amount to all line
# integrals of a view. The ramp filter suppresses constant values, so a small drift has little effect
# on filtered back projection.
#
# ## How noise grows with attenuation
#
# The number of photons a cell counts is random. It follows a Poisson distribution, whose variance
# is equal to its expected value `N`. After the logarithm, the line integral has a standard
# deviation of about `1/√N`, so it is noisier when fewer photons arrive. Behind a long path through
# dense material, ``N = N_0 \exp(-p)`` becomes small, and the noise grows exponentially with the line
# integral. We simulate the standard deviation of `p` with 10^4 counts for each line integral and
# `N_0 = 10^4` photons per cell without the object:

Random.seed!(2)
N0 = 1.0e4
p = range(0, 8, 33)
## Poisson counts: by multiplication of uniform numbers for small means, else normal
function poisson(λ)
  λ > 50 && return max(0, round(Int, λ + sqrt(λ) * randn()))
  k, t = 0, rand()
  while t > exp(-λ)
    k += 1
    t *= rand()
  end
  k
end
function noise(q)
  lines = [-log(max(poisson(N0 * exp(-q)), 1) / N0) for _ in 1:10^4]   # at least one count
  m = sum(lines) / length(lines)
  sqrt(sum(abs2, lines .- m) / (length(lines) - 1))
end
simulated = noise.(p)
fig = Figure(size=(600, 340)) #hide
ax = Axis(fig[1, 1]; xlabel="line integral p", ylabel="standard deviation of p", yscale=log10) #hide
lines!(ax, p, 1 ./ sqrt.(N0 .* exp.(-p)); label="1/√N") #hide
scatter!(ax, p, simulated; color=:darkorange, label="simulated") #hide
axislegend(ax; position=:lt) #hide
save("measurement_noise.png", fig) #hide
nothing #hide
# ![The noise of the line integral against the line integral](measurement_noise.png)

# Above a line integral of about 6, fewer than 25 photons arrive, and the noise grows faster than
# `1/√N`. A cell may then count no photons, or its signal may be smaller than the offset, and
# `(I - D) / (F - D)` becomes 0 or negative. The simulation counts such cells as one photon. In a
# reconstruction, the parameter `floor` of [`LineIntegralParameters`](@ref) limits the fraction to a
# small positive value. This lack of photons is called photon starvation. Behind metal it causes
# streaks in the reconstruction. The iterative plans of CTReco weight all line integrals equally,
# regardless of their noise.
