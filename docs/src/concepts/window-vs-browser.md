# Window or browser

The same app runs in two ways:

```julia
run_window(app)                 # native window through the system's web view
wait(serve(app; port = 8080))   # server; open http://127.0.0.1:8080 in any browser
```

Pages learn which through `ctx.native`. Most code does not need to care: the file widgets pick
the right mechanism themselves.

| | Native window | Browser |
|---|---|---|
| Open a file | system dialog, `FileData.path` set | upload picker |
| Save a file | system save dialog, Julia writes the file | download |
| Clipboard | Julia's clipboard | the browser's |
| Shortcuts | `Mod` = ⌘ on macOS, Ctrl elsewhere | same |

```julia
openbutton(session, ctx, "Open …", f -> load(f.bytes); types = ["csv"])
savebutton(session, ctx, "Export …", () -> ("result.csv", csv_string))
keymap(session, "Mod+S" => save, "Escape" => close)
menu("File", ["Save" => (save, "Mod+S"), :sep, "Quit" => quit])
```

![Desktop integration](../assets/screens/gallery-desktop.jpg)

System dialogs use `osascript` on macOS, PowerShell on Windows and zenity or kdialog on Linux.
They block until closed, so call `pick_file` and friends from a task (`detached`), not directly
in a handler that the browser waits for.
