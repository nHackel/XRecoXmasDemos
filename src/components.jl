# UI building blocks. Widgets take the session where needed so that changes made from Julia
# (e.g. a click into an image that moves a slice) are pushed back into the HTML element.

"""
    logerrors(f)

Wraps an Observable callback so that exceptions are logged. Errors in callbacks triggered from
the browser are otherwise dropped silently by the message handler.
"""
logerrors(f) = (args...) -> try
    f(args...)
catch e
    @error "callback failed" exception = (e, catch_backtrace())
    nothing
end

"""
    detached(f)

Callback that runs `f` in its own task. Needed whenever a callback adds or removes Makie plots:
WGLMakie inserts a plot with a synchronous round trip to the browser, which deadlocks when the
callback itself runs inside the handler of a browser message.
"""
detached(f) = (args...) -> (@async logerrors(f)(args...); nothing)

# --- icons (24×24 stroke paths) --------------------------------------------------------

const ICON_PATHS = Dict(
    :measure  => ["M3 12h4l3-8 4 16 3-8h4"],
    :log      => ["M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"],
    :cube     => ["M21 16V8l-9-5-9 5v8l9 5 9-5z", "M3.3 7L12 12l8.7-5M12 22V12"],
    :wave     => ["M2 12c2-6 4-6 6 0s4 6 6 0 4-6 6 0 2 3 2 3"],
    :folder   => ["M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"],
    :compare  => ["M8 3v18M16 3v18", "M3 8h5M3 16h5M16 12h5"],
    :steps    => ["M9 6h11M9 12h11M9 18h11", "M4 6l1 1 2-2M4 12l1 1 2-2M4 18l1 1 2-2"],
    :camera   => ["M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z",
                  "M12 17a4 4 0 1 0 0-8 4 4 0 0 0 0 8z"],
    :gauge    => ["M12 14l4-4", "M3.3 19a10 10 0 1 1 17.4 0"],
    :play     => ["M6 4l14 8-14 8z"],
    :pause    => ["M7 4h3v16H7zM14 4h3v16h-3z"],
    :record   => ["M12 18a6 6 0 1 0 0-12 6 6 0 0 0 0 12z"],
    :stop     => ["M6 6h12v12H6z"],
    :snap     => ["M4 7V4h3M17 4h3v3M20 17v3h-3M7 20H4v-3", "M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z"],
    :check    => ["M5 12l5 5L20 7"],
    :x        => ["M6 6l12 12M18 6L6 18"],
    :warn     => ["M12 3l10 18H2z", "M12 10v4M12 17h.01"],
    :upload   => ["M12 16V4M6 10l6-6 6 6", "M4 20h16"],
    :file     => ["M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9z", "M14 3v6h6"],
    :user     => ["M20 21a8 8 0 0 0-16 0", "M12 13a5 5 0 1 0 0-10 5 5 0 0 0 0 10z"],
    :flask    => ["M9 3h6M10 3v6L4 19a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2L14 9V3"],
    :arrow    => ["M5 12h14M13 6l6 6-6 6"],
    :back     => ["M19 12H5M11 6l-6 6 6 6"],
    :grid     => ["M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z"],
    :report   => ["M9 17v-5M13 17V8M17 17v-3", "M3 3h18v18H3z"],
    :scan     => ["M3 12h18", "M3 6h18M3 18h18"],
    :sun      => ["M12 17a5 5 0 1 0 0-10 5 5 0 0 0 0 10z",
                  "M12 1v2M12 21v2M4.2 4.2l1.4 1.4M18.4 18.4l1.4 1.4M1 12h2M21 12h2M4.2 19.8l1.4-1.4M18.4 5.6l1.4-1.4"],
    :moon     => ["M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z"],
)

"""
    icon(name::Symbol)

Line icon as inline SVG in the current text color, e.g. `icon(:play)`. Available names are the
keys of `Atelier.ICON_PATHS`.
"""
icon(name::Symbol) = SVG.svg((SVG.path(; d) for d in ICON_PATHS[name])...;
    viewBox = "0 0 24 24", fill = "none", stroke = "currentColor",
    var"stroke-width" = "2", var"stroke-linecap" = "round", var"stroke-linejoin" = "round")

# --- images as data URIs ---------------------------------------------------------------

const COLORMAP_CACHE = Dict{Any, Vector{NTuple{3, UInt8}}}()

function colormap_lut(cmap)
    return get!(COLORMAP_CACHE, cmap) do
        cs = Makie.resample_cmap(Makie.to_colormap(cmap), 256)
        [(round(UInt8, 255 * clamp(Makie.Colors.red(c), 0, 1)),
          round(UInt8, 255 * clamp(Makie.Colors.green(c), 0, 1)),
          round(UInt8, 255 * clamp(Makie.Colors.blue(c), 0, 1))) for c in cs]
    end
end

"""
    bmp_datauri(img; colormap = :grays, crange = extrema(img))

24-bit BMP of `img[x, y]` (x to the right, y upwards, as Makie's heatmap) as a data URI.
BMP needs no compression library and every web engine displays it.
"""
function bmp_datauri(img::AbstractMatrix{<:Real}; colormap = :grays, crange = nothing)
    w, h = size(img)
    lo, hi = crange === nothing ? extrema(x for x in img if isfinite(x)) : crange
    lut = colormap_lut(colormap)
    rowbytes = (3w + 3) & ~3
    datasize = rowbytes * h
    io = IOBuffer()
    write(io, UInt8('B'), UInt8('M'), UInt32(54 + datasize), UInt32(0), UInt32(54))
    write(io, UInt32(40), Int32(w), Int32(h), UInt16(1), UInt16(24), UInt32(0), UInt32(datasize),
          Int32(2835), Int32(2835), UInt32(0), UInt32(0))
    pad = zeros(UInt8, rowbytes - 3w)
    scale = hi > lo ? 255 / (hi - lo) : 0.0
    for y in 1:h                      # BMP rows run bottom-up, like Makie's y axis
        for x in 1:w
            v = img[x, y]
            i = isfinite(v) ? clamp(round(Int, (v - lo) * scale), 0, 255) + 1 : 1
            r, g, b = lut[i]
            write(io, b, g, r)
        end
        write(io, pad)
    end
    return "data:image/bmp;base64," * base64encode(take!(io))
end

"""SVG markup as a data URI, for `DOM.img(src = …)`."""
svg_datauri(svg::AbstractString) = "data:image/svg+xml;base64," * base64encode(svg)

"""
    sparkline_uri(y; color, w = 200, h = 40, fill = true, ylims = extrema(y))

Light-weight line chart as an SVG data URI, for cards and tiles where a full Makie figure
would cost a WebGL context.
"""
function sparkline_uri(y::AbstractVector; color = "#4B5563", w = 200, h = 40, fill = true,
                       ylims = nothing, stroke = 1.6)
    n = length(y)
    lo, hi = ylims === nothing ? extrema(y) : ylims
    hi == lo && (hi = lo + 1)
    px(i) = round((i - 1) / max(n - 1, 1) * w; digits = 1)
    py(v) = round(h - 2 - (clamp(v, lo, hi) - lo) / (hi - lo) * (h - 4); digits = 1)
    pts = join(("$(px(i)),$(py(v))" for (i, v) in enumerate(y)), " ")
    area = fill ? """<polygon points="0,$h $pts $w,$h" fill="$color" fill-opacity="0.12"/>""" : ""
    return svg_datauri("""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $w $h" preserveAspectRatio="none">$area<polyline points="$pts" fill="none" stroke="$color" stroke-width="$stroke" vector-effect="non-scaling-stroke" stroke-linejoin="round"/></svg>""")
end

# --- layout ----------------------------------------------------------------------------

"""
    panel(title, children...; extra = nothing, class = "")

Card with a header line. `extra` is shown right-aligned in the header (text, an Observable or
DOM such as a button); wrap the content in `body` for the usual padding.
"""
panel(title, body...; extra = nothing, class = "") =
    DOM.div(DOM.div(DOM.span(title), extra === nothing ? DOM.span() : DOM.span(extra; class = "extra");
                    class = "at-panel-head"),
            body...; class = "at-panel $class")

"""Padded content area of a `panel`; `class = "tight"` or `"flush"` for less padding."""
body(children...; class = "") = DOM.div(children...; class = "at-panel-body $class")

"""
    field(label, children...; value, hint, help, error)

Labelled form row. `value` is shown right of the label, `hint` below the input. `help` is an
explanation shown as the tooltip of the row (the label is underlined dotted); prefer it to `hint`
for anything that is not needed at every glance. `error` is an `Observable{String}` (e.g. from
`validation`): while it is not empty, the message replaces the hint and the input is marked invalid.
"""
function field(label, children...; value = nothing, hint = nothing, help = nothing, error = nothing)
    lab = help === nothing ? DOM.span(label) : DOM.span(label; class = "at-has-help", title = help)
    head = DOM.div(lab, value === nothing ? DOM.span() : DOM.span(value; class = "at-field-value");
                   class = "at-field-label")
    hint_el = hint === nothing ? DOM.span() : DOM.div(hint; class = "at-field-hint")
    error === nothing && return DOM.div(head, children..., hint_el; class = "at-field")
    msg = map(e -> isempty(e) ? hint_el : DOM.div(e; class = "at-field-error"), error)
    return DOM.div(head, children..., msg; class = map(e -> isempty(e) ? "at-field" : "at-field invalid", error))
end

"""Key–value list from pairs or tuples, e.g. `kv([("Grid", "21³"), ("Averages", 10)])`."""
kv(pairs) = DOM.dl((x for (k, v) in pairs for x in (DOM.dt(k), DOM.dd(v)))...; class = "at-kv")

"""Small status label; `kind` is `"ok"`, `"warn"`, `"err"`, `"info"` or `"neutral"`."""
chip(text, kind = "neutral") = DOM.span(text; class = "at-chip $kind")

# --- rendering with the right session ----------------------------------------------------
#
# Bonito renders each page in a sub-session and closes it when the page is replaced; whatever
# a page registers with that sub-session (observables sent to the browser, `onjs` handlers) is
# released then. Registering with the session passed to the page instead would tie it to the
# window and keep it for good. Widgets that need a session therefore connect while they are
# rendered, with the session that renders them.

"""Node whose content is built when it is rendered, with the rendering session."""
struct OnRender
    build::Function                       # session -> DOM
end

Bonito.jsrender(session::Bonito.Session, x::OnRender) = Bonito.jsrender(session, x.build(session))

# --- inputs ----------------------------------------------------------------------------
#
# Contract for every input widget: the value lives in an Observable passed in by the caller;
# widgets whose value can change from Julia take the session first and push changes back;
# `disabled` (Bool or Observable{Bool}) greys the widget out and blocks pointer input.

"""
    disable(el, flag)

Grey out `el` and block pointer input while `flag` (Bool or `Observable{Bool}`) is true. The
built-in widgets route their `disabled` keyword here; own components can do the same.
"""
disable(el, flag::Bool) = flag ? DOM.div(el; class = "at-w at-disabled") : el
disable(el, flag::Observable{Bool}) = DOM.div(el; class = map(f -> f ? "at-w at-disabled" : "at-w", flag))

"""
    validation(check, value) -> Observable{String}

Error message for the current `value`: `check(v)` returns `nothing` (or `true`) when `v` is
valid, otherwise the message. Pass the result to `field(…; error)`, combine several with
`allvalid`.
"""
function validation(check, value::Observable)
    msg(v) = (r = check(v); r === nothing || r === true ? "" : string(r))
    return map(msg, value)
end

"""`Observable{Bool}` that is true while none of the given error messages is set."""
allvalid(errors::Observable{String}...) = map((es...) -> all(isempty, es), errors...)

"""
    button(label, clicked::Observable; class = "at-btn", ic = nothing, title = "", disabled = false)

Button that notifies `clicked` on every click. `class` adds a variant (`"at-btn primary"`,
`"at-btn action"`, `"at-btn danger"`, `"at-btn ghost"`, `"at-btn at-small"`, `"at-btn block"`), `ic` an icon.
"""
function button(label, clicked::Observable; class = "at-btn", ic = nothing, title = "", disabled = false)
    return disable(DOM.button(ic === nothing ? DOM.span() : icon(ic), label; class, title,
                              onclick = js"event => $(clicked).notify(true)"), disabled)
end

"""
    transport(running::Observable{Bool}, recording::Observable{Bool}; counter = nothing)

Tape-recorder controls for a live acquisition: ▶ Play starts (stays pressed while running),
■ Stop ends recording and running, ● Rec records (and starts playing if stopped, like Rec+Play on
a cassette deck); pressing Rec again ends the recording and keeps playing. `counter` is any
content shown next to the buttons, e.g. an Observable string with time and frame number.
"""
function transport(running::Observable{Bool}, recording::Observable{Bool}; counter = nothing)
    play = Observable(false); stop = Observable(false); rec = Observable(false)
    on(_ -> (running[] || (running[] = true)), play)
    on(stop) do _
        recording[] && (recording[] = false)
        running[] && (running[] = false)
    end
    on(rec) do _
        if recording[]
            recording[] = false
        else
            running[] || (running[] = true)
            recording[] = true
        end
    end
    btn(ic, label, clicked, cls) = DOM.button(icon(ic), DOM.span(label); class = cls, title = label,
                                              onclick = js"event => $(clicked).notify(true)")
    return DOM.div(
        DOM.div(btn(:play, "Play", play, map(r -> r ? "at-tp-btn play on" : "at-tp-btn play", running)),
                btn(:stop, "Stop", stop, map(r -> r ? "at-tp-btn" : "at-tp-btn on-stop", running)),
                btn(:record, "Rec", rec, map(r -> r ? "at-tp-btn rec on" : "at-tp-btn rec", recording));
                class = "at-tp-keys"),
        counter === nothing ? DOM.span() : DOM.div(counter; class = "at-tp-counter");
        class = "at-transport")
end

"""
    slider(session, value::Observable{Int}, range)

Range input bound both ways to `value`.
"""
function slider(session, value::Observable{<:Integer}, range; disabled = false)
    return OnRender() do s
        el = DOM.input(; type = "range", min = first(range), max = last(range), step = step(range),
                       value = value[],
                       oninput = js"event => $(value).notify(parseInt(event.target.value))")
        onjs(s, value, js"v => { const e = $(el); if (e && +e.value !== v) e.value = v; }")
        disable(el, disabled)
    end
end

"""
    range_slider(session, lo, hi, range)

Two-thumb slider for an interval `lo ≤ hi` (both `Observable{Int}`). Dragging the bar between the
thumbs moves the whole interval and keeps its width.
"""
function range_slider(session, lo::Observable{Int}, hi::Observable{Int}, range; disabled = false)
    a, b = first(range), last(range)
    pct(v) = round(100 * (v - a) / (b - a); digits = 2)
    fill = DOM.div(; class = "fill",
                   style = map((l, h) -> "left: $(pct(l))%; right: $(100 - pct(h))%", lo, hi))
    in_lo = DOM.input(; type = "range", min = a, max = b, step = step(range), value = lo[],
        oninput = js"""event => { const v = parseInt(event.target.value);
            const h = $(hi).value; if (v > h) { event.target.value = h; return; } $(lo).notify(v); }""")
    in_hi = DOM.input(; type = "range", min = a, max = b, step = step(range), value = hi[],
        oninput = js"""event => { const v = parseInt(event.target.value);
            const l = $(lo).value; if (v < l) { event.target.value = l; return; } $(hi).notify(v); }""")
    # the bar between the thumbs: drag to shift the interval (the thumbs stay on top of it)
    st = step(range)
    grip = DOM.div(; class = "grip",
                   style = map((l, h) -> "left: $(pct(l))%; right: $(100 - pct(h))%", lo, hi),
                   onpointerdown = js"""event => {
        const g = event.currentTarget, w = g.parentElement.getBoundingClientRect().width;
        const x0 = event.clientX, l0 = $(lo).value, h0 = $(hi).value;
        try { g.setPointerCapture(event.pointerId); } catch (_) {} g.classList.add("dragging");
        const move = e => {
            let d = Math.round((e.clientX - x0) / w * ($(b) - $(a)) / $(st)) * $(st);
            d = Math.max($(a) - l0, Math.min($(b) - h0, d));
            if (l0 + d !== $(lo).value) { if (d > 0) { $(hi).notify(h0 + d); $(lo).notify(l0 + d); }
                                          else { $(lo).notify(l0 + d); $(hi).notify(h0 + d); } }
        };
        const up = e => { try { g.releasePointerCapture(e.pointerId); } catch (_) {} g.classList.remove("dragging");
                          g.removeEventListener("pointermove", move); g.removeEventListener("pointerup", up); };
        g.addEventListener("pointermove", move); g.addEventListener("pointerup", up);
        event.preventDefault(); }""")
    return OnRender() do s
        onjs(s, lo, js"v => { const e = $(in_lo); if (e && +e.value !== v) e.value = v; }")
        onjs(s, hi, js"v => { const e = $(in_hi); if (e && +e.value !== v) e.value = v; }")
        disable(DOM.div(DOM.div(; class = "track"), fill, grip, in_lo, in_hi; class = "at-range2"), disabled)
    end
end

function select(value::Observable{String}, options; class = "at-input", disabled = false)
    opts = [DOM.option(label; value = v, selected = v == value[]) for (v, label) in options]
    return disable(DOM.select(opts...; class,
                              onchange = js"event => $(value).notify(event.target.value)"), disabled)
end

"""
    select(session, value::Observable{String}, options)

Drop-down bound both ways: changes of `value` from Julia also select the option in the page.
"""
function select(session, value::Observable{String}, options; class = "at-input", disabled = false)
    opts = [DOM.option(label; value = v, selected = v == value[]) for (v, label) in options]
    return OnRender() do s
        el = DOM.select(opts...; class, onchange = js"event => $(value).notify(event.target.value)")
        onjs(s, value, js"v => { const e = $(el); if (e && e.value !== v) e.value = v; }")
        disable(el, disabled)
    end
end

"""
    segmented(value::Observable{String}, options; block = false)

Mutually exclusive buttons; `options` is a list of `value => label`.
"""
function segmented(value::Observable{String}, options; block = false, disabled = false)
    btns = [DOM.button(label; class = map(x -> x == v ? "active" : "", value),
                       onclick = js"event => $(value).notify($(v))") for (v, label) in options]
    return disable(DOM.div(btns...; class = block ? "at-seg block" : "at-seg"), disabled)
end

"""On/off toggle bound to `value`; `help` is its tooltip."""
function switch(value::Observable{Bool}, label; disabled = false, help = "")
    return disable(DOM.div(DOM.span(label), DOM.span(; class = "knob"); title = help,
                           class = map(v -> v ? "at-switch on" : "at-switch", value),
                           onclick = js"event => $(value).notify(!$(value).value)"), disabled)
end

"""Single-line text field; `value` follows every keystroke."""
function textinput(value::Observable{String}; placeholder = "", class = "at-input", disabled = false)
    return disable(DOM.input(; type = "text", value = value[], placeholder, class,
                             oninput = js"event => $(value).notify(event.target.value)"), disabled)
end

"""Horizontal progress bar for a fraction between 0 and 1."""
function progressbar(fraction::Observable{<:Real})
    return DOM.div(DOM.div(; style = map(p -> "width: $(round(100p; digits = 1))%", fraction));
                   class = "at-progress")
end

"""
    figbox(fig; height)

Makie figure that follows the width of its container and the given CSS `height`, so views
adapt to the window size.
"""
function figbox(fig; height = "calc(100vh - var(--chrome-h) - 106px)", minheight = "360px")
    return OnRender() do s
        # WGLMakie keeps polling a figure until its scene is closed, which it learns from the
        # rendering session's `on_close`. Bonito removes WGLMakie's session-bound listener when
        # it detaches the session of a replaced page, so the scene would stay open and the
        # figure would be polled and kept forever. A plain listener survives the detach.
        on(s.on_close) do closed
            closed && (Makie.get_scene(fig).events.window_open[] = false)
        end
        WORKLOAD_FIGURES[] === nothing || push!(WORKLOAD_FIGURES[], fig)
        DOM.div(WGLMakie.WithConfig(fig; resize_to = :parent);
                style = "width: 100%; height: $height; min-height: $minheight; position: relative;")
    end
end
