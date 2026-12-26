extends SceneTree
# Uso: godot --headless --path <progetto launcher> -s tools/make_patch.gd -- <cartella_vecchia> <cartella_nuova> <tag_vecchio> <cartella_uscita>
const Delta := preload("res://scripts/core/delta_patch.gd")

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() != 4:
		printerr("Servono: cartella_vecchia cartella_nuova tag_vecchio cartella_uscita")
		quit(1)
		return
	var out: String = a[3].path_join(Delta.asset_names(a[2])[0])
	DirAccess.make_dir_recursive_absolute(a[3])
	var err := Delta.make(a[0], a[1], out)
	if err != "":
		DirAccess.remove_absolute(out)
		printerr("ERRORE: " + err)
		quit(1)
		return
	var f := FileAccess.open(out, FileAccess.READ)
	print("Creata %s (%.2f MB)" % [out, f.get_length() / 1048576.0])
	quit(0)
