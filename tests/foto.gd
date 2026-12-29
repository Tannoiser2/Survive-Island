extends SceneTree
## Schermate vere: xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tests/foto.gd -- scenario uscita.png
var main
var sc := ""
var out := ""
var n := 0
var scattata := false
var vicino := false

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	sc = a[0]
	out = a[1]
	if sc == "vicino3d":
		vicino = true
		sc = "gioco3d"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func salva() -> void:
	root.get_texture().get_image().save_png(out)
	print("FOTO ", out)
	scattata = true

func _process(_d: float) -> bool:
	n += 1
	# si disegna solo vicino alla foto (qui non c'è scheda grafica); serve --fixed-fps 60
	RenderingServer.render_loop_enabled = _conta > 30 or sc in ["menu", "imp", "regole", "regole5", "tutorial"] or (sc in ["gioco", "gioco3d"] and main.velocita == 1.0 and _conta > 0)
	if n == 5:
		match sc:
			"menu": main._menu()
			"imp": main._impostazioni()
			"regole": main._apri_regolamento()
			"regole5":
				main._apri_regolamento()
			"tutorial": main._avvia_tutorial()
			"gioco", "gioco3d", "fine", "schiera":
				main.posti[0]["tipo"] = 0
				main.posti[1]["tipo"] = 2
				main.posti[2]["tipo"] = 2
				main.posti[3]["tipo"] = 2
				main.posti[4]["tipo"] = 4
				main.opzioni_partita["visibili"] = true
				main._inizia_da_menu()
				main.velocita = 50.0
	if n > 5 and sc in ["gioco", "gioco3d", "fine"] and not main.s.is_empty():
		var s: Dictionary = main.s
		var d: Dictionary = s["dec"]
		if d.get("chi", -1) == 0 and main.coda_anim.is_empty() and main.attesa <= 0:
			var pronto := false
			if sc == "gioco" or sc == "gioco3d":
				pronto = d["k"] == "azione" and s["turni"] >= 5
			if not pronto:
				main._applica(IA.scegli(s), true)
			elif n % 10 == 0 and not scattata:
				main.velocita = 1.0
				if sc == "gioco3d" and not main.vista3d:
					main._cambia_vista()
				return false
		if sc == "fine" and s["fine"] and n % 20 == 0 and main.coda_anim.is_empty():
			main.velocita = 1.0
	var attendi := {"menu": 30, "imp": 30, "regole": 30, "tutorial": 60, "regole5": 30}
	if attendi.has(sc) and n == attendi[sc]:
		if sc == "regole5":
			for c in main.get_children():
				if c is Regolamento:
					c.pagina = 8
					c._mostra()
			return false
		salva()
	if sc == "regole5" and n == 45:
		salva()
	if sc in ["gioco", "gioco3d"] and not main.s.is_empty() and main.s["turni"] >= 5 and main.s["dec"].get("k", "") == "azione" and main.s["dec"].get("chi", -1) == 0 and main.coda_anim.is_empty() and main.velocita == 1.0:
		if not scattata:
			_conta += 1
			if vicino and _conta == 20 and main.mondo:
				main.mondo.dist = 6.5
				main.mondo.pitch = deg_to_rad(46)
				main.mondo.yaw = deg_to_rad(20)
				main.mondo.bersaglio = Vector3(-0.6, 0, 0.6)
				main.mondo._aggiorna_cam()
			if _conta == 50:
				salva()
	if sc == "fine" and not main.s.is_empty() and main.s["fine"] and main.coda_anim.is_empty():
		_conta += 1
		if _conta == 40 and not scattata:
			salva()
	if scattata or n > 20000:
		return true
	return false

var _conta := 0
