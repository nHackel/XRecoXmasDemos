# # Reconstruct with FDK
#
# FDK (Feldkamp, Davis & Kress 1984) reconstructs a circular cone-beam scan in one pass, without
# iterations. It weights the data, filters each detector row with a ramp filter and back projects
# the result into the image. For parallel beams, the same steps are called filtered back projection
# (FBP). [Filtered Back Projection](@ref) explains why they recover the image. This guide shows how
# to run FDK and choose the window of the filter, and which scans it supports. It also uses the
# result as the start image of an iterative method. [Circular Cone Beam](@ref) and
# [Short Scans](@ref) compare FDK with iterative reconstructions.

using CTReco, ImagePhantoms, CairoMakie, LinearAlgebra
using CTReco.Tomograms: axiscoords
using ImagePhantoms: ellipsoid_parameters
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
nothing #hide

# ## Simulating a scan
#
# The example uses the 3D Shepp-Logan phantom in a volume of 64 × 64 × 48 voxels of 1 mm and a
# circular scan with a flat detector. The scan has 180 views over one turn. The source is 200 mm
# from the axis, and the detector is 400 mm from the source. The detector cells are 2 mm wide, which
# corresponds to 1 mm at the axis. The data are the forward projection of the phantom with Joseph's
# method.

image = GridGeometry((64, 64, 48); center=(0, 0, 0))
phantom_ellipsoids = ellipsoid(ellipsoid_parameters(; fovs=(64, 64, 48)))
x_true = Float32.(phantom(axiscoords(image, 1), axiscoords(image, 2), axiscoords(image, 3), phantom_ellipsoids, 2))
geometry = circular_cone_beam(; angles=range(0, 2pi, 181)[1:180], dso=200, dsd=400, nu=112, nv=64, du=2.0)
op = JosephProjector(image, geometry)
y = op * x_true;

# ## Running FDK
#
# The plan `"fdk"` reconstructs a data object and accepts the keywords below as parameters, for
# example `reconstruct("fdk", CTScan(y, geometry); recoSize=(64, 64, 48),
# window=:ramp)`. FDK can also be used
# without the data interface. `FDK(image, geometry)` ([`FDK`](@ref)) prepares the filter, the FFT
# plans and the buffers. Applied to line integrals, it returns the image, and it can be reused for
# further data with the same geometry. `CTReco.fdk(image, geometry, y)` (public, not exported) does
# both in one call.

plan = FDK(image, geometry)
x_fdk = plan * y;

# The figure shows the axial slice through the middle of the volume and the sagittal slice through
# the axis (`z` up). The gray scale from 0.95 to 1.05 makes the small contrasts inside the skull
# visible. The titles show the relative error of the volume and the structural similarity (SSIM) of
# the slices as shown ([Reading the error](@ref)):

fig = slices_figure([("phantom", x_true), ("FDK, Hann window", x_fdk)]; z=25, x=33, colorrange=(0.95, 1.05), #hide
                    truth=x_true) #hide
save("fdk_slices.png", fig) #hide
nothing #hide
# ![Axial and sagittal slices of the phantom and the FDK reconstruction](fdk_slices.png)

# The axial slice shows a faint pattern of streaks from the finite number of views. The sagittal
# slice deviates more from the phantom toward its top and bottom, because FDK is an approximation
# away from the plane of the orbit (Feldkamp et al. 1984).
#
# ## Choosing a window
#
# A window lowers the ramp filter toward high frequencies. The keyword `window` can be `:ramp` (no
# window), `:hann` (the default), `:hamming`, `:cosine`, `:shepplogan` or a function `w(f)`. Its
# argument `f` is the frequency as a fraction of the cutoff (`0 ≤ f ≤ 1`). The keyword `cutoff` sets
# the highest frequency passed, as a fraction of the Nyquist frequency of the cells.
# [Write FDK Windows and Weights](@ref) shows how to write custom windows and weightings. The figure
# shows a profile through the axial slice along `x`:

x_ramp = CTReco.fdk(image, geometry, y; window=:ramp)
x_half = CTReco.fdk(image, geometry, y; window=:hann, cutoff=0.5)
fig = Figure(size=(800, 320)) #hide
ax = Axis(fig[1, 1]; xlabel="x (mm)", ylabel="value") #hide
for (name, x) in (("phantom", x_true), ("ramp", x_ramp), ("Hann", x_fdk), ("Hann, cutoff 0.5", x_half)) #hide
  lines!(ax, collect(axiscoords(image, 1)), x[:, 33, 25]; label=name) #hide
end #hide
axislegend(ax; position=:cb) #hide
save("fdk_windows.png", fig) #hide
nothing #hide
# ![A profile through the reconstructions with different windows](fdk_windows.png)

# These are the relative errors of the whole volume:

[(window=name, error=round(norm(x - x_true) / norm(x_true); sigdigits=3))
 for (name, x) in (("ramp", x_ramp), ("Hann", x_fdk), ("Hann, cutoff 0.5", x_half))]

# These data contain no noise, and the ramp filter without a window has the smallest error.
#
# ## Weighting a short scan
#
# A scan of less than a full turn needs [`ParkerWeights`](@ref) as `redundancy`, which weight the
# lines measured twice. [Short Scans](@ref) shows an example.
#
# ## Starting an iterative method from FDK
#
# An iterative method starts from an image. The default is zero, and the keyword `x0` of
# [`CTProblem`](@ref) sets another one. We compute the errors of CGNR after up to 10 iterations,
# starting from zero and from the FDK image:

cgnr(iterations; x0=nothing) = solve(CTProblem(op, y; x0), CGNRSpec(; iterations))
iterations = 1:10
errors_zero = [relerr(cgnr(n), x_true) for n in iterations]
errors_fdk = [relerr(cgnr(n; x0=x_fdk), x_true) for n in iterations];

# At 0 iterations, the figure shows the error of the start image. In this example, starting from the
# FDK image is better, and the error after 10 iterations is lower than when starting from zero.

fig = Figure(size=(500, 320)) #hide
ax = Axis(fig[1, 1]; xlabel="iteration", ylabel="relative error") #hide
lines!(ax, 0:10, [1.0; errors_zero]; label="start at zero") #hide
lines!(ax, 0:10, [relerr(x_fdk, x_true); errors_fdk]; label="start at FDK") #hide
axislegend(ax) #hide
save("fdk_start.png", fig) #hide
nothing #hide
# ![Error of CGNR from zero and from the FDK image](fdk_start.png)

# [Add a Reconstruction Algorithm](@ref) shows how to combine the two steps in a plan.

# ## Checking what FDK requires
#
# FDK needs a circular scan that meets the following conditions:
#
# - The source moves on a circle about the rotation axis, in a plane perpendicular to it. A helix is
#   not supported.
# - The detector columns (`v`) are parallel to the rotation axis, and the detector rows (`u`) are
#   perpendicular to it. A flat detector is perpendicular to the ray from the source to the axis.
#   The cell width is the same in all views.
# - The views are in order along the circle. The angle steps may differ.
#
# Geometries that violate these conditions cause an `ArgumentError`. The keyword `redundancy`, an
# [`AbstractRedundancy`](@ref), sets how lines measured more than once are weighted. It also
# determines how much of the circle the views must cover:
#
# - [`FullScan`](@ref), the default, needs the whole circle (parallel beams: half or the whole
#   circle). A turn measures every line twice, so it weights every view with half its angle step.
#   For parallel beams over half the circle, which measure every line once, it uses the full step.
# - [`ParkerWeights`](@ref) needs at least half the circle plus the fan angle, up to one turn.
# - [`ArrayRedundancy`](@ref) uses weights computed elsewhere, given as arrays with one weight per
#   data element and one weight per view. Only their sizes are checked.
#
# CTReco does not check whether the detector covers the whole object in every view. If the object
# reaches beyond the measured rays, the image is wrong.
#
# `circular_cone_beam` (flat or arc detector, with offsets) and `parallel_beam` of CTOperators.jl
# create such scans. Geometries of Sinograms.jl can be converted with `projection_geometry` of
# CTOperators.jl. When Sinograms.jl is loaded, its function `fdk` can also be called with an `FDK`
# plan, `fdk(plan, y)`, or with the image grid and a geometry of this package,
# `fdk(image, geometry, y)`.
#
# The back projection is that of the `VoxelDrivenProjector` of CTOperators.jl, with the weights of
# FDK. To run on a GPU, pass `storage` to `FDK` as for the projectors, or `arrayType` to the plan
# (see [Run a Reconstruction on the GPU](@ref)).
#
# References:
#
# - L. A. Feldkamp, L. C. Davis, J. W. Kress, "Practical cone-beam algorithm", J. Opt. Soc. Am. A
#   1(6), 612–619, 1984.
# - D. L. Parker, "Optimal short scan convolution reconstruction for fanbeam CT", Med. Phys. 9(2),
#   254–257, 1982.
