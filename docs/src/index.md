```@raw html
---
layout: home

hero:
  name: "Atelier.jl"
  text: "GUIs in pure Julia"
  tagline: Desktop and browser applications with interactive Makie plots, themable widgets and front-panel instruments, written entirely in Julia.
  actions:
    - theme: brand
      text: Get started
      link: /getting-started
    - theme: alt
      text: Concepts
      link: /concepts/apps
    - theme: alt
      text: Widgets
      link: /widgets/inputs

features:
  - title: Julia all the way
    details: Pages are Julia functions, state lives in Observables, callbacks are Julia code. No JavaScript framework, no templates.
    link: /concepts/observables
  - title: Makie inside
    details: Interactive WGLMakie figures sit next to the widgets and follow the theme, light or dark.
    link: /widgets/graphics
  - title: Window or browser
    details: The same app opens as a native window or is served to a browser, with system file dialogs or upload and download.
    link: /concepts/window-vs-browser
  - title: Themes
    details: One set of semantic color tokens styles the HTML and the plots. Neutral, Universität zu Lübeck and TUHH built in, dark mode derived.
    link: /concepts/themes
  - title: Instruments
    details: Knobs, gauges, lamps, readouts, level meters and an oscilloscope view for lab and measurement software.
    link: /widgets/instruments
  - title: Data
    details: Sortable, searchable tables, trees, splitters, context menus, wizards and forms with validation.
    link: /widgets/data
---
```

![The front panel of the widget gallery in dark mode](assets/screens/theme-neutral-dark.jpg)

Atelier sits on [Bonito](https://github.com/SimonDanisch/Bonito.jl), which renders the page and
connects it to Julia, and [WGLMakie](https://docs.makie.org/stable/explanations/backends/wglmakie),
which draws the plots in the page. Atelier adds what an application needs on top: an app shell
with navigation, a design system with themes, widgets that keep Julia and page in sync, and the
plumbing for live data.

It is made for software around data and plots: instrument and lab front ends, viewers,
dashboards, small tools for colleagues.
