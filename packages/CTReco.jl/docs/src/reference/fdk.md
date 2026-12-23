# FDK

The module `CTReco.Analytic` contains the analytic reconstruction for circular scans. It uses the
voxel-driven back projection of CTOperators.jl (see [Reconstruct with FDK](@ref) and
[Filtered Back Projection](@ref)). The module also contains the redundancy weighting, which sets how
lines that are measured more than once are weighted. CTReco exports its names.

```@docs
CTReco.Analytic
```

```@autodocs
Modules = [CTReco.Analytic]
Pages = ["analytic/plan.jl", "analytic/redundancy.jl", "analytic/scan.jl"]
Private = false
```
