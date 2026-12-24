extends Control
# Pagina Impostazioni: cartella di installazione, avvio con Windows, aggiornamenti,
# animazioni e scala dell'interfaccia, oltre alle informazioni sul launcher.
#
# Segnali:
#   change_folder_pressed()
#   open_folder_pressed()
#   check_pressed()
#   github_pressed()
#   autostart_changed(on)
#   updates_changed(on)
#   animations_changed(on)
#   scale_changed(value)      valore fra scale_values

signal change_folder_pressed()
signal open_folder_pressed()
signal check_pressed()
signal github_pressed()
signal autostart_changed(on: bool)
signal updates_changed(on: bool)
signal close_on_launch_changed(on: bool)
signal animations_changed(on: bool)
signal splash_changed(on: bool)
signal scale_changed(value: float)

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

const Updater := preload("res://scripts/core/launcher_updater.gd")
const LAUNCHER_VERSION := Updater.VERSION

var scale_values: Array[float] = [0.9, 1.0, 1.1, 1.25]

var _path_label: Label
var _note: Label
var _change: Button
var _autostart: Button
var _updates: Button
var _close_on_launch: Button
var _anim: Button
var _splash: Button
var _scale: OptionButton
var _reveal_items: Array[Control] = []


func _ready() -> void:
	name = "SettingsPage"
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

	var head := B.vbox(2)
	col.add_child(head)
	head.add_child(B.eyebrow("Configurazione del launcher"))
	head.add_child(B.title("Impostazioni", 28))
	_note = B.label("", 12, P.ACC_SOFT)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_note)
	_reveal_items.append(head)

	# ---- due colonne: generale | grafica
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 16)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(grid)

	var left := B.vbox(16)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_child(left)
	var right := B.vbox(16)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_child(right)

	# --- installazione
	var inst := _card("Installazione", "folder", left)
	_path_label = B.label("", 13, P.TEXT, true)
	_path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inst.add_child(_path_label)
	inst.add_child(B.label("Il gioco viene installato in una sottocartella dedicata (JumpInTheNight) dentro la posizione scelta.", 11, P.MUTED))
	var row := B.hbox(10)
	inst.add_child(row)
	_change = Button.new()
	_change.text = "Cambia cartella"
	B.style_secondary(_change, 13, 10)
	B.button_icon(_change, "folder_add")
	_change.pressed.connect(func(): change_folder_pressed.emit())
	row.add_child(_change)
	var open_btn := Button.new()
	open_btn.text = "Apri cartella"
	B.style_secondary(open_btn, 13, 10)
	B.button_icon(open_btn, "folder")
	open_btn.pressed.connect(func(): open_folder_pressed.emit())
	row.add_child(open_btn)

	# --- sistema
	var sys := _card("Sistema", "settings", left)
	_autostart = _toggle_row(sys, "pc", "Avvia il launcher con Windows", "Apre il launcher all'accensione del PC.", func(on): autostart_changed.emit(on))
	sys.add_child(B.hline())
	_close_on_launch = _toggle_row(sys, "exit", "Chiudi il launcher quando avvii il gioco", "Chiude questa finestra dopo aver avviato correttamente il gioco.", func(on): close_on_launch_changed.emit(on))
	sys.add_child(B.hline())
	_updates = _toggle_row(sys, "refresh", "Controlla gli aggiornamenti all'avvio", "Cerca una nuova versione ogni volta che apri il launcher.", func(on): updates_changed.emit(on))
	sys.add_child(B.hline())
	var check_row := B.hbox(10)
	sys.add_child(check_row)
	check_row.add_child(_row_icon("update"))
	var ct := B.vbox(2)
	ct.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	check_row.add_child(ct)
	ct.add_child(B.label("Aggiornamenti del gioco", 14, P.TEXT, true))
	ct.add_child(B.label("Controlla subito se è uscita una nuova versione.", 11, P.MUTED))
	var now := Button.new()
	now.text = "Controlla ora"
	B.style_secondary(now, 12, 9)
	B.button_icon(now, "refresh")
	now.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	now.pressed.connect(func(): check_pressed.emit())
	check_row.add_child(now)

	# --- grafica
	var gfx := _card("Grafica e animazioni", "spark", right)
	_anim = _toggle_row(gfx, "spark", "Animazioni", "Transizioni tra le pagine, hover e micro-effetti.", func(on): animations_changed.emit(on))
	gfx.add_child(B.hline())
	_splash = _toggle_row(gfx, "eye", "Schermata iniziale animata", "Logo con effetto neon mentre il launcher controlla gli aggiornamenti.", func(on): splash_changed.emit(on))
	gfx.add_child(B.hline())
	var scale_row := B.hbox(10)
	gfx.add_child(scale_row)
	scale_row.add_child(_row_icon("sliders"))
	var st := B.vbox(2)
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_row.add_child(st)
	st.add_child(B.label("Scala dell'interfaccia", 14, P.TEXT, true))
	st.add_child(B.label("Ingrandisce o riduce testi e pulsanti.", 11, P.MUTED))
	_scale = OptionButton.new()
	B.style_option(_scale, 108)
	for v in scale_values:
		_scale.add_item("%d%%" % int(round(v * 100.0)))
	_scale.select(1)
	_scale.item_selected.connect(func(i): scale_changed.emit(scale_values[i]))
	scale_row.add_child(_scale)

	# --- informazioni
	var about := _card("Informazioni", "info", right)
	about.add_child(_info_row("gamepad", "Gioco", "Jump in the Night"))
	about.add_child(B.hline())
	about.add_child(_info_row("users", "Sviluppatori", "NightMer · Dani J"))
	about.add_child(B.hline())
	about.add_child(_info_row("info", "Versione launcher", LAUNCHER_VERSION))
	about.add_child(B.hline())
	about.add_child(_info_row("tools", "Motore", "Godot 4 · GDScript"))
	var gh := Button.new()
	gh.text = "Apri la pagina del progetto"
	B.style_secondary(gh, 12, 9)
	B.button_icon(gh, "github")
	gh.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	gh.pressed.connect(func(): github_pressed.emit())
	about.add_child(gh)

	# riempimento finale: le schede restano in alto e il contenuto non si allunga
	var tail := Control.new()
	tail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(tail)
	_reveal_items.append(grid)


func _card(title_text: String, icon_kind: String, parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", B.panel_style(P.PANEL, 16, P.LINE))
	parent.add_child(panel)
	var m := B.margin(20, 18, 20, 18)
	panel.add_child(m)
	var v := B.vbox(12)
	m.add_child(v)
	var head := B.hbox(10)
	v.add_child(head)
	var ic_panel := PanelContainer.new()
	ic_panel.add_theme_stylebox_override("panel", B.box(Color(P.ACC, 0.16), 9))
	ic_panel.custom_minimum_size = Vector2(30, 30)
	var ic_center := CenterContainer.new()
	ic_panel.add_child(ic_center)
	ic_center.add_child(B.icon(icon_kind, 16, P.ACC_SOFT, 2.0))
	head.add_child(ic_panel)
	var t := B.label(title_text, 16, P.TEXT, true)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(t)
	v.add_child(B.hline())
	return v


func _toggle_row(parent: Control, icon_kind: String, title_text: String, subtitle: String, callback: Callable) -> Button:
	var row := B.hbox(12)
	parent.add_child(row)
	row.add_child(_row_icon(icon_kind))
	var texts := B.vbox(2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	texts.add_child(B.label(title_text, 14, P.TEXT, true))
	texts.add_child(B.label(subtitle, 11, P.MUTED))
	var sw := B.switch(false)
	row.add_child(sw)
	sw.toggled.connect(callback)
	return sw


func _row_icon(kind: String) -> Control:
	var c := CenterContainer.new()
	c.custom_minimum_size = Vector2(22, 0)
	c.add_child(B.icon(kind, 18, P.ACC_SOFT, 2.0))
	return c


func _info_row(icon_kind: String, key: String, value: String) -> Control:
	var row := B.hbox(10)
	row.add_child(_row_icon(icon_kind))
	row.add_child(B.label(key, 12, P.MUTED))
	var f := Control.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(f)
	row.add_child(B.label(value, 12, P.TEXT, true))
	return row


# ---------------------------------------------------------------- aggiornamenti dall'esterno

func set_path(path: String) -> void:
	if _path_label != null:
		_path_label.text = path.replace("/", "/\u200b").replace("\\", "\\\u200b")


func set_change_enabled(on: bool, tip: String = "") -> void:
	if _change == null:
		return
	_change.disabled = not on
	_change.tooltip_text = tip


func set_values(autostart: bool, autostart_supported: bool, updates: bool, animations: bool, scale_value: float, close_on_launch: bool = false, splash_on: bool = true) -> void:
	_autostart.set_pressed_no_signal(autostart)
	B._apply_switch_style(_autostart, autostart)
	_autostart.disabled = not autostart_supported
	if not autostart_supported:
		_autostart.tooltip_text = "Funziona nel launcher esportato su Windows."
	_updates.set_pressed_no_signal(updates)
	B._apply_switch_style(_updates, updates)
	_close_on_launch.set_pressed_no_signal(close_on_launch)
	B._apply_switch_style(_close_on_launch, close_on_launch)
	_anim.set_pressed_no_signal(animations)
	B._apply_switch_style(_anim, animations)
	_splash.set_pressed_no_signal(splash_on)
	B._apply_switch_style(_splash, splash_on)
	var idx := 1
	for i in scale_values.size():
		if absf(scale_values[i] - scale_value) < 0.01:
			idx = i
	_scale.select(idx)


func reset_autostart(on: bool) -> void:
	_autostart.set_pressed_no_signal(on)
	B._apply_switch_style(_autostart, on)


func note(text: String, is_error: bool = false) -> void:
	if _note == null:
		return
	_note.text = text
	_note.add_theme_color_override("font_color", P.ERROR if is_error else P.SUCCESS)
	if text != "":
		M.flash(_note, P.ERROR if is_error else P.SUCCESS, 0.5)


func play_intro() -> void:
	M.stagger_in(self, _reveal_items, 0.0, 0.07, 16.0, 0.32)
