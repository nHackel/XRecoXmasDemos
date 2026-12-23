# # Image Grid and Coordinate Spaces
#
# A reconstructed image has a position. Its grid states where every voxel lies, and in which
# coordinates. This page explains where the grid comes from, what the defaults of its parameters
# mean, and what the space of an image says about it. [Choose the Image Grid](@ref) shows how to set
# the parameters.

using CTReco
include(joinpath(pkgdir(CTReco), "docs", "utils", "scans.jl")) #hide
nothing #hide

# ## Why the voxels are a choice
#
# The detector determines how many values are measured, and the geometry of the scan determines the
# line that belongs to each value. Neither of them contains voxels. The image is a description of
# the object that the user chooses: how many voxels, how large, and where. In some other modalities,
# the measurement itself fixes the voxels, for example a calibration scan on a grid in magnetic
# particle imaging.
#
# The choice is free but has consequences. Voxels that are much smaller than the detector can
# resolve add no detail. An image that is smaller than the object leads to errors in iterative
# reconstructions.
#
# ## Which region a scan measures
#
# By default, the image covers the region that the scan measures, `fov(geometry)` around
# `fov_center(geometry)`. CTOperators.jl computes it from the positions of the source and the
# detector. The source turns around the object, so the region is a cylinder about the rotation axis.
# Its radius is the distance from the axis to the outermost ray. The figure shows two fan beams from
# above, with one view (orange), the measured region (green) and the image around it (gray):

angles = range(0, 2pi, 37)[1:36]
centered = circular_cone_beam(; angles, dso=200, dsd=400, nu=100, nv=1, du=2.0)
shifted = circular_cone_beam(; angles, dso=200, dsd=400, nu=100, nv=1, du=2.0, offset_u=40)
fig = fov_figure([("centered detector", centered), ("shifted detector", shifted)]; limits=(-220, 220, -220, 220)) #hide
save("spaces_fov.png", fig) #hide
nothing #hide
# ![The measured region of a centered and of a shifted detector](spaces_fov.png)

# With a centered detector, every view sees the whole circle. Some scanners shift the detector to one
# side. One view then sees only a little more than half of the object, and the other side is seen
# from the opposite direction. The region is wider, but only a full turn measures all of it.
#
# Along the axis, the region is as high as the detector scaled to the rotation axis, that is,
# `nv * dv * dso / dsd`. The rays of a cone beam diverge, so near the top and the bottom of the image
# a part of the voxels is not seen in every view.
#
# The default covers what is measured, not the object. If the object is much smaller than this
# region, `fov` or `spacing` makes better use of the voxels.
#
# ## What a space is
#
# The numbers `(10, 0, 5)` describe a position only together with the coordinate system they belong
# to. Tomograms.jl calls this system a space and stores it in the grid of every image. Two examples
# are `LPS()` and `RAS()`, the patient coordinates of the file formats DICOM and NIfTI. Functions
# that combine images check their spaces. Images in different spaces cannot be subtracted by
# accident, even if their arrays have the same size.
#
# ## What `CTScanner` says
#
# The source, the detector and the image of a reconstruction always share one coordinate system, the
# one in which the geometry of the scan is given. CTReco calls it [`CTScanner`](@ref). A small volume
# shows it:

scan = circular_cone_beam(; angles, dso=200, dsd=400, nu=24, nv=24, du=4.0)
data = CTScan(ones(Float32, datasize(scan)), scan)
x = reconstruct("fdk", data; recoSize=(16, 16, 16))
space(x)

# The name makes no further claim. The origin and the axes are those of the geometry. For the scans
# of `circular_cone_beam`, the origin is on the rotation axis and `z` runs along it. Nothing is known
# about the position of the patient or the table.
#
# The space has two limits:
#
# - Two different scanners both have the space `CTScanner()`, although their coordinates are not
#   related. Data that has to tell them apart can define its own space
#   ([Implement the Data Interface](@ref)).
# - The space does not say that the object kept its position between two scans.
#
# ## Setting the space does not move the image
#
# If the positions of the source and the detector are already given in patient coordinates, the
# image is in patient coordinates too. This can be stated with the parameter `space`. It changes the
# name of the coordinates and not a single value:

x_named = reconstruct("fdk", data; recoSize=(16, 16, 16), space=LPS())
space(x_named), parent(x_named) == parent(x)

# Setting `space=LPS()` for a geometry in scanner coordinates is therefore a mistake. The image would
# claim an orientation that it does not have.
#
# ## From the scanner to the patient
#
# The relation between two spaces is a transform. For patient coordinates, it depends on how the
# patient lies on the table and where the table is. In this example, `y` of the scanner points up and
# `z` toward the head of a patient who lies on their back. LPS counts `x` toward the left of the
# patient and `y` toward the back, so both change their sign. The origin of the patient coordinates is
# assumed to be 250 mm from the origin of the scanner along `z`:

to_patient = AffineTransform([-1 0 0; 0 -1 0; 0 0 1], [0, 0, -250]; source=CTScanner(), target=LPS())
grid = transform_geometry(geometry(x), to_patient)
x_patient = Tomogram(parent(x), grid)
space(x_patient), round.(fov_center(grid); digits=6)

# The voxels keep their values, and the grid now describes their positions in the patient. The two
# images no longer combine, because their spaces differ:

try #hide
  x_patient .- x
catch err #hide
  showerror(stdout, err) #hide
end #hide

# `resample` of Tomograms.jl interpolates an image on the grid of another one and takes such a
# transform if the spaces differ.
#
# ## Where the space of an image comes from
#
# 1. The parameter `space` of the reconstruction, if it is set.
# 2. Otherwise the space of the data, `space(data)`. A data type that reads patient coordinates from
#    a file defines this function for itself.
# 3. [`CTScanner`](@ref)`()`, if the data type defines nothing, as for [`CTScan`](@ref).
