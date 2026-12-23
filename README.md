# XReco Xmas Demo

A small Christmas tree is scanned with CT, and the tracers in its ornaments with MPI. Both scans are simulated, reconstructed
and shown on top of each other. This is a proof of concept for settings forms and an image viewer in Julia.

## Installation

1. Install Julia with [juliaup](https://github.com/JuliaLang/juliaup), then Julia 1.13:

   ```
   juliaup add 1.13
   ```

2. Clone this repository. It contains all packages that are not registered in the needed state, so nothing else has to be
   cloned.

## Start

In the folder of the repository:

```
julia +1.13 -t auto,1 demo.jl
```

The first start downloads and compiles the packages, which takes several minutes. Later starts take seconds. The demo opens in
its own window; closing the window ends it.

If the window does not open, use the browser instead and go to <http://localhost:8080>. Ctrl-C ends the demo.

```
julia +1.13 -t auto,1 demo.jl --browser
```

The demo needs about 4 GB of free memory. It was tested on Linux.

## What to do

Follow the pages in the sidebar from top to bottom:

1. **Tree**: choose a tree, then the tracers and the pulses of its ornaments.
2. **Simulation**: run the CT scan and the MPI scan, and look at the system matrix. The first MPI scan with a new core
   diameter takes some seconds longer.
3. **Reconstruction**: change the settings and reconstruct both scans.
4. **Display**: press *Update*, then *Play*. Drag to rotate the tree.

*Update* on the display pages runs every step whose settings changed, so you can also go there directly.

## Packages

The packages are in `packages/`, each a git subtree of the commit below. All are under the MIT license. Please report problems
with the demo here and not to the packages.

| Package | Commit | Branch |
|---|---|---|
| AbstractImageReconstruction | `0b9eb3b` | `nh/air07` |
| Atelier.jl | `759032f` | `main` |
| CTOperators | `b94a0e9` | `nh/intensity` |
| CTReco.jl | `f965a0a` | `main` |
| MNPDynamics.jl | `689bb5e` | `master` |
| MPIFiles.jl | `6c43c61` | `nh/tomoimages` |
| MPIReco.jl | `f79f55b` | `nh/air07` |
| RegularizedLeastSquares | `bc8263a` | `master` |
| Tomograms.jl | `0d132bd` | `main` |
| TomographicProblems.jl | `eaa061b` | `main` |
| XRecoDemo | `1c9be1a` | `main` |
