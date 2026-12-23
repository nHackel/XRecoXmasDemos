# CTReco.jl

CTReco.jl reconstructs images from computed tomography (CT) data. It reconstructs with the
projectors of [CTOperators.jl](https://github.com/JuliaImageRecon/CTOperators.jl) on the CPU and on
GPUs, takes any measured data that implements its data interface, and returns the images as
[Tomograms.jl](https://github.com/JuliaImageRecon/Tomograms.jl) `Tomogram`s. Reconstructions are
plans of [AbstractImageReconstruction.jl](https://github.com/JuliaImageRecon/AbstractImageReconstruction.jl),
called by name:

```julia
using CTReco

data = CTScan(y, geometry)              # line integrals y of a scan, geometry of CTOperators.jl
x = reconstruct("fdk", data; recoSize=(256, 256, 128))
```

[![](https://img.shields.io/badge/docs-dev-blue.svg)](https://JuliaImageRecon.github.io/CTReco.jl/dev)
[![Build Status](https://github.com/JuliaImageRecon/CTReco.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/JuliaImageRecon/CTReco.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![codecov](https://codecov.io/gh/JuliaImageRecon/CTReco.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/JuliaImageRecon/CTReco.jl)

> [!IMPORTANT]
> CTReco.jl is early in its development, and its interface may still change.

Part of the [JuliaImageRecon](https://github.com/JuliaImageRecon) family.
