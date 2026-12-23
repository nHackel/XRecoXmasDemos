# Helpers of the FDK kernels and checks.

# the column k of a 3 x n matrix as a static vector
@inline column(m, k) = @inbounds SVector(m[1, k], m[2, k], m[3, k])

# the cell (iu, iv) and view k of the linear index i of data of size (nu, nv, nviews)
@inline function pixel_index(i, nu, nv)
  j = i - 1
  ju, j = rem(j, nu), div(j, nu)
  jv, k = rem(j, nv), div(j, nv)
  ju + 1, jv + 1, k + 1
end

function check_length(a, dims, what)
  length(a) == prod(dims) ||
    throw(DimensionMismatch("$what has $(length(a)) elements, the plan expects $(prod(dims)) $dims"))
end
