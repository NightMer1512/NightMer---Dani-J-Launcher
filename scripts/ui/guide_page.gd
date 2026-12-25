extends Control
# "Come si gioca": come si gioca e come funziona Jump in the Night.

signal back_pressed()
signal library_pressed()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

const Climb := preload("res://scripts/ui/climb_view.gd")
const Controls := preload("res://scripts/ui/controls_view.gd")

const STEPS := [["download", "Installa", "Scarica il gioco dal launcher."], ["play", "Avvia", "Premi Gioca e parti dal basso."], ["circle-arrow-up", "Scala", "Salta da una piattaforma all'altra."], ["star", "Vinci", "Raggiungi la vetta della mappa."]]
const TIPS := [["eye", "Guarda prima di saltare", "Gira la visuale e scegli dove atterrare."], ["runner", "Prendi la rincorsa", "Per i salti lunghi parti da più indietro."], ["heart", "Mantieni la calma", "I salti diventano sempre più difficili."], ["rotate-ccw", "Niente checkpoint", "Se cadi, ricominci da capo."]]

var _items: Array[Control] = []


func _ready() -> void:
	name = "GuidePage"
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := B.margin(30, 4, 30, 30)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(m)
	var row := B.hbox(24)
	m.add_child(row)
	var col := B.vbox(14)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)

	var back := _button("← Home", func(): back_pressed.emit())
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(back)
	var banner := Control.new()
	banner.custom_minimum_size = Vector2(0, 190)
	banner.clip_contents = true
	col.add_child(banner)
	var pic := B.texture("res://assets/images/hero.jpg")
	banner.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	B.round_tex(pic, 18.0)
	var shade := B.gradient(Color(P.BG, 0.9), Color(P.BG, 0.0), Vector2(0.0, 0.5), Vector2(0.8, 0.5))
	banner.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title := B.hbox(12)
	title.add_child(B.label("Come si gioca", 38, P.TEXT, true))
	var pad := CenterContainer.new()
	pad.add_child(B.icon("gamepad", 36, P.ACC_LIGHT, 2.0))
	title.add_child(pad)
	banner.add_child(title)
	title.position = Vector2(24, 100)
	col.add_child(B.label("Jump in the Night è un parkour 3D in terza persona: parti dal basso e arrampicati fino in vetta.", 14, P.TEXT_2))

	col.add_child(B.title("Come funziona", 20))
	var steps := B.hbox(12)
	col.add_child(steps)
	for i in STEPS.size():
		_card(steps, STEPS[i][0], str(i + 1) + ". " + STEPS[i][1], STEPS[i][2])

	col.add_child(B.title("I comandi", 20))
	col.add_child(Controls.new())

	col.add_child(B.title("Consigli per arrivare in cima", 20))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	for tip in TIPS:
		_card(grid, tip[0], tip[1], tip[2])

	var actions := B.hbox(14)
	col.add_child(actions)
	actions.add_child(_button("▶ Vai alla Libreria", func(): library_pressed.emit()))
	actions.add_child(_button("← Torna alla Home", func(): back_pressed.emit()))

	var side := _panel()
	side.custom_minimum_size = Vector2(300, 900)
	side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(side)
	var area := Control.new()
	side.add_child(area)
	var climb := Climb.new()
	area.add_child(climb)
	var name_label := B.label("La scalata", 17, P.TEXT, true)
	area.add_child(name_label)
	name_label.position = Vector2(88, 0)
	visibility_changed.connect(_animate)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		back_pressed.emit()


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(210, 48)
	B.style_secondary(b, 15, 14)
	if text.begins_with("▶"):
		B.style_primary(b, 15, 14)
	b.pressed.connect(action)
	return b


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var s := B.box(P.PANEL, 16, P.LINE, 1)
	s.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", s)
	return p


func _card(parent: Container, icon: String, title: String, body: String) -> PanelContainer:
	var card := _panel()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var v := B.vbox(8)
	card.add_child(v)
	if icon != "":
		var c := CenterContainer.new()
		c.add_child(B.icon(icon, 30, P.ACC_LIGHT, 2.0))
		v.add_child(c)
	for label in [B.label(title, 15, P.TEXT, true), B.wrap(B.label(body, 12, P.TEXT_2), 130)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(label)
	_items.append(card)
	return card


func _animate() -> void:
	if visible:
		M.stagger_in(self, _items, 0.0, 0.06, 20.0, 0.35)
