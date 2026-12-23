# Themes

A theme is a set of **semantic color tokens** (`primary`, `accent`, `warn`, `danger`, `text`,
`surface`, `viewer_bg`, …), fonts and an optional logo. The same tokens become CSS variables for
the page and drive the Makie themes, so widgets and plots always match.

| Neutral | Universität zu Lübeck | TUHH |
|:---:|:---:|:---:|
| ![](../assets/screens/theme-neutral.jpg) | ![](../assets/screens/theme-uzl.jpg) | ![](../assets/screens/theme-tuhh.jpg) |

## Using themes

```julia
app = AtelierApp(pages; title = "My Lab",
                 themes = [theme_neutral(), with_logo(theme_uzl(), "uzl.png"), theme_tuhh()])
```

With more than one theme the header shows a switcher; the first one is active at start. Logos
are never part of the package: brand files belong to the application and are passed with
`with_logo` or `logo = …`.

## Dark mode

`dark(theme)` derives a dark variant from any theme. Apps show a light/dark toggle next to the
theme switcher; `AtelierApp(…; dark_mode = false)` hides it.

![Dark mode](../assets/screens/theme-neutral-dark.jpg)

## Plots

Inside a page, build figures with the theme of the context:

```julia
fig = with_theme(makie_theme(ctx.theme[])) do ... end      # light panels
fig = with_theme(viewer_theme(ctx.theme[])) do ... end     # dark image viewports
```

`ctx.theme[].series` holds categorical colors for comparisons and `ctx.theme[].signal_colormap`
a diverging colormap for signed data.

## Own CSS and own themes

CSS that uses the variables (`var(--primary)`, `var(--surface)`, `var(--danger)` …) follows theme
and dark mode automatically. Atelier's own classes all start with `at-` (`at-panel`, `at-btn`,
`at-callout` …), so an app's CSS and other Bonito components can use any other names. Variants
and states (`primary`, `active`, `warn` …) only take effect together with an `at-` class. An own
theme is

```julia
AtelierTheme("lab", "Lab"; palette = (primary = "#…", …), series = […], signal_colormap = […],
             font_family = "Inter, sans-serif", font_faces = [400 => "Inter-Regular.ttf"])
```

with all tokens listed in `Atelier.TOKENS`; the built-in themes in `src/theme.jl` are templates.
