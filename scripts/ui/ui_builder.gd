extends RefCounted
# Costruttori grafici condivisi: pannelli, testi, pulsanti, icone vettoriali, sfumature.
#
# Tutti i nodi creati qui usano la palette di ui_palette.gd, quindi il risultato resta
# coerente fra sidebar, pagine, popup e finestra di installazione.

const P := preload("res://scripts/ui/ui_palette.gd")

static var _fonts := {}


# ---------------------------------------------------------------- font

static func font(path: String) -> Font:
	if _fonts.has(path):
		return _fonts[path]
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path)
	elif FileAccess.file_exists(path):
		var ff := FontFile.new()
		ff.load_dynamic_font(path)
		f = ff
	_fonts[path] = f
	return f


static func regular() -> Font:
	return font(P.FONT_REGULAR)


static func bold() -> Font:
	return font(P.FONT_BOLD)


static func display() -> Font:
	return font(P.FONT_DISPLAY)


# ---------------------------------------------------------------- stili

static func box(bg: Color, radius: int = P.RADIUS_SM, border: Color = Color(0, 0, 0, 0), border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border.a > 0.0:
		sb.set_border_width_all(border_w)
		sb.border_color = border
	return sb


static func panel_style(bg: Color = P.PANEL, radius: int = P.RADIUS, border: Color = P.LINE) -> StyleBoxFlat:
	var sb := box(bg, radius, border, 1)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 6)
	return sb


static func inset_style(bg: Color = P.INSET, radius: int = P.RADIUS_SM) -> StyleBoxFlat:
	var sb := box(bg, radius, Color(1, 1, 1, 0.05), 1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


# ---------------------------------------------------------------- testi

static func label(text: String, size: int, color: Color = P.TEXT, bold_text: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	var f := bold() if bold_text else regular()
	if f != null:
		l.add_theme_font_override("font", f)
	return l


# titolo di pagina in maiuscolo con font display
static func title(text: String, size: int = 34) -> Label:
	var l := label(text.to_upper(), size, P.TEXT, true)
	var f := display()
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_constant_override("outline_size", 0)
	return l


# etichetta piccola in maiuscolo con spaziatura (occhiello di sezione)
static func eyebrow(text: String) -> Label:
	var l := label(text.to_upper(), 11, P.MUTED, true)
	l.add_theme_constant_override("line_spacing", 2)
	return l


static func wrap(l: Label, width: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l


# ---------------------------------------------------------------- contenitori

static func margin(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	return m


static func vbox(sep: int = 0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 0) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func spacer(w: int = 0, h: int = 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	return c


static func hline(color: Color = P.LINE) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func vline(color: Color = P.LINE) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(1, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# ---------------------------------------------------------------- immagini e sfumature

static func texture(path: String, cover: bool = true) -> TextureRect:
	var t := TextureRect.new()
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null:
			tex = ImageTexture.create_from_image(img)
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func gradient(from_color: Color, to_color: Color, from_pos: Vector2, to_pos: Vector2) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([from_color, to_color])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 256
	gt.fill_from = from_pos
	gt.fill_to = to_pos
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func glow(color: Color, center: Vector2 = Vector2(0.5, 0.5), radius: float = 0.5) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([color, Color(color.r, color.g, color.b, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 256
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = center
	gt.fill_to = center + Vector2(radius, 0)
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# arrotonda gli angoli di un'immagine figlia (i fratelli con use_parent_material restano intatti)
static func round_clip(node: Control, radius: float) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float radius = 20.0;
uniform vec2 rect_size = vec2(960.0, 400.0);
varying vec2 pos;
void vertex() { pos = VERTEX; }
void fragment() {
	vec2 q = abs(pos - rect_size * 0.5) - (rect_size * 0.5 - vec2(radius));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	COLOR.a *= 1.0 - smoothstep(-1.0, 0.0, d);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("radius", radius)
	node.material = mat
	node.resized.connect(func(): mat.set_shader_parameter("rect_size", node.size))
	mat.set_shader_parameter("rect_size", node.size)


# riempie il contenitore con l'immagine (cover) scegliendo quale parte mostrare:
# fx/fy da 0 a 1 indicano il punto focale (0.5 = centro, 1.0 = bordo destro/basso)
static func focus_cover(holder: Control, tr: TextureRect, fx: float = 0.5, fy: float = 0.5) -> void:
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var fit := func() -> void:
		if tr.texture == null or holder.size.x < 1.0 or holder.size.y < 1.0:
			return
		var ts := tr.texture.get_size()
		var k := maxf(holder.size.x / ts.x, holder.size.y / ts.y)
		var sz := ts * k
		tr.size = sz
		tr.pivot_offset = sz * 0.5
		tr.position = Vector2(-(sz.x - holder.size.x) * fx, -(sz.y - holder.size.y) * fy)
	holder.resized.connect(fit)
	fit.call()


# cornice con angoli arrotondati che ritaglia davvero i figli (immagini, sfumature, bagliori)
static func rounded_frame(radius: float) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", box(Color(0.03, 0.02, 0.06, 1.0), int(radius)))
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# arrotonda un TextureRect su tutti e quattro gli angoli
static func round_tex(node: Control, radius: float) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float radius = 14.0;
uniform vec2 rect_size = vec2(190.0, 238.0);
varying vec2 pos;
void vertex() { pos = VERTEX; }
void fragment() {
	vec2 q = abs(pos - rect_size * 0.5) - (rect_size * 0.5 - vec2(radius));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	COLOR.a *= 1.0 - smoothstep(-1.0, 0.0, d);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("radius", radius)
	node.material = mat
	node.resized.connect(func(): mat.set_shader_parameter("rect_size", node.size))
	mat.set_shader_parameter("rect_size", node.size)


# ---------------------------------------------------------------- icone vettoriali

# Icone disegnate a linee in un quadrato `sz`: niente dipendenze da file PNG.
# Tipi: home, library, download, settings, play, pause, stop, refresh, check, close,
# minimize, maximize, arrow, chevron, folder, star, trash, calendar, spark, plus,
# search, external, gamepad, info, warning, lock, speed, disk.
static func icon(kind: String, sz: float, color: Color, width: float = 2.0) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(sz, sz)
	root.size = Vector2(sz, sz)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := sz
	var lines: Array = []
	match kind:
		"home":
			lines.append([Vector2(s * 0.12, s * 0.48), Vector2(s * 0.5, s * 0.14), Vector2(s * 0.88, s * 0.48)])
			lines.append([Vector2(s * 0.2, s * 0.44), Vector2(s * 0.2, s * 0.86), Vector2(s * 0.8, s * 0.86), Vector2(s * 0.8, s * 0.44)])
			lines.append([Vector2(s * 0.42, s * 0.86), Vector2(s * 0.42, s * 0.6), Vector2(s * 0.58, s * 0.6), Vector2(s * 0.58, s * 0.86)])
		"library":
			lines.append([Vector2(s * 0.14, s * 0.2), Vector2(s * 0.42, s * 0.2), Vector2(s * 0.42, s * 0.8), Vector2(s * 0.14, s * 0.8), Vector2(s * 0.14, s * 0.2)])
			lines.append([Vector2(s * 0.56, s * 0.2), Vector2(s * 0.84, s * 0.2), Vector2(s * 0.84, s * 0.8), Vector2(s * 0.56, s * 0.8), Vector2(s * 0.56, s * 0.2)])
		"download":
			lines.append([Vector2(s * 0.5, s * 0.12), Vector2(s * 0.5, s * 0.64)])
			lines.append([Vector2(s * 0.26, s * 0.42), Vector2(s * 0.5, s * 0.66), Vector2(s * 0.74, s * 0.42)])
			lines.append([Vector2(s * 0.16, s * 0.82), Vector2(s * 0.84, s * 0.82)])
		"settings":
			lines.append(_circle(Vector2(s * 0.5, s * 0.5), s * 0.16, 20))
			for i in 8:
				var a := TAU * float(i) / 8.0
				var d := Vector2(cos(a), sin(a))
				lines.append([Vector2(s * 0.5, s * 0.5) + d * s * 0.27, Vector2(s * 0.5, s * 0.5) + d * s * 0.4])
		"pause":
			lines.append([Vector2(s * 0.34, s * 0.2), Vector2(s * 0.34, s * 0.8)])
			lines.append([Vector2(s * 0.66, s * 0.2), Vector2(s * 0.66, s * 0.8)])
		"stop":
			lines.append([Vector2(s * 0.24, s * 0.24), Vector2(s * 0.76, s * 0.24), Vector2(s * 0.76, s * 0.76), Vector2(s * 0.24, s * 0.76), Vector2(s * 0.24, s * 0.24)])
		"check":
			lines.append([Vector2(s * 0.14, s * 0.55), Vector2(s * 0.4, s * 0.8), Vector2(s * 0.86, s * 0.22)])
		"close":
			lines.append([Vector2(s * 0.24, s * 0.24), Vector2(s * 0.76, s * 0.76)])
			lines.append([Vector2(s * 0.76, s * 0.24), Vector2(s * 0.24, s * 0.76)])
		"minimize":
			lines.append([Vector2(s * 0.22, s * 0.5), Vector2(s * 0.78, s * 0.5)])
		"maximize":
			lines.append([Vector2(s * 0.24, s * 0.24), Vector2(s * 0.76, s * 0.24), Vector2(s * 0.76, s * 0.76), Vector2(s * 0.24, s * 0.76), Vector2(s * 0.24, s * 0.24)])
		"arrow":
			lines.append([Vector2(s * 0.12, s * 0.5), Vector2(s * 0.88, s * 0.5)])
			lines.append([Vector2(s * 0.6, s * 0.22), Vector2(s * 0.88, s * 0.5), Vector2(s * 0.6, s * 0.78)])
		"chevron":
			lines.append([Vector2(s * 0.36, s * 0.2), Vector2(s * 0.66, s * 0.5), Vector2(s * 0.36, s * 0.8)])
		"chevron_down":
			lines.append([Vector2(s * 0.2, s * 0.36), Vector2(s * 0.5, s * 0.66), Vector2(s * 0.8, s * 0.36)])
		"folder":
			lines.append([Vector2(s * 0.12, s * 0.3), Vector2(s * 0.42, s * 0.3), Vector2(s * 0.5, s * 0.4), Vector2(s * 0.88, s * 0.4), Vector2(s * 0.88, s * 0.82), Vector2(s * 0.12, s * 0.82), Vector2(s * 0.12, s * 0.3)])
		"calendar":
			lines.append([Vector2(s * 0.14, s * 0.22), Vector2(s * 0.86, s * 0.22), Vector2(s * 0.86, s * 0.86), Vector2(s * 0.14, s * 0.86), Vector2(s * 0.14, s * 0.22)])
			lines.append([Vector2(s * 0.14, s * 0.42), Vector2(s * 0.86, s * 0.42)])
			lines.append([Vector2(s * 0.32, s * 0.1), Vector2(s * 0.32, s * 0.32)])
			lines.append([Vector2(s * 0.68, s * 0.1), Vector2(s * 0.68, s * 0.32)])
		"refresh":
			var arc: Array = []
			for i in range(0, 41):
				var ang := deg_to_rad(-40.0 + 290.0 * float(i) / 40.0)
				arc.append(Vector2(s * 0.5, s * 0.5) + Vector2(cos(ang), sin(ang)) * s * 0.36)
			lines.append(arc)
			var tip: Vector2 = arc[0]
			lines.append([tip + Vector2(-s * 0.02, -s * 0.26), tip, tip + Vector2(-s * 0.26, s * 0.02)])
		"spark":
			lines.append([Vector2(s * 0.5, s * 0.1), Vector2(s * 0.58, s * 0.42), Vector2(s * 0.9, s * 0.5), Vector2(s * 0.58, s * 0.58), Vector2(s * 0.5, s * 0.9), Vector2(s * 0.42, s * 0.58), Vector2(s * 0.1, s * 0.5), Vector2(s * 0.42, s * 0.42), Vector2(s * 0.5, s * 0.1)])
		"plus":
			lines.append([Vector2(s * 0.5, s * 0.2), Vector2(s * 0.5, s * 0.8)])
			lines.append([Vector2(s * 0.2, s * 0.5), Vector2(s * 0.8, s * 0.5)])
		"search":
			lines.append(_circle(Vector2(s * 0.44, s * 0.44), s * 0.26, 24))
			lines.append([Vector2(s * 0.63, s * 0.63), Vector2(s * 0.86, s * 0.86)])
		"external":
			lines.append([Vector2(s * 0.5, s * 0.2), Vector2(s * 0.84, s * 0.2), Vector2(s * 0.84, s * 0.54)])
			lines.append([Vector2(s * 0.84, s * 0.2), Vector2(s * 0.46, s * 0.58)])
			lines.append([Vector2(s * 0.66, s * 0.62), Vector2(s * 0.66, s * 0.84), Vector2(s * 0.16, s * 0.84), Vector2(s * 0.16, s * 0.34), Vector2(s * 0.38, s * 0.34)])
		"gamepad":
			lines.append([Vector2(s * 0.3, s * 0.32), Vector2(s * 0.7, s * 0.32), Vector2(s * 0.9, s * 0.62), Vector2(s * 0.78, s * 0.78), Vector2(s * 0.62, s * 0.6), Vector2(s * 0.38, s * 0.6), Vector2(s * 0.22, s * 0.78), Vector2(s * 0.1, s * 0.62), Vector2(s * 0.3, s * 0.32)])
			lines.append([Vector2(s * 0.34, s * 0.46), Vector2(s * 0.34, s * 0.58)])
			lines.append([Vector2(s * 0.28, s * 0.52), Vector2(s * 0.4, s * 0.52)])
			lines.append([Vector2(s * 0.66, s * 0.52), Vector2(s * 0.66, s * 0.53)])
			lines.append([Vector2(s * 0.74, s * 0.46), Vector2(s * 0.74, s * 0.47)])
		"info":
			lines.append(_circle(Vector2(s * 0.5, s * 0.5), s * 0.36, 28))
			lines.append([Vector2(s * 0.5, s * 0.44), Vector2(s * 0.5, s * 0.7)])
			lines.append([Vector2(s * 0.5, s * 0.3), Vector2(s * 0.5, s * 0.31)])
		"warning":
			lines.append([Vector2(s * 0.5, s * 0.14), Vector2(s * 0.9, s * 0.84), Vector2(s * 0.1, s * 0.84), Vector2(s * 0.5, s * 0.14)])
			lines.append([Vector2(s * 0.5, s * 0.42), Vector2(s * 0.5, s * 0.62)])
			lines.append([Vector2(s * 0.5, s * 0.72), Vector2(s * 0.5, s * 0.73)])
		"lock":
			lines.append([Vector2(s * 0.24, s * 0.46), Vector2(s * 0.76, s * 0.46), Vector2(s * 0.76, s * 0.84), Vector2(s * 0.24, s * 0.84), Vector2(s * 0.24, s * 0.46)])
			lines.append([Vector2(s * 0.34, s * 0.46), Vector2(s * 0.34, s * 0.3), Vector2(s * 0.5, s * 0.16), Vector2(s * 0.66, s * 0.3), Vector2(s * 0.66, s * 0.46)])
		"disk":
			lines.append(_circle(Vector2(s * 0.5, s * 0.5), s * 0.36, 28))
			lines.append(_circle(Vector2(s * 0.5, s * 0.5), s * 0.1, 16))
		"speed":
			lines.append([Vector2(s * 0.14, s * 0.72), Vector2(s * 0.2, s * 0.5), Vector2(s * 0.5, s * 0.22), Vector2(s * 0.8, s * 0.5), Vector2(s * 0.86, s * 0.72)])
			lines.append([Vector2(s * 0.5, s * 0.72), Vector2(s * 0.68, s * 0.46)])
	if kind == "play":
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array([Vector2(s * 0.22, s * 0.14), Vector2(s * 0.86, s * 0.5), Vector2(s * 0.22, s * 0.86)])
		poly.color = color
		root.add_child(poly)
	if kind == "star":
		var poly := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI * 0.5 + TAU * float(i) / 10.0
			var r := s * (0.44 if i % 2 == 0 else 0.19)
			pts.append(Vector2(s * 0.5, s * 0.5) + Vector2(cos(a), sin(a)) * r)
		poly.polygon = pts
		poly.color = color
		root.add_child(poly)
	if kind == "trash":
		lines.append([Vector2(s * 0.2, s * 0.28), Vector2(s * 0.8, s * 0.28)])
		lines.append([Vector2(s * 0.4, s * 0.28), Vector2(s * 0.42, s * 0.16), Vector2(s * 0.58, s * 0.16), Vector2(s * 0.6, s * 0.28)])
		lines.append([Vector2(s * 0.26, s * 0.28), Vector2(s * 0.32, s * 0.86), Vector2(s * 0.68, s * 0.86), Vector2(s * 0.74, s * 0.28)])
		lines.append([Vector2(s * 0.44, s * 0.44), Vector2(s * 0.45, s * 0.72)])
		lines.append([Vector2(s * 0.56, s * 0.44), Vector2(s * 0.55, s * 0.72)])
	for pts in lines:
		var ln := Line2D.new()
		ln.points = PackedVector2Array(pts)
		ln.width = width
		ln.default_color = color
		ln.antialiased = true
		ln.joint_mode = Line2D.LINE_JOINT_ROUND
		ln.begin_cap_mode = Line2D.LINE_CAP_ROUND
		ln.end_cap_mode = Line2D.LINE_CAP_ROUND
		root.add_child(ln)
	return root


static func _circle(center: Vector2, r: float, steps: int) -> Array:
	var pts: Array = []
	for i in steps + 1:
		var a := TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts


# icona centrata dentro un contenitore quadrato
static func icon_in(parent: Control, kind: String, sz: float, color: Color, width: float = 2.0) -> Control:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(sz, sz)
	var ic := icon(kind, sz, color, width)
	holder.add_child(ic)
	parent.add_child(holder)
	return ic


# ---------------------------------------------------------------- pulsanti

# Pulsante principale rosso: usato per GIOCA, Installa, Aggiorna, Continua.
static func style_primary(b: Button, font_size: int = 17, radius: int = 12) -> void:
	var normal := box(P.ACC, radius, Color(0.72, 0.52, 1.0, 0.45), 1)
	normal.shadow_color = Color(P.ACC, 0.38)
	normal.shadow_size = 18
	var hover := box(P.ACC_LIGHT, radius, Color(0.80, 0.66, 1.0, 0.75), 1)
	hover.shadow_color = Color(P.ACC_LIGHT, 0.55)
	hover.shadow_size = 26
	var pressed := box(P.ACC_DEEP, radius, Color(0.60, 0.42, 1.0, 0.55), 1)
	var dis := box(P.PANEL_3, radius, P.LINE, 1)
	for sb in [normal, hover, pressed, dis]:
		sb.content_margin_left = 26
		sb.content_margin_right = 26
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", font_size)
	var f := bold()
	if f != null:
		b.add_theme_font_override("font", f)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", P.MUTED_DIM)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE


# Pulsante secondario: superficie scura con bordo leggero.
static func style_secondary(b: Button, font_size: int = 14, radius: int = 10) -> void:
	var normal := box(P.PANEL_3, radius, P.LINE_STRONG, 1)
	var hover := box(P.HOVER, radius, Color(P.ACC_LIGHT, 0.55), 1)
	var pressed := box(P.ACC_DARK, radius, Color(P.ACC_LIGHT, 0.6), 1)
	var dis := box(P.PANEL, radius, Color(1, 1, 1, 0.04), 1)
	for sb in [normal, hover, pressed, dis]:
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", font_size)
	var f := bold()
	if f != null:
		b.add_theme_font_override("font", f)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", P.MUTED_DIM)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE


# Pulsante solo testo con sottolineatura luminosa in hover.
static func style_text(b: Button, font_size: int = 14) -> void:
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", font_size)
	var f := bold()
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_color_override("font_color", P.TEXT_2)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", P.ACC_SOFT)
	b.add_theme_color_override("font_disabled_color", P.MUTED_DIM)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())


static func round_button(kind: String, size: int, color: Color = P.TEXT_2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var r := int(size / 2.0)
	b.add_theme_stylebox_override("normal", box(Color(1, 1, 1, 0.04), r, P.LINE, 1))
	b.add_theme_stylebox_override("hover", box(Color(P.ACC_LIGHT, 0.18), r, Color(P.ACC_LIGHT, 0.6), 1))
	b.add_theme_stylebox_override("pressed", box(Color(P.ACC, 0.35), r, P.ACC_LIGHT, 1))
	b.add_theme_stylebox_override("disabled", box(Color(1, 1, 1, 0.02), r, P.LINE, 1))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	var ic := icon(kind, size * 0.46, color, 2.0)
	b.add_child(ic)
	ic.position = Vector2(size * 0.27, size * 0.27)
	return b


# pulsante della finestra (riduci / massimizza / chiudi): quadrato arrotondato, icona centrata
static func window_button(kind: String, danger: bool = false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(38, 30)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hover_bg := Color("e5484d") if danger else Color(P.ACC_LIGHT, 0.22)
	var press_bg := Color("b83a3e") if danger else Color(P.ACC, 0.38)
	b.add_theme_stylebox_override("normal", box(Color(1, 1, 1, 0.05), 9))
	b.add_theme_stylebox_override("hover", box(hover_bg, 9))
	b.add_theme_stylebox_override("pressed", box(press_bg, 9))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(holder)
	var ic := icon(kind, 14, P.TEXT_2, 1.8)
	holder.add_child(ic)
	var tint := func(c: Color) -> void:
		for ln in ic.get_children():
			if ln is Line2D:
				ln.default_color = c
	b.mouse_entered.connect(func(): tint.call(Color.WHITE))
	b.mouse_exited.connect(func(): tint.call(P.TEXT_2))
	return b


# ---------------------------------------------------------------- campi e selettori

static func style_line_edit(le: LineEdit, height: int = 42) -> void:
	le.custom_minimum_size = Vector2(0, height)
	le.add_theme_stylebox_override("normal", inset_style(P.INSET, 10))
	var focus := inset_style(Color(P.PANEL_2), 10)
	focus.border_color = Color(P.ACC_LIGHT, 0.75)
	focus.set_border_width_all(1)
	le.add_theme_stylebox_override("focus", focus)
	var f := regular()
	if f != null:
		le.add_theme_font_override("font", f)
	le.add_theme_font_size_override("font_size", 14)
	le.add_theme_color_override("font_color", P.TEXT)
	le.add_theme_color_override("font_placeholder_color", P.MUTED_DIM)
	le.add_theme_color_override("caret_color", P.ACC_LIGHT)
	le.add_theme_color_override("selection_color", Color(P.ACC, 0.45))


static func style_option(ob: OptionButton, width: int = 120) -> void:
	ob.custom_minimum_size = Vector2(width, 40)
	ob.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var normal := box(P.PANEL_3, 10, P.LINE_STRONG, 1)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	var hover := box(P.HOVER, 10, Color(P.ACC_LIGHT, 0.55), 1)
	hover.content_margin_left = 14
	hover.content_margin_right = 14
	ob.add_theme_stylebox_override("normal", normal)
	ob.add_theme_stylebox_override("hover", hover)
	ob.add_theme_stylebox_override("pressed", hover)
	ob.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var f := bold()
	if f != null:
		ob.add_theme_font_override("font", f)
	ob.add_theme_font_size_override("font_size", 13)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		ob.add_theme_color_override(k, P.TEXT)
	ob.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_check(ch: CheckButton) -> void:
	ch.focus_mode = Control.FOCUS_NONE
	ch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ch.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


# interruttore compatto disegnato (sostituisce il CheckButton nelle righe impostazioni)
static func switch(value: bool) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = value
	b.custom_minimum_size = Vector2(52, 28)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("on", value)
	_apply_switch_style(b, value)
	b.toggled.connect(func(on: bool):
		b.set_meta("on", on)
		_apply_switch_style(b, on, false)
		animate_switch(b, on))
	return b


static func _apply_switch_style(b: Button, on: bool, snap: bool = true) -> void:
	var knob := b.get_node_or_null("Knob") as Panel
	if knob == null:
		knob = Panel.new()
		knob.name = "Knob"
		knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ks := box(Color.WHITE, 10)
		ks.shadow_color = Color(0, 0, 0, 0.4)
		ks.shadow_size = 3
		knob.add_theme_stylebox_override("panel", ks)
		b.add_child(knob)
		knob.size = Vector2(20, 20)
		knob.position = Vector2(24, 4) if on else Vector2(4, 4)
	if snap:
		knob.position = Vector2(24, 4) if on else Vector2(4, 4)
	var bg_on := box(P.ACC, 14, Color(P.ACC_LIGHT, 0.6), 1)
	bg_on.shadow_color = Color(P.ACC, 0.4)
	bg_on.shadow_size = 10
	var bg_off := box(Color(1, 1, 1, 0.16), 14, P.LINE_STRONG, 1)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, bg_on if on else bg_off)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func animate_switch(b: Button, on: bool) -> void:
	var knob := b.get_node_or_null("Knob") as Control
	if knob == null:
		return
	var target := 24.0 if on else 4.0
	if b.has_meta("sw_tween"):
		var old = b.get_meta("sw_tween")
		if old is Tween and old.is_valid():
			old.kill()
	var tw := b.create_tween()
	b.set_meta("sw_tween", tw)
	tw.tween_property(knob, "position:x", target, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func(): if is_instance_valid(knob): knob.position.x = target)


# ---------------------------------------------------------------- piccoli componenti

static func pill(text: String, fg: Color, bg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sb := box(bg, 99, Color(fg.r, fg.g, fg.b, 0.35), 1)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var l := label(text.to_upper(), 10, fg, true)
	p.add_child(l)
	return p


static func dot(color: Color, size: int = 8) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", box(color, int(size / 2.0)))
	return p


# icona di una stella (preferiti): piena se attiva, contorno se no
static func star_icon(sz: float, color: Color, filled: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pts: Array[Vector2] = []
	for i in 10:
		var r := sz * 0.5 if i % 2 == 0 else sz * 0.21
		var a := -PI * 0.5 + float(i) * PI / 5.0
		pts.append(Vector2(sz * 0.5 + cos(a) * r, sz * 0.5 + sin(a) * r))
	pts.append(pts[0])
	var line := Line2D.new()
	line.width = 1.7
	line.default_color = color
	line.antialiased = true
	line.points = PackedVector2Array(pts)
	c.add_child(line)
	if filled:
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array(pts)
		poly.color = color
		c.add_child(poly)
		c.move_child(poly, 0)
	return c


# barra di avanzamento sottile con riempimento arrotondato
static func progress_bar(height: int = 8, fill: Color = P.ACC, bg: Color = Color(1, 1, 1, 0.06)) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, height)
	var bg_sb := box(bg, int(height / 2.0))
	var fill_sb := box(fill, int(height / 2.0))
	fill_sb.shadow_color = Color(fill, 0.45)
	fill_sb.shadow_size = 8
	pb.add_theme_stylebox_override("background", bg_sb)
	pb.add_theme_stylebox_override("fill", fill_sb)
	return pb


# thumbnail della copertina con angoli arrotondati
static func cover_thumb(w: int, h: int, radius: int, path: String = "res://assets/images/poster.jpg") -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(w, h)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", box(P.PANEL_3, radius))
	var t := texture(path)
	p.add_child(t)
	round_tex(t, float(radius))
	return p
