extends Control
# Finestra di installazione: scelta della posizione, opzioni di avvio e collegamento desktop.
#
# Segnali:
#   browse_pressed()
#   cancel_pressed()
#   install_pressed(root: String, check_updates: bool, shortcut: bool)

signal browse_pressed()
signal cancel_pressed()
signal install_pressed(root: String, check_updates: bool, shortcut: bool)
signal root_edited(root: String)     # la cartella è cambiata: chi ascolta calcola lo spazio e chiama set_space()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

var _veil: ColorRect
var _panel: PanelContainer
var _root_edit: LineEdit
var _path_label: Label
var _space_label: Label
var _update_check: Button
var _shortcut_check: Button


func _ready() -> void:
	name = "InstallDialog"
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 0.74)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(680, 0)
	var ps := B.box(P.PANEL, 18, Color(P.ACC_LIGHT, 0.35), 1)
	ps.shadow_color = Color(0, 0, 0, 0.6)
	ps.shadow_size = 32
	_panel.add_theme_stylebox_override("panel", ps)
	center.add_child(_panel)

	var m := B.margin(28, 26, 28, 24)
	_panel.add_child(m)
	var v := B.vbox(16)
	m.add_child(v)

	var head := B.hbox(12)
	v.add_child(head)
	var ic_panel := PanelContainer.new()
	ic_panel.add_theme_stylebox_override("panel", B.box(Color(P.ACC, 0.18), 10))
	ic_panel.custom_minimum_size = Vector2(36, 36)
	var icc := CenterContainer.new()
	ic_panel.add_child(icc)
	icc.add_child(B.icon("download", 18, P.ACC_SOFT, 2.2))
	head.add_child(ic_panel)
	var ht := B.vbox(2)
	ht.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(ht)
	ht.add_child(B.fl(P.F_TITLE, "Installa Jump in the Night", 19, P.TEXT, true))
	ht.add_child(B.label("Scegli dove mettere il gioco sul disco.", 12, P.MUTED))

	v.add_child(B.hline())

	var row := B.hbox(18)
	v.add_child(row)
	row.add_child(B.cover_thumb(92, 116, 10))
	var form := B.vbox(8)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(form)
	form.add_child(B.eyebrow("Cartella"))
	var field := B.hbox(8)
	form.add_child(field)
	_root_edit = LineEdit.new()
	B.style_line_edit(_root_edit, 40)
	_root_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_edit.custom_minimum_size = Vector2(330, 40)
	_root_edit.text_changed.connect(_on_root_changed)
	field.add_child(_root_edit)
	var browse := Button.new()
	browse.text = "Sfoglia"
	B.style_secondary(browse, 13, 10)
	browse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	browse.pressed.connect(func(): browse_pressed.emit())
	field.add_child(browse)
	_path_label = B.label("", 11, P.MUTED)
	_path_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	form.add_child(_path_label)
	_space_label = B.label("", 12, P.MUTED)
	_space_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_space_label.custom_minimum_size = Vector2(300, 0)
	form.add_child(_space_label)

	var opts := B.vbox(6)
	v.add_child(opts)
	_update_check = _option_row(opts, "Controlla gli aggiornamenti all'avvio")
	_shortcut_check = _option_row(opts, "Crea un collegamento sul desktop")

	var buttons := B.hbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(buttons)
	var cancel := Button.new()
	cancel.text = "Annulla"
	cancel.custom_minimum_size = Vector2(130, 46)
	B.style_secondary(cancel, 14, 11)
	cancel.pressed.connect(func(): cancel_pressed.emit())
	buttons.add_child(cancel)
	var install := Button.new()
	install.text = "Installa ora"
	install.custom_minimum_size = Vector2(170, 46)
	B.style_primary(install, 14, 11)
	M.press_feedback(install)
	install.pressed.connect(func(): install_pressed.emit(_root_edit.text.strip_edges(), _update_check.button_pressed, _shortcut_check.button_pressed))
	buttons.add_child(install)


func _option_row(parent: Control, text: String) -> Button:
	var row := B.hbox(10)
	parent.add_child(row)
	var cb := CheckButton.new()
	cb.text = text
	cb.focus_mode = Control.FOCUS_NONE
	cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var f := B.regular()
	if f != null:
		cb.add_theme_font_override("font", f)
	cb.add_theme_font_size_override("font_size", 13)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		cb.add_theme_color_override(k, P.TEXT_2)
	row.add_child(cb)
	return cb


func _on_root_changed(text: String) -> void:
	set_root(text)


func set_root(text: String) -> void:
	if _root_edit != null and _root_edit.text != text:
		_root_edit.text = text
	if _path_label != null:
		_path_label.text = "Percorso: " + text.path_join("JumpInTheNight")
		_path_label.add_theme_color_override("font_color", P.MUTED)
	root_edited.emit(text)


# riga sullo spazio su disco: verde/neutra se basta, rossa se non basta
func set_space(text: String, ok: bool) -> void:
	if _space_label == null:
		return
	_space_label.text = text
	_space_label.add_theme_color_override("font_color", P.MUTED if ok else P.ERROR)


func set_options(check_updates: bool, shortcut: bool) -> void:
	_update_check.set_pressed_no_signal(check_updates)
	_shortcut_check.set_pressed_no_signal(shortcut)


func set_error(text: String) -> void:
	if _path_label != null:
		_path_label.text = text
		_path_label.add_theme_color_override("font_color", P.ERROR)


func open(root: String) -> void:
	visible = true
	set_root(root)
	M.popup_in(_veil, _panel)


func close() -> void:
	visible = false
