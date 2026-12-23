# Benchmarks of CTReco.jl

Compares the FDK of CTReco.jl, which back projects with the voxel-driven projector of CTOperators.jl,
with that of Sinograms.jl. Run from the repository root with any Julia; the orchestrator uses the
standard library only. The benchmarks of CTOperators.jl compare the projectors.

```
julia benchmark/bench.jl list                       # suites, problems, libraries
julia benchmark/bench.jl run fdk --threads 1,24
julia benchmark/bench.jl run fdk --libs ctreco-fdk-rocm --threads 1
```

GPU libraries (`ctreco-fdk-rocm`: AMD GPUs through AMDGPU.jl; `ctreco-fdk-cuda`: NVIDIA GPUs through
CUDA.jl) run only when named with `--libs`. Options: `--libs` (comma separated), `--threads` (comma
separated, default all cores), `--device` (the GPU of GPU libraries, counted from 1, default 1),
`--budget` (seconds of repeated calls per measurement, default 2). Measure on a quiet machine.

## How it works

Each library runs in a worker process with its own environment (`envs/<lib>/Project.toml`,
instantiated on first use) and the requested number of threads.

- `src/problems.jl`: the problems (image geometry, projection geometry) and a phantom of three
  ellipsoids (ImagePhantoms.jl), the same in every worker. `src/suites.jl`: the suites.
- `worker/worker.jl`: per problem the setup time (second call), the reconstruction of the problem's
  data (the projection of the phantom with `JosephProjector`, Float32; minimum and median of repeated
  calls within the budget) and its relative error against the phantom image.
- `worker/adapters/<lib>.jl`: maps our problem onto the library:
  - `ctreco-fdk`: `FDK` with the plain ramp filter; with `-rocm` and `-cuda` on a GPU.
  - `sinograms-fdk`: `fdk` of Sinograms.jl with `plan_fbp` and its default filter (`decon1=true`,
    divided by sinc²), `sinograms-fdk-nodecon1` with `decon1=false`. Its `CtFanFlat` geometry is
    checked to be the problem's geometry.

Results go to `out/<time>-<suite>.csv` (not versioned), one row per library, problem and thread
count, with the device.

## Results

`julia benchmark/bench.jl run fdk --threads 24,1` and `--libs ctreco-fdk-rocm --threads 1`: the
problem `fdk128`, a full circular scan with a flat detector (360 views, 256 × 128 cells of 2 mm, 1 mm
at the axis, the source 500 mm from the axis) and a volume of 128³ voxels of 1 mm, with the phantom of
`src/problems.jl`; the plain ramp filter in CTReco.jl. Setup: building the plan (`FDK` / `plan_fbp`);
reconstruction: `plan * y` / `fdk(plan, y)`, minimum of repeated calls; error: relative to the
phantom image.

Float32, AMD Ryzen 9 9900X (12 cores, 24 threads), Radeon RX 7900 XT (ROCm), Julia 1.13.3,
Sinograms 0.5.1, CTOperators.jl at 9523bdb, which contained this `FDK` (default launch: runs of 8 voxels on the CPU, of 2 on ROCm),
2026-11-15:

| library | setup | reconstruction, 24 threads | reconstruction, 1 thread | error |
|---|---|---|---|---|
| CTReco `FDK` (CPU) | 9 ms | 0.18 s | 2.2 s | 0.053 |
| Sinograms `fdk` (CPU) | < 1 ms | 0.86 s | 6.9 s | 0.042 |
| Sinograms `fdk`, `decon1=false` (CPU) | < 1 ms | 0.82 s | 6.9 s | 0.053 |
| CTReco `FDK` (ROCm) | 3 ms | 12 ms | | 0.053 |

With `decon1=false`, the filter of CTReco.jl, Sinograms.jl's error equals ours; its default
divides the filter by sinc² (its `src/fbp/filter.jl`).

### Runs of voxels

The time of FDK on `fdk128` for the layouts of `LaunchConfig`, on the Radeon RX 7900 XT (ROCm), with
the same versions, 2026-11-15:

| layout | reconstruction |
|---|---|
| () one voxel per thread | 15.9 ms |
| (2,), the default on GPUs | 12.1 ms |
| (4,) | 12.6 ms |
| (8,) | 13.7 ms |
| (16,) | 15.1 ms |

Workgroups of 64 or 256 instead of the choice of KernelAbstractions.jl change the times by at most
0.8 ms for runs of 1 and 2, and by up to 2.2 ms for runs of 16.
