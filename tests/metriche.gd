extends SceneTree
## Le stesse misure fatte sulle partite dei migliori giocatori di BGA, sulla nostra IA:
## godot --headless --path . -s tests/metriche.gd -- [giocatori] [partite] [forza]
func _init() -> void:
	Dati.prepara()
	var a := OS.get_cmdline_user_args()
	var ng := int(a[0]) if a.size() > 0 else 2
	var np := int(a[1]) if a.size() > 1 else 10
	var fz := int(a[2]) if a.size() > 2 else 3
	var ordine := {}
	var salv := {"zattera": 0, "nuoto": 0}
	var aff := {"mie": 0, "altrui": 0, "vuote": 0}
	var mang := {"mie": 0, "altrui": 0}
	var vinc := []
	var mosse_k := {}
	var turni_l := []
	var cause := {}
	var t0 := Time.get_ticks_msec()
	for g in np:
		var gioc := []
		var cols := ["rosso", "arancio", "giallo", "viola", "blu"]
		for i in ng:
			var cc := [cols[i]]
			if ng == 2:
				cc.append(cols[i + 2])
			gioc.append({"nome": "IA%d" % i, "tipo": "ia", "forza": fz, "colori": cc})
		var s := Motore.nuova({"giocatori": gioc, "rosso": ["serpente"], "verde": ["squalo"], "blu": ["kaiju"], "seme": 1000 + g})
		s["sim"] = true
		var cont := {}
		var guardia := 0
		while not s["fine"] and guardia < 6000:
			guardia += 1
			var d: Dictionary = s["dec"]
			var p: int = d.get("chi", -1)
			var o := IA.scegli(s)
			var prima := {}
			for x in s["avv"]:
				prima[x["id"]] = x["st"]
			if o.get("k", "") == "schiera":
				cont[p] = cont.get(p, 0) + 1
				var v: int = s["avv"][o["id"]]["v"]
				if not ordine.has(v):
					ordine[v] = []
				ordine[v].append(cont[p])
			if o.get("k", "") == "rimuovi":
				var su := Motore.avv_in(s, o["a"])
				var mio := false
				for x in su:
					if s["giocatori"][p]["colori"].has(x["col"]):
						mio = true
				if su.is_empty():
					aff["vuote"] += 1
				elif mio:
					aff["mie"] += 1
				else:
					aff["altrui"] += 1
			var turno: int = s["turno"]
			if d.get("k", "") == "azione":
				mosse_k[o.get("k", "?")] = mosse_k.get(o.get("k", "?"), 0) + 1
			var nlog: int = s["log"].size()
			Motore.scegli(s, o)
			for x in s["avv"]:
				var st0: String = prima[x["id"]]
				if x["st"] == "salvo" and st0 != "salvo":
					salv["zattera" if st0 == "zattera" else "nuoto"] += 1
				if st0 in ["isola", "acqua", "zattera"] and not (x["st"] in ["isola", "acqua", "zattera", "salvo"]):
					mang["mie" if s["giocatori"][turno]["colori"].has(x["col"]) else "altrui"] += 1
					var fase: String = d.get("k", "?")
					cause[fase] = cause.get(fase, 0) + 1
		turni_l.append(s["turni"])
		var pt: Array = Motore.punteggi(s)
		var w := 0
		for i in pt.size():
			if pt[i] > pt[w]:
				w = i
		vinc.append("%d/%d" % [Motore.salvati(s, w), pt[w]])
	var r := ""
	for v in [1, 2, 3, 4, 5]:
		var l: Array = ordine.get(v, [0])
		var m := 0.0
		for x in l:
			m += x
		r += " %d:%.1f" % [v, m / l.size()]
	print("ordine medio di schieramento per valore", r)
	print("vincitori salvati/punti ", vinc)
	print("salvati con zattera/nuoto ", salv)
	print("tessere tolte: con propri omini ", aff["mie"], " con omini altrui ", aff["altrui"], " vuote ", aff["vuote"])
	print("eliminati nel proprio turno: propri ", mang["mie"], " altrui ", mang["altrui"])
	print("turni ", turni_l, " scelte d'azione ", mosse_k, " morti per decisione ", cause)
	print("ms ", Time.get_ticks_msec() - t0)
	quit()
