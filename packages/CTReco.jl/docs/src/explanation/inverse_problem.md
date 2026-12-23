# Reconstruction as an Inverse Problem

The iterative plans of CTReco compute the image as the solution of an optimization problem. This
page states the problem and explains its parts, how the plans set them, and which solvers are
available.

## Stating the problem

The projector `A` of CTOperators.jl maps an image `x`, which contains the attenuation in every
voxel, to the line integrals of the scan.
[System Matrix](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/explanation/system_matrix/)
of CTOperators.jl explains this in detail. The measured line integrals `y` satisfy `y ≈ A x`, up to
noise and the errors of the model. The iterative plans solve

```math
\min_{x \in C} \; \frac{1}{2} \lVert A x - y \rVert_2^2 + \sum_k R_k(x),
```

The first term measures how well the image fits the data. The penalties ``R_k`` favor images with
certain properties, and the constraint set ``C`` contains the images that are allowed.

Without penalties and constraints, the problem is usually ill-posed. Many images fit the data almost
equally well, for example when views are missing, and the noise of the data would be amplified
without limit. Penalties and constraints select among these images. Stopping the solver early has a
similar effect, because the first iterations of most solvers fit the coarse structures of the image,
and the later ones fit its details and the noise.

## How plans set up the problem

[`CTProblem`](@ref) creates the problem from the projector and the data, as a `TomographicProblem`
of [TomographicProblems.jl](https://github.com/JuliaImageRecon/TomographicProblems.jl). In the plans,
[`ProjectorParameters`](@ref) build the projector, and [`LeastSquaresSolverParameter`](@ref) contain
the penalties, the constraints and the solver. The parts of the problem correspond to the following
parameters:

- **the projector** `A`: `projector` sets the method, by default Joseph's method (see
  [Comparing Projectors](https://JuliaImageRecon.github.io/CTOperators.jl/dev/generated/explanation/comparing/)
  of CTOperators.jl). `imagemask` sets the voxels to reconstruct, and `detector` sets several rays
  per detector cell.
- **the data** `y`: these are the line integrals after the preprocessing
  ([What a CT Scanner Measures](@ref)).
- **the penalties** ``R_k``: `penalties` is a list of terms of TomographicProblems.jl. Examples are `L2(λ)`,
  which favors small values (Tikhonov regularization), `TV(λ)`, which favors images with few jumps
  (total variation), and `L1(λ)`. `normalizeReg` scales their weights by the size of the data.
- **the constraints** ``C``: `constraints` is a list of constraints, for example
  `PositiveProjection()`.
- **the solver**: `solver` is a solver of TomographicProblems.jl such as `CGNRSpec`, `OSSARTSpec` or
  `FISTASpec`. `iterations` sets the number of iterations, and further options are described in
  [`LeastSquaresSolverParameter`](@ref).

## Choosing a solver

The solvers come from [RegularizedLeastSquares.jl](https://github.com/JuliaImageRecon/RegularizedLeastSquares.jl):

- **CGNR** is the conjugate gradient method on the normal equations ``A^\top A x = A^\top y``. It is
  fast for least squares and supports an `L2` penalty, but no other penalties. Positive or real
  images are possible as a constraint, which is applied once after the last iteration. The projector
  computes ``A^\top A x`` in one pass over the rays.
- **OS-SART** updates the image from one subset of the views at a time, scaled by the row and column
  sums of `A` ([Use Ordered Subsets](@ref)). With one subset it is the method SIRT, and with one
  subset per view it is SART. Constraints are applied after every subset. One further penalty can be
  applied with its proximal map after every pass, which is a heuristic that does not minimize the
  problem above. The plans `"sirt"`, `"sart"` and `"ossart"` use this solver.
- **FISTA** and related proximal gradient methods (POGM, OptISTA) alternate a gradient step for the
  data term with the proximal map of the penalty, a step that moves the image toward smaller values
  of the penalty. They support penalties such as `TV(λ)` and `L1(λ)`, and constraints.
- **ADMM** and **Split Bregman** split the problem into a least-squares part, which is solved with
  the conjugate gradient method (CG), and a part for the penalties. They support several penalties
  at once.

The weight `λ` of a penalty balances the fit of the data against the penalty. Its best value depends
on the noise of the data and on the object, and is usually found by comparing several values.
