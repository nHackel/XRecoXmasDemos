using Test, Atelier, HTTP, Random
using Atelier: Observable, TOKENS, logo_uri, font_face_css, DOM, Bonito

@testset "Atelier" begin
    @testset "themes" begin
        for t in (theme_neutral(), theme_uzl(), theme_tuhh())
            @test keys(t.palette) == TOKENS
            @test all(v -> occursin(r"^#[0-9A-Fa-f]{6}$", v), values(t.palette))
            @test length(css_vars(t)) == length(TOKENS) + 1
            @test length(t.signal_colormap) == 7
            @test logo_uri(t) === nothing
        end
        @test occursin("@font-face", font_face_css(theme_uzl()))
        @test isempty(font_face_css(theme_neutral()))
        @test_throws ErrorException AtelierTheme("x", "X"; palette = (primary = "#000000",),
                                                 series = String[], signal_colormap = String[])
        t = with_logo(theme_neutral(), joinpath(@__DIR__, "..", "assets", "fonts", "OFL-SourceSans3.md"))
        @test startswith(logo_uri(t), "data:image/png;base64,")
    end

    @testset "dark variants" begin
        @test Atelier.mix("#000000", "#FFFFFF", 0.5) == "#808080"
        @test Atelier.mix("#123456", "#ABCDEF", 0) == "#123456"
        for t in (theme_neutral(), theme_uzl(), theme_tuhh())
            d = dark(t)
            @test keys(d.palette) == TOKENS
            @test d.id == t.id * "-dark" && Atelier.isdark(d) && !Atelier.isdark(t)
            @test d.palette.surface != t.palette.surface
            @test d.palette.logo_bg == d.palette.surface                 # no logo: wordmark on dark
            @test dark(with_logo(t, "x.png")).palette.logo_bg == t.palette.logo_bg
        end
        @test theme_neutral().palette.on_primary == "#FFFFFF"
    end

    @testset "contract" begin
        x = Observable(3)
        err = validation(v -> v > 0 || "must be positive", x)
        err2 = validation(v -> iseven(v) ? nothing : "must be even", x)
        ok = allvalid(err, err2)
        @test err[] == "" && err2[] == "must be even" && !ok[]
        x[] = 4
        @test ok[]
        x[] = -2
        @test err[] == "must be positive" && !ok[]
        el = DOM.p("x")
        @test disable(el, false) === el
        @test disable(el, true) !== el
    end

    @testset "instrument geometry" begin
        @test all(isapprox.(Atelier.polar(50, 50, 10, 90), (60, 50); atol = 1e-9))
        @test all(isapprox.(Atelier.polar(50, 50, 10, 0), (50, 40); atol = 1e-9))
        @test Atelier.frac(5, 0, 10) == 0.5 && Atelier.frac(-1, 0, 10) == 0 && Atelier.frac(11, 0, 10) == 1
        @test occursin(" 1 1 ", Atelier.arc_d(50, 50, 40, -135, 135))      # large arc flag for > 180°
        @test Atelier.fmtnum(3.14159, 2) == "3.14" && Atelier.fmtnum(2.6, 0) == "3"
        fs = 200_000; t = (0:3999) ./ fs
        rng = Random.MersenneTwister(1)
        for (f, a, harm, noise) in ((2500, 1.3, 0.3, 0.42), (500, 1.0, 0.0, 0.3), (8000, 1.0, 0.3, 0.3))
            x = a .* (sin.(2π * f .* t) .+ harm .* sin.(2π * 3f .* t)) .+ noise .* randn(rng, 4000)
            r = Atelier.rising_crossings(x)
            @test isapprox((length(r) - 1) * fs / (r[end] - r[1]), f; rtol = 0.01)
        end
    end

    @testset "desktop helpers" begin
        @test Atelier.applescript_str("a \"b\" \\") == "\"a \\\"b\\\" \\\\\""
        @test Atelier.powershell_str("it's") == "'it''s'"
        label = shortcut_label("Mod+Shift+s")
        @test label == (Sys.isapple() ? "⌘⇧S" : "Ctrl+Shift+S")
        @test shortcut_label("Escape") == "Escape"
        @test Atelier.dialog_output(`false`) === nothing
        @test Atelier.dialog_output(`printf "a\n\nb\n"`) == ["a", "b"]
        if Sys.isapple()                 # the dialog scripts compile (running them would open dialogs)
            for script in (Atelier.mac_open_script("Open \"x\"", ["csv", "txt"], true),
                           Atelier.mac_open_script("Open", nothing, false),
                           Atelier.mac_folder_script("Folder"), Atelier.mac_save_script("Save", "a b.csv"))
                out = tempname() * ".scpt"
                @test success(pipeline(`osacompile -o $out -e $script`; stderr = devnull))
            end
        end
        f = FileData("x.csv", UInt8[1, 2, 3], nothing)
        @test occursin("3 bytes", sprint(show, f))
    end

    @testset "layouts" begin
        simple(session, ctx) = panel("P", body(DOM.p("layout $(ctx.layout)")))
        pages = [AtelierPage("a", "G", "A", "First.", :grid, simple), AtelierPage("b", "G", "B", "Second.", :file, simple)]
        menus(session, ctx) = [menu("File", ["Quit" => () -> nothing])]
        toolbar(session, ctx) = ctx.layout == :menubar ? row(button("Run", Observable(false))) : nothing
        @test_throws ArgumentError AtelierApp(pages; title = "T", layout = :ribbon)
        for layout in Atelier.LAYOUTS
            app = AtelierApp(layout == :single ? pages[1] : pages; title = "T", layout, menus, toolbar,
                             status = "Connected")
            @test with_layout(app, :sidebar).layout == :sidebar
            server = serve(app; port = Atelier.free_port())
            try
                body = String(HTTP.get(Bonito.online_url(server, "/")).body)
                @test occursin("layout-$layout", body)
                @test occursin("layout $layout", body)
                @test !occursin("This view failed to load", body)
                @test occursin("class=\"at-collapse\"", body) == (layout == :sidebar)
            finally
                close(server)
            end
        end
        switching = AtelierApp(pages; title = "T", layout_switch = true)
        server = serve(switching; port = Atelier.free_port())
        try
            @test occursin("at-layout-menubar", String(HTTP.get(Bonito.online_url(server, "/?layout=menubar")).body))
            @test occursin("at-layout-sidebar", String(HTTP.get(Bonito.online_url(server, "/?layout=nonsense")).body))
        finally
            close(server)
        end
        @test occursin("--primary", sprint(show, atelier_style(theme_uzl())))
        @test_throws ArgumentError AtelierApp(pages; title = "T", density = :tiny)
        compact = AtelierApp(pages; title = "T", layout = :activitybar, density = :compact)
        @test with_layout(compact, :sidebar).density == :compact
        server = serve(compact; port = Atelier.free_port())
        try
            body = String(HTTP.get(Bonito.online_url(server, "/")).body)
            @test occursin("at-compact", body)
            @test !occursin("This view failed to load", body)
        finally
            close(server)
        end
    end

    @testset "pages render" begin
        function all_widgets(session, ctx)
            P = palette(ctx)
            n = Observable(3); x = Observable(0.5); b = Observable(true); s = Observable("a")
            lo, hi = Observable(2), Observable(5); open = Observable(false); t = Toasts()
            toast!(t, "hello"; seconds = 0.1)
            locked = Observable(true)
            return column(
                field("validated", textinput(s; disabled = locked); error = validation(v -> v == "a" || "not a", s)),
                row(slider(session, n, 1:1:8; disabled = true), range_slider(session, lo, hi, 0:1:10), wrap = true),
                grid(numberinput(session, x; min = 0, max = 1, step = 0.1, unit = "V"),
                     numberinput(session, n; min = 1, max = 8), checkbox(b, "on"),
                     radio(s, ["a" => "A", "b" => "B"]; inline = true),
                     segmented(s, ["a" => "A", "b" => "B"]), switch(b, "switch"),
                     select(s, ["a" => "A", "b" => "B"]), textinput(s), progressbar(x); cols = 3),
                tabs(["One" => panel("p", body(kv([("k", "v")]), chip("ok", "ok"))), "Two" => DOM.p("two")]),
                hovertip(button("Open", open), "tip"), modal(open, "Title", DOM.p("body")),
                DOM.img(; src = sparkline_uri(rand(20); color = P.primary)),
                DOM.img(; src = bmp_datauri(rand(8, 8))), toast_area(t),
                keymap(session, "Mod+S" => open, "Escape" => () -> nothing),
                menu("File", ["Open" => (open, "Mod+O"), :sep, "Quit" => () -> nothing]),
                openbutton(session, ctx, "Open", f -> nothing; types = ["csv"], multiple = true),
                savebutton(session, ctx, "Save", () -> ("a.txt", "hello")),
                splitter(tree([TreeNode("a", "A"; badge = 2, children = [TreeNode("b", "B"; icon = :file)])], s;
                              collapsed = ["a"]),
                         datatable(Observable([(x = i, y = string(i)) for i in 1:20]),
                                   [Column("X", r -> r.x; align = :right), Column("Y", r -> r.y; sortable = false)];
                                   menu_items = r -> ["Show" => () -> nothing], limit = 5);
                         direction = :vertical, height = 400),
                accordion(["One" => DOM.p("1"), "Two" => DOM.p("2")]; exclusive = true, open = ["One"]),
                contextmenu(DOM.span("right-click"), ["A" => () -> nothing, :sep, "B" => () -> nothing]),
                row(knob(x; min = 0, max = 1, unit = "V", label = "Gain"), knob(n; min = 1, max = 8),
                    gauge(x; max = 1, warn = 0.7, alarm = 0.9), gauge(x; max = 5, warn = -3.2, alarm = -2.5),
                    lamp("ok", "fine"), lamp(Observable("err")), readout(x; label = "x", history = 10, warn = -0.2),
                    levelmeter(x; warn = 0.8), levelmeter(x; vertical = false)),
                scope(session, ctx, Observable(sin.(range(0, 40π; length = 4000))); fs = 1e5),
                wizard([WizardStep("A", DOM.p("a")), WizardStep("B", () -> DOM.p("b"); ready = Observable(false))]),
                sortablelist(Observable(["a", "b", "c"]), x -> DOM.span(x)))
        end
        app = AtelierApp([AtelierPage("w", "Test", "Widgets", "All widgets.", :grid, all_widgets),
                          AtelierPage("e", "Test", "Error", "Fails.", :warn, (s, c) -> error("boom"))];
                         title = "Test", themes = [theme_neutral(), dark(theme_uzl()), theme_tuhh()],
                         header = (session, ctx) -> menu("App", ["About" => () -> nothing]))
        for native in (false, true)
            server = serve(app; port = Atelier.free_port(), native)
            try
                for path in ("/", "/w", "/e")
                    r = HTTP.get(Bonito.online_url(server, path))
                    @test r.status == 200
                    @test occursin("This view failed to load", String(r.body)) == (path == "/e")
                end
            finally
                close(server)
            end
        end
    end
    @testset "screencast" begin
        dir = mktempdir()
        for (t, w, h) in ((100, 560, 300), (1100, 560, 300), (2100, 1440, 900))
            write(joinpath(dir, lpad(t, 7, '0') * "_$(w)x$(h).jpg"), "")
        end
        write(joinpath(dir, "notes.txt"), "")
        frames = Atelier.screencast_frames(dir)
        @test first.(frames) == [100, 1100, 2100]
        @test frames[3][2:3] == (1440, 900)
        events = [(kind = :caption, t = 1000.0, text = "Hello"), (kind = :pointer, t = 1500.0, x = 50.0, y = 60.0, duration = 0.5),
                  (kind = :click, t = 2000.0), (kind = :caption, t = 2500.0, text = "")]
        st = Atelier.screencast_states(frames, events; fps = 10, hold = 1.0)
        # starts at the first frame, ends `hold` after the last frame or event
        @test length(st) == round(Int, ((2500 - 100) / 1000 + 1.0) * 10)
        @test st[1].src == "file://" * frames[1][4] && st[1].px === nothing && st[1].caption == ""
        at(ms) = st[round(Int, (ms - 100) / 100) + 1]
        @test at(1100).caption == "Hello" && 0 < at(1100).captionAlpha < 1 && at(1400).captionAlpha == 1
        @test at(2000).px == 50.0 && at(2000).py == 60.0 && at(2100).ripple > 0
        @test at(2100).w == 1440
        @test at(2700).caption == "Hello" && at(2700).captionAlpha < 1 && at(3000).captionAlpha == 0
        # with a start command, a terminal types it before the first frame
        st = Atelier.screencast_states(frames, NamedTuple[]; fps = 10, command = "app")
        @test st[1].term == 1 && st[1].typed == "" && any(s -> s.typed == "app" && s.term == 1, st)
        @test st[end].term == 0 && st[end].src == "file://" * frames[3][4]
        @test Atelier.jsvalue((a = "x\"y", b = nothing, c = true, d = 1.234)) == "{\"a\":\"x\\\"y\",\"b\":null,\"c\":true,\"d\":1.23}"
        @test occursin("WINDOW_ID", read(joinpath(Atelier.SCREENCAST_DIR, "capture.js"), String))
        @test !occursin("WINDOW_ID", screencast_capture_js(3, "/tmp/x"))
    end
end
