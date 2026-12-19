extends Node
func _ready() -> void:
	var L = load("res://launcher.tscn").instantiate()
	add_child(L)
	await get_tree().create_timer(2.5).timeout
	for i in 5:
		if L.has_method("show_page"):
			L.show_page(i, false)
		elif L.has_method("_on_page_selected"):
			L._on_page_selected(i)
		await get_tree().create_timer(1.2).timeout
		var img := get_viewport().get_texture().get_image()
		img.save_png("/home/claude/shots/p%d.png" % i)
	get_tree().quit()
