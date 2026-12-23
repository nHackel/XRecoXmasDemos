# Screencasts

Short videos of an app for tutorials and documentation are recorded from the running app and
scripted, so they can be made again whenever the app changes:

```@raw html
<video src="../assets/screencast-demo.mp4" controls muted playsinline style="width: 100%; border-radius: 8px"></video>
```

The script behind it ([`examples/screencast.jl`](https://github.com/tknopp/Atelier.jl/blob/main/examples/screencast.jl)):

```julia
sc = start_screencast(win)            # win: the Electron window the app runs in
caption!(sc, "A page with a counter")
sleep(1.2)
click!(sc, "Count")                   # pointer to the button, click it
caption!(sc, "The navigation on the left switches pages")
click!(sc, "Other")                   # a page, by its title in the navigation
caption!(sc, nothing)
stop_screencast!(sc)
render_screencast(sc, "demo.mp4"; title = "Demo")
```

- **Recording.** Electron's main process captures the window about 15 times a second into a folder
  of JPEG frames, also while Julia is busy (loading packages, computing). Times are real, so a
  screencast also shows how fast an app starts.
- **Script.** [`caption!`](@ref) shows a text below the window, [`pointer!`](@ref) moves the
  pointer, [`click!`](@ref) moves it and clicks. A target is a CSS selector (`"#id"`, `".class"`,
  `"[attr]"`) or a visible text, title or label: a button's text, a page's title in the navigation.
- **Rendering.** [`render_screencast`](@ref) puts every frame on a stage (a quiet background, a
  window frame, the pointer and captions), with one scale for all frames, so a window that grows
  (a splash screen becoming the app) keeps its sizes. With `command = "myapp"` a terminal types the
  start command first. The result is an H.264 MP4 through ffmpeg; mostly static screens make small
  files, about 60 KB for the video above and 250 KB for 16 seconds of an app starting.

To record a window opened before Atelier is loaded (a splash screen that shows while the packages
load), run [`screencast_capture_js`](@ref) in Electron's main process; it writes the same folder
of frames, which `render_screencast(folder, file)` takes.
