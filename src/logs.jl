# Log capture and display: a logger that keeps the recent messages of all packages for the UI (and
# optionally appends them to a file), a log view, and the status-bar badge of `AtelierApp(; log)`.

"""One captured log message."""
struct LogEntry
    time::DateTime
    level::Logging.LogLevel
    source::String          # module that logged
    message::String         # message, keyword values and the first lines of an exception
    location::String        # file:line
end

"""
    LogBuffer(; capacity = 500, file = nothing)

The most recent `capacity` log messages, filled by [`capture_logs!`](@ref) from any task or
thread. `file` (a path or `nothing`) receives every message as one line. Views poll `version`.
"""
mutable struct LogBuffer
    entries::Vector{LogEntry}
    capacity::Int
    file::Union{Nothing, String}
    lock::ReentrantLock
    version::Threads.Atomic{Int}
    warnings::Int
    errors::Int
end
LogBuffer(; capacity = 500, file = nothing) =
    LogBuffer(LogEntry[], capacity, file === nothing ? nothing : String(file), ReentrantLock(), Threads.Atomic{Int}(0), 0, 0)

function Base.push!(b::LogBuffer, e::LogEntry)
    lock(b.lock) do
        push!(b.entries, e)
        length(b.entries) > b.capacity && deleteat!(b.entries, 1:length(b.entries) - b.capacity)
        e.level >= Logging.Error ? (b.errors += 1) : e.level >= Logging.Warn && (b.warnings += 1)
        if b.file !== nothing
            try
                mkpath(dirname(b.file))
                open(io -> println(io, Dates.format(e.time, "yyyy-mm-dd HH:MM:SS.sss"), " ", levelname(e.level), " ",
                                   e.source, ": ", replace(e.message, '\n' => " | "), " (", e.location, ")"), b.file, "a")
            catch
            end
        end
    end
    Threads.atomic_add!(b.version, 1)
    return b
end

"Copy of the entries and the warning and error counts."
snapshot(b::LogBuffer) = lock(() -> (copy(b.entries), b.warnings, b.errors), b.lock)

"Forget all entries and reset the counts."
function Base.empty!(b::LogBuffer)
    lock(() -> (empty!(b.entries); b.warnings = 0; b.errors = 0), b.lock)
    Threads.atomic_add!(b.version, 1)
    return b
end

levelname(l) = l >= Logging.Error ? "ERROR" : l >= Logging.Warn ? "WARN" : l >= Logging.Info ? "INFO" : "DEBUG"

# Keeps messages at `level` and above in the buffer and passes every message on to `next`.
struct BufferLogger <: Logging.AbstractLogger
    buffer::LogBuffer
    level::Logging.LogLevel
    next::Logging.AbstractLogger
end
Logging.min_enabled_level(l::BufferLogger) = min(l.level, Logging.min_enabled_level(l.next))
Logging.shouldlog(l::BufferLogger, args...) = true
Logging.catch_exceptions(l::BufferLogger) = true
function Logging.handle_message(l::BufferLogger, level, message, _module, group, id, file, line; kwargs...)
    if level >= l.level
        text = string(message)
        for (k, v) in kwargs
            k === :maxlog && continue
            text *= "\n" * (k === :exception ? first(sprint(showerror, v isa Tuple ? v[1] : v), 400) : "$k = $(repr(v; context = :limit => true))")
        end
        push!(l.buffer, LogEntry(now(), level, string(something(_module, "?")), text, "$(something(file, "?")):$(something(line, 0))"))
    end
    Logging.shouldlog(l.next, level, _module, group, id) && level >= Logging.min_enabled_level(l.next) &&
        Logging.handle_message(l.next, level, message, _module, group, id, file, line; kwargs...)
    return nothing
end

"""
    capture_logs!(buffer; level = Logging.Info)

Make the global logger keep messages at `level` and above in `buffer`; they still reach the
previous logger (the REPL). Calling it again replaces the earlier capture.
"""
function capture_logs!(buffer::LogBuffer; level = Logging.Info)
    prev = Logging.global_logger()
    prev isa BufferLogger && (prev = prev.next)
    Logging.global_logger(BufferLogger(buffer, level, prev))
    return buffer
end

const LEVEL_CLASS = Dict("ERROR" => "error", "WARN" => "warn", "INFO" => "info", "DEBUG" => "debug")

"""
    logview(session, ctx, buffer; height = "40vh")

Table of the captured messages, newest first, with a level filter and a clear button.
"""
function logview(session, ctx, buffer::LogBuffer; height = "40vh")
    rows = Observable(LogEntry[])
    filter_ = Observable("all")
    seen = Ref(-1)
    refresh() = (rows[] = reverse(snapshot(buffer)[1]); seen[] = buffer.version[])
    live_loop(session, ctx, 0.5) do
        buffer.version[] == seen[] || refresh()
    end
    clear = Observable(false)
    on(_ -> (empty!(buffer); refresh()), clear)
    shown = map((rs, f) -> f == "all" ? rs : f == "warn" ? [r for r in rs if r.level >= Logging.Warn] :
                                                           [r for r in rs if r.level >= Logging.Error], rows, filter_)
    list = map(shown) do rs
        isempty(rs) && return DOM.div("No messages."; class = "at-muted", style = "padding: 8px")
        DOM.div((DOM.div(DOM.span(Dates.format(r.time, "HH:MM:SS"); class = "t"),
                         DOM.span(levelname(r.level); class = "lv"),
                         DOM.span(r.source; class = "src"),
                         DOM.span(r.message; class = "msg", title = r.location);
                         class = "at-log-row " * LEVEL_CLASS[levelname(r.level)]) for r in rs)...)
    end
    head = DOM.div(segmented(filter_, ["all" => "All", "warn" => "Warnings", "error" => "Errors"]),
                   button("Clear", clear); class = "at-log-head")
    return DOM.div(head, DOM.div(list; class = "at-log-list", style = "max-height: $height"); class = "at-log")
end

# Status-bar badge with the warning and error counts; a click opens the log in a drawer.
function log_badge(session, ctx, buffer::LogBuffer)
    counts = Observable((0, 0))
    open_ = Observable(false)
    seen = Ref(-1)
    live_loop(session, ctx, 0.5) do
        v = buffer.version[]
        v == seen[] && return
        seen[] = v
        _, w, e = snapshot(buffer)
        counts[] == (w, e) || (counts[] = (w, e))
    end
    badge = DOM.button(map(c -> c[2] > 0 ? "✕ $(c[2]) · ⚠ $(c[1])" : c[1] > 0 ? "⚠ $(c[1])" : "Log", counts);
                       class = map(c -> c[2] > 0 ? "at-log-badge error" : c[1] > 0 ? "at-log-badge warn" : "at-log-badge", counts),
                       title = "messages of the application (click: show)",
                       onclick = js"event => $(open_).notify(!$(open_).value)")
    drawer = DOM.div(DOM.div(DOM.b("Log"), DOM.button("×"; class = "at-x", onclick = js"event => $(open_).notify(false)");
                             class = "at-log-drawer-head"),
                     logview(session, ctx, buffer);
                     class = map(o -> o ? "at-log-drawer open" : "at-log-drawer", open_))
    return DOM.span(badge, drawer)
end
