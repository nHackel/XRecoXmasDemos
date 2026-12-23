# Builds the documentation:  julia --project=docs docs/make.jl
using Documenter, DocumenterVitepress, Atelier

const REPO = "github.com/tknopp/Atelier.jl"

makedocs(;
    modules = [Atelier],
    authors = "Tobias Knopp",
    sitename = "Atelier.jl",
    format = DocumenterVitepress.MarkdownVitepress(
        repo = "https://" * REPO,
        devbranch = "main",
        devurl = "dev",
        deploy_url = "https://tknopp.github.io/Atelier.jl",
        description = "GUIs in pure Julia: themable widgets, Makie plots and instruments, in a window or the browser.",
    ),
    pages = [
        "Home" => "index.md",
        "Getting started" => "getting-started.md",
        "Concepts" => [
            "Apps and pages" => "concepts/apps.md",
            "Observables and widgets" => "concepts/observables.md",
            "Themes" => "concepts/themes.md",
            "Window or browser" => "concepts/window-vs-browser.md",
            "Screencasts" => "concepts/screencasts.md",
        ],
        "Widgets" => [
            "Inputs" => "widgets/inputs.md",
            "Layout and containers" => "widgets/containers.md",
            "Data" => "widgets/data.md",
            "Instruments" => "widgets/instruments.md",
            "Files, shortcuts, menus" => "widgets/desktop.md",
            "Plots and graphics" => "widgets/graphics.md",
        ],
        "Showcase" => "showcase.md",
        "API" => "api.md",
    ],
    checkdocs = :exports,
    warnonly = true,
)

DocumenterVitepress.deploydocs(; repo = REPO, devbranch = "main", push_preview = true)
