# Widgets for collections and space: data table, tree, accordion, splitter, context menu.

# --- data table --------------------------------------------------------------------------

"""
    Column(label, get; format = string, align = :left, sortable = true, width = nothing)

Column of a `datatable`: `get(row)` gives the cell value (used for sorting), `format(value)`
its text (used for display and filtering).
"""
struct Column
    label::String
    get::Function
    format::Function
    align::Symbol
    sortable::Bool
    width::Union{Nothing, String}
end

Column(label, get; format = string, align = :left, sortable = true, width = nothing) =
    Column(label, get, format, align, sortable, width === nothing ? nothing : css_len(width))

"""
    datatable(rows::Observable{<:AbstractVector}, columns::Vector{Column};
              selected = Observable{Any}(nothing), searchable = true, limit = 500,
              height = "420px", empty = "No rows.", menu_items = nothing, disabled = false)

Table over `rows` (any objects) with sorting by clicking a header, a search field that filters
on the displayed text, and row selection into `selected` (the row object, `nothing` for none).
At most `limit` rows are rendered; the footer says how many match. `menu_items(row)` returns
context-menu items (as for `menu`) for a right click on a row.
"""
function datatable(rows::Observable{<:AbstractVector}, columns::Vector{Column};
                   selected::Observable = Observable{Any}(nothing), searchable = true, limit = 500,
                   height = "420px", empty = "No rows.", menu_items = nothing, disabled = false)
    sortcol = Observable(0)
    desc = Observable(false)
    query = Observable("")
    clicked = Observable(0)
    sortby = Observable(0)
    on(sortby) do j
        if sortcol[] == j
            desc[] = !desc[]
        else
            sortcol[] = j; desc[] = false
        end
    end
    view = map(rows, sortcol, desc, query) do rs, j, d, q
        idx = collect(eachindex(rs))
        if !isempty(q)
            ql = lowercase(q)
            filter!(i -> any(c -> occursin(ql, lowercase(c.format(c.get(rs[i])))), columns), idx)
        end
        if j > 0
            key(i) = columns[j].get(rs[i])
            sort!(idx; by = key, rev = d, lt = (a, b) -> isless(a, b))
        end
        return idx
    end
    on(clicked) do k
        rs = rows[]
        selected[] = 1 <= k <= length(rs) ? rs[k] : nothing
    end
    header(j, d) =
        DOM.tr((DOM.th(c.label, c.sortable ? DOM.span(i == j ? (d ? " ▼" : " ▲") : ""; class = "at-sort") : DOM.span();
                       class = (c.sortable ? "sortable " : "") * "al-$(c.align)",
                       style = c.width === nothing ? "" : "width: $(c.width)",
                       onclick = c.sortable ? js"event => $(sortby).notify($(i))" : js"event => {}")
                for (i, c) in enumerate(columns))...)
    function tablerow(rs, i, sel)
        r = rs[i]
        cells = Any[DOM.td(c.format(c.get(r)); class = "al-$(c.align)") for c in columns]
        cls = r === sel ? "click sel" : "click"
        select_row = js"event => $(clicked).notify($(i))"
        menu_items === nothing && return DOM.tr(cells...; class = cls, onclick = select_row)
        list, show = context_parts(menu_items(r))
        cells[1] = DOM.td(c1_text(columns, r), list; class = "al-$(columns[1].align)")
        # A right click leaves the selection alone: selecting re-renders the table and would
        # remove the menu that is just opening.
        return DOM.tr(cells...; class = cls, onclick = select_row, oncontextmenu = show)
    end
    # The whole table is one rendered block: a reactive wrapper inside <table> would be invalid HTML.
    table = map(view, selected, sortcol, desc) do idx, sel, j, d
        rs = rows[]
        body = isempty(idx) ? [DOM.tr(DOM.td(empty; colspan = length(columns), class = "at-empty-row"))] :
                              [tablerow(rs, i, sel) for i in first(idx, limit)]
        DOM.table(DOM.thead(header(j, d)), DOM.tbody(body...); class = "at-data at-table")
    end
    footer = map((idx, rs) -> length(idx) == length(rs) ? "$(length(rs)) rows" :
                              "$(length(idx)) of $(length(rs)) rows" * (length(idx) > limit ? ", first $limit shown" : ""),
                 view, rows)
    search = searchable ? DOM.div(textinput(query; placeholder = "Search …"); class = "at-table-search") : DOM.span()
    scroll = DOM.div(table; class = "at-table-scroll", style = "max-height: $(css_len(height))")
    return disable(DOM.div(search, scroll, DOM.div(footer; class = "at-table-foot"); class = "at-datatable"), disabled)
end

# --- tree --------------------------------------------------------------------------------

"""
    TreeNode(id, label; icon = nothing, badge = nothing, children = TreeNode[])

Node of a `tree`; `badge` is shown right-aligned (e.g. a count).
"""
struct TreeNode
    id::String
    label::String
    icon::Union{Nothing, Symbol}
    badge::Any
    children::Vector{TreeNode}
end

TreeNode(id, label; icon = nothing, badge = nothing, children = TreeNode[]) =
    TreeNode(string(id), string(label), icon, badge, collect(TreeNode, children))

"""
    tree(nodes, selected::Observable{String}; collapsed = String[], disabled = false)

Expandable tree; clicking a node sets `selected` to its id. Nodes whose ids are in
`collapsed` start closed. Expanding and collapsing happens in the page only.
"""
function tree(nodes::AbstractVector{TreeNode}, selected::Observable{String}; collapsed = String[], disabled = false)
    function node(n::TreeNode, depth)
        leaf = isempty(n.children)
        caret = leaf ? DOM.span(; class = "at-caret-sp") :
            DOM.span("▾"; class = "at-tcaret",
                     onclick = js"event => { event.stopPropagation(); event.currentTarget.closest('.at-tnode').classList.toggle('closed'); }")
        rowel = DOM.div(caret, n.icon === nothing ? DOM.span() : icon(n.icon), DOM.span(n.label; class = "at-tlabel"),
                        n.badge === nothing ? DOM.span() : DOM.span(string(n.badge); class = "at-tbadge");
                        class = map(s -> s == n.id ? "at-trow sel" : "at-trow", selected),
                        style = "padding-left: $(8 + 16depth)px",
                        onclick = js"event => $(selected).notify($(n.id))")
        kids = leaf ? DOM.span() : DOM.div((node(c, depth + 1) for c in n.children)...; class = "at-tkids")
        return DOM.div(rowel, kids; class = n.id in collapsed ? "at-tnode closed" : "at-tnode")
    end
    return disable(DOM.div((node(n, 0) for n in nodes)...; class = "at-tree"), disabled)
end

# --- accordion ---------------------------------------------------------------------------

"""
    accordion(items; exclusive = false, open = String[])

Collapsible sections over `items`, a list of `title => content`. With `exclusive`, opening one
closes the others. Titles in `open` start expanded.
"""
function accordion(items; exclusive = false, open = String[])
    group = "at-acc-" * string(rand(UInt32); base = 16)
    secs = map(items) do (title, content)
        attrs = (; (exclusive ? (name = group,) : (;))..., (title in open ? (open = true,) : (;))...)
        DOM.details(DOM.summary(DOM.span(title), DOM.span("▾"; class = "at-acc-caret")),
                    DOM.div(content; class = "at-acc-body"); class = "at-acc", attrs...)
    end
    return DOM.div(secs...; class = "at-accordion")
end

# --- splitter ----------------------------------------------------------------------------

"""
    splitter(first, second; direction = :horizontal, initial = 0.5, min = 120, height = "100%")

Two panes with a draggable divider; `direction = :horizontal` puts them side by side,
`:vertical` on top of each other. `initial` is the share of the first pane, `min` the minimum
size of each pane in pixels. Makie figures in a pane (`figbox`) follow its size.
"""
function splitter(a, b; direction = :horizontal, initial = 0.5, min = 120, height = "100%")
    horiz = direction == :horizontal
    pct = round(100 * initial; digits = 2)
    drag = js"""event => {
        const g = event.currentTarget, box = g.parentElement, first = box.children[0];
        const horiz = $(horiz), min = $(min);
        g.setPointerCapture(event.pointerId); box.classList.add('dragging');
        const move = e => {
            const r = box.getBoundingClientRect();
            const total = horiz ? r.width : r.height, pos = horiz ? e.clientX - r.left : e.clientY - r.top;
            const p = Math.max(min, Math.min(total - min - 6, pos));
            first.style.flexBasis = (100 * p / total) + '%';
            window.dispatchEvent(new Event('resize'));
        };
        const up = () => { g.removeEventListener('pointermove', move); g.removeEventListener('pointerup', up);
                           box.classList.remove('dragging'); };
        g.addEventListener('pointermove', move); g.addEventListener('pointerup', up);
    }"""
    return DOM.div(DOM.div(a; class = "at-pane1", style = "flex-basis: $(pct)%"),
                   DOM.div(; class = "at-gutter", onpointerdown = drag),
                   DOM.div(b; class = "at-pane2");
                   class = horiz ? "at-split h" : "at-split v", style = "height: $(css_len(height))")
end

# --- context menu ------------------------------------------------------------------------

c1_text(columns, r) = columns[1].format(columns[1].get(r))

"""Hidden menu list and the JS handler that opens it at the pointer of a contextmenu event."""
function context_parts(items)
    list = DOM.div(menu_entries(items)...; class = "at-menu-list at-ctx")
    show = js"""event => {
        event.preventDefault();
        document.querySelectorAll('.at-ctx.open').forEach(m => m.classList.remove('open'));
        const m = event.currentTarget.querySelector('.at-ctx');
        m.style.left = event.clientX + 'px'; m.style.top = event.clientY + 'px'; m.classList.add('open');
        const close = e => { if (e.type === 'keydown' && e.key !== 'Escape') return;
            m.classList.remove('open'); document.removeEventListener('pointerdown', close, true);
            document.removeEventListener('keydown', close, true); };
        setTimeout(() => { document.addEventListener('pointerdown', e => { if (!m.contains(e.target)) close(e); }, { capture: true, once: true });
                           document.addEventListener('keydown', close, true); }, 0);
    }"""
    return list, show
end

"""
    contextmenu(el, items)

Show a menu at the pointer when `el` is right-clicked. `items` as for `menu`.
"""
function contextmenu(el, items)
    list, show = context_parts(items)
    return DOM.span(el, list; class = "at-ctx-host", oncontextmenu = show)
end
