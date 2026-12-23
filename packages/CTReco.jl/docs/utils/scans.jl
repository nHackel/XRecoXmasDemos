# Drawings of scans shared by the documentation pages (included with #hide): the scan from above, in
# 3D, the directions of its rays and the rays of a detector cell.

using CairoMakie
using LinearAlgebra: normalize
using CTReco.Tomograms: axiscoords, spacing

# the outer faces of the voxels along dimension d
function image_extent(image, d)
  lo, hi = extrema(axiscoords(image, d))
  h = spacing(image)[d] / 2
  lo - h, hi + h
end

function image_square!(ax, image)
  (x0, x1), (y0, y1) = image_extent(image, 1), image_extent(image, 2)
  poly!(ax, Rect2f(x0, y0, x1 - x0, y1 - y0); color=(:gray, 0.3), strokecolor=:gray40, strokewidth=1)
end

# fan beams from above: the image (gray square), the source of every view (gray dots), and for the
# first view the source, some rays (orange) and the detector (blue); `scans` are (title, geometry)
function topview_figure(scans, image; limits, size_per=300)
  fig = Figure(size=(size_per * length(scans), size_per + 40))
  for (j, (title, g)) in enumerate(scans)
    ax = Axis(fig[1, j]; aspect=DataAspect(), title, limits, xlabel="x (mm)", ylabel=j == 1 ? "y (mm)" : "")
    image_square!(ax, image)
    scatter!(ax, g.source[1, :], g.source[2, :]; color=:gray60, markersize=4)
    cells = [ray(g, iu) for iu in 1:detectorsize(g)[1]]
    xy(p) = Point2f(p[1], p[2])
    linesegments!(ax, [xy(a) => xy(b) for (a, b) in cells[round.(Int, range(1, length(cells), 9))]]; color=(:orange, 0.6))
    lines!(ax, [xy(b) for (_, b) in cells]; color=:steelblue, linewidth=4)
    scatter!(ax, [xy(g.source[:, 1])]; color=:orange, markersize=12)
  end
  fig
end

# cone beams in 3D: the image (gray box), the path of the source (orange line), and for the view
# `view` the source, some rays and the detector (blue); `scans` are (title, geometry, view)
function cone_scans_figure(scans, image; size_per=430)
  fig = Figure(size=(size_per * length(scans), size_per))
  for (j, (title, g, view)) in enumerate(scans)
    ax = Axis3(fig[1, j]; title, aspect=:data, azimuth=1.2pi, elevation=0.12pi, xlabel="x (mm)", ylabel="y (mm)",
               zlabel="z (mm)", protrusions=(50, 20, 20, 20))
    ext = [image_extent(image, d) for d in 1:3]
    corners = [Point3f(a, b, c) for a in ext[1], b in ext[2], c in ext[3]]
    linesegments!(ax, [corners[i] => corners[j] for i in eachindex(corners), j in eachindex(corners)
                       if i < j && count(corners[i] .!= corners[j]) == 1]; color=:gray40)
    lines!(ax, Point3f.(eachcol(g.source)); color=(:orange, 0.6))
    source, center, u, v = (Point3f(a[:, view]) for a in (g.source, g.center, g.u, g.v))
    nu, nv = detectorsize(g)
    cell(iu, iv) = Point3f(center + (iu - (nu + 1) / 2) * u + (iv - (nv + 1) / 2) * v)
    linesegments!(ax, [source => cell(iu, iv) for iu in range(1, nu, 5) for iv in range(1, nv, 3)]; color=(:orange, 0.5))
    detector = [cell(0.5, 0.5), cell(nu + 0.5, 0.5), cell(nu + 0.5, nv + 0.5), cell(0.5, nv + 0.5)]
    mesh!(ax, detector, [1 2 3; 1 3 4]; color=(:steelblue, 0.35), transparency=true)
    lines!(ax, detector[[1, 2, 3, 4, 1]]; color=:steelblue)
    scatter!(ax, [source]; color=:orange, markersize=12)
  end
  fig
end

# the directions of the rays of all views of parallel beams, as lines through the center of the
# image; `scans` are (title, geometry)
function directions_figure(scans, image; reach, size_per=300)
  fig = Figure(size=(size_per * length(scans), size_per + 30))
  for (j, (title, g)) in enumerate(scans)
    ax = Axis(fig[1, j]; aspect=DataAspect(), title, limits=(-reach, reach, -reach, reach))
    hidedecorations!(ax)
    image_square!(ax, image)
    directions = [Point2f(normalize(g.direction[1:2, k])) for k in 1:nviews(g)]
    linesegments!(ax, [-reach * p => reach * p for p in directions]; color=:orange, linewidth=0.6)
  end
  fig
end

# the data of 2D scans, detector cell against view, each with its own color range; `sinograms` are
# (title, label of the colorbar, array)
function sinograms_figure(sinograms; size_per=420)
  fig = Figure(size=(size_per * length(sinograms), 320))
  for (j, (title, label, y)) in enumerate(sinograms)
    ax = Axis(fig[1, 2j-1]; title, xlabel="view", ylabel="cell (u)")
    hm = heatmap!(ax, permutedims(y[:, 1, :]); colormap=:grays)
    Colorbar(fig[1, 2j], hm; label)
  end
  fig
end

# from the signal to the line integrals of a 2D scan, one step per row: the data of all views (left,
# detector cell against view) and the view `view`, marked there, as a line of the same color (right).
# The dark field `D` and the flat field `F`, one value per cell, are strips above the signal, framed in
# the colors of their lines
function corrections_figure(; I, D, F, I0, fraction, integrals, view)
  colors = (; signal=RGBf(0.96, 0.51, 0.13), flat=RGBf(0.0, 0.36, 0.50), dark=RGBf(0.54, 0.74, 0.14),
            fraction=RGBf(0.41, 0.76, 0.80), integral=RGBf(0.70, 0.13, 0.16))
  ncells = size(I, 1)
  fig = Figure(size=(1000, 900))
  data_axis(pos; kwargs...) = Axis(pos; ylabel="view", limits=(0.5, ncells + 0.5, 0.5, size(I, 3) + 0.5), kwargs...)
  axes = Axis[]
  function line_axis(pos; kwargs...)
    push!(axes, Axis(pos; limits=(0.5, ncells + 0.5, nothing, nothing), kwargs...))
    last(axes)
  end
  function data!(ax, y, color; kwargs...)
    hm = heatmap!(ax, y[:, 1, :]; colormap=:grays, kwargs...)
    hlines!(ax, [view]; color, linewidth=3)
    hm
  end

  colorrange = (0, maximum(F))
  signal = fig[1, 1] = GridLayout()
  for (i, name, field, color) in ((1, "F", F, colors.flat), (2, "D", D, colors.dark))
    ax = Axis(signal[i, 1]; title=i == 1 ? "signal, with the flat field F and the dark field D" : "", ylabel=name,
              ylabelrotation=0, ylabelcolor=color, spinewidth=2, leftspinecolor=color, rightspinecolor=color,
              topspinecolor=color, bottomspinecolor=color, limits=(0.5, ncells + 0.5, 0.5, 1.5))
    hidexdecorations!(ax)
    hideydecorations!(ax; label=false)
    heatmap!(ax, 1:ncells, [1], field[:, 1:1]; colormap=:grays, colorrange)
    rowsize!(signal, i, Fixed(16))
  end
  hm = data!(data_axis(signal[3, 1]), I, colors.signal; colorrange)
  rowgap!(signal, 8)
  Colorbar(fig[1, 2], hm)
  ax = line_axis(fig[1, 3]; title="signal of the marked view", ylabel="signal")
  lines!(ax, F[:, 1]; color=colors.flat, label="flat field F")
  lines!(ax, I[:, 1, view]; color=colors.signal, label="signal I")
  lines!(ax, D[:, 1]; color=colors.dark, label="dark field D")
  ylims!(ax, 0, nothing)
  Legend(fig[1, 4], ax; halign=:left)

  hm = data!(data_axis(fig[2, 1]; title="transmitted fraction"), fraction, colors.fraction; colorrange=(0, 1))
  Colorbar(fig[2, 2], hm)
  ax = line_axis(fig[2, 3]; title="fraction of the marked view", ylabel="fraction")
  lines!(ax, fraction[:, 1, view]; color=colors.fraction, label="(I - D) / (F - D)")
  ylims!(ax, 0, 1.1)
  Legend(fig[2, 4], ax; halign=:left)

  hm = data!(data_axis(fig[3, 1]; title="line integrals", xlabel="detector cell"), -log.(fraction), colors.integral)
  Colorbar(fig[3, 2], hm)
  ax = line_axis(fig[3, 3]; title="line integrals of the marked view", xlabel="detector cell", ylabel="line integral")
  lines!(ax, -log.(I[:, 1, view] ./ I0); color=:gray60, label="uncorrected,\n-log(I / I0)")
  lines!(ax, -log.(fraction[:, 1, view]); color=colors.integral, label="corrected")
  lines!(ax, integrals[:, 1, view]; color=:black, linestyle=:dash, label="true")
  Legend(fig[3, 4], ax; halign=:left)
  # one label per row for the colorbar and the curves, between them
  yspace = maximum(Makie.tight_yticklabel_spacing!, axes)
  foreach(ax -> ax.yticklabelspace = yspace, axes)
  colsize!(fig.layout, 3, Relative(0.4))
  fig
end

# the rays of three detector cells of width `du` through pixels of width `dx`, for each number of rays
# per cell in `counts`
function cell_rays_figure(counts; du, dx, size_per=330)
  fig = Figure(size=(size_per * length(counts), size_per))
  half, height = 1.5du, 2.5du
  for (j, n) in enumerate(counts)
    ax = Axis(fig[1, j]; aspect=DataAspect(), title=n == 1 ? "one ray per cell" : "$n rays per cell",
              limits=(-half - dx, half + dx, -2dx, height + dx), xlabel="u (mm)")
    hideydecorations!(ax)
    hidexdecorations!(ax; label=false, ticks=false, ticklabels=false)
    for a in -half:dx:half
      lines!(ax, [a, a], [dx, height]; color=:gray70, linewidth=0.8)
    end
    for b in dx:dx:height
      lines!(ax, [-half, half], [b, b]; color=:gray70, linewidth=0.8)
    end
    for c in (-du, 0, du)
      for s in 1:n
        a = c + ((s - 0.5) / n - 0.5) * du
        lines!(ax, [a, a], [-0.5dx, height + dx]; color=:orange, linewidth=2)
      end
      lines!(ax, [c - 0.47du, c + 0.47du], [-dx, -dx]; color=:steelblue, linewidth=6)
    end
  end
  fig
end

# the field of view of fan beams from above: the region the scan measures (green circle), the box of
# the image around it (gray), and for the first view the source, the fan (orange) and the detector
# (blue); `scans` are (title, geometry)
function fov_figure(scans; limits, size_per=330)
  fig = Figure(size=(size_per * length(scans), size_per + 40))
  for (j, (title, g)) in enumerate(scans)
    ax = Axis(fig[1, j]; aspect=DataAspect(), title, limits, xlabel="x (mm)", ylabel=j == 1 ? "y (mm)" : "")
    (w, h), (x, y) = fov(g), fov_center(g)
    poly!(ax, Rect2f(x - w / 2, y - h / 2, w, h); color=(:gray, 0.2), strokecolor=:gray40, strokewidth=1)
    xy(p) = Point2f(p[1], p[2])
    rays = [ray(g, iu) for iu in 1:detectorsize(g)[1]]
    source = xy(first(rays)[1])
    fan = [source, xy(first(rays)[2]), xy(last(rays)[2])]
    poly!(ax, fan; color=(:orange, 0.25), strokecolor=:orange, strokewidth=1)
    lines!(ax, [xy(b) for (_, b) in rays]; color=:steelblue, linewidth=4)
    lines!(ax, [Point2f(x + w / 2 * cos(a), y + h / 2 * sin(a)) for a in range(0, 2pi, 100)]; color=:seagreen, linewidth=2)
    scatter!(ax, [source]; color=:orange, markersize=12)
  end
  fig
end
