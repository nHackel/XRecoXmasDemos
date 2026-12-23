# Getting started

## Installation

Atelier is not registered yet. Add it from GitHub:

```julia
pkg> add https://github.com/tknopp/Atelier.jl
```

## A first app

An app is a list of pages. A page is a function that receives the browser `session` and a
context `ctx` and returns what to show:

```julia
using Atelier, WGLMakie

function scan(session, ctx)
    k = Observable(3)                                   # state lives in Observables
    fig = with_theme(makie_theme(ctx.theme[])) do       # plots follow the theme
        f = Figure()
        lines(f[1, 1], map(k -> sin.(k .* (0:0.01:2π)), k))
        f
    end
    return panel("Scan", body(
        field("Frequency k", slider(session, k, 1:1:8); value = k),
        figbox(fig; height = "400px")))
end

app = AtelierApp([AtelierPage("scan", "Acquisition", "Scan", "A first page.", :measure, scan)];
                 title = "My Lab", themes = [theme_neutral(), theme_uzl(), theme_tuhh()])

run_window(app)                  # native window
# wait(serve(app; port = 8080))  # or a server for the browser
```

Moving the slider changes `k`; the `map` recomputes the curve and the figure redraws. There is no
callback to write for that: the Observable *is* the connection between widget and plot.

## The gallery

The widget gallery shows every widget in a running app and is the quickest way to see what is
there:

```sh
julia --project=examples examples/gallery.jl            # native window
julia --project=examples examples/gallery.jl --browser  # http://127.0.0.1:8080
```

![Inputs page of the gallery](assets/screens/gallery-inputs.jpg)

## Where to go next

- [Apps and pages](concepts/apps.md): how an Atelier app is put together
- [Observables and widgets](concepts/observables.md): the contract all widgets follow
- [Themes](concepts/themes.md): colors, fonts, logos, dark mode
- [Window or browser](concepts/window-vs-browser.md): files, shortcuts and menus in both
