# Layout and containers

![Tabs, dialog, notifications and tooltips](../assets/screens/gallery-containers.jpg)

```julia
column(
    row(button("A", a), button("B", b); gap = 8),
    grid(panel("One", body(…)), panel("Two", body(…)); minwidth = 300),
    tabs(["Overview" => DOM.p("…"), "Log" => log_view]),
    accordion(["Summary" => kv([("Grid", "21³")]), "Notes" => notes]),
    splitter(left, right; initial = 0.3))
```

A dialog is shown while its Observable is true; notifications go through a `Toasts` queue:

```julia
open = Observable(false); t = Toasts()
button("Start …", open)
modal(open, "Start measurement", DOM.p("This takes 8 minutes.");
      actions = button("Start", start; class = "at-btn primary"))
on(_ -> toast!(t, "Measurement started"; kind = "ok"), start)
toast_area(t)
```

![A dialog](../assets/screens/containers-modal.jpg)

```@docs
row
column
grid
panel
body
field
kv
chip
tabs
accordion
splitter
modal
hovertip
Toasts
toast!
toast_area
```

## Workspace and docking

Atelier passes on the layout components of [BonitoWidgets.jl](https://github.com/SimonDanisch/BonitoWidgets.jl)
and colors them with the active theme, dark mode included. A `Workspace` holds panels that the
user rearranges: drag a tab to the edge of another group to split it, onto a tab strip to move
it there, or out of the area to float it. Panels are moved, never rebuilt, so plots keep zoom
and camera.

```julia
k = get!(() -> Observable(3), ctx.store, :k)
arrangement = get!(() -> Observable(workspacelayout(
        hsplit(tabgroup("controls"), vsplit(tabgroup("signal", "spectrum"), tabgroup("field"));
               fractions = [0.28, 0.72]))), ctx.store, :arrangement)
ws = Workspace([Panel("controls", body(field("k", slider(session, k, 1:1:9))); label = "Controls"),
                Panel("signal", figbox(sig; height = "100%", minheight = "0"); label = "Signal"),
                Panel("spectrum", figbox(spec; height = "100%", minheight = "0"); label = "Spectrum"),
                Panel("field", figbox(img; height = "100%", minheight = "0"); label = "Field")];
               layout = arrangement)
DOM.div(ws; style = "height: calc(100vh - var(--chrome-h) - 62px)")
```

`arrangement` follows every drag; kept in `ctx.store`, it survives the rebuild after a theme
change, and saved to disk it restores the user's arrangement on the next start. The gallery
page *Workspace* shows the example. `SplitContainer`, `FloatingWindow` and `InfiniteList` come
from the same package; their reference is in the
[BonitoWidgets documentation](https://widgets.bonito.sh/dev).
