extends Control
# I comandi disegnati come su una tastiera: i tasti si "premono" uno dopo l'altro.

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

const DESIGN := Vector2(1000, 316)
const STEP := 0.55
const EDGE := Color("b780ff")
const FILL := Color("261545")
const LIT := Color("8b30f0")
# ordine dell'animazione: W A S D, SPAZIO, MOUSE, Esc
const KEYS := [["W", Rect2(120, 38, 78, 73)], ["A", Rect2(36, 123, 78, 73)], ["S", Rect2(120, 123, 78, 73)],
	["D", Rect2(204, 123, 78, 73)], ["SPAZIO", Rect2(341, 123, 292, 73)], ["", Rect2()], ["Esc", Rect2(868, 123, 94, 73)]]
const LABELS := [["Muoviti", 159.0], ["Salta", 487.0], ["Guarda intorno", 749.0], ["Pausa", 915.0]]

var _time := 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = B.font(P.F_BTN)
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	custom_minimum_size.y = DESIGN.y * minf(1.0, size.x / DESIGN.x)
	queue_redraw()


func _process(delta: float) -> void:
	if M.enabled and is_visible_in_tree():
		_time += delta
		queue_redraw()


func _draw() -> void:
	var k := minf(1.0, size.x / DESIGN.x)
	draw_style_box(B.box(P.PANEL, 20, Color(EDGE, 0.35), 1), Rect2(Vector2.ZERO, Vector2(size.x, DESIGN.y * k)))
	draw_set_transform(Vector2((size.x - DESIGN.x * k) * 0.5, 0), 0.0, Vector2(k, k))
	var phase := fmod(_time / STEP, float(KEYS.size()))
	var active := int(phase) if M.enabled else -1
	# quanto è premuto il tasto attivo: 0 -> 1 -> 0
	var push := sin((phase - int(phase)) * PI) if M.enabled else 0.0
	for i in KEYS.size():
		if KEYS[i][0] == "":
			_draw_mouse(push if i == active else 0.0)
			continue
		var on := i == active
		var rect: Rect2 = KEYS[i][1]
		var base := B.box(Color(EDGE, 0.3), 14)
		draw_style_box(base, Rect2(rect.position + Vector2(0, 6), rect.size))
		rect.position.y += 5.0 * push if on else 0.0
		var style := B.box(FILL.lerp(LIT, push if on else 0.0), 14, EDGE, 2)
		if on:
			style.shadow_color = Color(LIT, 0.7 * push)
			style.shadow_size = 16
		draw_style_box(style, rect)
		_write(str(KEYS[i][0]), rect.get_center().x, rect.get_center().y + 8, 23)
	for label in LABELS:
		_write(label[0], label[1], 250, 21)


func _draw_mouse(move: float) -> void:
	# il mouse oscilla a destra e sinistra, come quando si guarda intorno
	var shift := Vector2(sin(_time / STEP * TAU) * 12.0 * move, 0)
	var body := Rect2(Vector2(705, 56) + shift, Vector2(88, 135))
	var style := B.box(FILL.lerp(LIT, move * 0.6), 44, EDGE, 3)
	style.corner_detail = 16
	draw_style_box(style, body)
	var x := body.get_center().x
	draw_line(Vector2(body.position.x + 2, 112), Vector2(body.end.x - 2, 112), EDGE, 3.0, true)
	draw_line(Vector2(x, 58), Vector2(x, 72), EDGE, 3.0, true)
	draw_line(Vector2(x, 97), Vector2(x, 112), EDGE, 3.0, true)


func _write(text: String, center_x: float, baseline: float, font_size: int) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(_font, Vector2(center_x - width * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
