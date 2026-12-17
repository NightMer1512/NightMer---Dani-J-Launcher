extends Control
# Launcher per "Jump in the Night" (Godot 4.x) - grafica ispirata al sito del progetto

const OWNER := "NightMer1512"
const REPO := "only-upProject"

const GAME_SUBTITLE := "Parkour 3D  ·  Sali più in alto che puoi"
const GAME_FOLDER := "Jump in the Night"
const GAME_EXE := "Jump in the Night.exe"

# Immagini (metti questi file nella cartella del progetto, accanto a launcher.gd)
const HERO_IMAGE := "res://hero.jpg"      # banner (screenshot del gioco)
const POSTER_IMAGE := "res://poster.jpg"  # copertina verticale (libreria / download)
const LOGO_IMAGE := "res://logo.png"      # logo con sfondo trasparente
const STUDIO_LOGO_IMAGE := "res://nightmer_danij_mark.png"
const FONT_REGULAR := "res://fonts/inter-700.woff"   # testo normale (grassetto)
const FONT_BOLD := "res://fonts/inter-800.woff"
const LOGO_RATIO := 0.589                 # altezza / larghezza del logo

const HEADERS_API := ["User-Agent: JumpInTheNightLauncher", "Accept: application/vnd.github+json"]
const HEADERS_DOWNLOAD := ["User-Agent: JumpInTheNightLauncher"]

enum State { CHECKING, NEEDS_UPDATE, DOWNLOADING, EXTRACTING, READY, ERROR }

# colori (palette viola / magenta)
var col_bg := Color("090620")
var col_sidebar := Color("0d0928")
var col_card := Color("130e33")
var col_line := Color("2f2766")
var col_accent := Color("7c4dff")
var col_accent_hover := Color("9a73ff")
var col_pink := Color("e0409a")
var col_accent_soft := Color("b8a9ff")
var col_accent_bg := Color("221a58")
var col_text := Color("f4f1ff")
var col_muted := Color("9c97c9")
var col_muted_light := Color("d8d3ff")
var col_ok := Color("4ade80")

var api_url := "https://api.github.com/repos/%s/%s/releases/latest" % [OWNER, REPO]

var state: State = State.CHECKING
var install_dir := ""
var zip_path := ""
var history_path := ""
var staging_dir := ""
var expected_zip_size := 0
var expected_zip_digest := ""
var latest_version := ""
var download_url := ""
var thread: Thread
var font_bold: Font
var _tex_cache := {}

var http: HTTPRequest
var home_page: Control
var library_page: Control
var downloads_page: Control
var nav_home: Button
var nav_library: Button
var nav_downloads: Button
var action_button: Button
var status_label: Label
var notes_title: Label
var notes_label: Label
var lib_version_label: Label
var lib_path_label: Label
var uninstall_button: Button
var tile_latest: Label
var tile_installed: Label
var tile_state: Label

# pagina download
var dl_active_card: Control
var dl_empty_label: Label
var dl_bar: ProgressBar
var dl_status_label: Label
var dl_size_label: Label
var dl_speed_label: Label
var dl_graph: SpeedGraph
var dl_cancel_button: Button
var recent_status_label: Label
var dl_read_label: Label
var dl_write_label: Label
var rd_graph: SpeedGraph
var wr_graph: SpeedGraph

var _uninstall_confirm := false
var _speed_timer := 0.0
var _speed_last_bytes := 0
var _speed_mb := 0.0
var _io_last_size := 0
var _zip_bytes := 0
var _zip_ratio := 1.0
var _download_offset := 0
var _resume_supported := false


func _ready() -> void:
	install_dir = ProjectSettings.globalize_path("user://game")
	zip_path = ProjectSettings.globalize_path("user://update.zip")
	history_path = ProjectSettings.globalize_path("user://history.json")
	staging_dir = ProjectSettings.globalize_path("user://install-staging")
	DirAccess.make_dir_recursive_absolute(install_dir)

	var w := get_window()
	w.title = "Jump in the Night Launcher"
	w.min_size = Vector2i(1000, 640)
	w.size = Vector2i(1280, 760)
	w.move_to_center()

	for c in get_children():
		c.queue_free()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_report_missing_assets()
	_setup_fonts()
	_build_ui()

	http = HTTPRequest.new()
	_resume_supported = _object_has_property(http, "keep_partial_download") and _object_has_property(http, "append_to_download_file")
	add_child(http)
	http.request_completed.connect(_on_request_completed)
	_check_for_updates()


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
	for p in [HERO_IMAGE, POSTER_IMAGE, LOGO_IMAGE, STUDIO_LOGO_IMAGE, FONT_REGULAR, FONT_BOLD]:
		if not ResourceLoader.exists(p) and not FileAccess.file_exists(p):
			push_warning("Launcher: file mancante -> " + p)


func _object_has_property(object: Object, property_name: String) -> bool:
	for property_info in object.get_property_list():
		if str(property_info.get("name", "")) == property_name:
			return true
	return false


# ritaglia il banner con gli angoli arrotondati (i figli usano lo stesso materiale)
func _round_clip(node: Control, radius: float) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float radius = 24.0;
uniform vec2 rect_size = vec2(960.0, 440.0);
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


# ================================================================ INTERFACCIA

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = col_bg
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	root.add_child(_build_sidebar())

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 0)
	root.add_child(content)
	content.add_child(_build_topbar())

	var pages := Control.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(pages)

	home_page = _build_home()
	library_page = _build_library()
	downloads_page = _build_downloads()
	pages.add_child(home_page)
	pages.add_child(library_page)
	pages.add_child(downloads_page)
	home_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	library_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	downloads_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_show_page(0)


func _build_topbar() -> Control:
	var bar := PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 76)
	var style := _box(Color("0b0820"), 0)
	style.border_width_bottom = 1
	style.border_color = col_line
	bar.add_theme_stylebox_override("panel", style)

	var margin := _margin(30, 10, 28, 10)
	bar.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(row)

	var page_heading := VBoxContainer.new()
	page_heading.add_theme_constant_override("separation", 1)
	row.add_child(page_heading)
	page_heading.add_child(_label("Jump in the Night", 16, col_text))
	page_heading.add_child(_label("GAME LAUNCHER", 10, col_muted))

	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(fill)

	var profile := PanelContainer.new()
	profile.add_theme_stylebox_override("panel", _box(Color("151032"), 22, col_line))
	row.add_child(profile)
	var profile_margin := _margin(10, 7, 16, 7)
	profile.add_child(profile_margin)
	var profile_row := HBoxContainer.new()
	profile_row.add_theme_constant_override("separation", 10)
	profile_margin.add_child(profile_row)

	var mark := TextureRect.new()
	mark.custom_minimum_size = Vector2(38, 38)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture = _tex(STUDIO_LOGO_IMAGE)
	profile_row.add_child(mark)
	profile_row.add_child(_label("NightMer × Dani J", 13, col_text))
	profile_row.add_child(_label("⌄", 14, col_accent_soft))
	return bar


func _build_sidebar() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(250, 0)
	var sb := _box(col_sidebar, 0)
	sb.border_width_right = 1
	sb.border_color = col_line
	panel.add_theme_stylebox_override("panel", sb)

	var margin := _margin(22, 28, 22, 20)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)

	v.add_child(_logo(206))
	v.add_child(_spacer(26))

	nav_home = _nav_button("Home")
	nav_home.pressed.connect(_show_page.bind(0))
	nav_library = _nav_button("Libreria")
	nav_library.pressed.connect(_show_page.bind(1))
	v.add_child(nav_home)
	v.add_child(nav_library)

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(filler)

	nav_downloads = _nav_button("Download")
	nav_downloads.pressed.connect(_show_page.bind(2))
	v.add_child(nav_downloads)
	v.add_child(_spacer(8))
	v.add_child(_label("Launcher v1.1", 12, col_muted))
	return panel


func _build_home() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var margin := _margin(36, 32, 36, 32)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	margin.add_child(v)

	# ---- banner del gioco
	var hero := PanelContainer.new()
	hero.custom_minimum_size = Vector2(0, 344)
	hero.clip_contents = true
	hero.add_theme_stylebox_override("panel", _box(Color("1a1450"), 24, col_line))
	v.add_child(hero)

	var hero_texture := TextureRect.new()
	hero_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero_texture.texture = _tex(HERO_IMAGE)
	hero.add_child(hero_texture)

	# velo viola + alone magenta + sfumature scure per leggere bene logo e testi
	var tint := ColorRect.new()
	tint.color = Color(0.33, 0.12, 0.70, 0.30)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(tint)
	hero.add_child(_gradient(Color(0.035, 0.024, 0.125, 0.95), Color(0.035, 0.024, 0.125, 0.0), Vector2(0, 0.5), Vector2(0.78, 0.5)))
	hero.add_child(_glow(Color(0.88, 0.25, 0.60, 0.55), Vector2(0.92, 1.0), 0.65))
	hero.add_child(_gradient(Color(0.035, 0.024, 0.125, 0.0), Color(0.035, 0.024, 0.125, 0.70), Vector2(0.5, 0.5), Vector2(0.5, 1.0)))

	_round_clip(hero, 24.0)

	var hero_margin := _margin(40, 36, 40, 36)
	hero.add_child(hero_margin)
	var hv := VBoxContainer.new()
	hv.alignment = BoxContainer.ALIGNMENT_END
	hv.add_theme_constant_override("separation", 12)
	hero_margin.add_child(hv)

	hv.add_child(_pill("NUOVO GIOCO  ·  PARKOUR 3D"))
	var game_title := HBoxContainer.new()
	game_title.add_theme_constant_override("separation", 0)
	game_title.add_child(_label("Jump in the ", 40, col_text))
	game_title.add_child(_label("Night", 40, col_accent_hover))
	hv.add_child(game_title)
	hv.add_child(_label(GAME_SUBTITLE, 17, col_muted_light))
	hv.add_child(_spacer(6))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	hv.add_child(row)

	action_button = Button.new()
	action_button.custom_minimum_size = Vector2(240, 58)
	_style_gradient_button(action_button, col_accent, col_pink, 18)
	action_button.pressed.connect(_on_action_pressed)
	row.add_child(action_button)

	status_label = _label("", 15, col_text)
	status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(status_label)

	# ---- riquadri informativi
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 16)
	v.add_child(tiles)
	tile_latest = _info_tile(tiles, "ULTIMA VERSIONE", col_accent_soft)
	tile_installed = _info_tile(tiles, "INSTALLATA", col_pink)
	tile_state = _info_tile(tiles, "STATO", col_ok)

	# ---- novità
	v.add_child(_label("Novità", 28, col_text))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(col_card, 20, col_line))
	v.add_child(card)

	var card_margin := _margin(26, 22, 26, 22)
	card.add_child(card_margin)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card_margin.add_child(cv)

	notes_title = _label("Nessuna informazione disponibile", 18, col_text)
	cv.add_child(notes_title)
	notes_label = _label("", 14, col_muted)
	notes_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(notes_label)

	return scroll


func _build_library() -> Control:
	var margin := _margin(36, 32, 36, 32)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	margin.add_child(v)

	v.add_child(_label("Libreria", 32, col_text))

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(col_card, 20, col_line))
	v.add_child(card)

	var card_margin := _margin(22, 22, 22, 22)
	card.add_child(card_margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	card_margin.add_child(row)

	row.add_child(_thumb(130, 170, 14))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 8)
	row.add_child(info)

	info.add_child(_label("Jump in the Night", 26, col_text))
	lib_version_label = _label("", 15, col_accent_soft)
	info.add_child(lib_version_label)
	lib_path_label = _label("", 12, col_muted)
	lib_path_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	info.add_child(lib_path_label)
	info.add_child(_spacer(6))

	uninstall_button = Button.new()
	uninstall_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_style_button(uninstall_button, col_accent_bg, Color("322a7a"), 15)
	uninstall_button.pressed.connect(_on_uninstall_pressed)
	info.add_child(uninstall_button)

	return margin


func _build_downloads() -> Control:
	var margin := _margin(36, 32, 36, 32)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	margin.add_child(v)

	v.add_child(_label("Attività recente", 32, col_text))
	v.add_child(_spacer(4))
	v.add_child(_label("IN CORSO", 12, col_accent_soft))

	dl_empty_label = _label("Nessun download in corso.", 14, col_muted)
	v.add_child(dl_empty_label)

	# ---- scheda del download attivo
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(col_card, 20, col_line))
	v.add_child(card)
	dl_active_card = card

	var cm := _margin(20, 18, 20, 18)
	card.add_child(cm)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 14)
	cm.add_child(cv)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	cv.add_child(top)

	top.add_child(_thumb(52, 68, 10))

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 6)
	top.add_child(mid)
	mid.add_child(_label("Jump in the Night", 16, col_text))

	dl_bar = ProgressBar.new()
	dl_bar.show_percentage = false
	dl_bar.custom_minimum_size = Vector2(0, 6)
	dl_bar.add_theme_stylebox_override("background", _box(col_accent_bg, 3))
	dl_bar.add_theme_stylebox_override("fill", _box(col_accent_hover, 3))
	mid.add_child(dl_bar)

	dl_status_label = _label("", 12, col_muted_light)
	mid.add_child(dl_status_label)

	dl_size_label = _label("", 12, col_muted_light)
	dl_size_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(dl_size_label)

	dl_cancel_button = Button.new()
	dl_cancel_button.text = "Pausa" if _resume_supported else "Annulla"
	dl_cancel_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_button(dl_cancel_button, col_accent_bg, Color("322a7a"), 14)
	dl_cancel_button.pressed.connect(_on_cancel_pressed)
	top.add_child(dl_cancel_button)

	# ---- riquadro con i tre grafici: Download / Lettura / Scrittura
	var stats := PanelContainer.new()
	stats.add_theme_stylebox_override("panel", _box(Color("0d0928"), 14, col_line))
	cv.add_child(stats)
	var sm := _margin(14, 10, 14, 10)
	stats.add_child(sm)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 14)
	sm.add_child(srow)

	var c1 := _stat_column(srow, "Download", col_accent_soft)
	dl_speed_label = c1[0]
	dl_graph = c1[1]
	srow.add_child(_vline())
	var c2 := _stat_column(srow, "Lettura", col_pink)
	dl_read_label = c2[0]
	rd_graph = c2[1]
	srow.add_child(_vline())
	var c3 := _stat_column(srow, "Scrittura", Color("ff6b8a"))
	dl_write_label = c3[0]
	wr_graph = c3[1]

	# ---- recenti
	v.add_child(_spacer(6))
	v.add_child(_label("RECENTI", 12, col_accent_soft))

	var rc := PanelContainer.new()
	rc.add_theme_stylebox_override("panel", _box(col_card, 20, col_line))
	v.add_child(rc)
	var rm := _margin(20, 16, 20, 16)
	rc.add_child(rm)
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 16)
	rm.add_child(rrow)
	rrow.add_child(_thumb(40, 52, 8))
	var rinfo := VBoxContainer.new()
	rinfo.alignment = BoxContainer.ALIGNMENT_CENTER
	rrow.add_child(rinfo)
	rinfo.add_child(_label("Jump in the Night", 16, col_text))
	recent_status_label = _label("", 12, col_muted_light)
	rinfo.add_child(recent_status_label)

	return margin


func _show_page(index: int) -> void:
	home_page.visible = index == 0
	library_page.visible = index == 1
	downloads_page.visible = index == 2
	_style_nav(nav_home, index == 0)
	_style_nav(nav_library, index == 1)
	_style_nav(nav_downloads, index == 2)


# ================================================================ HELPER GRAFICI

func _box(color: Color, radius: int = 8, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border.a > 0.0:
		sb.set_border_width_all(1)
		sb.border_color = border
	return sb


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if size >= 16 and font_bold != null:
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


# logo con sfondo trasparente (se manca il file mostra il titolo scritto)
func _logo(width: int) -> Control:
	var logo_tex := _tex(LOGO_IMAGE)
	if logo_tex != null:
		var t := TextureRect.new()
		t.texture = logo_tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(width, width * LOGO_RATIO)
		t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return t
	return _label("JUMP IN THE NIGHT", int(width / 9.0), col_text)


# etichetta a pillola (come i badge del sito)
func _pill(text: String) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sb := _box(Color(0.07, 0.05, 0.18, 0.72), 99, Color(1, 1, 1, 0.18))
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(_label(text, 12, col_muted_light))
	return p


# sfumatura (per scurire l'immagine del banner)
func _gradient(from_color: Color, to_color: Color, from_pos: Vector2, to_pos: Vector2) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([from_color, to_color])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = from_pos
	gt.fill_to = to_pos
	gt.width = 256
	gt.height = 256
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# alone sfumato (cerchio che sfuma nel trasparente)
func _glow(color: Color, center: Vector2, radius: float) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([color, Color(color, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = center
	gt.fill_to = center + Vector2(radius, 0.0)
	gt.width = 256
	gt.height = 256
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# sfondo con gradiente orizzontale e angoli arrotondati (per i pulsanti)
func _grad_style(c1: Color, c2: Color, radius: int) -> StyleBoxTexture:
	var w := 192
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var col := c1.lerp(c2, float(x) / float(w - 1))
			var dx := maxf(maxf(float(radius - x), float(x - (w - 1 - radius))), 0.0)
			var dy := maxf(maxf(float(radius - y), float(y - (h - 1 - radius))), 0.0)
			var d := sqrt(dx * dx + dy * dy)
			col.a = clampf(float(radius) - d + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, col)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	sb.texture_margin_left = radius
	sb.texture_margin_right = radius
	sb.texture_margin_top = radius
	sb.texture_margin_bottom = radius
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


func _style_gradient_button(b: Button, c1: Color, c2: Color, font_size: int) -> void:
	_style_button(b, c1, c2, font_size)  # colori del testo, stato disabilitato, cursore
	var normal := _grad_style(c1, c2, 16)
	var hov := _grad_style(c1.lightened(0.12), c2.lightened(0.12), 16)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)


# riquadro informativo con barra colorata a sinistra; restituisce l'etichetta del valore
func _info_tile(parent: Control, title: String, accent: Color) -> Label:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _box(col_card, 18, col_line))
	parent.add_child(p)
	var m := _margin(20, 16, 20, 16)
	p.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	m.add_child(h)
	var bar := PanelContainer.new()
	bar.custom_minimum_size = Vector2(5, 40)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("panel", _box(accent, 3))
	h.add_child(bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	h.add_child(col)
	col.add_child(_label(title, 11, col_muted))
	var val := _label("-", 18, col_text)
	col.add_child(val)
	return val


# colonna "nome + valore + grafico" della pagina Download
func _stat_column(parent: Control, title: String, color: Color) -> Array:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 12)
	parent.add_child(h)
	var info := VBoxContainer.new()
	info.custom_minimum_size = Vector2(104, 0)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(info)
	info.add_child(_label(title, 12, col_muted))
	var val := _label("0.0 MB/s", 15, col_text)
	info.add_child(val)
	var g := SpeedGraph.new()
	g.line_color = color
	g.custom_minimum_size = Vector2(0, 64)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(g)
	return [val, g]


func _vline() -> Control:
	var c := ColorRect.new()
	c.color = col_line
	c.custom_minimum_size = Vector2(1, 56)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func _thumb(w: int, h: int, radius: int) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(w, h)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.clip_contents = true
	p.add_theme_stylebox_override("panel", _box(Color("1a1450"), radius, col_line))
	var poster_tex := _tex(POSTER_IMAGE)
	if poster_tex != null:
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.texture = poster_tex
		p.add_child(t)
	else:
		var l := _label("JITN", 12, col_text)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
	return p


func _style_button(b: Button, bg: Color, hover: Color, font_size: int) -> void:
	var normal := _box(bg, 14)
	var hov := _box(hover, 14)
	var dis := _box(Color("2a2560"), 14)
	for sb in [normal, hov, dis]:
		sb.content_margin_left = 28
		sb.content_margin_right = 28
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("8a86b8"))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE


func _nav_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


func _style_nav(b: Button, selected: bool) -> void:
	var normal := _box(col_accent_bg if selected else Color(0, 0, 0, 0), 12)
	var hov := _box(Color("2c2570"), 12)
	for sb in [normal, hov]:
		sb.content_margin_left = 16
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	var c := col_accent_soft if selected else col_muted
	b.add_theme_color_override("font_color", c)
	b.add_theme_color_override("font_hover_color", col_text)
	b.add_theme_color_override("font_pressed_color", col_text)


# ================================================================ FORMATTAZIONE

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


# ================================================================ PERCORSI

func _version_file() -> String:
	return install_dir + "/version.txt"


func _game_path() -> String:
	return install_dir + "/" + GAME_FOLDER + "/" + GAME_EXE


func _is_installed() -> bool:
	return FileAccess.file_exists(_game_path()) and FileAccess.file_exists(_version_file())


func _installed_version() -> String:
	var f := FileAccess.open(_version_file(), FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text().strip_edges()


# ================================================================ STATO

func _set_state(new_state: State, message: String, button_text: String, enabled: bool) -> void:
	state = new_state
	status_label.text = message
	action_button.text = button_text
	action_button.disabled = not enabled
	_update_library()
	_update_downloads_page()
	_update_tiles()


func _update_tiles() -> void:
	if tile_latest == null:
		return
	tile_latest.text = latest_version if latest_version != "" else "-"
	tile_installed.text = _installed_version() if _is_installed() else "Non installata"
	var names := {
		State.CHECKING: "Controllo...",
		State.NEEDS_UPDATE: "Da scaricare",
		State.DOWNLOADING: "Download",
		State.EXTRACTING: "Installazione",
		State.READY: "Pronto a giocare",
		State.ERROR: "Errore",
	}
	tile_state.text = names[state]
	tile_state.add_theme_color_override("font_color", col_ok if state == State.READY else col_text)


func _update_library() -> void:
	if lib_version_label == null:
		return
	if _is_installed():
		lib_version_label.text = "Installato  ·  versione %s" % _installed_version()
	else:
		lib_version_label.text = "Non installato"
	lib_path_label.text = "Cartella: %s" % install_dir
	var busy := state == State.DOWNLOADING or state == State.EXTRACTING
	uninstall_button.disabled = busy or not _is_installed()
	_uninstall_confirm = false
	uninstall_button.text = "Disinstalla"


func _update_downloads_page() -> void:
	if dl_active_card == null:
		return
	var active := state == State.DOWNLOADING or state == State.EXTRACTING
	dl_active_card.visible = active
	dl_empty_label.visible = not active
	dl_cancel_button.visible = state == State.DOWNLOADING
	dl_cancel_button.text = "Pausa" if _resume_supported else "Annulla"
	if _resume_supported and state == State.NEEDS_UPDATE and status_label.text == "Download in pausa":
		dl_empty_label.text = "Download in pausa. Premi RIPRENDI per continuare."
	else:
		dl_empty_label.text = "Nessun download in corso."
	nav_downloads.text = "Download  (1)" if active else "Download"
	if state == State.EXTRACTING:
		dl_bar.value = 100
		dl_status_label.text = "Installazione in corso..."
		dl_speed_label.text = "0.0 MB/s"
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


func _on_check_failed() -> void:
	if _is_installed():
		_set_state(State.READY, "Impossibile controllare gli aggiornamenti (sei offline?)", "GIOCA", true)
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

	if _is_installed() and _installed_version() == latest_version:
		_set_state(State.READY, "Gioco aggiornato (%s)" % latest_version, "GIOCA", true)
	elif _is_installed():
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


# ================================================================ 2. DOWNLOAD

func _on_action_pressed() -> void:
	match state:
		State.NEEDS_UPDATE:
			_start_download()
		State.READY:
			_launch_game()
		State.ERROR:
			_check_for_updates()


func _start_download() -> void:
	var saved_url := ""
	var url_path := ProjectSettings.globalize_path("user://update-url.txt")
	var url_file := FileAccess.open(url_path, FileAccess.READ)
	if url_file:
		saved_url = url_file.get_as_text().strip_edges()
	if FileAccess.file_exists(zip_path) and (saved_url != download_url or not _resume_supported):
		DirAccess.remove_absolute(zip_path)
	var url_write := FileAccess.open(url_path, FileAccess.WRITE)
	if url_write:
		url_write.store_string(download_url)
		url_write.close()
	var offset := 0
	var partial := FileAccess.open(zip_path, FileAccess.READ) if _resume_supported else null
	if partial:
		offset = partial.get_length()
	_download_offset = offset
	var request_headers := HEADERS_DOWNLOAD.duplicate()
	if _resume_supported and offset > 0:
		request_headers.append("Range: bytes=%d-" % offset)
	_speed_timer = 0.0
	_speed_last_bytes = offset
	_speed_mb = 0.0
	dl_bar.value = float(offset) * 100.0 / float(expected_zip_size) if expected_zip_size > 0 else 0.0
	dl_size_label.text = ""
	dl_status_label.text = "Download in avvio..."
	dl_speed_label.text = "0.0 MB/s"
	dl_read_label.text = "0.0 MB/s"
	dl_write_label.text = "0.0 MB/s"
	dl_graph.clear_samples()
	rd_graph.clear_samples()
	wr_graph.clear_samples()
	dl_empty_label.text = "Nessun download in corso."
	_set_state(State.DOWNLOADING, "Download in corso...", "DOWNLOAD...", false)
	http.download_file = zip_path
	if _resume_supported:
		http.set("keep_partial_download", true)
		http.set("append_to_download_file", offset > 0)
	var err := http.request(download_url, request_headers)
	if err != OK:
		_set_state(State.ERROR, "Impossibile avviare il download.", "RIPROVA", true)


func _on_cancel_pressed() -> void:
	if state != State.DOWNLOADING:
		return
	if _resume_supported:
		_set_state(State.NEEDS_UPDATE, "Download in pausa", "RIPRENDI", true)
	else:
		_set_state(State.NEEDS_UPDATE, "Download annullato", "AGGIORNA" if _is_installed() else "INSTALLA", true)
	http.cancel_request()


func _process(delta: float) -> void:
	if state == State.DOWNLOADING:
		_process_download(delta)
	elif state == State.EXTRACTING:
		_process_extract(delta)


func _process_download(delta: float) -> void:
	var total := http.get_body_size()
	var done := _download_offset + http.get_downloaded_bytes()

	_speed_timer += delta
	if _speed_timer >= 1.0:
		_speed_mb = (done - _speed_last_bytes) / 1048576.0 / _speed_timer
		_speed_last_bytes = done
		_speed_timer = 0.0
		dl_graph.push(_speed_mb)
		rd_graph.push(0.0)             # durante il download non si legge nulla dal disco
		wr_graph.push(_speed_mb)       # i dati scaricati vengono scritti nello ZIP

	dl_speed_label.text = "%.1f MB/s" % _speed_mb
	dl_read_label.text = "0.0 MB/s"
	dl_write_label.text = "%.1f MB/s" % _speed_mb

	if total > 0:
		dl_bar.value = done * 100.0 / total
		dl_size_label.text = "%s di %s" % [_fmt_size(done), _fmt_size(total)]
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


func _load_ratio() -> float:
	var f := FileAccess.open(history_path, FileAccess.READ)
	if f == null:
		return 1.0
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return 1.0
	return clampf(float(data.get("ratio", 1.0)), 0.05, 1.0)


func _handle_download(result: int, code: int) -> void:
	if code == 403:
		_set_state(State.ERROR, "GitHub ha rifiutato il download (403). Riprova più tardi.", "RIPROVA", true)
		return
	if result != HTTPRequest.RESULT_SUCCESS or (code != 200 and code != 206):
		_set_state(State.ERROR, "Download non riuscito. Riprova.", "RIPROVA", true)
		return
	var downloaded := FileAccess.open(zip_path, FileAccess.READ)
	if downloaded == null:
		_set_state(State.ERROR, "File scaricato non leggibile. Riprova.", "RIPROVA", true)
		return
	_zip_bytes = downloaded.get_length()
	if expected_zip_size > 0 and _zip_bytes != expected_zip_size:
		DirAccess.remove_absolute(zip_path)
		_set_state(State.ERROR, "Download incompleto: dimensione diversa da quella attesa. Riprova.", "RIPROVA", true)
		return
	if expected_zip_digest.begins_with("sha256:"):
		var actual_digest := _file_sha256(zip_path)
		if actual_digest == "" or actual_digest.to_lower() != expected_zip_digest.trim_prefix("sha256:").to_lower():
			DirAccess.remove_absolute(zip_path)
			_set_state(State.ERROR, "Controllo SHA-256 non riuscito. Scarica di nuovo.", "RIPROVA", true)
			return
	_start_extraction()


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


# ================================================================ 3. INSTALLAZIONE

func _start_extraction() -> void:
	var zf := FileAccess.open(zip_path, FileAccess.READ)
	_zip_bytes = zf.get_length() if zf else 0
	zf = null
	_zip_ratio = _load_ratio()
	_remove_dir_recursive(staging_dir)
	DirAccess.make_dir_recursive_absolute(staging_dir)
	_io_last_size = 0
	_speed_timer = 0.0
	dl_size_label.text = _fmt_size(_zip_bytes)
	_set_state(State.EXTRACTING, "Installazione in corso...", "INSTALLAZIONE...", false)
	thread = Thread.new()
	thread.start(_extract_worker)


func _extract_worker() -> void:
	# tar.exe è incluso in Windows 10 e 11 e legge anche gli ZIP
	var output := []
	var code := OS.execute("tar", ["-xf", zip_path, "-C", staging_dir], output, true)
	_extract_done.call_deferred(code)


func _extract_done(code: int) -> void:
	thread.wait_to_finish()
	var staged_game := staging_dir + "/" + GAME_FOLDER
	if code != 0 or not FileAccess.file_exists(staged_game + "/" + GAME_EXE):
		_remove_dir_recursive(staging_dir)
		_set_state(State.ERROR, "Installazione non riuscita. Riprova.", "RIPROVA", true)
		return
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

	var f := FileAccess.open(_version_file(), FileAccess.WRITE)
	if f:
		f.store_string(latest_version)
		f.close()

	var installed := _dir_size(install_dir)
	var ratio := 1.0
	if installed > 0 and _zip_bytes > 0:
		ratio = clampf(float(_zip_bytes) / float(installed), 0.05, 1.0)

	var h := FileAccess.open(history_path, FileAccess.WRITE)
	if h:
		h.store_string(JSON.stringify({"version": latest_version, "time": Time.get_unix_time_from_system(), "ratio": ratio}))
		h.close()

	_set_state(State.READY, "Installato! Versione %s" % latest_version, "GIOCA", true)


# ================================================================ 4. AVVIO E DISINSTALLAZIONE

func _launch_game() -> void:
	var pid := OS.create_process(_game_path(), [])
	if pid == -1:
		_set_state(State.ERROR, "Impossibile avviare il gioco.", "RIPROVA", true)
		return
	get_tree().quit()


func _on_uninstall_pressed() -> void:
	if not _uninstall_confirm:
		_uninstall_confirm = true
		uninstall_button.text = "Clicca di nuovo per confermare"
		return
	_remove_dir_recursive(install_dir)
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
	var line_color := Color("9a8bff")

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
