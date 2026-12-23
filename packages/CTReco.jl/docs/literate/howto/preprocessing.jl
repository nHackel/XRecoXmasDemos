# # Correct Dark Field, Flat Field and Drift
#
# Every plan of CTReco first turns measured intensities into line integrals with
# [`LineIntegralParameters`](@ref):
#
# ```math
# p = -\log \frac{I - D}{F - D},
# ```
#
# where `I` is the measured intensity, `D` the offset of the detector and `F` the intensity without
# the object. It then corrects the drift of the tube. Each part is a separate parameter that can be
# set by name in any plan. This guide lists the options. [From Raw Intensities](@ref) shows the
# effect of each correction, and [What a CT Scanner Measures](@ref) explains why they are needed.

using CTReco

# The examples use a parallel-beam scan without an object, with a dark and a flat field.

geometry = parallel_beam(; angles=range(0, pi, 91)[1:90], nu=64, nv=1, du=1.0)
counts = fill(1.01f4, 64, 1, 90)
data = CTScan(counts, geometry; kind=Intensities(), darkfield=fill(100.0f0, 64, 1), flatfield=fill(1.01f4, 64, 1));

# ## Subtracting the offset with `dark`
#
# - [`DarkField`](@ref)`()`, the default, uses the dark field of the data, or no offset if the data
#   have none.
# - [`ConstantDarkField`](@ref)`(; value)` uses the same known offset for every cell.
# - [`NoDarkField`](@ref)`()` uses no offset, for detectors that already subtract it.

x = reconstruct("fbp", data; recoSize=(48, 48), dark=ConstantDarkField(; value=100));

# ## Normalizing with `flat`
#
# - [`FlatField`](@ref)`(; scale=1.0)`, the default, uses the flat field of the data. If the flat
#   field was measured with a different tube current or exposure time than the scan of the object,
#   `scale` is their ratio, for example the current-time product (mAs) of the scan over that of the
#   air scan.
# - [`ConstantFlatField`](@ref)`(; value)` uses the same intensity for every cell, for data without
#   a flat field such as simulated counts. `value` is the intensity as measured, before the offset
#   is subtracted.

x = reconstruct("fbp", data; recoSize=(48, 48), flat=FlatField(; scale=0.5));

# ## Correcting tube drift with `drift`
#
# - [`NoDriftCorrection`](@ref)`()`, the default, corrects nothing.
# - [`ReferenceCells`](@ref)`(; columns, rows=nothing)` uses cells that the object never shadows,
#   such as columns at the edges of the detector. Each view is divided by the mean transmitted
#   fraction of these cells, which would be 1 without drift.

x = reconstruct("fbp", data; recoSize=(48, 48), drift=ReferenceCells(; columns=[1:4; 61:64]));

# ## Limiting empty cells with `floor`
#
# A cell behind very dense material may count no photons, and its signal can even be smaller than
# the offset. Its transmitted fraction `(I - D) / (F - D)` is then 0 or negative, and its logarithm
# is undefined. Fractions below `floor` are therefore set to `floor`. The default `1e-6` corresponds
# to a line integral of about 13.8:

x = reconstruct("fbp", data; recoSize=(48, 48), floor=1e-4);

# ## Inspecting the line integrals
#
# Data that are already [`LineIntegrals`](@ref) are not changed by the preprocessing. To inspect the
# line integrals that a reconstruction uses, apply the preprocessing step separately. It returns
# data of line integrals:

lines = LineIntegralParameters()(AnalyticReconstruction, data)
extrema(projections(lines))

# ## Writing your own correction
#
# Each part has an abstract type, and a new subtype can be used in every plan. The abstract types
# are [`AbstractDarkFieldParameters`](@ref), [`AbstractFlatFieldParameters`](@ref) and
# [`AbstractDriftParameters`](@ref). [Add Parameters of Your Own](@ref) shows an example.
