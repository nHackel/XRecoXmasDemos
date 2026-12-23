# Layout helpers and further widgets. Same conventions as components.jl: values live in
# Observables, and widgets whose value can change from Julia take the session to push it back.

# --- layout ------------------------------------------------------------------------------

css_len(x::Real) = "$(x)px"
css_len(x::AbstractString) = x

"""Children side by side; `align` is a CSS `align-items` value."""
row(children...; gap = 12, align = "center", wrap = false, class = "") =
    DOM.div(children...; class = "at-row $class",
            style = "gap: $(css_len(gap)); align-items: $align; flex-wrap: $(wrap ? "wrap" : "nowrap")")

"""Children stacked vertically."""
column(children...; gap = 12, class = "") =
    DOM.div(children...; class = "at-col $class", style = "gap: $(css_len(gap))")

"""
    grid(children...; cols = nothing, minwidth = 220, gap = 16)

Grid with `cols` equal columns, or as many columns of at least `minwidth` as fit.
"""
function grid(children...; cols = nothing, minwidth = 220, gap = 16, class = "")
    tmpl = cols === nothing ? "repeat(auto-fill, minmax($(css_len(minwidth)), 1fr))" : "repeat($cols, minmax(0, 1fr))"
    return DOM.div(children...; class = "at-grid $class",
                   style = "grid-template-columns: $tmpl; gap: $(css_len(gap))")
end

# --- choice widgets ----------------------------------------------------------------------

"""Checkbox bound to `value`."""
function checkbox(value::Observable{Bool}, label; disabled = false)
    return disable(DOM.label(DOM.span(DOM.span("✓"); class = "at-box"), DOM.span(label);
                     class = map(v -> v ? "at-check on" : "at-check", value),
                     onclick = js"event => { event.preventDefault(); $(value).notify(!$(value).value); }"), disabled)
end

"""
    radio(value::Observable{String}, options; inline = false)

Radio group; `options` is a list of `value => label`.
"""
function radio(value::Observable{String}, options; inline = false, disabled = false)
    items = [DOM.label(DOM.span(; class = "at-dot"), DOM.span(label);
                       class = map(x -> x == v ? "at-radio on" : "at-radio", value),
                       onclick = js"event => { event.preventDefault(); $(value).notify($(v)); }")
             for (v, label) in options]
    return disable(DOM.div(items...; class = inline ? "at-radios inline" : "at-radios"), disabled)
end

"""
    numberinput(session, value::Observable{<:Real}; min, max, step = 1, unit = "", digits)

Number field with − / + buttons and an optional unit. Values are clamped to `min:max` and
rounded to `step`; typing commits on Enter or when the field loses focus.
"""
function numberinput(session, value::Observable{T}; min = -Inf, max = Inf, step = one(T),
                     unit = "", disabled = false, digits = T <: Integer ? 0 : Base.max(0, -floor(Int, log10(step)))) where {T <: Real}
    fmtv(v) = T <: Integer ? string(v) : string(round(v; digits))
    clampv(v) = T(clamp(round(v / step) * step, min, max))
    commit = Observable("")
    on(commit) do s
        v = tryparse(Float64, replace(s, ',' => '.'))
        v === nothing ? notify(value) : (value[] = clampv(v))
    end
    dec, inc = Observable(false), Observable(false)
    on(_ -> (value[] = clampv(value[] - step)), dec)
    on(_ -> (value[] = clampv(value[] + step)), inc)
    el = DOM.input(; type = "text", inputmode = "decimal", value = fmtv(value[]), class = "at-num-field",
                   onchange = js"event => $(commit).notify(event.target.value)",
                   onkeydown = js"""event => {
                       if (event.key === 'ArrowUp') { event.preventDefault(); $(inc).notify(true); }
                       if (event.key === 'ArrowDown') { event.preventDefault(); $(dec).notify(true); } }""")
    shown = map(fmtv, value)
    return OnRender() do s
        onjs(s, shown, js"s => { const e = $(el); if (e) e.value = s; }")
        disable(DOM.div(DOM.button("−"; class = "at-num-btn", onclick = js"event => $(dec).notify(true)"),
                        el,
                        isempty(unit) ? DOM.span() : DOM.span(unit; class = "at-num-unit"),
                        DOM.button("+"; class = "at-num-btn", onclick = js"event => $(inc).notify(true)");
                        class = "at-num"), disabled)
    end
end

# --- containers --------------------------------------------------------------------------

"""
    tabs(items; selected = Observable(first label))

Tab bar over `items`, a list of `label => content`. All panes stay in the page and are only
hidden, so Makie figures in inactive tabs keep their state.
"""
function tabs(items; selected::Observable{String} = Observable(string(first(first(items)))))
    bar = DOM.div((DOM.button(label; class = map(s -> s == label ? "at-tab active" : "at-tab", selected),
                              onclick = js"event => $(selected).notify($(label))") for (label, _) in items)...;
                  class = "at-tabbar")
    panes = (DOM.div(content; class = map(s -> s == label ? "at-pane" : "at-pane hidden", selected))
             for (label, content) in items)
    return DOM.div(bar, panes...; class = "at-tabs")
end

"""
    modal(open::Observable{Bool}, title, content...; actions = nothing, width = 520)

Dialog over the page while `open` is true; closes with ×, a click on the backdrop or Escape
(handled by the app shell).
"""
function modal(open::Observable{Bool}, title, content...; actions = nothing, width = 520)
    close = js"event => { if (event.target === event.currentTarget) $(open).notify(false); }"
    return DOM.div(
        DOM.div(
            DOM.div(DOM.span(title), DOM.button("×"; class = "at-x", onclick = js"event => $(open).notify(false)");
                    class = "at-modal-head"),
            DOM.div(content...; class = "at-modal-body"),
            actions === nothing ? DOM.span() : DOM.div(actions; class = "at-modal-foot");
            class = "at-modal", style = "width: min($(css_len(width)), calc(100vw - 48px))");
        class = map(o -> o ? "at-backdrop open" : "at-backdrop", open), onclick = close)
end

"""Hover hint for `el`."""
hovertip(el, text; placement = "top") =
    DOM.span(el; class = "at-tip $placement", var"data-tip" = text)

# --- notifications -----------------------------------------------------------------------

"""
Queue of short notifications. Render it once with `toast_area(t)`, then call
`toast!(t, message; kind = "info")` from anywhere, e.g. inside a callback.
"""
struct Toasts
    items::Observable{Vector{Tuple{Int, String, String}}}    # id, kind, message
    next::Ref{Int}
end
Toasts() = Toasts(Observable(Tuple{Int, String, String}[]), Ref(0))

"""Show `message` for `seconds`; `kind` is one of `info`, `ok`, `warn`, `err`."""
function toast!(t::Toasts, message; kind = "info", seconds = 4)
    id = (t.next[] += 1)
    t.items[] = [t.items[]; (id, kind, string(message))]
    @async (sleep(seconds); t.items[] = filter(x -> x[1] != id, t.items[]))
    return nothing
end

"""Where the notifications of `t` appear; place it once in the page."""
toast_area(t::Toasts) = DOM.div(map(t.items) do xs
    DOM.div((DOM.div(msg; class = "at-toast $kind") for (_, kind, msg) in xs)...)
end; class = "at-toasts")
