# Themes: a palette of semantic color tokens, fonts and an optional logo. The same theme
# styles the HTML (through CSS variables) and the Makie figures (`makie_theme`, `viewer_theme`).

"""
Semantic color tokens of a theme. Every token becomes a CSS variable (`primary_dark` →
`--primary-dark`) and is available in Julia as `palette.primary_dark`.

- `primary*`: brand color for controls, selection, links (shades from darker to lightest)
- `accent*`: confirming actions, success, active state
- `heading`, `text`, `text_2`, `text_3`, `muted`: text from strongest to weakest
- `neutral`, `border`, `divider`, `surface`, `surface_2`: lines and backgrounds
- `warn*`, `danger*`: states; `*_bg` is the light background of a callout or chip
- `highlight`: focus rings and markers that must stand out from both primary and accent
- `sidebar_*`, `logo_bg`: navigation column
- `viewer_*`: dark viewports for image data (`viewer_on` is a pressed toolbar button)
- `on_primary`, `on_accent`: text on filled primary/accent controls (optional, default white)
"""
const TOKENS = (:primary, :primary_dark, :primary_darker, :primary_light, :primary_lighter, :primary_lightest,
                :accent, :accent_dark, :accent_light, :accent_lighter, :accent_lightest,
                :heading, :text, :text_2, :text_3, :muted,
                :neutral, :border, :divider, :surface, :surface_2,
                :warn, :warn_dark, :warn_bg, :danger, :danger_dark, :danger_bg, :highlight,
                :sidebar_bg, :sidebar_fg, :sidebar_hover, :sidebar_mark, :logo_bg,
                :viewer_bg, :viewer_fg, :viewer_dim, :viewer_line, :viewer_rec, :viewer_on,
                :on_primary, :on_accent)

const OPTIONAL_TOKENS = (on_primary = "#FFFFFF", on_accent = "#FFFFFF")

"""
    AtelierTheme(id, label; palette, series, signal_colormap, font_family, font_faces, logo)

- `palette`: NamedTuple with all `TOKENS` as hex strings
- `series`: categorical colors for comparisons, in order of use
- `signal_colormap`: diverging colormap for signed data, negative → white → positive
- `font_family`: CSS font stack; `font_faces`: `weight => file` pairs embedded into the page
  (the files with weights 400 and 700, if present, also become the Makie fonts)
- `logo`: image file shown in the sidebar head, or `nothing` for a wordmark
"""
struct AtelierTheme
    id::String
    label::String
    palette::NamedTuple
    series::Vector{String}
    signal_colormap::Vector{String}
    font_family::String
    font_faces::Vector{Pair{Int, String}}
    logo::Union{Nothing, String}
end

function AtelierTheme(id, label; palette, series, signal_colormap,
                  font_family = SYSTEM_FONTS, font_faces = Pair{Int, String}[], logo = nothing)
    palette = merge(OPTIONAL_TOKENS, palette)
    missing_tokens = setdiff(TOKENS, keys(palette))
    isempty(missing_tokens) || error("theme $id lacks tokens $(join(missing_tokens, ", "))")
    return AtelierTheme(id, label, NamedTuple{TOKENS}(Tuple(palette[k] for k in TOKENS)),
                    collect(String, series), collect(String, signal_colormap),
                    font_family, collect(Pair{Int, String}, font_faces), logo)
end

Base.show(io::IO, t::AtelierTheme) = print(io, "AtelierTheme(\"", t.id, "\")")

"""
    dark(theme)

Dark variant of a light theme, derived from its tokens: dark neutral surfaces, light text, and
brand colors shifted so that the "dark" shades (used for text on tinted backgrounds and for
hover states) are the high-contrast ones. Viewer and series colors stay, and so does the white
box behind a logo, since logos are positive versions.
"""
function dark(t::AtelierTheme)
    P = t.palette
    bg, s1, side = "#14181E", "#1B2027", "#0F1318"
    shades(c, light, lighter) = (base = light, strong = lighter, strongest = mix(lighter, "#FFFFFF", 0.5),
                                 weak = c, weaker = mix(c, s1, 0.5), weakest = mix(c, s1, 0.78))
    p = shades(P.primary, P.primary_light, P.primary_lighter)
    a = shades(P.accent, P.accent_light, P.accent_lighter)
    D = (primary = p.base, primary_dark = p.strong, primary_darker = p.strongest,
         primary_light = p.weak, primary_lighter = p.weaker, primary_lightest = p.weakest,
         accent = a.base, accent_dark = a.strong, accent_light = a.weak,
         accent_lighter = a.weaker, accent_lightest = a.weakest,
         heading = "#F1F4F7", text = "#DCE2E8", text_2 = "#B7C0CA", text_3 = "#5E6874", muted = "#8D97A3",
         neutral = "#4B5560", border = "#2E353E", divider = "#252B33", surface = s1, surface_2 = bg,
         warn = P.warn, warn_dark = mix(P.warn, "#FFFFFF", 0.35), warn_bg = mix(P.warn, s1, 0.8),
         danger = mix(P.danger, "#FFFFFF", 0.15), danger_dark = mix(P.danger, "#FFFFFF", 0.45),
         danger_bg = mix(P.danger, s1, 0.78), highlight = P.highlight,
         sidebar_bg = side, sidebar_fg = "#FFFFFF", sidebar_hover = mix(P.primary, side, 0.7),
         sidebar_mark = P.sidebar_mark,
         logo_bg = t.logo === nothing ? s1 : P.logo_bg,     # logos are positive versions; wordmarks adapt
         viewer_bg = P.viewer_bg, viewer_fg = P.viewer_fg, viewer_dim = P.viewer_dim,
         viewer_line = P.viewer_line, viewer_rec = P.viewer_rec, viewer_on = P.viewer_on,
         on_primary = "#0B1117", on_accent = "#0B1117")
    return AtelierTheme(t.id * "-dark", t.label; palette = D, series = t.series,
                        signal_colormap = t.signal_colormap, font_family = t.font_family,
                        font_faces = t.font_faces, logo = t.logo)
end

isdark(t::AtelierTheme) = endswith(t.id, "-dark")

"""Linear blend of two hex colors: `t = 0` gives `a`, `t = 1` gives `b`."""
function mix(a::AbstractString, b::AbstractString, t::Real)
    rgb(h) = [parse(Int, h[i:i+1]; base = 16) for i in (2, 4, 6)]
    c = round.(Int, (1 - t) .* rgb(a) .+ t .* rgb(b))
    return "#" * join(uppercase(string(x; base = 16, pad = 2)) for x in c)
end

"""Same theme with another logo (themes ship without logos; brand files belong to the app)."""
with_logo(t::AtelierTheme, logo) = AtelierTheme(t.id, t.label, t.palette, t.series, t.signal_colormap,
                                        t.font_family, t.font_faces, logo)

const SYSTEM_FONTS = "system-ui, -apple-system, \"Segoe UI\", Roboto, Helvetica, Arial, sans-serif"
const FONTDIR = joinpath(@__DIR__, "..", "assets", "fonts")

"""CSS variables of a theme as `name => value` pairs."""
css_vars(t::AtelierTheme) = [["--" * replace(string(k), '_' => '-') => v for (k, v) in pairs(t.palette)];
                         "--font" => t.font_family]

css_root(t::AtelierTheme) = ":root { " * join(("$k: $v;" for (k, v) in css_vars(t)), " ") * " }"

function font_face_css(t::AtelierTheme)
    family = strip(first(split(t.font_family, ',')), ['"', ' '])
    fmt(path) = endswith(lowercase(path), ".otf") ? "opentype" :
                endswith(lowercase(path), ".woff2") ? "woff2" : "truetype"
    mime(path) = endswith(lowercase(path), ".otf") ? "font/otf" :
                 endswith(lowercase(path), ".woff2") ? "font/woff2" : "font/ttf"
    return join(("""@font-face { font-family: "$family"; font-weight: $w; font-style: normal;
      src: url(data:$(mime(p));base64,$(base64encode(read(p)))) format("$(fmt(p))"); }"""
                 for (w, p) in t.font_faces), "\n")
end

function makie_fonts(t::AtelierTheme)
    faces = Dict(t.font_faces)
    haskey(faces, 400) || return (;)
    return (fonts = (regular = faces[400], bold = get(faces, 700, get(faces, 600, faces[400]))),)
end

function logo_uri(t::AtelierTheme)
    t.logo === nothing && return nothing
    ext = lowercase(splitext(t.logo)[2])
    mime = ext == ".svg" ? "image/svg+xml" : ext in (".jpg", ".jpeg") ? "image/jpeg" : "image/png"
    return "data:$mime;base64," * base64encode(read(t.logo))
end

"""Makie theme for figures on light panels."""
function makie_theme(t::AtelierTheme)
    P = t.palette
    return Theme(;
        makie_fonts(t)...,
        fontsize = 14,
        textcolor = P.text,
        backgroundcolor = P.surface,
        palette = (color = t.series, patchcolor = t.series),
        Axis = (
            backgroundcolor = P.surface,
            titlefont = :bold, titlesize = 15, titlecolor = P.heading, titlealign = :left,
            xgridcolor = P.divider, ygridcolor = P.divider,
            leftspinecolor = P.border, bottomspinecolor = P.border,
            topspinevisible = false, rightspinevisible = false,
            xtickcolor = P.border, ytickcolor = P.border,
            xticklabelcolor = P.muted, yticklabelcolor = P.muted,
            xlabelcolor = P.text_2, ylabelcolor = P.text_2,
        ),
        Colorbar = (spinewidth = 0, tickcolor = P.border, ticklabelcolor = P.muted, labelcolor = P.text_2),
        Legend = (framevisible = false, labelcolor = P.text),
    )
end

"""Dark Makie theme for image viewports (`.at-viewport`)."""
function viewer_theme(t::AtelierTheme)
    P = t.palette
    fg, dim, line = P.viewer_fg, P.viewer_dim, P.viewer_line
    return Theme(;
        makie_fonts(t)...,
        fontsize = 13,
        textcolor = fg,
        backgroundcolor = P.viewer_bg,
        Axis = (
            backgroundcolor = :black, titlefont = :regular, titlesize = 13, titlecolor = fg,
            titlealign = :left, xgridvisible = false, ygridvisible = false,
            leftspinecolor = line, bottomspinecolor = line, topspinecolor = line, rightspinecolor = line,
            xtickcolor = dim, ytickcolor = dim, xticklabelcolor = dim, yticklabelcolor = dim,
            xlabelcolor = dim, ylabelcolor = dim,
        ),
        Colorbar = (spinewidth = 0, tickcolor = dim, ticklabelcolor = dim, labelcolor = dim),
    )
end

# --- built-in themes ---------------------------------------------------------------------

"""Brand-neutral default: indigo controls, emerald accents, slate sidebar, system fonts."""
function theme_neutral(; logo = nothing)
    P = (primary = "#3B4FB8", primary_dark = "#2F3F93", primary_darker = "#232F6E",
         primary_light = "#9DA7DC", primary_lighter = "#CED3ED", primary_lightest = "#EEF0FA",
         accent = "#0F9D76", accent_dark = "#0B7659", accent_light = "#87CEBA",
         accent_lighter = "#C3E7DC", accent_lightest = "#E7F5F1",
         heading = "#111827", text = "#1F2937", text_2 = "#374151", text_3 = "#9CA3AF", muted = "#6B7280",
         neutral = "#B6BCC6", border = "#D9DDE3", divider = "#EBEDF0", surface = "#FFFFFF", surface_2 = "#F7F8FA",
         warn = "#E08A00", warn_dark = "#9A5B00", warn_bg = "#FDF4E3",
         danger = "#D92D20", danger_dark = "#A11F16", danger_bg = "#FDECEA", highlight = "#22B8CF",
         sidebar_bg = "#1F2937", sidebar_fg = "#FFFFFF", sidebar_hover = "#111827", sidebar_mark = "#7B8BEA",
         logo_bg = "#FFFFFF",
         viewer_bg = "#0F172A", viewer_fg = "#E2E8F0", viewer_dim = "#94A3B8", viewer_line = "#1E293B",
         viewer_rec = "#FF5A6A", viewer_on = "#3B4FB8")
    return AtelierTheme("neutral", "Neutral"; palette = P, logo,
        series = [P.primary, P.accent, P.warn, "#8E44AD", P.danger_dark, "#7CB518", "#1E88E5", P.muted],
        signal_colormap = [P.primary_darker, P.primary, P.primary_lighter, "#FFFFFF",
                           P.accent_lighter, P.accent, P.accent_dark])
end

"""
Universität zu Lübeck: petrol and orange after the university's presentation template, with
Source Sans 3 (the open counterpart of the house font Myriad Pro). Pass the logo file as
`logo`; it is not part of this package.
"""
function theme_uzl(; logo = nothing)
    P = (primary = "#084653", primary_dark = "#063845", primary_darker = "#042A33",
         primary_light = "#5F93A0", primary_lighter = "#B5CED4", primary_lightest = "#E6EFF1",
         accent = "#218F85", accent_dark = "#196D65", accent_light = "#90C7C2",
         accent_lighter = "#C7E3E0", accent_lightest = "#E8F4F3",
         heading = "#062F38", text = "#1B2B30", text_2 = "#3F6672", text_3 = "#A6B4BB", muted = "#5B737B",
         neutral = "#A6B4BB", border = "#D3DBDE", divider = "#EBEFF0", surface = "#FFFFFF", surface_2 = "#F5F7F8",
         warn = "#ED7308", warn_dark = "#A9520A", warn_bg = "#FDF1E6",
         danger = "#B51621", danger_dark = "#8A1019", danger_bg = "#F8E7E8", highlight = "#3EA6D5",
         sidebar_bg = "#084653", sidebar_fg = "#FFFFFF", sidebar_hover = "#063845", sidebar_mark = "#ED7308",
         logo_bg = "#FFFFFF",
         viewer_bg = "#06252C", viewer_fg = "#DDE8EB", viewer_dim = "#8AA3AA", viewer_line = "#1E3F47",
         viewer_rec = "#FF5A6A", viewer_on = "#0868A2")
    return AtelierTheme("uzl", "UzL"; palette = P, logo,
        series = ["#0868A2", P.accent, P.warn, P.primary, P.danger, "#95BA22", "#3EA6D5", P.primary_light],
        signal_colormap = [P.primary_darker, P.primary, P.primary_lighter, "#FFFFFF",
                           "#F9CFA6", P.warn, P.warn_dark],
        font_family = "\"Source Sans 3\", \"Myriad Pro\", Helvetica, Arial, sans-serif",
        font_faces = [400 => joinpath(FONTDIR, "SourceSans3-Regular.otf"),
                      700 => joinpath(FONTDIR, "SourceSans3-Bold.otf")])
end

"""
Fraunhofer IMTE: Fraunhofer green (`#179C7D`) for controls, Fraunhofer blue (`#005B7F`) for headings,
accents and the navigation, orange (`#F58220`) for warnings, after the colours of the Fraunhofer
Office theme. Font Frutiger where installed (licensed, not part of this package), else Arial. Pass
the logo file as `logo`; it is not part of this package.
"""
function theme_imte(; logo = nothing)
    P = (primary = "#179C7D", primary_dark = "#127D64", primary_darker = "#0D5E4B",
         primary_light = "#74C4B1", primary_lighter = "#B9E1D8", primary_lightest = "#E8F5F2",
         accent = "#005B7F", accent_dark = "#004666", accent_light = "#7FADBF",
         accent_lighter = "#BFD6DF", accent_lightest = "#E5EFF3",
         heading = "#005B7F", text = "#1A1A1A", text_2 = "#4C636F", text_3 = "#A6BBC8", muted = "#4C636F",
         neutral = "#A6BBC8", border = "#D3DDE3", divider = "#EDF1F4", surface = "#FFFFFF", surface_2 = "#F5F7F8",
         warn = "#F58220", warn_dark = "#B85E12", warn_bg = "#FEF0E4",
         danger = "#9E1C22", danger_dark = "#73141A", danger_bg = "#F6E6E7", highlight = "#39C1CD",
         sidebar_bg = "#005B7F", sidebar_fg = "#FFFFFF", sidebar_hover = "#004666", sidebar_mark = "#B2D235",
         logo_bg = "#FFFFFF",
         viewer_bg = "#0B2530", viewer_fg = "#DDE8EC", viewer_dim = "#8AA3AE", viewer_line = "#1F3E4B",
         viewer_rec = "#FF5A6A", viewer_on = "#179C7D")
    return AtelierTheme("imte", "IMTE"; palette = P, logo,
        series = [P.accent, P.primary, P.warn, "#008598", P.danger, "#B2D235", "#39C1CD", P.neutral],
        signal_colormap = [P.accent_dark, P.accent, P.accent_lighter, "#FFFFFF", P.primary_lighter, P.primary, P.primary_darker],
        font_family = "\"Frutiger LT Com\", Frutiger, Arial, Helvetica, sans-serif")
end

"""
Hamburg University of Technology: TUHH turquoise (`#00C1D4`, as in the logo) for markers and
highlights, a darker turquoise for controls (white text needs the contrast) and TUHH blue
(`#6BC1BB`, darkened) as accent. Further shades are derived; system fonts. Pass the logo
file as `logo`; it is not part of this package.
"""
function theme_tuhh(; logo = nothing)
    P = (primary = "#007C89", primary_dark = "#00636D", primary_darker = "#004950",
         primary_light = "#66D9E5", primary_lighter = "#B3ECF2", primary_lightest = "#E6F8FA",
         accent = "#3E8E88", accent_dark = "#2F6E69", accent_light = "#A6DAD6",
         accent_lighter = "#D3EDEB", accent_lightest = "#EEF8F7",
         heading = "#10252B", text = "#1C2B30", text_2 = "#3A4D53", text_3 = "#A3B1B5", muted = "#66777C",
         neutral = "#B4C0C3", border = "#D7DFE1", divider = "#ECF0F1", surface = "#FFFFFF", surface_2 = "#F5F8F8",
         warn = "#E07B00", warn_dark = "#9C5600", warn_bg = "#FDF2E4",
         danger = "#C62828", danger_dark = "#8E1C1C", danger_bg = "#FBE9E9", highlight = "#00C1D4",
         sidebar_bg = "#0E3740", sidebar_fg = "#FFFFFF", sidebar_hover = "#0A2A31", sidebar_mark = "#00C1D4",
         logo_bg = "#FFFFFF",
         viewer_bg = "#0A1F24", viewer_fg = "#DCE8EA", viewer_dim = "#8BA2A7", viewer_line = "#1D3A41",
         viewer_rec = "#FF5A6A", viewer_on = "#007C89")
    return AtelierTheme("tuhh", "TUHH"; palette = P, logo,
        series = [P.primary, "#00C1D4", P.warn, P.accent, P.danger, "#8ABD24", "#1F6FB2", P.muted],
        signal_colormap = [P.primary_darker, P.primary, P.primary_lighter, "#FFFFFF",
                           "#F7D2A6", P.warn, P.warn_dark])
end
