extends Control
# Vista compatta del launcher (finestra piccola): nome del gioco, stato, avanzamento del download
# e un solo pulsante grande (Gioca / Installa / Aggiorna...). Si apre con il pulsante nella barra
# superiore o con Ctrl+M; il pulsante "espandi" riporta il launcher completo.
#
# Segnali:
#   action_pressed()      pulsante principale
#   expand_pressed()      torna alla vista completa
#   minimize_pressed()    riduci a icona
#   close_pressed()       chiudi il launcher
#   drag_input(event)     eventi del mouse sullo sfondo, per spostare la finestra (WindowKeeper)

signal action_pressed()
signal expand_pressed()
signal minimize_pressed()
signal close_pressed()
signal drag_input(event: InputEvent)

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

var _status_dot: PanelContainer
var _status: Label
var _version: Label
var _message: Label
var _active := false
var _progress_box: Control
var _bar: ProgressBar
var _progress_text: Label
var _percent: Label
var _action: Button
var _action_label: Label
var _action_icon: Control
var _action_icon_holder: CenterContainer


func _ready() -> void:
	name = "CompactView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	# sfondo: prende il mouse e lo inoltra per spostare la finestra
	var drag := Control.new()
	drag.mouse_filter = Control.MOUSE_FILTER_STOP
	drag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	drag.gui_input.connect(func(e): drag_input.emit(e))
	add_child(drag)

	var margin := B.margin(20, 16, 20, 20)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := B.vbox(0)
	margin.add_child(col)

	# ---- riga alta: marchio, titolo, pulsanti finestra
	var top := B.hbox(12)
	col.add_child(top)
	var mark := TextureRect.new()
	mark.texture = load("res://assets/images/launcher_mark.png")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.custom_minimum_size = Vector2(60, 40)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(mark)
	var titles := B.vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(titles)
	titles.add_child(B.fl(P.F_GAME, "Jump in the Night", 19, P.TEXT, true))
	titles.add_child(B.label("NightMer · Dani J Game Studio", 11, P.MUTED))
	var btns := B.hbox(6)
	btns.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(btns)
	for spec in [["expand", "Torna al launcher completo (Ctrl+M)"], ["minimize", "Riduci a icona"], ["close", "Chiudi launcher"]]:
		var b := B.window_button(spec[0], spec[0] == "close")
		b.tooltip_text = spec[1]
		match spec[0]:
			"expand":
				b.pressed.connect(func(): expand_pressed.emit())
			"minimize":
				b.pressed.connect(func(): minimize_pressed.emit())
			_:
				b.pressed.connect(func(): close_pressed.emit())
		btns.add_child(b)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(grow)

	# ---- stato
	var st := B.hbox(8)
	col.add_child(st)
	_status_dot = B.dot(P.MUTED, 9)
	st.add_child(_status_dot)
	_status = B.fl(P.F_TITLE, "Controllo...", 14, P.TEXT, true)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	st.add_child(_status)
	_version = B.label("", 12, P.MUTED)
	st.add_child(_version)
	_message = B.label("", 11, P.MUTED)
	_message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_message.visible = false
	col.add_child(_message)
	col.add_child(B.spacer(0, 10))

	# ---- avanzamento (visibile solo durante download / installazione)
	var pbox := B.vbox(6)
	_progress_box = pbox
	pbox.visible = false
	col.add_child(pbox)
	_bar = B.progress_bar(8, P.ACC_LIGHT)
	_bar.max_value = 100.0
	pbox.add_child(_bar)
	var prow := B.hbox(8)
	pbox.add_child(prow)
	_progress_text = B.label("", 11, P.MUTED)
	_progress_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	prow.add_child(_progress_text)
	_percent = B.fl(P.F_NUM_BOLD, "0%", 12, P.TEXT, true)
	prow.add_child(_percent)
	pbox.add_child(B.spacer(0, 4))

	# ---- pulsante principale
	_action = Button.new()
	_action.custom_minimum_size = Vector2(0, 54)
	B.style_primary(_action, 17, 14)
	_action.pressed.connect(func(): action_pressed.emit())
	M.press_feedback(_action)
	col.add_child(_action)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action.add_child(row)
	_action_icon_holder = CenterContainer.new()
	_action_icon_holder.custom_minimum_size = Vector2(22, 22)
	_action_icon_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_action_icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_action_icon_holder)
	_action_icon = B.icon("play", 20, Color.WHITE, 2.4)
	_action_icon_holder.add_child(_action_icon)
	_action_label = B.fl(P.F_BTN, "GIOCA", 17, Color.WHITE, true)
	_action_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_action_label)

	_ignore_mouse(margin)


# i controlli non interattivi lasciano passare il mouse allo sfondo, così si trascina da ovunque
func _ignore_mouse(node: Node) -> void:
	for c in node.get_children():
		if c is Control and not (c is BaseButton):
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not (c is BaseButton):
			_ignore_mouse(c)


# ---------------------------------------------------------------- aggiornamenti dall'esterno

func set_state(text: String, color: Color, version_text: String) -> void:
	if _status == null:
		return
	_status.text = text
	_status.add_theme_color_override("font_color", color)
	_status_dot.add_theme_stylebox_override("panel", B.box(color, 5))
	_version.text = version_text


func set_action(text: String, icon_kind: String, enabled: bool) -> void:
	if _action_label == null:
		return
	_action_label.text = text.to_upper()
	_action.disabled = not enabled
	_action_icon.queue_free()
	_action_icon = B.icon(icon_kind, 20, Color.WHITE, 2.4)
	_action_icon_holder.add_child(_action_icon)
	_action_icon_holder.visible = icon_kind != ""


func set_active(active: bool) -> void:
	_active = active
	if _progress_box != null:
		_progress_box.visible = active
	if _message != null:
		_message.visible = not active and _message.text != ""


# frase di dettaglio sotto lo stato (es. "Nuova versione disponibile: v1.2.0")
func set_message(text: String) -> void:
	if _message == null:
		return
	_message.text = text
	_message.visible = not _active and text != ""


func set_progress(percent: float, status: String, size_text: String) -> void:
	if _bar == null:
		return
	_bar.value = clampf(percent, 0.0, 100.0)
	_percent.text = "%d%%" % int(round(percent))
	_progress_text.text = status if size_text == "" else "%s · %s" % [status, size_text]
