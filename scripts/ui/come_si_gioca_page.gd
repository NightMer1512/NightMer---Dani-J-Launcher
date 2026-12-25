extends Control
# Pagina Come si gioca — grafica allineata al mockup HTML.
signal home_pressed()
signal library_pressed()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

const DESIGN := Vector2(1170, 1100)

var _canvas: Control
var _scroll: ScrollContainer
var _climber: Control
var _climber_t := 0.0


func _ready() -> void:
	name = "ComeSiGiocaPage"
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_canvas)
	_canvas.custom_minimum_size = DESIGN
	_build()
	resized.connect(_fit)
	_fit()
	set_process(true)


func _fit() -> void:
	if size.x <= 0.0:
		return
	var usable := maxf(900.0, size.x - 16.0)
	var k := minf(1.0, usable / DESIGN.x)
	_canvas.scale = Vector2(k, k)
	_canvas.custom_minimum_size = Vector2(DESIGN.x, DESIGN.y)
	_canvas.size = DESIGN


func _process(delta: float) -> void:
	if not visible or _climber == null:
		return
	_climber_t += delta
	var path := [
		Vector2(78, 880), Vector2(153, 770), Vector2(228, 820),
		Vector2(163, 700), Vector2(98, 760), Vector2(168, 640),
		Vector2(238, 700), Vector2(178, 560), Vector2(118, 610),
		Vector2(188, 490), Vector2(248, 540), Vector2(183, 400),
		Vector2(118, 450), Vector2(180, 310), Vector2(243, 360),
		Vector2(218, 240), Vector2(193, 255)
	]
	var n := path.size()
	var cycle := 11.0
	var u := fmod(_climber_t, cycle) / cycle
	var idx_f := u * float(n - 1)
	var i0 := int(idx_f)
	var i1 := mini(i0 + 1, n - 1)
	var t := idx_f - float(i0)
	t = t * t * (3.0 - 2.0 * t)
	_climber.position = path[i0].lerp(path[i1], t) - Vector2(12, 38)


func _place(node: Control, x: float, y: float, w: float, h: float) -> void:
	_canvas.add_child(node)
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)


func _panel(radius: int = 18) -> PanelContainer:
	var c := PanelContainer.new()
	var s := B.box(Color("130c24"), radius, Color("502882"), 1)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 12
	c.add_theme_stylebox_override("panel", s)
	return c


func _build() -> void:
	var home_btn := Button.new()
	B.style_secondary(home_btn, 16, 16)
	home_btn.custom_minimum_size = Vector2(150, 52)
	home_btn.pressed.connect(func(): home_pressed.emit())
	M.press_feedback(home_btn)
	_place(home_btn, 0, 8, 150, 52)
	var hrow := HBoxContainer.new()
	hrow.alignment = BoxContainer.ALIGNMENT_CENTER
	hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_btn.add_child(hrow)
	hrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hrow.add_theme_constant_override("separation", 8)
	var back_ic := B.icon("arrow", 18, Color.WHITE, 2.2)
	back_ic.rotation = PI
	back_ic.pivot_offset = Vector2(9, 9)
	hrow.add_child(back_ic)
	var hl := B.fl(P.F_BTN, "Home", 16, Color.WHITE, true)
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hrow.add_child(hl)
	home_btn.text = ""

	var title := B.fl(P.FONT_DISPLAY, "Come si gioca", 36, P.TEXT, true)
	_place(title, 0, 78, 700, 48)

	var subtitle := B.label(
		"Jump in the Night è un parkour 3D in terza persona: parti dal basso e arrampicati fino in vetta.",
		15, P.TEXT_2)
	_place(subtitle, 0, 128, 760, 28)

	var section1 := B.fl(P.F_TITLE, "Come funziona", 22, P.TEXT, true)
	_place(section1, 0, 180, 400, 32)

	var steps := [
		{"n": "1", "icon": "download", "title": "Installa", "lines": ["Scarica il gioco", "dal launcher."]},
		{"n": "2", "icon": "play", "title": "Avvia", "lines": ["Premi Gioca e", "parti dal basso."]},
		{"n": "3", "icon": "update", "title": "Scala", "lines": ["Salta da una", "piattaforma all’altra."]},
		{"n": "4", "icon": "star", "title": "Vinci", "lines": ["Raggiungi la", "vetta della mappa."]},
	]
	var card_w := 178.0
	var gap := 16.0
	for i in steps.size():
		var x := float(i) * (card_w + gap)
		var card := _panel(18)
		_place(card, x, 220, card_w, 190)
		var inner := Control.new()
		card.add_child(inner)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var halo := Panel.new()
		var hs := B.box(Color(P.ACC, 0.28), 28)
		halo.add_theme_stylebox_override("panel", hs)
		inner.add_child(halo)
		halo.position = Vector2(20, 22)
		halo.size = Vector2(56, 56)
		var ic := B.icon(steps[i]["icon"], 26, Color.WHITE, 2.2)
		inner.add_child(ic)
		ic.position = Vector2(35, 37)
		var num := B.fl(P.F_TITLE, steps[i]["n"], 20, Color("6f4a9e"), true)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		inner.add_child(num)
		num.position = Vector2(110, 28)
		num.size = Vector2(50, 28)
		var t := B.fl(P.F_TITLE, steps[i]["title"], 18, P.TEXT, true)
		inner.add_child(t)
		t.position = Vector2(18, 100)
		t.size = Vector2(150, 26)
		var y0 := 130.0
		for line in steps[i]["lines"]:
			var l := B.label(line, 13, P.TEXT_2)
			inner.add_child(l)
			l.position = Vector2(18, y0)
			l.size = Vector2(150, 20)
			y0 += 20.0

	var section2 := B.fl(P.F_TITLE, "I comandi", 22, P.TEXT, true)
	_place(section2, 0, 440, 400, 32)

	var keys_panel := _panel(18)
	_place(keys_panel, 0, 480, 760, 230)
	var keys := Control.new()
	keys_panel.add_child(keys)
	keys.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_key(keys, "W", 92, 28, 58, 50)
	_key(keys, "A", 28, 88, 58, 50)
	_key(keys, "S", 92, 88, 58, 50)
	_key(keys, "D", 156, 88, 58, 50)
	var mov := B.fl(P.F_TITLE, "Muoviti", 15, P.TEXT, true)
	mov.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.add_child(mov)
	mov.position = Vector2(28, 160)
	mov.size = Vector2(186, 24)

	_key(keys, "SPAZIO", 260, 88, 220, 50)
	var jump := B.fl(P.F_TITLE, "Salta", 15, P.TEXT, true)
	jump.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.add_child(jump)
	jump.position = Vector2(260, 160)
	jump.size = Vector2(220, 24)

	var mouse := Panel.new()
	var ms := B.box(Color("241542"), 33, Color("b98aff"), 2)
	mouse.add_theme_stylebox_override("panel", ms)
	keys.add_child(mouse)
	mouse.position = Vector2(530, 40)
	mouse.size = Vector2(66, 100)
	var mid := ColorRect.new()
	mid.color = Color("b98aff")
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keys.add_child(mid)
	mid.position = Vector2(530, 88)
	mid.size = Vector2(66, 2)
	var midv := ColorRect.new()
	midv.color = Color("b98aff")
	midv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keys.add_child(midv)
	midv.position = Vector2(562, 40)
	midv.size = Vector2(2, 48)
	var pupil := Panel.new()
	var ps := B.box(P.ACC, 5)
	pupil.add_theme_stylebox_override("panel", ps)
	keys.add_child(pupil)
	pupil.position = Vector2(558, 52)
	pupil.size = Vector2(10, 20)
	var look := B.fl(P.F_TITLE, "Guarda intorno", 15, P.TEXT, true)
	look.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.add_child(look)
	look.position = Vector2(500, 160)
	look.size = Vector2(126, 24)

	_key(keys, "Esc", 650, 88, 70, 50)
	var pause := B.fl(P.F_TITLE, "Pausa", 15, P.TEXT, true)
	pause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.add_child(pause)
	pause.position = Vector2(640, 160)
	pause.size = Vector2(90, 24)

	var section3 := B.fl(P.F_TITLE, "Consigli per arrivare in cima", 22, P.TEXT, true)
	_place(section3, 0, 740, 500, 32)

	var tips := [
		{"icon": "eye", "title": "Guarda prima di saltare", "body": "Gira la visuale e scegli dove atterrare."},
		{"icon": "runner", "title": "Prendi la rincorsa", "body": "Per i salti lunghi parti da più indietro."},
		{"icon": "heart", "title": "Mantieni la calma", "body": "I salti diventano sempre più difficili."},
		{"icon": "refresh", "title": "Niente checkpoint", "body": "Se cadi, ricominci da capo."},
	]
	var tip_w := 372.0
	var tip_h := 92.0
	for i in tips.size():
		var col := i % 2
		var row := i / 2
		var tx := float(col) * (tip_w + 16.0)
		var ty := 780.0 + float(row) * (tip_h + 16.0)
		var tip := _panel(18)
		_place(tip, tx, ty, tip_w, tip_h)
		var tin := Control.new()
		tip.add_child(tin)
		tin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var tic := B.icon(tips[i]["icon"], 22, P.ACC_SOFT, 2.0)
		tin.add_child(tic)
		tic.position = Vector2(22, 28)
		var tt := B.fl(P.F_TITLE, tips[i]["title"], 15, P.TEXT, true)
		tin.add_child(tt)
		tt.position = Vector2(62, 24)
		tt.size = Vector2(290, 24)
		var tb := B.label(tips[i]["body"], 13, P.MUTED)
		tin.add_child(tb)
		tb.position = Vector2(62, 52)
		tb.size = Vector2(290, 24)

	var lib_btn := Button.new()
	B.style_primary(lib_btn, 17, 16)
	lib_btn.custom_minimum_size = Vector2(290, 56)
	lib_btn.pressed.connect(func(): library_pressed.emit())
	M.press_feedback(lib_btn)
	_place(lib_btn, 0, 1000, 290, 56)
	var lrow := HBoxContainer.new()
	lrow.alignment = BoxContainer.ALIGNMENT_CENTER
	lrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lrow.add_theme_constant_override("separation", 10)
	lib_btn.add_child(lrow)
	lrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lrow.add_child(B.icon("play", 18, Color.WHITE, 2.2))
	var ll := B.fl(P.F_BTN, "Vai alla Libreria", 17, Color.WHITE, true)
	ll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lrow.add_child(ll)
	lib_btn.text = ""

	var back_btn := Button.new()
	B.style_secondary(back_btn, 16, 16)
	back_btn.custom_minimum_size = Vector2(250, 56)
	back_btn.pressed.connect(func(): home_pressed.emit())
	M.press_feedback(back_btn)
	_place(back_btn, 310, 1000, 250, 56)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brow.add_theme_constant_override("separation", 10)
	back_btn.add_child(brow)
	brow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bic := B.icon("arrow", 18, Color.WHITE, 2.2)
	bic.rotation = PI
	bic.pivot_offset = Vector2(9, 9)
	brow.add_child(bic)
	var bl := B.fl(P.F_BTN, "Torna alla Home", 16, Color.WHITE, true)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brow.add_child(bl)
	back_btn.text = ""

	var side := _panel(18)
	_place(side, 800, 78, 326, 978)
	var side_in := Control.new()
	side.add_child(side_in)
	side_in.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var st := B.fl(P.F_TITLE, "La scalata", 20, P.TEXT, true)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side_in.add_child(st)
	st.position = Vector2(0, 24)
	st.size = Vector2(326, 28)

	var flag_ic := B.icon("star", 22, Color("ffd66b"), 2.0)
	side_in.add_child(flag_ic)
	flag_ic.position = Vector2(152, 58)

	var platforms := [
		Vector2(33, 900), Vector2(183, 790), Vector2(53, 680),
		Vector2(193, 570), Vector2(73, 460), Vector2(173, 350),
		Vector2(43, 240), Vector2(168, 135), Vector2(118, 45)
	]
	for p in platforms:
		var plat := Panel.new()
		var psb := B.box(P.ACC, 6)
		plat.add_theme_stylebox_override("panel", psb)
		side_in.add_child(plat)
		plat.position = p
		plat.size = Vector2(90, 14)
		var shadow := Panel.new()
		var ssb := B.box(Color("3d2163"), 3)
		shadow.add_theme_stylebox_override("panel", ssb)
		side_in.add_child(shadow)
		shadow.position = p + Vector2(0, 14)
		shadow.size = Vector2(90, 6)

	_climber = Control.new()
	_climber.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side_in.add_child(_climber)
	_climber.size = Vector2(24, 40)
	var head := Panel.new()
	var hsb := B.box(Color.WHITE, 9)
	head.add_theme_stylebox_override("panel", hsb)
	_climber.add_child(head)
	head.position = Vector2(3, 0)
	head.size = Vector2(18, 18)
	var body := ColorRect.new()
	body.color = Color.WHITE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_climber.add_child(body)
	body.position = Vector2(11, 18)
	body.size = Vector2(2, 14)
	for dx in [-8, 8]:
		var leg := ColorRect.new()
		leg.color = Color.WHITE
		leg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_climber.add_child(leg)
		leg.position = Vector2(11 + dx * 0.3, 30)
		leg.size = Vector2(2, 12)
		leg.rotation = deg_to_rad(dx * 12)
	_climber.position = Vector2(78, 880)


func _key(parent: Control, text: String, x: float, y: float, w: float, h: float) -> void:
	var shadow := Panel.new()
	var ss := B.box(Color("3d2163"), 11)
	shadow.add_theme_stylebox_override("panel", ss)
	parent.add_child(shadow)
	shadow.position = Vector2(x, y + 5)
	shadow.size = Vector2(w, h)
	var key := Panel.new()
	var ks := B.box(Color("241542"), 11, Color("b98aff"), 2)
	key.add_theme_stylebox_override("panel", ks)
	parent.add_child(key)
	key.position = Vector2(x, y)
	key.size = Vector2(w, h)
	var lab := B.fl(P.F_BTN, text, 16, Color.WHITE, true)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(lab)
	lab.position = Vector2(x, y)
	lab.size = Vector2(w, h)
