# A screencast of a small app: captions, pointer moves and clicks, rendered to an MP4.
#
#     julia --project=examples examples/screencast.jl   # writes screencast.mp4 next to this file

using Atelier
using Atelier: DOM, Observable, on
const Electron = Atelier.Electron

count = Observable(0)
clicked = Observable(false)
on(_ -> (count[] += 1), clicked)
pages = [AtelierPage("start", "Demo", "Start", "The first page.", :grid,
                     (s, ctx) -> panel("Counter", body(DOM.p(map(n -> "Clicked $n times", count)), button("Count", clicked)))),
         AtelierPage("other", "Demo", "Other", "Another page.", :file,
                     (s, ctx) -> panel("Other", body(DOM.p("Nothing here yet."))))]
app = AtelierApp(pages; title = "Demo", layout = :activitybar, themes = [theme_imte()])

# open the window ourselves, to record it while `run_window` shows the app in it
eapp = Electron.Application()
win = Electron.Window(eapp, Dict{String,Any}("width" => 900, "height" => 560, "title" => "Demo"))
task = @async run_window(app; window = win, size = (900, 560))
t = time()
while !occursin("Counter", string(run(win, "document.body ? document.body.innerText : ''"))) && time() - t < 60
    sleep(0.2)
end
sleep(1.0)

sc = start_screencast(win)
sleep(0.8)
caption!(sc, "A page with a counter")
sleep(1.2)
click!(sc, "Count")
click!(sc, "Count"; after = 0.8)
caption!(sc, "The navigation on the left switches pages")
click!(sc, "Other"; after = 1.2)            # a page, by its title in the navigation
click!(sc, "Start"; after = 0.8)
caption!(sc, nothing)
sleep(1.0)
stop_screencast!(sc)
close(win)          # run_window returns and closes Electron
wait(task)

render_screencast(sc, joinpath(@__DIR__, "screencast.mp4"); title = "Demo")
