using Documenter, Literate, CTReco
# loaded before the pages, which draw with it
using CairoMakie

# Pages are Literate scripts in literate/<section>/, rendered to src/generated/<section>/ and run
# when the documentation is built, so that they also test the package.
const LITERATE = joinpath(@__DIR__, "literate")
const GENERATED = joinpath(@__DIR__, "src", "generated")
for dir in readdir(LITERATE), file in filter(endswith(".jl"), readdir(joinpath(LITERATE, dir)))
  Literate.markdown(joinpath(LITERATE, dir, file), joinpath(GENERATED, dir); documenter=true)
end

DocMeta.setdocmeta!(CTReco, :DocTestSetup, :(using CTReco); recursive=true)

makedocs(;
  modules=[CTReco],
  sitename="CTReco.jl",
  pagesonly=true,
  warnonly=get(ENV, "DOCS_DRAFT", "") == "1" ? [:cross_references, :missing_docs] : Symbol[],
  checkdocs=:public,
  authors="Niklas Hackelberg and contributors",
  repo=Remotes.GitHub("JuliaImageRecon", "CTReco.jl"),
  format=Documenter.HTML(;
    prettyurls=get(ENV, "CI", "false") == "true",
    canonical="https://JuliaImageRecon.github.io/CTReco.jl",
    edit_link="main",
    collapselevel=1,
  ),
  # Diataxis: tutorials to learn, how-to guides for tasks, explanation for understanding,
  # reference for looking things up
  pages=[
    "Home" => "index.md",
    "Getting Started" => "generated/examples/getting_started.md",
    "Tutorials" => [
      "Circular Cone Beam" => "generated/tutorials/cone_beam.md",
      "Short Scans" => "generated/tutorials/short_scans.md",
      "Helical Scans" => "generated/tutorials/helical.md",
      "Sparse Views" => "generated/tutorials/sparse_views.md",
      "From Raw Intensities" => "generated/tutorials/raw_intensities.md",
    ],
    "How-To Guides" => [
      "Data" => [
        "Create Data from Arrays" => "generated/howto/data.md",
        "Implement the Data Interface" => "generated/howto/own_data.md",
        "Correct Dark Field, Flat Field and Drift" => "generated/howto/preprocessing.md",
      ],
      "Reconstruction" => [
        "Configure a Reconstruction with Plans" => "generated/howto/plans.md",
        "Choose the Image Grid" => "generated/howto/grid.md",
        "Reconstruct with FDK" => "generated/howto/fdk.md",
        "Use Ordered Subsets" => "generated/howto/subsets.md",
        "Sample the Detector Cells" => "generated/howto/sampling.md",
        "Use the Intensity Model" => "generated/howto/intensity.md",
        "Run a Reconstruction on the GPU" => "generated/howto/gpu.md",
        "Configure the Kernel Launch" => "generated/howto/launch.md",
      ],
      "Custom Components" => [
        "Add Parameters of Your Own" => "generated/howto/own_parameters.md",
        "Add a Reconstruction Algorithm" => "generated/howto/own_algorithm.md",
        "Write FDK Windows and Weights" => "generated/howto/write_fdk.md",
      ],
    ],
    "Explanation" => [
      "Package Architecture" => "explanation/architecture.md",
      "What a CT Scanner Measures" => "generated/explanation/measurement.md",
      "Averaging over a Detector Cell" => "generated/explanation/intensity_model.md",
      "Image Grid and Coordinate Spaces" => "generated/explanation/spaces.md",
      "Analytic or Iterative?" => "explanation/choosing.md",
      "Filtered Back Projection" => "generated/explanation/fbp.md",
      "Reconstruction as an Inverse Problem" => "explanation/inverse_problem.md",
    ],
    "Reference" => [
      "Reconstruction Parameters" => "reference/parameters.md",
      "API" => [
        "Data" => "reference/data.md",
        "Reconstruction Plans" => "reference/plans.md",
        "FDK" => "reference/fdk.md",
        "Iterative Problem" => "reference/iterative.md",
      ],
    ],
  ],
)

deploydocs(repo="github.com/JuliaImageRecon/CTReco.jl.git", devbranch="main", push_preview=true)
