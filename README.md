# Atelier.jl

[![CI](https://github.com/tknopp/Atelier.jl/actions/workflows/CI.yml/badge.svg)](https://github.com/tknopp/Atelier.jl/actions/workflows/CI.yml)
[![Docs](https://img.shields.io/badge/docs-dev-blue.svg)](https://tknopp.github.io/Atelier.jl/dev/)

**GUI toolkit for Julia.** Build desktop and browser applications in pure Julia, with
interactive Makie plots as first-class citizens, a themable look and widgets that are bound
both ways to Observables. Atelier sits on [Bonito](https://github.com/SimonDanisch/Bonito.jl)
(DOM, sessions, server), [BonitoWidgets](https://github.com/SimonDanisch/BonitoWidgets.jl)
(dockable workspace, splits, floating windows) and
[WGLMakie](https://docs.makie.org/stable/explanations/backends/wglmakie) (plots in the page), and
opens apps in a native window through [Electron.jl](https://github.com/davidanthoff/Electron.jl)
(its own Chromium, independent of the system's web view) or serves them to a browser.

![Front panel of the widget gallery](docs/src/assets/screens/theme-neutral-dark.jpg)

```julia
pkg> add https://github.com/tknopp/Atelier.jl     # not registered yet
```

```julia
using Atelier, WGLMakie

function scan(session, ctx)
    k = Observable(3)
    fig = with_theme(makie_theme(ctx.theme[])) do
        f = Figure(); lines(f[1, 1], map(k -> sin.(k .* (0:0.01:2π)), k)); f
    end
    panel("Scan", body(field("k", slider(session, k, 1:1:8); value = k), figbox(fig; height = "400px")))
end

app = AtelierApp([AtelierPage("scan", "Acquisition", "Scan", "A first page.", :measure, scan)];
                 title = "My Lab", themes = [theme_neutral(), theme_uzl(), theme_tuhh()])
run_window(app)                      # native window; or wait(serve(app; port = 8080))
```

The widget gallery shows everything in one app:

```sh
julia --project=examples examples/gallery.jl            # native window
julia --project=examples examples/gallery.jl --browser  # http://127.0.0.1:8080
```

## Why another GUI toolkit

| | Atelier | Gtk4.jl / Mousetrap | Genie / Stipple |
|---|---|---|---|
| Language of the UI | Julia only | Julia | Julia + Vue templates |
| Makie plots | embedded, interactive (WGLMakie) | GLMakie inside GTK (Gtk4Makie) | not built in |
| Look | themes (tokens for HTML and Makie), switchable at run time | system look | Quasar components |
| Runs as | native window and browser, same code | native window | browser |

Atelier is the right tool for applications around data and plots: instrument and lab software,
viewers, dashboards, small tools for colleagues. It is not (yet) a general replacement for a
native toolkit with hundreds of widgets.

## What it provides

| Part | Contents |
|---|---|
| Shell | `AtelierApp`, `AtelierPage` in four layouts (`:sidebar`, `:topnav`, `:menubar` with menus and toolbar, `:single`), one route per page, theme switcher, native window; `atelier_style` for widgets without a shell |
| Themes | `AtelierTheme`: semantic color tokens for CSS and Makie, fonts, logo; `theme_neutral()`, `theme_uzl()`, `theme_tuhh()`, `dark(theme)` |
| Inputs | `slider`, `range_slider`, `numberinput`, `select`, `segmented`, `radio`, `checkbox`, `switch`, `textinput`, `button`; all with `disabled` |
| Forms | `field(…; error)`, `validation`, `allvalid`, `disable` |
| Containers | `panel`, `tabs`, `accordion`, `splitter`, `modal`, `hovertip`, `Toasts` + `toast!`, `field`, `kv`, `chip`, `progressbar` |
| Data | `datatable` with `Column`s (sorting, search, selection, row context menu), `tree` with `TreeNode`s, `contextmenu` |
| Layout | `row`, `column`, `grid`, `figbox` and CSS classes for workspaces, tables, tiles, viewports, toolbars |
| Docking (BonitoWidgets) | `Workspace` with `Panel`s, `tabgroup`, `hsplit`, `vsplit`, `floatpanel`, `workspacelayout`; `SplitContainer`, `FloatingWindow`, `InfiniteList`; colored by the active theme |
| Instruments | `knob`, `gauge`, `lamp`, `readout`, `levelmeter`, `scope` (oscilloscope with time base, V/div, trigger, Vpp/RMS/frequency), `wizard` with `WizardStep`s, `sortablelist` |
| Desktop | `openbutton`, `savebutton` (system dialogs in a window, upload/download in a browser), `pick_file(s)`, `pick_folder`, `pick_save_path`, `send_download`, `keymap`, `menu`, `copy_to_clipboard` |
| Graphics without WebGL | `sparkline_uri`, `bmp_datauri`, `svg_datauri` |
| Plumbing | `live_loop` (pauses while its page is hidden), `detached`, `logerrors` |

## The widget contract

Every input widget follows the same rules, and own components should too:

- The value lives in an `Observable` that the caller passes in and owns.
- Widgets whose value can change from Julia take the `session` first and push changes back into
  the page (`slider(session, x, 1:10)`, `select(session, value, options)`).
- `disabled = true` or `disabled = some_observable` greys the widget out and blocks pointer
  input; own components get the same with `disable(el, flag)`.
- Validation: `err = validation(v -> v > 0 || "must be positive", x)` gives an
  `Observable{String}`; `field("X", widget; error = err)` shows it and marks the input,
  `allvalid(err1, err2)` is the `Observable{Bool}` to enable a submit button.

```julia
name = Observable("")
err  = validation(v -> length(v) >= 2 || "Enter at least two characters", name)
start = Observable(false)
column(field("Operator", textinput(name); error = err),
       button("Start", start; class = "at-btn primary", disabled = map(!, allvalid(err))))
```

### Writing components

A component is a function that returns DOM, takes its state as Observables and styles itself
with the theme variables (`var(--primary)`, `var(--danger)`, …). `lamp` in
`examples/gallery.jl` is a complete example in ten lines.

## Instrument profile

Front-panel controls and displays are SVG driven by Observables: they follow the theme, cost no
WebGL context and update as fast as the values change.

```julia
freq = Observable(2.5)
knob(freq; min = 0.5, max = 10, step = 0.1, unit = "kHz", label = "Frequency")   # drag or scroll
gauge(temp; min = 15, max = 60, unit = "°C", warn = 38, alarm = 44)
gauge(flow; max = 5, unit = "l/min", warn = -3.2, alarm = -2.5)                   # negative: lower limit
lamp(map(t -> t > 44 ? "err" : "ok", temp), "Coil")
scope(session, ctx, buffer; fs = 200_000)        # update `buffer` from a live_loop
```

`wizard` takes `WizardStep(title, content; ready)`; Next stays disabled until `ready` is true.

## Data widgets

```julia
rows = Observable(measurements)                       # any objects, e.g. NamedTuples
cols = [Column("ID", r -> r.id), Column("SNR", r -> r.snr; format = v -> "$v dB", align = :right)]
sel  = Observable{Any}(nothing)
datatable(rows, cols; selected = sel, menu_items = r -> ["Delete" => () -> delete!(r)])
tree([TreeNode("p1", "Project 1"; children = [TreeNode("s1", "Sample 1")])], Observable("p1"))
splitter(left, right; initial = 0.3)                  # drag the divider; figures follow
```

The table renders at most `limit` rows (default 500) and says how many match; sorting uses the
values from `Column.get`, the search the formatted text.

## Desktop integration

The same code runs in a native window (`run_window`) and in a browser (`serve`); `ctx.native`
tells which, and the file widgets pick the right mechanism:

```julia
openbutton(session, ctx, "Open …", f -> load(f.bytes); types = ["csv"])      # f::FileData
savebutton(session, ctx, "Export …", () -> ("result.csv", csv_string))
keymap(session, "Mod+S" => save, "Escape" => close)                          # Mod = ⌘ / Ctrl
menu("File", ["Save" => (save, "Mod+S"), :sep, "Quit" => quit])
```

In a window, files go through the system dialogs (`osascript` on macOS, PowerShell on Windows,
zenity or kdialog on Linux) and `FileData.path` is set; in a browser, through the upload picker
and a download. The dialog functions block, so call them from a task (`detached`).

## Themes

A theme is a set of semantic tokens (`primary`, `accent`, `warn`, `viewer_bg`, … — see
`Atelier.TOKENS`) that become CSS variables and drive `makie_theme(t)` / `viewer_theme(t)`.
Switching rebuilds a page the next time it is shown, so plots follow; state that must survive
belongs in `ctx.store`. Logos are never part of the package: `with_logo(theme_uzl(), "logo.png")`.
All CSS classes of Atelier start with `at-`, so they do not collide with an app's own CSS or other
Bonito components.

**Dark mode** comes for free: `dark(theme)` derives a dark variant from any theme's tokens, and
apps show a light/dark toggle next to the theme switcher (`AtelierApp(…; dark_mode = false)`
hides it). Own CSS that sticks to the variables follows automatically.

## Roadmap

1. **Foundation** (done): widget contract with `disabled` and validation, own components,
   dark mode derived from the tokens, gallery as live documentation.
2. **Desktop integration** (done): files through system dialogs or upload/download, keyboard
   shortcuts, menus, clipboard. Still open: a native menu bar of the window.
3. **Widgets, wave 1** (done): data table with sorting, search, selection and row menu; tree;
   accordion; splitter; context menu. File input came with step 2.
4. **Widgets, wave 2.** Date picker, color picker, command palette, log console.
5. **Instrument profile** (done): knob, gauge, lamp, readout, level meter, oscilloscope view,
   wizard, sortable list.

## Things to know

- Adding or removing Makie plots inside a callback must go through `detached(f)`: WGLMakie
  inserts plots with a synchronous round trip to the browser, which deadlocks inside the
  handler of a browser message.
- Errors in callbacks triggered from the browser are dropped silently; wrap them in `logerrors`.

## Documentation

The documentation is a VitePress site built with DocumenterVitepress:

```sh
julia --project=docs docs/make.jl                 # builds into docs/build
test/browser/screenshots.sh                       # regenerates the screenshots from the gallery
```

## Tests

`Pkg.test()` checks themes, helpers and that every widget renders. The browser test
`test/browser/run.sh` (needs Chrome and Node.js) starts the gallery and clicks through every
page, every theme and dark mode, failing on JavaScript errors; it catches problems that only
show when content is inserted after the first page load. It takes about a minute;
`run.sh --full` visits every page in every theme, light and dark, in all four layouts. CI runs
the full test and the leak test on every push. `node test/browser/navigate.mjs
<url>` runs the same check against any Atelier app. `julia --project=examples
test/browser/leak.jl` rebuilds a page with widgets, figures and a workspace 40 times and checks that listeners, session objects,
figures and memory stay constant, and that a kept page is built once and idle while hidden.

## Licenses

Code: MIT. `assets/fonts/SourceSans3-*.otf`: Source Sans 3 by Adobe, SIL Open Font License 1.1
(`assets/fonts/OFL-SourceSans3.md`).
