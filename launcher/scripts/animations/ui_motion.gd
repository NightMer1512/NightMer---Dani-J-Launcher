extends RefCounted
# Micro-animazioni condivise: comparsa a cascata, hover, pressione, flash, transizioni di pagina.
#
# Ogni funzione rispetta l'impostazione "Animazioni": quando è disattivata i nodi arrivano
# direttamente allo stato finale (nessun tween).

const P := preload("res://scripts/ui/ui_palette.gd")

static var enabled := true


static func set_enabled(on: bool) -> void:
	enabled = on


# fa comparire i figli di `parent` uno dopo l'altro (fade + leggero ingrandimento)
# Nota: i figli sono gestiti dai container, quindi non si tocca la loro posizione:
# si anima solo l'opacità, che non interferisce con il layout.
static func stagger_in(parent: Control, items: Array, delay: float = 0.0, step: float = 0.06, rise: float = 18.0, duration: float = 0.32) -> void:
	if not enabled:
		for it in items:
			if is_instance_valid(it):
				it.modulate.a = 1.0
		return
	for i in items.size():
		var it: Control = items[i]
		if not is_instance_valid(it):
			continue
		it.modulate.a = 0.0
		var tw := it.create_tween()
		tw.tween_interval(delay + step * float(i))
		tw.tween_property(it, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# fade + scorrimento orizzontale di una pagina
static func page_in(page: Control, direction: int = 1, duration: float = 0.26) -> void:
	if not enabled:
		page.modulate.a = 1.0
		page.position = Vector2.ZERO
		return
	page.modulate.a = 0.0
	page.position = Vector2(28.0 * float(direction), 0)
	var tw := page.create_tween()
	tw.set_parallel(true)
	tw.tween_property(page, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(page, "position", Vector2.ZERO, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# hover morbido: ingrandisce leggermente il controllo
static func hover_scale(c: Control, scale_to: float = 1.03, duration: float = 0.14) -> void:
	c.mouse_entered.connect(func(): _scale(c, scale_to, duration))
	c.mouse_exited.connect(func(): _scale(c, 1.0, duration))


static func _scale(c: Control, s: float, duration: float) -> void:
	if not is_instance_valid(c):
		return
	c.pivot_offset = c.size / 2.0
	if not enabled:
		c.scale = Vector2(s, s)
		return
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2(s, s), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# feedback alla pressione: il controllo si abbassa di poco
static func press_feedback(b: Button) -> void:
	b.button_down.connect(func(): _scale(b, 0.97, 0.08))
	b.button_up.connect(func(): _scale(b, 1.0, 0.14))


# illumina una superficie (pannello) al passaggio del mouse
static func hover_glow(host: Control, style_getter: Callable, normal: StyleBoxFlat, hover: StyleBoxFlat) -> void:
	host.mouse_entered.connect(func():
		if is_instance_valid(host):
			host.add_theme_stylebox_override("panel", hover))
	host.mouse_exited.connect(func():
		if is_instance_valid(host):
			host.add_theme_stylebox_override("panel", normal))


# flash luminoso su un controllo (es. dopo un salvataggio o un errore)
static func flash(c: Control, color: Color = P.ACC_LIGHT, duration: float = 0.45) -> void:
	if not is_instance_valid(c):
		return
	c.self_modulate = Color(color.r, color.g, color.b, 0.0)
	var tw := c.create_tween()
	tw.tween_property(c, "self_modulate", Color(1, 1, 1, 1), duration).from(Color(color.r, color.g, color.b, 0.55))


# fade semplice per popup e overlay
static func fade(c: CanvasItem, to: float, duration: float = 0.2) -> void:
	if not is_instance_valid(c):
		return
	if not enabled:
		c.modulate.a = to
		return
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", to, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# popup: fade del velo + comparsa del pannello con leggero ingrandimento
static func popup_in(veil: CanvasItem, panel: Control, duration: float = 0.22) -> void:
	if not enabled:
		veil.modulate.a = 1.0
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE
		return
	veil.modulate.a = 0.0
	panel.modulate.a = 0.0
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2(0.96, 0.96)
	var tw := veil.create_tween()
	tw.set_parallel(true)
	tw.tween_property(veil, "modulate:a", 1.0, duration)
	var tw2 := panel.create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(panel, "modulate:a", 1.0, duration)
	tw2.tween_property(panel, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# respiro luminoso continuo (bagliori del banner)
static func breathe(c: CanvasItem, min_a: float = 0.35, max_a: float = 0.7, duration: float = 3.2) -> void:
	if not is_instance_valid(c) or not enabled:
		return
	c.modulate.a = max_a
	var tw := c.create_tween().set_loops()
	tw.tween_property(c, "modulate:a", min_a, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(c, "modulate:a", max_a, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# scorrimento orizzontale continuo per le strisce luminose
static func drift(c: Control, dx: float = 18.0, duration: float = 6.0) -> void:
	if not is_instance_valid(c) or not enabled:
		return
	var start := c.position
	var tw := c.create_tween().set_loops()
	tw.tween_property(c, "position:x", start.x + dx, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(c, "position:x", start.x - dx, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# pulsazione del punto "in corso"
static func pulse(c: CanvasItem, duration: float = 0.9) -> void:
	if not is_instance_valid(c) or not enabled:
		return
	var tw := c.create_tween().set_loops()
	tw.tween_property(c, "modulate:a", 0.25, duration * 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "modulate:a", 1.0, duration * 0.5).set_trans(Tween.TRANS_SINE)
