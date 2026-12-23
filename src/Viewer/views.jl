# The plots for the fourth cell of a viewer, next to the three slices

"""
    AbstractView

Supertype of the plots for the free cell of a viewer. A subtype implements

    drawview!(position, view, layers, state, limits, unit)

which draws into the `position` of a Makie figure. `limits` are the extents of the viewer along x, y and z. Observables of the
layers and of the state are to be connected with `lift(f, scene, observables...)` for the scene of the new axis, so that they are
disconnected when the user chooses another plot.
"""
abstract type AbstractView end

"""
    drawview!(position, view::AbstractView, layers, state::ViewerState, limits, unit)

Draw `view` into `position` of a figure, see [`AbstractView`](@ref).
"""
function drawview! end

"""
    VolumeView()

The layers as volumes: along each line of sight, the largest value of a layer is shown. Dragging rotates the volume.
"""
struct VolumeView <: AbstractView end

"""
    SurfaceView()

The surfaces of the layers, where they reach the threshold of the layer or at least a fifth of their range. The color shows
the value below the surface.
"""
struct SurfaceView <: AbstractView end

"""
    SlicesView()

The three slices at their place in 3D
"""
struct SlicesView <: AbstractView end

"""
    ProfileView(d)

The values of the layers along axis `d` through the crosshair, relative to the brightest value of each layer
"""
struct ProfileView <: AbstractView
  d::Int
end

"""
    TimeView()

The values of the layers at the crosshair over the frames, relative to the brightest value of each layer
"""
struct TimeView <: AbstractView end

defaultviews() = Pair{String, AbstractView}["Volume" => VolumeView(), "Surfaces" => SurfaceView(),
                                            "Slices in 3D" => SlicesView(),
                                            "Profile x" => ProfileView(1), "Profile y" => ProfileView(2),
                                            "Profile z" => ProfileView(3), "Time" => TimeView()]

# A box on a black background. Dragging rotates it, the mouse wheel zooms.
function scene3d(position, limits)
  ax = LScene(position; show_axis = false, scenekw = (; backgroundcolor = :black, clear = true, center = false))
  lower, upper = Vec3f(first.(limits)), Vec3f(last.(limits))
  wireframe!(ax, Rect3f(lower, upper - lower); color = :gray35, linewidth = 1)
  center = (lower + upper) / 2
  update_cam!(ax.scene, center + 0.95f0 * norm(upper - lower) * Vec3f(0.42, -0.86, 0.28), center, Vec3f(0, 0, 1))
  return ax
end

function drawview!(position, ::VolumeView, layers, state::ViewerState, limits, unit)
  ax = scene3d(position, limits)
  for l in layers
    # Small values are transparent, the upper two thirds of the range opaque
    colormap = lift(ax.scene, l.colormap, l.opacity) do colors, opacity
      colors = Makie.resample_cmap(Makie.to_colormap(colors), 64)
      [RGBAf(Makie.Colors.color(c), opacity * min(1, (k - 1) / 21)) for (k, c) in enumerate(colors)]
    end
    data = lift((v, f) -> v.data[:, :, :, frameindex(v, f)], ax.scene, l.volume, state.frame)
    edges(d) = lift(v -> bounds(v, d), ax.scene, l.volume)
    volume!(ax, edges(1), edges(2), edges(3), data; algorithm = :mip, colormap,
            colorrange = lift(shownrange, ax.scene, l.range, l.threshold, l.brightest), visible = l.visible, transparency = true)
  end
  return ax
end

# The surface of an image at the value `level`, and for each point of it the value two voxels below the surface
function surface(v::PlacedVolume, frame, level)
  data = view(v.data, :, :, :, frame)
  n = size(data)
  # A border of zeros closes surfaces at the edge of the image
  padded = zeros(Float32, n .+ 2)
  padded[2:(end - 1), 2:(end - 1), 2:(end - 1)] .= data
  axis(d) = range(v.origin[d] - v.spacing[d]; step = v.spacing[d], length = n[d] + 2)
  points, faces = isosurface(padded, MarchingCubes(; iso = level), axis(1), axis(2), axis(3))
  if isempty(faces)
    # A mesh must not be empty, so this is a ball that is too small to be seen
    ball = GeometryBasics.normal_mesh(GeometryBasics.Sphere(Point3f(v.origin), 1f-4))
    return ball, zeros(Float32, length(GeometryBasics.coordinates(ball)))
  end

  at(i) = padded[ntuple(d -> clamp(i[d], 1, n[d] + 2), 3)...]
  function linear(x)
    i = floor.(Int, x)
    w = x .- i
    return sum(prod(ntuple(d -> c[d] == 1 ? w[d] : 1 - w[d], 3)) * at(i .+ Tuple(c)) for c in Iterators.product(0:1, 0:1, 0:1))
  end
  normals, values = similar(points, Vec3f), similar(points, Float32)
  Threads.@threads for k in eachindex(points)
    x = ntuple(d -> (points[k][d] - v.origin[d]) / v.spacing[d] + 2, 3)
    unit(d) = ntuple(==(d), 3)
    # The gradient points into the object
    gradient = Vec3f(ntuple(d -> (linear(x .+ unit(d)) - linear(x .- unit(d))) / v.spacing[d], 3))
    inward = gradient / max(norm(gradient), 1f-12)
    normals[k] = -inward
    values[k] = linear(x .+ 2 .* minimum(v.spacing) .* Tuple(inward) ./ v.spacing)
  end
  return GeometryBasics.Mesh(Point3f.(points), [GLTriangleFace(f...) for f in faces]; normal = normals), values
end

function drawview!(position, ::SurfaceView, layers, state::ViewerState, limits, unit)
  ax = scene3d(position, limits)
  for l in layers
    frame = lift(frameindex, ax.scene, l.volume, state.frame; ignore_equal_values = true)
    function shown()
      low, high = l.range[]
      return surface(l.volume[], frameindex(l.volume[], frame[]), low + max(l.threshold[], 0.2) * (high - low))
    end
    shape, values = shown()
    drawing = mesh!(ax, shape; color = values, l.colormap, alpha = l.opacity, visible = l.visible,
                    colorrange = lift(shownrange, ax.scene, l.range, l.threshold, l.brightest))
    # The mesh and its colors have another length for every image, so they are set together
    onany(ax.scene, l.range, l.threshold, frame) do _...
      shape, values = shown()
      Makie.update!(drawing; arg1 = shape, color = values)
    end
    on(ax.scene, l.volume) do _
      shape, values = shown()
      Makie.update!(drawing; arg1 = shape, color = values)
    end
  end
  return ax
end

function drawview!(position, ::SlicesView, layers, state::ViewerState, limits, unit)
  ax = scene3d(position, limits)
  for (k, l) in enumerate(layers), plane in PLANES
    # The layers lie in the same planes, the later ones are drawn in front
    transformation = (Symbol(AXISNAMES[plane.h], AXISNAMES[plane.v]), 0.0)
    drawing = drawlayer!(ax, l, state, plane; depth_shift = -1f-3 * k, transformation)
    on(ax.scene, state.position; update = true) do p
      translate!(drawing, ntuple(d -> d == plane.normal ? p[d] : 0.0, 3)...)
    end
  end
  return ax
end

# The values of a layer along a line, relative to its brightest value
function linesview!(position, points, layers, state::ViewerState, limits, xlabel, marker)
  ax = Axis(position; xlabel, ylabel = "Relative value", limits = (limits, (-0.05, 1.05)))
  for l in layers
    line = lift(ax.scene, l.volume, state.position, state.frame, l.range, l.brightest) do v, p, f, (low, high), brightest
      Point2f[(x, y / (brightest * (high - low))) for (x, y) in points(v, p, f)]
    end
    scatterlines!(ax, line; l.color, label = l.name, visible = l.visible, markersize = 4)
  end
  vlines!(ax, marker(ax.scene); color = (:white, 0.45), linewidth = 1)
  # In the same cell, so that it is removed with the axis
  Legend(position, ax; tellwidth = false, tellheight = false, halign = :right, valign = :top, margin = (4, 4, 4, 4),
         labelsize = 11, backgroundcolor = (:black, 0.5), framevisible = false)
  return ax
end

function drawview!(position, view::ProfileView, layers, state::ViewerState, limits, unit)
  d = view.d
  function points(v, p, f)
    xs = v.origin[d] .+ (0:(size(v.data, d) - 1)) .* v.spacing[d]
    ys = [valueat(v, Base.setindex(p, x, d), f) for x in xs]
    return any(isnothing, ys) ? () : zip(xs, ys)
  end
  linesview!(position, points, layers, state, limits[d], "$(AXISNAMES[d]) ($unit)", scene -> lift(p -> p[d], scene, state.position))
end

function drawview!(position, ::TimeView, layers, state::ViewerState, limits, unit)
  frames() = maximum(l -> numframes(l.volume[]), layers)
  function points(v, p, f)
    ys = [valueat(v, p, frame) for frame in 1:frames()]
    return any(isnothing, ys) ? () : zip(eachindex(ys), ys)
  end
  ax = linesview!(position, points, layers, state, (0.5, frames() + 0.5), "Frame", scene -> state.frame)
  foreach(layers) do l
    on(ax.scene, l.volume; update = true) do _
      xlims!(ax, 0.5, frames() + 0.5)
      ax.xticks = 1:max(1, frames() ÷ 6):frames()
    end
  end
end

# Both scenes show the same side: a change of one camera is copied to the other
function linkcameras!(a::LScene, b::LScene)
  copying = Ref(false)
  for (from, to) in ((a, b), (b, a))
    source, target = from.scene.camera_controls, to.scene.camera_controls
    onany(from.scene, source.eyeposition, source.lookat, source.upvector) do eye, lookat, up
      copying[] && return
      copying[] = true
      update_cam!(to.scene, eye, lookat, up)
      copying[] = false
    end
  end
end

"""
    viewfigure(session, ctx, views; state = ViewerState(), unit = "mm", interval = 0.15, height)

The `views` next to each other instead of the three slices, with the player for images with several frames. `views` are pairs
of a [`VolumeView`](@ref), [`SurfaceView`](@ref) or [`SlicesView`](@ref) and its layers. They rotate together.
"""
function viewfigure(session, ctx, views; state = ViewerState(), unit = "mm", interval = 0.15, height = VIEWERHEIGHT)
  layers = reduce(vcat, map(last, views))
  fig = with_theme(viewer_theme(ctx.theme[])) do
    fig = Figure(; figure_padding = 0, backgroundcolor = :black)
    limits = viewlimits(layers)
    scenes = [drawview!(fig[1, k], view, layers, state, limits, unit) for (k, (view, layers)) in enumerate(views)]
    foreach(k -> linkcameras!(scenes[k], scenes[k + 1]), 1:(length(scenes) - 1))
    colgap!(fig.layout, 0)
    fig
  end
  return column(DOM.div(figbox(fig; height); class = "at-viewport"), player(session, ctx, layers, state, interval); gap = 10)
end
