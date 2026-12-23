# Apps and pages

```
AtelierApp                      one application
├── title, subtitle, layout, themes, css, status, header, menus, toolbar
└── pages::Vector{AtelierPage}
        AtelierPage(id, group, title, lede, icon, build)
                                └─ build(session, ctx) -> DOM
```

## The shell

`AtelierApp` provides the frame every page lives in: a sidebar with the pages grouped by
`group`, a header with breadcrumbs, title and the page's `lede`, the theme switcher and a status
bar. Each page is also reachable directly at `/<id>`.

![A page in the shell](../assets/screens/gallery-data.jpg)

## Layouts

The frame is chosen with `layout`; pages, themes and widgets stay the same.

```julia
AtelierApp(pages; title = "My Lab", layout = :menubar,
           menus   = (session, ctx) -> [menu("File", ["Open …" => open_file, "Save" => (save, "Mod+S")]),
                                        menu("Help", ["About" => about])],
           toolbar = (session, ctx) -> row(button("Run", run; ic = :play), button("Stop", stop; ic = :pause)))
```

| `:sidebar` | `:topnav` |
|:---:|:---:|
| ![](../assets/screens/layout-sidebar.jpg) | ![](../assets/screens/layout-topnav.jpg) |
| **`:menubar`** | **`:single`** |
| ![](../assets/screens/layout-menubar.jpg) | ![](../assets/screens/layout-single.jpg) |

- `:sidebar`: navigation column on the left, for instrument software with many views. The
  button at its foot collapses it to the page icons, with the page names as tooltips.
- `:topnav`: navigation bar at the top, as on a web site; menus sit in the title row.
- `:menubar`: the classic desktop program with menu bar, toolbar and page tabs. A *View* menu
  listing the pages is added before the last menu (usually *Help*).
- `:single`: one page without navigation, for tools and dashboards.

`ctx.layout` tells a page or the toolbar which frame it is in; `with_layout(app, :topnav)` gives
the same app in another frame. For demos, `layout_switch = true` adds buttons that reload the app
in another layout (`?layout=menubar` in the URL).

`density = :compact` suits dense instruments that should fit one screen: narrow page margins,
panels with a one-line head, smaller buttons, inputs and tables. A view that fills the window
takes its height as `calc(100vh - var(--chrome-h) - var(--content-pad))`; both variables follow
layout and density.

Without any frame, `atelier_style(theme)` brings the Atelier styles into an arbitrary Bonito app,
so that the widgets can be used on their own:

```julia
App() do session
    DOM.div(atelier_style(theme_uzl()), panel("Gain", body(knob(Observable(0.5)))))
end
```

## Building a page

`build(session, ctx)` runs whenever the page is shown and returns DOM: Atelier widgets, layout
helpers (`row`, `column`, `grid`, `panel`), Makie figures (`figbox`) or plain `DOM.div` and
friends from Bonito. It runs again when the theme changes, so that plots pick up the new colors.

## The context

`ctx::ViewContext` carries what a page needs beyond its own state:

| Field | Purpose |
|---|---|
| `ctx.store` | `Dict` for state that survives rebuilding the page (logs, selections, wizard progress) |
| `ctx.theme[]` | the active `AtelierTheme`; `palette(ctx)` gives its colors |
| `ctx.goto` | `Observable` with the id of the shown page; set it to hand over to another page |
| `ctx.cleanup` | functions run when the page is dropped |
| `ctx.active[]` | `true` while the page is the one shown |
| `ctx.native` | `true` in a native window, `false` in a browser |
| `ctx.layout` | the frame: `:sidebar`, `:topnav`, `:menubar` or `:single` |

State created inside `build` lives as long as the page (see below). Keep anything that must
survive a rebuild in the store:

```julia
log = get!(() -> Observable(String[]), ctx.store, :log)
```

## Lifetime of a page

A page is built the first time it is shown. When another page is shown, it stays in place,
hidden: figures keep their zoom and camera, inputs their values, scroll areas their position,
and switching back costs nothing. A page is dropped and built again later

- after a theme change, the next time it is shown, so plots take the new colors;
- when more than `keep_pages` pages (default 6) have been visited: the one shown longest ago
  goes. Every WebGL figure holds a browser context, and browsers allow about 16.

Background work of a hidden page goes on: a measurement started on it keeps running.
`live_loop` pauses while its page is hidden, so displays do not update for nobody.

When a page is dropped, Atelier cleans up behind it, so that an application can switch views
for days without growing:

- listeners the build added to observables in `ctx.store` (and to `ctx.theme`, `ctx.goto`) are
  removed again; `map` links whose result is itself kept in the store stay;
- widgets connect to the browser through the session that renders them, which Bonito closes
  with the page;
- figures shown through `figbox` are closed, so WGLMakie stops updating them.

Two rules keep it that way: show Makie figures through `figbox`, and register listeners on
long-lived observables while building the page, not later from inside callbacks.
`test/browser/leak.jl` checks this over 40 rebuilds, and that a kept page is built once and
idle while hidden.

## Live data

`live_loop(f, session, ctx, dt)` calls `f()` every `dt` seconds while the page is shown; it
pauses while another page is shown and ends when the page is dropped or the window closes. Update Observables in it; widgets and plots follow.

```julia
temp = Observable(24.0)
live_loop(session, ctx, 0.5) do
    temp[] = read_sensor()
end
gauge(temp; min = 15, max = 60, unit = "°C", warn = 38, alarm = 44)
```

## Header content

`AtelierApp(…; header = (session, ctx) -> DOM)` adds app-wide content to the header, for example
a `menu` and a `keymap` with shortcuts that work on every page.
