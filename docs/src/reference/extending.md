# Extending

These are the interfaces for packages that extend TomographicProblems: a modality with its own domains, a
new solver backend, or a new executor. They are public but not exported; import them to add
methods. [Write an Executor](@ref) walks through the executor interface.

## Domains

A modality package defines domains for unknowns without a grid as subtypes of
`Tomograms.AbstractDomain` with methods of `Tomograms.dims` and `Base.size`, and may choose the
array its solution is written to:

```@docs
TomographicProblems.allocate
```

## Backends

A backend defines an abstract subtype of `AbstractLinearSolverSpec` with one spec per solver, and
implements `check`, `init` and `solve!` for it; `init` and `solve!` are the functions of
CommonSolve.jl. Its own terms pass through with `isbackendterm`. New penalty functions are
subtypes of `AbstractPenalty`, which a backend translates. A backend may add methods of
`solverspec` for names of its solvers, and a method of `reinit!` to reuse a solver for subproblems that
differ only in their data.

```@docs
TomographicProblems.AbstractInverseProblem
TomographicProblems.AbstractLinearSolverSpec
TomographicProblems.AbstractPenalty
TomographicProblems.Subproblem
TomographicProblems.check
TomographicProblems.init
TomographicProblems.reinit!
TomographicProblems.solve!
TomographicProblems.isbackendterm
```

## Executors

An executor names the dimensions it may run in parallel and runs the subproblems along them,
either itself (`foreachsubproblem`) or as a pool of workers (`workers`, `withworker`).

```@docs
TomographicProblems.AbstractExecutor
TomographicProblems.Worker
TomographicProblems.paralleldims
TomographicProblems.foreachsubproblem
TomographicProblems.workers
TomographicProblems.withworker
```
