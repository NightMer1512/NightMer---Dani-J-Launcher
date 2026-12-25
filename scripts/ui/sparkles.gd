extends Control
# Stelline che brillano sullo sfondo.

var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	for i in 14:
		var p := Vector2(fposmod(i * 0.618, 1.0) * size.x, fposmod(i * 0.377 + 0.05, 1.0) * size.y)
		var r := 3.0 + (i % 3) * 1.5
		var c := Color(0.75, 0.6, 1.0, 0.25 + 0.55 * absf(sin(_t * 1.3 + i)))
		draw_line(p - Vector2(r, 0), p + Vector2(r, 0), c, 1.5, true)
		draw_line(p - Vector2(0, r), p + Vector2(0, r), c, 1.5, true)
