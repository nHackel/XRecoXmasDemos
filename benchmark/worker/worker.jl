# One library on a list of problems, in that library's environment (benchmark/envs/<lib>):
#   julia --project=benchmark/envs/<lib> --threads=N worker.jl <lib> <out.csv> <budget> <problem>...
# Per problem: the setup (plan) time, the reconstruction of the problem's data (minimum and median
# over repeated calls within the time budget) and the relative error of the reconstruction against
# the phantom image. Appends one CSV row per problem.

using BenchmarkTools, Printf

const LIB, OUT, BUDGET = ARGS[1], ARGS[2], parse(Float64, ARGS[3])
# the GPU of GPU libraries, counted from 1 (bench.jl --device)
const DEVICE = parse(Int, get(ENV, "BENCH_DEVICE", "1"))
const PROBLEM_NAMES = ARGS[4:end]

# Defaults for CPU libraries; adapters for devices override them: the device in the results, moving
# arrays to the device, and waiting for the device to finish (timings include it).
device_name() = "CPU"
device_array(state, a) = a
synchronize(state) = nothing

include(joinpath(@__DIR__, "..", "src", "problems.jl"))
include(joinpath(@__DIR__, "adapters", LIB * ".jl"))

const HEADER = "lib,version,method,device,problem,nvoxels,nrays,threads,setup_s,recon_min_s,recon_median_s,rel_error"

function measure(p::Problem)
  t_setup = @elapsed state = setup(p)
  t_setup = min(t_setup, @elapsed setup(p))          # second call: without compilation
  truth = phantom_image(p)
  y = device_array(state, projection_data(p))
  x = device_array(state, zeros(Float32, size(truth)))
  reconstruct!(state, x, y); synchronize(state)     # compile
  b = @benchmark (reconstruct!($state, $x, $y); synchronize($state)) seconds = BUDGET evals = 1
  err = norm(Array(x) - truth) / norm(truth)
  (minimum(b).time / 1e9, median(b).time / 1e9, t_setup, err)
end

isfile(OUT) || write(OUT, HEADER * "\n")
for name in PROBLEM_NAMES
  p = PROBLEMS[name]()
  supports(p) || continue
  rmin, rmed, tsetup, err = measure(p)
  row = join([LIB; library_version(); "\"$(method_name())\""; "\"$(device_name())\""; name; prod(size(p.image));
              nrays(p.geometry); Threads.nthreads(); [@sprintf("%.4g", t) for t in (tsetup, rmin, rmed, err)]], ",")
  @printf("%-24s %-12s reconstruction %8.2f ms  setup %7.3f s  error %.4f\n", LIB, name, 1e3rmin, tsetup, err)
  open(io -> println(io, row), OUT, "a")
end
