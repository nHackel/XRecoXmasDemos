# Benchmarks of the reconstructions of CTReco.jl against other libraries. Run from the repository
# root with any Julia; the orchestrator uses the standard library only.
#
#   julia benchmark/bench.jl list                      suites, problems and libraries
#   julia benchmark/bench.jl run fdk --threads 1,24
#   julia benchmark/bench.jl run fdk --libs ctreco-fdk-rocm --threads 1
#
# Options: --libs (comma separated), --threads (comma separated, default: all cores), --budget
# (seconds of repeated calls per measurement, default 2), --device (the GPU of GPU libraries, counted
# from 1, default 1). Each library runs in a worker process with its own environment
# (benchmark/envs/<lib>, instantiated on first use), so that other libraries do not become
# dependencies of CTReco.jl. Results: benchmark/out/<time>-<suite>.csv.

using Dates, Printf

const ROOT = @__DIR__
const LIBS = ["ctreco-fdk", "sinograms-fdk", "sinograms-fdk-nodecon1"]
# GPU libraries: only run when named with --libs (they need the device)
const GPU_LIBS = ["ctreco-fdk-rocm", "ctreco-fdk-cuda"]

# the environment of a library: the part of its name before "-"
environment(lib) = joinpath(ROOT, "envs", first(split(lib, "-")))

include(joinpath(ROOT, "src", "suites.jl"))

function option(args, name, default)
  i = findfirst(==("--" * name), args)
  i === nothing ? default : args[i+1]
end

function instantiate(lib)
  env = environment(lib)
  run(`$(Base.julia_cmd()) --project=$env -e "using Pkg; Pkg.instantiate()"`)
end

function run_suite(suite, libs, threads, budget, device)
  haskey(SUITES, suite) || error("unknown suite $suite; see `julia benchmark/bench.jl list`")
  for lib in libs
    lib in [LIBS; GPU_LIBS] || error("$lib is not a library; see `julia benchmark/bench.jl list`")
  end
  mkpath(joinpath(ROOT, "out"))
  out = joinpath(ROOT, "out", Dates.format(now(), "yyyymmdd-HHMMSS") * "-$suite.csv")
  worker = joinpath(ROOT, "worker", "worker.jl")
  for lib in libs
    instantiate(lib)
    for nt in threads
      env = environment(lib)
      cmd = `$(Base.julia_cmd()) --project=$env --threads=$nt $worker $lib $out $budget $(SUITES[suite])`
      run(addenv(cmd, "BENCH_DEVICE" => device))   # the GPU of the GPU libraries
    end
  end
  println("results: ", out)
end

function main(args)
  isempty(args) && return println("usage: julia benchmark/bench.jl list | run <suite> [options]")
  if args[1] == "list"
    for (s, ps) in sort(collect(SUITES)); println("suite $s: ", join(ps, ", ")); end
    println("libraries: ", join(LIBS, ", "))
    println("GPU libraries (with --libs): ", join(GPU_LIBS, ", "))
  elseif args[1] == "run"
    libs = split(option(args, "libs", join(LIBS, ",")), ",")
    threads = parse.(Int, split(option(args, "threads", string(Sys.CPU_THREADS)), ","))
    run_suite(args[2], libs, threads, option(args, "budget", "2"), option(args, "device", "1"))
  else
    error("unknown command $(args[1])")
  end
end

main(ARGS)
