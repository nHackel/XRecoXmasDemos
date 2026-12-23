# Image figures and measures shared by the documentation pages (included with #hide).

using CairoMakie, LinearAlgebra
using ImageQualityIndexes: assess_ssim
using CTReco.Tomograms: axiscoords

# relative error of a reconstruction (a Tomogram or an array) against the true image
relerr(x, x_true) = round(norm(parent(x) .- x_true) / norm(x_true); sigdigits=2)

# the structural similarity of two slices in the gray scale `colorrange`: values beyond it are cut off
function ssim(s, s_true, (lo, hi))
  gray(a) = clamp.((Float64.(a) .- lo) ./ (hi - lo), 0, 1)
  assess_ssim(gray(s), gray(s_true))
end

# the root mean square error over the voxels whose neighborhood of 5 × 5 × 5 voxels has values
# between 0.9 and 1.1 in the true image: the inside of the head, away from the skull
function interior_error(x, x_true)
  soft = 0.9 .< x_true .< 1.1
  offsets = CartesianIndices((-2:2, -2:2, -2:2))
  inside(I) = all(checkbounds(Bool, soft, I + o) && soft[I + o] for o in offsets)
  voxels = filter(inside, CartesianIndices(x_true))
  round(sqrt(sum(abs2, parent(x)[voxels] .- x_true[voxels]) / length(voxels)); sigdigits=2)
end

# the title of an image with its relative error and the mean SSIM of the slices shown
function scored(title, x, truth, slices, colorrange)
  (truth === nothing || x === truth) && return title
  s = sum(ssim(f(parent(x)), f(truth), colorrange) for f in slices) / length(slices)
  "$title\nerror $(relerr(x, truth)), SSIM $(round(s; digits=2))"
end

image_axis(pos; title="", ylabel="") =
  Axis(pos; aspect=DataAspect(), title, ylabel, xticksvisible=false, yticksvisible=false, xticklabelsvisible=false,
       yticklabelsvisible=false)

# 2D images side by side in one gray scale with its colorbar; `images` are (title, image) pairs. With
# `truth`, the titles of the other images show their relative error and SSIM.
function images_figure(images; colorrange, truth=nothing, rows=1, size_per=260, label="value")
  cols = cld(length(images), rows)
  fig = Figure(size=(size_per * cols + 80, (size_per + 40) * rows))
  for (i, (title, x)) in enumerate(images)
    ax = image_axis(fig[fld1(i, cols), mod1(i, cols)]; title=scored(title, x, truth, (identity,), colorrange))
    heatmap!(ax, parent(x); colormap=:grays, colorrange)
  end
  Colorbar(fig[1:rows, cols+1]; colormap=:grays, limits=colorrange, label)
  fig
end

# axial slice `z` (top row) and sagittal slice `x` (bottom row, `z` up) of 3D images, with a colorbar;
# `truth` as in images_figure
function slices_figure(images; z, x, colorrange, truth=nothing, size_per=260, colormap=:grays, label="value")
  slices = (a -> a[:, :, z], a -> a[x, :, :])
  fig = Figure(size=(size_per * length(images) + 80, 2 * size_per + 40))
  for (i, (title, img)) in enumerate(images), (j, slice) in enumerate(slices)
    ax = image_axis(fig[j, i]; title=j == 1 ? scored(title, img, truth, slices, colorrange) : "",
                    ylabel=i > 1 ? "" : j == 1 ? "axial" : "sagittal")
    heatmap!(ax, slice(parent(img)); colormap, colorrange)
  end
  Colorbar(fig[1:2, length(images)+1]; colormap, limits=colorrange, label)
  fig
end

# 2D Tomograms on different grids at their positions, in mm, in one gray scale with its colorbar;
# `images` are (title, Tomogram) pairs
function grids_figure(images; colorrange, limits, rows=1, size_per=270, label="value")
  cols = cld(length(images), rows)
  fig = Figure(size=(size_per * cols + 80, (size_per + 40) * rows))
  for (i, (title, x)) in enumerate(images)
    ax = Axis(fig[fld1(i, cols), mod1(i, cols)]; aspect=DataAspect(), title, limits, xlabel="x (mm)",
              ylabel=mod1(i, cols) == 1 ? "y (mm)" : "")
    heatmap!(ax, axiscoords(geometry(x), 1), axiscoords(geometry(x), 2), parent(x); colormap=:grays, colorrange)
  end
  Colorbar(fig[1:rows, cols+1]; colormap=:grays, limits=colorrange, label)
  fig
end
