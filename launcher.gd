extends Control
# Jump in the Night - Launcher ufficiale (Godot 4.x)
#
# File del progetto:
#   launcher.gd           interfaccia e logica (questo file)
#   scripts/settings.gd   impostazioni salvate e avvio automatico con Windows
#   hero.jpg, poster.jpg, logo.png   immagini ufficiali del gioco
#   ui/                   marchio del launcher e icone
#
# Struttura di questo file: avvio > finestra e barra laterale > pagine (Home, Libreria,
# Download, Impostazioni) > helper grafici > logica (versione, download, installazione).

const SettingsScript := preload("res://scripts/settings.gd")

const OWNER := "NightMer1512"
const REPO := "NightMer - Dani J Launcher"
const LAUNCHER_VERSION := "3.1.0"

# ---- il gioco
const GAME_TITLE := "Jump in the Night"
const GAME_FOLDER := "Jump in the Night"        # cartella che si trova DENTRO lo ZIP della release
const GAME_EXE := "Jump in the Night.exe"
const GAME_DESCRIPTION := "Scala una mappa verticale piena di piattaforme e ostacoli. I salti diventano sempre più difficili e non ci sono checkpoint: se cadi, ricominci da capo."
const GAME_GENRE := "Parkour 3D"
const GAME_PLATFORM := "Windows"
const GAME_TAGLINE := "Corri. Salta. Raggiungi la vetta."
const DEVELOPERS := "NightMer · Dani J"

# ---- immagini e font
const HERO_IMAGE := "res://hero.jpg"           # screenshot ufficiale (banner)
const COVER_IMAGE := "res://poster.jpg"        # copertina ufficiale
const LOGO_IMAGE := "res://logo.png"           # logo ufficiale del gioco
const LAUNCHER_MARK := "res://ui/launcher_mark.png"  # marchio NJ del launcher (indipendente dal gioco)
const CARD_IMAGE := "res://ui/card_jitn.jpg"         # immagine larga per la scheda nella Home
const ICON_DIR := "res://ui/"
const FONT_REGULAR := "res://fonts/inter-700.woff"
const FONT_BOLD := "res://fonts/inter-800.woff"
const MONTHS_IT := ["Gennaio", "Febbraio", "Marzo", "Aprile", "Maggio", "Giugno", "Luglio", "Agosto", "Settembre", "Ottobre", "Novembre", "Dicembre"]
const DESIGN_ORIGIN := Vector2(268, 48)           # origine dell'area pagine nel disegno 1672x941
const LOGO_RATIO := 0.589                       # altezza / larghezza del logo

# ---- download
const CHUNK_SIZE := 16 * 1024 * 1024            # dimensione di ogni blocco scaricato
const HASH_FAILED := 1000
const HEADERS_API := ["User-Agent: JumpInTheNightLauncher", "Accept: application/vnd.github+json"]
const HEADERS_DOWNLOAD := ["User-Agent: JumpInTheNightLauncher"]

enum State { CHECKING, NEEDS_UPDATE, DOWNLOADING, EXTRACTING, READY, ERROR }

# ---- palette: nero profondo, viola elettrico e lavanda
var col_bg := Color("050b1a")            # cornice esterna blu notte
var col_sidebar := Color("0b2f7e")       # barra laterale a icone
var col_panel := Color("f5f8ff")         # pannello centrale chiaro
var col_card := Color("ffffff")
var col_card2 := Color("eef3fc")
var col_line := Color("d5e2f5")
var col_acc := Color("1f6bff")           # blu principale (al posto del verde del video)
var col_acc_hover := Color("4d8dff")
var col_acc_dark := Color("dce9ff")
var col_nav_on := Color("ffffff")
var col_soft := Color("3a6fd8")
var col_text := Color("0b1a33")
var col_muted := Color("6b7c9a")
var col_muted_light := Color("4a5b7a")
var col_disabled := Color("e1e8f4")

var api_url := "https://api.github.com/repos/%s/%s/releases/latest" % [OWNER, REPO]
var scale_values: Array[float] = [0.9, 1.0, 1.1, 1.25]

# ---- stato
var settings
var state: State = State.CHECKING
var install_dir := ""
var zip_path := ""
var part_path := ""
var history_path := ""
var staging_dir := ""
var latest_version := ""
var download_url := ""
var expected_zip_size := 0
var expected_zip_digest := ""
var thread: Thread
var http: HTTPRequest
var font_bold: Font
var _tex_cache := {}

var _paused := false
var _range_ok := true
var _download_offset := 0
var _uninstall_confirm := false
var _speed_timer := 0.0
var _speed_last_bytes := 0
var _speed_mb := 0.0
var _io_last_size := 0
var _zip_bytes := 0
var _zip_ratio := 1.0
var _dir_callback := Callable()

# ---- interfaccia
var home_page: Control
var library_page: Control
var downloads_page: Control
var settings_page: Control
var overlay: Control
var file_dialog: FileDialog

var nav_home: Button
var nav_library: Button
var nav_downloads: Button
var nav_settings: Button
var quick_button: Button
var back_button: Button
var top_search: LineEdit
var dl_dot: PanelContainer
var profile_button: Button
var fav_button: Button
var current_page := 0
var page_history: Array = []
var _game_pid := -1
var _pid_timer := 0.0

# home
var action_button: Button
var action_play_icon: Control
var home_ring: RingGauge
var home_ring_pct: Label
var home_ring_cap: Label
var home_speed_label: Label
var home_size_label: Label
var home_version_legend: Label
var stat_installed: Label
var stat_latest: Label
var stat_size: Label
var stat_state: Label
var _home_tick := 0.0
var status_label: Label
var home_version_label: Label
var upd_latest_label: Label
var upd_installed_label: Label
var upd_state_label: Label
var notes_title: Label
var notes_label: Label

# libreria
var lib_tab := 0
var lib_tab_buttons: Array = []
var lib_filter_edit: LineEdit
var lib_cover_box: Control
var lib_status_dot: PanelContainer
var lib_status_label: Label
var lib_showing_label: Label
var lib_menu: PopupMenu
var det_installed_label: Label
var det_latest_label: Label
var det_size_label: Label
var det_path_label: Label
var library_action_button: Button
var uninstall_button: Button
var open_folder_button: Button

# download
var dl_active_card: Control
var dl_empty_card: Control
var dl_bar: ProgressBar
var dl_status_label: Label
var dl_size_label: Label
var dl_speed_label: Label
var dl_read_label: Label
var dl_write_label: Label
var dl_graph: SpeedGraph
var rd_graph: SpeedGraph
var wr_graph: SpeedGraph
var dl_pause_button: Button
var dl_cancel_button: Button
var recent_status_label: Label

# impostazioni e finestra di installazione
var settings_path_label: Label
var settings_note_label: Label
var settings_change_button: Button
var autostart_check: CheckButton
var updates_check: CheckButton
var anim_check: CheckButton
var scale_option: OptionButton
var dlg_root_edit: LineEdit
var dlg_path_label: Label
var dlg_update_check: CheckButton
var dlg_shortcut_check: CheckButton


# ================================================================ AVVIO

func _ready() -> void:
	settings = SettingsScript.new()
	var legacy_dir := ProjectSettings.globalize_path("user://game")
	var default_dir := ProjectSettings.globalize_path("user://games/JumpInTheNight")
	if FileAccess.file_exists(legacy_dir + "/version.txt"):
		default_dir = legacy_dir  # installazione fatta con le versioni precedenti del launcher
	settings.load_settings(default_dir)

	install_dir = settings.install_dir
	zip_path = ProjectSettings.globalize_path("user://update.zip")
	part_path = ProjectSettings.globalize_path("user://update.part")
	history_path = ProjectSettings.globalize_path("user://history.json")
	staging_dir = ProjectSettings.globalize_path("user://install-staging")
	DirAccess.make_dir_recursive_absolute(install_dir)

	var w := get_window()
	w.title = "Jump in the Night Launcher"
	w.min_size = Vector2i(1000, 562)
	w.size = Vector2i(1440, 810)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	w.borderless = true
	w.unresizable = false
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_factor = settings.ui_scale
	w.move_to_center()

	for c in get_children():
		c.queue_free()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_report_missing_assets()
	_setup_fonts()
	_build_ui()

	http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_request_completed)

	if settings.check_updates_on_start or not _is_installed():
		_check_for_updates()
	else:
		_set_state(State.READY, "Controllo automatico degli aggiornamenti disattivato", "PLAY", true)


func _exit_tree() -> void:
	if thread and thread.is_started():
		thread.wait_to_finish()


func _setup_fonts() -> void:
	var t := Theme.new()
	var regular := _font(FONT_REGULAR)
	if regular != null:
		t.default_font = regular
	for cls in ["Button", "OptionButton", "CheckButton", "LineEdit", "Label"]:
		t.set_color("font_color", cls, col_text)
	t.set_stylebox("panel", "PopupMenu", _box(Color.WHITE, 12, col_line))
	t.set_stylebox("hover", "PopupMenu", _box(col_acc_dark, 8))
	t.set_color("font_color", "PopupMenu", col_text)
	t.set_color("font_hover_color", "PopupMenu", col_text)
	theme = t
	font_bold = _font(FONT_BOLD)


# carica una texture: prima come risorsa importata, altrimenti direttamente dal file
func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var result: Texture2D = null
	if ResourceLoader.exists(path):
		result = load(path)
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null:
			result = ImageTexture.create_from_image(img)
	_tex_cache[path] = result
	return result


func _font(path: String) -> Font:
	if ResourceLoader.exists(path):
		return load(path)
	if FileAccess.file_exists(path):
		var f := FontFile.new()
		f.load_dynamic_font(path)
		return f
	return null


# scrive nel pannello "Output" di Godot quali file non trova
func _report_missing_assets() -> void:
	for p in [HERO_IMAGE, COVER_IMAGE, LOGO_IMAGE, LAUNCHER_MARK, FONT_REGULAR, FONT_BOLD]:
		if not ResourceLoader.exists(p) and not FileAccess.file_exists(p):
			push_warning("Launcher: file mancante -> " + p)


# ritaglia il banner con gli angoli arrotondati (i figli diretti usano lo stesso materiale)
func _round_clip(node: Control, radius: float) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float radius = 20.0;
uniform vec2 rect_size = vec2(960.0, 400.0);
varying vec2 pos;
void vertex() {
	pos = VERTEX;
}
void fragment() {
	vec2 q = abs(pos - rect_size * 0.5) - (rect_size * 0.5 - vec2(radius));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	COLOR.a *= 1.0 - smoothstep(-1.0, 0.0, d);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("radius", radius)
	node.material = mat
	for c in node.get_children():
		if c is TextureRect or c is ColorRect:
			c.use_parent_material = true
	node.resized.connect(func(): mat.set_shader_parameter("rect_size", node.size))
	(func(): mat.set_shader_parameter("rect_size", node.size)).call_deferred()


# arrotonda gli angoli di un'immagine (solo quelli in alto, oppure tutti e quattro)
func _round_tex(node: Control, radius: float, all_corners: bool = false) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float radius = 14.0;
uniform float extend = 0.0;
uniform vec2 rect_size = vec2(190.0, 238.0);
varying vec2 pos;
void vertex() {
	pos = VERTEX;
}
void fragment() {
	vec2 size_eff = vec2(rect_size.x, rect_size.y + extend);
	vec2 q = abs(pos - size_eff * 0.5) - (size_eff * 0.5 - vec2(radius));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	COLOR.a *= 1.0 - smoothstep(-1.0, 0.0, d);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("extend", 0.0 if all_corners else radius)
	node.material = mat
	node.resized.connect(func(): mat.set_shader_parameter("rect_size", node.size))
	(func(): mat.set_shader_parameter("rect_size", node.size)).call_deferred()


# ================================================================ STRUTTURA DELLA FINESTRA

func _build_ui() -> void:
	# Fondo blu notte con bagliori blu.
	var bg := ColorRect.new()
	bg.color = col_bg
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glow_top := _glow(Color(0.12, 0.40, 1.0, 0.34), Vector2(0.95, 0.0), 0.70)
	add_child(glow_top)
	glow_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glow_bottom := _glow(Color(0.10, 0.30, 0.95, 0.26), Vector2(0.04, 1.0), 0.55)
	add_child(glow_bottom)
	glow_bottom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var pad := _margin(16, 16, 16, 16)
	add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	pad.add_child(root)
	root.add_child(_build_sidebar())

	# Pannello centrale chiaro e arrotondato, come nel video.
	var main_panel := PanelContainer.new()
	main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_panel.clip_contents = true
	var ms := _box(col_panel, 36, Color("dbe6f7"))
	ms.set_border_width_all(2)
	ms.shadow_color = Color(0.15, 0.45, 1.0, 0.35)
	ms.shadow_size = 22
	ms.shadow_offset = Vector2.ZERO
	main_panel.add_theme_stylebox_override("panel", ms)
	root.add_child(main_panel)
	var main_col := VBoxContainer.new()
	main_col.add_theme_constant_override("separation", 0)
	main_panel.add_child(main_col)
	main_col.add_child(_build_topbar())

	var pages := Control.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages.clip_contents = true
	main_col.add_child(pages)

	home_page = _build_home()
	library_page = _build_library()
	downloads_page = _build_downloads()
	settings_page = _build_settings()
	for page in [home_page, library_page, downloads_page, settings_page]:
		pages.add_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.use_native_dialog = true
	file_dialog.title = "Scegli la cartella"
	file_dialog.dir_selected.connect(_on_folder_selected)
	add_child(file_dialog)

	overlay = _build_install_dialog()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	_show_page(0, false)


func _on_windowbar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_window().start_drag()


func _toggle_window_maximize() -> void:
	var w := get_window()
	if w.mode == Window.MODE_MAXIMIZED:
		w.mode = Window.MODE_WINDOWED
		w.size = Vector2i(1440, 810)
		w.move_to_center()
	else:
		w.mode = Window.MODE_MAXIMIZED


func _add_slash(parent: Control, pos: Vector2, size: Vector2, angle: float, color: Color) -> void:
	var slash := ColorRect.new()
	slash.color = color
	slash.position = pos
	slash.size = size
	slash.rotation_degrees = angle
	slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(slash)


# barra superiore: navigazione e ricerca, senza profilo o collegamenti esterni
func _build_topbar() -> Control:
	var margin := _margin(26, 16, 22, 8)
	margin.custom_minimum_size = Vector2(0, 78)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	margin.add_child(h)

	back_button = _icon_button("back", 42, col_text, col_card2, col_acc_dark, col_line)
	back_button.tooltip_text = "Indietro"
	back_button.modulate.a = 0.35
	back_button.pressed.connect(_go_back)
	h.add_child(back_button)
	var title := _label(GAME_TITLE, 17, col_text)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(title)

	# zona vuota: trascinando si sposta la finestra, doppio clic = massimizza
	var drag := Control.new()
	drag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drag.mouse_filter = Control.MOUSE_FILTER_STOP
	drag.gui_input.connect(_on_windowbar_input)
	h.add_child(drag)

	top_search = LineEdit.new()
	top_search.placeholder_text = "Cerca nella libreria..."
	top_search.clear_button_enabled = true
	top_search.custom_minimum_size = Vector2(320, 42)
	top_search.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sn := _box(Color.WHITE, 21, col_line)
	var sf := _box(Color.WHITE, 21, col_acc)
	for sb in [sn, sf]:
		sb.content_margin_left = 20
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
	top_search.add_theme_stylebox_override("normal", sn)
	top_search.add_theme_stylebox_override("focus", sf)
	top_search.add_theme_color_override("font_color", col_text)
	top_search.add_theme_color_override("font_placeholder_color", col_muted)
	top_search.add_theme_color_override("caret_color", col_acc)
	top_search.text_changed.connect(_on_top_search)
	h.add_child(top_search)

	var refresh := _icon_button("refresh", 42, col_acc, Color.WHITE, col_acc_dark, col_line)
	refresh.tooltip_text = "Controlla aggiornamenti"
	refresh.pressed.connect(_on_check_pressed)
	h.add_child(refresh)
	quick_button = _icon_button("play", 46, Color.WHITE, col_acc, col_acc_hover)
	quick_button.tooltip_text = "Avvia / Installa"
	quick_button.pressed.connect(_on_quick_launch)
	h.add_child(quick_button)
	h.add_child(_spacer(0))
	for spec in [["minimize", "Riduci a icona"], ["maximize", "Massimizza / Ripristina"], ["close", "Chiudi launcher"]]:
		var wb := _icon_button(spec[0], 36, col_muted_light, Color(0, 0, 0, 0), col_acc_dark)
		wb.tooltip_text = spec[1]
		if spec[0] == "minimize":
			wb.pressed.connect(func(): get_window().mode = Window.MODE_MINIMIZED)
		elif spec[0] == "maximize":
			wb.pressed.connect(_toggle_window_maximize)
		else:
			wb.pressed.connect(func(): get_tree().quit())
		h.add_child(wb)
	return margin


# pulsante tondo con icona disegnata a linee
func _icon_button(kind: String, box: int, fg: Color, bg: Color, bg_hover: Color, border: Color = Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(box, box)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var radius := int(box / 2.0)
	var n := _box(bg, radius, border)
	var hv := _box(bg_hover, radius, border)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var isz := box * 0.42
	var ic := _line_icon(kind, isz, fg, 2.4)
	ic.position = Vector2((box - isz) / 2.0, (box - isz) / 2.0)
	b.add_child(ic)
	return b


# scrivendo nella ricerca in alto si passa alla Libreria con il filtro per titolo
func _on_top_search(text: String) -> void:
	if lib_filter_edit != null:
		lib_filter_edit.text = text
	if text.strip_edges() != "" and current_page != 1:
		_show_page(1)
	_apply_library_filter()


func _go_back() -> void:
	if page_history.is_empty():
		return
	var previous: int = page_history.pop_back()
	_show_page(previous, true, false)


func _build_sidebar() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(92, 0)
	var st := _box(col_sidebar, 40, Color("2c63d1"))
	st.shadow_color = Color(0.2, 0.5, 1.0, 0.45)
	st.shadow_size = 22
	st.shadow_offset = Vector2.ZERO
	panel.add_theme_stylebox_override("panel", st)
	var margin := _margin(14, 20, 14, 18)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	margin.add_child(v)

	var mark := TextureRect.new()
	mark.custom_minimum_size = Vector2(70, 70)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture = _tex(LAUNCHER_MARK)
	v.add_child(mark)
	v.add_child(_spacer(20))

	nav_home = _nav_button("Home", "home")
	nav_library = _nav_button("Libreria", "library")
	nav_downloads = _nav_button("Download", "download")
	nav_settings = _nav_button("Impostazioni", "settings")
	var navs := [nav_home, nav_library, nav_downloads, nav_settings]
	for i in navs.size():
		navs[i].size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		navs[i].pressed.connect(_show_page.bind(i))
		v.add_child(navs[i])

	# puntino di notifica sull'icona Download
	dl_dot = PanelContainer.new()
	dl_dot.add_theme_stylebox_override("panel", _box(Color("5fb0ff"), 7, Color.WHITE))
	dl_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dl_dot.visible = false
	nav_downloads.add_child(dl_dot)
	dl_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dl_dot.offset_left = -18
	dl_dot.offset_top = 6
	dl_dot.offset_right = -6
	dl_dot.offset_bottom = 18

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(filler)
	var ver := _label("v%s" % LAUNCHER_VERSION, 12, Color("a9c2f5"))
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ver)
	var online := _label("● Online", 11, Color("7fb0ff"))
	online.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(online)
	return panel


func _on_quick_launch() -> void:
	if state == State.READY:
		_launch_game()
	else:
		_show_page(1)


func _show_page(index: int, animate: bool = true, record: bool = true) -> void:
	if record and index != current_page:
		page_history.append(current_page)
		if page_history.size() > 20:
			page_history.pop_front()
	current_page = index
	if back_button != null:
		back_button.modulate.a = 0.35 if page_history.is_empty() else 1.0
	var pages := [home_page, library_page, downloads_page, settings_page]
	var navs := [nav_home, nav_library, nav_downloads, nav_settings]
	for i in pages.size():
		var is_current: bool = i == index
		var was_visible: bool = pages[i].visible
		pages[i].visible = is_current
		_style_nav(navs[i], is_current)
		if is_current and not was_visible and animate:
			_fade_in(pages[i])
	if index == 3:
		_update_settings_page()


func _open_project_github() -> void:
	OS.shell_open("https://github.com/%s/%s" % [OWNER, REPO])


func _open_install_folder() -> void:
	DirAccess.make_dir_recursive_absolute(install_dir)
	OS.shell_open(install_dir)


# ================================================================ HOME

func _build_home() -> Control:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := _margin(30, 2, 30, 26)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	margin.add_child(content)

	# ---- intestazione: saluto e azione principale
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	content.add_child(head)
	var head_text := VBoxContainer.new()
	head_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_text.add_theme_constant_override("separation", 2)
	head.add_child(head_text)
	head_text.add_child(_label("PANORAMICA", 12, col_soft))
	head_text.add_child(_label(_greeting(), 38, col_text))
	head_text.add_child(_label(GAME_TAGLINE, 14, col_muted))

	var folder_btn := Button.new()
	folder_btn.text = "Cartella"
	folder_btn.custom_minimum_size = Vector2(120, 50)
	folder_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	_style_ghost(folder_btn, 15)
	folder_btn.pressed.connect(_open_install_folder)
	head.add_child(folder_btn)

	action_button = Button.new()
	action_button.text = "GIOCA"
	action_button.custom_minimum_size = Vector2(176, 50)
	action_button.size_flags_vertical = Control.SIZE_SHRINK_END
	_style_primary(action_button, 17)
	for stn in ["normal", "hover", "pressed", "disabled"]:
		var sbx := action_button.get_theme_stylebox(stn) as StyleBoxFlat
		sbx.set_corner_radius_all(25)
		sbx.content_margin_left = 52
		sbx.content_margin_right = 26
	action_button.pressed.connect(_on_action_pressed)
	head.add_child(action_button)
	action_play_icon = _line_icon("play", 16.0, Color.WHITE, 2.0)
	action_button.add_child(action_play_icon)
	action_play_icon.position = Vector2(24, 17)

	# ---- quattro carte di riepilogo
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 14)
	content.add_child(stats)
	var s1 := _home_stat("Versione installata", "library", "--", "Sul tuo PC")
	var s2 := _home_stat("Ultima versione", "download", "--", "Disponibile online")
	var s3 := _home_stat("Dimensione", "settings", "--", "Pacchetto di gioco")
	var s4 := _home_stat("Stato", "home", "--", "%s  ·  %s" % [GAME_GENRE, GAME_PLATFORM])
	stat_installed = s1[1]
	stat_latest = s2[1]
	stat_size = s3[1]
	stat_state = s4[1]
	for sc in [s1, s2, s3, s4]:
		stats.add_child(sc[0])

	# ---- scorciatoie
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 14)
	content.add_child(chips)
	var c1 := _home_chip("Benvenuto in Jump in the Night!", "Grazie per aver giocato il nostro progetto.", "home", func(): OS.shell_open("https://github.com/%s/%s/releases" % [OWNER, REPO]))
	notes_title = c1[1]
	notes_label = c1[2]
	var c2 := _home_chip("Cartella di installazione", "Apri i file del gioco", "download", _open_install_folder)
	var c3 := _home_chip("Libreria", "Dettagli e preferiti", "library", func(): _show_page(1))
	var c4 := _home_chip("Impostazioni", "Percorso, avvio e animazioni", "settings", func(): _show_page(3))
	for cc in [c1, c2, c3, c4]:
		chips.add_child(cc[0])

	# ---- riga principale: banner del gioco con logo + scheda download
	var main_row := HBoxContainer.new()
	main_row.add_theme_constant_override("separation", 16)
	main_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(main_row)

	var hero := PanelContainer.new()
	hero.custom_minimum_size = Vector2(0, 320)
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.size_flags_stretch_ratio = 2.1
	hero.clip_contents = true
	var hs := _box(Color("0b2a6b"), 28, col_line)
	hs.set_border_width_all(2)
	hs.shadow_color = Color(0.12, 0.40, 1.0, 0.30)
	hs.shadow_size = 16
	hs.shadow_offset = Vector2(0, 4)
	hero.add_theme_stylebox_override("panel", hs)
	main_row.add_child(hero)
	var hero_layer := Control.new()
	hero.add_child(hero_layer)
	hero_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hero_texture := TextureRect.new()
	hero_texture.texture = _tex(HERO_IMAGE)
	hero_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero_layer.add_child(hero_texture)
	hero_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tint := ColorRect.new()
	tint.color = Color(0.05, 0.20, 0.70, 0.30)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_layer.add_child(tint)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left_shade := _gradient(Color(0.01, 0.05, 0.20, 0.95), Color(0.01, 0.05, 0.20, 0.0), Vector2(0.0, 0.5), Vector2(0.70, 0.5))
	hero_layer.add_child(left_shade)
	left_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bottom_shade := _gradient(Color(0.01, 0.05, 0.20, 0.0), Color(0.01, 0.05, 0.20, 0.60), Vector2(0.5, 0.45), Vector2(0.5, 1.0))
	hero_layer.add_child(bottom_shade)
	bottom_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_round_clip(hero_layer, 26.0)

	var hero_margin := _margin(32, 26, 32, 24)
	hero_layer.add_child(hero_margin)
	hero_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hero_col := VBoxContainer.new()
	hero_col.add_theme_constant_override("separation", 8)
	hero_margin.add_child(hero_col)
	hero_col.add_child(_logo(300))
	var tagline := _label("Un videogioco 3D parkour ispirato a Only Up,\nsviluppato con Godot.", 16, Color("e3eeff"))
	hero_col.add_child(tagline)
	var hero_fill := Control.new()
	hero_fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_col.add_child(hero_fill)

	var badge_row := HBoxContainer.new()
	hero_col.add_child(badge_row)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _box(Color(0.02, 0.08, 0.25, 0.80), 18, Color("4d8dff")))
	badge_row.add_child(badge)
	var badge_margin := _margin(14, 10, 20, 10)
	badge.add_child(badge_margin)
	var badge_h := HBoxContainer.new()
	badge_h.add_theme_constant_override("separation", 12)
	badge_margin.add_child(badge_h)
	var circ := PanelContainer.new()
	circ.custom_minimum_size = Vector2(34, 34)
	circ.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	circ.add_theme_stylebox_override("panel", _box(col_acc, 17))
	badge_h.add_child(circ)
	var chk := _line_icon("check", 18.0, Color.WHITE, 3.0)
	circ.add_child(chk)
	chk.position = Vector2(8, 8)
	var badge_text := VBoxContainer.new()
	badge_text.add_theme_constant_override("separation", 1)
	badge_h.add_child(badge_text)
	status_label = _label("Controllo gioco...", 15, Color.WHITE)
	status_label.custom_minimum_size = Vector2(190, 0)
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	badge_text.add_child(status_label)
	home_version_label = _label("Versione: --", 13, Color("b9d2ff"))
	badge_text.add_child(home_version_label)

	# scheda Download con anello di avanzamento (come il quadrante del video)
	var dl := PanelContainer.new()
	dl.custom_minimum_size = Vector2(0, 320)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl.size_flags_stretch_ratio = 1.0
	dl.add_theme_stylebox_override("panel", _soft_card(28))
	main_row.add_child(dl)
	var dl_margin := _margin(24, 20, 24, 20)
	dl.add_child(dl_margin)
	var dl_v := VBoxContainer.new()
	dl_v.add_theme_constant_override("separation", 10)
	dl_margin.add_child(dl_v)
	var dl_head := HBoxContainer.new()
	dl_v.add_child(dl_head)
	var dl_title := _label("Download", 20, col_text)
	dl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl_head.add_child(dl_title)
	var dl_more := Button.new()
	dl_more.text = "Dettagli"
	dl_more.flat = true
	dl_more.focus_mode = Control.FOCUS_NONE
	dl_more.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	dl_more.add_theme_font_size_override("font_size", 14)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		dl_more.add_theme_color_override(k, col_acc)
	dl_more.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	dl_more.pressed.connect(func(): _show_page(2))
	dl_head.add_child(dl_more)

	upd_state_label = _label("Nessun download in corso", 13, col_muted)
	dl_v.add_child(upd_state_label)

	home_ring = RingGauge.new()
	home_ring.custom_minimum_size = Vector2(0, 150)
	home_ring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_ring.accent = col_acc
	dl_v.add_child(home_ring)
	var ring_box := VBoxContainer.new()
	ring_box.alignment = BoxContainer.ALIGNMENT_CENTER
	ring_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_ring.add_child(ring_box)
	ring_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_ring_pct = _label("0%", 32, col_text)
	home_ring_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ring_box.add_child(home_ring_pct)
	home_ring_cap = _label("non installato", 12, col_muted)
	home_ring_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ring_box.add_child(home_ring_cap)

	var leg1 := _legend_row("Velocità", "--")
	var leg2 := _legend_row("Dimensione", "--")
	var leg3 := _legend_row("Versione", "--")
	home_speed_label = leg1[1]
	home_size_label = leg2[1]
	home_version_legend = leg3[1]
	for lg in [leg1, leg2, leg3]:
		dl_v.add_child(lg[0])

	# etichette tecniche usate dalla logica (non mostrate)
	upd_installed_label = Label.new()
	upd_latest_label = Label.new()
	upd_installed_label.visible = false
	upd_latest_label.visible = false
	content.add_child(upd_installed_label)
	content.add_child(upd_latest_label)
	return scroll


func _greeting() -> String:
	var hour := int(Time.get_datetime_dict_from_system()["hour"])
	if hour < 12:
		return "Buongiorno, scalatore"
	if hour < 18:
		return "Buon pomeriggio, scalatore"
	return "Buonasera, scalatore"


# carta chiara con bordo sottile e ombra morbida (stile del video)
func _soft_card(radius: int) -> StyleBoxFlat:
	var c := _box(Color.WHITE, radius, col_line)
	c.shadow_color = Color(0.10, 0.25, 0.60, 0.10)
	c.shadow_size = 12
	c.shadow_offset = Vector2(0, 3)
	return c


# carta di riepilogo: [pannello, etichetta valore]
func _home_stat(title: String, icon_name: String, value: String, note: String) -> Array:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 104)
	p.add_theme_stylebox_override("panel", _soft_card(20))
	var m := _margin(18, 14, 18, 12)
	p.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	m.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	row.add_child(col)
	col.add_child(_label(title, 13, col_muted))
	var val := _label(value, 28, col_text)
	val.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(val)
	col.add_child(_label(note, 12, col_soft))
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(38, 38)
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tile.add_theme_stylebox_override("panel", _box(col_acc_dark, 12))
	row.add_child(tile)
	var ic := TextureRect.new()
	ic.texture = _icon(icon_name)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate = col_acc
	ic.custom_minimum_size = Vector2(20, 20)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_child(ic)
	return [p, val]


# scorciatoia cliccabile: [pannello, titolo, sottotitolo]
func _home_chip(title: String, sub: String, icon_name: String, action: Callable) -> Array:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 70)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := _soft_card(18)
	var hover := _soft_card(18)
	hover.border_color = col_acc
	p.add_theme_stylebox_override("panel", normal)
	p.mouse_entered.connect(func(): p.add_theme_stylebox_override("panel", hover))
	p.mouse_exited.connect(func(): p.add_theme_stylebox_override("panel", normal))
	p.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			action.call())
	var m := _margin(14, 10, 14, 10)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(40, 40)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", _box(col_acc_dark, 13))
	row.add_child(tile)
	var ic := TextureRect.new()
	ic.texture = _icon(icon_name)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate = col_acc
	ic.custom_minimum_size = Vector2(20, 20)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(ic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var t := _label(title, 14, col_text)
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.custom_minimum_size = Vector2(60, 0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(t)
	var sl := _label(sub, 12, col_muted)
	sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sl.custom_minimum_size = Vector2(60, 0)
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(sl)
	return [p, t, sl]


# riga della legenda sotto l'anello: [riga, etichetta valore]
func _legend_row(name_text: String, value: String) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var dot := PanelContainer.new()
	dot.custom_minimum_size = Vector2(9, 9)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", _box(col_acc, 5))
	row.add_child(dot)
	var n := _label(name_text, 13, col_muted_light)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	var val := _label(value, 13, col_text)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
	return [row, val]


func _short_status() -> String:
	match state:
		State.CHECKING:
			return "Controllo"
		State.DOWNLOADING:
			return "Download"
		State.EXTRACTING:
			return "Installo"
		State.ERROR:
			return "Errore"
	if _game_running():
		return "In gioco"
	if _is_installed():
		return "Aggiorna" if state == State.NEEDS_UPDATE else "Pronto"
	return "Da installare"


func _update_home_stats() -> void:
	if stat_installed == null:
		return
	var installed := _is_installed()
	var inst := _installed_version() if installed else "--"
	stat_installed.text = inst
	stat_latest.text = latest_version if latest_version != "" else "--"
	stat_size.text = _fmt_size(expected_zip_size) if expected_zip_size > 0 else "--"
	stat_state.text = _short_status()
	home_size_label.text = stat_size.text
	home_version_legend.text = inst


# aggiorna anello e velocita' (chiamata dal ciclo principale, ogni 0,25 s)
func _tick_home_ring(delta: float) -> void:
	if home_ring == null:
		return
	_home_tick += delta
	if _home_tick < 0.25:
		return
	_home_tick = 0.0
	var v := 0.0
	var cap := "non installato"
	if state == State.DOWNLOADING or _paused:
		v = dl_bar.value if dl_bar != null else 0.0
		cap = "in pausa" if _paused else "scaricato"
	elif state == State.EXTRACTING:
		v = 100.0
		cap = "installazione"
	elif _is_installed():
		v = 100.0
		cap = "installato"
	if absf(v - home_ring.value) > 0.05 or home_ring_cap.text != cap:
		home_ring.set_value(v)
		home_ring_pct.text = "%d%%" % int(round(v))
		home_ring_cap.text = cap
	home_speed_label.text = ("%.1f MB/s" % _speed_mb) if state == State.DOWNLOADING else "--"


func _home_card_style() -> StyleBoxFlat:
	var c := _box(Color(0.045, 0.025, 0.11, 0.92), 30, Color("6a2fd0"))
	c.set_border_width_all(2)
	c.shadow_color = Color(0.5, 0.1, 1.0, 0.35)
	c.shadow_size = 16
	c.shadow_offset = Vector2.ZERO
	return c


# posiziona un controllo con coordinate del mockup (rispetto a `base`)
func _put(n: Control, x: float, y: float, w: float, h: float, base: Vector2 = Vector2.ZERO) -> void:
	n.position = Vector2(x, y) - base
	n.custom_minimum_size = Vector2(w, h)
	n.size = Vector2(w, h)


# testo con centro verticale `yc` e bordo sinistro `x` (oppure larghezza `w` per allineare)
func _txt(parent: Control, text: String, size: int, color: Color, x: float, yc: float, base: Vector2, w: float = 900.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font_bold != null:
		l.add_theme_font_override("font", font_bold)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	_put(l, x, yc - 24.0, w, 48.0, base)
	return l


# inclina un controllo (parallelogramma) con uno shader sul suo disegno
func _skew(n: Control, k: float) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float k = 0.16;
uniform vec2 rect_size = vec2(300.0, 80.0);
void vertex() {
	VERTEX.x += (rect_size.y * 0.5 - VERTEX.y) * k;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("k", k)
	mat.set_shader_parameter("rect_size", n.size)
	n.material = mat
	n.resized.connect(func(): mat.set_shader_parameter("rect_size", n.size))


# icone disegnate a linee: minimize, maximize, close, check, play, arrow, calendar, refresh
func _line_icon(kind: String, sz: float, color: Color, width: float) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(sz, sz)
	root.size = Vector2(sz, sz)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lines: Array = []
	match kind:
		"minimize":
			lines.append([Vector2(0, sz * 0.5), Vector2(sz, sz * 0.5)])
		"maximize":
			lines.append([Vector2(1, 1), Vector2(sz - 1, 1), Vector2(sz - 1, sz - 1), Vector2(1, sz - 1), Vector2(1, 1)])
		"close":
			lines.append([Vector2(1, 1), Vector2(sz - 1, sz - 1)])
			lines.append([Vector2(sz - 1, 1), Vector2(1, sz - 1)])
		"back":
			lines.append([Vector2(sz * 0.68, sz * 0.08), Vector2(sz * 0.28, sz * 0.5), Vector2(sz * 0.68, sz * 0.92)])
		"check":
			lines.append([Vector2(sz * 0.12, sz * 0.55), Vector2(sz * 0.40, sz * 0.82), Vector2(sz * 0.88, sz * 0.22)])
		"arrow":
			lines.append([Vector2(0, sz * 0.5), Vector2(sz, sz * 0.5)])
			lines.append([Vector2(sz * 0.58, sz * 0.1), Vector2(sz, sz * 0.5), Vector2(sz * 0.58, sz * 0.9)])
		"calendar":
			lines.append([Vector2(1, sz * 0.14), Vector2(sz - 1, sz * 0.14), Vector2(sz - 1, sz - 1), Vector2(1, sz - 1), Vector2(1, sz * 0.14)])
			lines.append([Vector2(1, sz * 0.40), Vector2(sz - 1, sz * 0.40)])
			lines.append([Vector2(sz * 0.3, 0), Vector2(sz * 0.3, sz * 0.26)])
			lines.append([Vector2(sz * 0.7, 0), Vector2(sz * 0.7, sz * 0.26)])
		"refresh":
			var arc: Array = []
			for i in range(0, 41):
				var ang := deg_to_rad(-40.0 + 290.0 * float(i) / 40.0)
				arc.append(Vector2(sz * 0.5, sz * 0.5) + Vector2(cos(ang), sin(ang)) * sz * 0.38)
			lines.append(arc)
			var tip: Vector2 = arc[0]
			lines.append([tip + Vector2(-sz * 0.02, -sz * 0.30), tip, tip + Vector2(-sz * 0.30, sz * 0.02)])
	if kind == "play":
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array([Vector2(sz * 0.1, 0), Vector2(sz, sz * 0.5), Vector2(sz * 0.1, sz)])
		poly.color = color
		root.add_child(poly)
	for pts in lines:
		var ln := Line2D.new()
		ln.points = PackedVector2Array(pts)
		ln.width = width
		ln.default_color = color
		ln.antialiased = true
		ln.joint_mode = Line2D.LINE_JOINT_ROUND
		ln.begin_cap_mode = Line2D.LINE_CAP_ROUND
		ln.end_cap_mode = Line2D.LINE_CAP_ROUND
		root.add_child(ln)
	return root


func _team_row(initial: String, person: String, color: Color) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var av := PanelContainer.new()
	av.custom_minimum_size = Vector2(42, 42)
	av.add_theme_stylebox_override("panel", _box(color, 21, col_soft))
	var il := _label(initial, 17, Color.WHITE)
	il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av.add_child(il)
	h.add_child(av)
	var t := VBoxContainer.new()
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.add_theme_constant_override("separation", 0)
	h.add_child(t)
	t.add_child(_label(person, 16, col_text))
	t.add_child(_label("Sviluppatore", 12, col_acc_hover))
	return h


# clic sulla scheda del gioco = apre la Libreria
func _on_game_card_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_show_page(1)


# ================================================================ LIBRERIA

func _build_library() -> Control:
	var margin := _margin(32, 28, 32, 24)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	margin.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	head.add_child(_label("Libreria", 36, col_text))
	var refresh := _round_button("↻", 38)
	refresh.tooltip_text = "Controlla aggiornamenti"
	refresh.pressed.connect(_on_check_pressed)
	head.add_child(refresh)

	# schede "Tutti / Installati" e ricerca per titolo
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 20)
	v.add_child(tabs)
	lib_tab_buttons = [_tab_button("Tutti", 0), _tab_button("Preferiti", 1), _tab_button("Installati", 2)]
	for b in lib_tab_buttons:
		tabs.add_child(b)
	var tabs_fill := Control.new()
	tabs_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(tabs_fill)

	lib_filter_edit = LineEdit.new()
	lib_filter_edit.placeholder_text = "Cerca titolo..."
	lib_filter_edit.clear_button_enabled = true
	lib_filter_edit.custom_minimum_size = Vector2(240, 38)
	var fe_normal := _box(col_card2, 19, col_line)
	var fe_focus := _box(col_card2, 19, col_acc)
	for sb in [fe_normal, fe_focus]:
		sb.content_margin_left = 16
		sb.content_margin_right = 12
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
	lib_filter_edit.add_theme_stylebox_override("normal", fe_normal)
	lib_filter_edit.add_theme_stylebox_override("focus", fe_focus)
	lib_filter_edit.add_theme_color_override("font_color", col_text)
	lib_filter_edit.add_theme_color_override("font_placeholder_color", col_muted)
	lib_filter_edit.add_theme_color_override("caret_color", col_acc)
	lib_filter_edit.text_changed.connect(_on_library_filter)
	tabs.add_child(lib_filter_edit)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)

	# colonna con le copertine
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	body.add_child(left)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 22)
	flow.add_theme_constant_override("v_separation", 22)
	scroll.add_child(flow)
	lib_cover_box = _build_cover_card()
	flow.add_child(lib_cover_box)

	lib_showing_label = _label("", 13, col_muted)
	left.add_child(lib_showing_label)

	body.add_child(_build_details_panel())
	_set_library_tab(0)
	return margin


func _tab_button(text: String, index: int) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(_set_library_tab.bind(index))
	return b


func _set_library_tab(index: int) -> void:
	lib_tab = index
	for i in lib_tab_buttons.size():
		var b: Button = lib_tab_buttons[i]
		var selected: bool = i == index
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_width_bottom = 2 if selected else 0
		sb.border_color = col_acc
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 6
		sb.content_margin_bottom = 8
		for k in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, sb)
		var c := col_text if selected else col_muted
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, c)
	_apply_library_filter()


func _on_library_filter(text: String) -> void:
	if top_search != null and top_search.text != text:
		top_search.text = text
	_apply_library_filter()


func _apply_library_filter() -> void:
	if lib_cover_box == null or lib_showing_label == null:
		return
	var query := ""
	if lib_filter_edit != null:
		query = lib_filter_edit.text.strip_edges().to_lower()
	var matches := query == "" or GAME_TITLE.to_lower().contains(query)
	if lib_tab == 1 and not settings.favorite:
		matches = false
	if lib_tab == 2 and not _is_installed():
		matches = false
	lib_cover_box.visible = matches
	lib_showing_label.text = "Mostrati %d di 1" % (1 if matches else 0)


# scheda del gioco: copertina, nome e stato
func _build_cover_card() -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(190, 0)
	box.add_theme_constant_override("separation", 10)

	var art := Control.new()
	art.custom_minimum_size = Vector2(190, 238)
	art.mouse_filter = Control.MOUSE_FILTER_STOP
	art.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.add_child(art)

	var cover := TextureRect.new()
	cover.texture = _tex(COVER_IMAGE)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_round_tex(cover, 14.0, true)

	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(0, 0, 0, 0)
	rs.set_corner_radius_all(14)
	rs.set_border_width_all(2)
	rs.border_color = col_acc
	ring.add_theme_stylebox_override("panel", rs)
	art.add_child(ring)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_hover_fx(art, 1.04)
	art.gui_input.connect(_on_cover_input)

	box.add_child(_label(GAME_TITLE, 16, col_text))

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 8)
	box.add_child(status_row)
	lib_status_dot = PanelContainer.new()
	lib_status_dot.custom_minimum_size = Vector2(9, 9)
	lib_status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lib_status_dot.add_theme_stylebox_override("panel", _box(col_muted, 5))
	status_row.add_child(lib_status_dot)
	lib_status_label = _label("", 12, col_muted_light)
	lib_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_row.add_child(lib_status_label)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(fill)

	fav_button = _round_button("☆", 30)
	fav_button.tooltip_text = "Aggiungi ai preferiti"
	fav_button.pressed.connect(_on_favorite_pressed)
	status_row.add_child(fav_button)
	_refresh_favorite()

	var more := _round_button("···", 30)
	status_row.add_child(more)
	lib_menu = PopupMenu.new()
	lib_menu.add_item("Apri cartella di installazione", 0)
	lib_menu.add_item("Controlla aggiornamenti", 1)
	lib_menu.add_item("Apri GitHub", 2)
	lib_menu.id_pressed.connect(_on_library_menu)
	add_child(lib_menu)
	more.pressed.connect(func(): lib_menu.popup_on_parent(Rect2i(Vector2i(more.get_global_position()) + Vector2i(0, int(more.size.y) + 6), Vector2i(0, 0))))
	return box


func _refresh_favorite() -> void:
	if fav_button == null:
		return
	fav_button.text = "★" if settings.favorite else "☆"
	fav_button.tooltip_text = "Togli dai preferiti" if settings.favorite else "Aggiungi ai preferiti"


func _on_favorite_pressed() -> void:
	settings.favorite = not settings.favorite
	settings.save()
	_refresh_favorite()
	_apply_library_filter()


# doppio clic sulla copertina = azione principale (Play / Installa)
func _on_cover_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		_on_action_pressed()


func _on_library_menu(id: int) -> void:
	match id:
		0:
			_open_install_folder()
		1:
			_on_check_pressed()
		2:
			_open_project_github()


# pannello dei dettagli (a destra, come i filtri di Epic)
func _build_details_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(310, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _box(col_card, 18, col_line))

	var margin := _margin(22, 22, 22, 20)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	v.add_child(_label("Dettagli", 20, col_text))
	v.add_child(_label(GAME_TITLE, 15, col_muted_light))
	v.add_child(_hline())

	det_installed_label = _detail_row(v, "VERSIONE INSTALLATA", "-")
	det_latest_label = _detail_row(v, "ULTIMA VERSIONE", "-")
	det_size_label = _detail_row(v, "SPAZIO SU DISCO", "-")
	det_path_label = _detail_row(v, "CARTELLA", "-")
	det_path_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_detail_row(v, "SVILUPPATORI", DEVELOPERS)
	_detail_row(v, "GENERE", GAME_GENRE)
	_detail_row(v, "PIATTAFORMA", GAME_PLATFORM)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(fill)

	library_action_button = Button.new()
	library_action_button.custom_minimum_size = Vector2(0, 52)
	library_action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_primary(library_action_button, 17)
	library_action_button.pressed.connect(_on_action_pressed)
	v.add_child(library_action_button)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	open_folder_button = Button.new()
	open_folder_button.text = "Apri cartella"
	open_folder_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_ghost(open_folder_button, 13)
	open_folder_button.pressed.connect(_open_install_folder)
	row.add_child(open_folder_button)
	uninstall_button = Button.new()
	uninstall_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_ghost(uninstall_button, 13)
	uninstall_button.pressed.connect(_on_uninstall_pressed)
	row.add_child(uninstall_button)
	return panel


# ================================================================ DOWNLOAD

func _build_downloads() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := _margin(32, 28, 32, 28)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	margin.add_child(v)

	v.add_child(_label("Download", 36, col_text))
	v.add_child(_spacer(4))
	v.add_child(_label("IN CORSO", 11, col_muted))

	# stato vuoto
	var empty := PanelContainer.new()
	empty.add_theme_stylebox_override("panel", _box(col_card, 16, col_line))
	v.add_child(empty)
	dl_empty_card = empty
	var em := _margin(22, 20, 22, 20)
	empty.add_child(em)
	em.add_child(_label("Nessun download in corso.", 14, col_muted))

	# scheda del download attivo
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(col_card, 16, col_line))
	v.add_child(card)
	dl_active_card = card
	var cm := _margin(20, 18, 20, 18)
	card.add_child(cm)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 16)
	cm.add_child(cv)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	cv.add_child(top)
	top.add_child(_thumb(54, 68, 8))

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 7)
	top.add_child(mid)
	mid.add_child(_label(GAME_TITLE, 16, col_text))
	dl_bar = ProgressBar.new()
	dl_bar.show_percentage = false
	dl_bar.custom_minimum_size = Vector2(0, 6)
	dl_bar.add_theme_stylebox_override("background", _box(col_disabled, 3))
	dl_bar.add_theme_stylebox_override("fill", _box(col_acc, 3))
	mid.add_child(dl_bar)
	dl_status_label = _label("", 12, col_muted_light)
	mid.add_child(dl_status_label)

	dl_size_label = _label("", 12, col_muted_light)
	dl_size_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(dl_size_label)

	dl_pause_button = Button.new()
	dl_pause_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_ghost(dl_pause_button, 13)
	dl_pause_button.pressed.connect(_on_pause_pressed)
	top.add_child(dl_pause_button)

	dl_cancel_button = Button.new()
	dl_cancel_button.text = "Annulla"
	dl_cancel_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_ghost(dl_cancel_button, 13)
	dl_cancel_button.pressed.connect(_on_cancel_download)
	top.add_child(dl_cancel_button)

	# tre riquadri: download, lettura, scrittura
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	cv.add_child(stats)
	var b1 := _stat_block("Download", col_acc)
	var b2 := _stat_block("Lettura", col_text)
	var b3 := _stat_block("Scrittura", col_muted_light)
	stats.add_child(b1[0])
	stats.add_child(b2[0])
	stats.add_child(b3[0])
	dl_speed_label = b1[1]
	dl_graph = b1[2]
	dl_read_label = b2[1]
	rd_graph = b2[2]
	dl_write_label = b3[1]
	wr_graph = b3[2]

	v.add_child(_spacer(6))
	v.add_child(_label("RECENTI", 11, col_muted))
	var rc := PanelContainer.new()
	rc.add_theme_stylebox_override("panel", _box(col_card, 16, col_line))
	v.add_child(rc)
	var rm := _margin(20, 14, 20, 14)
	rc.add_child(rm)
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 16)
	rm.add_child(rrow)
	rrow.add_child(_thumb(40, 52, 7))
	var rinfo := VBoxContainer.new()
	rinfo.alignment = BoxContainer.ALIGNMENT_CENTER
	rrow.add_child(rinfo)
	rinfo.add_child(_label(GAME_TITLE, 16, col_text))
	recent_status_label = _label("", 12, col_muted_light)
	rinfo.add_child(recent_status_label)
	return scroll


func _stat_block(title: String, color: Color) -> Array:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _box(col_card2, 12))
	var m := _margin(14, 10, 14, 10)
	p.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	m.add_child(v)
	v.add_child(_label(title, 12, col_muted))
	var speed := _label("0.0 MB/s", 16, col_text)
	v.add_child(speed)
	var g := SpeedGraph.new()
	g.line_color = color
	g.custom_minimum_size = Vector2(0, 58)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(g)
	return [p, speed, g]


# ================================================================ IMPOSTAZIONI

func _build_settings() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := _margin(32, 28, 32, 28)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	margin.add_child(v)

	v.add_child(_label("Impostazioni", 36, col_text))
	settings_note_label = _label("", 13, col_acc)
	settings_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(settings_note_label)

	# ---- generali
	var general := _card("Generali")
	v.add_child(general[0])
	var gv: VBoxContainer = general[1]
	gv.add_theme_constant_override("separation", 16)

	var folder_row := HBoxContainer.new()
	folder_row.add_theme_constant_override("separation", 12)
	gv.add_child(folder_row)
	var folder_texts := VBoxContainer.new()
	folder_texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folder_texts.add_theme_constant_override("separation", 3)
	folder_row.add_child(folder_texts)
	folder_texts.add_child(_label("Cartella di installazione", 15, col_text))
	settings_path_label = _label("", 12, col_muted)
	settings_path_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	folder_texts.add_child(settings_path_label)
	settings_change_button = Button.new()
	settings_change_button.text = "Cambia"
	settings_change_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_ghost(settings_change_button, 13)
	settings_change_button.pressed.connect(_pick_folder.bind(_on_settings_folder_picked))
	folder_row.add_child(settings_change_button)
	var open_button := Button.new()
	open_button.text = "Apri"
	open_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_ghost(open_button, 13)
	open_button.pressed.connect(_open_install_folder)
	folder_row.add_child(open_button)

	gv.add_child(_hline())
	autostart_check = _toggle_row(gv, "Avvia il launcher con Windows", "Apre il launcher all'accensione del PC.", settings.autostart_enabled(), _on_autostart_toggled)
	if not settings.autostart_supported():
		autostart_check.disabled = true
	gv.add_child(_hline())
	updates_check = _toggle_row(gv, "Controlla gli aggiornamenti all'avvio", "Cerca una nuova versione ogni volta che apri il launcher.", settings.check_updates_on_start, _on_updates_toggled)
	gv.add_child(_hline())
	var check_row := HBoxContainer.new()
	gv.add_child(check_row)
	var check_texts := VBoxContainer.new()
	check_texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	check_row.add_child(check_texts)
	check_texts.add_child(_label("Aggiornamenti", 15, col_text))
	check_texts.add_child(_label("Controlla subito se è uscita una nuova versione del gioco.", 12, col_muted))
	var check_button := Button.new()
	check_button.text = "Controlla ora"
	check_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_ghost(check_button, 13)
	check_button.pressed.connect(_on_check_pressed)
	check_row.add_child(check_button)

	# ---- grafica
	var graphics := _card("Grafica del launcher")
	v.add_child(graphics[0])
	var vv: VBoxContainer = graphics[1]
	vv.add_theme_constant_override("separation", 16)
	anim_check = _toggle_row(vv, "Animazioni", "Transizioni tra le pagine ed effetti al passaggio del mouse.", settings.animations, _on_anim_toggled)
	vv.add_child(_hline())
	var scale_row := HBoxContainer.new()
	vv.add_child(scale_row)
	var scale_texts := VBoxContainer.new()
	scale_texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_row.add_child(scale_texts)
	scale_texts.add_child(_label("Scala dell'interfaccia", 15, col_text))
	scale_texts.add_child(_label("Ingrandisce o riduce testi e pulsanti.", 12, col_muted))
	scale_option = OptionButton.new()
	scale_option.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var selected_index := 1
	for i in scale_values.size():
		scale_option.add_item("%d%%" % int(round(scale_values[i] * 100.0)))
		if absf(scale_values[i] - settings.ui_scale) < 0.01:
			selected_index = i
	scale_option.select(selected_index)
	scale_option.item_selected.connect(_on_scale_selected)
	scale_row.add_child(scale_option)

	# ---- informazioni
	var about := _card("Informazioni")
	v.add_child(about[0])
	var av: VBoxContainer = about[1]
	_detail_row(av, "SVILUPPATORI", DEVELOPERS)
	_detail_row(av, "VERSIONE LAUNCHER", LAUNCHER_VERSION)
	var gh := Button.new()
	gh.text = "Apri GitHub  ↗"
	gh.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_style_ghost(gh, 13)
	gh.pressed.connect(_open_project_github)
	av.add_child(gh)
	return scroll


func _toggle_row(parent: Control, title: String, subtitle: String, value: bool, callback: Callable) -> CheckButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 3)
	row.add_child(texts)
	texts.add_child(_label(title, 15, col_text))
	texts.add_child(_label(subtitle, 12, col_muted))
	var check := CheckButton.new()
	check.button_pressed = value
	check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	check.focus_mode = Control.FOCUS_NONE
	check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	check.toggled.connect(callback)
	row.add_child(check)
	return check


func _update_settings_page() -> void:
	if settings_path_label == null:
		return
	settings_path_label.text = install_dir
	var busy := state == State.DOWNLOADING or state == State.EXTRACTING or _paused
	var locked := _is_installed() or busy
	settings_change_button.disabled = locked
	settings_change_button.tooltip_text = "Disinstalla il gioco per cambiare cartella." if locked else ""


func _note(message: String) -> void:
	if settings_note_label != null:
		settings_note_label.text = message


func _on_autostart_toggled(on: bool) -> void:
	if not settings.set_autostart(on):
		autostart_check.set_pressed_no_signal(settings.autostart_enabled())
		_note("Impossibile modificare l'avvio automatico (funziona solo nel launcher esportato su Windows).")
		return
	_note("")


func _on_updates_toggled(on: bool) -> void:
	settings.check_updates_on_start = on
	_save_settings()


func _on_anim_toggled(on: bool) -> void:
	settings.animations = on
	_save_settings()


func _on_scale_selected(index: int) -> void:
	settings.ui_scale = scale_values[index]
	get_window().content_scale_factor = settings.ui_scale
	_save_settings()


func _save_settings() -> void:
	if not settings.save():
		_note("Impossibile salvare le impostazioni.")
	else:
		_note("")


# ================================================================ SCELTA DELLA CARTELLA E FINESTRA DI INSTALLAZIONE

func _pick_folder(callback: Callable) -> void:
	_dir_callback = callback
	file_dialog.popup_centered_ratio(0.6)


func _on_folder_selected(dir: String) -> void:
	if _dir_callback.is_valid():
		_dir_callback.call(dir)


# la cartella scelta è la "radice": il gioco va in una sottocartella dedicata
func _install_dir_from_root(root: String) -> String:
	return root.path_join("JumpInTheNight")


func _root_of_install_dir(path: String) -> String:
	if path.get_file() == "JumpInTheNight":
		return path.get_base_dir()
	return path


func _apply_install_dir(path: String) -> bool:
	var err := DirAccess.make_dir_recursive_absolute(path)
	if err != OK and not DirAccess.dir_exists_absolute(path):
		return false
	install_dir = path
	settings.install_dir = path
	_save_settings()
	return true


func _on_settings_folder_picked(dir: String) -> void:
	if not _apply_install_dir(_install_dir_from_root(dir)):
		_note("Non riesco a creare la cartella scelta. Prova con un'altra posizione.")
		return
	_note("")
	_update_all()


func _build_install_dialog() -> Control:
	var root := Control.new()

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", _box(col_card, 18, col_line))
	center.add_child(panel)

	var margin := _margin(30, 28, 30, 26)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	margin.add_child(v)

	v.add_child(_label("Scegli la posizione di installazione", 22, col_text))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	row.add_child(_thumb(96, 120, 10))

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 8)
	row.add_child(form)
	form.add_child(_label("Cartella", 12, col_muted))

	var field_row := HBoxContainer.new()
	field_row.add_theme_constant_override("separation", 8)
	form.add_child(field_row)
	dlg_root_edit = LineEdit.new()
	dlg_root_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlg_root_edit.custom_minimum_size = Vector2(0, 40)
	var le := _box(col_card2, 10, col_line)
	le.content_margin_left = 12
	le.content_margin_right = 12
	dlg_root_edit.add_theme_stylebox_override("normal", le)
	dlg_root_edit.add_theme_stylebox_override("focus", _box(col_card2, 10, col_acc))
	dlg_root_edit.add_theme_color_override("font_color", col_text)
	dlg_root_edit.text_changed.connect(_on_dialog_root_changed)
	field_row.add_child(dlg_root_edit)
	var browse := Button.new()
	browse.text = "Sfoglia"
	_style_ghost(browse, 13)
	browse.pressed.connect(_pick_folder.bind(_on_dialog_folder_picked))
	field_row.add_child(browse)

	dlg_path_label = _label("", 12, col_muted)
	dlg_path_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	form.add_child(dlg_path_label)

	dlg_update_check = CheckButton.new()
	dlg_update_check.text = "Controlla gli aggiornamenti all'avvio"
	dlg_update_check.focus_mode = Control.FOCUS_NONE
	form.add_child(dlg_update_check)
	dlg_shortcut_check = CheckButton.new()
	dlg_shortcut_check.text = "Crea un collegamento sul desktop"
	dlg_shortcut_check.focus_mode = Control.FOCUS_NONE
	form.add_child(dlg_shortcut_check)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(buttons)
	var cancel := Button.new()
	cancel.text = "Annulla"
	cancel.custom_minimum_size = Vector2(130, 46)
	_style_ghost(cancel, 15)
	cancel.pressed.connect(func(): overlay.visible = false)
	buttons.add_child(cancel)
	var install := Button.new()
	install.text = "Installa"
	install.custom_minimum_size = Vector2(150, 46)
	_style_primary(install, 15)
	install.pressed.connect(_on_dialog_install)
	buttons.add_child(install)
	return root


func _open_install_dialog() -> void:
	dlg_root_edit.text = _root_of_install_dir(install_dir)
	dlg_update_check.button_pressed = settings.check_updates_on_start
	dlg_shortcut_check.button_pressed = settings.create_shortcut
	_on_dialog_root_changed(dlg_root_edit.text)
	overlay.visible = true
	_fade_in(overlay)


func _on_dialog_root_changed(text: String) -> void:
	dlg_path_label.text = "Percorso: " + _install_dir_from_root(text.strip_edges())


func _on_dialog_folder_picked(dir: String) -> void:
	dlg_root_edit.text = dir
	_on_dialog_root_changed(dir)


func _on_dialog_install() -> void:
	var root := dlg_root_edit.text.strip_edges()
	if root == "":
		dlg_path_label.text = "Scegli una cartella valida."
		return
	if not _apply_install_dir(_install_dir_from_root(root)):
		dlg_path_label.text = "Non riesco a creare questa cartella. Scegline un'altra."
		return
	settings.check_updates_on_start = dlg_update_check.button_pressed
	settings.create_shortcut = dlg_shortcut_check.button_pressed
	updates_check.set_pressed_no_signal(settings.check_updates_on_start)
	_save_settings()
	overlay.visible = false
	_start_download()


# ================================================================ HELPER GRAFICI

func _box(color: Color, radius: int = 8, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border.a > 0.0:
		sb.set_border_width_all(1)
		sb.border_color = border
		if radius >= 12:
			sb.shadow_color = Color(0.10, 0.25, 0.60, 0.10)
			sb.shadow_size = 10
			sb.shadow_offset = Vector2(0, 3)
	return sb


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font_bold != null and size >= 16:
		l.add_theme_font_override("font", font_bold)
	return l


func _margin(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	return m


func _spacer(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c


func _hline() -> Control:
	var c := ColorRect.new()
	c.color = col_line
	c.custom_minimum_size = Vector2(0, 1)
	return c


func _icon(icon_name: String) -> Texture2D:
	return _tex(ICON_DIR + "ic_%s.png" % icon_name)


# sfumatura lineare (coordinate normalizzate 0..1)
func _gradient(from_color: Color, to_color: Color, from_pos: Vector2, to_pos: Vector2) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([from_color, to_color])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = from_pos
	gt.fill_to = to_pos
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# alone circolare sfumato
func _glow(color: Color, center: Vector2, radius: float) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([color, Color(color, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = center
	gt.fill_to = center + Vector2(radius, 0)
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# logo ufficiale del gioco
func _logo(width: int) -> Control:
	var t := TextureRect.new()
	t.texture = _tex(LOGO_IMAGE)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	t.custom_minimum_size = Vector2(width, width * LOGO_RATIO)
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return t


# copertina ufficiale in miniatura
func _thumb(w: int, h: int, radius: int) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(w, h)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", _box(col_card2, radius))
	var t := TextureRect.new()
	t.texture = _tex(COVER_IMAGE)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	p.add_child(t)
	_round_tex(t, float(radius), true)
	return p


func _tag(text: String, red: bool = false) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sb := _box(col_acc_dark if red else col_card2, 99)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(_label(text, 11, col_acc_hover if red else col_muted_light))
	return p


# riquadro con titolo: restituisce [pannello, contenitore verticale]
func _card(title: String, icon_name: String = "", link_text: String = "", link_action: Callable = Callable()) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _soft_card(24))
	var m := _margin(22, 18, 22, 20)
	p.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	v.add_child(heading)
	var accent := ColorRect.new()
	accent.color = col_acc
	accent.custom_minimum_size = Vector2(3, 22)
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if icon_name == "":
		heading.add_child(accent)
	if icon_name != "":
		var ic := TextureRect.new()
		ic.texture = _icon(icon_name)
		ic.custom_minimum_size = Vector2(30, 30)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.modulate = col_acc
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heading.add_child(ic)
	heading.add_child(_label(title, 20, col_text))
	if link_text != "":
		var fill := Control.new()
		fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(fill)
		var link := Button.new()
		link.text = link_text
		link.flat = true
		link.focus_mode = Control.FOCUS_NONE
		link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		link.add_theme_font_size_override("font_size", 15)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			link.add_theme_color_override(k, col_acc)
		link.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		if link_action.is_valid():
			link.pressed.connect(link_action)
		heading.add_child(link)
	return [p, v]


func _detail_row(parent: Control, heading: String, value: String) -> Label:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	parent.add_child(row)
	row.add_child(_label(heading, 10, col_muted))
	var label := _label(value, 14, col_text)
	row.add_child(label)
	return label


# ---------------------------------------------------------------- pulsanti

func _style_primary(b: Button, font_size: int) -> void:
	var normal := _box(col_acc, 14, Color("7fb0ff"))
	normal.shadow_color = Color(col_acc, 0.30)
	normal.shadow_size = 16
	var hov := _box(col_acc_hover, 14, Color("a9c9ff"))
	hov.shadow_color = Color(col_acc_hover, 0.55)
	hov.shadow_size = 24
	var dis := _box(col_disabled, 12)
	for sb in [normal, hov, dis]:
		sb.content_margin_left = 26
		sb.content_margin_right = 26
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", font_size)
	if font_bold != null:
		b.add_theme_font_override("font", font_bold)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", col_muted)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	_hover_fx(b, 1.03)


func _style_ghost(b: Button, font_size: int) -> void:
	var normal := _box(Color("eaf2ff"), 14, Color("b9d0f7"))
	var hov := _box(Color("d9e8ff"), 14, col_acc)
	var dis := _box(col_card, 10, col_line)
	for sb in [normal, hov, dis]:
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 9
		sb.content_margin_bottom = 9
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", font_size)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, col_text)
	b.add_theme_color_override("font_disabled_color", col_muted)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE


# pulsante tondo (aggiorna, tre puntini)
func _round_button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(size, size)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var radius := int(size / 2.0)
	var normal := _box(col_card2, radius, col_line)
	var hov := _box(col_acc, radius, col_acc_hover)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", 14 if size < 50 else 20)
	b.add_theme_color_override("font_color", col_text)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	return b


func _nav_button(text: String, icon_name: String) -> Button:
	var b := Button.new()
	b.icon = _icon(icon_name)
	b.expand_icon = true
	b.tooltip_text = text
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(58, 58)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_constant_override("icon_max_width", 26)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


# voce attiva = cerchio bianco con icona blu scuro, come nel video
func _style_nav(b: Button, selected: bool) -> void:
	var normal := _box(Color.WHITE if selected else Color(0, 0, 0, 0), 29)
	var hov := _box(Color.WHITE if selected else Color(1, 1, 1, 0.16), 29)
	if selected:
		normal.shadow_color = Color(0.35, 0.65, 1.0, 0.60)
		normal.shadow_size = 14
		normal.shadow_offset = Vector2.ZERO
	for sb in [normal, hov]:
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	var ic := Color("0b2a6b") if selected else Color("c3d6fb")
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(k, ic)
	if not selected:
		b.add_theme_color_override("icon_hover_color", Color.WHITE)


# ---------------------------------------------------------------- animazioni (si spengono dalle Impostazioni)

func _hover_fx(c: Control, scale_to: float) -> void:
	c.mouse_entered.connect(_tween_scale.bind(c, scale_to))
	c.mouse_exited.connect(_tween_scale.bind(c, 1.0))


func _tween_scale(c: Control, s: float) -> void:
	c.pivot_offset = c.size / 2.0
	if not settings.animations:
		c.scale = Vector2(s, s)
		return
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2(s, s), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _fade_in(c: Control) -> void:
	if not settings.animations:
		c.modulate.a = 1.0
		return
	c.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- formattazione

func _fmt_size(b: int) -> String:
	if b >= 1073741824:
		return "%.2f GB" % (b / 1073741824.0)
	return "%d MB" % int(b / 1048576.0)


func _fmt_eta(s: int) -> String:
	if s < 60:
		return "%d s" % s
	if s < 3600:
		return "%d min" % int(s / 60)
	return "%d h %d min" % [int(s / 3600), int((s % 3600) / 60)]


func _ago(secs: int) -> String:
	if secs < 60:
		return "adesso"
	if secs < 3600:
		return "%d min fa" % int(secs / 60)
	if secs < 86400:
		return "%d ore fa" % int(secs / 3600)
	return "%d giorni fa" % int(secs / 86400)


# ================================================================ PERCORSI E VERSIONE INSTALLATA

func _version_file() -> String:
	return install_dir + "/version.txt"


func _game_path() -> String:
	return install_dir + "/" + GAME_FOLDER + "/" + GAME_EXE


# il gioco è considerato installato se il suo eseguibile si trova nella cartella di installazione
func _is_installed() -> bool:
	return FileAccess.file_exists(_game_path())


func _installed_version() -> String:
	var f := FileAccess.open(_version_file(), FileAccess.READ)
	if f == null:
		return "sconosciuta"
	var text := f.get_as_text().strip_edges()
	return text if text != "" else "sconosciuta"


func _file_len(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	return f.get_length()


func _dir_size(path: String) -> int:
	var total := 0
	var dir := DirAccess.open(path)
	if dir == null:
		return 0
	for f in dir.get_files():
		var fa := FileAccess.open(path + "/" + f, FileAccess.READ)
		if fa:
			total += fa.get_length()
	for d in dir.get_directories():
		total += _dir_size(path + "/" + d)
	return total


# ================================================================ STATO DELL'INTERFACCIA

func _set_state(new_state: State, message: String, button_text: String, enabled: bool) -> void:
	state = new_state
	if status_label != null:
		status_label.text = message
	for b in [action_button, library_action_button]:
		b.text = button_text
		b.disabled = not enabled
	if action_button != null:
		var is_play := button_text == "PLAY"
		if is_play:
			action_button.text = "GIOCA"
		if action_play_icon != null:
			action_play_icon.visible = is_play
		for stn in ["normal", "hover", "pressed", "disabled"]:
			var sbm := action_button.get_theme_stylebox(stn) as StyleBoxFlat
			if sbm != null:
				sbm.content_margin_left = 52 if is_play else 26
	_update_all()


func _update_all() -> void:
	_update_home_stats()
	_update_info()
	_update_library()
	_update_downloads_page()
	_update_settings_page()


# testo e colore dello stato mostrato sotto la copertina
func _status_info() -> Array:
	match state:
		State.CHECKING:
			return ["Controllo...", col_muted]
		State.DOWNLOADING:
			return ["Download in corso", col_acc]
		State.EXTRACTING:
			return ["Installazione", col_acc]
		State.ERROR:
			return ["Errore", col_acc]
	if _game_running():
		return ["In esecuzione", col_acc]
	if _paused:
		return ["Download in pausa", col_muted_light]
	if _is_installed():
		if state == State.NEEDS_UPDATE:
			return ["Aggiornamento disponibile", col_acc_hover]
		return ["Avvia", col_text]
	return ["Installa", col_muted]


func _game_running() -> bool:
	return _game_pid > 0 and OS.is_process_running(_game_pid)


func _update_info() -> void:
	if upd_latest_label == null:
		return
	var installed := _is_installed()
	upd_latest_label.text = "Ultima: %s" % (latest_version if latest_version != "" else "--")
	upd_installed_label.text = "Installata: %s" % (_installed_version() if installed else "--")
	var info := _status_info()
	if state == State.DOWNLOADING or state == State.EXTRACTING or state == State.CHECKING:
		upd_state_label.text = str(info[0])
	elif installed and state == State.NEEDS_UPDATE:
		upd_state_label.text = "Aggiornamento disponibile"
	elif installed:
		upd_state_label.text = "Nessun download in corso"
	else:
		upd_state_label.text = "Gioco non installato"
	if status_label != null:
		if _game_running():
			status_label.text = "Gioco in esecuzione"
		elif installed and state == State.NEEDS_UPDATE:
			status_label.text = "Aggiornamento disponibile"
		elif installed:
			status_label.text = "Gioco installato"
		else:
			status_label.text = "Gioco non installato"
	if home_version_label != null:
		home_version_label.text = "Versione: %s" % (_installed_version() if installed else "Non installato")


func _update_library() -> void:
	if lib_status_label == null:
		return
	var installed := _is_installed()
	var info := _status_info()
	lib_status_label.text = str(info[0])
	lib_status_dot.add_theme_stylebox_override("panel", _box(info[1], 5))
	det_installed_label.text = _installed_version() if installed else "Non installato"
	det_latest_label.text = latest_version if latest_version != "" else "-"
	det_size_label.text = _fmt_size(_dir_size(install_dir)) if installed else "-"
	det_path_label.text = install_dir
	var busy := state == State.DOWNLOADING or state == State.EXTRACTING
	uninstall_button.disabled = busy or not installed
	_uninstall_confirm = false
	uninstall_button.text = "Disinstalla"
	open_folder_button.disabled = not DirAccess.dir_exists_absolute(install_dir)
	_apply_library_filter()


func _update_downloads_page() -> void:
	if dl_active_card == null:
		return
	var downloading := state == State.DOWNLOADING
	var active := downloading or state == State.EXTRACTING or _paused
	dl_active_card.visible = active
	dl_empty_card.visible = not active
	dl_pause_button.visible = downloading or _paused
	dl_cancel_button.visible = downloading or _paused
	dl_pause_button.text = "Riprendi" if _paused else "Pausa"
	nav_downloads.tooltip_text = "Download  (1)" if active else "Download"
	if dl_dot != null:
		dl_dot.visible = active or state == State.NEEDS_UPDATE
	if _paused:
		dl_status_label.text = "In pausa  ·  puoi riprendere quando vuoi"
		dl_speed_label.text = "0.0 MB/s"
		dl_read_label.text = "0.0 MB/s"
		dl_write_label.text = "0.0 MB/s"
	elif state == State.EXTRACTING:
		dl_bar.value = 100
		dl_status_label.text = "Verifica e installazione in corso..."
	_update_recent()


func _update_recent() -> void:
	if recent_status_label == null:
		return
	var f := FileAccess.open(history_path, FileAccess.READ)
	if f == null:
		recent_status_label.text = "Nessuna attività recente"
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		recent_status_label.text = "Nessuna attività recente"
		return
	var secs := int(Time.get_unix_time_from_system() - float(data.get("time", 0)))
	recent_status_label.text = "%s  ·  Completato %s" % [str(data.get("version", "")), _ago(secs)]


# ================================================================ 1. CONTROLLO VERSIONE

func _check_for_updates() -> void:
	_set_state(State.CHECKING, "Controllo aggiornamenti...", "ATTENDERE", false)
	http.download_file = ""
	var err := http.request(api_url, HEADERS_API)
	if err != OK:
		_on_check_failed()


func _on_check_pressed() -> void:
	if state == State.DOWNLOADING or state == State.EXTRACTING or state == State.CHECKING:
		return
	_check_for_updates()


func _on_check_failed() -> void:
	if _is_installed():
		_set_state(State.READY, "Impossibile controllare gli aggiornamenti (sei offline?)", "PLAY", true)
	else:
		_set_state(State.ERROR, "Connessione non riuscita. Controlla internet.", "RIPROVA", true)


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	match state:
		State.CHECKING:
			_handle_check(result, code, body)
		State.DOWNLOADING:
			_handle_download(result, code)


func _handle_check(result: int, code: int, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		if code == 403:
			_set_state(State.ERROR, "GitHub ha limitato le richieste. Riprova più tardi.", "RIPROVA", true)
			return
		_on_check_failed()
		return

	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		_set_state(State.ERROR, "Risposta di GitHub non valida.", "RIPROVA", true)
		return

	latest_version = str(data.get("tag_name", ""))
	var release_name := str(data.get("name", ""))
	if release_name != "":
		notes_title.text = "%s  ·  %s" % [latest_version, release_name]
	else:
		notes_title.text = latest_version
	notes_label.text = _clean_markdown(str(data.get("body", "")))

	download_url = ""
	expected_zip_size = 0
	expected_zip_digest = ""
	for asset in data.get("assets", []):
		if str(asset.get("name", "")).ends_with(".zip"):
			download_url = str(asset.get("browser_download_url", ""))
			expected_zip_size = int(asset.get("size", 0))
			expected_zip_digest = str(asset.get("digest", ""))
			break

	if latest_version == "" or download_url == "":
		_set_state(State.ERROR, "Nessun file ZIP trovato nell'ultima release.", "RIPROVA", true)
		return

	var installed := _is_installed()
	if installed and _installed_version() == latest_version:
		_set_state(State.READY, "Gioco aggiornato (%s)" % latest_version, "PLAY", true)
	elif _paused:
		_set_state(State.NEEDS_UPDATE, "Download in pausa", "RIPRENDI", true)
	elif installed:
		_set_state(State.NEEDS_UPDATE, "Nuova versione disponibile: %s" % latest_version, "AGGIORNA", true)
	else:
		_set_state(State.NEEDS_UPDATE, "Ultima versione: %s" % latest_version, "INSTALLA", true)


func _clean_markdown(text: String) -> String:
	var lines := PackedStringArray()
	for line in text.replace("\r", "").split("\n"):
		var l: String = line.strip_edges()
		while l.begins_with("#"):
			l = l.substr(1)
		l = l.strip_edges().replace("**", "").replace("`", "")
		if l.begins_with("- "):
			l = "•  " + l.substr(2)
		lines.append(l)
	return "\n".join(lines).strip_edges()


# ================================================================ AZIONE PRINCIPALE (PLAY / INSTALLA / AGGIORNA / RIPRENDI)

func _on_action_pressed() -> void:
	match state:
		State.NEEDS_UPDATE:
			# prima installazione: chiedo dove installare (come fa Epic); aggiornamenti e riprese partono subito
			if _is_installed() or _paused or FileAccess.file_exists(zip_path):
				_start_download()
			else:
				_open_install_dialog()
		State.READY:
			_launch_game()
		State.ERROR:
			_check_for_updates()


# ================================================================ 2. DOWNLOAD (a blocchi, con pausa e ripresa)
# Lo ZIP viene scaricato a pezzi da CHUNK_SIZE byte con l'intestazione HTTP "Range".
# Ogni pezzo completato viene accodato a update.zip: se metti in pausa (o chiudi il launcher)
# si riparte dall'ultimo byte salvato. Se il server ignora "Range" si scarica il file intero.

func _start_download() -> void:
	_paused = false
	_range_ok = true

	# un file parziale vale solo se appartiene allo stesso indirizzo di download
	var url_path := ProjectSettings.globalize_path("user://update-url.txt")
	var saved_url := ""
	var uf := FileAccess.open(url_path, FileAccess.READ)
	if uf:
		saved_url = uf.get_as_text().strip_edges()
		uf.close()
	if saved_url != download_url or expected_zip_size <= 0:
		DirAccess.remove_absolute(zip_path)
	var uw := FileAccess.open(url_path, FileAccess.WRITE)
	if uw:
		uw.store_string(download_url)
		uw.close()

	_download_offset = _file_len(zip_path)
	if expected_zip_size > 0 and _download_offset > expected_zip_size:
		DirAccess.remove_absolute(zip_path)
		_download_offset = 0

	_speed_timer = 0.0
	_speed_last_bytes = _download_offset
	_speed_mb = 0.0
	dl_bar.value = 0.0 if expected_zip_size <= 0 else _download_offset * 100.0 / expected_zip_size
	dl_size_label.text = ""
	dl_status_label.text = "Download in avvio..."
	_reset_graphs()
	_set_state(State.DOWNLOADING, "Download in corso...", "DOWNLOAD...", false)

	if expected_zip_size > 0 and _download_offset == expected_zip_size:
		_finish_download()  # il file era già stato scaricato per intero
		return
	_request_next_chunk()


func _reset_graphs() -> void:
	for g in [dl_graph, rd_graph, wr_graph]:
		g.clear_samples()
	dl_speed_label.text = "0.0 MB/s"
	dl_read_label.text = "0.0 MB/s"
	dl_write_label.text = "0.0 MB/s"


func _request_next_chunk() -> void:
	DirAccess.remove_absolute(part_path)
	var headers: Array = HEADERS_DOWNLOAD.duplicate()
	if expected_zip_size > 0 and _range_ok:
		var last := mini(_download_offset + CHUNK_SIZE, expected_zip_size) - 1
		headers.append("Range: bytes=%d-%d" % [_download_offset, last])
	http.download_file = part_path
	var err := http.request(download_url, PackedStringArray(headers))
	if err != OK:
		_set_state(State.ERROR, "Impossibile avviare il download.", "RIPROVA", true)


func _handle_download(result: int, code: int) -> void:
	if code == 403:
		_set_state(State.ERROR, "GitHub ha rifiutato il download (403). Riprova più tardi.", "RIPROVA", true)
		return
	if code == 416:
		# intervallo non valido: il parziale è inutilizzabile, si riparte da zero
		DirAccess.remove_absolute(zip_path)
		_set_state(State.ERROR, "Il file parziale non era valido. Riprova per scaricare da capo.", "RIPROVA", true)
		return
	if result != HTTPRequest.RESULT_SUCCESS or (code != 200 and code != 206):
		DirAccess.remove_absolute(part_path)
		_set_state(State.ERROR, "Download non riuscito. Riprova: riparte da dove si è fermato.", "RIPROVA", true)
		return

	if code == 200:
		# il server ha ignorato l'intervallo (o non ne abbiamo chiesto uno): il file parziale è lo ZIP intero
		_range_ok = false
		DirAccess.remove_absolute(zip_path)
		if DirAccess.rename_absolute(part_path, zip_path) != OK:
			_set_state(State.ERROR, "Impossibile salvare il file scaricato.", "RIPROVA", true)
			return
		_download_offset = _file_len(zip_path)
		_finish_download()
		return

	if not _append_part():
		_set_state(State.ERROR, "Impossibile scrivere sul disco. Controlla lo spazio libero.", "RIPROVA", true)
		return
	_download_offset = _file_len(zip_path)
	if expected_zip_size > 0 and _download_offset < expected_zip_size:
		_request_next_chunk()
		return
	_finish_download()


# accoda il pezzo appena scaricato allo ZIP
func _append_part() -> bool:
	var src := FileAccess.open(part_path, FileAccess.READ)
	if src == null:
		return false
	var data := src.get_buffer(src.get_length())
	src.close()
	var dst: FileAccess
	if FileAccess.file_exists(zip_path):
		dst = FileAccess.open(zip_path, FileAccess.READ_WRITE)
	else:
		dst = FileAccess.open(zip_path, FileAccess.WRITE)
	if dst == null:
		return false
	dst.seek_end()
	dst.store_buffer(data)
	dst.close()
	DirAccess.remove_absolute(part_path)
	return true


func _finish_download() -> void:
	_zip_bytes = _file_len(zip_path)
	if _zip_bytes <= 0:
		_set_state(State.ERROR, "File scaricato non leggibile. Riprova.", "RIPROVA", true)
		return
	if expected_zip_size > 0 and _zip_bytes != expected_zip_size:
		DirAccess.remove_absolute(zip_path)
		_set_state(State.ERROR, "Download incompleto: dimensione diversa da quella attesa. Riprova.", "RIPROVA", true)
		return
	_start_extraction()


func _on_pause_pressed() -> void:
	if state == State.DOWNLOADING:
		http.cancel_request()
		DirAccess.remove_absolute(part_path)  # si perde al massimo l'ultimo blocco non completato
		_paused = true
		_set_state(State.NEEDS_UPDATE, "Download in pausa", "RIPRENDI", true)
	elif _paused:
		_start_download()


func _on_cancel_download() -> void:
	if state != State.DOWNLOADING and not _paused:
		return
	http.cancel_request()
	DirAccess.remove_absolute(part_path)
	DirAccess.remove_absolute(zip_path)
	_paused = false
	_download_offset = 0
	var label := "AGGIORNA" if _is_installed() else "INSTALLA"
	_set_state(State.NEEDS_UPDATE, "Download annullato", label, true)


func _process(delta: float) -> void:
	_tick_home_ring(delta)
	if state == State.DOWNLOADING:
		_process_download(delta)
	elif state == State.EXTRACTING:
		_process_extract(delta)
	if _game_pid > 0:
		_pid_timer += delta
		if _pid_timer >= 1.0:
			_pid_timer = 0.0
			if not OS.is_process_running(_game_pid):
				_game_pid = -1
				_update_library()


func _process_download(delta: float) -> void:
	var total := expected_zip_size if expected_zip_size > 0 else http.get_body_size()
	var done := _download_offset + http.get_downloaded_bytes()
	if expected_zip_size > 0:
		done = mini(done, expected_zip_size)

	_speed_timer += delta
	if _speed_timer >= 1.0:
		_speed_mb = maxf(done - _speed_last_bytes, 0) / 1048576.0 / _speed_timer
		_speed_last_bytes = done
		_speed_timer = 0.0
		dl_graph.push(_speed_mb)
		rd_graph.push(0.0)        # durante il download non si legge nulla dal disco
		wr_graph.push(_speed_mb)  # i dati scaricati vengono scritti nello ZIP

	dl_speed_label.text = "%.1f MB/s" % _speed_mb
	dl_read_label.text = "0.0 MB/s"
	dl_write_label.text = "%.1f MB/s" % _speed_mb

	if total > 0:
		dl_bar.value = done * 100.0 / total
		dl_size_label.text = "%s di %s  ·  %d%%" % [_fmt_size(done), _fmt_size(total), int(done * 100.0 / total)]
		var txt := "Download in corso"
		if _speed_mb > 0.05:
			var eta := int((total - done) / 1048576.0 / _speed_mb)
			txt += "  ·  %s rimanenti" % _fmt_eta(eta)
		dl_status_label.text = txt
	else:
		dl_size_label.text = _fmt_size(done)
		dl_status_label.text = "Download in corso"


# durante l'installazione la scrittura si misura dalla crescita della cartella;
# la lettura (dello ZIP) è una stima basata sul rapporto ZIP / file estratti
func _process_extract(delta: float) -> void:
	_speed_timer += delta
	if _speed_timer < 1.0:
		return
	var cur_size := _dir_size(staging_dir)
	var wr := maxf(float(cur_size - _io_last_size), 0.0) / 1048576.0 / _speed_timer
	_io_last_size = cur_size
	_speed_timer = 0.0
	var rd := wr * _zip_ratio
	dl_graph.push(0.0)
	rd_graph.push(rd)
	wr_graph.push(wr)
	dl_speed_label.text = "0.0 MB/s"
	dl_read_label.text = "~%.1f MB/s" % rd
	dl_write_label.text = "%.1f MB/s" % wr


func _load_ratio() -> float:
	var f := FileAccess.open(history_path, FileAccess.READ)
	if f == null:
		return 1.0
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return 1.0
	return clampf(float(data.get("ratio", 1.0)), 0.05, 1.0)


func _file_sha256(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var hashing := HashingContext.new()
	if hashing.start(HashingContext.HASH_SHA256) != OK:
		return ""
	while file.get_position() < file.get_length():
		hashing.update(file.get_buffer(1024 * 1024))
	return hashing.finish().hex_encode()


# ================================================================ 3. VERIFICA E INSTALLAZIONE

func _start_extraction() -> void:
	_zip_ratio = _load_ratio()
	_remove_dir_recursive(staging_dir)
	DirAccess.make_dir_recursive_absolute(staging_dir)
	_io_last_size = 0
	_speed_timer = 0.0
	dl_size_label.text = _fmt_size(_zip_bytes)
	_set_state(State.EXTRACTING, "Verifica e installazione in corso...", "INSTALLAZIONE...", false)
	thread = Thread.new()
	thread.start(_extract_worker)


func _extract_worker() -> void:
	# 1) controllo SHA-256 (se GitHub lo fornisce)  2) estrazione con tar.exe, incluso in Windows 10 e 11
	if expected_zip_digest.begins_with("sha256:"):
		var actual := _file_sha256(zip_path)
		if actual == "" or actual.to_lower() != expected_zip_digest.trim_prefix("sha256:").to_lower():
			_extract_done.call_deferred(HASH_FAILED)
			return
	var output := []
	var code := OS.execute("tar", ["-xf", zip_path, "-C", staging_dir], output, true)
	_extract_done.call_deferred(code)


func _extract_done(code: int) -> void:
	thread.wait_to_finish()
	if code == HASH_FAILED:
		DirAccess.remove_absolute(zip_path)
		_remove_dir_recursive(staging_dir)
		_set_state(State.ERROR, "Controllo SHA-256 non riuscito. Scarica di nuovo.", "RIPROVA", true)
		return

	var staged_game := staging_dir + "/" + GAME_FOLDER
	if code != 0 or not FileAccess.file_exists(staged_game + "/" + GAME_EXE):
		_remove_dir_recursive(staging_dir)
		_set_state(State.ERROR, "Installazione non riuscita. Riprova.", "RIPROVA", true)
		return

	# installazione "a tappe": la versione precedente resta al sicuro finché la nuova non è a posto
	var live_game := install_dir + "/" + GAME_FOLDER
	var backup_game := install_dir + "/.previous-game"
	_remove_dir_recursive(backup_game)
	var had_previous := DirAccess.dir_exists_absolute(live_game)
	if had_previous and DirAccess.rename_absolute(live_game, backup_game) != OK:
		_remove_dir_recursive(staging_dir)
		_set_state(State.ERROR, "Non riesco a mettere al sicuro la versione installata.", "RIPROVA", true)
		return
	if DirAccess.rename_absolute(staged_game, live_game) != OK:
		if had_previous:
			DirAccess.rename_absolute(backup_game, live_game)
		_remove_dir_recursive(staging_dir)
		_set_state(State.ERROR, "Installazione non riuscita: la versione precedente è stata ripristinata.", "RIPROVA", true)
		return
	_remove_dir_recursive(backup_game)
	_remove_dir_recursive(staging_dir)
	DirAccess.remove_absolute(zip_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://update-url.txt"))

	var f := FileAccess.open(_version_file(), FileAccess.WRITE)
	if f:
		f.store_string(latest_version)
		f.close()

	var installed_bytes := _dir_size(install_dir)
	var ratio := 1.0
	if installed_bytes > 0 and _zip_bytes > 0:
		ratio = clampf(float(_zip_bytes) / float(installed_bytes), 0.05, 1.0)
	var h := FileAccess.open(history_path, FileAccess.WRITE)
	if h:
		h.store_string(JSON.stringify({"version": latest_version, "time": Time.get_unix_time_from_system(), "ratio": ratio}))
		h.close()

	if settings.create_shortcut:
		_create_desktop_shortcut()

	_paused = false
	_set_state(State.READY, "Installato! Versione %s" % latest_version, "PLAY", true)


# collegamento sul desktop (solo Windows)
func _create_desktop_shortcut() -> void:
	if OS.get_name() != "Windows":
		return
	var target := _game_path().replace("/", "\\")
	var workdir := (install_dir + "/" + GAME_FOLDER).replace("/", "\\")
	if target.contains("'") or workdir.contains("'"):
		return
	var script := "$d=[Environment]::GetFolderPath('Desktop');$s=(New-Object -ComObject WScript.Shell).CreateShortcut($d+'\\%s.lnk');$s.TargetPath='%s';$s.WorkingDirectory='%s';$s.Save()" % [GAME_TITLE, target, workdir]
	var output := []
	OS.execute("powershell", ["-NoProfile", "-NonInteractive", "-Command", script], output, false)


# ================================================================ 4. AVVIO E DISINSTALLAZIONE

func _launch_game() -> void:
	if not FileAccess.file_exists(_game_path()):
		_set_state(State.ERROR, "File del gioco non trovato. Reinstalla il gioco.", "RIPROVA", true)
		return
	var pid := OS.create_process(_game_path(), [])
	if pid == -1:
		_set_state(State.ERROR, "Impossibile avviare il gioco.", "RIPROVA", true)
		return
	_game_pid = pid
	status_label.text = "Gioco avviato"
	_update_library()


# elimina solo la cartella del gioco e il file di versione: mai l'intera cartella scelta dall'utente
func _on_uninstall_pressed() -> void:
	if state == State.DOWNLOADING or state == State.EXTRACTING:
		return
	if not _uninstall_confirm:
		_uninstall_confirm = true
		uninstall_button.text = "Conferma"
		return
	_remove_dir_recursive(install_dir + "/" + GAME_FOLDER)
	_remove_dir_recursive(install_dir + "/.previous-game")
	DirAccess.remove_absolute(_version_file())
	DirAccess.remove_absolute(install_dir)  # si cancella solo se è vuota
	DirAccess.make_dir_recursive_absolute(install_dir)
	_check_for_updates()


func _remove_dir_recursive(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)
	for d in dir.get_directories():
		_remove_dir_recursive(path + "/" + d)
	DirAccess.remove_absolute(path)


# ================================================================ GRAFICO VELOCITÀ

class SpeedGraph extends Control:
	var samples: Array[float] = []
	var line_color := Color("1f6bff")

	func push(v: float) -> void:
		samples.append(v)
		if samples.size() > 60:
			samples.pop_front()
		queue_redraw()

	func clear_samples() -> void:
		samples.clear()
		queue_redraw()

	func _draw() -> void:
		var n := samples.size()
		if n < 2:
			draw_line(Vector2(0, size.y - 2), Vector2(size.x, size.y - 2), Color(line_color, 0.35), 1.5)
			return
		var max_v := 1.0
		for s in samples:
			max_v = maxf(max_v, s)
		var step := size.x / 59.0
		var pts := PackedVector2Array()
		for i in n:
			var x := step * i
			var y := size.y - (samples[i] / max_v) * (size.y - 8.0) - 3.0
			pts.append(Vector2(x, y))
		for p in pts:
			draw_line(p, Vector2(p.x, size.y), Color(line_color, 0.15), maxf(step, 1.0))
		draw_polyline(pts, line_color, 2.0, true)


# anello di avanzamento (3/4 di cerchio, come il quadrante del video)
class RingGauge extends Control:
	var value := 0.0
	var accent := Color("1f6bff")
	var track := Color("dce8fb")

	func set_value(v: float) -> void:
		value = clampf(v, 0.0, 100.0)
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 14.0
		if r < 8.0:
			return
		var start := deg_to_rad(135.0)
		var span := deg_to_rad(270.0)
		draw_arc(c, r, start, start + span, 72, track, 14.0, true)
		if value > 0.0:
			draw_arc(c, r, start, start + span * value / 100.0, 72, accent, 14.0, true)
