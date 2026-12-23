# The pages and plots are served once while the package is precompiled, so that they do not compile when they are first shown
@setup_workload begin
  # Without a browser, WGLMakie warns about a missing session
  @compile_workload with_logger(NullLogger()) do
    state = DemoState()
    update!(state.scene)
    Atelier.precompile_app(demo_app(state); steps = 1)
    # The pages start with the first plot, so the others are drawn here
    figures = map(Viewer.defaultviews()) do (_, view)
      figure = Figure()
      layers = [state.layers[name] for name in (:scene, :scene1, :scene2)]
      drawview!(figure[1, 1], view, layers, state.view, ((-24.0, 24.0), (-14.0, 14.0), (-28.0, 28.0)), "mm")
      figure
    end
    for figure in figures
      Makie.second_resolve(figure, :wgl_renderobject)
      WGLMakie.serialize_scene(Makie.get_scene(figure))
    end
  end
end
