# XReco Xmas Demo

A proof of concept: a small Christmas tree is scanned with CT and the tracers in its ornaments with MPI. CT sees only the
tree, MPI only the ornaments. Both are simulated, reconstructed with CTReco.jl and MPIReco.jl and shown on top of each other.

```
julia +release --project=. -e 'using Pkg; Pkg.instantiate()'
julia +release -t auto,1 --project=. bin/demo.jl
```

`--browser` serves the demo at <http://localhost:8080> instead of opening a window. The packages are taken from the folders
next to this one, see `[sources]` in `Project.toml`.

The code has three parts that do not depend on each other's details:

* `src/RecoForms`: forms for the settings of a plan of AbstractImageReconstruction.jl, without a display
* `src/Viewer`: the viewer with overlays, 3D plots and profiles, for plain arrays and for the images of Tomograms.jl, as a component for Atelier.jl
* `src/Demo`: the tree, the simulations, the theme and the pages

The system matrices of the MPI scan are simulated with the equilibrium model of MNPDynamics.jl and kept in `cache/`. The
relaxation of the tracers is a factor per frequency.
