extends RefCounted
# Sistema di notifiche (toast) del launcher: compaiono in basso a destra con fade +
# scorrimento e si chiudono da sole. Tre tipi: info, success, error.

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

var enabled := true      # false = nessun avviso (vista compatta: lo stato è già sulla finestra)
var _layer: Control
var _stack: VBoxContainer
var _current: Control


func attach(parent: Control) -> void:
	_layer = Control.new()
	_layer.name = "ToastLayer"
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(_layer)
	_stack = B.vbox(10)
	_stack.alignment = BoxContainer.ALIGNMENT_END
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_stack)
	_stack.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_stack.offset_left = -460
	_stack.offset_right = -28
	_stack.offset_top = -140
	_stack.offset_bottom = -28
	_stack.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_stack.grow_horizontal = Control.GROW_DIRECTION_BEGIN


func info(text: String) -> void:
	show_toast(text, "info")


func success(text: String) -> void:
	show_toast(text, "success")


func error(text: String) -> void:
	show_toast(text, "error")


func show_toast(text: String, kind: String = "info", seconds: float = 3.6) -> void:
	if _stack == null or not enabled:
		return
	var color: Color = P.ACC_LIGHT
	var icon_kind := "info"
	if kind == "success":
		color = P.SUCCESS
		icon_kind = "check"
	elif kind == "error":
		color = P.ERROR
		icon_kind = "warning"
	elif kind == "download":
		color = P.ACC_LIGHT
		icon_kind = "download"

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := B.box(Color(0.07, 0.055, 0.14, 0.97), 12, Color(color.r, color.g, color.b, 0.45), 1)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 16
	sb.content_margin_left = 16
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)

	var row := B.hbox(12)
	panel.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(26, 26)
	holder.add_child(B.icon(icon_kind, 20, color, 2.2))
	row.add_child(holder)
	var lbl := B.label(text, 13, P.TEXT_2, true)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(330, 0)
	row.add_child(lbl)

	_stack.add_child(panel)
	panel.modulate.a = 0.0
	if M.enabled:
		var tw := panel.create_tween()
		tw.set_parallel(true)
		tw.tween_property(panel, "modulate:a", 1.0, 0.22)
		tw.tween_property(panel, "position:x", panel.position.x, 0.3).from(panel.position.x + 30.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# chiude il toast più vecchio se ce ne sono troppi
	while _stack.get_child_count() > 3:
		var old := _stack.get_child(0)
		_stack.remove_child(old)
		old.queue_free()
	var timer := panel.get_tree().create_timer(seconds)
	timer.timeout.connect(func():
		if not is_instance_valid(panel):
			return
		var out := panel.create_tween()
		out.set_parallel(true)
		out.tween_property(panel, "modulate:a", 0.0, 0.25)
		out.tween_property(panel, "position:x", panel.position.x + 24.0, 0.25)
		out.chain().tween_callback(panel.queue_free))
