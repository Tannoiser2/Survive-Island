extends SceneTree
## Partite automatiche fra computer: controlla che il motore non si blocchi e misura i tempi.
## Uso: godot --headless --path . -s tests/sim.gd -- [partite] [giocatori] [forza]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 3
	var ng := int(args[1]) if args.size() > 1 else 4
	var forza := int(args[2]) if args.size() > 2 else 2
	var totale := 0
	for k in n:
		var cfg := {"giocatori": [], "rosso": ["serpente"], "verde": ["squalo"], "blu": ["kaiju"], "seme": 1000 + k * 17}
		if k % 3 == 1:
			cfg = {"giocatori": [], "rosso": ["serpente", "kraken"], "verde": ["squalo", "pterodattilo"], "blu": ["kaiju", "balena"], "piranha": true, "uova": true, "bff": true, "seme": 1000 + k * 17}
		elif k % 3 == 2:
			cfg = {"giocatori": [], "rosso": ["kraken"], "verde": ["pterodattilo"], "blu": ["balena"], "piranha": true, "uova": false, "seme": 1000 + k * 17}
		var cols := Dati.COLORI
		for i in ng:
			var c := [cols[i]]
			if ng == 2:
				c = [cols[i], cols[i + 2]]
			cfg["giocatori"].append({"nome": "IA%d" % (i + 1), "tipo": "ia", "forza": forza if i % 2 == 0 else 1, "colori": c})
		var t0 := Time.get_ticks_msec()
		var s := Motore.nuova(cfg)
		var passi := 0
		var rng := RandomNumberGenerator.new()
		rng.seed = k
		while not s["fine"] and passi < 4000:
			var o := IA.scegli(s, rng)
			if o.is_empty():
				push_error("nessuna opzione: " + str(s["dec"]))
				break
			Motore.scegli(s, o)
			s["anim"] = []
			passi += 1
		var dt := Time.get_ticks_msec() - t0
		totale += dt
		print("partita %d: %s turni=%d passi=%d vulcani=%d punti=%s salvati=%s %s (%d ms)" % [k, "FINE" if s["fine"] else "BLOCCATA", s["turni"], passi, s["vulcani"], str(s["punti"]), str(range(ng).map(func(i): return Motore.salvati(s, i))), s["motivo"], dt])
		if not s["fine"]:
			print(s["dec"], " coda ", s["coda"].slice(0, 4))
	print("tempo totale ", totale, " ms")
	quit()
