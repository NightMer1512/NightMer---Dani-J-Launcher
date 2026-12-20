extends Control
# Schermata iniziale animata: il logo si accende come un'insegna al neon mentre il launcher
# controlla gli aggiornamenti, poi sfuma e lascia il posto all'interfaccia.
#
# Come si chiude:
#   - finish(messaggio): il controllo è finito. Il messaggio compare sotto il logo e la schermata
#     si chiude appena è passato il tempo minimo (così l'effetto si vede anche con una rete veloce)
#   - dopo MAX_SECONDS si chiude da sola anche se il controllo non è ancora terminato
#   - un clic o un tasto la chiude subito (dopo un attimo)
#
# Se le animazioni sono spente (Impostazioni) il logo resta acceso e fermo e il tempo è più breve.
# La si può spegnere del tutto da Impostazioni → Grafica e animazioni.

signal finished()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")

const MIN_SECONDS := 3.0      # abbastanza perché la scritta di benvenuto si componga per intero
const MIN_SECONDS_STATIC := 0.9
const MAX_SECONDS := 7.0
const LOGO_PAD := 90          # margine trasparente attorno al logo: lo spazio dove vive l'alone

# Scritta di benvenuto: le lettere si accendono una a una come tubi al neon, poi un'onda di luce le attraversa.
const WELCOME_LINE := "Benvenuto nel launcher di"
const WELCOME_NAME := "NightMer - Dani J"
const LETTER_DELAY := 0.045   # secondi tra una lettera e la successiva
const WELCOME_START := 0.9    # la scritta parte dopo l'accensione del logo

# Bagliore neon: alone viola attorno alle parti opache del logo, che si accende con `intensity`.
const NEON_SHADER := """
shader_type canvas_item;
uniform vec4 glow_color : source_color = vec4(0.66, 0.34, 0.97, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform float radius = 30.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * radius;
	float acc = 0.0;
	float wsum = 0.0;
	for (int r = 1; r <= 4; r++) {
		float fr = float(r) / 4.0;
		float w = 1.0 - fr * 0.7;
		for (int i = 0; i < 8; i++) {
			float a = (float(i) + float(r) * 0.5) * 0.785398;
			acc += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * px * fr).a * w;
			wsum += w;
		}
	}
	float halo = pow(acc / wsum, 0.8);
	float ha = clamp(halo * intensity * 1.5, 0.0, 1.0);
	float alpha = base.a + (1.0 - base.a) * ha;
	vec3 prem = base.rgb * base.a * (0.5 + 0.7 * intensity) + glow_color.rgb * ha * (1.0 - base.a);
	COLOR = vec4(prem / max(alpha, 0.0001), alpha * fade);
}
"""

var _animated := true
var _elapsed := 0.0
var _finish_requested := false
var _finishing := false
var _logo: TextureRect
var _mat: ShaderMaterial
var _glow: Control
var _status: Label
var _sweep: ColorRect
var _tex_aspect := 1.5
var _breath: Tween
var _dots_timer := 0.0
var _dots := 0
var _letters: Array[Label] = []      # tutte le lettere della scritta, nell'ordine in cui si accendono
var _letter_base: Array[Color] = []
var _wave: Tween


func _ready() -> void:
	name = "SplashScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	resized.connect(_layout)
	_layout()
	if _animated:
		_play_intro()
		_play_welcome()
	else:
		_set_intensity(1.0)


func set_animated(on: bool) -> void:
	_animated = on


func _build() -> void:
	var veil := ColorRect.new()
	veil.color = P.BG
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# alone di sfondo che pulsa insieme al neon
	_glow = B.glow(Color(0.50, 0.18, 0.98, 0.42), Vector2(0.5, 0.5), 0.5)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow)
	_glow.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_glow.offset_left = -520
	_glow.offset_right = 520
	_glow.offset_top = -380
	_glow.offset_bottom = 380

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(col)

	var shader := Shader.new()
	shader.code = NEON_SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_logo = TextureRect.new()
	_logo.texture = _padded_logo()
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.material = _mat
	col.add_child(_logo)

	col.add_child(_build_welcome())

	_status = B.fl(P.F_TITLE, "Controllo degli aggiornamenti", 14, P.ACC_SOFT, true)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_status)

	# barretta che scorre (indica "sto controllando")
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.07)
	track.custom_minimum_size = Vector2(220, 3)
	track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	track.clip_contents = true
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(track)
	_sweep = ColorRect.new()
	_sweep.color = P.ACC_LIGHT
	_sweep.size = Vector2(80, 3)
	_sweep.position = Vector2(-80, 0)
	_sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_sweep)
	if _animated:
		var tw := create_tween().set_loops()
		tw.tween_property(_sweep, "position:x", 220.0, 1.0).from(-80.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_sweep.position.x = 70.0


# due righe: "Benvenuto nel launcher di" (piccola) e "NightMer - Dani J" (grande, viola luminoso)
func _build_welcome() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_letter_row(WELCOME_LINE, 17, P.TEXT_2, false))
	box.add_child(_letter_row(WELCOME_NAME, 30, P.ACC_LIGHT, true))
	return box


func _letter_row(text: String, font_size: int, color: Color, bold_text: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in text.length():
		var ch := text[i]
		if ch == " ":
			row.add_child(B.spacer(int(font_size * 0.38), 0))
			continue
		var l := B.fl(P.F_TITLE, ch, font_size, color, bold_text)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if bold_text:
			l.add_theme_color_override("font_outline_color", Color(P.ACC, 0.55))
			l.add_theme_constant_override("outline_size", 3)
		row.add_child(l)
		_letters.append(l)
		_letter_base.append(Color.WHITE)
		l.modulate = Color(1, 1, 1, 0 if _animated else 1)
		l.resized.connect(func(): l.pivot_offset = l.size * Vector2(0.5, 0.8))
	return row


# ogni lettera: compare con un lampo e un piccolo "salto" di scala, poi si assesta
func _play_welcome() -> void:
	var tw := create_tween()
	tw.tween_interval(WELCOME_START)
	tw.set_parallel(true)
	for i in _letters.size():
		var l := _letters[i]
		var d := i * LETTER_DELAY
		l.scale = Vector2(0.55, 0.55)
		tw.tween_property(l, "modulate", Color(1.9, 1.6, 2.2, 1.0), 0.16).set_delay(d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "scale", Vector2(1.18, 1.18), 0.16).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "modulate", Color.WHITE, 0.30).set_delay(d + 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(l, "scale", Vector2.ONE, 0.30).set_delay(d + 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(_start_wave)


# dopo la comparsa: un'onda di luce attraversa la scritta, ogni pochi secondi
func _start_wave() -> void:
	if _finishing or _letters.is_empty():
		return
	_wave = create_tween().set_loops()
	_wave.tween_interval(1.4)
	for i in _letters.size():
		var l := _letters[i]
		var d := i * 0.05
		_wave.parallel().tween_property(l, "modulate", Color(1.7, 1.4, 2.0, 1.0), 0.18).set_delay(d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_wave.parallel().tween_property(l, "modulate", Color.WHITE, 0.32).set_delay(d + 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# il logo con un bordo trasparente attorno: l'alone ha spazio per disegnarsi senza essere tagliato
func _padded_logo() -> Texture2D:
	var tex := load("res://assets/images/nightmer_mark.png") as Texture2D
	var src := tex.get_image()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var img := Image.create(src.get_width() + LOGO_PAD * 2, src.get_height() + LOGO_PAD * 2, false, Image.FORMAT_RGBA8)
	img.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(LOGO_PAD, LOGO_PAD))
	img.generate_mipmaps()
	_tex_aspect = float(img.get_width()) / float(img.get_height())
	return ImageTexture.create_from_image(img)


func _layout() -> void:
	if _logo == null:
		return
	# il logo non supera il 42% della larghezza né il 44% dell'altezza della finestra (sotto c'è la scritta di benvenuto)
	var w := minf(size.x * 0.42, size.y * 0.44 * _tex_aspect)
	w = clampf(w, 220.0, 560.0)
	_logo.custom_minimum_size = Vector2(w, w / _tex_aspect)


# ================================================================ EFFETTO NEON

func _set_intensity(v: float) -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("intensity", v)
	# il tubo spento resta appena visibile, poi si accende
	_mat.set_shader_parameter("fade", 0.14 + 0.86 * clampf(v * 3.0, 0.0, 1.0))
	if _glow != null:
		_glow.modulate.a = clampf(v * 0.85, 0.0, 1.0)


# accensione a scatti, come un neon che si scalda, poi respiro lento
func _play_intro() -> void:
	_set_intensity(0.0)
	var keys := [[0.9, 0.06], [0.1, 0.08], [1.0, 0.05], [0.2, 0.07], [1.0, 0.05], [0.45, 0.10], [1.1, 0.22]]
	var tw := create_tween()
	var prev := 0.0
	for k in keys:
		tw.tween_method(_set_intensity, prev, float(k[0]), float(k[1]))
		prev = float(k[0])
	tw.tween_callback(_start_breathing)


func _start_breathing() -> void:
	if _finishing:
		return
	_breath = create_tween().set_loops()
	_breath.tween_method(_set_intensity, 1.1, 0.88, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breath.tween_method(_set_intensity, 0.88, 1.1, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ================================================================ CHIUSURA

# Il controllo è terminato: mostra il risultato e chiudi appena il tempo minimo è passato.
func finish(message: String) -> void:
	if _finishing or _finish_requested:
		return
	_finish_requested = true
	if message != "":
		_status.text = message
	_dots = -1


func _process(delta: float) -> void:
	if _finishing:
		return
	_elapsed += delta
	if _dots >= 0:
		_dots_timer += delta
		if _dots_timer >= 0.4:
			_dots_timer = 0.0
			_dots = (_dots + 1) % 4
			_status.text = "Controllo degli aggiornamenti" + ".".repeat(_dots)
	var min_t := MIN_SECONDS if _animated else MIN_SECONDS_STATIC
	if (_finish_requested and _elapsed >= min_t) or _elapsed >= MAX_SECONDS:
		_fade_out()


func _gui_input(event: InputEvent) -> void:
	if _elapsed > 0.5 and event is InputEventMouseButton and event.pressed:
		_fade_out()


func _unhandled_key_input(event: InputEvent) -> void:
	if _elapsed > 0.5 and event is InputEventKey and event.pressed and not event.echo:
		_fade_out()


func _fade_out() -> void:
	if _finishing:
		return
	_finishing = true
	if _breath != null:
		_breath.kill()
	if _wave != null:
		_wave.kill()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_intensity(1.15)
	var dur := 0.4 if _animated else 0.12
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if _animated:
		_logo.pivot_offset = _logo.size / 2.0
		tw.tween_property(_logo, "scale", Vector2(1.06, 1.06), dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func():
		finished.emit()
		queue_free())
