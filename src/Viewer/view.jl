"""
    ViewerState(; position = (0, 0, 0), frame = 1)

What a viewer shows: the position of the crosshair, the frame, and whether the frames are playing. Viewers with the same state
are linked.
"""
struct ViewerState
  position::Observable{NTuple{3, Float64}}
  frame::Observable{Int}
  playing::Observable{Bool}
end
ViewerState(; position = (0, 0, 0), frame = 1) =
  ViewerState(Observable(Float64.(position)), Observable(frame), Observable(false))

const AXISNAMES = ("x", "y", "z")
# The three slices: their normal, and the horizontal and vertical axis
const PLANES = ((normal = 2, h = 1, v = 3, title = "Front"), (normal = 1, h = 2, v = 3, title = "Side"),
                (normal = 3, h = 1, v = 2, title = "Top"))

# The values of the first and the last color
function shownrange((low, high), threshold, brightest)
  first = low + threshold * (high - low)
  return (first, max(low + brightest * (high - low), first + 1e-6 * (high - low)))
end

function drawlayer!(ax, l::Layer, state::ViewerState, plane; kwargs...)
  scene = ax.scene
  image = lift((v, p, f) -> slice(v, plane.normal, p[plane.normal], f), scene, l.volume, state.position, state.frame)
  edges(d) = lift(v -> bounds(v, d), scene, l.volume)
  # Without a threshold, low values have the first color
  lowclip = Observable{Any}(Makie.automatic)
  on(t -> lowclip[] = t > 0 ? RGBAf(0, 0, 0, 0) : Makie.automatic, scene, l.threshold; update = true)
  return image!(ax, edges(plane.h), edges(plane.v), image; l.colormap, alpha = l.opacity,
                colorrange = lift(shownrange, scene, l.range, l.threshold, l.brightest), visible = l.visible,
                nan_color = :transparent, interpolate = false, lowclip, kwargs...)
end

function sliceaxis!(position, layers, state::ViewerState, plane, limits, unit)
  title = map(p -> "$(plane.title), $(AXISNAMES[plane.normal]) = $(round(p[plane.normal]; digits = 1)) $unit", state.position)
  ax = Axis(position; aspect = DataAspect(), title, xlabel = "$(AXISNAMES[plane.h]) ($unit)",
            ylabel = "$(AXISNAMES[plane.v]) ($unit)", limits = (limits[plane.h], limits[plane.v]))
  foreach(name -> deregister_interaction!(ax, name), (:rectanglezoom, :scrollzoom, :dragpan, :limitreset))
  foreach(l -> drawlayer!(ax, l, state, plane), layers)
  crosshair = (; color = (:white, 0.45), linewidth = 1)
  vlines!(ax, map(p -> p[plane.h], state.position); crosshair...)
  hlines!(ax, map(p -> p[plane.v], state.position); crosshair...)

  # Click or drag moves the crosshair, the wheel moves the slice
  events_ = events(ax)
  dragging = Ref(false)
  function moveto()
    h, v = mouseposition(ax)
    p = Base.setindex(state.position[], clamp(Float64(h), limits[plane.h]...), plane.h)
    state.position[] = Base.setindex(p, clamp(Float64(v), limits[plane.v]...), plane.v)
  end
  on(events_.mousebutton) do event
    event.button == Mouse.left || return
    dragging[] = event.action == Mouse.press && is_mouseinside(ax)
    dragging[] && moveto()
  end
  on(_ -> dragging[] && moveto(), events_.mouseposition)
  on(events_.scroll) do (_, dy)
    is_mouseinside(ax) || return
    n = plane.normal
    step = first(layers).volume[].spacing[n] * sign(dy)
    state.position[] = Base.setindex(state.position[], clamp(state.position[][n] + step, limits[n]...), n)
  end
  return ax
end

"""
    tomogramviewer(session, ctx, layers; state = ViewerState(), unit = "mm", interval = 0.15, views, toolbar = [], height)

The `layers` in three linked slices, the later ones on top. A click or drag moves the crosshair, the mouse wheel the
slice. The fourth cell shows one of the `views`, pairs of a name and an [`AbstractView`](@ref): the volume, surfaces, the
slices in 3D or profiles through the crosshair. A line above has the choice of this plot, a menu per layer with its settings
and its value at the crosshair, and the elements of `toolbar`. Images with several frames have a slider and a play
button; `interval` is the time between frames in seconds.
"""
function tomogramviewer(session, ctx, layers::Vector{Layer}; state = ViewerState(), unit = "mm", interval = 0.15,
                        views = defaultviews(), toolbar = [], height = VIEWERHEIGHT)
  isempty(layers) && throw(ArgumentError("a viewer needs at least one layer"))
  limits = viewlimits(layers)
  fig = with_theme(viewer_theme(ctx.theme[])) do
    fig = Figure(; figure_padding = 12)
    front, side, top = PLANES
    sliceaxis!(fig[1, 1], layers, state, front, limits, unit)
    sliceaxis!(fig[1, 2], layers, state, side, limits, unit)
    sliceaxis!(fig[2, 1], layers, state, top, limits, unit)
    colsize!(fig.layout, 1, Relative(0.5))
    rowsize!(fig.layout, 1, Relative(0.55))
    colgap!(fig.layout, 12)
    rowgap!(fig.layout, 8)
    fig
  end
  choice = Observable(first(first(views)))
  switching = ReentrantLock()
  # One after the other, a choice that is no longer the current one is skipped
  showview(name) = lock(switching) do
    name == choice[] || return
    foreach(delete!, contents(fig[2, 2]))
    with_theme(viewer_theme(ctx.theme[])) do
      drawview!(fig[2, 2], last(views[findfirst(v -> first(v) == name, views)]), layers, state, limits, unit)
    end
  end
  showview(choice[])
  on(detached(showview), choice)

  bar = DOM.div(DOM.div(select(session, choice, [name => name for (name, _) in views]); style = "width: 130px"),
                (layermenu(session, l, state) for l in layers)..., toolbar...,
                DOM.span(map(p -> join(round.(p; digits = 1), ", ") * " $unit", state.position); class = "at-muted",
                         style = "margin-left: auto", title = "Position of the crosshair");
                style = "display: flex; flex-wrap: wrap; gap: 10px; align-items: center")
  return column(bar, DOM.div(figbox(fig; height); class = "at-viewport"), player(session, ctx, layers, state, interval); gap = 10)
end

# What is left of the window below the header, the line above and the player below the figure
const VIEWERHEIGHT = "calc(100vh - var(--chrome-h) - 128px)"

viewlimits(layers) =
  ntuple(d -> (minimum(l -> bounds(l.volume[], d)[1], layers), maximum(l -> bounds(l.volume[], d)[2], layers)), 3)

# The play button and the slider of the frames, for images with several frames
function player(session, ctx, layers, state::ViewerState, interval)
  frames = Observable(1; ignore_equal_values = true)
  countframes(_...) = frames[] = maximum(l -> numframes(l.volume[]), layers)
  foreach(l -> on(countframes, l.volume), layers)
  countframes()
  live_loop(session, ctx, interval) do
    state.playing[] && frames[] > 1 && (state.frame[] = mod1(state.frame[] + 1, frames[]))
  end
  toggle = Observable(false)
  on(_ -> state.playing[] = !state.playing[], toggle)
  return map(frames) do n
    n > 1 || return DOM.span()
    row(button(map(p -> p ? "Pause" : "Play", state.playing), toggle; class = "at-btn primary", ic = :play),
        DOM.div(slider(session, state.frame, 1:n); style = "flex: 1"),
        DOM.span(map(f -> "Frame $f of $n", state.frame); class = "at-muted"))
  end
end

# A slider in percent for a fraction
function percentslider(session, label, fraction::Observable{Float64}; range = 0:100)
  percent = Observable(round(Int, 100 * fraction[]))
  on(p -> fraction[] = p / 100, percent)
  return field(label, slider(session, percent, range); value = map(p -> "$p %", percent))
end

# The name of a layer and its value at the crosshair; a click opens its settings
function layermenu(session, l::Layer, state::ViewerState)
  value = map(l.volume, state.position, state.frame) do v, p, f
    x = valueat(v, p, f)
    isnothing(x) ? "" : string(round(x; sigdigits = 2))
  end
  names = first.(COLORMAPS)
  current = findfirst(c -> last(c) == l.colormap[], COLORMAPS)
  colormap = Observable(isnothing(current) ? "Own" : names[current])
  on(name -> name in names && (l.colormap[] = last(COLORMAPS[findfirst(==(name), names)])), colormap)
  options = isnothing(current) ? ["Own"; names] : names
  settings = column(switch(l.visible, "Show"), field("Colors", select(session, colormap, options .=> options)),
                    percentslider(session, "Opacity", l.opacity),
                    percentslider(session, "Brightest value", l.brightest; range = 5:100),
                    percentslider(session, "Hide below", l.threshold; range = 0:90))
  # Menus with the same name close each other
  return DOM.details(DOM.summary(l.name, " ", DOM.span(value; class = "at-muted"); class = "at-btn", style = "min-width: 110px"),
                     DOM.div(panel(l.name, body(settings));
                             style = "position: absolute; z-index: 30; width: 250px; margin-top: 4px; box-shadow: 0 8px 24px rgb(0 0 0 / 0.25)");
                     name = "viewer-layer", style = "position: relative")
end
