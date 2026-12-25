extends Control
# Schermata iniziale: una cometa disegna l'orbita, il logo appare al centro, poi il nome.
# Si chiude con finish(messaggio), dopo MAX_SECONDS oppure con un clic o un tasto.
# Con le animazioni spente tutto è fermo e la durata è più breve.

signal finished()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")

const MIN_SECONDS := 2.6
const MIN_SECONDS_STATIC := 0.9
const MAX_SECONDS := 7.0
const TILT := -0.28          # inclinazione dell'orbita, come nel logo

var _animated := true
var _t := 0.0
var _done_at := -1.0         # momento in cui il controllo è finito
var _closing := false
var _back: Control
var _front: Control
var _logo: TextureRect
var _texts: VBoxContainer
var _status: Label
var _bar: ColorRect


func set_animated(on: bool) -> void:
	_animated = on


func _ready() -> void:
	name = "SplashScreen"
	z_index = 100            # sopra anche alla barra in alto e alla cornice della Home
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = P.BG
	_add_full(bg)
	var glow := B.glow(Color(0.50, 0.18, 0.98, 0.32), Vector2(0.5, 0.42), 0.55)
	_add_full(glow)
	_back = Control.new()
	_add_full(_back)
	_back.draw.connect(_draw_orbit.bind(_back, false))

	_logo = TextureRect.new()
	_logo.texture = load("res://assets/images/nightmer_mark.png")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	_front = Control.new()
	_add_full(_front)
	_front.draw.connect(_draw_orbit.bind(_front, true))

	_texts = VBoxContainer.new()
	_texts.add_theme_constant_override("separation", 8)
	_texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_texts)
	_line(B.label("Benvenuto nel launcher di", 16, P.TEXT_2))
	_line(B.fl(P.F_TITLE, "NightMer - Dani J", 34, P.TEXT, true))
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.08)
	track.custom_minimum_size = Vector2(260, 4)
	track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_texts.add_child(track)
	_bar = ColorRect.new()
	_bar.color = P.ACC_LIGHT
	track.add_child(_bar)
	_status = B.label("Controllo degli aggiornamenti...", 13, P.ACC_SOFT, true)
	_line(_status)
	_update()


func _add_full(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _line(l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texts.add_child(l)


func _logo_width() -> float:
	return clampf(minf(size.x * 0.28, size.y * 0.45), 220.0, 420.0)


func _center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.42)


# quanto è avanzata una fase che va da `from` a `to` secondi (0..1, morbida)
func _phase(from: float, to: float) -> float:
	if not _animated:
		return 1.0
	return smoothstep(from, to, _t)


func _update() -> void:
	var w := _logo_width()
	var appear := _phase(0.6, 1.3)
	_logo.size = Vector2(w, w * 0.75)
	_logo.pivot_offset = _logo.size / 2.0
	_logo.position = _center() - _logo.size / 2.0
	_logo.scale = Vector2.ONE * (0.82 + 0.18 * appear + 0.05 * sin(appear * PI))
	_logo.modulate.a = appear
	var rise := _phase(1.1, 1.7)
	_texts.size = Vector2(420, 0)
	_texts.position = Vector2(_center().x - 210.0, _center().y + w * 0.48 + 18.0 * (1.0 - rise))
	_texts.modulate.a = rise
	var fill := minf(_t / MIN_SECONDS, 0.9) if _done_at < 0.0 else lerpf(0.9, 1.0, clampf((_t - _done_at) * 4.0, 0.0, 1.0))
	_bar.size = Vector2(260.0 * fill, 4)
	_back.queue_redraw()
	_front.queue_redraw()


# l'orbita è divisa in due: la metà dietro passa sotto al logo, quella davanti sopra
func _draw_orbit(layer: Control, in_front: bool) -> void:
	var rx := _logo_width() * 0.78
	var drawn := _phase(0.0, 1.2) * TAU
	var head := PI + (drawn if _t < 1.2 else TAU + (_t - 1.2) * 1.4)
	if not _animated:
		head = PI * 2.3
	var steps := 120
	for i in steps:
		var a := PI + TAU * i / steps
		var b := PI + TAU * (i + 1) / steps
		if (sin(a + 0.01) > 0.0) != in_front or a - PI > drawn:
			continue
		var behind := fposmod(head - a, TAU)          # distanza dalla testa della cometa
		var trail := maxf(0.0, 1.0 - behind / 2.2)
		var col := Color(P.ACC_LIGHT, 0.22 + 0.78 * trail)
		layer.draw_line(_point(a, rx), _point(b, rx), col, 1.5 + 3.5 * trail, true)
	if (sin(head) > 0.0) == in_front:
		var p := _point(head, rx)
		layer.draw_circle(p, 13.0, Color(P.ACC_LIGHT, 0.22))
		layer.draw_circle(p, 4.5, Color.WHITE)


func _point(angle: float, rx: float) -> Vector2:
	return _center() + Vector2(cos(angle) * rx, sin(angle) * rx * 0.3).rotated(TILT)


func finish(message: String) -> void:
	if _closing or _done_at >= 0.0:
		return
	_done_at = _t
	if message != "":
		_status.text = message


func _process(delta: float) -> void:
	# il primo fotogramma dopo il caricamento è lungo: senza limite l'inizio si salterebbe
	_t += minf(delta, 0.05)
	_update()
	var min_t := MIN_SECONDS if _animated else MIN_SECONDS_STATIC
	if (_done_at >= 0.0 and _t >= min_t) or _t >= MAX_SECONDS:
		_close()


func _gui_input(event: InputEvent) -> void:
	if _t > 0.5 and event is InputEventMouseButton and event.pressed:
		_close()


func _unhandled_key_input(event: InputEvent) -> void:
	if _t > 0.5 and event is InputEventKey and event.pressed and not event.echo:
		_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.45 if _animated else 0.12)
	tw.tween_callback(func():
		finished.emit()
		queue_free())
