# Analytic or Iterative?

CTReco offers two kinds of reconstructions. Analytic reconstructions (the plans `"fdk"` and `"fbp"`)
filter the data and back project them once. Iterative reconstructions (`"iterative"`, `"sirt"`,
`"sart"`, `"ossart"`) start from an image and improve the match between its projections and the data step by step. This
page explains what each kind assumes and when to use it.

## What the analytic reconstruction assumes

Filtered back projection inverts the projection exactly when every line through the object is
measured, with the views evenly spread over the arc ([Filtered Back Projection](@ref) shows why).
FDK extends this to cone beams on a circular orbit, where it is an approximation away from the plane
of the orbit. Both methods require:

- **a circular orbit**: the source moves on a circle about the rotation axis. CTReco rejects helical
  scans, tomosynthesis and scans along other paths.
- **a sufficient angular range**: the scan covers a full turn, or at least half a turn plus the fan
  angle with [`ParkerWeights`](@ref) ([Short Scans](@ref)).
- **enough views**: with few views, the missing directions cause streaks in the image
  ([Sparse Views](@ref)).
- **a detector that covers the object** in every view: if parts of the object lie outside the
  measured rays (truncated projections), the image is wrong.
- **data that match the model**: the methods assume one ray per cell and line integrals without
  noise. The filter amplifies high frequencies and with them the noise. The window of the filter
  reduces this noise at the cost of sharpness.

FDK is fast, because it needs only one filtering and one back projection. A single iteration of an
iterative method already needs a projection and a back projection.

## What the iterative reconstruction adds

An iterative reconstruction solves `A x ≈ y` for the image `x`, with the projector `A` of
CTOperators.jl ([Reconstruction as an Inverse Problem](@ref)). It works for any geometry that the
projector supports and needs no weights for lines measured twice. It can also use information that
is not contained in the data:

- **constraints**, such as a positive image (`PositiveProjection()`);
- **penalties**, such as total variation (`TV(λ)`), which favor images with certain properties. They
  help when few views or a limited arc do not determine the image uniquely;
- **a finer model of the measurement**, such as several rays per detector cell
  ([Sample the Detector Cells](@ref)).

Each iteration costs a projection and a back projection, and a reconstruction usually needs several
to many iterations.

## Choosing for your scan

| scan | analytic | iterative |
|:-----|:---------|:----------|
| circular, full turn, many views | `"fdk"`: one pass | any plan, with constraints and penalties |
| circular, short scan | `"fdk"` with `redundancy=ParkerWeights()` | no weights needed, also for less than a short scan |
| helical, tomosynthesis, any other path | not applicable | `"ossart"` and others |
| few views or a limited arc | streaks | constraints and penalties such as `TV(λ)` |
| large detector cells | not modeled | `detector=DetectorSampling(...)` |

An iterative method can also start from the analytic image ([Reconstruct with FDK](@ref) shows this
with CGNR).
