# Reconstruction Plans

The reconstructions are algorithms with parameters of
[AbstractImageReconstruction.jl](https://github.com/JuliaImageRecon/AbstractImageReconstruction.jl).
The plans of CTReco are TOML files that describe these algorithms, so that they can be called by
name, for example `reconstruct("fdk", data; recoSize=(128, 128, 64))`. They are the plans of the
modality [`CT`](@ref).

| Plan | Algorithm | Steps |
|:-----|:----------|:------|
| `"fdk"`, `"fbp"` | [`AnalyticReconstruction`](@ref) | [`LineIntegralParameters`](@ref), [`FDKParameters`](@ref) |
| `"iterative"` | [`IterativeReconstruction`](@ref) | [`LineIntegralParameters`](@ref), [`ProjectorParameters`](@ref), [`LeastSquaresSolverParameter`](@ref) with [`RegularizationParameters`](@ref) |
| `"sirt"`, `"sart"`, `"ossart"` | [`IterativeReconstruction`](@ref) | the same, with the projector in [`OrderedSubsetsParameters`](@ref) |

`"fdk"` and `"fbp"` are the same plan. The method is called FDK for cone beams and filtered back
projection (FBP) for parallel beams. `"iterative"` contains the steps with their defaults. `"sirt"`,
`"sart"` and `"ossart"` select the solver OS-SART with one subset, one subset per view and 10
subsets, respectively. The parameters of all steps can be set by name as keywords.
The steps `FDKParameters` and `ProjectorParameters` contain the image grid, [`ImageGridParameters`](@ref).

```@autodocs
Modules = [CTReco]
Pages = ["algorithms/algorithms.jl", "algorithms/plans.jl", "algorithms/preprocessing.jl", "algorithms/grid.jl",
         "algorithms/analytic.jl", "algorithms/iterative.jl"]
Private = false
```
