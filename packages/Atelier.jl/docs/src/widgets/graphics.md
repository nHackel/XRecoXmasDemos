# Plots and graphics

![Makie figures and light-weight graphics](../assets/screens/gallery-plots.jpg)

Makie figures go into the page with `figbox`, which makes them follow the size of their
container. Build them with the theme of the page so that they match:

```julia
fig = with_theme(makie_theme(ctx.theme[])) do
    f = Figure(); lines(f[1, 1], 0:0.1:10, sin); f
end
panel("Signal", body(figbox(fig; height = "320px")))
```

Every figure costs a WebGL context, and browsers allow only a few per page. Thumbnails, sparklines
and previews are therefore better drawn as images: `sparkline_uri` gives an SVG line chart,
`bmp_datauri` a bitmap of a matrix with a colormap.

```@docs
figbox
makie_theme
viewer_theme
sparkline_uri
bmp_datauri
svg_datauri
icon
```
