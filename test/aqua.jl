# AbstractImageReconstruction.jl, which CTReco reexports, exports loadListener and plan_sweep without
# defining them, and the put! of its algorithms, put!(algo, inputs...), is ambiguous with the put! of
# ThreadPools.jl, put!(fn, pool, args...). Both are excluded; all other names and methods are tested.
@testitem "Aqua" tags = [:aqua] begin
  using Aqua
  Aqua.test_all(CTReco; ambiguities=(exclude=[Base.put!],), undefined_exports=false)
  undefined = filter(name -> !isdefined(CTReco, name), names(CTReco))
  @test issubset(undefined, [:loadListener, :plan_sweep])
end
