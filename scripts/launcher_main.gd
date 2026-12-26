extends Control
# Launcher "Jump in the Night" — v3.0 "Crimson".
#
# Questo script è il coordinatore: prepara la finestra, monta le sezioni dell'interfaccia
# (sidebar + pagine), collega i segnali e traduce lo stato del nucleo (scripts/core/launcher_core.gd)
# in testi e colori. La logica di download/installazione vive nel nucleo, l'aspetto nelle pagine.

const SettingsScript := preload("res://scripts/core/settings.gd")
const Core := preload("res://scripts/core/launcher_core.gd")
const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")
const Sidebar := preload("res://scripts/ui/sidebar.gd")
const HomePage := preload("res://scripts/ui/home_page.gd")
const LibraryPage := preload("res://scripts/ui/library_page.gd")
const DownloadsPage := preload("res://scripts/ui/downloads_page.gd")
const SettingsPage := preload("res://scripts/ui/settings_page.gd")
const UpdatesPage := preload("res://scripts/ui/updates_page.gd")
const NewsPage := preload("res://scripts/ui/news_page.gd")
const NotiziePage := preload("res://scripts/ui/notizie_page.gd")
const NOTIZIE := 7
const GuidePage := preload("res://scripts/ui/guide_page.gd")
const GUIDE := 8
var guide: Control
var notizie: Control
var release_image: Node
var _tabs: Array[Button] = []
const LauncherNews := preload("res://scripts/ui/launcher_news.gd")
const GitHub := preload("res://scripts/core/github_client.gd")
var github: Node
var _toasted_version := ""
const LAUNCHER_NEWS := 6
var launcher_news: Control
var launcher_patch: Control
var library_grid: Control
var store: Control
const Updater := preload("res://scripts/core/launcher_updater.gd")
const InstallDialog := preload("res://scripts/ui/install_dialog.gd")
const Toast := preload("res://scripts/ui/toast.gd")
const WindowKeeper := preload("res://scripts/core/window_keeper.gd")
const GameMonitor := preload("res://scripts/core/game_monitor.gd")
const CompactView := preload("res://scripts/ui/compact_view.gd")
const CrashDialog := preload("res://scripts/ui/crash_dialog.gd")
const SplashScreen := preload("res://scripts/ui/splash_screen.gd")

const MONTHS_IT := ["Gennaio", "Febbraio", "Marzo", "Aprile", "Maggio", "Giugno", "Luglio", "Agosto", "Settembre", "Ottobre", "Novembre", "Dicembre"]

var settings
var core
var toasts

var sidebar: Control
var home: Control
var library: Control
var downloads: Control
var settings_page: Control
var updates_page: Control
var news_page: Control
var updater: Updater
var dialog: Control
var crash_dialog: Control
var compact: Control
var splash: Control
var window_keeper: Node
var _layout_root: Control
var _last_crash := {}
var file_dialog: FileDialog
var lib_dim: ColorRect     # velo che scurisce lo sfondo nella Libreria
var home_art: Control     # sfondo della Home, arriva fino al bordo superiore della finestra
var pages: Array[Control] = []
var navs: Array[Button] = []

var current_page := 0
var _page_history: Array = []
var _dir_callback := Callable()
var _uninstall_confirm := false
var _last_state := -1
var _reveal_done := false
var _play_accum := 0.0          # secondi di gioco non ancora aggiunti al totale
var _play_save_timer := 0.0
var _play_dirty := false
var _was_running := false

const NEWS_PAGE := 5            # pagina "Novità": si apre da "Vedi tutte", non ha una voce nella sidebar


func _ready() -> void:
	var th := Theme.new()
	th.default_font = B.regular()
	th.set_font("font", "TooltipLabel", B.bold())
	th.set_font_size("font_size", "TooltipLabel", 13)
	theme = th
	set_process(true)
	settings = SettingsScript.new()
	var legacy_dir := ProjectSettings.globalize_path("user://game")
	var default_dir := ProjectSettings.globalize_path("user://games/JumpInTheNight")
	if FileAccess.file_exists(legacy_dir + "/version.txt"):
		default_dir = legacy_dir  # installazione fatta con le versioni precedenti del launcher
	settings.load_settings(default_dir)
	M.set_enabled(settings.animations)

	_setup_window()

	for c in get_children():
		c.queue_free()
	add_child(window_keeper)
	window_keeper.compact_changed.connect(_on_compact_changed)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# un solo gestore delle richieste a GitHub, condiviso da gioco, notizie e aggiornamenti
	github = GitHub.new()
	github.name = "GitHub"
	add_child(github)

	_build_background()
	_build_layout()
	_build_overlays()

	core = Core.new()
	core.name = "Core"
	add_child(core)
	core.setup(settings, github)
	core.state_changed.connect(_on_state_changed)
	core.progress.connect(_on_progress)
	core.speeds.connect(_on_speeds)
	core.graph_sample.connect(_on_graph_sample)
	core.release_loaded.connect(_on_release_loaded)
	core.release_failed.connect(_on_release_failed)
	core.game_started.connect(_on_game_started)
	core.game_exited.connect(_on_game_exited)
	core.news_loaded.connect(_on_news_loaded)
	core.news_failed.connect(_on_news_failed)
	core.verify_finished.connect(_on_verify_finished)
	core.disk_space_low.connect(func(msg: String): toasts.error(msg))

	_setup_updater()

	show_page(0, false, false)
	_on_compact_changed(window_keeper.compact)
	_build_splash()
	_refresh_static_info()
	# notizie: subito quelle salvate l'ultima volta (anche offline), poi quelle nuove da GitHub
	var cached_news: Array = core.load_news_cache()
	news_page.set_releases(cached_news, core.installed_version() if core.is_installed() else "")
	if not cached_news.is_empty():
		_show_home_news(cached_news)
	core.start()
	_fetch_news(true)
	_setup_home_refresh()


func _setup_window() -> void:
	var w := get_window()
	w.title = "Jump in the Night Launcher"
	w.min_size = Vector2i(1024, 620)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	w.borderless = true
	w.unresizable = false
	w.content_scale_factor = settings.ui_scale
	w.content_scale_size = Vector2i.ZERO
	# posizione, monitor, dimensione, massimizzata e modalità compatta: vedi window_keeper.gd
	window_keeper = WindowKeeper.new()
	window_keeper.name = "WindowKeeper"
	window_keeper.setup(w, settings)
	window_keeper.restore()


func _process(delta: float) -> void:
	if core == null or settings == null:
		return
	var running: bool = core.game_running()
	if running:
		_play_accum += delta
		var whole := int(_play_accum)
		if whole >= 1:
			_play_accum -= float(whole)
			settings.total_play_seconds += whole
			_play_dirty = true
			_refresh_playtime()
		# si salva ogni 30 secondi (e quando il gioco si chiude), non a ogni secondo
		_play_save_timer += delta
		if _play_save_timer >= 30.0:
			_play_save_timer = 0.0
			_flush_playtime()
	elif _was_running:
		_flush_playtime()
	_was_running = running


func _flush_playtime() -> void:
	if _play_dirty:
		_play_dirty = false
		settings.save()


# aggiorna il tempo di gioco ovunque venga mostrato (Home, Libreria, sidebar)
func _refresh_playtime() -> void:
	library.set_play_statistics(settings.total_play_seconds, settings.last_game_launch)
	home.set_playtime(settings.total_play_seconds)
	sidebar.set_playtime(settings.total_play_seconds)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_window_size()


func _save_window_size() -> void:
	if settings == null or core == null:
		return
	if window_keeper != null:
		window_keeper.capture()
	settings.save()   # salva sempre: contiene anche il tempo di gioco


func _exit_tree() -> void:
	_save_window_size()


# ================================================================ SFONDO

func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = P.BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# alone rosso in alto a destra, dietro il banner
	var g1 := B.glow(Color(0.45, 0.16, 0.95, 0.26), Vector2(0.5, 0.5), 0.5)
	add_child(g1)
	g1.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	g1.offset_left = -700
	g1.offset_top = -360
	g1.offset_right = 300
	g1.offset_bottom = 420
	M.breathe(g1, 0.55, 1.0, 6.0)

	var g2 := B.glow(Color(0.32, 0.10, 0.75, 0.20), Vector2(0.5, 0.5), 0.5)
	add_child(g2)
	g2.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	g2.offset_left = -300
	g2.offset_top = -400
	g2.offset_right = 600
	g2.offset_bottom = 300

	# linee sottili diagonali per la profondità
	var lines := Control.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lines)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 5:
		var c := ColorRect.new()
		c.color = Color(0.66, 0.45, 1.0, 0.045 - float(i) * 0.006)
		c.size = Vector2(900, 1)
		c.position = Vector2(380 + i * 40, 120 + i * 150)
		c.rotation_degrees = -24.0
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(c)

	home_art = Control.new()
	home_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(home_art)
	home_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_art.offset_left = P.SIDEBAR_W
	var art := B.texture("res://assets/images/hero.jpg")   # stesso scatto delle notizie
	var window_clip := Control.new()
	window_clip.clip_contents = true
	window_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_art.add_child(window_clip)
	window_clip.anchor_right = 1.0
	window_clip.anchor_bottom = 0.70
	window_clip.add_child(art)
	# allineata in alto (testa e mano restano intere) e spostata a sinistra del riquadro notizie
	art.anchor_right = 1.0
	art.offset_left = -140
	art.offset_bottom = 754
	home_art.clip_contents = true
	# sfumature: a sinistra per leggere logo e testi, in basso per fondersi con il fondo
	var side := B.gradient(Color(P.BG, 0.88), Color(P.BG, 0.0), Vector2(0.0, 0.5), Vector2(0.55, 0.5))
	home_art.add_child(side)
	side.anchor_right = 1.0
	side.anchor_bottom = 0.70
	var fade := B.gradient(Color(P.BG, 0.0), P.BG, Vector2(0.5, 0.0), Vector2(0.5, 1.0))
	home_art.add_child(fade)
	fade.anchor_top = 0.46
	fade.anchor_right = 1.0
	fade.anchor_bottom = 0.701
	lib_dim = ColorRect.new()
	lib_dim.color = Color(P.BG, 0.62)
	lib_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_art.add_child(lib_dim)
	lib_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ================================================================ STRUTTURA

var _pages_holder: Control


func _build_layout() -> void:
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layout_root = root

	sidebar = Sidebar.new()
	root.add_child(sidebar)
	sidebar.page_selected.connect(func(i): show_page(i))

	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 0)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(main)
	var topbar := _build_topbar()
	topbar.z_index = 10
	main.add_child(topbar)

	var pages_holder := Control.new()
	pages_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pages_holder = pages_holder
	pages_holder.clip_contents = true
	main.add_child(pages_holder)

	home = HomePage.new()
	library = LibraryPage.new()
	downloads = DownloadsPage.new()
	updates_page = UpdatesPage.new()
	settings_page = SettingsPage.new()
	release_image = preload("res://scripts/core/release_image.gd").new()
	add_child(release_image)
	news_page = preload("res://scripts/ui/game_news_page.gd").new()
	news_page.release_image = release_image
	launcher_news = LauncherNews.new()
	launcher_news.github = github
	notizie = NotiziePage.new()
	guide = GuidePage.new()
	pages = [home, library, downloads, updates_page, settings_page, news_page, launcher_news, notizie, guide]
	launcher_patch = preload("res://scripts/ui/launcher_patch_page.gd").new()
	pages.append(launcher_patch)
	# al posto 1 c'è la griglia; la scheda del gioco e la pagina del negozio vanno in coda
	library_grid = preload("res://scripts/ui/library_grid.gd").new()
	library_grid.detail = library
	store = preload("res://scripts/ui/store_page.gd").new()
	pages[1] = library_grid
	pages.append(library)
	pages.append(store)
	for p in pages:
		pages_holder.add_child(p)
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		p.visible = false

	home.action_pressed.connect(_on_primary_action)
	home.check_pressed.connect(_on_check)
	home.open_release_pressed.connect(func(): show_page(NEWS_PAGE))
	home.open_folder_pressed.connect(func(): core.open_install_folder())
	home.library_pressed.connect(func(): show_page(1))
	home.launcher_news_pressed.connect(func(): show_page(LAUNCHER_NEWS))
	home.guide_pressed.connect(func(): show_page(GUIDE))
	guide.back_pressed.connect(_go_back)
	guide.library_pressed.connect(func(): show_page(1))
	notizie.read_pressed.connect(func(tag: String):
		news_page.open_release(tag)
		show_page(NEWS_PAGE))

	library.action_pressed.connect(_on_primary_action)
	library.open_folder_pressed.connect(func(): core.open_install_folder())
	library.uninstall_pressed.connect(_on_uninstall)
	library.verify_pressed.connect(_on_verify)
	library.favorite_changed.connect(_on_favorite_changed)
	library.favorite = settings.favorite
	library.refresh_favorite()
	library.back_pressed.connect(func(): show_page(1))
	library_grid.open_pressed.connect(func(): show_page(pages.find(library)))
	library_grid.store_pressed.connect(func(): show_page(pages.find(store)))
	home.game_pressed.connect(func(): show_page(pages.find(store)))
	store.back_pressed.connect(func(): show_page(0))
	store.library_pressed.connect(func(): show_page(1))
	store.news_pressed.connect(func(): show_page(NOTIZIE))
	store.guide_pressed.connect(func(): show_page(GUIDE))
	store.add_pressed.connect(func():
		settings.in_library = true
		settings.save()
		_sync_library())

	# vista compatta: sta sopra al layout completo e compare solo in modalità compatta
	compact = CompactView.new()
	add_child(compact)
	compact.visible = false
	compact.action_pressed.connect(_on_primary_action)
	compact.expand_pressed.connect(func(): window_keeper.set_compact(false))
	compact.minimize_pressed.connect(func(): get_window().mode = Window.MODE_MINIMIZED)
	compact.close_pressed.connect(func(): get_tree().quit())
	compact.drag_input.connect(func(e): window_keeper.handle_drag_input(e))

	downloads.pause_pressed.connect(func(): core.toggle_pause())
	downloads.cancel_pressed.connect(_on_cancel_download)
	downloads.check_pressed.connect(_on_check)

	updates_page.check_pressed.connect(func(): updater.check(false))
	updates_page.download_pressed.connect(func(): updater.download())
	updates_page.install_pressed.connect(func(): updater.install_and_restart())
	updates_page.cancel_pressed.connect(func(): updater.cancel_download())
	updates_page.release_page_pressed.connect(func(): updater.open_release_page())
	updates_page.auto_check_changed.connect(_on_launcher_auto_check)

	updates_page.all_news_pressed.connect(func(): show_page(LAUNCHER_NEWS))
	launcher_news.back_pressed.connect(func(): show_page(3))
	launcher_news.read_release.connect(func(tag: String):
		launcher_patch.set_releases(launcher_news._releases, Updater.VERSION)
		launcher_patch.open_release(tag)
		show_page(pages.find(launcher_patch)))
	launcher_patch.back_pressed.connect(func(): show_page(LAUNCHER_NEWS))
	news_page.back_pressed.connect(func(): show_page(NOTIZIE))
	news_page.refresh_pressed.connect(func(): _fetch_news(true))

	settings_page.change_folder_pressed.connect(_on_change_folder)
	settings_page.open_folder_pressed.connect(func(): core.open_install_folder())
	settings_page.check_pressed.connect(_on_check)
	settings_page.github_pressed.connect(func(): core.open_project_github())
	settings_page.autostart_changed.connect(_on_autostart)
	settings_page.updates_changed.connect(_on_updates)
	settings_page.close_on_launch_changed.connect(_on_close_on_launch)
	settings_page.animations_changed.connect(_on_animations)
	settings_page.splash_changed.connect(_on_splash_setting)
	settings_page.scale_changed.connect(_on_scale)


# barra superiore trasparente: si trascina la finestra e si riduce/chiude
func _build_topbar() -> Control:
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 46)
	var drag := Control.new()
	drag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	drag.mouse_filter = Control.MOUSE_FILTER_STOP
	drag.gui_input.connect(_on_topbar_input)
	bar.add_child(drag)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 18)
	bar.add_child(tabs)
	tabs.position = Vector2(30, 8)
	for spec in [["Scopri", 0], ["Notizie", NOTIZIE]]:
		var tab := Button.new()
		tab.text = spec[0]
		tab.focus_mode = Control.FOCUS_NONE
		B.style_text(tab, 17)
		var line := ColorRect.new()
		line.color = P.ACC
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		line.offset_top = -3
		var target: int = spec[1]
		tab.pressed.connect(func(): show_page(target))
		tabs.add_child(tab)
		_tabs.append(tab)

	var right := HBoxContainer.new()
	right.name = "WindowButtons"
	right.add_theme_constant_override("separation", 6)
	bar.add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -140
	right.offset_top = 10
	right.offset_right = -14
	right.offset_bottom = 40
	for spec in [["minimize", "Riduci a icona"], ["maximize", "Massimizza / Ripristina"], ["close", "Chiudi launcher"]]:
		var b := B.window_button(spec[0], spec[0] == "close")
		b.tooltip_text = spec[1]
		if spec[0] == "minimize":
			b.pressed.connect(func(): get_window().mode = Window.MODE_MINIMIZED)
		elif spec[0] == "maximize":
			b.pressed.connect(func(): window_keeper.toggle_maximize())
		else:
			b.pressed.connect(func(): get_tree().quit())
		right.add_child(b)
	return bar


# trascinamento della finestra, doppio clic per massimizzare e snap ai bordi: vedi window_keeper.gd
func _on_topbar_input(event: InputEvent) -> void:
	window_keeper.handle_drag_input(event)


# Ctrl+M: modalità compatta / vista completa
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed and event.keycode == KEY_M:
		get_viewport().set_input_as_handled()
		window_keeper.set_compact(not window_keeper.compact)


func _on_compact_changed(on: bool) -> void:
	_layout_root.visible = not on
	compact.visible = on
	toasts.enabled = not on    # nella vista compatta gli avvisi coprirebbero il pulsante
	if on:
		dialog.close()
		_refresh_compact()


func _build_overlays() -> void:
	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.use_native_dialog = true
	file_dialog.title = "Scegli la cartella"
	file_dialog.dir_selected.connect(_on_folder_selected)
	add_child(file_dialog)

	dialog = InstallDialog.new()
	add_child(dialog)
	dialog.browse_pressed.connect(func(): _pick_folder(func(dir): dialog.set_root(dir)))
	dialog.cancel_pressed.connect(func(): dialog.close())
	dialog.install_pressed.connect(_on_dialog_install)
	dialog.root_edited.connect(_on_dialog_root_edited)

	crash_dialog = CrashDialog.new()
	add_child(crash_dialog)
	crash_dialog.logs_pressed.connect(func(): OS.shell_open(GameMonitor.logs_dir()))
	crash_dialog.report_pressed.connect(_on_crash_report)
	crash_dialog.copy_pressed.connect(func(): DisplayServer.clipboard_set(GameMonitor.clipboard_text(_last_crash)))

	toasts = Toast.new()
	toasts.attach(self)


# ================================================================ NAVIGAZIONE

func show_page(index: int, animate: bool = true, record: bool = true) -> void:
	_pages_holder.clip_contents = pages[index] != updates_page and pages[index] != launcher_news
	if record and index != current_page:
		_page_history.append(current_page)
		if _page_history.size() > 20:
			_page_history.pop_front()
	var direction := 1 if index >= current_page else -1
	current_page = index
	for i in pages.size():
		var page := pages[i]
		var on := i == index
		if on and not page.visible:
			page.visible = true
			if animate:
				M.page_in(page, direction)
			else:
				page.modulate.a = 1.0
				page.position = Vector2.ZERO
		elif not on:
			page.visible = false
	# la pagina Novità è un'estensione della Home: nella sidebar resta evidenziata la Home
	sidebar.set_active(0 if index == NEWS_PAGE or index == NOTIZIE or index == GUIDE else (3 if index == LAUNCHER_NEWS or pages[index] == launcher_patch else (1 if pages[index] == library else (0 if pages[index] == store else index))), animate)
	home_art.visible = pages[index] == library or index == 1   # Libreria (la Home ha il suo slider)
	for i in _tabs.size():
		_tabs[i].get_parent().visible = index == 0 or index == NOTIZIE
		_tabs[i].modulate = Color.WHITE if (i == 1) == (index == NOTIZIE) else Color(1, 1, 1, 0.55)
		_tabs[i].get_child(0).visible = (i == 1) == (index == NOTIZIE)
	lib_dim.visible = pages[index] == library or index == 1
	if index == 1 or pages[index] == store:
		_sync_library()
	if index == LAUNCHER_NEWS:
		launcher_news.fetch()
	# aprendo Aggiornamenti si cerca una nuova release (entro 5 minuti si usa la cache)
	if index == 3 and updater != null and not updater.state in [Updater.State.DOWNLOADING, Updater.State.READY]:
		updater.check(true)
	if index == 4:
		_refresh_settings_page()
	elif index == NEWS_PAGE:
		news_page.set_installed(core.installed_version() if core.is_installed() else "")
		_fetch_news(false)


func _go_back() -> void:
	if _page_history.is_empty():
		show_page(0, true, false)
		return
	var previous: int = _page_history.pop_back()
	show_page(previous, true, false)


# ================================================================ NOTIZIE

# La Home segue le release di GitHub: controllo all'avvio e poi ogni 10 minuti
const HOME_REFRESH := 600


func _setup_home_refresh() -> void:
	_fetch_launcher_release(true)
	var timer := Timer.new()
	timer.wait_time = HOME_REFRESH + 5
	timer.autostart = true
	timer.timeout.connect(_on_home_refresh)
	add_child(timer)


func _on_home_refresh() -> void:
	_fetch_launcher_release(false)
	if settings.launcher_auto_check and not updater.has_update():
		updater.check(true)
	if core.is_busy() or core.is_paused() or core.game_running():
		return
	_fetch_news(false)
	if settings.check_updates_on_start:
		core.check_for_updates(false)


func _fetch_launcher_release(force: bool) -> void:
	github.fetch(Updater.releases_url(), _on_home_launcher_release, HOME_REFRESH, force)


func _on_home_launcher_release(res: Dictionary) -> void:
	if not res["data"] is Array:
		return
	var r: Dictionary = GitHub.latest_release(res["data"])
	if r.is_empty():
		return
	home.set_launcher_release(str(r.get("tag_name", "")), str(r.get("body", "")),
			NewsPage.format_date(str(r.get("published_at", ""))))


func _fetch_news(force: bool) -> void:
	if core == null or core.news_loading:
		return
	core.fetch_news(force)
	if core.news_loading:
		news_page.set_loading(true)


func _on_news_loaded(releases: Array) -> void:
	news_page.set_loading(false)
	news_page.set_releases(releases, core.installed_version() if core.is_installed() else "")
	news_page.set_status(core.news_status, core.news_status_color)
	if not releases.is_empty():
		_show_home_news(releases)


func _show_home_news(releases: Array) -> void:
	var a: Dictionary = releases[0]
	release_image.fetch(a, home.set_news_image)
	release_image.fetch(a, notizie.set_image)
	notizie.set_releases(releases)
	store.set_releases(releases)
	home.set_news_date(NewsPage.format_date(str(a.get("date", ""))))
	home.set_news(str(a.get("name", a.get("tag", ""))), str(a.get("body", "")))
	home.set_version_tag(str(a.get("tag", "")))
	notizie.set_news(str(a.get("name", a.get("tag", ""))), home._plain(str(a.get("body", ""))), NewsPage.format_date(str(a.get("date", ""))))


func _on_news_failed(reason: String) -> void:
	news_page.set_loading(false)
	if news_page.has_releases():
		news_page.set_status("Offline · mostro le ultime novità salvate", P.WARNING)
	else:
		news_page.set_status(reason, P.ERROR)
		news_page.show_message("Impossibile caricare le novità", reason)


# ================================================================ AZIONI PRINCIPALI

func _on_primary_action() -> void:
	if core.wants_install_dialog():
		if window_keeper.compact:
			window_keeper.set_compact(false)   # la finestra di installazione non ci sta nella vista compatta
		_open_install_dialog()
	else:
		core.primary_action()


func _on_check() -> void:
	if core.is_busy():
		return
	toasts.info("Controllo delle release GitHub...")
	core.check_for_updates()


# Verifica e ripara (Libreria)
func _on_verify() -> void:
	if core.is_busy():
		return
	if core.game_running():
		toasts.error("Chiudi il gioco prima di controllare i file.")
		return
	toasts.info("Controllo dei file del gioco...")
	core.verify_installation()


func _on_verify_finished(result: Dictionary) -> void:
	var msg := str(result.get("message", ""))
	if result.get("repairing", false):
		toasts.info(msg)
	elif result.get("ok", false):
		toasts.success(msg)
	else:
		toasts.error(msg)


func _on_cancel_download() -> void:
	core.cancel_download()
	toasts.info("Download annullato")


func _on_uninstall() -> void:
	if core.state == Core.State.DOWNLOADING or core.state == Core.State.EXTRACTING:
		return
	if not _uninstall_confirm:
		_uninstall_confirm = true
		library.set_uninstall_confirm(true)
		toasts.error("Premi di nuovo «Conferma» per disinstallare il gioco.")
		var timer := get_tree().create_timer(4.0)
		timer.timeout.connect(func():
			_uninstall_confirm = false
			if is_instance_valid(library):
				library.set_uninstall_confirm(false))
		return
	_uninstall_confirm = false
	library.set_uninstall_confirm(false)
	core.uninstall()
	toasts.success("Gioco disinstallato.")


func _on_favorite_changed(value: bool) -> void:
	settings.favorite = value
	settings.save()
	library.favorite = value
	toasts.info("Aggiunto ai preferiti" if value else "Rimosso dai preferiti")




# ================================================================ IMPOSTAZIONI

func _on_change_folder() -> void:
	if core.is_installed() or core.is_busy():
		return
	_pick_folder(_on_settings_folder_picked)


func _on_autostart(on: bool) -> void:
	if not settings.set_autostart(on):
		settings_page.reset_autostart(settings.autostart_enabled())
		settings_page.note("Impossibile modificare l'avvio automatico (funziona solo nel launcher esportato su Windows).", true)
		return
	settings_page.note("Avvio con Windows %s." % ("attivato" if on else "disattivato"))


func _on_updates(on: bool) -> void:
	settings.check_updates_on_start = on
	_save_settings("Preferenza aggiornamenti salvata.")


func _on_close_on_launch(on: bool) -> void:
	settings.close_on_game_start = on
	_save_settings("Il launcher %s all'avvio del gioco." % ("si chiuderà" if on else "resterà aperto"))


func _on_animations(on: bool) -> void:
	settings.animations = on
	M.set_enabled(on)
	_save_settings("Animazioni %s." % ("attivate" if on else "disattivate"))


func _on_splash_setting(on: bool) -> void:
	settings.splash_enabled = on
	_save_settings("Schermata iniziale %s." % ("attivata" if on else "disattivata"))


func _on_scale(index: float) -> void:
	settings.ui_scale = index
	get_window().content_scale_factor = index
	_save_settings("Scala dell'interfaccia: %d%%." % int(round(index * 100.0)))


func _save_settings(message: String = "") -> void:
	if not settings.save():
		settings_page.note("Impossibile salvare le impostazioni.", true)
	elif message != "":
		settings_page.note(message)


func _refresh_settings_page() -> void:
	settings_page.set_path(core.install_dir)
	var busy: bool = core.is_busy() or core.is_paused()
	var locked: bool = core.is_installed() or busy
	settings_page.set_change_enabled(not locked, "Disinstalla il gioco per cambiare cartella." if locked else "")
	settings_page.set_values(settings.autostart_enabled(), settings.autostart_supported(), settings.check_updates_on_start, settings.animations, settings.ui_scale, settings.close_on_game_start, settings.splash_enabled)


# ================================================================ CARTELLE

func _pick_folder(callback: Callable) -> void:
	_dir_callback = callback
	file_dialog.popup_centered_ratio(0.6)


func _on_folder_selected(dir: String) -> void:
	if _dir_callback.is_valid():
		_dir_callback.call(dir)


func _on_settings_folder_picked(dir: String) -> void:
	if not core.apply_install_dir(core.install_dir_from_root(dir)):
		settings_page.note("Non riesco a creare la cartella scelta. Prova con un'altra posizione.", true)
		return
	settings_page.set_path(core.install_dir)
	settings_page.note("Cartella di installazione aggiornata.")
	_refresh_static_info()
	toasts.success("Cartella aggiornata")


func _on_dialog_root_edited(root: String) -> void:
	if root.strip_edges() == "":
		dialog.set_space("", true)
		return
	var report: Dictionary = core.space_report(core.install_dir_from_root(root.strip_edges()))
	if not report["known"]:
		dialog.set_space("", true)
	else:
		dialog.set_space(str(report["text"]), report["ok"])


func _open_install_dialog() -> void:
	dialog.set_options(settings.check_updates_on_start, settings.create_shortcut)
	dialog.open(core.root_of_install_dir(core.install_dir))


func _on_dialog_install(root: String, check_updates: bool, shortcut: bool) -> void:
	if root == "":
		dialog.set_error("Scegli una cartella valida.")
		return
	var space: Dictionary = core.space_report(core.install_dir_from_root(root))
	if not space["ok"]:
		dialog.set_error("Spazio insufficiente: scegli un'altra cartella o libera spazio sul disco.")
		dialog.set_space(str(space["text"]), false)
		return
	if not core.apply_install_dir(core.install_dir_from_root(root)):
		dialog.set_error("Non riesco a creare questa cartella. Scegline un'altra.")
		return
	settings.check_updates_on_start = check_updates
	settings.create_shortcut = shortcut
	settings.save()
	dialog.close()
	_refresh_settings_page()
	core.start_download()


# ================================================================ AGGIORNAMENTI DALL'ESTERNO

func _on_state_changed(new_state: int, message: String, button_text: String, enabled: bool) -> void:
	var changed := new_state != _last_state
	_last_state = new_state
	var info := _status_info()
	var action_label := button_text
	var icon_kind := "play"
	match button_text:
		"PLAY":
			action_label = "GIOCA"
			icon_kind = "play"
		"INSTALLA":
			action_label = "INSTALLA"
			icon_kind = "download"
		"AGGIORNA":
			action_label = "AGGIORNA"
			icon_kind = "download"
		"RIPRENDI":
			action_label = "RIPRENDI"
			icon_kind = "download"
		"RIPROVA":
			action_label = "RIPROVA"
			icon_kind = "refresh"
		"ATTENDERE":
			action_label = "ATTENDERE"
			icon_kind = "refresh"
		"INSTALLAZIONE...":
			action_label = "INSTALLAZIONE"
			icon_kind = "download"
		"DOWNLOAD...":
			action_label = "DOWNLOAD"
			icon_kind = "download"
		"VERIFICA...":
			action_label = "VERIFICA"
			icon_kind = "refresh"

	home.set_action(action_label, icon_kind, enabled)
	library.set_actions(action_label, enabled, DirAccess.dir_exists_absolute(core.install_dir), core.is_installed() and not core.is_busy())
	home.set_state(str(info[0]), info[1], "Versione: %s" % (core.installed_version() if core.is_installed() else "non installata"))
	library.set_status(str(info[0]), info[1])
	library.installed = core.is_installed()
	library.apply_filter()
	library.set_details(
		core.installed_version() if core.is_installed() else "Non installato",
		core.latest_version if core.latest_version != "" else "-",
		_core_size(),
		core.install_dir
	)
	sidebar.set_status(str(info[0]), info[1])
	compact.set_state(str(info[0]), info[1], "v%s" % core.installed_version() if core.is_installed() else "")
	compact.set_action(action_label, icon_kind, enabled)
	compact.set_message(message)
	if splash != null and is_instance_valid(splash) and new_state != Core.State.CHECKING:
		splash.finish(_splash_message(new_state, message))

	var active: bool = new_state == Core.State.DOWNLOADING or new_state == Core.State.EXTRACTING or core.is_paused()
	downloads.set_active(active)
	compact.set_active(active)
	downloads.set_pause_state(core.is_paused(), new_state == Core.State.DOWNLOADING or core.is_paused())
	sidebar.set_download_badge(active)
	_refresh_download_card(new_state, message)
	_refresh_settings_page()
	_update_recent()

	if changed and _reveal_done:
		match new_state:
			Core.State.READY:
				if button_text == "PLAY" and core.is_installed() and not (message.begins_with("Tutti i file") or message.begins_with("Riparazione")):
					toasts.success("Gioco pronto · versione %s" % core.installed_version())
			Core.State.NEEDS_UPDATE:
				if core.is_paused():
					toasts.info("Download in pausa. Puoi riprenderlo quando vuoi.")
				elif message.begins_with("Nuova versione"):
					toasts.info(message)
			Core.State.ERROR:
				toasts.error(message)
			Core.State.EXTRACTING:
				if not core.is_verifying():
					toasts.info("Verifica e installazione in corso...")
	_reveal_done = true


func _refresh_download_card(new_state: int, message: String) -> void:
	match new_state:
		Core.State.CHECKING:
			home.set_download("Controllo degli aggiornamenti...", "", 0.0)
			downloads.set_stage("Verifica", P.MUTED)
			downloads.set_progress(0.0, "Controllo degli aggiornamenti...", "")
		Core.State.DOWNLOADING:
			home.set_download("Download in corso", "", 0.0)
			downloads.set_stage("Download", P.ACC_LIGHT)
		Core.State.EXTRACTING:
			if core.is_verifying():
				home.set_download("Controllo dei file", "Verifica SHA-256", 0.0)
				downloads.set_stage("Verifica", P.WARNING)
			else:
				home.set_download("Installazione in corso", "Verifica SHA-256 e file", 100.0)
				downloads.set_stage("Installazione", P.WARNING)
				downloads.set_progress(100.0, "Verifica e installazione in corso...", "")
		Core.State.NEEDS_UPDATE:
			if core.is_paused():
				home.set_download("Download in pausa", "Riprendi dalla pagina Download", 0.0)
				downloads.set_stage("In pausa", P.WARNING)
				downloads.set_pause_state(true, true)
			else:
				home.set_download("Nessun download in corso", message, 0.0)
				downloads.set_stage("Pronto", P.MUTED)
		Core.State.READY:
			home.set_download("Gioco aggiornato", message, 100.0)
			downloads.set_stage("Completato", P.SUCCESS)
		Core.State.ERROR:
			home.set_download("Operazione non riuscita", message, 0.0)
			downloads.set_stage("Errore", P.ERROR)
			downloads.set_progress(0.0, message, "")


func _on_progress(percent: float, status: String, size_text: String) -> void:
	downloads.set_progress(percent, status, size_text)
	home.set_download(status, size_text, percent)
	compact.set_progress(percent, status, size_text)


func _on_speeds(dl: String, rd: String, wr: String) -> void:
	downloads.set_speeds(dl, rd, wr)


func _on_graph_sample(dl: float, rd: float, wr: float) -> void:
	if dl < 0.0:
		downloads.clear_graphs()
		return
	downloads.push_graphs(dl, rd, wr)


func _on_release_loaded(version: String, title: String, body: String) -> void:
	var installed: bool = core.is_installed()
	var pill := "Aggiornamento"
	var pill_color := P.ACC_SOFT
	if not installed:
		pill = "Nuovo"
		pill_color = P.SUCCESS
	elif core.installed_version() == version:
		pill = "Aggiornato"
		pill_color = P.SUCCESS
	home.set_update(
		"Aggiornamenti · %s" % (version if version != "" else "--"),
		"Ultima release disponibile: %s. %s" % [version, title] if title != "" else "Ultima release disponibile: %s." % version,
		pill,
		pill_color
	)
	home.set_news(title if title != "" else "Jump in the Night %s" % version, _shorten(body, 320))
	_refresh_static_info()


func _on_release_failed(reason: String) -> void:
	home.set_update("Aggiornamenti", reason, "Offline", P.WARNING)


func _on_game_started() -> void:
	settings.last_game_launch = int(Time.get_unix_time_from_system())
	settings.save()
	_refresh_playtime()
	toasts.success("Jump in the Night avviato.")
	library.set_status("Gioco avviato", P.SUCCESS)
	sidebar.set_status("Gioco avviato", P.SUCCESS)
	compact.set_state("Gioco avviato", P.SUCCESS, "v%s" % core.installed_version() if core.is_installed() else "")
	_update_recent()
	if settings.close_on_game_start:
		get_tree().create_timer(0.35).timeout.connect(func(): get_tree().quit())


# Il gioco si è chiuso: si registra la sessione e, se il codice di uscita non è 0, si avvisa l'utente.
func _on_game_exited(code: int, duration: int, start_unix: int) -> void:
	_refresh_status_everywhere()
	var res := GameMonitor.record_exit({
		"code": code,
		"duration": duration,
		"start_unix": start_unix,
		"version": core.installed_version() if core.is_installed() else "",
		"install_dir": core.install_dir,
		"launcher_version": Core.LAUNCHER_VERSION,
	})
	if not res["abnormal"]:
		return
	_last_crash = res
	if window_keeper.compact:
		window_keeper.set_compact(false)    # la finestra del crash non ci sta nella vista compatta
	var w := get_window()
	if w.mode == Window.MODE_MINIMIZED:
		w.mode = Window.MODE_WINDOWED
	w.request_attention()
	w.move_to_foreground()
	crash_dialog.open(res)


# "Segnala il problema": pagina GitHub già compilata + cartella con il rapporto da allegare
func _on_crash_report() -> void:
	OS.shell_open(GameMonitor.issue_url(Core.OWNER, Core.REPO, _last_crash))
	OS.shell_open(GameMonitor.logs_dir())
	crash_dialog.dismiss()


# stato (testo + colore) ricalcolato dallo stato attuale del nucleo
func _refresh_status_everywhere() -> void:
	var info := _status_info()
	var version: String = core.installed_version() if core.is_installed() else ""
	home.set_state(str(info[0]), info[1], "Versione: %s" % (version if version != "" else "non installata"))
	library.set_status(str(info[0]), info[1])
	sidebar.set_status(str(info[0]), info[1])
	compact.set_state(str(info[0]), info[1], "v%s" % version if version != "" else "")


func _refresh_compact() -> void:
	if core == null:
		return
	_refresh_status_everywhere()


func _refresh_static_info() -> void:
	_refresh_playtime()
	news_page.set_installed(core.installed_version() if core.is_installed() else "")
	home.set_paths(core.install_dir, core.latest_version if core.latest_version != "" else "--")
	settings_page.set_path(core.install_dir)
	library.set_details(
		core.installed_version() if core.is_installed() else "Non installato",
		core.latest_version if core.latest_version != "" else "-",
		_core_size(),
		core.install_dir
	)


func _update_recent() -> void:
	var h: Dictionary = core.recent_history()
	if h.is_empty():
		downloads.set_recent("", "Nessuna attività recente")
		return
	var secs := int(Time.get_unix_time_from_system() - float(h.get("time", 0)))
	downloads.set_recent("Jump in the Night %s" % str(h.get("version", "")), "Completato %s" % core.ago(secs))


func _core_size() -> String:
	if not core.is_installed():
		return "-"
	var bytes: int = core.installed_size()
	if bytes >= 1073741824:
		return "%.2f GB" % (bytes / 1073741824.0)
	return "%d MB" % int(bytes / 1048576.0)


# testo e colore dello stato mostrato nell'interfaccia
func _status_info() -> Array:
	match core.state:
		Core.State.CHECKING:
			return ["Controllo...", P.MUTED]
		Core.State.DOWNLOADING:
			return ["Download in corso", P.ACC_LIGHT]
		Core.State.EXTRACTING:
			if core.is_verifying():
				return ["Verifica file", P.WARNING]
			return ["Installazione", P.WARNING]
		Core.State.ERROR:
			return ["Errore", P.ERROR]
	if core.game_running():
		return ["In esecuzione", P.SUCCESS]
	if core.is_paused():
		return ["Download in pausa", P.WARNING]
	if core.is_installed():
		if core.state == Core.State.NEEDS_UPDATE:
			return ["Aggiornamento disponibile", P.ACC_SOFT]
		return ["Gioco installato", P.SUCCESS]
	return ["Gioco non installato", P.MUTED]


func _shorten(text: String, max_len: int) -> String:
	var t := text.strip_edges()
	if t.length() <= max_len:
		return t
	return t.substr(0, max_len).strip_edges() + "..."


# ================================================================ SCHERMATA INIZIALE

func _build_splash() -> void:
	if not settings.splash_enabled:
		return
	splash = SplashScreen.new()
	splash.set_animated(settings.animations)
	add_child(splash)    # ultimo figlio: sta sopra a tutto
	splash.finished.connect(func(): splash = null)


# frase mostrata sotto il logo quando il controllo è finito
func _splash_message(new_state: int, message: String) -> String:
	if new_state == Core.State.ERROR:
		return "Impossibile controllare gli aggiornamenti"
	if message.begins_with("Impossibile") or message.begins_with("Connessione"):
		return "Sei offline: continuo senza controllo"
	if message.begins_with("Controllo automatico"):
		return "Pronto"
	if message.begins_with("Nuova versione"):
		return "Aggiornamento disponibile"
	if message.begins_with("Ultima versione"):
		return "Pronto per l'installazione"
	if message.begins_with("Gioco aggiornato"):
		return "Tutto aggiornato"
	return "Pronto"


# ================================================================ AGGIORNAMENTO DEL LAUNCHER

func _setup_updater() -> void:
	updater = Updater.new()
	updater.name = "Updater"
	updater.github = github
	add_child(updater)
	updater.last_check_unix = settings.launcher_last_check
	updater.state_changed.connect(_on_updater_state)
	updater.progress.connect(updates_page.set_progress)
	updater.release_found.connect(updates_page.set_release)
	updates_page.set_can_self_update(updater.can_self_update())
	updates_page.set_auto_check(settings.launcher_auto_check)
	updates_page.set_last_check(_fmt_check_time(settings.launcher_last_check))
	# controllo automatico all'avvio, un attimo dopo che la finestra è comparsa
	if settings.launcher_auto_check:
		get_tree().create_timer(0.4).timeout.connect(func(): updater.check(true))


func _on_updater_state(new_state: int, message: String) -> void:
	updates_page.set_status(new_state, message)
	sidebar.set_update_badge(updater.has_update())
	if new_state == Updater.State.UP_TO_DATE or new_state == Updater.State.AVAILABLE or new_state == Updater.State.ERROR:
		if updater.last_check_unix > 0:
			settings.launcher_last_check = updater.last_check_unix
			settings.save()
			updates_page.set_last_check(_fmt_check_time(updater.last_check_unix))
	match new_state:
		Updater.State.AVAILABLE:
			if _toasted_version == updater.latest_version:
				return
			_toasted_version = updater.latest_version
			toasts.show_toast("Aggiornamento del launcher disponibile: %s. Aprilo dalla sezione Aggiornamenti." % updater.latest_version, "download", 6.0)
		Updater.State.UP_TO_DATE:
			if not updater._silent and updater.last_error == "":
				toasts.success("Il launcher è già aggiornato.")
		Updater.State.READY:
			toasts.success("Aggiornamento scaricato.")
		Updater.State.ERROR:
			if not updater._silent:
				toasts.error(message)


func _on_launcher_auto_check(on: bool) -> void:
	settings.launcher_auto_check = on
	_save_settings("Controllo automatico del launcher %s." % ("attivato" if on else "disattivato"))


func _fmt_check_time(unix: int) -> String:
	if unix <= 0:
		return "Mai"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%02d/%02d/%d %02d:%02d" % [d["day"], d["month"], d["year"], d["hour"], d["minute"]]


# chi ha già il gioco installato lo trova in libreria senza doverlo aggiungere
func _sync_library() -> void:
	if not settings.in_library and core.is_installed():
		settings.in_library = true
		settings.save()
	library_grid.added = settings.in_library
	library_grid.refresh()
	store.set_added(settings.in_library)
