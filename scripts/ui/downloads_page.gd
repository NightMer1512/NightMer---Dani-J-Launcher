extends Control
# Pagina Download: scheda dell'operazione in corso (barra, percentuale, velocità,
# dimensione, stato, pausa/riprendi/annulla), grafici di velocità e attività recenti.
#
# Segnali:
#   pause_pressed()
#   cancel_pressed()
#   check_pressed()

signal pause_pressed()
signal cancel_pressed()
signal check_pressed()

const P := preload("res://scripts/ui/ui_palette.gd")
const FX := preload("res://scripts/ui/page_fx.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")
const SpeedGraph := preload("res://scripts/ui/speed_graph.gd")

var dl_graph: Control
var rd_graph: Control
var wr_graph: Control

var _active_card: Control
var _empty_card: Control
var _bar: ProgressBar
var _pct: Label
var _status: Label
var _size: Label
var _speed: Label
var _read: Label
var _write: Label
var _pause: Button
var _pause_label: Label
var _cancel: Button
var _stage_pill: PanelContainer
var _stage_label: Label
var _recent_status: Label
var _recent_version: Label
var _reveal_items: Array[Control] = []
var _stripes: Array[ColorRect] = []


func _ready() -> void:
	name = "DownloadsPage"
	_build()
	play_intro()


func _build() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var margin := B.margin(P.PAD, 22, P.PAD, 24)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var col := B.vbox(16)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(col)

	# ---- intestazione
	var head := B.hbox(12)
	col.add_child(head)
	var titles := FX.header("Aggiornamenti e installazione", "Download")
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	var check := Button.new()
	check.text = "Controlla aggiornamenti"
	B.style_secondary(check, 13, 10)
	B.button_icon(check, "refresh")
	check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	check.pressed.connect(func(): check_pressed.emit())
	head.add_child(check)
	_reveal_items.append(head)

	# ---- stato vuoto
	_empty_card = PanelContainer.new()
	_empty_card.add_theme_stylebox_override("panel", FX.neon())
	col.add_child(_empty_card)
	FX.art(_empty_card)
	var em := B.margin(24, 30, 24, 30)
	_empty_card.add_child(em)
	var ev := B.vbox(10)
	em.add_child(ev)
	var empty_icon := PanelContainer.new()
	empty_icon.add_theme_stylebox_override("panel", B.box(Color(1, 1, 1, 0.04), 18))
	empty_icon.custom_minimum_size = Vector2(56, 56)
	empty_icon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var eic := CenterContainer.new()
	empty_icon.add_child(eic)
	eic.add_child(B.icon("download", 26, P.MUTED, 2.0))
	ev.add_child(empty_icon)
	ev.add_child(B.label("Nessun download in corso", 18, P.TEXT, true))
	ev.add_child(B.wrap(B.label("Quando installi o aggiorni Jump in the Night, l'avanzamento, la velocità e i grafici compaiono qui.", 13, P.MUTED), 560))

	# ---- scheda download attivo
	_active_card = PanelContainer.new()
	var as_ := FX.neon()
	_active_card.add_theme_stylebox_override("panel", as_)
	col.add_child(_active_card)
	FX.art(_active_card)
	var am := B.margin(22, 20, 22, 20)
	_active_card.add_child(am)
	var av := B.vbox(16)
	am.add_child(av)

	var top := B.hbox(16)
	av.add_child(top)
	top.add_child(B.cover_thumb(58, 74, 8))
	var mid := B.vbox(6)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(mid)
	var title_row := B.hbox(10)
	mid.add_child(title_row)
	title_row.add_child(B.fl(P.F_GAME, "Jump in the Night", 16, P.TEXT, true))
	_stage_pill = B.pill("Download", P.ACC_SOFT, Color(P.ACC, 0.18))
	title_row.add_child(_stage_pill)
	_stage_label = _stage_pill.get_child(0) as Label
	_status = B.label("In attesa...", 12, P.TEXT_2)
	mid.add_child(_status)

	_pause = Button.new()
	_pause.custom_minimum_size = Vector2(130, 40)
	B.style_secondary(_pause, 13, 10)
	_pause.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pause.pressed.connect(func(): pause_pressed.emit())
	top.add_child(_pause)
	_pause_label = B.label("Pausa", 13, P.TEXT, true)
	_pause_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pause_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_label.add_theme_constant_override("outline_size", 0)
	_pause.add_child(_pause_label)

	_cancel = Button.new()
	_cancel.custom_minimum_size = Vector2(120, 40)
	B.style_secondary(_cancel, 13, 10)
	_cancel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cancel.pressed.connect(func(): cancel_pressed.emit())
	top.add_child(_cancel)
	var cl := B.label("Annulla", 13, P.TEXT_2, true)
	cl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_theme_constant_override("outline_size", 0)
	_cancel.add_child(cl)

	# barra + percentuale
	var prow := B.hbox(14)
	av.add_child(prow)
	var pcol := B.vbox(6)
	pcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pcol.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.add_child(pcol)
	_bar = B.progress_bar(10)
	pcol.add_child(_bar)
	_size = B.fl(P.F_NUM_MED, "", 11, P.MUTED)
	pcol.add_child(_size)
	_pct = B.fl(P.F_NUM_BOLD, "0%", 26, P.TEXT, true)
	_pct.custom_minimum_size = Vector2(66, 0)
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prow.add_child(_pct)

	# tre riquadri: download / lettura / scrittura
	var stats := B.hbox(12)
	av.add_child(stats)
	var b1 := _stat_block("Velocità download", P.ACC_LIGHT, "download")
	stats.add_child(b1[0])
	_speed = b1[1]
	dl_graph = b1[2]
	var b2 := _stat_block("Lettura disco", P.TEXT, "disk")
	stats.add_child(b2[0])
	_read = b2[1]
	rd_graph = b2[2]
	var b3 := _stat_block("Scrittura disco", P.SUCCESS, "disk")
	stats.add_child(b3[0])
	_write = b3[1]
	wr_graph = b3[2]

	# strisce decorative animate sotto la barra
	var stripe_holder := Control.new()
	stripe_holder.custom_minimum_size = Vector2(0, 2)
	av.add_child(stripe_holder)
	for i in 14:
		var s := ColorRect.new()
		s.color = Color(P.ACC_LIGHT, 0.10 if i % 2 == 0 else 0.05)
		s.size = Vector2(34, 2)
		s.position = Vector2(i * 62, 0)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe_holder.add_child(s)
		_stripes.append(s)

	_reveal_items.append(_active_card)

	# ---- recenti
	var rec := PanelContainer.new()
	rec.add_theme_stylebox_override("panel", B.panel_style(P.PANEL, 16, P.LINE))
	col.add_child(rec)
	var rm := B.margin(20, 16, 20, 16)
	rec.add_child(rm)
	var rv := B.vbox(12)
	rm.add_child(rv)
	var rhead := B.hbox(8)
	rv.add_child(rhead)
	var racc := ColorRect.new()
	racc.color = P.ACC
	racc.custom_minimum_size = Vector2(3, 16)
	racc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	racc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rhead.add_child(racc)
	rhead.add_child(B.fl(P.F_TITLE, "Attività recente", 15, P.TEXT, true))
	rv.add_child(B.hline())
	var rrow := B.hbox(14)
	rv.add_child(rrow)
	rrow.add_child(B.cover_thumb(40, 52, 7))
	var rinfo := B.vbox(3)
	rinfo.alignment = BoxContainer.ALIGNMENT_CENTER
	rrow.add_child(rinfo)
	_recent_version = B.label("Jump in the Night", 14, P.TEXT, true)
	rinfo.add_child(_recent_version)
	_recent_status = B.label("Nessuna attività recente", 12, P.MUTED)
	rinfo.add_child(_recent_status)
	_reveal_items.append(rec)


func _stat_block(title: String, color: Color, icon_kind: String) -> Array:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", B.box(P.INSET, 12, Color(1, 1, 1, 0.05), 1))
	var strip := ColorRect.new()
	strip.color = color
	strip.custom_minimum_size = Vector2(0, 3)
	strip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := B.margin(14, 0, 14, 0)
	sm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm.add_child(strip)
	p.add_child(sm)
	var m := B.margin(14, 12, 14, 10)
	p.add_child(m)
	var v := B.vbox(4)
	m.add_child(v)
	var head := B.hbox(7)
	v.add_child(head)
	var ic := CenterContainer.new()
	ic.custom_minimum_size = Vector2(14, 14)
	ic.add_child(B.icon(icon_kind, 13, color, 1.9))
	head.add_child(ic)
	head.add_child(B.label(title.to_upper(), 10, P.MUTED, true))
	var value := B.fl(P.F_NUM_MED, "0.0 MB/s", 18, P.TEXT, true)
	v.add_child(value)
	var g := SpeedGraph.new()
	g.line_color = color
	g.custom_minimum_size = Vector2(0, 64)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(g)
	return [p, value, g]


# ---------------------------------------------------------------- aggiornamenti dall'esterno

func set_active(active: bool) -> void:
	if _active_card == null:
		return
	_active_card.visible = active
	_empty_card.visible = not active
	if active and M.enabled:
		M.fade(_active_card, 1.0, 0.25)


func set_progress(percent: float, status: String, size_text: String) -> void:
	if _bar == null:
		return
	_bar.value = clampf(percent, 0.0, 100.0)
	_pct.text = "%d%%" % int(round(percent))
	_status.text = status
	_size.text = size_text


func set_stage(text: String, color: Color) -> void:
	if _stage_label == null:
		return
	_stage_label.text = text.to_upper()
	_stage_label.add_theme_color_override("font_color", color)
	_stage_pill.add_theme_stylebox_override("panel", B.box(Color(color.r, color.g, color.b, 0.14), 99, Color(color.r, color.g, color.b, 0.4), 1))


func set_speeds(download: String, read: String, write: String) -> void:
	if _speed == null:
		return
	_speed.text = download
	_read.text = read
	_write.text = write


func push_graphs(dl: float, rd: float, wr: float) -> void:
	if dl_graph == null:
		return
	dl_graph.push(dl)
	rd_graph.push(rd)
	wr_graph.push(wr)


func clear_graphs() -> void:
	for g in [dl_graph, rd_graph, wr_graph]:
		if g != null:
			g.clear_samples()


func set_pause_state(paused: bool, visible_buttons: bool) -> void:
	if _pause == null:
		return
	_pause.visible = visible_buttons
	_cancel.visible = visible_buttons
	_pause_label.text = "Riprendi" if paused else "Pausa"


func set_recent(version: String, text: String) -> void:
	if _recent_status == null:
		return
	_recent_version.text = version if version != "" else "Jump in the Night"
	_recent_status.text = text


func play_intro() -> void:
	M.stagger_in(self, _reveal_items, 0.0, 0.06, 18.0, 0.34)
	for i in _stripes.size():
		M.drift(_stripes[i], 10.0, 3.0 + float(i % 4) * 0.4)


func _process(delta: float) -> void:
	# scorrimento continuo delle strisce sotto la barra
	for i in _stripes.size():
		if not is_instance_valid(_stripes[i]):
			continue
		_stripes[i].position.x -= 30.0 * delta * (1.0 + float(i % 3) * 0.4)
		if _stripes[i].position.x < -40.0:
			_stripes[i].position.x += 62.0 * float(_stripes.size())
