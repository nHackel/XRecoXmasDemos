# Screencasts of a native window for tutorials and documentation. Electron's main process captures
# the window into a folder of frames (it keeps capturing while Julia is busy); a script adds timed
# captions and pointer moves and clicks; `render_screencast` puts the frames on a stage (background,
# window frame, optionally a terminal typing the start command) and encodes an MP4 with ffmpeg.

using FFMPEG_jll: FFMPEG_jll

const SCREENCAST_DIR = joinpath(@__DIR__, "..", "assets", "screencast")

"""
    screencast_capture_js(window_id, folder; fps = 15, key = "default")

The JavaScript that starts capturing window `window_id` into `folder`, to be run in Electron's main
process (`run(app, js)`); it evaluates to the start time in ms since the epoch. Frames are named
`<ms since the start>_<width>x<height>.jpg` (content size in CSS pixels), the format
[`render_screencast`](@ref) reads. Use it directly to record a window opened before Atelier can be
loaded, e.g. a splash screen; else [`start_screencast`](@ref) does it.
"""
function screencast_capture_js(window_id::Integer, folder::AbstractString; fps = 15, key = "default")
    js = read(joinpath(SCREENCAST_DIR, "capture.js"), String)
    js = replace(js, "WINDOW_ID" => string(window_id), "FOLDER" => repr(String(folder)),
                 "INTERVAL_MS" => string(round(Int, 1000 / fps)), "KEY" => repr(String(key)))
    return js
end

"""
A screencast being recorded: the window, the folder of frames, the start time (ms since the epoch,
the clock of the frames) and the timed events (captions, pointer moves, clicks).
"""
mutable struct Screencast
    window::Electron.Window
    folder::String
    t0::Float64
    key::String
    events::Vector{NamedTuple}
end

"""
    start_screencast(win::Electron.Window; folder = mktempdir(), fps = 15) -> Screencast

Start capturing the native window `win` (e.g. `Electron.windows(app)[1]`, or the `window` passed to
[`run_window`](@ref)). Add [`caption!`](@ref), [`pointer!`](@ref) and [`click!`](@ref) while it
runs, stop it with [`stop_screencast!`](@ref) and make a video with [`render_screencast`](@ref).
"""
function start_screencast(win::Electron.Window; folder = mktempdir(), fps = 15)
    mkpath(folder)
    key = string(rand(UInt32); base = 16)
    t0 = run(win.app, screencast_capture_js(win.id, folder; fps, key))
    return Screencast(win, String(folder), Float64(t0), key, NamedTuple[])
end

"""Stop capturing; the frames stay in `sc.folder`."""
function stop_screencast!(sc::Screencast)
    run(sc.window.app, "{ const s = (globalThis.__atelierScreencasts || {})[$(repr(sc.key))];
                          if (s) clearInterval(s.timer); null; }")
    return sc
end

"Milliseconds since the start of the screencast, on the clock of its frames."
screencast_time(sc::Screencast) = time() * 1000 - sc.t0

"""
    caption!(sc, text)
    caption!(sc, nothing)

Show `text` below the window from now on (replacing a caption shown); `nothing` hides it.
"""
function caption!(sc::Screencast, text)
    push!(sc.events, (kind = :caption, t = screencast_time(sc), text = text === nothing ? "" : String(text)))
    return sc
end

"""Find the element `target` in the window and return its centre in CSS pixels (or `nothing`).
`target` is a CSS selector (starting with one of `#.[`) or a visible text, title or label; the
element is marked for a following click."""
function locate(win::Electron.Window, target::AbstractString)
    js = """(() => {
      const q = $(repr(String(target)));
      let el = null;
      if ("#.[".includes(q[0])) el = document.querySelector(q);
      else {
        const hits = [...document.querySelectorAll("body *")].filter(e => {
          const r = e.getBoundingClientRect();
          if (r.width === 0 || r.height === 0) return false;
          const title = (e.getAttribute("title") || "").split(" (")[0];
          return title === q || e.getAttribute("aria-label") === q || (e.innerText || "").trim() === q;
        });
        hits.sort((a, b) => { const ra = a.getBoundingClientRect(), rb = b.getBoundingClientRect();
                              return ra.width * ra.height - rb.width * rb.height; });
        el = hits[0] || null;
      }
      window.__atelierTarget = el;
      if (!el) return null;
      el.scrollIntoView({ block: "nearest" });
      const r = el.getBoundingClientRect();
      return [r.left + r.width / 2, r.top + r.height / 2];
    })()"""
    p = run(win, js)
    return p === nothing ? nothing : (Float64(p[1]), Float64(p[2]))
end

"""
    pointer!(sc, target; duration = 0.7)

Move the pointer to the element `target` (a CSS selector or a visible text, title or label, see
[`click!`](@ref)) or to a point `(x, y)` in CSS pixels of the window; waits `duration` seconds, the
time of the move.
"""
function pointer!(sc::Screencast, target; duration = 0.7)
    p = target isa AbstractString ? locate(sc.window, target) : (Float64(target[1]), Float64(target[2]))
    p === nothing && error("screencast: no element $(repr(target)) in the window")
    push!(sc.events, (kind = :pointer, t = screencast_time(sc), x = p[1], y = p[2], duration = Float64(duration)))
    sleep(duration)
    return sc
end

"""
    click!(sc, target; duration = 0.7, after = 0.4)

Move the pointer to `target` and click it, then wait `after` seconds. `target` is a CSS selector
(starting with `#`, `.` or `[`) or the visible text, title or label of an element, e.g. a button's
text or the name of a page in the navigation.
"""
function click!(sc::Screencast, target; duration = 0.7, after = 0.4)
    pointer!(sc, target; duration)
    push!(sc.events, (kind = :click, t = screencast_time(sc)))
    target isa AbstractString && run(sc.window, "{ const e = window.__atelierTarget; if (e) e.click(); null; }")
    sleep(after)
    return sc
end

# --- rendering ------------------------------------------------------------------------------

"""Frames of a folder as (ms, width, height, file), in time order."""
function screencast_frames(folder::AbstractString)
    frames = Tuple{Int,Int,Int,String}[]
    for f in readdir(folder)
        m = match(r"^(\d+)_(\d+)x(\d+)\.jpg$", f)
        m === nothing || push!(frames, (parse(Int, m[1]), parse(Int, m[2]), parse(Int, m[3]), joinpath(folder, f)))
    end
    return sort!(frames)
end

smoothstep(x) = (x = clamp(x, 0, 1); x * x * (3 - 2x))

"""
The state of every frame of the video: what the stage shows at `k / fps` seconds. `frames` as from
`screencast_frames`, `events` as recorded (times on the clock of the frames). An intro (`command`
not `nothing`) shows a terminal typing it before the first frame appears.
"""
function screencast_states(frames, events; fps = 15, command = nothing, hold = 1.0)
    isempty(frames) && error("screencast: no frames")
    times = first.(frames)
    typing = command === nothing ? 0.0 : 0.5 + 0.13 * length(command)
    intro = command === nothing ? 0.0 : typing + 0.8
    # recording time (ms) shown at video time t
    offset = command === nothing ? times[1] : 0
    rec(t) = (t - intro) * 1000 + offset
    lastevent = isempty(events) ? 0.0 : maximum(e.t + 1000 * get(e, :duration, 0.0) for e in events)
    total = (max(times[end], lastevent) - offset) / 1000 + intro + hold
    captions = filter(e -> e.kind === :caption, events)
    moves = filter(e -> e.kind === :pointer, events)
    clicks = filter(e -> e.kind === :click, events)
    function pointer_at(r)
        i = findlast(e -> e.t <= r, moves)
        i === nothing && return nothing
        e = moves[i]
        from = i == 1 ? (e.x, e.y + 120.0) : (moves[i-1].x, moves[i-1].y)
        a = smoothstep(e.duration > 0 ? (r - e.t) / (1000 * e.duration) : 1.0)
        return (from[1] + a * (e.x - from[1]), from[2] + a * (e.y - from[2]))
    end
    function caption_at(r)
        i = findlast(e -> e.t <= r, captions)
        i === nothing && return ("", 0.0)
        e = captions[i]
        if isempty(e.text)        # fading out the previous caption
            i == 1 && return ("", 0.0)
            return (captions[i-1].text, 1 - clamp((r - e.t) / 250, 0, 1))
        end
        return (e.text, clamp((r - e.t) / 250, 0, 1))
    end
    states = map(0:max(round(Int, total * fps) - 1, 0)) do k
        t = k / fps
        typed = command === nothing ? "" : command[1:clamp(floor(Int, (t - 0.5) / 0.13) + 1, 0, length(command))]
        cursor = t > typing || mod(t, 1.0) < 0.6
        r = rec(t)
        if r < times[1]
            return (typed = typed, cursor = cursor, term = 1.0, src = "", w = 0, h = 0,
                    px = nothing, py = nothing, ripple = -1.0, caption = "", captionAlpha = 0.0)
        end
        i = searchsortedlast(times, r)
        p = pointer_at(r)
        c = findlast(e -> e.t <= r, clicks)
        ripple = c === nothing || r - clicks[c].t > 450 ? -1.0 : (r - clicks[c].t) / 450
        text, alpha = caption_at(r)
        return (typed = typed, cursor = cursor, term = 0.0, src = "file://" * frames[i][4], w = frames[i][2],
                h = frames[i][3], px = p === nothing ? nothing : p[1], py = p === nothing ? nothing : p[2],
                ripple = p === nothing ? -1.0 : ripple, caption = text, captionAlpha = alpha)
    end
    return states
end

jsvalue(x::Nothing) = "null"
jsvalue(x::Bool) = x ? "true" : "false"
jsvalue(x::Real) = isfinite(x) ? string(round(Float64(x); digits = 2)) : "null"
function jsvalue(s::AbstractString)
    io = IOBuffer(); print(io, '"')
    for c in s
        c == '"' ? print(io, "\\\"") : c == '\\' ? print(io, "\\\\") : c < ' ' ? print(io, "\\u", string(UInt16(c); base = 16, pad = 4)) : print(io, c)
    end
    print(io, '"'); return String(take!(io))
end
jsvalue(nt::NamedTuple) = "{" * join(("\"$k\":" * jsvalue(v) for (k, v) in pairs(nt)), ",") * "}"

"""
    render_screencast(sc::Screencast, file; kwargs...)
    render_screencast(folder, file; events = [], kwargs...)

Make an MP4 video `file` (H.264) of a screencast: its frames on a stage with a window frame, the
captions below and the pointer drawn over the window. Keywords:
- `title`: shown in the window's title bar
- `command`: a start command typed into a terminal before the window appears (e.g. `"myapp"`)
- `stage = (1280, 800)`: size of the stage in CSS pixels; the window is scaled to fit, the same
  scale for all frames, so a window that grows (a splash screen becoming the app) keeps its sizes
- `width = 1600`: width of the video in pixels
- `fps = 15`, `hold = 1.0`: frames per second; seconds the last frame stays
- `crf = 24`: quality of the encoding (lower is better and larger)
"""
render_screencast(sc::Screencast, file; kwargs...) =
    render_screencast(sc.folder, file; events = sc.events, kwargs...)

function render_screencast(folder::AbstractString, file::AbstractString; events = NamedTuple[], title = "",
                           command = nothing, stage = (1280, 800), width = 1600, fps = 15, hold = 1.0, crf = 24)
    endswith(lowercase(file), ".mp4") || error("render_screencast: only .mp4 is supported")
    frames = screencast_frames(folder)
    states = screencast_states(frames, events; fps, command, hold)
    captions = any(e -> e.kind === :caption && !isempty(e.text), events)
    margin = 40; bar = 24; captionspace = captions ? 70 : 0
    maxw = maximum(f[2] for f in frames); maxh = maximum(f[3] for f in frames)
    scale = min(1.0, (stage[1] - 2margin) / maxw, (stage[2] - 2margin - bar - captionspace) / maxh)
    layout = (width = stage[1], height = stage[2], title = title, scale = scale,
              centerY = (stage[2] - captionspace) / 2, captionBottom = 22)
    out = mktempdir()
    app = Electron.Application()
    try
        opts = Dict{String,Any}("width" => stage[1], "height" => stage[2], "useContentSize" => true,
                                "resizable" => false, "show" => false, "paintWhenInitiallyHidden" => true,
                                "title" => "screencast")
        win = Electron.Window(app, Electron.URI("file://" * normpath(joinpath(SCREENCAST_DIR, "stage.html"))); options = opts)
        t = time()
        while run(win, "typeof render === 'function'") != true
            time() - t > 20 && error("render_screencast: the stage did not load")
            sleep(0.1)
        end
        run(win, "setup($(jsvalue(layout)))")
        run(app, """{
          globalThis.__atelierRender = "running";
          (async () => {
            const fs = require("fs"), w = BrowserWindow.fromId($(win.id)), states = [$(join(jsvalue.(states), ","))];
            for (let k = 0; k < states.length; k++) {
              await w.webContents.executeJavaScript("render(" + JSON.stringify(states[k]) + ")");
              const img = await w.webContents.capturePage();
              fs.writeFileSync($(repr(out)) + "/" + String(k).padStart(6, "0") + ".png", img.toPNG());
            }
            globalThis.__atelierRender = "done";
          })().catch(e => { globalThis.__atelierRender = "error: " + e; });
          null; }""")
        while (s = run(app, "globalThis.__atelierRender")) == "running"
            sleep(0.25)
        end
        s == "done" || error("render_screencast: $s")
    finally
        isopen(app) && close(app)
    end
    run(pipeline(`$(FFMPEG_jll.ffmpeg()) -y -loglevel error -framerate $fps -i $(joinpath(out, "%06d.png"))
                  -vf scale=$width:-2:flags=lanczos -c:v libx264 -preset slow -crf $crf -pix_fmt yuv420p
                  -movflags +faststart $file`))
    rm(out; recursive = true)
    return file
end
