# Component CSS. Colors, font and viewer tokens come from CSS variables set by the active
# AtelierTheme (see `css_vars`), so switching themes needs no reload.

const KIT_CSS = """
:root { --radius-sm: 2px; --radius-md: 4px; --radius-lg: 8px; --head-h: 116px;
  --shadow: 0 1px 2px rgba(14,31,41,.06), 0 4px 12px rgba(14,31,41,.06); }

* { box-sizing: border-box; }
html, body { margin: 0; height: 100%; overflow: hidden; background: var(--surface);
  font-family: var(--font); font-size: 16px; line-height: 24px; color: var(--text);
  -webkit-font-smoothing: antialiased; user-select: none; -webkit-user-select: none; }
input, select, textarea, button { font-family: var(--font); }
/* the app chrome cannot be selected; the text of the pages and of the log can (e.g. to copy an error
   message), except controls, so that clicking and dragging them selects nothing */
.at-content, .at-log-list { user-select: text; -webkit-user-select: text; }
.at-content button, .at-content .at-seg, .at-content .at-gutter { user-select: none; -webkit-user-select: none; }
/* Layouts. --chrome-h is the height of the frame around the content; heights of figures and
   workspaces that fill the window subtract it. */
.at-app { height: 100vh; --chrome-h: 144px; }
.at-app.at-layout-sidebar { display: grid; grid-template-columns: 240px 1fr; grid-template-rows: 1fr 28px; }
.at-app.at-layout-topnav, .at-app.at-layout-menubar, .at-app.at-layout-single { display: flex; flex-direction: column; }
.at-app.at-layout-topnav > .at-main, .at-app.at-layout-menubar > .at-main, .at-app.at-layout-single > .at-main { flex: 1; min-height: 0; }
.at-app.at-layout-topnav { --chrome-h: 168px; }
.at-app.at-layout-menubar { --chrome-h: 150px; }
.at-app.at-layout-single { --chrome-h: 112px; }
.at-app:not(.at-layout-sidebar) > .at-statusbar { flex: none; height: 28px; }
/* Activity bar (VS Code-like): icon column, slim title bar, status bar across the window */
.at-app.at-layout-activitybar { display: grid; grid-template-columns: 48px 1fr; grid-template-rows: 40px 1fr 24px;
  --chrome-h: 64px; }
.at-layout-activitybar > .at-titlebar { grid-column: 1 / 3; display: flex; align-items: center; gap: 14px;
  padding: 0 12px 0 14px; background: var(--surface); border-bottom: 1px solid var(--border); min-width: 0; }
.at-titlebar .at-tb-app { font-weight: 700; color: var(--primary); white-space: nowrap; }
.at-titlebar .at-tb-page { font-weight: 600; color: var(--heading); white-space: nowrap; }
.at-titlebar .at-tb-lede { font-size: 13px; color: var(--muted); white-space: nowrap; overflow: hidden;
  text-overflow: ellipsis; min-width: 0; }
.at-titlebar .at-switcher { gap: 8px; }
.at-titlebar.unified { gap: 12px; padding: 0 10px 0 14px; }
.at-titlebar .at-tb-tools { flex: 1; min-width: 0; display: flex; align-items: center; gap: 6px; }
.at-titlebar .at-tb-tools .at-btn { height: 28px; font-size: 13px; padding: 0 10px; }
.at-statusbar .at-switcher { gap: 6px; }
.at-statusbar select.at-input.compact-select { height: 18px; line-height: 16px; font-size: 11px; padding: 0 22px 0 6px;
  background-position: calc(100% - 13px) 55%, calc(100% - 9px) 55%; background-size: 4px 4px; }
.at-statusbar .at-mode-toggle { height: 18px; width: 24px; }
.at-statusbar .at-mode-toggle svg { width: 12px; height: 12px; }
.at-activitybar { background: var(--sidebar-bg); display: flex; flex-direction: column; align-items: stretch;
  padding: 4px 0; overflow-y: auto; }
.at-activitybar .spacer { flex: 1; }
.at-ab-item { height: 44px; display: flex; align-items: center; justify-content: center; cursor: pointer;
  color: var(--sidebar-fg); opacity: .62; border-left: 2px solid transparent; }
.at-ab-item:hover { opacity: 1; }
.at-ab-item.active { opacity: 1; border-left-color: var(--sidebar-mark); }
.at-ab-item svg { width: 22px; height: 22px; }
.at-ab-sep { height: 1px; margin: 6px 10px; background: var(--sidebar-fg); opacity: .2; }
.at-layout-activitybar > .at-main { min-height: 0; }
.at-layout-activitybar > .at-statusbar { grid-column: 1 / 3; height: 24px; font-size: 12px; }
/* Sidebar */
.at-sidebar { grid-row: 1 / 3; background: var(--sidebar-bg); color: var(--sidebar-fg); display: flex;
  flex-direction: column; padding: 0 0 12px; overflow-y: auto; }
/* Logos are the positive versions on their own background and are never recoloured. */
.at-logo-box { background: var(--logo-bg); height: var(--head-h); padding: 0 20px; display: flex; align-items: center;
  border-right: 1px solid var(--border); border-bottom: 1px solid var(--border); flex: none; }
.at-logo { display: block; width: 100%; max-width: 200px; max-height: 80px; height: auto; object-fit: contain; object-position: left center; }
.at-brand { padding: 16px 20px 2px; }
.at-brand-title { font-size: 20px; font-weight: 600; line-height: 28px; }
.at-brand-sub { font-size: 14px; opacity: .8; }
.at-nav-section { padding: 14px 20px 2px; font-size: 12px; font-weight: 600; letter-spacing: .08em;
  text-transform: uppercase; opacity: .6; }
.at-nav-item { display: flex; align-items: center; gap: 12px; padding: 6px 20px; cursor: pointer;
  border-left: 3px solid transparent; color: rgba(255,255,255,.88); font-size: 15px; }
.at-nav-item:hover { background: var(--sidebar-hover); color: #fff; }
.at-nav-item.active { background: var(--sidebar-hover); border-left-color: var(--sidebar-mark); color: #fff;
  font-weight: 500; }
.at-nav-item svg, .at-ico svg { width: 18px; height: 18px; flex: none; }
.at-sidebar .spacer { flex: 1; min-height: 16px; }
.at-collapse { align-self: flex-end; margin: 8px 12px 0; width: 32px; height: 28px; border: none; border-radius: var(--radius-md);
  background: transparent; color: var(--sidebar-fg); opacity: .62; cursor: pointer; display: flex;
  align-items: center; justify-content: center; }
.at-collapse:hover { opacity: 1; background: var(--sidebar-hover); }
.at-collapse svg { width: 18px; height: 18px; }
/* Collapsed sidebar: page icons only, groups separated by lines, page names as tooltips */
.at-app.at-layout-sidebar.collapsed { grid-template-columns: 56px 1fr; }
.collapsed .at-logo-box { padding: 0; justify-content: center; }
.collapsed .at-wordmark span, .collapsed .at-logo, .collapsed .at-brand, .collapsed .at-device,
.collapsed .at-nav-item span { display: none; }
.collapsed .at-nav-section { font-size: 0; padding: 0; height: 1px; margin: 8px 10px; background: var(--sidebar-fg); opacity: .2; }
.collapsed .at-nav-item { justify-content: center; padding: 10px 0; }
.collapsed .at-nav-item svg { width: 22px; height: 22px; }
.collapsed .at-collapse { align-self: center; margin: 8px 0 0; transform: rotate(180deg); }
.at-device { margin: 0 20px; padding: 10px 12px; border-radius: var(--radius-md);
  background: var(--sidebar-hover); font-size: 14px; line-height: 20px; }
.at-status-dot { display: inline-block; width: 8px; height: 8px; border-radius: 50%;
  background: var(--accent); margin-right: 8px; vertical-align: 1px; }
.at-status-dot.warn { background: var(--warn); }
 .at-status-dot.err { background: var(--danger); }
.at-status-dot.off { background: var(--neutral); }
.at-status-dot.pulse { animation: pulse 1.2s ease-in-out infinite; }
@keyframes pulse { 50% { opacity: .35; } }
/* Main area */
.at-main { overflow: auto; background: var(--surface-2); display: flex; flex-direction: column; }
.at-header { background: var(--surface); border-bottom: 1px solid var(--border); padding: 14px 32px 12px;
  display: flex; align-items: center; gap: 24px; height: var(--head-h); flex: none; }
.at-header .titles { flex: 1; min-width: 260px; }
.at-crumbs { font-size: 14px; color: var(--primary); }
.at-crumbs span { color: var(--muted); margin: 0 6px; }
.at-header h1 { margin: 2px 0 0; font-size: 28px; line-height: 36px; font-weight: 600;
  color: var(--heading); }
.at-lede { margin: 2px 0 0; font-size: 15px; color: var(--muted); max-width: 900px; }
.at-content { padding: 24px 32px 32px; flex: 1; position: relative; --content-pad: 56px; }
/* Pages not shown keep their full size, so figures inside measure real dimensions. */
.at-page-hidden { position: absolute; inset: 0; padding: inherit; box-sizing: border-box;
  visibility: hidden; pointer-events: none; overflow: hidden; }
/* Layouts */
.at-cols { display: grid; gap: 24px; align-items: start; }
.at-cols-side { grid-template-columns: 300px minmax(0, 1fr); }
.at-cols-3 { grid-template-columns: 240px minmax(0, 1fr) 300px; }
/* Workspace: side column scrolls on its own, the main area stays in view. */
.at-workspace { display: grid; grid-template-columns: 300px minmax(0, 1fr); gap: 24px;
  height: calc(100vh - var(--chrome-h) - 62px); min-height: 560px; }
.at-workspace > .side { overflow-y: auto; padding-right: 6px; margin-right: -6px; }
.at-workspace > .side > * + * { margin-top: 16px; }
.at-workspace > .area { min-width: 0; display: flex; flex-direction: column; gap: 16px; }
.at-stack > * + * { margin-top: 24px; }
.at-stack-sm > * + * { margin-top: 12px; }
.at-row { display: flex; gap: 12px; align-items: center; }
.at-row.wrap { flex-wrap: wrap; }
.at-grow { flex: 1; min-width: 0; }
.at-muted { color: var(--muted); }
.at-small { font-size: 13px; line-height: 18px; }
.at-mono { font-variant-numeric: tabular-nums; }
/* Panels */
.at-panel { background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius-md); }
.at-panel-head { padding: 12px 20px; border-bottom: 1px solid var(--divider);
  font-size: 12px; font-weight: 600; letter-spacing: .08em; text-transform: uppercase;
  color: var(--text-2); display: flex; justify-content: space-between; align-items: center;
  gap: 12px; min-height: 48px; }
.at-panel-head .extra { text-transform: none; letter-spacing: 0; font-weight: 500; font-size: 13px;
  color: var(--muted); }
.at-panel-body { padding: 20px; }
.at-panel-body.flush { padding: 0; }
.at-panel-body.tight { padding: 12px; }
/* Form fields */
.at-field { margin-bottom: 18px; }
.at-field:last-child { margin-bottom: 0; }
.at-has-help { cursor: help; text-decoration: underline dotted var(--muted); text-underline-offset: 3px; }
.at-field-label { display: flex; justify-content: space-between; font-size: 14px; font-weight: 500;
  color: var(--heading); margin-bottom: 6px; }
.at-field-value { font-variant-numeric: tabular-nums; color: var(--primary); font-weight: 600; }
.at-field-hint { font-size: 12px; line-height: 16px; color: var(--muted); margin-top: 4px; }
.at-readonly { padding: 8px 12px; border: 1px solid var(--border); border-radius: var(--radius-sm);
  background: var(--surface-2); font-size: 14px; }
.at-input, select.at-input, textarea.at-input { width: 100%; padding: 7px 12px; font-size: 15px;
  border: 1px solid var(--border); border-radius: var(--radius-sm); background: var(--surface);
  color: var(--text); outline: none; user-select: text; -webkit-user-select: text; }
.at-input:focus { border-color: var(--primary); box-shadow: 0 0 0 3px var(--primary-lightest); }
textarea.at-input { resize: vertical; min-height: 72px; line-height: 22px; }
select.at-input { appearance: none; -webkit-appearance: none; padding-right: 32px;
  background-image: linear-gradient(45deg, transparent 50%, var(--primary) 50%),
    linear-gradient(135deg, var(--primary) 50%, transparent 50%);
  background-position: calc(100% - 19px) 55%, calc(100% - 14px) 55%; background-size: 5px 5px;
  background-repeat: no-repeat; }
input[type=range] { -webkit-appearance: none; appearance: none; width: 100%; height: 4px;
  border-radius: 2px; background: var(--border); outline: none; margin: 10px 0; }
input[type=range]::-webkit-slider-thumb { -webkit-appearance: none; width: 18px; height: 18px;
  border-radius: 50%; background: var(--surface); border: 2px solid var(--primary); cursor: pointer; }
input[type=range]:focus-visible::-webkit-slider-thumb { box-shadow: 0 0 0 3px var(--highlight); }
/* Double range slider: two stacked inputs, only the thumbs take pointer events. */
.at-range2 { position: relative; height: 24px; margin: 4px 0; }
.at-range2 .track, .at-range2 .fill { position: absolute; top: 10px; height: 4px; border-radius: 2px; }
.at-range2 .track { left: 0; right: 0; background: var(--border); }
.at-range2 .fill { background: var(--primary); }
.at-range2 .grip { position: absolute; top: 0; height: 24px; z-index: 1; cursor: grab; touch-action: none; }
.at-range2 .grip.dragging { cursor: grabbing; }
.at-range2 input[type=range] { position: absolute; left: 0; top: 0; margin: 10px 0; background: none;
  pointer-events: none; }
.at-range2 input[type=range]::-webkit-slider-thumb { pointer-events: auto; position: relative; z-index: 2; }
/* Buttons */
.at-btn-row { display: flex; gap: 12px; }
.at-btn { height: 40px; border-radius: var(--radius-sm); font: 500 16px/24px var(--font);
  cursor: pointer; border: 1px solid var(--primary); background: var(--surface); color: var(--primary);
  padding: 7px 14px; white-space: nowrap; display: inline-flex; align-items: center;
  justify-content: center; gap: 8px; }
.at-btn svg { width: 18px; height: 18px; }
.at-btn:hover { background: var(--primary-lightest); }
.at-btn.primary { background: var(--accent); border-color: var(--accent); color: var(--on-accent); }
.at-btn.primary:hover { background: var(--accent-dark); border-color: var(--accent-dark); }
.at-btn.action { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }
.at-btn.action:hover { background: var(--primary-dark); }
.at-btn.ghost { border-color: transparent; }
.at-btn.danger { border-color: var(--danger); color: var(--danger); }
.at-btn.danger.on { background: var(--danger); color: #fff; }
.at-btn.at-small { height: 32px; font-size: 14px; padding: 4px 10px; }
.at-btn.block { width: 100%; }
.at-btn-row .at-btn.primary, .at-btn-row .at-btn.busy { flex: 1 1 auto; }
.at-btn-row .at-btn:not(.primary):not(.busy) { flex: 0 0 auto; }
.at-btn:focus-visible { outline: 2px solid var(--highlight); outline-offset: 2px; }
.at-btn.busy, .at-btn[disabled] { background: var(--divider); border-color: var(--divider);
  color: var(--muted); cursor: default; }
/* Segmented control */
.at-seg { display: inline-flex; border: 1px solid var(--primary); border-radius: var(--radius-sm);
  overflow: hidden; }
.at-seg.block { display: flex; }
.at-seg button { flex: 1; border: 0; background: var(--surface); color: var(--primary); font: 500 14px/20px var(--font);
  padding: 6px 12px; cursor: pointer; white-space: nowrap; }
.at-seg button + button { border-left: 1px solid var(--primary); }
.at-seg button.active { background: var(--primary); color: var(--on-primary); }
/* Switch */
.at-switch { display: flex; align-items: center; justify-content: space-between; gap: 12px;
  font-size: 14px; font-weight: 500; color: var(--heading); cursor: pointer; padding: 4px 0; }
.at-switch .knob { width: 36px; height: 20px; border-radius: 10px; background: var(--neutral);
  position: relative; transition: background .15s; flex: none; }
.at-switch .knob::after { content: ""; position: absolute; top: 2px; left: 2px; width: 16px; height: 16px;
  border-radius: 50%; background: #fff; transition: left .15s; }
.at-switch.on .knob { background: var(--accent); }
.at-switch.on .knob::after { left: 18px; }
/* Progress */
.at-progress { height: 6px; border-radius: 3px; background: var(--divider); overflow: hidden;
  margin: 8px 0 6px; }
.at-progress > div { height: 100%; background: var(--accent); transition: width .15s linear; }
.at-status-line { font-size: 14px; color: var(--text-2); }
/* Chips and badges */
.at-chip { display: inline-flex; align-items: center; gap: 6px; padding: 0 10px; border-radius: 12px;
  font-size: 13px; line-height: 22px; font-weight: 500; white-space: nowrap; }
.at-chip.ok   { background: var(--accent-lightest); color: var(--accent-dark); }
.at-chip.warn { background: var(--warn-bg); color: var(--warn-dark); }
.at-chip.err  { background: var(--danger-bg); color: var(--danger-dark); }
.at-chip.info { background: var(--primary-lightest); color: var(--primary); }
.at-chip.neutral { background: var(--divider); color: var(--text-2); }
/* Tables */
table.at-data { width: 100%; border-collapse: collapse; font-size: 14px; }
table.at-data th { text-align: left; font-size: 12px; font-weight: 600; letter-spacing: .06em;
  text-transform: uppercase; color: var(--muted); padding: 10px 14px;
  border-bottom: 1px solid var(--border); position: sticky; top: 0; background: var(--surface); }
table.at-data td { padding: 9px 14px; border-bottom: 1px solid var(--divider);
  font-variant-numeric: tabular-nums; }
table.at-data tr.click { cursor: pointer; }
table.at-data tr.click:hover td { background: var(--surface-2); }
table.at-data tr.sel td { background: var(--primary-lightest); }
table.at-data tr.sel td:first-child { box-shadow: inset 3px 0 0 var(--primary); }
.at-empty { padding: 32px 20px; text-align: center; color: var(--muted); font-size: 14px; }
.at-scroll { overflow: auto; }
/* Key-value list */
.at-kv { display: grid; grid-template-columns: auto 1fr; gap: 6px 16px; font-size: 14px; }
.at-kv dt { color: var(--muted); }
.at-kv dd { margin: 0; font-variant-numeric: tabular-nums; color: var(--heading); text-align: right; }
.at-callout { display: flex; gap: 12px; padding: 12px 16px; border-radius: var(--radius-md);
  font-size: 14px; line-height: 20px; border-left: 4px solid; }
.at-callout.warn { background: var(--warn-bg); border-color: var(--warn); color: var(--warn-dark); }
.at-callout.info { background: var(--primary-lightest); border-color: var(--primary); color: var(--primary-darker); }
.at-callout.ok { background: var(--accent-lightest); border-color: var(--accent); color: var(--accent-dark); }
.at-spinner { width: 16px; height: 16px; border: 2px solid var(--border); border-top-color: var(--primary);
  border-radius: 50%; animation: spin .8s linear infinite; flex: none; }
@keyframes spin { to { transform: rotate(360deg); } }
/* Dark viewports for image data */
.at-viewport { background: var(--viewer-bg); border-radius: var(--radius-md); overflow: hidden;
  color: var(--viewer-fg); position: relative; }
.at-vp-bar { display: flex; align-items: center; gap: 16px; padding: 8px 14px; font-size: 13px;
  border-top: 1px solid rgba(255,255,255,.08); font-variant-numeric: tabular-nums; color: var(--viewer-dim); }
.at-vp-bar b { color: #fff; font-weight: 500; }
.at-vp-bar .rec { color: var(--viewer-rec); font-weight: 600; }
.at-transport { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; }
.at-tp-keys { display: inline-flex; border: 1px solid var(--border); border-radius: var(--radius-sm); overflow: hidden;
  box-shadow: 0 1px 0 rgba(0,0,0,.06); }
.at-tp-btn { display: inline-flex; flex-direction: column; align-items: center; justify-content: center; gap: 1px;
  width: 58px; height: 50px; border: none; border-right: 1px solid var(--border); background: var(--surface);
  color: var(--text); font: 600 10px/12px var(--font); letter-spacing: .06em; text-transform: uppercase; cursor: pointer; }
.at-tp-btn:last-child { border-right: none; }
.at-tp-btn svg { width: 20px; height: 20px; fill: currentColor; stroke: none; }
.at-tp-btn:hover { background: var(--surface-2); }
.at-tp-btn.on, .at-tp-btn.on-stop { background: var(--surface-2); box-shadow: inset 0 2px 4px rgba(0,0,0,.18); }
.at-tp-btn.play.on { color: var(--accent); }
.at-tp-btn.rec { color: var(--danger); }
.at-tp-btn.rec.on { background: var(--danger); color: #fff; box-shadow: inset 0 2px 4px rgba(0,0,0,.25); }
.at-tp-btn.rec.on svg { animation: at-tp-blink 1s steps(2, start) infinite; }
@keyframes at-tp-blink { to { visibility: hidden; } }
.at-tp-counter { font: 500 13px/18px var(--font-mono, ui-monospace, monospace); color: var(--text-2);
  font-variant-numeric: tabular-nums; }
.at-toolbar { display: flex; align-items: center; gap: 8px; padding: 8px 10px;
  border-bottom: 1px solid rgba(255,255,255,.08); }
.at-toolbar .tb { height: 32px; padding: 0 12px; border-radius: var(--radius-sm); border: 1px solid rgba(255,255,255,.15);
  background: transparent; color: var(--viewer-fg); font: 500 14px/20px var(--font); cursor: pointer;
  display: inline-flex; align-items: center; gap: 6px; white-space: nowrap; }
.at-toolbar > span { white-space: nowrap; }
.at-toolbar .tb svg { width: 16px; height: 16px; }
.at-toolbar .tb:hover { background: rgba(255,255,255,.08); }
.at-toolbar .tb.on { background: var(--viewer-on); border-color: var(--viewer-on); color: #fff; }
.at-toolbar .tb.rec.on { background: var(--danger); border-color: var(--danger); }
.at-toolbar .sep { width: 1px; height: 20px; background: rgba(255,255,255,.15); margin: 0 4px; }
/* KPI tiles */
.at-tiles { display: grid; grid-template-columns: repeat(auto-fill, minmax(210px, 1fr)); gap: 16px; }
.at-tile { background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius-md);
  padding: 14px 16px 10px; }
.at-tile .lbl { font-size: 12px; font-weight: 600; letter-spacing: .06em; text-transform: uppercase;
  color: var(--muted); display: flex; justify-content: space-between; align-items: center; }
.at-tile .val { font-size: 28px; line-height: 36px; font-weight: 600; color: var(--heading);
  font-variant-numeric: tabular-nums; margin-top: 4px; }
.at-tile .val small { font-size: 15px; font-weight: 500; color: var(--muted); margin-left: 4px; }
.at-tile img { width: 100%; height: 40px; display: block; margin-top: 6px; }
.at-tile.warn { border-color: var(--warn); box-shadow: inset 0 3px 0 var(--warn); }
.at-tile.err { border-color: var(--danger); box-shadow: inset 0 3px 0 var(--danger); }
.at-stat-strip { display: grid; grid-template-columns: repeat(4, 1fr); gap: 1px; background: var(--divider); }
.at-stat-strip > div { background: var(--surface); padding: 10px 16px; }
.at-stat-strip .k { font-size: 12px; color: var(--muted); text-transform: uppercase; letter-spacing: .06em;
  font-weight: 600; }
.at-stat-strip .v { font-size: 20px; font-weight: 600; color: var(--heading); font-variant-numeric: tabular-nums; }
.at-layout-sidebar > .at-statusbar { grid-column: 2; }
.at-statusbar { display: flex; gap: 24px; align-items: center; padding: 0 16px;
  border-top: 1px solid var(--border); background: var(--surface); font-size: 12px;
  color: var(--muted); }
.at-statusbar .right { margin-left: auto; }
/* Log: badge in the status bar, drawer above it, table of messages */
.at-log-badge { border: 1px solid var(--border); background: var(--surface); color: var(--muted); border-radius: 10px;
  padding: 0 8px; font: 500 11px/18px var(--font); cursor: pointer; }
.at-log-badge.warn { color: var(--warn); border-color: var(--warn); }
.at-log-badge.error { color: white; background: var(--danger); border-color: var(--danger); }
.at-log-drawer { display: none; position: fixed; right: 16px; bottom: 34px; width: min(900px, 80vw); z-index: 50;
  background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius-sm);
  box-shadow: 0 8px 24px rgba(0,0,0,0.18); color: var(--text); }
.at-log-drawer.open { display: block; }
.at-log-drawer-head { display: flex; justify-content: space-between; align-items: center; padding: 6px 12px;
  border-bottom: 1px solid var(--border); }
.at-log-head { display: flex; gap: 8px; align-items: center; justify-content: space-between; padding: 6px 12px; }
.at-log-list { overflow-y: auto; font: 12px/1.4 ui-monospace, Menlo, monospace; padding: 0 12px 8px; }
.at-log-row { display: grid; grid-template-columns: 64px 48px 140px 1fr; gap: 8px; padding: 2px 0;
  border-bottom: 1px solid var(--border); white-space: pre-wrap; word-break: break-word; }
.at-log-row .src { color: var(--muted); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.at-log-row.warn .lv { color: var(--warn); }
.at-log-row.error .lv { color: var(--danger); font-weight: 600; }
.at-log-row.error .msg { color: var(--danger); }

/* Wordmark for themes without a logo */
.at-wordmark { display: flex; align-items: center; gap: 10px; color: var(--primary); font-size: 20px; white-space: nowrap;
  font-weight: 600; line-height: 26px; }
.at-wordmark svg { width: 30px; height: 30px; flex: none; }

/* Theme switcher in the header */
.at-theme-switch { display: flex; align-items: center; gap: 10px; font-size: 13px; color: var(--muted); }
.at-theme-switch .at-seg button { padding: 4px 12px; font-size: 13px; }

/* Layout helpers */
.at-row { display: flex; min-width: 0; }
.at-col { display: flex; flex-direction: column; min-width: 0; }
.at-grid { display: grid; }

/* Checkbox and radio */
.at-check, .at-radio { display: flex; align-items: center; gap: 10px; cursor: pointer; font-size: 15px;
  padding: 4px 0; color: var(--text); }
.at-box { width: 18px; height: 18px; border-radius: 3px; border: 2px solid var(--neutral); flex: none;
  display: flex; align-items: center; justify-content: center; color: transparent; font-size: 12px;
  font-weight: 700; transition: all .12s; }
.at-check.on .at-box { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }
.at-dot { width: 18px; height: 18px; border-radius: 50%; border: 2px solid var(--neutral); flex: none;
  position: relative; transition: border-color .12s; }
.at-radio.on .at-dot { border-color: var(--primary); }
.at-radio.on .at-dot::after { content: ""; position: absolute; inset: 3px; border-radius: 50%;
  background: var(--primary); }
.at-radios.inline { display: flex; gap: 20px; flex-wrap: wrap; }

/* Number input */
.at-num { display: flex; align-items: stretch; height: 38px; border: 1px solid var(--border);
  border-radius: var(--radius-sm); background: var(--surface); overflow: hidden; }
.at-num:focus-within { border-color: var(--primary); box-shadow: 0 0 0 3px var(--primary-lightest); }
.at-num-field { flex: 1; min-width: 0; border: 0; outline: none; padding: 0 10px; font: 500 15px var(--font);
  color: var(--text); text-align: right; font-variant-numeric: tabular-nums; background: none;
  user-select: text; -webkit-user-select: text; }
.at-num-unit { display: flex; align-items: center; padding-right: 10px; color: var(--muted); font-size: 14px; }
.at-num-btn { width: 34px; border: 0; background: var(--surface-2); color: var(--primary); font-size: 18px;
  cursor: pointer; flex: none; }
.at-num-btn:hover { background: var(--primary-lightest); }

/* Tabs */
.at-tabbar { display: flex; gap: 4px; border-bottom: 1px solid var(--border); margin-bottom: 16px; }
.at-tab { border: 0; background: none; padding: 10px 14px; font: 500 15px var(--font); color: var(--muted);
  cursor: pointer; border-bottom: 2px solid transparent; margin-bottom: -1px; }
.at-tab:hover { color: var(--text); }
.at-tab.active { color: var(--primary); border-bottom-color: var(--primary); }
.at-pane.hidden { display: none; }

/* Modal */
.at-backdrop { position: fixed; inset: 0; z-index: 900; background: rgba(10, 20, 30, .45);
  display: flex; align-items: center; justify-content: center; opacity: 0; pointer-events: none;
  transition: opacity .15s; }
.at-backdrop.open { opacity: 1; pointer-events: auto; }
.at-modal { background: var(--surface); border-radius: var(--radius-lg); box-shadow: 0 20px 48px rgba(0,0,0,.25);
  transform: translateY(8px); transition: transform .15s; max-height: calc(100vh - 48px); display: flex;
  flex-direction: column; outline: none; }
.at-backdrop.open .at-modal { transform: none; }
.at-modal-head { display: flex; justify-content: space-between; align-items: center; padding: 16px 20px;
  font-size: 18px; font-weight: 600; color: var(--heading); border-bottom: 1px solid var(--divider); }
.at-modal-body { padding: 20px; overflow: auto; }
.at-modal-foot { display: flex; justify-content: flex-end; gap: 12px; padding: 14px 20px;
  border-top: 1px solid var(--divider); }
.at-x { border: 0; background: none; font-size: 24px; line-height: 1; color: var(--muted); cursor: pointer; }

/* Tooltip */
.at-tip { position: relative; display: inline-flex; }
.at-tip::after { content: attr(data-tip); position: absolute; left: 50%; bottom: calc(100% + 8px);
  transform: translateX(-50%) translateY(4px); background: var(--heading); color: var(--surface); font-size: 13px;
  line-height: 18px; padding: 5px 9px; border-radius: var(--radius-sm); white-space: nowrap; opacity: 0;
  pointer-events: none; transition: all .12s; z-index: 950; }
.at-tip.bottom::after { bottom: auto; top: calc(100% + 8px); transform: translateX(-50%) translateY(-4px); }
.at-tip:hover::after { opacity: 1; transform: translateX(-50%); }

/* Toasts */
.at-toasts { position: fixed; right: 24px; bottom: 40px; z-index: 1000; display: flex; flex-direction: column;
  gap: 10px; pointer-events: none; }
.at-toasts > div { display: flex; flex-direction: column; gap: 10px; align-items: flex-end; }
.at-toast { min-width: 240px; max-width: 420px; padding: 12px 16px; border-radius: var(--radius-md);
  background: var(--surface); box-shadow: 0 8px 24px rgba(0,0,0,.18); border-left: 4px solid var(--primary);
  font-size: 14px; color: var(--text); animation: at-in .2s ease-out; }
.at-toast.ok { border-left-color: var(--accent); }
.at-toast.warn { border-left-color: var(--warn); }
.at-toast.err { border-left-color: var(--danger); }
@keyframes at-in { from { opacity: 0; transform: translateY(8px); } }

/* Widget contract: disabled wrapper and validation */
.at-w { display: contents; }
.at-disabled { pointer-events: none; }
.at-disabled > * { opacity: .45; filter: grayscale(.4); }
.at-field-error { font-size: 12px; line-height: 16px; color: var(--danger); margin-top: 4px; font-weight: 500; }
.at-field.invalid .at-input, .at-field.invalid .at-num { border-color: var(--danger); }
.at-field.invalid .at-input:focus { box-shadow: 0 0 0 3px var(--danger-bg); }

/* Light / dark toggle in the header */
.at-mode-toggle { width: 36px; height: 32px; border: 1px solid var(--border); border-radius: var(--radius-sm);
  background: var(--surface); color: var(--text-2); cursor: pointer; display: inline-flex;
  align-items: center; justify-content: center; }
.at-mode-toggle:hover { background: var(--surface-2); }
.at-mode-toggle svg { width: 18px; height: 18px; }

/* Menus */
.at-menu { position: relative; display: inline-block; outline: none; }
.at-menu-btn { display: inline-flex; align-items: center; gap: 8px; height: 32px; padding: 0 10px;
  border: 1px solid var(--border); border-radius: var(--radius-sm); background: var(--surface);
  color: var(--text); font: 500 14px var(--font); cursor: pointer; }
.at-menu-btn svg { width: 16px; height: 16px; }
.at-menu-btn .at-caret { font-size: 10px; color: var(--muted); }
.at-menu-list { position: absolute; top: calc(100% + 4px); left: 0; min-width: 220px; z-index: 800;
  background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius-md);
  box-shadow: 0 10px 28px rgba(0,0,0,.16); padding: 4px; display: none; }
.at-menu:focus-within .at-menu-list { display: block; }
.at-menu-item { display: flex; justify-content: space-between; gap: 24px; width: 100%; border: 0;
  background: none; padding: 7px 10px; border-radius: var(--radius-sm); font: 400 14px var(--font);
  color: var(--text); cursor: pointer; text-align: left; }
.at-menu-item:hover { background: var(--primary-lightest); color: var(--primary-darker); }
.at-menu-sep { height: 1px; background: var(--divider); margin: 4px 6px; }
.at-kbd { color: var(--muted); font-size: 12px; font-variant-numeric: tabular-nums; }
.at-header > .at-row { flex: none; }
.at-pre { margin: 0; padding: 10px 12px; background: var(--surface-2); border: 1px solid var(--divider);
  border-radius: var(--radius-sm); font: 12px/18px ui-monospace, Menlo, monospace; color: var(--text);
  max-height: 220px; overflow: auto; white-space: pre-wrap; user-select: text; -webkit-user-select: text; }

/* Data table */
.at-datatable { display: flex; flex-direction: column; min-width: 0; }
.at-table-search { padding: 0 0 10px; }
.at-table-scroll { overflow: auto; border: 1px solid var(--border); border-radius: var(--radius-sm); }
.at-table th, .at-table td { white-space: nowrap; }
.at-table th.sortable { cursor: pointer; user-select: none; }
.at-table th.sortable:hover { color: var(--text); }
.at-sort { color: var(--primary); font-size: 10px; }
.at-table .al-right { text-align: right; }
.at-table .al-center { text-align: center; }
.at-empty-row { text-align: center; color: var(--muted); padding: 24px !important; }
.at-table-foot { font-size: 12px; color: var(--muted); padding: 6px 2px 0; }

/* Tree */
.at-tree { font-size: 14px; padding: 4px 0; }
.at-trow { display: flex; align-items: center; gap: 6px; padding: 5px 10px; cursor: pointer;
  border-left: 3px solid transparent; white-space: nowrap; color: var(--text); }
.at-trow:hover { background: var(--surface-2); }
.at-trow.sel { background: var(--primary-lightest); border-left-color: var(--primary); color: var(--primary-darker);
  font-weight: 500; }
.at-trow svg { width: 16px; height: 16px; color: var(--primary); flex: none; }
.at-tcaret { width: 14px; color: var(--muted); transition: transform .12s; display: inline-block; flex: none;
  text-align: center; }
.at-caret-sp { width: 14px; flex: none; }
.at-tnode.closed > .at-trow .at-tcaret { transform: rotate(-90deg); }
.at-tnode.closed > .at-tkids { display: none; }
.at-tlabel { overflow: hidden; text-overflow: ellipsis; }
.at-tbadge { margin-left: auto; color: var(--muted); font-size: 12px; padding-left: 12px; }

/* Accordion */
.at-accordion { border: 1px solid var(--border); border-radius: var(--radius-md); overflow: hidden; }
.at-acc + .at-acc { border-top: 1px solid var(--divider); }
.at-acc summary { list-style: none; display: flex; justify-content: space-between; align-items: center;
  padding: 12px 16px; cursor: pointer; font-weight: 500; color: var(--heading); background: var(--surface); }
.at-acc summary::-webkit-details-marker { display: none; }
.at-acc summary:hover { background: var(--surface-2); }
.at-acc-caret { color: var(--muted); transition: transform .15s; transform: rotate(-90deg); }
.at-acc[open] .at-acc-caret { transform: none; }
.at-acc-body { padding: 4px 16px 16px; background: var(--surface); }

/* Splitter */
.at-split { display: flex; min-height: 0; min-width: 0; }
.at-split.v { flex-direction: column; }
.at-split > .at-pane1 { flex: 0 0 auto; min-width: 0; min-height: 0; overflow: auto; }
.at-split > .at-pane2 { flex: 1 1 0; min-width: 0; min-height: 0; overflow: auto; }
.at-gutter { flex: none; background: var(--divider); position: relative; touch-action: none; }
.at-split.h > .at-gutter { width: 6px; cursor: col-resize; margin: 0 6px; border-radius: 3px; }
.at-split.v > .at-gutter { height: 6px; cursor: row-resize; margin: 6px 0; border-radius: 3px; }
.at-gutter:hover, .at-split.dragging > .at-gutter { background: var(--primary-light); }
.at-split.dragging { user-select: none; }
.at-split.dragging iframe, .at-split.dragging canvas { pointer-events: none; }

/* Context menu */
.at-ctx { position: fixed; display: none; }
.at-ctx.open { display: block; }
.at-ctx-host { display: contents; }

/* Instruments */
.at-unit { font-size: .6em; color: var(--muted); margin-left: 4px; font-weight: 500; }
.at-inst-label { font-size: 12px; font-weight: 600; letter-spacing: .06em; text-transform: uppercase;
  color: var(--muted); text-align: center; margin-top: 2px; }
.at-knob { display: inline-flex; flex-direction: column; align-items: center; cursor: ns-resize;
  touch-action: none; user-select: none; }
.at-knob svg { display: block; overflow: visible; }
.at-knob-val { font-size: 18px; font-weight: 600; color: var(--heading); font-variant-numeric: tabular-nums;
  margin-top: -6px; }
.at-gauge { display: inline-flex; flex-direction: column; align-items: center; }
.at-g-val { font-size: 24px; font-weight: 600; color: var(--heading); font-variant-numeric: tabular-nums;
  margin-top: -18px; }
.at-g-val.warn { color: var(--warn-dark); } .at-g-val.alarm { color: var(--danger); }
.at-lamp { display: inline-flex; align-items: center; gap: 10px; font-size: 14px; color: var(--text); }
.at-lamp-dot { width: 14px; height: 14px; border-radius: 50%; flex: none; background: var(--neutral); }
.at-lamp-dot.ok { background: var(--accent); box-shadow: 0 0 0 4px var(--accent-lightest), 0 0 8px var(--accent); }
.at-lamp-dot.warn { background: var(--warn); box-shadow: 0 0 0 4px var(--warn-bg), 0 0 8px var(--warn); }
.at-lamp-dot.err { background: var(--danger); box-shadow: 0 0 0 4px var(--danger-bg), 0 0 10px var(--danger);
  animation: at-blink 1s steps(2, start) infinite; }
.at-lamp-dot.info { background: var(--primary); box-shadow: 0 0 0 4px var(--primary-lightest); }
@keyframes at-blink { to { opacity: .25; } }
.at-readout { background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius-md);
  padding: 12px 16px 10px; min-width: 160px; }
.at-readout.warn { border-color: var(--warn); box-shadow: inset 0 3px 0 var(--warn); }
.at-readout.alarm { border-color: var(--danger); box-shadow: inset 0 3px 0 var(--danger); }
.at-ro-label { font-size: 12px; font-weight: 600; letter-spacing: .06em; text-transform: uppercase; color: var(--muted); }
.at-ro-val { font-size: 34px; line-height: 42px; font-weight: 600; color: var(--heading);
  font-variant-numeric: tabular-nums; }
.at-readout.alarm .at-ro-val { color: var(--danger); }
.at-ro-spark { width: 100%; height: 32px; display: block; margin-top: 4px; opacity: .8; }
.at-levelmeter { display: inline-flex; flex-direction: column; align-items: center; gap: 6px; }
.at-lm-bar { background: var(--divider); border-radius: 4px; overflow: hidden; position: relative; }
.at-levelmeter.v .at-lm-bar { width: 18px; display: flex; flex-direction: column; justify-content: flex-end; }
.at-levelmeter.h .at-lm-bar { height: 14px; }
.at-lm-fill { transition: height .2s, width .2s; background-position: bottom left; }
.at-levelmeter.v .at-lm-fill { width: 100%; }
.at-levelmeter.h .at-lm-fill { height: 100%; }

/* Oscilloscope */
.at-scope .at-toolbar { flex-wrap: wrap; }
.at-scope-lbl { font-size: 12px; color: var(--viewer-dim); margin: 0 2px 0 8px; }
.at-scope-sel { width: auto; padding: 3px 26px 3px 8px; font-size: 13px; background-color: transparent;
  color: var(--viewer-fg); border-color: rgba(255,255,255,.18); }
.at-scope input[type=range] { background: rgba(255,255,255,.18); }

/* Wizard */
.at-wizard { display: grid; grid-template-columns: 260px minmax(0, 1fr); gap: 20px; align-items: start; }
.at-steps { padding: 8px 0; }
.at-step { display: flex; gap: 12px; padding: 10px 16px; cursor: pointer; position: relative; }
.at-step:not(:last-child)::after { content: ""; position: absolute; left: 31px; top: 42px; bottom: -6px;
  width: 2px; background: var(--divider); }
.at-step.done:not(:last-child)::after { background: var(--accent-light); }
.at-step .num { width: 32px; height: 32px; border-radius: 50%; flex: none; display: flex; align-items: center;
  justify-content: center; font-weight: 600; font-size: 14px; border: 2px solid var(--border);
  color: var(--muted); background: var(--surface); z-index: 1; }
.at-step.done .num { background: var(--accent); border-color: var(--accent); color: var(--on-accent); }
.at-step.current .num { border-color: var(--primary); color: var(--primary); box-shadow: 0 0 0 4px var(--primary-lightest); }
.at-step.current { background: var(--primary-lightest); }
.at-step .st { font-size: 14px; font-weight: 500; color: var(--heading); line-height: 18px; margin-top: 2px; }
.at-step .ss { font-size: 12px; color: var(--muted); line-height: 16px; }
.at-step.locked { cursor: default; } .at-step.locked .st { color: var(--muted); }
.at-wizard-foot { display: flex; align-items: center; gap: 12px; padding: 14px 20px; border-top: 1px solid var(--divider); }

/* Sortable list */
.at-sortable { display: flex; flex-direction: column; gap: 6px; }
.at-sort-item { display: flex; align-items: center; gap: 10px; padding: 8px 12px; background: var(--surface);
  border: 1px solid var(--border); border-radius: var(--radius-md); transition: transform .15s; }
.at-sort-item.dragging { transition: none; z-index: 5; position: relative; box-shadow: 0 8px 20px rgba(0,0,0,.18);
  border-color: var(--primary-light); }
.at-sort-handle { cursor: grab; color: var(--muted); font-size: 16px; touch-action: none; user-select: none; padding: 0 2px; }
.at-sort-item.dragging .at-sort-handle { cursor: grabbing; }
.at-narrow { max-width: 560px; }

/* Compact header (topnav, single) */
.at-header.compact { height: auto; min-height: 76px; padding: 12px 32px; }
.at-header.compact h1 { font-size: 22px; line-height: 28px; margin: 0; }
.at-header.compact .at-crumbs { display: none; }
.at-header.compact .at-lede { font-size: 14px; }
.at-header .at-menus { display: flex; gap: 4px; }

/* Top navigation */
.at-topnav { height: 56px; flex: none; display: flex; align-items: center; gap: 20px; padding: 0 24px;
  background: var(--surface); border-bottom: 1px solid var(--border); }
.at-tn-logo { display: flex; align-items: center; }
.at-tn-logo .at-logo { max-height: 38px; width: auto; max-width: 180px; }
.at-tn-logo .at-wordmark { font-size: 18px; }
.at-tn-logo .at-wordmark svg { width: 24px; height: 24px; }
.at-tn-links { display: flex; gap: 2px; height: 100%; }
.at-tn-item { display: flex; align-items: center; gap: 8px; padding: 0 12px; cursor: pointer; font-size: 15px;
  color: var(--text-2); border-bottom: 2px solid transparent; white-space: nowrap; }
.at-tn-item svg { width: 17px; height: 17px; }
.at-tn-item:hover { color: var(--heading); background: var(--surface-2); }
.at-tn-item.active { color: var(--primary); border-bottom-color: var(--primary); font-weight: 500; }

/* Menu bar, toolbar and page tabs (classic desktop program) */
.at-menubar { height: 36px; flex: none; display: flex; align-items: center; gap: 2px; padding: 0 8px;
  background: var(--surface-2); border-bottom: 1px solid var(--border); }
.at-menubar .mb-title { font-weight: 600; color: var(--heading); padding: 0 12px 0 6px; font-size: 14px; }
.at-menubar .at-menu-btn { border-color: transparent; background: transparent; height: 28px; font-weight: 400; }
.at-menubar .at-menu-btn:hover, .at-menubar .at-menu:focus-within .at-menu-btn { background: var(--surface); border-color: var(--border); }
.at-menubar .at-menu-btn .at-caret { display: none; }
.at-menubar .at-theme-switch .at-seg button { padding: 2px 10px; font-size: 12px; }
.at-menubar .at-mode-toggle { height: 26px; width: 30px; }
.at-apptoolbar { flex: none; display: flex; align-items: center; gap: 6px; padding: 6px 12px;
  background: var(--surface); border-bottom: 1px solid var(--border); }
.at-apptoolbar .at-btn { height: 32px; font-size: 14px; padding: 4px 10px; }
.at-mb-tabs { flex: none; display: flex; gap: 2px; padding: 4px 12px 0; background: var(--surface);
  border-bottom: 1px solid var(--border); }
.at-mb-tab { display: inline-flex; align-items: center; gap: 7px; border: 1px solid transparent; border-bottom: 0;
  background: none; padding: 6px 14px; font: 400 14px var(--font); color: var(--text-2); cursor: pointer;
  border-radius: var(--radius-md) var(--radius-md) 0 0; margin-bottom: -1px; }
.at-mb-tab svg { width: 15px; height: 15px; }
.at-mb-tab:hover { color: var(--heading); }
.at-mb-tab.active { background: var(--surface-2); border-color: var(--border); color: var(--heading); font-weight: 500; }
.at-layout-menubar > .at-main > .at-content { padding: 20px 24px 24px; --content-pad: 44px; }

.at-menus { display: flex; gap: 4px; align-items: center; }
.at-switcher { flex: none; gap: 10px; }
select.at-input.compact-select { width: auto; height: 30px; padding: 0 28px 0 10px; font-size: 13px; line-height: 28px; }
.at-menubar select.at-input.compact-select { height: 26px; line-height: 24px; font-size: 12px; background-color: var(--surface); }
.at-topnav .at-tn-links { min-width: 0; overflow-x: auto; scrollbar-width: none; }
.at-topnav .at-tn-links::-webkit-scrollbar { display: none; }

/* Density :compact (class at-compact around the app): narrow margins, panels with a one-line head,
   smaller controls. --content-pad is the vertical padding of .at-content. */
.at-compact .at-main > .at-content { padding: 8px 12px 10px; --content-pad: 18px; }
.at-compact .at-panel-head { padding: 3px 8px; min-height: 0; border-bottom: none; font-size: 13px; letter-spacing: 0;
  text-transform: none; color: var(--text); font-weight: 600; }
.at-compact .at-panel-body { padding: 8px 10px; }
.at-compact .at-panel-body.tight { padding: 6px 8px; }
.at-compact .at-field { margin-bottom: 10px; }
.at-compact .at-cols, .at-compact .at-workspace { gap: 12px; }
.at-compact .at-tabbar { margin-bottom: 8px; }
.at-compact .at-tab { padding: 4px 12px; }
.at-compact .at-field-label { font-size: 13px; margin-bottom: 2px; }
.at-compact .at-field-hint { margin-top: 2px; }
.at-compact .at-btn:not(.at-small) { height: 30px; font-size: 14px; line-height: 20px; padding: 3px 10px; }
.at-compact .at-input { padding: 4px 8px; font-size: 14px; }
.at-compact select.at-input:not(.compact-select) { padding: 4px 32px 4px 8px; font-size: 14px; }
.at-compact .at-num { height: 30px; }
.at-compact .at-num-field { font-size: 14px; }
.at-compact .at-num-btn { width: 26px; font-size: 15px; }
.at-compact .at-seg button { font-size: 13px; line-height: 18px; padding: 4px 10px; }
.at-compact .at-kv { gap: 2px 12px; font-size: 13px; }
.at-compact table.at-data th { padding: 4px 10px; font-size: 11px; }
.at-compact table.at-data td { padding: 3px 10px; font-size: 13px; }

/* BonitoWidgets components read --bw-* variables. They point to the theme variables here, so the
   components follow theme and dark mode; :root:root outranks the defaults BonitoWidgets ships. */
:root:root { --bw-bg: var(--surface-2); --bw-bg-panel: var(--surface); --bw-bg-bar: var(--surface-2);
  --bw-bg-hover: var(--primary-lightest); --bw-bg-subtle: var(--surface-2);
  --bw-text: var(--text); --bw-text-muted: var(--muted); --bw-text-faint: var(--text-3);
  --bw-accent: var(--primary); --bw-accent-bg: var(--primary-lightest); --bw-accent-hover: var(--primary-dark);
  --bw-accent-fg: var(--on-primary); --bw-border: var(--border); --bw-border-strong: var(--neutral);
  --bw-success: var(--accent); --bw-error: var(--danger); --bw-warning: var(--warn);
  --bw-font: var(--font); --bw-radius: var(--radius-md); --bw-radius-sm: var(--radius-sm); }
"""
