extends Control
# Finestra "Il gioco si è chiuso in modo imprevisto": compare quando il gioco termina con un
# codice di uscita diverso da 0. Propone di aprire la cartella dei log o di segnalare il problema.
#
# Segnali:
#   logs_pressed()     apri la cartella dei log
#   report_pressed()   segnala il problema (GitHub)
#   copy_pressed()     copia i dettagli negli appunti
#   dismissed()        chiusa senza fare nulla

signal logs_pressed()
signal report_pressed()
signal copy_pressed()
signal dismissed()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

var _veil: ColorRect
var _panel: PanelContainer
var _code: Label
var _duration: Label
var _version: Label
var _report: Label
var _copy_btn: Button


func _ready() -> void:
	name = "CrashDialog"
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 0.74)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(620, 0)
	var ps := B.box(P.PANEL, 18, Color(P.WARNING, 0.45), 1)
	ps.shadow_color = Color(0, 0, 0, 0.6)
	ps.shadow_size = 32
	_panel.add_theme_stylebox_override("panel", ps)
	center.add_child(_panel)

	var m := B.margin(28, 26, 28, 24)
	_panel.add_child(m)
	var v := B.vbox(16)
	m.add_child(v)

	var head := B.hbox(12)
	v.add_child(head)
	var ic_panel := PanelContainer.new()
	ic_panel.add_theme_stylebox_override("panel", B.box(Color(P.WARNING, 0.16), 10))
	ic_panel.custom_minimum_size = Vector2(38, 38)
	var icc := CenterContainer.new()
	ic_panel.add_child(icc)
	icc.add_child(B.icon("warning", 20, P.WARNING, 2.2))
	head.add_child(ic_panel)
	var ht := B.vbox(2)
	ht.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(ht)
	ht.add_child(B.fl(P.F_TITLE, "Il gioco si è chiuso in modo imprevisto", 19, P.TEXT, true))
	ht.add_child(B.label("Jump in the Night non è terminato normalmente.", 12, P.MUTED))

	v.add_child(B.hline())

	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", B.inset_style())
	v.add_child(info)
	var im := B.margin(16, 12, 16, 12)
	info.add_child(im)
	var rows := B.vbox(8)
	im.add_child(rows)
	_code = _row(rows, "Codice di uscita")
	_duration = _row(rows, "Durata della sessione")
	_version = _row(rows, "Versione del gioco")
	_report = _row(rows, "Rapporto salvato")

	var hint := B.label("Puoi aprire la cartella dei log, oppure segnalare il problema: si apre la pagina di GitHub con i dati già compilati e la cartella con il rapporto da allegare.", 12, P.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)

	var buttons := B.hbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(buttons)

	_copy_btn = Button.new()
	_copy_btn.text = "Copia dettagli"
	B.style_text(_copy_btn, 13)
	_copy_btn.pressed.connect(func():
		copy_pressed.emit()
		_copy_btn.text = "Copiato")
	buttons.add_child(_copy_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)

	var close := Button.new()
	close.text = "Chiudi"
	close.custom_minimum_size = Vector2(104, 46)
	B.style_secondary(close, 14, 11)
	close.pressed.connect(func(): dismiss())
	buttons.add_child(close)
	var logs := Button.new()
	logs.text = "Apri cartella dei log"
	logs.custom_minimum_size = Vector2(190, 46)
	B.style_secondary(logs, 14, 11)
	logs.pressed.connect(func(): logs_pressed.emit())
	buttons.add_child(logs)
	var report := Button.new()
	report.text = "Segnala il problema"
	report.custom_minimum_size = Vector2(190, 46)
	B.style_primary(report, 14, 11)
	M.press_feedback(report)
	report.pressed.connect(func(): report_pressed.emit())
	buttons.add_child(report)


func _row(parent: Control, key: String) -> Label:
	var row := B.hbox(10)
	parent.add_child(row)
	var k := B.label(key, 12, P.MUTED)
	k.custom_minimum_size = Vector2(170, 0)
	row.add_child(k)
	var val := B.label("", 13, P.TEXT, true)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	row.add_child(val)
	return val


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		dismiss()


# res: il dizionario restituito da GameMonitor.record_exit()
func open(res: Dictionary) -> void:
	_code.text = str(res.get("code_text", ""))
	_duration.text = str(res.get("duration_text", ""))
	var ver := str(res.get("version", ""))
	_version.text = ver if ver != "" else "—"
	var rp := str(res.get("report_path", ""))
	_report.text = rp.get_file() if rp != "" else "non è stato possibile salvarlo"
	_copy_btn.text = "Copia dettagli"
	visible = true
	M.popup_in(_veil, _panel)


func dismiss() -> void:
	if visible:
		visible = false
		dismissed.emit()
