extends RefCounted
# Impostazioni salvate del launcher (user://settings.cfg) e avvio automatico con Windows.

const PATH := "user://settings.cfg"
const RUN_KEY := "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Run"
const RUN_NAME := "JumpInTheNightLauncher"

var install_dir := ""
var check_updates_on_start := true
var create_shortcut := true
var animations := true
var ui_scale := 1.0
var favorite := false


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
	if install_dir.strip_edges() == "":
		install_dir = default_install_dir


func save() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("general", "install_dir", install_dir)
	cfg.set_value("general", "check_updates_on_start", check_updates_on_start)
	cfg.set_value("general", "create_shortcut", create_shortcut)
	cfg.set_value("graphics", "animations", animations)
	cfg.set_value("graphics", "ui_scale", ui_scale)
	cfg.set_value("library", "favorite", favorite)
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
