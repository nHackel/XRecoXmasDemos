# # Sparse Views
#
# Fewer views mean less dose and a faster scan. Filtered back projection needs many views. With few
# views, the missing directions cause streaks in the image. This tutorial reconstructs a slice from
# 30 views with filtered back projection and with three iterative methods. These are least squares
# without penalties, SART with a positivity constraint, and FISTA with a total variation penalty.

using CTReco, ImagePhantoms
using CTReco.Tomograms: axiscoords
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
include(joinpath(pkgdir(CTReco), "docs", "utils", "scans.jl")) #hide
nothing #hide

# ## Measuring fewer views
#
# We use the Shepp-Logan phantom on 128 × 128 pixels of 1 mm and simulate the data on a grid twice
# as fine. The parallel-beam scan covers half a turn with 192 cells of 1 mm. We compare a sparse
# scan with 30 views, 6° apart, to a complete scan with 180 views.

grid = (; recoSize=(128, 128), spacing=(1, 1))
image = GridGeometry(grid.recoSize; grid.spacing, center=(0, 0))
fine = GridGeometry((256, 256); spacing=(0.5, 0.5), center=(0, 0))
shepp = shepp_logan(SheppLoganToft(); fovs=(128, 128))
x_true = Float32.(phantom(axiscoords(image, 1), axiscoords(image, 2), shepp, 2))
x_fine = Float32.(phantom(axiscoords(fine, 1), axiscoords(fine, 2), shepp, 2))
scan(n) = parallel_beam(; angles=range(0, pi, n + 1)[1:n], nu=192, nv=1, du=1.0)
measure(g) = CTScan(JosephProjector(fine, g) * x_fine, g)
complete, sparse = measure(scan(180)), measure(scan(30));

# The figure shows the directions of the rays of all views, drawn through the center of the image:

fig = directions_figure([("180 views", scan(180)), ("30 views", scan(30))], image; reach=110) #hide
save("sparse_views_directions.png", fig) #hide
nothing #hide
# ![Ray directions of both scans](sparse_views_directions.png)

# ## Comparing four reconstructions
#
# We reconstruct both scans with filtered back projection (the plan `"fbp"`). In addition, we
# compute three iterative reconstructions from the 30 views:
#
# - `"iterative"` with 20 iterations of CGNR, which solves the least-squares problem without
#   constraints or penalties;
# - `"sart"` with 10 passes and a positivity constraint;
# - `"iterative"` with 200 iterations of FISTA, a positivity constraint and the total variation
#   penalty `TV(λ)`, which adds `λ` times the sum of the jumps between neighboring pixels.

x_complete = reconstruct("fbp", complete; grid...)
x_fbp = reconstruct("fbp", sparse; grid...)
x_cgnr = reconstruct("iterative", sparse; grid..., iterations=20)
x_sart = reconstruct("sart", sparse; grid..., iterations=10, constraints=[PositiveProjection()])
x_tv = reconstruct("iterative", sparse; grid..., solver=FISTASpec, iterations=200, penalties=[TV(0.005)],
                   constraints=[PositiveProjection()]);

# The images are shown in a gray scale from 0 to 0.4. The titles show the relative error and the
# structural similarity (SSIM) of the image as shown ([Reading the error](@ref)):

fig = images_figure([("phantom", x_true), ("FBP, 180 views", x_complete), ("FBP, 30 views", x_fbp), #hide
                     ("CGNR, 30 views", x_cgnr), ("SART, 30 views", x_sart), ("FISTA + TV, 30 views", x_tv)]; #hide
                    colorrange=(0, 0.4), truth=x_true, rows=2) #hide
save("sparse_views_images.png", fig) #hide
nothing #hide
# ![Reconstructions of 180 and of 30 views](sparse_views_images.png)

# With 30 views, filtered back projection and plain least squares (CGNR) show streaks outside the
# object. SART with the positivity constraint and FISTA with total variation show fewer streaks.
# Many images fit the data of 30 views, and the constraints and penalties select among them.
#
# The weight `λ` of the penalty balances the fit of the data against the jumps of the image. If it
# is too small, streaks remain, and if it is too large, small details disappear. The value of `λ`
# and the number of iterations are not tuned to this example. With noisy data, the best value also
# depends on the noise. [Reconstruction as an Inverse Problem](@ref) explains the problem that the
# iterative plans solve.
# [Sparse Views and Limited Angles](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/tutorials/sparse_views/)
# of CTOperators.jl also shows scans with a limited arc.
