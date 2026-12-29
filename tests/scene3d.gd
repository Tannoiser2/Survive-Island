extends SceneTree
## Scene di prova ravvicinate per le animazioni 3D (voga, squalo che mangia, balena che rovescia, tessera che affonda):
## xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 --resolution 1280x720 -s tests/scene3d.gd -- /tmp/sc [scena]
var m: Mondo3D
var s: Dictionary
var f: Dictionary
var out := ""
var solo := ""
var n := 0
var passi := []        # [fotogramma, Callable]
var foto_da := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	solo = a[1] if a.size() > 1 else ""
	Dati.prepara()
	var cfg := {"giocatori": [{"nome": "A", "tipo": "ia", "colori": ["rosso"]}, {"nome": "B", "tipo": "ia", "colori": ["giallo"]},
		{"nome": "C", "tipo": "ia", "colori": ["viola"]}],
		"rosso": ["serpente", "kraken"], "verde": ["squalo", "pterodattilo"], "blu": ["kaiju", "balena"], "seme": 7}
	s = Motore.nuova(cfg)
	s["sim"] = true
	var guardia := 0
	while s["fase"] == "schieramento" or s["dec"].get("k", "") in ["schiera", "zattera", "posa_zattera"]:
		Motore.scegli(s, IA.scegli(s))
		guardia += 1
		if guardia > 400:
			break
	m = Mondo3D.new()
	m.size = Vector2(1280, 720)
	root.add_child(m)
	m.s = s


## Una casella di mare libera, lontana dall'isola, con un vicino di mare.
func _mare(k: int) -> int:
	var trovate := 0
	for c in Dati.N:
		if c in Dati.isola:
			continue
		var tutti_mare := true
		for v in Dati.vicini[c]:
			if v in Dati.isola:
				tutti_mare = false
		if tutti_mare and Dati.uv(c).y > 0.55 and Dati.uv(c).x > 0.2 and Dati.uv(c).x < 0.8:
			if trovate == k:
				return c
			trovate += 1
	return 0


func _vicino(c: int) -> int:
	for v in Dati.vicini[c]:
		if not (v in Dati.isola):
			return v
	return c


func _inquadra(c: int) -> void:
	m.bersaglio = m.a3d(Dati.uv(c))
	m.dist = 3.6
	m.pitch = deg_to_rad(42)
	m.yaw = deg_to_rad(15)
	m._aggiorna_cam()


func _nuova_foto() -> Dictionary:
	return Motore.foto(s)


func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		f = Motore.foto(s)
		m.mostra(f, true)
		_prepara()
	for p in passi:
		if p[0] == n:
			p[1].call()
	return n > foto_da + 10 and n > 10 and passi.is_empty() == false and n > passi[-1][0] + 10


func _scatta(nome: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [out, nome])


func _prepara() -> void:
	var w1 := _mare(3)
	var w2 := _vicino(w1)
	var t := 10
	var scene := ["creature", "voga", "squalo", "balena", "affonda"] if solo == "" else [solo]
	for sc in scene:
		match sc:
			"nuoto":
				passi.append([t, func():
					var z: Dictionary = s["zat"][0]
					z["pos"] = w2
					for i in 2:
						var av: Dictionary = s["avv"][i]
						av["pos"] = w2
						av["st"] = "zattera"
						av["z"] = 0
					for i in [4, 5, 6]:
						var av: Dictionary = s["avv"][i]
						av["pos"] = w1 if i != 6 else _vicino(w2)
						av["st"] = "acqua"
					m.mostra(_nuova_foto(), true)
					_inquadra(w1)
					m.bersaglio = (m.a3d(Dati.uv(w1)) + m.a3d(Dati.uv(w2))) / 2.0
					m.dist = 2.0
					m.pitch = deg_to_rad(30)
					m.yaw = deg_to_rad(-60)
					m._aggiorna_cam()])
				passi.append([t + 70, _scatta.bind("nuoto_a")])
				passi.append([t + 95, _scatta.bind("nuoto_b")])
				t += 110
			"vulcano":
				passi.append([t, func():
					var c: int = _mare(1)
					s["spec"][c] = "vulcano"
					m.mostra(_nuova_foto())
					_inquadra(c)
					m.dist = 2.4
					m.pitch = deg_to_rad(26)
					m._aggiorna_cam()])
				for k in 4:
					passi.append([t + 20 + k * 25, _scatta.bind("vulcano_%d" % k)])
				t += 130
			"creature":
				passi.append([t, func():
					var tipi := {}
					var c0 := _mare(0)
					var fila := [c0]
					while fila.size() < 6:
						var ult: int = fila[-1]
						var dopo := -1
						for v in Dati.vicini[ult]:
							if not (v in Dati.isola) and not (v in fila) and Dati.uv(v).x > Dati.uv(ult).x:
								dopo = v
								break
						if dopo < 0:
							break
						fila.append(dopo)
					var j := 0
					for c in s["cre"]:
						c["pos"] = -1
						if not tipi.has(c["tipo"]) and j < fila.size():
							tipi[c["tipo"]] = true
							c["pos"] = fila[j]
							j += 1
					m.mostra(_nuova_foto(), true)
					m.bersaglio = m.a3d((Dati.uv(fila[0]) + Dati.uv(fila[-1])) / 2.0)
					m.dist = 5.5
					m.pitch = deg_to_rad(28)
					m.yaw = 0.0
					m._aggiorna_cam()])
				passi.append([t + 60, _scatta.bind("creature_a")])
				passi.append([t + 100, _scatta.bind("creature_b")])
				passi.append([t + 101, func():
					for c in s["cre"]:
						c["pos"] = -1
					m.mostra(_nuova_foto(), true)])
				t += 130
			"voga":
				passi.append([t, func():
					var z: Dictionary = s["zat"][0]
					z["pos"] = w1
					for i in 2:
						var av: Dictionary = s["avv"][i]
						av["pos"] = w1
						av["st"] = "zattera"
						av["z"] = 0
					m.mostra(_nuova_foto(), true)
					_inquadra(w1)])
				passi.append([t + 30, func():
					s["zat"][0]["pos"] = w2
					for i in 2:
						s["avv"][i]["pos"] = w2
					m.mostra(_nuova_foto())])
				for k in 6:
					passi.append([t + 34 + k * 5, _scatta.bind("voga_%d" % k)])
				t += 110
			"squalo":
				passi.append([t, func():
					var sq: Dictionary = {}
					for c in s["cre"]:
						if c["tipo"] == "squalo":
							sq = c
							break
					sq["pos"] = w2
					var av: Dictionary = s["avv"][4]
					av["pos"] = w1
					av["st"] = "acqua"
					m.mostra(_nuova_foto(), true)
					_inquadra(w1)])
				passi.append([t + 60, _scatta.bind("squalo_giro")])
				passi.append([t + 70, func():
					for c in s["cre"]:
						if c["tipo"] == "squalo":
							c["pos"] = w1
							break
					m.mostra(_nuova_foto())])
				passi.append([t + 110, func():
					s["avv"][4]["st"] = "eliminato"
					m.prepara_evento({"k": "morto", "id": 4, "da": w1, "causa": "squalo"})
					m.mostra(_nuova_foto())])
				for k in 7:
					passi.append([t + 112 + k * 9, _scatta.bind("squalo_%d" % k)])
				t += 200
			"balena":
				passi.append([t, func():
					var z: Dictionary = s["zat"][1]
					z["pos"] = w1
					for i in [6, 7]:
						var av: Dictionary = s["avv"][i]
						av["pos"] = w1
						av["st"] = "zattera"
						av["z"] = 1
					var ba: Dictionary = {}
					for c in s["cre"]:
						if c["tipo"] == "balena":
							ba = c
							break
					ba["pos"] = w2
					m.mostra(_nuova_foto(), true)
					_inquadra(w1)])
				passi.append([t + 50, func():
					for c in s["cre"]:
						if c["tipo"] == "balena":
							c["pos"] = w1
							break
					m.mostra(_nuova_foto())])
				passi.append([t + 90, func():
					s["zat"][1]["pos"] = -1
					for i in [6, 7]:
						s["avv"][i]["st"] = "acqua"
						s["avv"][i]["z"] = -1
					m.prepara_evento({"k": "zattera_via", "z": 1, "da": w1})
					m.mostra(_nuova_foto())])
				for k in 7:
					passi.append([t + 92 + k * 8, _scatta.bind("balena_%d" % k)])
				t += 180
			"affonda":
				passi.append([t, func():
					var i := 0
					var c: int = Dati.isola[i]
					for j in Dati.isola.size():
						if s["terreni"][j] == "foresta" and not s["tess"][Dati.isola[j]].is_empty():
							i = j
							c = Dati.isola[j]
							break
					set_meta("cella", c)
					_inquadra(c)])
				passi.append([t + 10, func():
					var c: int = get_meta("cella")
					s["tess"][c] = {}
					m.mostra(_nuova_foto())])
				for k in 8:
					passi.append([t + 12 + k * 12, _scatta.bind("affonda_%d" % k)])
				t += 120
