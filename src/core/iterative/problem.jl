# The least-squares problem

"""
    xyzdomain(grid::GridGeometry)

The domain of an image on `grid`, with its dimensions named `x`, `y` and, for a volume, `z`.
"""
xyzdomain(grid::GridGeometry{N}) where {N} = ImageDomain(grid; axes=NamedTuple{(:x, :y, :z)[1:N]}(ntuple(GridAxis, N)))

"""
    CTProblem(A, y; x0=nothing, penalties=(), constraints=())

The problem `min ||A x - y||^2 + penalties(x)` subject to the constraints, as a `TomographicProblem`
of TomographicProblems.jl. `A` is an operator of CTOperators.jl, a projector or a sampled operator, or the
[`OrderedSubsets`](@ref) of one. `y` are the line integrals, of the data size of `A`. The problem
uses the element type and the device of `A`, and the result of `solve` is a `Tomogram` on the image
grid of `A` with the dimensions `x`, `y` and, for a volume, `z`.

`x0` is the image the solver starts from, an array or a `Tomogram` of the size of the image; with
`nothing`, the solver starts from zero. `penalties` and `constraints` are those of
`TomographicProblem`.

```julia
A = JosephProjector(image, geometry)
x = solve(CTProblem(A, y; penalties=[TV(1e-3)]), FISTASpec(; iterations=50))
```
"""
function CTProblem(A::AbstractCTOperator, y::AbstractArray; x0=nothing, penalties=(), constraints=())
  term = DataTerm(; A, AHA=normalOperator(A), b=devicevector(A, scandata(A, y)), x0=startimage(A, x0))
  TomographicProblem(xyzdomain(imagegrid(A)), term; penalties, constraints)
end

function CTProblem(s::OrderedSubsets, y::AbstractArray; x0=nothing, penalties=(), constraints=())
  # the rows of the blocks: the views of the first subset first
  b = scandata(s.full, y)[:, :, reduce(vcat, s.views)]
  term = DataTerm(; A=s.blocks, b=devicevector(s.full, b), x0=startimage(s.full, x0))
  TomographicProblem(xyzdomain(imagegrid(s.full)), term; penalties, constraints)
end

# the image grid of an operator; a sampled operator holds one projector per sample, all on one grid
imagegrid(A::AbstractCTOperator) = image_geometry(A)
imagegrid(A::Union{SampleSum,SampleStack}) = image_geometry(first(A.ops))

# the data in the data size of the operator
function scandata(A, y)
  length(y) == prod(datasize(A)) ||
    throw(DimensionMismatch("the data have $(length(y)) values, the operator $(prod(datasize(A))) $(datasize(A))"))
  reshape(y, datasize(A))
end

startimage(A, ::Nothing) = nothing
startimage(A, x0::AbstractTomogram) = startimage(A, parent(x0))
function startimage(A, x0::AbstractArray)
  length(x0) == prod(imagesize(A)) ||
    throw(DimensionMismatch("the start image has $(length(x0)) values, the image $(prod(imagesize(A))) $(imagesize(A))"))
  devicevector(A, x0)
end

# `a` as a vector in the element type and on the device of `A`
devicevector(A, a) = copyto!(KA.allocate(KA.get_backend(A), eltype(A), length(a)), vec(eltype(A).(a)))
