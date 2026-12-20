extends Node
# Finestra più comoda: ricorda posizione e monitor, aggancia la finestra ai bordi dello schermo
# (snap alla Windows) e gestisce la modalità compatta.
#
# Il launcher non ha la barra di sistema (finestra senza bordi), quindi il trascinamento è fatto
# qui: la barra superiore e la vista compatta inoltrano gli eventi del mouse a handle_drag_input().
#
# SNAP (al rilascio del mouse, vicino ai bordi dello schermo in cui si trova il cursore):
#   bordo alto               -> massimizza
#   bordo sinistro / destro  -> metà schermo
#   angoli                   -> un quarto di schermo (solo se l'altezza del quarto rispetta il minimo)
# Trascinando una finestra agganciata o massimizzata, torna alla dimensione di prima (come Windows).
#
# POSIZIONE: si salva il monitor (posizione + risoluzione) e lo scostamento rispetto al monitor, non
# le coordinate assolute. Se il monitor non c'è più (portatile scollegato dal secondo schermo) la
# finestra riparte centrata sul monitor principale; non può mai finire fuori dallo schermo.

signal compact_changed(on: bool)

const MIN_NORMAL := Vector2i(1024, 620)
const DEFAULT_NORMAL := Vector2i(1440, 860)
const COMPACT_SIZE := Vector2i(560, 300)
const MIN_COMPACT := Vector2i(520, 280)
const SNAP_MARGIN := 10
const DRAG_THRESHOLD := 5.0

var settings
var window: Window
var compact := false

var _drag_pending := false
var _drag_active := false
var _drag_offset := Vector2i.ZERO
var _press_mouse := Vector2i.ZERO
var _snapped := false
var _was_maximized_before_compact := false
var _floating_size := Vector2i.ZERO      # dimensione "libera" (prima di snap / massimizza / compatta)
var _floating_place := {}                # dove stava la finestra libera


func setup(win: Window, cfg) -> void:
	window = win
	settings = cfg
	compact = settings.compact_mode
	_floating_size = _sane_normal_size(settings.window_size)
	_floating_place = settings.window_place


# ================================================================ AVVIO / SALVATAGGIO

# Da chiamare una volta, prima che la finestra compaia.
func restore() -> void:
	window.unresizable = compact
	if compact:
		window.min_size = _scaled(MIN_COMPACT)
		_place_window(_scaled(COMPACT_SIZE), settings.compact_place)
	else:
		window.min_size = MIN_NORMAL
		_place_window(_floating_size, settings.window_place)
		if settings.window_maximized:
			window.mode = Window.MODE_MAXIMIZED


# Mette nelle impostazioni lo stato attuale della finestra (non scrive il file).
func capture() -> void:
	if window == null or settings == null:
		return
	settings.compact_mode = compact
	if compact:
		if window.mode == Window.MODE_WINDOWED:
			settings.compact_place = _current_place()
		return
	settings.window_maximized = window.mode == Window.MODE_MAXIMIZED
	if window.mode == Window.MODE_WINDOWED:
		settings.window_size = window.size
		settings.window_place = _current_place()


func persist() -> void:
	capture()
	settings.save()


# ================================================================ TRASCINAMENTO + SNAP

func handle_drag_input(event: InputEvent) -> void:
	if window == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if event.double_click and not compact:
				_drag_pending = false
				_drag_active = false
				toggle_maximize()
				return
			_drag_pending = true
			_drag_active = false
			_press_mouse = DisplayServer.mouse_get_position()
		else:
			if _drag_active:
				_finish_drag()
			_drag_pending = false
			_drag_active = false
	elif event is InputEventMouseMotion and _drag_pending:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_drag_pending = false
			_drag_active = false
			return
		var m := DisplayServer.mouse_get_position()
		if not _drag_active:
			if Vector2(m - _press_mouse).length() < DRAG_THRESHOLD:
				return
			_drag_active = true
			_begin_drag(m)
		window.position = m - _drag_offset


func _begin_drag(m: Vector2i) -> void:
	var big := window.mode == Window.MODE_MAXIMIZED or _snapped
	if big and not compact:
		# la finestra "torna piccola" restando sotto il cursore, alla stessa altezza relativa
		var old_pos := window.position
		var old_size := window.size
		var rel_x := clampf(float(m.x - old_pos.x) / float(maxi(1, old_size.x)), 0.05, 0.95)
		var rel_y := clampi(m.y - old_pos.y, 8, 40)
		if window.mode == Window.MODE_MAXIMIZED:
			window.mode = Window.MODE_WINDOWED
		var usable := DisplayServer.screen_get_usable_rect(_screen_at(m))
		var s := _fit(_floating_size, usable.size)
		window.size = s
		window.position = _clamp_to(usable, Vector2i(m.x - int(rel_x * float(s.x)), m.y - rel_y), s)
		_snapped = false
	elif not compact:
		_remember_floating()
	_drag_offset = m - window.position


func _finish_drag() -> void:
	var m := DisplayServer.mouse_get_position()
	var zone := "" if compact else _snap_zone(m)
	if zone != "":
		_apply_snap(zone, m)
	else:
		_keep_reachable(m)
	persist()


# Zona di snap sotto il cursore: "", "max", "left", "right", "tl", "tr", "bl", "br".
func _snap_zone(m: Vector2i) -> String:
	var u := DisplayServer.screen_get_usable_rect(_screen_at(m))
	var near_left := m.x <= u.position.x + SNAP_MARGIN
	var near_right := m.x >= u.end.x - SNAP_MARGIN
	var near_top := m.y <= u.position.y + SNAP_MARGIN
	var near_bottom := m.y >= u.end.y - SNAP_MARGIN
	if near_top and near_left:
		return "tl"
	if near_top and near_right:
		return "tr"
	if near_bottom and near_left:
		return "bl"
	if near_bottom and near_right:
		return "br"
	if near_left:
		return "left"
	if near_right:
		return "right"
	if near_top:
		return "max"
	return ""


func _apply_snap(zone: String, m: Vector2i) -> void:
	if zone == "max":
		window.mode = Window.MODE_MAXIMIZED
		_snapped = false
		return
	var u := DisplayServer.screen_get_usable_rect(_screen_at(m))
	var half := Vector2i(u.size.x / 2, u.size.y / 2)
	var quarter := zone in ["tl", "tr", "bl", "br"] and half.y >= MIN_NORMAL.y
	var s := Vector2i(half.x, half.y if quarter else u.size.y)
	# mai sotto il minimo del launcher (e mai più grande dello schermo)
	s = _fit(Vector2i(maxi(s.x, MIN_NORMAL.x), maxi(s.y, MIN_NORMAL.y)), u.size)
	var right := zone in ["right", "tr", "br"]
	var bottom := zone in ["bl", "br"] and quarter
	if window.mode == Window.MODE_MAXIMIZED:
		window.mode = Window.MODE_WINDOWED
	window.size = s
	window.position = Vector2i(
		u.end.x - s.x if right else u.position.x,
		u.end.y - s.y if bottom else u.position.y)
	_snapped = true


# Dopo un trascinamento libero: la barra del titolo resta sempre raggiungibile.
func _keep_reachable(m: Vector2i) -> void:
	var u := DisplayServer.screen_get_usable_rect(_screen_at(m))
	var p := window.position
	p.y = clampi(p.y, u.position.y, u.end.y - 60)
	p.x = clampi(p.x, u.position.x - window.size.x + 160, u.end.x - 160)
	window.position = p


func toggle_maximize() -> void:
	if compact or window == null:
		return
	if window.mode == Window.MODE_MAXIMIZED:
		window.mode = Window.MODE_WINDOWED
		_place_window(_floating_size, _floating_place)
		_snapped = false
	elif _snapped:
		_place_window(_floating_size, _floating_place)
		_snapped = false
	else:
		_remember_floating()
		window.mode = Window.MODE_MAXIMIZED
	persist()


func _remember_floating() -> void:
	if window.mode == Window.MODE_WINDOWED and not _snapped and not compact:
		_floating_size = window.size
		_floating_place = _current_place()


# ================================================================ MODALITÀ COMPATTA

func set_compact(on: bool) -> void:
	if on == compact or window == null:
		return
	if on:
		_was_maximized_before_compact = window.mode == Window.MODE_MAXIMIZED
		if _was_maximized_before_compact:
			window.mode = Window.MODE_WINDOWED
		else:
			_remember_floating()
		var center := window.position + window.size / 2
		compact = true
		window.unresizable = true
		window.min_size = _scaled(MIN_COMPACT)
		var s := _scaled(COMPACT_SIZE)
		if _valid_place(settings.compact_place):
			_place_window(s, settings.compact_place)
		else:
			window.size = s
			window.position = _clamp_to(_usable_at(center), center - s / 2, s)
	else:
		if window.mode == Window.MODE_WINDOWED:
			settings.compact_place = _current_place()
		compact = false
		window.unresizable = false
		window.min_size = MIN_NORMAL
		_place_window(_floating_size, _floating_place)
		_snapped = false
		if _was_maximized_before_compact:
			window.mode = Window.MODE_MAXIMIZED
	persist()
	compact_changed.emit(compact)


# ================================================================ UTILITÀ

func _place_window(size: Vector2i, place: Dictionary) -> void:
	var screen := _screen_for_place(place)
	var found := screen >= 0
	if not found:
		screen = DisplayServer.get_primary_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	size = _fit(size, usable.size)
	window.size = size
	var pos: Vector2i
	if found:
		pos = DisplayServer.screen_get_position(screen) + Vector2i(place["offset"])
	else:
		pos = usable.position + (usable.size - size) / 2
	window.position = _clamp_to(usable, pos, size)


func _valid_place(place: Dictionary) -> bool:
	return place.get("screen") is Rect2i and place.get("offset") is Vector2i


# Indice del monitor che corrisponde a quello salvato (stessa posizione e risoluzione), o -1.
func _screen_for_place(place: Dictionary) -> int:
	if not _valid_place(place):
		return -1
	var want: Rect2i = place["screen"]
	for i in DisplayServer.get_screen_count():
		if Rect2i(DisplayServer.screen_get_position(i), DisplayServer.screen_get_size(i)) == want:
			return i
	return -1


func _current_place() -> Dictionary:
	var center := window.position + window.size / 2
	var idx := _screen_at(center)
	var spos := DisplayServer.screen_get_position(idx)
	return {
		"screen": Rect2i(spos, DisplayServer.screen_get_size(idx)),
		"offset": window.position - spos,
	}


func _screen_at(p: Vector2i) -> int:
	var idx := DisplayServer.get_screen_from_rect(Rect2(Vector2(p), Vector2.ONE))
	if idx < 0 or idx >= DisplayServer.get_screen_count():
		idx = DisplayServer.get_primary_screen()
	return idx


func _usable_at(p: Vector2i) -> Rect2i:
	return DisplayServer.screen_get_usable_rect(_screen_at(p))


func _clamp_to(usable: Rect2i, pos: Vector2i, size: Vector2i) -> Vector2i:
	return Vector2i(
		clampi(pos.x, usable.position.x, maxi(usable.position.x, usable.end.x - size.x)),
		clampi(pos.y, usable.position.y, maxi(usable.position.y, usable.end.y - size.y)))


func _fit(size: Vector2i, limit: Vector2i) -> Vector2i:
	return Vector2i(mini(size.x, limit.x), mini(size.y, limit.y))


func _sane_normal_size(size: Vector2i) -> Vector2i:
	if size.x < MIN_NORMAL.x or size.y < MIN_NORMAL.y:
		return DEFAULT_NORMAL
	return size


func _scaled(v: Vector2i) -> Vector2i:
	return Vector2i((Vector2(v) * clampf(settings.ui_scale, 0.8, 1.5)).round())
