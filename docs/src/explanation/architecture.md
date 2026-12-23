# Package Architecture

CTReco builds on several packages of [JuliaImageRecon](https://github.com/JuliaImageRecon). This
page describes what each package does and how CTReco itself is organized.

## How the packages fit together

| package | task |
|:--------|:-----|
| [Tomograms.jl](https://github.com/JuliaImageRecon/Tomograms.jl) | the image grid (`GridGeometry`) and the image with its grid (`Tomogram`) |
| [CTOperators.jl](https://github.com/JuliaImageRecon/CTOperators.jl) | the geometries of CT scans and the projectors between images and line integrals, on CPUs and GPUs |
| [RegularizedLeastSquares.jl](https://github.com/JuliaImageRecon/RegularizedLeastSquares.jl) | the solvers, and the computations behind the penalties |
| [TomographicProblems.jl](https://github.com/JuliaImageRecon/TomographicProblems.jl) | inverse problems for any modality: a forward operator, data, penalties and constraints, solved on any device |
| [AbstractImageReconstruction.jl](https://github.com/JuliaImageRecon/AbstractImageReconstruction.jl) | reconstruction algorithms with nested parameters, and plans that store them |
| CTReco.jl | CT data, preprocessing, FDK, and the reconstructions as plans |

CTOperators.jl contains no reconstruction methods, and TomographicProblems.jl contains nothing specific to CT.
CTReco combines the two. MRIReco.jl builds on TomographicProblems.jl and AbstractImageReconstruction.jl in the
same way, so the reconstructions of both packages are configured alike.

## How CTReco is organized

- **`CTData`** defines the input of the reconstructions: the interface [`AbstractCTData`](@ref) and
  the type [`CTScan`](@ref) for data in memory. Data from a file format can be used by implementing
  the interface ([Implement the Data Interface](@ref)).
- **`core`** contains the reconstruction methods. They work on geometries and arrays and do not use
  AbstractImageReconstruction.jl. There are two modules:
  - `CTReco.Analytic` contains [`FDK`](@ref), the ramp filter and the redundancy weightings, which
    account for lines that are measured more than once.
  - `CTReco.Iterative` contains [`CTProblem`](@ref), which sets up the least-squares problem of a
    projector for TomographicProblems.jl, [`OrderedSubsets`](@ref), which splits the views of a projector
    into subsets, and [`IntensityModel`](@ref), the nonlinear model of cells that average
    intensities.
- **`algorithms`** makes these methods available as reconstructions of
  AbstractImageReconstruction.jl. It contains the preprocessing ([`LineIntegralParameters`](@ref)),
  the algorithms [`AnalyticReconstruction`](@ref) and [`IterativeReconstruction`](@ref) with their
  parameters, and the plans, which give them names.

A reconstruction runs its steps in order. The preprocessing first turns the data into line
integrals. In an analytic reconstruction, the analytic step then computes the image. In an iterative
reconstruction, the projection step builds the projector, and the solver step solves the problem.
Each step is a parameter with an abstract supertype and can be replaced by a custom type
([Add Parameters of Your Own](@ref)). [Add a Reconstruction Algorithm](@ref) shows how to combine
the steps in a new way.

## What a plan stores

A plan describes an algorithm whose parameters do not all have values yet. It can be stored as a
TOML file. The plans of CTReco contain the structure of the reconstructions and a few preset values.
For example, `"sart"` selects OS-SART with one subset per view. Parameters without a
default, such as the number of voxels, are set when the plan is used
([Configure a Reconstruction with Plans](@ref)).

## What depends on the scan

An algorithm can reconstruct many scans. Its parameters are the choices of the user, and they are the
same for every scan. Whatever is left open is derived from each scan anew when it is reconstructed,
for example the extent of the image and the element type. The algorithm does not remember these
values, so the result does not depend on the scans that were reconstructed before. If a value cannot
be derived, the reconstruction stops with an error that names what is missing. For example, the
extent of the image has no default for a helical scan.
