extends SceneTree
## Carica tutti gli script: se uno non compila lo dice ed esce con errore.
func _init() -> void:
	var errori := 0
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			var sc = load("res://scripts/" + f)
			if sc == null or not sc.can_instantiate():
				printerr("NON COMPILA: ", f)
				errori += 1
	print("script controllati, errori: ", errori)
	quit(1 if errori else 0)
