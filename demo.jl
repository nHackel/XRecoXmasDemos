# Installs the packages of the demo if needed and opens it in a window, or with `--browser` at http://localhost:8080

import Pkg
Pkg.activate(joinpath(@__DIR__, "packages", "XRecoDemo"))
Pkg.instantiate()
include(joinpath(@__DIR__, "packages", "XRecoDemo", "bin", "demo.jl"))
