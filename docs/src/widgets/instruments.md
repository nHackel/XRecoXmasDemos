# Instruments

![Front panel with a live signal](../assets/screens/gallery-front-panel.jpg)

Front-panel controls and displays are SVG driven by Observables: they follow the theme, cost no
WebGL context and update as fast as the values change.

```julia
freq = Observable(2.5); temp = Observable(24.0); flow = Observable(4.1)
buffer = Observable(zeros(4000))

row(knob(freq; min = 0.5, max = 10, step = 0.1, unit = "kHz", label = "Frequency"),
    gauge(temp; min = 15, max = 60, unit = "°C", warn = 38, alarm = 44),
    gauge(flow; max = 5, unit = "l/min", warn = -3.2, alarm = -2.5),     # negative: lower limit
    lamp(map(t -> t > 44 ? "err" : "ok", temp), "Coil"),
    readout(temp; label = "Coil", unit = "°C", history = 60))
scope(session, ctx, buffer; fs = 200_000)       # fill `buffer` from a live_loop
```

## Procedures

![Wizard and reorderable queue](../assets/screens/gallery-procedures.jpg)

```julia
steps = [WizardStep("Prepare", checklist_view; ready = all_checked),
         WizardStep("Run", () -> run_view(); ready = map(>=(1), progress))]
wizard(steps; on_finish = () -> save_report())

queue = Observable(["Background", "System matrix", "Phantom"])
sortablelist(queue, x -> DOM.span(x))
```

```@docs
knob
gauge
lamp
readout
levelmeter
transport
scope
WizardStep
wizard
sortablelist
```
