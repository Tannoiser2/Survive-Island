extends SceneTree
## Una partita intera con l'interfaccia vera e soli computer (veloce): controlla che nulla si rompa.
## Uso: godot --headless --path . -s tests/partita_ui.gd -- [posti] [3d]
var main
var n := 0
var t0 := 0
func _init() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		var a := OS.get_cmdline_user_args()
		var np := int(a[0]) if a.size() > 0 else 4
		for i in 5:
			main.posti[i]["tipo"] = 1 if i < np else 4
		main.opzioni_partita = {"rosso": 2, "verde": 2, "blu": 2, "piranha": true, "uova": true, "bff": true, "visibili": false}
		main._inizia_da_menu()
		main.velocita = 400.0
		if a.size() > 1 and a[1] == "3d":
			main._cambia_vista()
		t0 = Time.get_ticks_msec()
	if n > 3 and not main.s.is_empty():
		if main.s["fine"] and main.coda_anim.is_empty():
			print("FINE: ", main.s["motivo"], " punti ", main.s["punti"], " turni ", main.s["turni"], " eventi storia ", main.storia.size(), " ms ", Time.get_ticks_msec() - t0)
			main._avvia_replay()
			return true
	return n > 200000
