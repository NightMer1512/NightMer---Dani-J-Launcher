extends "res://scripts/ui/game_news_page.gd"
# Note complete di una versione del launcher, impaginate come la patch del gioco.


func _init() -> void:
	back_text = "←  Novità del launcher"
	product = "Launcher"
	show_picture = false


# via il titolo principale, le righe di separazione e le emoji dei titoli (ci sono le icone)
func _split(body: String, release_name: String) -> Dictionary:
	var lines := PackedStringArray()
	for line in body.replace("\r", "").split("\n"):
		var t := line.strip_edges()
		if t.begins_with("# ") or t == "---":
			continue
		if t.begins_with("#"):
			var level := t.length() - t.lstrip("#").length()
			var heading := t.lstrip("#").strip_edges()
			while heading != "" and (heading.unicode_at(0) >= 0x2100 or heading.unicode_at(0) <= 32):
				heading = heading.substr(1)
			line = "#".repeat(level) + " " + heading
		lines.append(line)
	return super._split("\n".join(lines), release_name)
