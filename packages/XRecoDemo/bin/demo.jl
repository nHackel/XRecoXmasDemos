# Opens the demo in a window, or with `--browser` at http://localhost:8080:
#
#     julia +release -t auto,1 --project=. bin/demo.jl
#     julia +release -t auto,1 --project=. bin/demo.jl --browser

using XRecoDemo

if "--browser" in ARGS
  println("Open http://localhost:8080, stop with Ctrl-C")
  wait(serve_demo())
else
  run_demo()
end
