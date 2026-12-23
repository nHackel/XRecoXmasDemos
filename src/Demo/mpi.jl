# The MPI scan of the ornaments. The system matrices of the two tracers come from the equilibrium model of MNPDynamics.jl.

"""
    MPISimulation(; core1 = 24.0, core2 = 24.0, relaxation1 = 0.0, relaxation2 = 2.0, noise = 0.1)

A single-patch MPI scan with a 3D Lissajous sequence. `core1` and `core2` are the core diameters of the tracers in nm,
`relaxation1` and `relaxation2` their relaxation times in microseconds, and `noise` is in percent of the largest value. The
relaxation is a factor `1 / (1 + 2 pi i f tau)` per frequency.
"""
@parameter struct MPISimulation <: AbstractImageReconstructionParameters
  "Core diameter of tracer 1. Larger cores give a stronger signal and more detail."
  core1::Float64 = 24.0
  "Core diameter of tracer 2"
  core2::Float64 = 24.0
  "Relaxation time of tracer 1"
  relaxation1::Float64 = 0.0
  "Relaxation time of tracer 2. The tracers can only be separated if their relaxation differs."
  relaxation2::Float64 = 2.0
  "Noise in percent of the largest value"
  noise::Float64 = 0.1

  @validate begin
    @assert core1 > 0 && core2 > 0 "the core diameters must be positive"
    @assert relaxation1 >= 0 && relaxation2 >= 0 "relaxation times are not negative"
    @assert noise >= 0 "the noise is not negative"
  end
end

"""
    MPIScan(signal, rows, S, grid)

A simulated measurement: the `signal` in frequency space with the frequencies of `BAND`, the receive channels and the frames,
and the system matrix `S` of both tracers for the `rows` of the signal that are used for the reconstruction. The columns of `S`
are the voxels of `grid`, first of tracer 1 and then of tracer 2.
"""
struct MPIScan{TS, G}
  signal::Array{ComplexF32, 3}
  rows::Vector{Int}
  S::TS
  grid::G
end

"The part of the signal that is used for the reconstruction, with a column per frame"
selecteddata(scan::MPIScan) = reshape(scan.signal, :, size(scan.signal, 3))[scan.rows, :]

"The voltage over one frame of the receive channel `channel`"
function voltage(scan::MPIScan, channel, frame)
  spectrum = zeros(ComplexF32, NUMSAMPLES ÷ 2 + 1)
  spectrum[BAND] .= view(scan.signal, :, channel, frame)
  return irfft(spectrum, NUMSAMPLES)
end

"The rows of the system matrix that belong to `channel`, those with the strongest signal of `tracer` first"
function components(scan::MPIScan, channel, tracer)
  rows = findall(row -> cld(row, length(BAND)) == channel, scan.rows)
  return rows[sortperm([norm(pattern(scan, row, tracer)) for row in rows]; rev = true)]
end

"The system matrix row `row` of `tracer` as an image"
function pattern(scan::MPIScan, row, tracer)
  n = prod(size(scan.grid))
  return reshape(view(scan.S, row, (tracer - 1) * n .+ (1:n)), size(scan.grid))
end

"The mixing orders with the smallest sum that give the frequency `k`, in steps of the spectrum"
function mixingorders(k)
  fx, fy, fz = CYCLE .÷ DIVIDERS
  orders = [(mx, my, (k - mx * fx - my * fy) ÷ fz) for mx in -40:40 for my in -40:40 if iszero(mod(k - mx * fx - my * fy, fz))]
  return argmin(m -> sum(abs, m), orders)
end

# The tree lies along `x` in the MPI scanner. Positions there are in m, those of the CT scanner in mm.
const MPI_TO_CT = AffineTransform(1000 .* [0 1 0; 0 0 1; 1 0 0], [0, 0, 0]; source = MPIScanner(), target = CTScanner())

# Sequence: amplitudes and gradient in T and T/m, the base frequency and its dividers
const DRIVEFIELD = (0.012, 0.012, 0.012)
const GRADIENT = (-0.5, -0.5, 1.0)
const BASEFREQUENCY = 2.5e6
const DIVIDERS = (102, 96, 99)
const MPI_GRID = GridGeometry((25, 25, 9); spacing = (0.002, 0.002, 0.003), center = (0, 0, 0), space = MPIScanner())
const LOWESTFREQUENCY = 80e3
const NUMROWS = 3000

const CYCLE = lcm(DIVIDERS...)
const NUMSAMPLES = CYCLE ÷ 4
# The samples of a receive channel in frequency space above LOWESTFREQUENCY, and their frequencies in Hz
const BAND = (ceil(Int, LOWESTFREQUENCY * CYCLE / BASEFREQUENCY) + 1):(NUMSAMPLES ÷ 2 + 1)
const FREQUENCIES = (BAND .- 1) .* (BASEFREQUENCY / CYCLE)

# The components `rows` of the signal of a sample with the core diameter `core` in nm at each of the `voxels`, for the three
# receive channels one after the other
function equilibriumsignal(core, voxels, rows = 1:3length(BAND))
  times = range(0, step = 4 / BASEFREQUENCY, length = NUMSAMPLES)
  fourier = plan_rfft(zeros(NUMSAMPLES))
  S = Matrix{ComplexF32}(undef, length(rows), length(voxels))
  Threads.@threads for v in eachindex(voxels)
    r = index_to_world(MPI_GRID, Tuple(voxels[v]))
    field(t) = SVector(ntuple(c -> DRIVEFIELD[c] * sinpi(2 * BASEFREQUENCY / DIVIDERS[c] * t) - GRADIENT[c] * r[c], 3))
    moment = simulationMNP(field, times, EquilibriumModel(); DCore = core * 1e-9)
    # The voltage is the derivative of the moment
    signal = reduce(vcat, [im .* (BAND .- 1) .* (fourier * moment[:, channel])[BAND] for channel in 1:3])
    S[:, v] .= view(signal, rows)
  end
  return S
end

# The strongest rows of the system matrices of both tracers, the numbers of these rows, and the scaling of both matrices. They
# take some seconds, so they are kept in files.
function systemmatrices(core1, core2)
  file = joinpath(pkgdir(@__MODULE__), "cache", "system_$(core1)_$(core2).jls")
  isfile(file) && return deserialize(file)
  voxels = vec(collect(CartesianIndices(size(MPI_GRID))))
  strength(core) = (S = equilibriumsignal(core, voxels[1:23:end]); vec(sum(abs2, S; dims = 2)) ./ sum(abs2, S))
  rows = sort(partialsortperm(strength(core1) .+ strength(core2), 1:NUMROWS; rev = true))
  # Concentrations are relative to a sample of each tracer with the same strength of the signal
  matrix(core) = (S = equilibriumsignal(core, voxels, rows); scale = 100 / norm(S); (S .* scale, scale))
  S1, scale1 = matrix(core1)
  S2, scale2 = core1 == core2 ? (S1, scale1) : matrix(core2)
  mkpath(dirname(file))
  serialize(file, (S1, S2, rows, scale1, scale2))
  return S1, S2, rows, scale1, scale2
end

function simulate(params::MPISimulation, scene::SceneParameters)
  S1, S2, rows, scale1, scale2 = systemmatrices(params.core1, params.core2)
  frequencies = repeat(FREQUENCIES, 3)
  relaxation(tau) = ComplexF32.(1 ./ (1 .+ 2im * pi * 1e-6 * tau .* frequencies))
  relaxation1, relaxation2 = relaxation(params.relaxation1), relaxation(params.relaxation2)
  S = hcat(S1 .* relaxation1[rows], S2 .* relaxation2[rows])

  # The signal has all frequencies, but only needs the voxels with tracer
  grid = transform_geometry(MPI_GRID, MPI_TO_CT)
  function signal(tracer, core, relaxation, scale)
    image = reshape(tracerimage(scene, grid, tracer), :, scene.frames)
    filled = findall(!iszero, vec(sum(image; dims = 2)))
    voxels = vec(collect(CartesianIndices(size(grid))))[filled]
    return relaxation .* scale .* (equilibriumsignal(core, voxels) * complex(image[filled, :]))
  end
  data = signal(1, params.core1, relaxation1, scale1) .+ signal(2, params.core2, relaxation2, scale2)
  data .+= Float32(params.noise / 100) * maximum(abs, data) .* randn(Xoshiro(2), ComplexF32, size(data))
  # Kaczmarz reads rows, which are the columns of the parent
  return MPIScan(reshape(ComplexF32.(data), length(BAND), 3, :), rows, transpose(copy(transpose(S))), MPI_GRID)
end
