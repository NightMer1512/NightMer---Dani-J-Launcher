extends Control
# Grafico della velocità (MB/s) disegnato a mano: linea luminosa con riempimento
# sfumato e griglia leggera. Usato nella pagina Download per download, lettura e scrittura.

const P := preload("res://scripts/ui/ui_palette.gd")

var samples: Array[float] = []
var line_color := P.ACC_LIGHT
var max_samples := 60


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 64)


func push(v: float) -> void:
	samples.append(v)
	if samples.size() > max_samples:
		samples.pop_front()
	queue_redraw()


func clear_samples() -> void:
	samples.clear()
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 4.0 or h <= 4.0:
		return
	# griglia
	for i in 3:
		var y := h * (float(i) + 1.0) / 4.0
		draw_line(Vector2(0, y), Vector2(w, y), Color(1, 1, 1, 0.04), 1.0)

	var n := samples.size()
	if n < 2:
		draw_line(Vector2(0, h - 1), Vector2(w, h - 1), Color(line_color, 0.25), 1.5, true)
		return

	var max_v := 0.5
	for s in samples:
		max_v = maxf(max_v, s)
	max_v *= 1.15
	var step := w / float(max_samples - 1)
	var pts := PackedVector2Array()
	for i in n:
		var x := step * float(i)
		var y := h - (samples[i] / max_v) * (h - 8.0) - 2.0
		pts.append(Vector2(x, y))

	# riempimento sfumato sotto la linea
	var fill := pts.duplicate()
	fill.append(Vector2(pts[pts.size() - 1].x, h))
	fill.append(Vector2(pts[0].x, h))
	var colors := PackedColorArray()
	colors.append(Color(line_color, 0.30))
	colors.append(Color(line_color, 0.30))
	colors.append(Color(line_color, 0.0))
	colors.append(Color(line_color, 0.0))
	draw_polygon(fill, colors)
	draw_polyline(pts, Color(line_color, 0.35), 5.0, true)
	draw_polyline(pts, line_color, 2.0, true)
	# punto luminoso sull'ultimo campione
	var last := pts[pts.size() - 1]
	draw_circle(last, 3.2, Color.WHITE)
	draw_circle(last, 6.0, Color(line_color, 0.25))
