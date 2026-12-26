extends RefCounted
# Finestra "Impostazioni salvate" e "Avvio automatico con Windows" (user://settings.cfg).
#
# Aggiunta nella v3.0: `window_size` ricorda le dimensioni della finestra quando si chiude
# il launcher, così alla riapertura si ritrova lo stesso formato. Il resto è identico alla
# v2.2 (stesso file, stesse chiavi: le impostazioni già salvate continuano a funzionare).

const PATH := "user://settings.cfg"
const RUN_KEY := "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Run"
const RUN_NAME := "JumpInTheNightLauncher"

var install_dir := ""
var check_updates_on_start := true
var create_shortcut := true
var animations := true
var ui_scale := 1.0
var favorite := false
var in_library := false
var window_size := Vector2i.ZERO
var launcher_auto_check := true      # controlla gli aggiornamenti del launcher a ogni avvio
var launcher_last_check := 0         # data dell'ultimo controllo (secondi unix)
var close_on_game_start := false
var total_play_seconds := 0
var last_game_launch := 0
# finestra comoda: dove stava il launcher (monitor + posizione relativa al monitor), stato massimizzato,
# modalità compatta. Ogni "place" è un Dictionary {"screen": Rect2i, "offset": Vector2i}.
var window_place := {}
var window_maximized := false
var compact_mode := false
var compact_place := {}
var splash_enabled := true           # schermata iniziale animata (logo neon)


func load_settings(default_install_dir: String) -> void:
	install_dir = default_install_dir
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	install_dir = str(cfg.get_value("general", "install_dir", install_dir))
	check_updates_on_start = bool(cfg.get_value("general", "check_updates_on_start", true))
	create_shortcut = bool(cfg.get_value("general", "create_shortcut", true))
	animations = bool(cfg.get_value("graphics", "animations", true))
	ui_scale = clampf(float(cfg.get_value("graphics", "ui_scale", 1.0)), 0.8, 1.5)
	favorite = bool(cfg.get_value("library", "favorite", false))
	in_library = bool(cfg.get_value("library", "added", false))
	window_size = cfg.get_value("window", "size", Vector2i.ZERO)
	launcher_auto_check = bool(cfg.get_value("launcher", "auto_check", true))
	launcher_last_check = int(cfg.get_value("launcher", "last_check", 0))
	close_on_game_start = bool(cfg.get_value("general", "close_on_game_start", false))
	total_play_seconds = maxi(0, int(cfg.get_value("library", "total_play_seconds", 0)))
	last_game_launch = maxi(0, int(cfg.get_value("library", "last_game_launch", 0)))
	window_place = _dict(cfg.get_value("window", "place", {}))
	window_maximized = bool(cfg.get_value("window", "maximized", false))
	compact_mode = bool(cfg.get_value("window", "compact", false))
	compact_place = _dict(cfg.get_value("window", "compact_place", {}))
	splash_enabled = bool(cfg.get_value("graphics", "splash", true))
	if install_dir.strip_edges() == "":
		install_dir = default_install_dir


# un valore letto dal file che non è un Dictionary (file vecchio o modificato a mano) diventa vuoto
static func _dict(v) -> Dictionary:
	return v if v is Dictionary else {}


func save() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("general", "install_dir", install_dir)
	cfg.set_value("general", "check_updates_on_start", check_updates_on_start)
	cfg.set_value("general", "create_shortcut", create_shortcut)
	cfg.set_value("general", "close_on_game_start", close_on_game_start)
	cfg.set_value("graphics", "animations", animations)
	cfg.set_value("graphics", "ui_scale", ui_scale)
	cfg.set_value("library", "favorite", favorite)
	cfg.set_value("library", "added", in_library)
	cfg.set_value("library", "total_play_seconds", total_play_seconds)
	cfg.set_value("library", "last_game_launch", last_game_launch)
	cfg.set_value("window", "size", window_size)
	cfg.set_value("window", "place", window_place)
	cfg.set_value("window", "maximized", window_maximized)
	cfg.set_value("window", "compact", compact_mode)
	cfg.set_value("window", "compact_place", compact_place)
	cfg.set_value("graphics", "splash", splash_enabled)
	cfg.set_value("launcher", "auto_check", launcher_auto_check)
	cfg.set_value("launcher", "last_check", launcher_last_check)
	return cfg.save(PATH) == OK


# ---------------------------------------------------------------- avvio automatico (solo Windows)

func autostart_supported() -> bool:
	return OS.get_name() == "Windows" and not OS.has_feature("editor")


func autostart_enabled() -> bool:
	if OS.get_name() != "Windows":
		return false
	var output := []
	return OS.execute("reg", ["query", RUN_KEY, "/v", RUN_NAME], output, true) == 0


# restituisce true se lo stato richiesto è stato applicato
func set_autostart(enabled: bool) -> bool:
	if not autostart_supported():
		return false
	var output := []
	if enabled:
		var exe := OS.get_executable_path().replace("/", "\\")
		var code := OS.execute("reg", ["add", RUN_KEY, "/v", RUN_NAME, "/t", "REG_SZ", "/d", "\"%s\"" % exe, "/f"], output, true)
		return code == 0
	OS.execute("reg", ["delete", RUN_KEY, "/v", RUN_NAME, "/f"], output, true)
	return not autostart_enabled()
