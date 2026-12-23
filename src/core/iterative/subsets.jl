# Ordered subsets of the views

"""
    viewsubsets(subsets, nviews)

The views of each of the ordered subsets: subset `k` of `n` holds the views `k, k + n, k + 2n, ...`,
so that every subset covers the whole scan. `subsets` is their number `n`, from 1 to `nviews`, or
`:views` for a subset per view.
"""
function viewsubsets(subsets::Integer, nviews::Integer)
  1 <= subsets <= nviews || throw(ArgumentError("$subsets subsets of $nviews views"))
  [k:subsets:nviews for k in 1:subsets]
end
viewsubsets(subsets::Symbol, nviews::Integer) =
  subsets === :views ? viewsubsets(nviews, nviews) :
  throw(ArgumentError("subsets are a number or :views, got :$subsets"))

"""
    OrderedSubsets(A, subsets)

The operator `A` of CTOperators.jl split into ordered subsets of its views, for solvers such as
`OSSARTSpec` that visit one subset after another. `subsets` is the number of subsets, or `:views` for
a subset per view (see [`viewsubsets`](@ref)). [`CTProblem`](@ref) takes it in place of `A`, with the
data in the order of the scan.

The subsets are taken from the operator of all views, so a `DetectorSampling` with random positions
places the rays of a view as in the full scan.

```julia
A = JosephProjector(image, geometry)
problem = CTProblem(OrderedSubsets(A, 10), y; constraints=[PositiveProjection()])
x = solve(problem, OSSARTSpec(; iterations=5))
```

Fields: `full`, the operator `A`; `blocks`, a `RowBlockOp` of LinearOperatorCollection.jl with the
operator of each subset; `views`, the views of each subset.
"""
struct OrderedSubsets{O<:AbstractCTOperator,B,V}
  full::O
  blocks::B
  views::V
end

function OrderedSubsets(A::AbstractCTOperator, subsets::Union{Integer,Symbol})
  views = viewsubsets(subsets, datasize(A)[3])
  OrderedSubsets(A, RowBlockOp([CTOperators.subset(A, v) for v in views]), views)
end

Base.show(io::IO, s::OrderedSubsets) =
  print(io, "OrderedSubsets(", nameof(typeof(s.full)), ", ", length(s.views), " subsets)")
