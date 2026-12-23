# Inputs

![Inputs in the gallery](../assets/screens/gallery-inputs.jpg)

```julia
gain = Observable(12); freq = Observable(2.5); avg = Observable(4)
lo, hi = Observable(20), Observable(80)
mode = Observable("cont"); window = Observable("hann"); filt = Observable(true)

column(
    field("Gain", numberinput(session, gain; min = 0, max = 40, unit = "dB")),
    field("Averages", slider(session, avg, 1:1:32); value = avg),
    field("Window", range_slider(session, lo, hi, 0:1:100)),
    field("Acquisition", segmented(mode, ["single" => "Single", "cont" => "Continuous"])),
    radio(window, ["rect" => "Rectangular", "hann" => "Hann"]),
    checkbox(filt, "Low-pass filter"),
    button("Start", Observable(false); class = "at-btn primary", ic = :play))
```

All of them take `disabled`; see [the widget contract](../concepts/observables.md).

```@docs
button
slider
range_slider
numberinput
select
segmented
radio
checkbox
switch
textinput
progressbar
```
