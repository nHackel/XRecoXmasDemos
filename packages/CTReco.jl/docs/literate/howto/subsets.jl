# # Use Ordered Subsets
#
# Many algebraic reconstruction techniques update the image from a part of the views at a time, which
# is called an ordered subset. With more subsets, each pass through the data updates the image more
# often, and the image converges in fewer passes. The cost of a pass remains that of one projection
# and one back projection. This guide shows how to set the number of subsets and compares the errors
# after each pass.

using CTReco, ImagePhantoms
using CTReco.Tomograms: axiscoords
include(joinpath(pkgdir(CTReco), "docs", "utils", "figures.jl")) #hide
nothing #hide

# The example uses the Shepp-Logan phantom on 128 × 128 pixels and a parallel-beam scan with 180
# views. The data are simulated on a grid twice as fine:

grid = (; recoSize=(128, 128), spacing=(1, 1))
image = GridGeometry(grid.recoSize; grid.spacing, center=(0, 0))
fine = GridGeometry((256, 256); spacing=(0.5, 0.5), center=(0, 0))
shepp = shepp_logan(SheppLoganToft(); fovs=(128, 128))
x_true = Float32.(phantom(axiscoords(image, 1), axiscoords(image, 2), shepp, 2))
geometry = parallel_beam(; angles=range(0, pi, 181)[1:180], nu=192, nv=1, du=1.0)
data = CTScan(JosephProjector(fine, geometry) * Float32.(phantom(axiscoords(fine, 1), axiscoords(fine, 2), shepp, 2)),
              geometry);

# ## Choosing SIRT, SART or OS-SART
#
# The plans `"sirt"`, `"sart"` and `"ossart"` all use the solver OS-SART (`OSSARTSpec` of
# TomographicProblems.jl) and differ in the number of subsets:
#
# | plan | subsets | the method |
# |:-----|:--------|:-----------|
# | `"sirt"` | 1 | SIRT: all views at once |
# | `"sart"` | `:views`, one per view | SART (Andersen & Kak 1984) |
# | `"ossart"` | 10 | OS-SART |
#
# The keyword `subsets` sets the number of subsets, and `iterations` sets the number of passes
# through all subsets:

x = reconstruct("ossart", data; grid..., subsets=20, iterations=3);

# With `s` subsets, subset `k` contains the views `k`, `k + s`, `k + 2s`, and so on. Each subset
# therefore covers the whole arc evenly, and successive subsets start at neighboring views.
#
# ## Comparing numbers of subsets
#
# We compute the error after 1 to 10 passes for several numbers of subsets, always with a positivity
# constraint:

passes = 1:10
counts = (1, 6, 30, 180)
errors = Dict(s => [relerr(reconstruct("ossart", data; grid..., subsets=s, iterations=n,
                                       constraints=[PositiveProjection()]), x_true) for n in passes]
              for s in counts)
fig = Figure(size=(600, 340)) #hide
ax = Axis(fig[1, 1]; xlabel="passes", ylabel="relative error", yscale=log10) #hide
for s in counts #hide
  scatterlines!(ax, collect(passes), errors[s]; label=s == 1 ? "1 subset" : "$s subsets") #hide
end #hide
Legend(fig[1, 2], ax; framevisible=false) #hide
save("subsets_errors.png", fig) #hide
nothing #hide
# ![The error after each pass for several numbers of subsets](subsets_errors.png)

# With one subset (SIRT), the error decreases slowly, and with more subsets it decreases faster per
# pass. With one subset per view, the error stops decreasing after a few passes and stays above that
# of 30 subsets. With many subsets, OS-SART cycles near the solution instead of converging to it.
# The relaxation (`relaxation`, between 0 and 2) scales the updates, and smaller values make them
# more cautious. Together with the number of passes, it determines how close the image gets to the
# solution. This also matters for noisy data, where many subsets amplify the noise faster.
#
# ## Using other solvers
#
# Other solvers, such as CGNR and FISTA, use all views in every iteration. The plan `"iterative"` is
# intended for these solvers and has no subsets. Its projector can compute projection and back
# projection together in one pass over the rays, which CGNR uses.
#
# In the plans above, the step [`OrderedSubsetsParameters`](@ref) splits the projector. Without
# plans, [`OrderedSubsets`](@ref) does the same for any projector, and the result can be passed to
# [`CTProblem`](@ref):

A = OrderedSubsets(JosephProjector(image, geometry), 20)
problem = CTProblem(A, projections(data); constraints=[PositiveProjection()])
x = solve(problem, OSSARTSpec(; iterations=3));

#-
#
#
# References:
#
# - A. H. Andersen, A. C. Kak, "Simultaneous algebraic reconstruction technique (SART): a superior
#   implementation of the ART algorithm", Ultrasonic Imaging 6(1), 81–94, 1984.
