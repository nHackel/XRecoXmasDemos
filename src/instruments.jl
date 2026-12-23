# Instrument profile: controls and displays as on a device front panel, an oscilloscope view,
# a step-by-step wizard and a reorderable list. Displays are drawn as SVG from Observables, so
# they cost no WebGL context and follow the theme variables.

# SVG elements get inline styles, not classes: Bonito sets `className` when it inserts content
# later (e.g. after navigating), and on SVG elements that property is read-only.
const SVG_STYLE = Dict(
    :at_knob_track => "fill: none; stroke: var(--divider); stroke-width: 7; stroke-linecap: round",
    :at_knob_value => "fill: none; stroke: var(--primary); stroke-width: 7; stroke-linecap: round",
    :at_knob_cap => "fill: var(--surface); stroke: var(--border); stroke-width: 1.5; filter: drop-shadow(0 1px 2px rgba(0,0,0,.15))",
    :at_knob_tip => "stroke: var(--primary); stroke-width: 4; stroke-linecap: round",
    :at_g_track => "fill: none; stroke: var(--divider); stroke-width: 8",
    :at_g_warn => "fill: none; stroke: var(--warn); stroke-width: 8",
    :at_g_alarm => "fill: none; stroke: var(--danger); stroke-width: 8",
    :at_g_tick => "stroke: var(--text-3); stroke-width: 1.2",
    :at_g_scale => "font-size: 8px; fill: var(--muted); text-anchor: middle; font-family: var(--font)",
    :at_g_needle => "stroke: var(--heading); stroke-width: 2.5; stroke-linecap: round",
    :at_g_hub => "fill: var(--heading)",
)

fmtnum(v, digits) = digits == 0 ? string(round(Int, v)) : string(round(v; digits))

"""Point on a circle around (cx, cy); angle in degrees, 0 = up, clockwise."""
polar(cx, cy, r, deg) = (cx + r * sind(deg), cy - r * cosd(deg))

function arc_d(cx, cy, r, a0, a1)
    (x0, y0), (x1, y1) = polar(cx, cy, r, a0), polar(cx, cy, r, a1)
    large = abs(a1 - a0) > 180 ? 1 : 0
    return "M $(round(x0; digits = 2)) $(round(y0; digits = 2)) A $r $r 0 $large 1 $(round(x1; digits = 2)) $(round(y1; digits = 2))"
end

frac(v, lo, hi) = clamp((v - lo) / (hi - lo), 0, 1)

# --- knob --------------------------------------------------------------------------------

"""
    knob(value::Observable{<:Real}; min = 0, max = 1, step = 0.01, unit = "", label = "",
         digits, size = 84, disabled = false)

Rotary control: drag up/down or use the mouse wheel, Shift for fine steps. The value is
clamped to `min:max` and rounded to `step`.
"""
function knob(value::Observable{T}; min = zero(T), max = one(T), step = T <: Integer ? 1 : 0.01,
              unit = "", label = "", digits = T <: Integer ? 0 : Base.max(0, -floor(Int, log10(step))),
              size = 84, disabled = false) where {T <: Real}
    A0, A1 = -135, 135
    c, r = 50, 38
    sweep = map(v -> arc_d(c, c, r, A0, A0 + (A1 - A0) * Base.max(frac(v, min, max), 1e-3)), value)
    tip = map(value) do v
        x, y = polar(c, c, r - 12, A0 + (A1 - A0) * frac(v, min, max))
        "M $c $c L $(round(x; digits = 2)) $(round(y; digits = 2))"
    end
    drag = js"""event => {
        const el = event.currentTarget, obs = $(value);
        const lo = $(min), hi = $(max), st = $(step);
        el.setPointerCapture(event.pointerId);
        const y0 = event.clientY, v0 = obs.value;
        const snap = v => Math.min(hi, Math.max(lo, Math.round(v / st) * st));
        const move = e => { const k = e.shiftKey ? 0.1 : 1;
            const v = snap(v0 + (y0 - e.clientY) / 160 * (hi - lo) * k);
            if (v !== obs.value) obs.notify(v); };
        const up = () => { el.removeEventListener('pointermove', move); el.removeEventListener('pointerup', up); };
        el.addEventListener('pointermove', move); el.addEventListener('pointerup', up);
    }"""
    wheel = js"""event => { event.preventDefault(); const obs = $(value), lo = $(min), hi = $(max), st = $(step);
        const k = event.shiftKey ? 1 : Math.max(1, Math.round((hi - lo) / st / 50));
        const v = Math.min(hi, Math.max(lo, Math.round((obs.value - Math.sign(event.deltaY) * k * st) / st) * st));
        if (v !== obs.value) obs.notify(v); }"""
    svg = SVG.svg(SVG.path(; d = arc_d(c, c, r, A0, A1), style = SVG_STYLE[:at_knob_track]),
                  SVG.path(; d = sweep, style = SVG_STYLE[:at_knob_value]),
                  SVG.circle(; cx = c, cy = c, r = r - 8, style = SVG_STYLE[:at_knob_cap]),
                  SVG.path(; d = tip, style = SVG_STYLE[:at_knob_tip]);
                  viewBox = "0 0 100 92", width = size, height = round(Int, 0.92size))
    el = DOM.div(svg,
                 DOM.div(map(v -> fmtnum(v, digits), value), DOM.span(unit; class = "at-unit"); class = "at-knob-val"),
                 isempty(label) ? DOM.span() : DOM.div(label; class = "at-inst-label");
                 class = "at-knob", onpointerdown = drag, onwheel = wheel, title = "Drag or scroll; Shift for fine steps")
    return disable(el, disabled)
end

# --- gauge -------------------------------------------------------------------------------

"""
    gauge(value::Observable{<:Real}; min = 0, max = 100, unit = "", label = "", digits = 1,
          warn = nothing, alarm = nothing, size = 180)

Dial instrument with a needle. `warn` and `alarm` are thresholds; a negative number marks a
lower limit (`warn = -3.2`: values below 3.2 warn), as for cooling flow or pressure.
"""
function gauge(value::Observable{<:Real}; min = 0, max = 100, unit = "", label = "", digits = 1,
               warn = nothing, alarm = nothing, size = 180)
    A0, A1 = -120, 120
    c, r = 60, 46
    ang(v) = A0 + (A1 - A0) * frac(v, min, max)
    zones = Any[SVG.path(; d = arc_d(c, c, r, A0, A1), style = SVG_STYLE[:at_g_track])]
    lower = warn !== nothing && warn < 0
    w = warn === nothing ? nothing : abs(warn)
    a = alarm === nothing ? nothing : abs(alarm)
    if lower
        a === nothing || push!(zones, SVG.path(; d = arc_d(c, c, r, A0, ang(a)), style = SVG_STYLE[:at_g_alarm]))
        w === nothing || push!(zones, SVG.path(; d = arc_d(c, c, r, a === nothing ? A0 : ang(a), ang(w)), style = SVG_STYLE[:at_g_warn]))
    else
        w === nothing || push!(zones, SVG.path(; d = arc_d(c, c, r, ang(w), a === nothing ? A1 : ang(a)), style = SVG_STYLE[:at_g_warn]))
        a === nothing || push!(zones, SVG.path(; d = arc_d(c, c, r, ang(a), A1), style = SVG_STYLE[:at_g_alarm]))
    end
    ticks = [begin
                 t = A0 + (A1 - A0) * i / 10
                 (x0, y0), (x1, y1) = polar(c, c, r - 9, t), polar(c, c, r - (iseven(i) ? 15 : 12), t)
                 SVG.line(; x1 = x0, y1 = y0, x2 = x1, y2 = y1, style = SVG_STYLE[:at_g_tick])
             end for i in 0:10]
    labels = [begin
                  x, y = polar(c, c, r - 23, A0 + (A1 - A0) * i / 2)
                  SVG.text(fmtnum(min + (max - min) * i / 2, 0); x, y = y + 3, style = SVG_STYLE[:at_g_scale])
              end for i in 0:2]
    needle = map(value) do v
        x, y = polar(c, c, r - 4, ang(v))
        "M $c $c L $(round(x; digits = 2)) $(round(y; digits = 2))"
    end
    state = map(value) do v
        lo_hit(t) = t !== nothing && (lower ? v <= t : v >= t)
        lo_hit(a) ? "alarm" : lo_hit(w) ? "warn" : "ok"
    end
    svg = SVG.svg(zones..., ticks..., labels..., SVG.path(; d = needle, style = SVG_STYLE[:at_g_needle]),
                  SVG.circle(; cx = c, cy = c, r = 4, style = SVG_STYLE[:at_g_hub]);
                  viewBox = "0 0 120 98", width = size, height = round(Int, size * 98 / 120))
    return DOM.div(svg, DOM.div(map(v -> fmtnum(v, digits), value), DOM.span(unit; class = "at-unit");
                                class = map(s -> "at-g-val $s", state)),
                   isempty(label) ? DOM.span() : DOM.div(label; class = "at-inst-label"); class = "at-gauge")
end

# --- lamp, readout, level meter ----------------------------------------------------------

"""
    lamp(state, label = ""; disabled = false)

Status lamp. `state` (a String or `Observable{String}`) is one of `ok`, `warn`, `err`, `info`,
`off`; `err` blinks.
"""
lamp(state::Observable{String}, label = ""; disabled = false) =
    disable(DOM.div(DOM.span(; class = map(s -> "at-lamp-dot $s", state)),
                    label isa AbstractString && isempty(label) ? DOM.span() : DOM.span(label);
                    class = "at-lamp"), disabled)
lamp(state::AbstractString, label = ""; kw...) = lamp(Observable(String(state)), label; kw...)

"""
    readout(value::Observable{<:Real}; label, unit = "", digits = 1, warn, alarm, history = 0)

Large digital value. `warn`/`alarm` thresholds as for `gauge`; with `history > 0` a sparkline
of the last `history` values is drawn below.
"""
function readout(value::Observable{<:Real}; label = "", unit = "", digits = 1, warn = nothing,
                 alarm = nothing, history = 0)
    lower = warn !== nothing && warn < 0
    hit(v, t) = t !== nothing && (lower ? v <= abs(t) : v >= abs(t))
    state = map(v -> hit(v, alarm) ? "alarm" : hit(v, warn) ? "warn" : "ok", value)
    spark = DOM.span()
    if history > 0
        hist = Float64[]
        line = map(value) do v
            push!(hist, v); length(hist) > history && popfirst!(hist)
            sparkline_uri(length(hist) < 2 ? [v, v] : hist; color = "#808080", h = 32)
        end
        spark = DOM.img(; src = line, class = "at-ro-spark")
    end
    return DOM.div(DOM.div(label; class = "at-ro-label"),
                   DOM.div(map(v -> fmtnum(v, digits), value), DOM.span(unit; class = "at-unit"); class = "at-ro-val"),
                   spark; class = map(s -> "at-readout $s", state))
end

"""
    levelmeter(value::Observable{<:Real}; min = 0, max = 1, warn = nothing, alarm = nothing,
               label = "", vertical = true, length = 160)

Bar meter with warn/alarm zones, e.g. for amplifier load or signal level.
"""
function levelmeter(value::Observable{<:Real}; min = 0, max = 1, warn = nothing, alarm = nothing,
                    label = "", vertical = true, length = 160)
    pct(v) = round(100 * frac(v, min, max); digits = 1)
    zones = String[]
    warn === nothing || push!(zones, "var(--warn) $(pct(warn))%")
    alarm === nothing || push!(zones, "var(--danger) $(pct(alarm))%")
    dir = vertical ? "to top" : "to right"
    stops = isempty(zones) ? "var(--accent), var(--accent)" :
        "var(--accent) 0%, var(--accent) $(pct(something(warn, alarm)))%, " * join(zones, ", ")
    fill = map(v -> (vertical ? "height" : "width") * ": $(pct(v))%", value)
    bar = DOM.div(DOM.div(; class = "at-lm-fill", style = map(f -> "$f; background-image: linear-gradient($dir, $stops); background-size: " *
                                                             (vertical ? "100% $(length)px" : "$(length)px 100%"), fill));
                  class = "at-lm-bar", style = vertical ? "height: $(length)px" : "width: $(length)px")
    return DOM.div(bar, isempty(label) ? DOM.span() : DOM.div(label; class = "at-inst-label");
                   class = vertical ? "at-levelmeter v" : "at-levelmeter h")
end

# --- oscilloscope --------------------------------------------------------------------------

"""
Indices where `x` rises through its mean. The signal is smoothed over 5 samples and a crossing
needs to pass a hysteresis band of ±0.7 standard deviations; without both, noise adds
crossings and the frequency comes out several times too high.
"""
function rising_crossings(x::AbstractVector{<:Real}; window = 5, k = 0.7)
    n = length(x)
    c = [0.0; cumsum(Float64.(x))]
    half = window ÷ 2
    y = [(c[Base.min(n, i + half) + 1] - c[Base.max(1, i - half)]) / (Base.min(n, i + half) - Base.max(1, i - half) + 1) for i in 1:n]
    m = sum(y) / n
    h = k * sqrt(sum(abs2, y .- m) / n)
    rising = Int[]; armed = false
    for i in 1:n
        if y[i] < m - h
            armed = true
        elseif armed && y[i] > m + h
            push!(rising, i); armed = false
        end
    end
    return rising
end

"""
    scope(session, ctx, data::Observable{<:AbstractVector{<:Real}}; fs, label = "CH1",
          tdivs = [...], vdivs = [...], height = "380px")

Oscilloscope view of a stream: `data` holds the latest buffer of samples at sample rate `fs`
(update it from a `live_loop`). Time base and volts per division, a rising-edge trigger with
adjustable level, run/stop and the measurements Vpp, RMS and frequency are built in. While
stopped, the last buffer stays and can still be zoomed. The visible span is limited by the
buffer length.
"""
function scope(session, ctx::ViewContext, data::Observable{<:AbstractVector{<:Real}}; fs, label = "CH1",
               tdivs = [1e-4, 2e-4, 5e-4, 1e-3, 2e-3, 5e-3], vdivs = [0.05, 0.1, 0.2, 0.5, 1.0, 2.0],
               height = "380px")
    tdiv = Observable(string(tdivs[3])); vdiv = Observable(string(vdivs[4]))
    level = Observable(0); running = Observable(true); triggered = Observable(true)
    shown = Observable(Point2f[])
    meas = Observable((vpp = 0.0, rms = 0.0, f = NaN))
    last = Ref{Vector{Float64}}(Float64[])
    function redraw()
        x = last[]
        isempty(x) && return
        td, vd = parse(Float64, tdiv[]), parse(Float64, vdiv[])
        n = Base.min(length(x), round(Int, 10td * fs))
        lv = level[] / 25 * vd                        # level slider spans ±4 divisions
        start = 1
        if triggered[]
            for i in 2:(length(x) - n)
                x[i - 1] < lv <= x[i] && (start = i; break)
            end
        end
        seg = view(x, start:Base.min(length(x), start + n - 1))
        shown[] = Point2f.((0:length(seg) - 1) ./ fs, seg)
    end
    function measure(x)
        rms = sqrt(sum(abs2, x) / length(x))
        rising = rising_crossings(x)
        f = length(rising) >= 2 ? (length(rising) - 1) * fs / (rising[end] - rising[1]) : NaN
        meas[] = (vpp = maximum(x) - minimum(x), rms = rms, f = f)
    end
    on(data) do x
        running[] || return
        last[] = Float64.(x)
        redraw(); measure(last[])
    end
    onany((_...) -> redraw(), tdiv, vdiv, level, triggered)
    T = ctx.theme[]
    fig = with_theme(viewer_theme(T)) do
        fig = Figure(figure_padding = (6, 12, 6, 6))
        ax = Axis(fig[1, 1]; xlabel = "Time", ylabel = label, xgridvisible = true, ygridvisible = true,
                  xgridcolor = (T.palette.viewer_dim, 0.25), ygridcolor = (T.palette.viewer_dim, 0.25),
                  xticklabelsvisible = false, yticklabelsvisible = false)
        hlines!(ax, map((l, v) -> l / 25 * parse(Float64, v), level, vdiv); color = (T.palette.warn, 0.6),
                linestyle = :dash, linewidth = 1, visible = triggered)
        lines!(ax, shown; color = T.palette.highlight, linewidth = 1.6)
        function limits_from(td, vd)
            t, v = parse(Float64, td), parse(Float64, vd)
            ax.xticks = range(0, 10t; length = 11); ax.yticks = range(-4v, 4v; length = 9)
            limits!(ax, 0, 10t, -4v, 4v)
        end
        onany(limits_from, tdiv, vdiv)
        limits_from(tdiv[], vdiv[])
        deregister_interaction!(ax, :rectanglezoom)
        fig
    end
    si(v) = v >= 1 ? "$(fmtnum(v, 2)) " : v >= 1e-3 ? "$(fmtnum(1e3v, 1)) m" : "$(fmtnum(1e6v, 0)) µ"
    tb = DOM.div(
        DOM.button(map(r -> r ? icon(:pause) : icon(:play), running), map(r -> r ? "Stop" : "Run", running);
                   class = map(r -> r ? "tb on" : "tb", running), onclick = js"event => $(running).notify(!$(running).value)"),
        DOM.button(icon(:wave), "Trigger"; class = map(t -> t ? "tb on" : "tb", triggered),
                   onclick = js"event => $(triggered).notify(!$(triggered).value)"),
        DOM.span(; class = "sep"),
        DOM.span("Time/div"; class = "at-scope-lbl"), select(session, tdiv, [string(t) => si(t) * "s" for t in tdivs]; class = "at-scope-sel"),
        DOM.span("V/div"; class = "at-scope-lbl"), select(session, vdiv, [string(v) => si(v) * "V" for v in vdivs]; class = "at-scope-sel"),
        DOM.span(; class = "at-grow"),
        DOM.span("Level"; class = "at-scope-lbl"), DOM.div(slider(session, level, -100:1:100); style = "width: 120px");
        class = "at-toolbar")
    bar = DOM.div(DOM.span(DOM.span(; class = map(r -> r ? "at-status-dot pulse" : "at-status-dot off", running)), map(r -> r ? "Running" : "Stopped", running)),
                  DOM.span("Vpp ", DOM.b(map(m -> "$(si(m.vpp))V", meas))),
                  DOM.span("RMS ", DOM.b(map(m -> "$(si(m.rms))V", meas))),
                  DOM.span("Freq ", DOM.b(map(m -> isnan(m.f) ? "–" : m.f >= 1000 ? "$(fmtnum(m.f / 1000, 2)) kHz" : "$(fmtnum(m.f, 1)) Hz", meas)));
                  class = "at-vp-bar")
    return DOM.div(tb, figbox(fig; height, minheight = "240px"), bar; class = "at-viewport at-scope")
end

# --- wizard ------------------------------------------------------------------------------

"""
    WizardStep(title, content; subtitle = "", ready = Observable(true))

Step of a `wizard`: `content` is DOM (or a function returning DOM, called when the step is
shown); `ready` gates the Next button.
"""
struct WizardStep
    title::String
    subtitle::String
    content::Any
    ready::Observable{Bool}
end

WizardStep(title, content; subtitle = "", ready = Observable(true)) =
    WizardStep(string(title), string(subtitle), content, ready)

"""
    wizard(steps; step = Observable(1), reached = Observable(step[]), on_finish = () -> nothing,
           finish_label = "Finish")

Step-by-step assistant: a stepper (steps up to `reached` can be revisited), the current step's
content and Back/Next. Next is enabled while the step's `ready` is true; on the last step it
calls `on_finish`. Pass `step` and `reached` from `ctx.store` to keep the progress when the
page is rebuilt (e.g. on a theme switch).
"""
function wizard(steps::Vector{WizardStep}; step::Observable{Int} = Observable(1),
                reached::Observable{Int} = Observable(step[]), on_finish = () -> nothing, finish_label = "Finish")
    n = length(steps)
    on(s -> reached[] = Base.max(reached[], s), step)
    next, back, goto = Observable(false), Observable(false), Observable(0)
    on(next) do _
        k = step[]
        steps[k].ready[] || return
        k < n ? (step[] = k + 1) : on_finish()
    end
    on(_ -> step[] > 1 && (step[] -= 1), back)
    on(j -> 1 <= j <= reached[] && (step[] = j), goto)
    ready = Observable(steps[step[]].ready[])
    for (i, s) in enumerate(steps)
        on(r -> step[] == i && (ready[] = r), s.ready)
    end
    on(k -> ready[] = steps[k].ready[], step)
    stepper = map(step, reached) do cur, re
        DOM.div((DOM.div(DOM.div(i < re && i != cur ? "✓" : string(i); class = "num"),
                         DOM.div(DOM.div(s.title; class = "st"), DOM.div(s.subtitle; class = "ss"));
                         class = "at-step " * (i == cur ? "current" : i < re ? "done" : i > re ? "locked" : ""),
                         onclick = js"event => $(goto).notify($(i))") for (i, s) in enumerate(steps))...;
                class = "at-steps")
    end
    content = map(k -> (c = steps[k].content; c isa Function ? c() : c), step)
    footer = DOM.div(
        button("Back", back; ic = :back, disabled = map(==(1), step)),
        DOM.span(map(k -> "Step $k of $n", step); class = "at-muted at-grow", style = "text-align: center"),
        DOM.button(map(k -> k == n ? finish_label : "Next", step), icon(:arrow);
                   class = map(r -> r ? "at-btn primary" : "at-btn busy", ready), onclick = js"event => $(next).notify(true)");
        class = "at-wizard-foot")
    head = map(k -> DOM.div(DOM.span("$k. $(steps[k].title)"), map(r -> r ? chip("ready", "ok") : chip("open items", "warn"), ready);
                            class = "at-panel-head"), step)
    return DOM.div(DOM.div(stepper; class = "at-panel at-wizard-steps"),
                   DOM.div(head, DOM.div(content; class = "at-panel-body"), footer; class = "at-panel at-wizard-main");
                   class = "at-wizard")
end

# --- sortable list -----------------------------------------------------------------------

"""
    sortablelist(items::Observable{<:AbstractVector}, render; disabled = false)

List whose entries can be reordered by dragging the handle; `render(item)` gives the DOM of
an entry. Dropping writes the new order back into `items`.
"""
function sortablelist(items::Observable{<:AbstractVector}, render; disabled = false)
    moved = Observable([0, 0])
    on(moved) do (from, to)
        (from == to || from < 1 || to < 1) && return
        v = copy(items[]); x = popat!(v, from); insert!(v, to, x); items[] = v
    end
    drag = js"""event => {
        const handle = event.currentTarget, item = handle.closest('.at-sort-item'), list = item.parentElement;
        const all = () => Array.from(list.children);
        const from = all().indexOf(item);
        handle.setPointerCapture(event.pointerId);
        item.classList.add('dragging');
        const y0 = event.clientY; let to = from;
        const move = e => {
            item.style.transform = `translateY(${e.clientY - y0}px)`;
            const others = all().filter(el => el !== item);
            to = others.filter(el => { const r = el.getBoundingClientRect(); return e.clientY > r.top + r.height / 2; }).length;
            const h = item.offsetHeight + 6;
            all().forEach((el, i) => {
                if (el === item) return;
                const shiftUp = from < to && i > from && i <= to, shiftDown = to < from && i >= to && i < from;
                el.style.transform = shiftUp ? `translateY(-${h}px)` : shiftDown ? `translateY(${h}px)` : '';
            });
        };
        const up = () => {
            handle.removeEventListener('pointermove', move); handle.removeEventListener('pointerup', up);
            all().forEach(el => { el.style.transform = ''; el.classList.remove('dragging'); });
            $(moved).notify([from + 1, to + 1]);
        };
        handle.addEventListener('pointermove', move); handle.addEventListener('pointerup', up);
    }"""
    list = map(items) do xs
        DOM.div((DOM.div(DOM.span("⠿"; class = "at-sort-handle", onpointerdown = drag), DOM.div(render(x); class = "at-grow");
                         class = "at-sort-item") for x in xs)...; class = "at-sortable")
    end
    return disable(DOM.div(list), disabled)
end
