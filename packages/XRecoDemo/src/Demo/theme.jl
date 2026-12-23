# The look of the demo: fir green, red and gold, with snow in the sidebar

function theme_christmas()
  neutral = Atelier.theme_neutral()
  palette = merge(neutral.palette, (primary = "#B3202C", primary_dark = "#8C1822", primary_darker = "#650F17",
                                    primary_light = "#DB929A", primary_lighter = "#EFCBCF", primary_lightest = "#FAECED",
                                    accent = "#1E6B3C", accent_dark = "#17532F", accent_light = "#8FBF9F",
                                    accent_lighter = "#C7DFCF", accent_lightest = "#EDF5F0", heading = "#123A22",
                                    surface_2 = "#FAF8F3", border = "#DFDACD", divider = "#EFEBE1", highlight = "#D9A520",
                                    sidebar_bg = "#123A22", sidebar_hover = "#0C2A18", sidebar_mark = "#D9A520",
                                    viewer_bg = "#0A1A11", viewer_line = "#23402E", viewer_dim = "#9DB3A4",
                                    viewer_on = "#1E6B3C"))
  return AtelierTheme("christmas", "Christmas"; palette, series = ["#1E6B3C", "#B3202C", "#D9A520", neutral.series[4:end]...],
                      signal_colormap = ["#0F3B21", "#1E6B3C", "#C7DFCF", "#FFFFFF", "#EFCBCF", "#B3202C", "#8C1822"],
                      logo = joinpath(pkgdir(@__MODULE__), "assets", "logo.svg"))
end

const SNOW = let
  flakes = join("<circle cx='$x' cy='$y' r='$r'/>" for (x, y, r) in ((18, 22, 1.6), (70, 48, 1.1), (118, 12, 1.4), (150, 80, 1.8),
                                                                     (40, 96, 1.2), (96, 118, 1.6), (172, 140, 1.1), (22, 150, 1.5)))
  Atelier.svg_datauri("<svg xmlns='http://www.w3.org/2000/svg' width='190' height='170' fill='white' fill-opacity='0.28'>$flakes</svg>")
end

# Less space around the content, and falling snow behind the navigation
const CHRISTMASCSS = """
.at-content { padding: 14px 18px; --content-pad: 28px; }
.at-panel-head { padding-left: 14px; padding-right: 14px; }
.at-panel-body { padding: 14px; }
.at-sidebar { background-image: url("$SNOW"); animation: snow 24s linear infinite; }
@keyframes snow { from { background-position: 0 0; } to { background-position: 0 170px; } }
@media (prefers-reduced-motion: reduce) { .at-sidebar { animation: none; } }
"""
