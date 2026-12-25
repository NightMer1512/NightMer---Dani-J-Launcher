extends Control
# Stile condiviso delle pagine: titolo grande con bagliore, riquadri neon.
const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const FONT := "res://assets/fonts/roboto-latin-900-italic.woff"


static func big_title(text: String, size: int) -> Label:
	var l := B.label(text, size, Color.WHITE)
	l.add_theme_font_override("font", load(FONT))
	l.add_theme_constant_override("outline_size", 12)
	l.add_theme_color_override("font_outline_color", Color(P.ACC, 0.35))
	l.add_theme_color_override("font_shadow_color", Color(0.22, 0.04, 0.45, 1))
	l.add_theme_constant_override("shadow_offset_x", 4)
	l.add_theme_constant_override("shadow_offset_y", 4)
	l.add_theme_constant_override("line_spacing", -12)
	return l


static func header(eyebrow: String, title: String) -> HBoxContainer:
	var row := B.hbox(14)
	var bar := ColorRect.new()
	bar.color = P.ACC
	bar.custom_minimum_size = Vector2(6, 0)
	row.add_child(bar)
	var v := B.vbox(-6)
	v.add_child(B.eyebrow(eyebrow))
	v.add_child(big_title(title.to_upper(), 50))
	row.add_child(v)
	return row


static func neon(bg: Color = P.PANEL) -> StyleBoxFlat:
	var s := B.panel_style(bg, 16, Color(P.ACC_LIGHT, 0.75))
	s.shadow_color = Color(P.ACC, 0.30)
	s.shadow_size = 14
	return s


# foto del gioco sfumata sul lato destro di un riquadro
static func art(card: PanelContainer) -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	card.add_child(holder)
	var img := B.texture("res://assets/images/hero.jpg")
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.anchor_left = 0.45
	img.modulate = Color(0.75, 0.65, 1.0, 0.45)
	holder.add_child(img)
	var fade := B.gradient(Color(P.PANEL, 1), Color(P.PANEL, 0), Vector2(0, 0), Vector2(1, 0))
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.anchor_left = 0.45
	fade.anchor_right = 0.8
	holder.add_child(fade)
