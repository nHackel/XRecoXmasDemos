# CTReco.jl

*Reconstructs images from computed tomography (CT) data.*

A CT scanner measures how much X-rays are attenuated along many lines through an object. CTReco
computes an image of the attenuation inside the object from these measurements. It uses the
projectors of [CTOperators.jl](https://github.com/JuliaImageRecon/CTOperators.jl), which compute the
integrals of the attenuation along the measured lines for a given image. The result is a `Tomogram`
of [Tomograms.jl](https://github.com/JuliaImageRecon/Tomograms.jl), which stores the image together
with its grid.

The input of a reconstruction is a data object that implements the interface
[`AbstractCTData`](@ref). It contains the measured values and the geometry of the scan, and it
states whether the values are intensities or line integrals. [`CTScan`](@ref) holds such data in
memory, and data from a file format can be used by implementing the interface. Everything else that
a reconstruction needs, such as the image grid or the filter, is a parameter of the reconstruction.
The reconstructions are stored as plans of
[AbstractImageReconstruction.jl](https://github.com/JuliaImageRecon/AbstractImageReconstruction.jl)
and are called by name:

```@example home
using CTReco
using CTReco.Tomograms: axiscoords

geometry = circular_cone_beam(; angles=range(0, 2pi, 121)[1:120], dso=200, dsd=400, nu=96, nv=64, du=1.0)
image = GridGeometry((48, 48, 32); center=(0, 0, 0))   # voxels of 1 mm

# the line integrals of a ball of radius 10 at the center, measured by the forward projection
ball = [x^2 + y^2 + z^2 < 100 ? 0.02f0 : 0.0f0 for x in axiscoords(image, 1), y in axiscoords(image, 2), z in axiscoords(image, 3)]
y = VoxelDrivenProjector(image, geometry) * ball

x = reconstruct("fdk", CTScan(y, geometry); recoSize=(48, 48, 32), spacing=(1, 1, 1))
size(x), maximum(x)
```

## Features

- **Analytic reconstruction**: the method of Feldkamp, Davis and Kress (FDK) for circular cone-beam
  scans with flat or curved detectors, and filtered back projection for parallel beams. Both support
  the common windows of the ramp filter, Parker weights for short scans, and custom windows and
  weights.
- **Iterative reconstruction**: least squares with penalties such as total variation and constraints
  such as positivity, solved with SIRT, SART, OS-SART, CGNR, FISTA, ADMM and other solvers. The
  iterative methods work for any scan geometry, including helical scans and tomosynthesis, and for
  scans with few views.
- **Preprocessing**: conversion of raw intensities to line integrals, with exchangeable corrections
  of the detector offset, the gain of the cells and the drift of the tube.
- **Models of the measurement**: the projectors of CTOperators.jl (Siddon, Joseph, distance driven,
  voxel driven), with several rays per detector cell, and a model of cells that average intensities.
- **CPU and GPU**: all reconstructions run on the CPU and on GPUs.
- **Custom data types**: the reconstructions take any data that implements [`AbstractCTData`](@ref).
- **Reconstruction plans**: reconstructions can be stored, loaded and changed as plans of
  AbstractImageReconstruction.jl. They are configured in the same way as those of MRIReco.jl.

## Where to Go Next

- [Getting Started](@ref) reconstructs a phantom step by step.
- Each tutorial reconstructs one kind of data and compares several reconstructions. There are
  tutorials for a [circular cone beam](@ref "Circular Cone Beam"),
  [short scans](@ref "Short Scans"), [helical scans](@ref "Helical Scans"),
  [sparse views](@ref "Sparse Views") and [raw intensities](@ref "From Raw Intensities").
- The how-to guides show how to solve single tasks:
  - [create data](@ref "Create Data from Arrays") or
    [implement the data interface](@ref "Implement the Data Interface"), and
    [correct the raw data](@ref "Correct Dark Field, Flat Field and Drift");
  - [configure reconstructions with plans](@ref "Configure a Reconstruction with Plans"),
    [choose the image grid](@ref "Choose the Image Grid"),
    [reconstruct with FDK](@ref "Reconstruct with FDK"),
    [use ordered subsets](@ref "Use Ordered Subsets"),
    [sample the detector cells](@ref "Sample the Detector Cells"),
    [use the intensity model](@ref "Use the Intensity Model"),
    [run on a GPU](@ref "Run a Reconstruction on the GPU") and
    [configure the kernel launch](@ref "Configure the Kernel Launch");
  - add custom [parameters](@ref "Add Parameters of Your Own"), a custom
    [reconstruction algorithm](@ref "Add a Reconstruction Algorithm") or custom
    [FDK windows and weights](@ref "Write FDK Windows and Weights").
- The explanation pages describe the [architecture](@ref "Package Architecture"),
  [what a CT scanner measures](@ref "What a CT Scanner Measures"), the
  [average over a detector cell](@ref "Averaging over a Detector Cell"), the
  [image grid and its space](@ref "Image Grid and Coordinate Spaces"), when to reconstruct
  [analytically or iteratively](@ref "Analytic or Iterative?"),
  [filtered back projection](@ref "Filtered Back Projection") and
  [reconstruction as an inverse problem](@ref "Reconstruction as an Inverse Problem").
- The reference lists the [parameters](reference/parameters.md) of all plans and documents the
  [data interface](reference/data.md), the [plans](reference/plans.md), [FDK](reference/fdk.md) and
  the [iterative problem](reference/iterative.md).
- The documentation of [CTOperators.jl](https://JuliaImageRecon.github.io/CTOperators.jl/dev/)
  describes the projectors and how scans are defined, for example the
  [parameters of a scan](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/explanation/scan_parameters/)
  and its
  [conventions](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/explanation/conventions/).

## Package

```@docs
CTReco
```

## Related Packages

- [CTOperators.jl](https://github.com/JuliaImageRecon/CTOperators.jl): the geometries of the scans
  and the projectors.
- [Tomograms.jl](https://github.com/JuliaImageRecon/Tomograms.jl): the image grid and the images.
- [AbstractImageReconstruction.jl](https://github.com/JuliaImageRecon/AbstractImageReconstruction.jl):
  the reconstruction plans.
