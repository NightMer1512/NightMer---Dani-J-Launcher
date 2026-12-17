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
const REPO := "only-upProject"
const LAUNCHER_VERSION := "1.6"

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
const LOGO_RATIO := 0.589                       # altezza / larghezza del logo

# ---- download
const CHUNK_SIZE := 16 * 1024 * 1024            # dimensione di ogni blocco scaricato
const HASH_FAILED := 1000
const HEADERS_API := ["User-Agent: JumpInTheNightLauncher", "Accept: application/vnd.github+json"]
const HEADERS_DOWNLOAD := ["User-Agent: JumpInTheNightLauncher"]

enum State { CHECKING, NEEDS_UPDATE, DOWNLOADING, EXTRACTING, READY, ERROR }

# ---- palette NightMer: nero profondo, viola elettrico e lavanda
var col_bg := Color("080711")
var col_sidebar := Color("0c0a16")
var col_card := Color("12101f")
var col_card2 := Color("1c1730")
var col_line := Color("302448")
var col_acc := Color("842cff")
var col_acc_hover := Color("a855f7")
var col_acc_dark := Color("281448")
var col_nav_on := Color("35165f")
var col_soft := Color("c6a7ff")
var col_text := Color("f7f4ff")
var col_muted := Color("9b93ad")
var col_muted_light := Color("d9d0eb")
var col_disabled := Color("211b2d")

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
var status_label: Label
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
	w.min_size = Vector2i(1000, 640)
	w.size = Vector2i(1280, 760)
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
	var regular := _font(FONT_REGULAR)
	if regular != null:
		var t := Theme.new()
		t.default_font = regular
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
	var bg := ColorRect.new()
	bg.color = col_bg
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# luci viola: in alto a destra e in basso a sinistra
	var glow_top := _glow(Color(0.42, 0.22, 1.0, 0.28), Vector2(0.95, 0.0), 0.55)
	add_child(glow_top)
	glow_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glow_bottom := _glow(Color(0.35, 0.18, 0.9, 0.20), Vector2(0.15, 1.0), 0.5)
	add_child(glow_bottom)
	glow_bottom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	root.add_child(_build_sidebar())

	var main_col := VBoxContainer.new()
	main_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_col.add_theme_constant_override("separation", 0)
	root.add_child(main_col)
	main_col.add_child(_build_topbar())

	var pages := Control.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_col.add_child(pages)

	home_page = _build_home()
	library_page = _build_library()
	downloads_page = _build_downloads()
	settings_page = _build_settings()
	for p in [home_page, library_page, downloads_page, settings_page]:
		pages.add_child(p)
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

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


# barra superiore: navigazione, ricerca, stato dello studio e collegamento GitHub
func _build_topbar() -> Control:
	var margin := _margin(24, 14, 24, 6)
	margin.custom_minimum_size = Vector2(0, 66)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	margin.add_child(h)

	back_button = _round_button("‹", 38)
	back_button.tooltip_text = "Indietro"
	back_button.modulate.a = 0.35
	back_button.pressed.connect(_go_back)
	h.add_child(back_button)

	top_search = LineEdit.new()
	top_search.placeholder_text = "Cerca giochi..."
	top_search.clear_button_enabled = true
	top_search.custom_minimum_size = Vector2(380, 40)
	top_search.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sn := _box(col_card2, 20, col_line)
	var sf := _box(col_card2, 20, col_acc)
	for sb in [sn, sf]:
		sb.content_margin_left = 20
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
	top_search.add_theme_stylebox_override("normal", sn)
	top_search.add_theme_stylebox_override("focus", sf)
	top_search.add_theme_color_override("font_color", col_text)
	top_search.add_theme_color_override("font_placeholder_color", col_muted)
	top_search.add_theme_color_override("caret_color", col_acc_hover)
	top_search.text_changed.connect(_on_top_search)
	h.add_child(top_search)

	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(fill)

	var online := PanelContainer.new()
	var online_style := _box(Color("171326"), 18, Color("443064"))
	online_style.content_margin_left = 11
	online_style.content_margin_right = 11
	online_style.content_margin_top = 7
	online_style.content_margin_bottom = 7
	online.add_theme_stylebox_override("panel", online_style)
	var online_row := HBoxContainer.new()
	online_row.add_theme_constant_override("separation", 7)
	online.add_child(online_row)
	var online_dot := ColorRect.new()
	online_dot.color = Color("a855f7")
	online_dot.custom_minimum_size = Vector2(8, 8)
	online_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	online_row.add_child(online_dot)
	online_row.add_child(_label("NIGHTMER", 10, col_muted_light))
	h.add_child(online)

	var github := Button.new()
	github.text = "GitHub ↗"
	_style_ghost(github, 12)
	github.pressed.connect(_open_project_github)
	h.add_child(github)

	return margin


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
	panel.custom_minimum_size = Vector2(224, 0)
	var sb := _box(col_sidebar, 0)
	sb.border_width_right = 1
	sb.border_color = col_line
	panel.add_theme_stylebox_override("panel", sb)

	var margin := _margin(18, 24, 18, 18)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)

	# marchio NJ e nome del launcher (indipendenti dal logo del gioco)
	var mark := TextureRect.new()
	mark.custom_minimum_size = Vector2(0, 96)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture = _tex(LAUNCHER_MARK)
	v.add_child(mark)
	var brand_name := _label("NightMer × Dani J", 16, col_text)
	brand_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(brand_name)
	var brand_sub := _label("G A M E   S T U D I O", 9, col_soft)
	brand_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(brand_sub)
	v.add_child(_spacer(12))
	v.add_child(_hline())
	v.add_child(_spacer(12))

	nav_home = _nav_button("Home", "home")
	nav_library = _nav_button("Libreria", "library")
	nav_downloads = _nav_button("Download", "download")
	nav_settings = _nav_button("Impostazioni", "settings")
	var navs := [nav_home, nav_library, nav_downloads, nav_settings]
	for i in navs.size():
		navs[i].pressed.connect(_show_page.bind(i))
		v.add_child(navs[i])

	# avvio rapido, come nel launcher di Epic: subito sotto le voci del menu
	v.add_child(_spacer(14))
	v.add_child(_label("AVVIO RAPIDO", 10, col_muted))
	quick_button = Button.new()
	quick_button.text = GAME_TITLE
	quick_button.icon = _tex(COVER_IMAGE)
	quick_button.expand_icon = true
	quick_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	quick_button.add_theme_constant_override("icon_max_width", 30)
	quick_button.add_theme_constant_override("h_separation", 12)
	_style_ghost(quick_button, 14)
	quick_button.pressed.connect(_on_quick_launch)
	v.add_child(quick_button)

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(filler)
	v.add_child(_hline())
	v.add_child(_spacer(10))
	v.add_child(_label("NIGHTMER GAME STUDIO", 9, col_soft))
	v.add_child(_label("Launcher v%s" % LAUNCHER_VERSION, 11, col_muted))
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
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	var margin := _margin(24, 6, 24, 24)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	margin.add_child(v)

	# ---- grande immagine promozionale
	var hero := PanelContainer.new()
	hero.custom_minimum_size = Vector2(0, 356)
	hero.clip_contents = true
	hero.add_theme_stylebox_override("panel", _box(col_card, 22, Color("7540b8")))
	v.add_child(hero)

	var hero_texture := TextureRect.new()
	hero_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero_texture.texture = _tex(HERO_IMAGE)
	hero.add_child(hero_texture)
	hero.add_child(_gradient(Color(0.03, 0.02, 0.12, 0.92), Color(0.03, 0.02, 0.12, 0.0), Vector2(0, 0.5), Vector2(0.72, 0.5)))
	hero.add_child(_gradient(Color(0.03, 0.02, 0.12, 0.0), Color(0.03, 0.02, 0.12, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 1.0)))
	_round_clip(hero, 24.0)

	var hero_margin := _margin(42, 28, 42, 28)
	hero.add_child(hero_margin)
	var hv := VBoxContainer.new()
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_theme_constant_override("separation", 10)
	hero_margin.add_child(hv)

	hv.add_child(_logo(290))
	var tagline := _label(GAME_TAGLINE, 18, col_muted_light)
	tagline.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	tagline.add_theme_constant_override("shadow_offset_x", 1)
	tagline.add_theme_constant_override("shadow_offset_y", 2)
	hv.add_child(tagline)
	hv.add_child(_spacer(4))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	hv.add_child(row)

	action_button = Button.new()
	action_button.custom_minimum_size = Vector2(210, 58)
	_style_primary(action_button, 19)
	action_button.pressed.connect(_on_action_pressed)
	row.add_child(action_button)

	var more := _round_button("···", 58)
	more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	more.pressed.connect(func(): lib_menu.popup_on_parent(Rect2i(Vector2i(more.get_global_position()) + Vector2i(0, int(more.size.y) + 6), Vector2i(0, 0))))
	row.add_child(more)

	status_label = _label("", 14, col_muted_light)
	status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(200, 0)
	row.add_child(status_label)

	# ---- I nostri giochi
	var gh := HBoxContainer.new()
	v.add_child(gh)
	var gh_title := _label("I nostri giochi", 26, col_text)
	gh_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh.add_child(gh_title)
	var see_all := Button.new()
	see_all.text = "Vedi tutti →"
	see_all.flat = true
	see_all.focus_mode = Control.FOCUS_NONE
	see_all.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	see_all.add_theme_font_size_override("font_size", 14)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		see_all.add_theme_color_override(k, col_soft)
	see_all.pressed.connect(_show_page.bind(1))
	gh.add_child(see_all)

	var gcard := PanelContainer.new()
	gcard.custom_minimum_size = Vector2(270, 0)
	gcard.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	gcard.mouse_filter = Control.MOUSE_FILTER_STOP
	gcard.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	gcard.add_theme_stylebox_override("panel", _box(col_card, 18, col_line))
	gcard.gui_input.connect(_on_game_card_input)
	v.add_child(gcard)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 0)
	gcard.add_child(gv)
	var art := TextureRect.new()
	art.texture = _tex(CARD_IMAGE)
	art.custom_minimum_size = Vector2(0, 118)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gv.add_child(art)
	_round_tex(art, 17.0)
	var gin := _margin(14, 10, 12, 12)
	gv.add_child(gin)
	var grow := HBoxContainer.new()
	gin.add_child(grow)
	var gtext := VBoxContainer.new()
	gtext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gtext.add_theme_constant_override("separation", 6)
	grow.add_child(gtext)
	gtext.add_child(_label(GAME_TITLE, 16, col_text))
	gtext.add_child(_tag(GAME_GENRE))
	var gplay := _round_button("▶", 36)
	gplay.size_flags_vertical = Control.SIZE_SHRINK_END
	gplay.pressed.connect(_on_action_pressed)
	grow.add_child(gplay)

	# ---- ultime novità (note della release su GitHub)
	var news := _card("Ultime novità")
	v.add_child(news[0])
	var nv: VBoxContainer = news[1]
	notes_title = _label("Nessuna informazione disponibile", 16, col_text)
	nv.add_child(notes_title)
	notes_label = _label("", 13, col_muted_light)
	notes_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_child(notes_label)

	# ---- banner dello studio
	var ban := PanelContainer.new()
	ban.add_theme_stylebox_override("panel", _box(Color("0d0a28"), 22, col_line))
	v.add_child(ban)
	var bm := _margin(22, 14, 22, 14)
	ban.add_child(bm)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 16)
	bm.add_child(bh)
	var bmark := TextureRect.new()
	bmark.texture = _tex(LAUNCHER_MARK)
	bmark.custom_minimum_size = Vector2(60, 60)
	bmark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bmark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bh.add_child(bmark)
	var bt := VBoxContainer.new()
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt.alignment = BoxContainer.ALIGNMENT_CENTER
	bt.add_theme_constant_override("separation", 2)
	bh.add_child(bt)
	bt.add_child(_label("NightMer × Dani J", 17, col_text))
	bt.add_child(_label("Costruiamo mondi insieme.", 12, col_muted))
	var bgit := Button.new()
	bgit.text = "GitHub  ↗"
	bgit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_ghost(bgit, 13)
	bgit.pressed.connect(_open_project_github)
	bh.add_child(bgit)

	# ---- colonna a destra: info gioco e team
	var rail_margin := _margin(0, 6, 24, 24)
	rail_margin.custom_minimum_size = Vector2(278, 0)
	outer.add_child(rail_margin)
	var rp := PanelContainer.new()
	rp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rp.add_theme_stylebox_override("panel", _box(Color("0d0a28"), 22, col_line))
	rail_margin.add_child(rp)
	var rm := _margin(20, 22, 20, 20)
	rp.add_child(rm)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	rm.add_child(rv)

	rv.add_child(_label("Info gioco", 21, col_text))
	var poster := TextureRect.new()
	poster.texture = _tex(COVER_IMAGE)
	poster.custom_minimum_size = Vector2(0, 150)
	poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rv.add_child(poster)
	_round_tex(poster, 16.0, true)
	upd_latest_label = _detail_row(rv, "ULTIMA VERSIONE", "-")
	upd_installed_label = _detail_row(rv, "INSTALLATA", "Non installato")
	upd_state_label = _detail_row(rv, "STATO", "Controllo...")
	var check := Button.new()
	check.text = "Controlla aggiornamenti"
	check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_ghost(check, 13)
	check.pressed.connect(_on_check_pressed)
	rv.add_child(check)
	rv.add_child(_hline())
	rv.add_child(_label("Il team", 17, col_text))
	rv.add_child(_team_row("D", "Dani J", col_acc))
	rv.add_child(_team_row("N", "NightMer", Color("bc3dd6")))
	var rail_fill := Control.new()
	rail_fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(rail_fill)
	var rgit := Button.new()
	rgit.text = "Apri GitHub  ↗"
	rgit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_ghost(rgit, 13)
	rgit.pressed.connect(_open_project_github)
	rv.add_child(rgit)

	return outer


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
			sb.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
			sb.shadow_size = 8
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
func _card(title: String) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(col_card, 16, col_line))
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
	heading.add_child(accent)
	heading.add_child(_label(title, 18, col_text))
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
	var normal := _box(col_acc, 12)
	normal.shadow_color = Color(col_acc, 0.30)
	normal.shadow_size = 10
	var hov := _box(col_acc_hover, 12)
	hov.shadow_color = Color(col_acc_hover, 0.55)
	hov.shadow_size = 20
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
	var normal := _box(col_card2, 10, col_line)
	var hov := _box(Color("2a2466"), 10, Color(1, 1, 1, 0.35))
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
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	return b


func _nav_button(text: String, icon_name: String) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = _icon(icon_name)
	b.expand_icon = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_constant_override("icon_max_width", 20)
	b.add_theme_constant_override("h_separation", 14)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


func _style_nav(b: Button, selected: bool) -> void:
	var normal := _box(col_nav_on if selected else Color(0, 0, 0, 0), 12)
	var hov := _box(col_nav_on if selected else col_card2, 12)
	if selected:
		normal.border_width_left = 3
		normal.border_color = col_acc_hover
		normal.shadow_color = Color(col_acc, 0.22)
		normal.shadow_size = 10
	for sb in [normal, hov]:
		sb.content_margin_left = 16
		sb.content_margin_right = 12
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	var text_color := Color.WHITE if selected else col_muted
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, text_color)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(k, text_color)
	if not selected:
		b.add_theme_color_override("font_hover_color", col_text)
		b.add_theme_color_override("icon_hover_color", col_text)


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
	status_label.text = message
	for b in [action_button, library_action_button]:
		b.text = button_text
		b.disabled = not enabled
	_update_all()


func _update_all() -> void:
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
		return ["In esecuzione", Color("4ade80")]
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
	upd_latest_label.text = latest_version if latest_version != "" else "-"
	upd_installed_label.text = _installed_version() if _is_installed() else "Non installato"
	var info := _status_info()
	if state == State.READY:
		upd_state_label.text = "Pronto"
	else:
		upd_state_label.text = str(info[0])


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
	nav_downloads.text = "Download  (1)" if active else "Download"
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
	var line_color := Color("8f5cff")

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
