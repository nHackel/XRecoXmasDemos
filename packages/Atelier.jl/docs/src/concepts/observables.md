# Observables and widgets

Atelier widgets do not own their values. The caller creates an `Observable` and hands it to the
widget; the widget shows it and writes user input back into it. Everything else (plots, other
widgets, computations) connects to the same Observable.

```julia
gain = Observable(12)
numberinput(session, gain; min = 0, max = 40, unit = "dB")
knob(gain; min = 0, max = 40, unit = "dB")          # second view of the same value
on(g -> set_amplifier_gain(g), gain)                # and the hardware follows
```

## The widget contract

All input widgets follow the same rules; own components should, too.

1. **The value lives in an Observable** that the caller passes in.
2. **Changes from Julia reach the page.** Widgets whose element has to be updated explicitly
   take the `session` as first argument (`slider(session, x, 1:10)`).
3. **`disabled`** takes a `Bool` or an `Observable{Bool}` and greys the widget out.
4. **Validation** goes through `field`:

```julia
name  = Observable("")
err   = validation(v -> length(v) >= 2 || "Enter at least two characters", name)
start = Observable(false)
column(field("Operator", textinput(name); error = err),
       button("Start", start; class = "at-btn primary", disabled = map(!, allvalid(err))))
```

![Validation and disabled state](../assets/screens/gallery-forms.jpg)

## Own components

A component is a function that returns DOM, takes its state as Observables and styles itself
with the theme variables. This status light is complete:

```julia
function beacon(state::Observable{String}, label; disabled = false)
    color(s) = s == "ok" ? "var(--accent)" : s == "warn" ? "var(--warn)" : "var(--danger)"
    dot = DOM.span(; style = map(s -> "display: inline-block; width: 14px; height: 14px; " *
                                      "border-radius: 50%; background: $(color(s))", state))
    return disable(row(dot, DOM.span(label); gap = 12), disabled)
end
```

## Two pitfalls

- **Adding or removing Makie plots inside a callback** that the browser triggered must go
  through `detached(f)`. WGLMakie inserts plots with a round trip to the browser, which deadlocks
  inside the handler of a browser message. Changing the data of existing plots is fine anywhere.
- **Errors in callbacks triggered from the browser** are dropped silently. Wrap callbacks that can
  fail in `logerrors(f)`.
