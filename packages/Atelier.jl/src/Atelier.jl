"""
GUI toolkit for Julia on Bonito and WGLMakie: themable app shell, two-way bound widgets,
layout blocks, light-weight graphics and Makie themes that match the page. Runs in a native
window or in the browser.

    app = AtelierApp([AtelierPage("scan", "Acquisition", "Scan", "…", :measure, build_scan)];
                     title = "My Lab", themes = [theme_neutral(), theme_uzl()])
    run_window(app)            # or: wait(serve(app; port = 8080))
"""
module Atelier

using Bonito, WGLMakie, Sockets
import Electron
using Bonito: DOM, SVG, onjs, Observables
using Base64: base64encode, base64decode
using InteractiveUtils: clipboard
using Dates: DateTime, now
import Dates, Logging
using BonitoWidgets: BonitoWidgets, Workspace, Panel, tabgroup, hsplit, vsplit, floatpanel, workspacelayout,
                     SplitContainer, FloatingWindow, InfiniteList

include("theme.jl")
include("css.jl")
include("components.jl")
include("widgets.jl")
include("logs.jl")
include("shell.jl")
include("desktop.jl")
include("collections.jl")
include("instruments.jl")
include("screencast.jl")
include("precompile.jl")

export AtelierTheme, theme_neutral, theme_uzl, theme_tuhh, theme_imte, with_logo, dark, makie_theme, viewer_theme, css_vars
export AtelierPage, ViewContext, AtelierApp, with_layout, atelier_style, app_view, serve, run_window, palette, live_loop, live_flag,
       precompile_app
export logerrors, detached, icon, bmp_datauri, svg_datauri, sparkline_uri, figbox
export panel, body, field, kv, chip, button, slider, range_slider, select, segmented, switch,
       textinput, progressbar
export disable, validation, allvalid
export row, column, grid, checkbox, radio, numberinput, tabs, modal, hovertip, Toasts, toast!, toast_area
export FileData, openbutton, savebutton, send_download, pick_file, pick_files, pick_folder, pick_save_path
export keymap, shortcut_label, menu, copy_to_clipboard
export Column, datatable, TreeNode, tree, accordion, splitter, contextmenu
export LogBuffer, capture_logs!, logview
export Screencast, start_screencast, stop_screencast!, caption!, pointer!, click!, render_screencast,
       screencast_capture_js
export knob, gauge, lamp, readout, levelmeter, scope, WizardStep, wizard, sortablelist, transport
# Layout components of BonitoWidgets.jl; they take their colors from the Atelier theme.
export Workspace, Panel, tabgroup, hsplit, vsplit, floatpanel, workspacelayout, SplitContainer,
       FloatingWindow, InfiniteList

end # module
