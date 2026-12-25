extends Control
# "La scalata": l'omino salta di piattaforma in piattaforma fino alla bandiera.

const STEPS := [Vector2(65, 822), Vector2(189, 731), Vector2(81, 639), Vector2(198, 548), Vector2(98, 456), Vector2(181, 364), Vector2(73, 273), Vector2(177, 185), Vector2(135, 110)]

var _t := 0.0


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t = fposmod(_t + delta * 1.4, float(STEPS.size()))
		queue_redraw()


func _draw() -> void:
	for p in STEPS:
		draw_rect(Rect2(p + Vector2(-37, 6), Vector2(74, 8)), Color(0.35, 0.18, 0.55))
		draw_rect(Rect2(p + Vector2(-37, -4), Vector2(74, 11)), Color(0.62, 0.28, 1.0))
	var gold := Color(0.95, 0.78, 0.4)
	draw_line(Vector2(128, 80), Vector2(128, 48), gold, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(130, 49), Vector2(150, 56), Vector2(130, 65)]), gold)
	var i := int(_t)
	var f := _t - i
	var a: Vector2 = STEPS[i]
	var b: Vector2 = STEPS[mini(i + 1, STEPS.size() - 1)]
	var m := a.lerp(b, f) + Vector2(0, -sin(f * PI) * 50.0 - 8.0)
	draw_circle(m + Vector2(0, -34), 7.0, Color.WHITE)
	for limb in [[0, -26, 0, -12], [0, -22, -11, -16], [0, -22, 11, -28], [0, -12, -8, 0], [0, -12, 8, 0]]:
		draw_line(m + Vector2(limb[0], limb[1]), m + Vector2(limb[2], limb[3]), Color.WHITE, 4.0, true)
