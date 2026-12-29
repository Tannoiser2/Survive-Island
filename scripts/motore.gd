class_name Motore
extends RefCounted
## Regole complete di Survive the Island (gioco base + Monster Pack + BFF).
##
## Lo stato della partita è un Dictionary fatto solo di numeri, testi, array e dizionari (va in JSON tale e quale:
## salvataggi, telefoni, ospiti online). Il motore è una macchina a eventi:
##   s.coda  = eventi ancora da risolvere (il primo è il prossimo)
##   s.dec   = la scelta che qualcuno deve fare adesso (vuota se si può andare avanti da soli)
## opzioni(s) elenca le mosse possibili per s.dec; scegli(s, o) applica quella scelta e va avanti
## fino alla scelta successiva (o alla fine della partita).
## s.anim raccoglie quello che è successo (movimenti, eliminazioni, tessere) per le animazioni e il diario.

const AVV_VIVO := ["isola", "acqua", "zattera"]

# ------------------------------------------------------------------ preparazione

## cfg: {giocatori:[{nome,tipo,forza,colori:[...]}], rosso:["serpente"], verde:["squalo"], blu:["kaiju"],
##       piranha:bool, uova:bool, bff:bool, visibili:bool, seme:int, primo:int}
static func nuova(cfg: Dictionary) -> Dictionary:
	Dati.prepara()
	var s := {
		"cfg": cfg.duplicate(true), "giocatori": [], "tess": [], "spec": [], "avv": [], "zat": [], "cre": [], "uova": [],
		"fase": "schieramento", "turno": 0, "primo": int(cfg.get("primo", 0)), "mosse": 0, "rimozioni": 1, "vulcani": 0,
		"dado": "", "fine": false, "motivo": "", "punti": [], "vincitori": [], "coda": [], "dec": {}, "log": [], "anim": [],
		"rng": int(cfg.get("seme", 1)) & 0x7fffffff, "n": 0, "turni": 0, "rimossa": -1,
	}
	for g in cfg["giocatori"]:
		s["giocatori"].append({"nome": g["nome"], "tipo": g.get("tipo", "umano"), "forza": int(g.get("forza", 2)),
			"colori": g["colori"].duplicate(), "abil": [], "uova": [], "uid": g.get("uid", "")})
	s["tess"].resize(Dati.N)
	s["spec"].resize(Dati.N)
	for c in Dati.N:
		s["tess"][c] = {}
		s["spec"][c] = ""
	# tessere dell'isola
	var mazzo := []
	for t in Dati.TESSERE_BASE:
		var d: Dictionary = Dati.TESSERE_BASE[t]
		for b in d:
			for i in int(d[b]):
				mazzo.append({"t": t, "b": b})
	if cfg.get("piranha", false):
		_sostituisci(mazzo, "spiaggia", "dado", "piranha")
	if cfg.get("uova", false):
		_sostituisci(mazzo, "spiaggia", "verde", "uovo")
		_sostituisci(mazzo, "spiaggia", "blu", "uovo")
	_mescola(s, mazzo)
	s["terreni"] = []
	for i in Dati.isola.size():
		s["tess"][Dati.isola[i]] = mazzo[i]
		s["terreni"].append(mazzo[i]["t"])
	# avventurieri
	var id := 0
	for g in s["giocatori"]:
		for col in g["colori"]:
			for v in Dati.VALORI:
				var vv: int = v
				if cfg.get("bff", false) and v == 1:
					vv = 0          # 0 = cuore (BFF)
				s["avv"].append({"id": id, "col": col, "v": vv, "pos": -1, "st": "riserva", "z": -1, "nu": false})
				id += 1
	for i in Dati.ZATTERE:
		s["zat"].append({"id": i, "pos": -1})
	# creature
	id = 0
	for col in ["rosso", "verde", "blu"]:
		var tipi: Array = cfg.get(col, [])
		for t in tipi:
			var info: Dictionary = Dati.CREATURE[t]
			var n: int = info["pezzi"] if tipi.size() == 1 else info["pezzi2"]
			for i in n:
				s["cre"].append({"id": id, "tipo": t, "pos": -1})
				id += 1
	_creature_iniziali(s)
	for i in 2:
		s["uova"].append({"id": i, "pos": -1, "p": -1})
	s["turno"] = s["primo"]
	s["coda"] = [{"k": "schiera"}]
	_log(s, "Si forma l'Isola di Partenza: %d tessere coperte a caso." % Dati.isola.size())
	avanza(s)
	return s


static func _sostituisci(mazzo: Array, t: String, da: String, a: String) -> void:
	for m in mazzo:
		if m["t"] == t and m["b"] == da:
			m["b"] = a
			return


static func _creature_iniziali(s: Dictionary) -> void:
	var rossi: Array = s["cfg"].get("rosso", ["serpente"])
	var posti := []
	if rossi.size() == 2:
		posti = [["serpente", Dati.PARTENZA_SERPENTI[0]], ["serpente", Dati.PARTENZA_SERPENTI[1]], ["serpente", Dati.PARTENZA_SERPENTI[4]],
			["kraken", Dati.PARTENZA_KRAKEN[1]], ["kraken", Dati.PARTENZA_KRAKEN[2]]]
	elif rossi.has("kraken"):
		for v in Dati.PARTENZA_KRAKEN:
			posti.append(["kraken", v])
	else:
		for v in Dati.PARTENZA_SERPENTI:
			posti.append(["serpente", v])
	for p in posti:
		for c in s["cre"]:
			if c["tipo"] == p[0] and c["pos"] == -1:
				c["pos"] = Dati.cella(p[1])
				break

# ------------------------------------------------------------------ caso

static func rnd(s: Dictionary, n: int) -> int:
	# generatore lineare congruenziale: stessa partita con lo stesso seme (tutorial, prove, replay)
	s["rng"] = (int(s["rng"]) * 1103515245 + 12345) & 0x7fffffff
	return (int(s["rng"]) >> 8) % maxi(1, n)


static func _mescola(s: Dictionary, a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rnd(s, i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


static func tira_dado(s: Dictionary) -> String:
	var forzati: Array = s["cfg"].get("dadi_forzati", [])
	if not forzati.is_empty():
		var f: String = forzati.pop_front()
		return f
	return Dati.COLORI_DADO[rnd(s, 6)]

# ------------------------------------------------------------------ interrogazioni

static func giocatore_di(s: Dictionary, col: String) -> int:
	for i in s["giocatori"].size():
		if s["giocatori"][i]["colori"].has(col):
			return i
	return -1


static func avv_in(s: Dictionary, c: int) -> Array:
	var l := []
	for a in s["avv"]:
		if a["pos"] == c and AVV_VIVO.has(a["st"]):
			l.append(a)
	return l


static func zat_in(s: Dictionary, c: int) -> Variant:
	for z in s["zat"]:
		if z["pos"] == c:
			return z
	return null


static func cre_in(s: Dictionary, c: int) -> Array:
	var l := []
	for x in s["cre"]:
		if x["pos"] == c:
			l.append(x)
	return l


static func ha_kaiju(s: Dictionary, c: int) -> bool:
	for x in s["cre"]:
		if x["pos"] == c and x["tipo"] == "kaiju":
			return true
	return false


static func terra(s: Dictionary, c: int) -> bool:
	return c >= 0 and c < Dati.N and not s["tess"][c].is_empty()


static func acqua(s: Dictionary, c: int) -> bool:
	return c >= 0 and c < Dati.N and s["tess"][c].is_empty() and s["spec"][c] != "vulcano"


static func occupanti(s: Dictionary, z: Dictionary) -> Array:
	var l := []
	for a in s["avv"]:
		if a["st"] == "zattera" and a["z"] == z["id"]:
			l.append(a)
	return l


static func da_salvare(s: Dictionary, p: int) -> int:
	var n := 0
	var cols: Array = s["giocatori"][p]["colori"]
	for a in s["avv"]:
		if cols.has(a["col"]) and AVV_VIVO.has(a["st"]):
			n += 1
	return n


static func controlla(s: Dictionary, z: Dictionary, p: int) -> bool:
	var occ := occupanti(s, z)
	if occ.is_empty():
		return true
	var conta := {}
	for a in occ:
		var q := giocatore_di(s, a["col"])
		conta[q] = conta.get(q, 0) + 1
	var mio: int = conta.get(p, 0)
	if mio == 0:
		return false
	for q in conta:
		if conta[q] > mio:
			return false
	return true


static func tessere_rimovibili(s: Dictionary) -> Array:
	for t in Dati.ORDINE_TERRENI:
		var l := []
		for c in Dati.isola:
			if not s["tess"][c].is_empty() and s["tess"][c]["t"] == t:
				l.append(c)
		if not l.is_empty():
			return l
	return []


static func colori_mostri(s: Dictionary, col: String) -> Array:
	return s["cfg"].get(col, [])


static func punteggi(s: Dictionary) -> Array:
	var p := []
	for i in s["giocatori"].size():
		var tot := 0
		var cuori := {}
		for a in s["avv"]:
			if not s["giocatori"][i]["colori"].has(a["col"]) or a["st"] != "salvo":
				continue
			if a["v"] == 0:
				cuori[a["col"]] = cuori.get(a["col"], 0) + 1
			else:
				tot += a["v"]
		for col in cuori:
			if cuori[col] >= 2:
				tot += 12
		p.append(tot)
	return p


static func salvati(s: Dictionary, p: int) -> int:
	var n := 0
	for a in s["avv"]:
		if s["giocatori"][p]["colori"].has(a["col"]) and a["st"] == "salvo":
			n += 1
	return n


static func eliminati(s: Dictionary, p: int) -> int:
	var n := 0
	for a in s["avv"]:
		if s["giocatori"][p]["colori"].has(a["col"]) and a["st"] == "morto":
			n += 1
	return n

# ------------------------------------------------------------------ diario e animazioni

static func _log(s: Dictionary, t: String) -> void:
	if s.get("sim", false):
		return
	s["log"].append(t)
	if s["log"].size() > 80:
		s["log"].pop_front()


static func _anim(s: Dictionary, e: Dictionary) -> void:
	if s.get("sim", false):
		return
	# ogni evento porta con sé la fotografia delle posizioni subito dopo (per animazioni e replay):
	# la foto dell'evento precedente si scatta adesso, prima delle modifiche di questo
	if not s["anim"].is_empty():
		s["anim"][-1]["f"] = foto(s)
	s["anim"].append(e)


## Posizioni di tutti i pezzi, in forma compatta.
static func foto(s: Dictionary) -> Dictionary:
	var a := []
	for x in s["avv"]:
		a.append([x["pos"], x["st"], x["z"]])
	var z := []
	for x in s["zat"]:
		z.append(x["pos"])
	var c := []
	for x in s["cre"]:
		c.append(x["pos"])
	var u := []
	for x in s["uova"]:
		u.append(x["pos"])
	var t := []
	for i in Dati.isola:
		t.append(0 if s["tess"][i].is_empty() else 1)
	var sp := {}
	for i in Dati.N:
		if s["spec"][i] != "":
			sp[str(i)] = s["spec"][i]
	return {"a": a, "z": z, "c": c, "u": u, "t": t, "s": sp}


## Chiude la foto dell'ultimo evento (da chiamare dopo ogni scelta).
static func chiudi_foto(s: Dictionary) -> void:
	if s.get("sim", false):
		return
	if not s["anim"].is_empty() and not s["anim"][-1].has("f"):
		s["anim"][-1]["f"] = foto(s)


static func nome_g(s: Dictionary, p: int) -> String:
	return s["giocatori"][p]["nome"]


static func nome_avv(s: Dictionary, a: Dictionary) -> String:
	return "un esploratore %s" % Dati.NOMI_COLORE[a["col"]].to_lower()


static func maiuscola(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


static func nome_cre(t: String) -> String:
	return Dati.CREATURE[t]["nome"]

# ------------------------------------------------------------------ ciclo degli eventi

static func avanza(s: Dictionary) -> void:
	var giri := 0
	while s["dec"].is_empty() and not s["fine"]:
		giri += 1
		if giri > 5000:
			push_error("Motore: troppi eventi")
			return
		if s["coda"].is_empty():
			s["coda"].append({"k": "inizio_turno"})
		var e: Dictionary = s["coda"].pop_front()
		_evento(s, e)
		_controlla_fine(s)


static func _davanti(s: Dictionary, eventi: Array) -> void:
	s["coda"] = eventi + s["coda"]


static func _controlla_fine(s: Dictionary) -> void:
	if s["fine"] or s["fase"] in ["schieramento", "zattere"]:
		return
	if s["vulcani"] >= 3:
		_finisci(s, "È esploso il terzo Vulcano!")
		return
	var vivi := 0
	for a in s["avv"]:
		if AVV_VIVO.has(a["st"]):
			vivi += 1
	if vivi == 0:
		_finisci(s, "Non resta più nessun esploratore da salvare.")


static func _finisci(s: Dictionary, motivo: String) -> void:
	s["fine"] = true
	s["fase"] = "fine"
	s["motivo"] = motivo
	s["dec"] = {}
	s["coda"] = []
	# chi è rimasto sull'isola non porta a casa nulla
	for a in s["avv"]:
		if AVV_VIVO.has(a["st"]):
			a["st"] = "perso"
	s["punti"] = punteggi(s)
	var best := -1
	for v in s["punti"]:
		best = maxi(best, v)
	s["vincitori"] = []
	for i in s["punti"].size():
		if s["punti"][i] == best:
			s["vincitori"].append(i)
	_log(s, motivo)
	var nomi := []
	for i in s["vincitori"]:
		nomi.append(nome_g(s, i))
	_log(s, "Vince %s con %d punti tesoro." % [" e ".join(nomi), best])
	_anim(s, {"k": "fine"})


static func _evento(s: Dictionary, e: Dictionary) -> void:
	var p: int = s["turno"]
	match e["k"]:
		"schiera":
			s["fase"] = "schieramento"
			var resta := false
			for a in s["avv"]:
				if a["st"] == "riserva":
					resta = true
					break
			if not resta:
				s["fase"] = "zattere"
				s["turno"] = s["primo"]
				_log(s, "Tutti gli esploratori sono sull'isola: da questo momento i valori dei tesori restano nascosti.")
				_davanti(s, [{"k": "zattere"}])
				return
			# salta chi ha già messo tutti i suoi
			for i in s["giocatori"].size():
				var q: int = (p + i) % s["giocatori"].size()
				if _da_schierare(s, q) > 0:
					s["turno"] = q
					s["dec"] = {"k": "schiera", "chi": q}
					return
		"zattere":
			var tot := 0
			for z in s["zat"]:
				if z["pos"] >= 0:
					tot += 1
			var per := 4 if s["giocatori"].size() == 2 else 2
			if tot >= per * s["giocatori"].size():
				s["fase"] = "gioco"
				s["turno"] = s["primo"]
				_log(s, "Le zattere sono pronte. Si salvi chi può!")
				_davanti(s, [{"k": "inizio_turno"}])
				return
			s["dec"] = {"k": "posa_zattera", "chi": p}
		"inizio_turno":
			s["fase"] = "gioco"
			s["turni"] += 1
			for a in s["avv"]:
				a["nu"] = false
			s["mosse"] = 3 if da_salvare(s, p) > 0 else 0
			s["rimozioni"] = 1 if da_salvare(s, p) > 0 else 2
			_log(s, "— Turno di %s —" % nome_g(s, p))
			_anim(s, {"k": "turno", "p": p})
			var l := []
			for u in s["giocatori"][p]["uova"]:
				l.append({"k": "schiudi", "u": u})
			s["giocatori"][p]["uova"] = []
			l += [{"k": "azione"}, {"k": "marea", "n": s["rimozioni"]}, {"k": "creature"}, {"k": "fine_turno"}]
			_davanti(s, l)
		"schiudi":
			var u: Dictionary = s["uova"][e["u"]]
			if u["pos"] < 0:
				return
			var col := tira_dado(s)
			s["dado"] = col
			_anim(s, {"k": "dado", "col": col})
			_log(s, "L'Uovo si schiude: il dado dà %s." % Dati.NOMI_DADO[col])
			var c: int = u["pos"]
			u["pos"] = -2
			_anim(s, {"k": "uovo_via", "u": u["id"], "c": c})
			_davanti(s, [{"k": "metti_creatura", "col": col, "c": c}])
		"azione":
			s["fase"] = "azione"
			if s["mosse"] == 0:
				_log(s, "%s non ha più esploratori da salvare: niente movimenti, toglierà 2 tessere." % nome_g(s, p))
			_davanti(s, [{"k": "azione_dec"}])
		"azione_dec":
			s["fase"] = "azione"
			if s["mosse"] <= 0 and _abilita_usabili(s, p).is_empty():
				return
			s["dec"] = {"k": "azione", "chi": p}
		"marea":
			s["fase"] = "marea"
			var n: int = e["n"]
			if n <= 0:
				return
			if tessere_rimovibili(s).is_empty():
				return
			s["dec"] = {"k": "rimuovi", "chi": p, "resta": n}
		"creature":
			s["fase"] = "creature"
			s["dec"] = {"k": "tira", "chi": p}
		"muovi_colore":
			var col: String = e["col"]
			var l := []
			for x in s["cre"]:
				if x["pos"] >= 0 and Dati.CREATURE[x["tipo"]]["colore"] == col and not mosse_creatura(s, x).is_empty():
					l.append(x["id"])
			if l.is_empty():
				_log(s, "Nessuna creatura %s può muoversi." % Dati.NOMI_DADO[col])
				return
			s["dec"] = {"k": "muovi_cre", "chi": p, "col": col}
		"metti_creatura":
			_metti_creatura(s, e)
		"interazione":
			_interazione(s, e)
		"spinta":
			_spinta(s, e)
		"kraken":
			var x: Dictionary = s["cre"][e["cr"]]
			if x["pos"] < 0:
				return
			if bersagli_kraken(s, x).is_empty():
				return
			s["dec"] = {"k": "kraken", "chi": p, "cr": x["id"]}
		"remi2":
			var z: Dictionary = s["zat"][e["z"]]
			if z["pos"] == e["via"] and _zattera_puo(s, e["a"]):
				_sposta_zattera(s, z, e["a"], p)
				_davanti(s, [{"k": "interazione", "c": e["a"]}])
		"fine_turno":
			s["dec"] = {}
			s["turno"] = (p + 1) % s["giocatori"].size()
			_davanti(s, [{"k": "inizio_turno"}])


static func _da_schierare(s: Dictionary, p: int) -> int:
	var n := 0
	for a in s["avv"]:
		if a["st"] == "riserva" and s["giocatori"][p]["colori"].has(a["col"]):
			n += 1
	return n

# ------------------------------------------------------------------ opzioni

## Le scelte possibili per la decisione in corso. Ogni opzione è un Dictionary con "k" e i suoi dati;
## "testo" è la descrizione da mostrare (pulsanti, diario, telefoni).
static func opzioni(s: Dictionary) -> Array:
	var d: Dictionary = s["dec"]
	if d.is_empty():
		return []
	var p: int = d["chi"]
	var o := []
	match d["k"]:
		"schiera":
			var celle_libere := []
			var tutte_piene := true
			for c in Dati.isola:
				if avv_in(s, c).is_empty():
					tutte_piene = false
					celle_libere.append(c)
			if tutte_piene:
				for c in Dati.isola:
					if avv_in(s, c).size() == 1:
						celle_libere.append(c)
			var visti := {}
			for a in s["avv"]:
				if a["st"] != "riserva" or not s["giocatori"][p]["colori"].has(a["col"]):
					continue
				var chiave := "%s%d" % [a["col"], a["v"]]
				if visti.has(chiave):
					continue
				visti[chiave] = true
				for c in celle_libere:
					o.append({"k": "schiera", "id": a["id"], "a": c})
		"posa_zattera":
			for c in Dati.N:
				if not acqua(s, c) or s["spec"][c] != "" or zat_in(s, c) != null or not cre_in(s, c).is_empty():
					continue
				var vicino_isola := false
				for w in Dati.vicini[c]:
					if terra(s, w):
						vicino_isola = true
						break
				if vicino_isola:
					o.append({"k": "posa_zattera", "a": c})
		"azione":
			if s["mosse"] > 0:
				o += mosse_avventurieri(s, p)
				o += mosse_zattere(s, p)
			for i in _abilita_usabili(s, p):
				o.append({"k": "abilita", "i": i, "b": s["giocatori"][p]["abil"][i]})
			o.append({"k": "fine"})
		"abil":
			o += _opzioni_abilita(s, p, d)
			o.append({"k": "annulla"})
		"rimuovi":
			for c in tessere_rimovibili(s):
				o.append({"k": "rimuovi", "a": c})
		"tira":
			o.append({"k": "tira"})
		"muovi_cre":
			for x in s["cre"]:
				if x["pos"] >= 0 and Dati.CREATURE[x["tipo"]]["colore"] == d["col"]:
					for c in mosse_creatura(s, x):
						o.append({"k": "muovi_cre", "cr": x["id"], "a": c})
		"tipo":
			for t in d["tipi"]:
				o.append({"k": "tipo", "tipo": t})
		"quale":
			for i in d["ids"]:
				o.append({"k": "quale", "cr": i})
		"quale_zattera":
			for i in d["ids"]:
				o.append({"k": "quale_zattera", "z": i})
		"posa_uovo":
			for c in Dati.N:
				if acqua(s, c) and s["spec"][c] == "":
					o.append({"k": "posa_uovo", "a": c})
		"kraken":
			for a in bersagli_kraken(s, s["cre"][d["cr"]]):
				o.append({"k": "kraken", "id": a["id"]})
		"spingi":
			for c in destinazioni_spinta(s, d):
				o.append({"k": "spingi", "a": c})
		"reazione":
			o.append({"k": "repellente", "cr": d["cr"]})
			o.append({"k": "rinuncia"})
	return o


## Mosse di un passo degli esploratori del giocatore p (a piedi o a nuoto).
static func mosse_avventurieri(s: Dictionary, p: int) -> Array:
	var o := []
	var cols: Array = s["giocatori"][p]["colori"]
	for a in s["avv"]:
		if not cols.has(a["col"]) or not AVV_VIVO.has(a["st"]):
			continue
		var da: int = a["pos"]
		var su_terra: bool = a["st"] == "isola" or a["st"] == "zattera"
		var dest := []
		for w in Dati.vicini[da]:
			dest.append(w)
		var ang: int = Dati.salva_da[da]
		if ang >= 0:
			dest.append(Dati.N + ang)
		for w in dest:
			var modo := _modo(s, a, su_terra, w)
			if modo == "":
				continue
			o.append({"k": "muovi", "id": a["id"], "a": w, "m": modo})
	return o


static func _modo(s: Dictionary, a: Dictionary, su_terra: bool, w: int) -> String:
	if w >= Dati.N:
		# Isola di Salvataggio: a piedi da zattera, a nuoto dall'acqua
		if a["st"] == "zattera":
			return "piedi"
		if a["st"] == "acqua" and not a["nu"]:
			return "nuoto"
		return ""
	if s["spec"][w] == "vulcano" or s["spec"][w] == "piranha" or ha_kaiju(s, w):
		return ""
	var arrivo_terra := terra(s, w)
	var z = zat_in(s, w)
	if z != null and occupanti(s, z).size() < Dati.POSTI_ZATTERA and not (a["st"] == "zattera" and a["z"] == z["id"]):
		arrivo_terra = true
	if su_terra and arrivo_terra:
		return "piedi"
	if a["nu"]:
		return ""
	return "nuoto"


static func mosse_zattere(s: Dictionary, p: int) -> Array:
	var o := []
	for z in s["zat"]:
		if z["pos"] < 0 or not controlla(s, z, p):
			continue
		for w in Dati.vicini[z["pos"]]:
			if _zattera_puo(s, w):
				o.append({"k": "zattera", "z": z["id"], "a": w})
	return o


static func _zattera_puo(s: Dictionary, w: int) -> bool:
	return acqua(s, w) and s["spec"][w] == "" and zat_in(s, w) == null and not ha_kaiju(s, w)


static func _abilita_usabili(s: Dictionary, p: int) -> Array:
	var l := []
	var mano: Array = s["giocatori"][p]["abil"]
	var visti := {}
	for i in mano.size():
		if visti.has(mano[i]):
			continue
		visti[mano[i]] = true
		var d := {"k": "abil", "b": mano[i], "i": i}
		if not _opzioni_abilita(s, p, d, true).is_empty():
			l.append(i)
	return l


static func _opzioni_abilita(s: Dictionary, p: int, d: Dictionary, basta := false) -> Array:
	var o := []
	var cols: Array = s["giocatori"][p]["colori"]
	match d["b"]:
		"remi":
			for z in s["zat"]:
				if z["pos"] < 0 or not controlla(s, z, p):
					continue
				var visti := {}
				for w in Dati.vicini[z["pos"]]:
					if not _zattera_puo(s, w):
						continue
					if not visti.has(w):
						visti[w] = true
						o.append({"k": "remi", "z": z["id"], "a": w, "via": -1})
					if not cre_in(s, w).is_empty():
						continue
					for w2 in Dati.vicini[w]:
						if w2 != z["pos"] and _zattera_puo(s, w2) and not visti.has(w2):
							visti[w2] = true
							o.append({"k": "remi", "z": z["id"], "a": w2, "via": w})
		"delfino":
			for a in s["avv"]:
				if not cols.has(a["col"]) or a["st"] != "acqua":
					continue
				var visti := {}
				for w in _dest_delfino(s, a["pos"]):
					if not visti.has(w):
						visti[w] = true
						o.append({"k": "delfino", "id": a["id"], "a": w, "via": -1})
				for w in Dati.vicini[a["pos"]]:
					if not acqua(s, w) or s["spec"][w] != "" or ha_kaiju(s, w) or _pericolo_nuotatore(s, w):
						continue
					if zat_in(s, w) != null:
						continue
					for w2 in _dest_delfino(s, w):
						if w2 != a["pos"] and not visti.has(w2):
							visti[w2] = true
							o.append({"k": "delfino", "id": a["id"], "a": w2, "via": w})
		"tuffo":
			var vuote := []
			for c in Dati.N:
				if acqua(s, c) and s["spec"][c] == "" and avv_in(s, c).is_empty() and cre_in(s, c).is_empty() \
						and zat_in(s, c) == null and _uovo_in(s, c) < 0:
					vuote.append(c)
			for x in s["cre"]:
				if x["pos"] >= 0:
					for c in vuote:
						o.append({"k": "tuffo", "cr": x["id"], "a": c})
						if basta:
							return o
		"dado":
			var c_in_gioco := false
			for x in s["cre"]:
				if x["pos"] >= 0:
					c_in_gioco = true
			if c_in_gioco:
				o.append({"k": "dado_abil"})
		"repellente":
			for x in s["cre"]:
				if x["pos"] < 0 or not (x["tipo"] in ["squalo", "kaiju"]):
					continue
				for a in avv_in(s, x["pos"]):
					if cols.has(a["col"]):
						o.append({"k": "repellente", "cr": x["id"]})
						break
		"piranha_verde":
			for c in Dati.N:
				if not acqua(s, c) or s["spec"][c] != "":
					continue
				for w in Dati.vicini[c]:
					if s["spec"][w] == "piranha":
						o.append({"k": "piranha", "a": c})
						break
	return o


static func _dest_delfino(s: Dictionary, da: int) -> Array:
	var l := []
	for w in Dati.vicini[da]:
		if s["spec"][w] in ["vulcano", "piranha"] or ha_kaiju(s, w):
			continue
		l.append(w)
	var ang: int = Dati.salva_da[da]
	if ang >= 0:
		l.append(Dati.N + ang)
	return l


static func _pericolo_nuotatore(s: Dictionary, c: int) -> bool:
	for x in cre_in(s, c):
		if x["tipo"] in ["squalo", "serpente", "kraken", "pterodattilo", "kaiju"]:
			return true
	return false


static func _uovo_in(s: Dictionary, c: int) -> int:
	for u in s["uova"]:
		if u["pos"] == c:
			return u["id"]
	return -1


## Caselle dove può arrivare la creatura x (rispetta gittata, terreno e il fermarsi sugli elementi).
static func mosse_creatura(s: Dictionary, x: Dictionary) -> Array:
	var info: Dictionary = Dati.CREATURE[x["tipo"]]
	var da: int = x["pos"]
	var out := []
	if x["tipo"] == "pterodattilo":
		for d in 6:
			for c in Dati.linea(da, d):
				if s["spec"][c] == "vulcano" or ha_kaiju(s, c):
					continue
				if avv_in(s, c).size() <= 1:
					out.append(c)
		return out
	var dist := {da: 0}
	var coda := [da]
	while not coda.is_empty():
		var c: int = coda.pop_front()
		if dist[c] >= int(info["max"]):
			continue
		if c != da and (_ferma(s, x, c) or s["spec"][c] == "piranha"):
			continue
		for w in Dati.vicini[c]:
			if dist.has(w):
				continue
			if not _creatura_entra(s, x, w):
				continue
			dist[w] = dist[c] + 1
			coda.append(w)
			if dist[w] >= int(info["min"]):
				out.append(w)
	return out


static func _creatura_entra(s: Dictionary, x: Dictionary, w: int) -> bool:
	if s["spec"][w] == "vulcano":
		return false
	if ha_kaiju(s, w) and x["tipo"] != "kaiju":
		return false
	if Dati.CREATURE[x["tipo"]]["terra"]:
		return true
	return acqua(s, w)


## Vero se la creatura x deve fermarsi entrando nella casella c (ci sono elementi con cui interagisce).
static func _ferma(s: Dictionary, x: Dictionary, c: int) -> bool:
	var avv := avv_in(s, c)
	var nuot := 0
	for a in avv:
		if a["st"] == "acqua":
			nuot += 1
	var z = zat_in(s, c)
	match x["tipo"]:
		"serpente":
			return z != null or not avv.is_empty()
		"squalo", "kraken":
			return nuot > 0
		"balena":
			return z != null
		"kaiju":
			if z != null or not avv.is_empty() or ha_kaiju(s, c):
				return true
			for y in cre_in(s, c):
				if y["id"] != x["id"]:
					return true
			return false
	return false


static func bersagli_kraken(s: Dictionary, x: Dictionary) -> Array:
	var l := []
	if x["pos"] < 0:
		return l
	var celle: Array = [x["pos"]] + Dati.vicini[x["pos"]]
	for c in celle:
		l += avv_in(s, c)
	return l


static func destinazioni_spinta(s: Dictionary, d: Dictionary) -> Array:
	var l := []
	var da: int = d["da"]
	for w in Dati.vicini[da]:
		if s["spec"][w] == "vulcano" or ha_kaiju(s, w):
			continue
		if d["el"] == "avv":
			l.append(w)
		else:
			var x: Dictionary = s["cre"][d["id"]]
			if x["tipo"] == "pterodattilo":
				if avv_in(s, w).size() <= 1:
					l.append(w)
			elif _creatura_entra(s, x, w):
				l.append(w)
	return l

# ------------------------------------------------------------------ applicare una scelta

static func scegli(s: Dictionary, o: Dictionary) -> void:
	var d: Dictionary = s["dec"]
	var p: int = d.get("chi", s["turno"])
	s["dec"] = {}
	s["n"] = int(s["n"]) + 1
	match o["k"]:
		"schiera":
			var a: Dictionary = s["avv"][o["id"]]
			_anim(s, {"k": "schiera", "id": a["id"], "a": o["a"]})
			a["pos"] = o["a"]
			a["st"] = "isola"
			s["turno"] = (p + 1) % s["giocatori"].size()
			_davanti(s, [{"k": "schiera"}])
		"posa_zattera":
			for z in s["zat"]:
				if z["pos"] == -1:
					_anim(s, {"k": "zattera_nuova", "z": z["id"], "a": o["a"]})
					z["pos"] = o["a"]
					break
			_log(s, "%s mette una zattera in acqua." % nome_g(s, p))
			s["turno"] = (p + 1) % s["giocatori"].size()
			_davanti(s, [{"k": "zattere"}])
		"muovi":
			s["mosse"] -= 1
			var a: Dictionary = s["avv"][o["id"]]
			_sposta_avv(s, a, o["a"], o["m"])
			_davanti(s, [{"k": "azione_dec"}])
		"zattera":
			s["mosse"] -= 1
			_sposta_zattera(s, s["zat"][o["z"]], o["a"], p)
			_davanti(s, [{"k": "interazione", "c": o["a"]}, {"k": "azione_dec"}])
		"fine":
			_log(s, "%s ha finito i movimenti." % nome_g(s, p))
		"abilita":
			s["dec"] = {"k": "abil", "chi": p, "b": o["b"], "i": o["i"]}
		"annulla":
			s["dec"] = {"k": "azione", "chi": p}
		"remi", "delfino", "tuffo", "dado_abil", "piranha":
			_usa_abilita(s, p, d, o)
		"repellente":
			_usa_repellente(s, p, o["cr"])
			if d["k"] == "reazione":
				_davanti(s, [{"k": "interazione", "c": d["c"], "rif": d.get("rif", [])}])
			else:
				_davanti(s, [{"k": "azione_dec"}])
		"rinuncia":
			var rif: Array = d.get("rif", []).duplicate()
			rif.append("%d:%d" % [p, d["cr"]])
			_davanti(s, [{"k": "interazione", "c": d["c"], "rif": rif}])
		"rimuovi":
			_rimuovi_tessera(s, p, o["a"], d["resta"] - 1)
		"tira":
			var col := tira_dado(s)
			s["dado"] = col
			_anim(s, {"k": "dado", "col": col, "p": p})
			_log(s, "%s tira il dado delle creature: %s." % [nome_g(s, p), Dati.NOMI_DADO[col]])
			_davanti(s, [{"k": "muovi_colore", "col": col}])
		"muovi_cre":
			_muovi_creatura(s, s["cre"][o["cr"]], o["a"])
		"tipo":
			var e: Dictionary = d["ev"].duplicate()
			e["tipo"] = o["tipo"]
			_davanti(s, [e])
		"quale":
			var e: Dictionary = d["ev"].duplicate()
			e["quale"] = o["cr"]
			_davanti(s, [e])
		"quale_zattera":
			_davanti(s, _metti_zattera(s, d["c"], o["z"]))
		"posa_uovo":
			var u: Dictionary = s["uova"][d["u"]]
			_anim(s, {"k": "uovo", "u": u["id"], "a": o["a"]})
			u["pos"] = o["a"]
			u["p"] = p
			s["giocatori"][p]["uova"].append(u["id"])
			_log(s, "%s depone un Uovo nel mare: si schiuderà al suo prossimo turno." % nome_g(s, p))
		"kraken":
			var a: Dictionary = s["avv"][o["id"]]
			_log(s, "Il tentacolo del Kraken afferra %s." % nome_avv(s, a))
			_elimina_avv(s, a, "kraken")
		"spingi":
			if d["el"] == "avv":
				var a: Dictionary = s["avv"][d["id"]]
				if a["st"] == "zattera":
					a["st"] = "acqua"
				_anim(s, {"k": "spinto", "id": a["id"], "da": a["pos"], "a": o["a"]})
				_arriva_avv(s, a, o["a"], false)
				_davanti(s, [{"k": "interazione", "c": o["a"]}, {"k": "spinta", "kj": d["kj"], "c": d["da"]}])
			else:
				var x: Dictionary = s["cre"][d["id"]]
				_anim(s, {"k": "cre", "cr": x["id"], "da": x["pos"], "a": o["a"]})
				x["pos"] = o["a"]
				_davanti(s, [{"k": "interazione", "c": o["a"]}, {"k": "spinta", "kj": d["kj"], "c": d["da"]}])
	avanza(s)
	chiudi_foto(s)

# ------------------------------------------------------------------ movimenti

static func _sposta_avv(s: Dictionary, a: Dictionary, w: int, modo: String) -> void:
	var da: int = a["pos"]
	if modo == "nuoto":
		a["nu"] = true
	_anim(s, {"k": "avv", "id": a["id"], "da": da, "a": w, "m": modo})
	_arriva_avv(s, a, w, true)
	if w < Dati.N:
		_davanti(s, [{"k": "interazione", "c": w}])


## Mette l'esploratore a nella casella w: salvo, su terra, a bordo di una zattera o in acqua.
static func _arriva_avv(s: Dictionary, a: Dictionary, w: int, _mossa: bool) -> void:
	a["pos"] = w
	a["z"] = -1
	if w >= Dati.N:
		a["st"] = "salvo"
		_log(s, "%s raggiunge la %s!" % [maiuscola(nome_avv(s, a)), Dati.NOMI_ANGOLI[w - Dati.N]])
		_anim(s, {"k": "salvo", "id": a["id"], "a": w})
		return
	if s["spec"][w] == "piranha":
		a["st"] = "acqua"
		return
	var z = zat_in(s, w)
	if z != null and occupanti(s, z).size() < Dati.POSTI_ZATTERA:
		a["st"] = "zattera"
		a["z"] = z["id"]
	elif terra(s, w):
		a["st"] = "isola"
	else:
		a["st"] = "acqua"


static func _sposta_zattera(s: Dictionary, z: Dictionary, w: int, p: int) -> void:
	var da: int = z["pos"]
	_anim(s, {"k": "zattera", "z": z["id"], "da": da, "a": w})
	z["pos"] = w
	for a in occupanti(s, z):
		a["pos"] = w
	_imbarca(s, w, p)


## I nuotatori sulla casella della zattera salgono subito a bordo (prima quelli di chi gioca).
static func _imbarca(s: Dictionary, c: int, p: int) -> void:
	var z = zat_in(s, c)
	if z == null:
		return
	var posti: int = Dati.POSTI_ZATTERA - occupanti(s, z).size()
	if posti <= 0:
		return
	var nuot := []
	for a in avv_in(s, c):
		if a["st"] == "acqua":
			nuot.append(a)
	var cols: Array = s["giocatori"][p]["colori"]
	nuot.sort_custom(func(x, y): return int(cols.has(x["col"])) > int(cols.has(y["col"])))
	for a in nuot:
		if posti <= 0:
			break
		a["st"] = "zattera"
		a["z"] = z["id"]
		posti -= 1


static func _muovi_creatura(s: Dictionary, x: Dictionary, w: int) -> void:
	var da: int = x["pos"]
	_anim(s, {"k": "cre", "cr": x["id"], "da": da, "a": w})
	_log(s, "%s si muove." % nome_cre(x["tipo"]))
	x["pos"] = w
	var l := [{"k": "interazione", "c": w, "att": x["id"]}]
	if x["tipo"] == "kraken" and s["spec"][w] != "piranha":
		l.append({"k": "kraken", "cr": x["id"]})
	_davanti(s, l)


static func _metti_creatura(s: Dictionary, e: Dictionary) -> void:
	var p: int = s["turno"]
	var col: String = e["col"]
	var c: int = e["c"]
	var tipi: Array = colori_mostri(s, col)
	if tipi.is_empty():
		return
	var tipo: String = e.get("tipo", "")
	if tipo == "":
		if tipi.size() == 1:
			tipo = tipi[0]
		else:
			s["dec"] = {"k": "tipo", "chi": p, "tipi": tipi, "ev": e}
			return
	if ha_kaiju(s, c) and tipo != "kaiju":
		_log(s, "C'è un Kaiju: %s non può entrare in gioco." % nome_cre(tipo))
		return
	var x = null
	for y in s["cre"]:
		if y["tipo"] == tipo and y["pos"] == -1:
			x = y
			break
	if x == null:
		var in_gioco := []
		for y in s["cre"]:
			if y["tipo"] == tipo and y["pos"] >= 0 and y["pos"] != c:
				in_gioco.append(y["id"])
		if in_gioco.is_empty():
			return
		if e.has("quale"):
			x = s["cre"][e["quale"]]
		elif in_gioco.size() == 1:
			x = s["cre"][in_gioco[0]]
		else:
			s["dec"] = {"k": "quale", "chi": p, "ids": in_gioco, "ev": e}
			return
		_anim(s, {"k": "cre", "cr": x["id"], "da": x["pos"], "a": c})
		_log(s, "Tutti i %s sono già in gioco: uno si sposta qui." % Dati.CREATURE[tipo]["plur"])
	else:
		_anim(s, {"k": "cre_nuova", "cr": x["id"], "a": c})
		_log(s, "Entra in gioco: %s!" % nome_cre(tipo))
	x["pos"] = c
	_davanti(s, [{"k": "interazione", "c": c, "att": x["id"]}])


static func _metti_zattera(s: Dictionary, c: int, zid: int) -> Array:
	var z: Dictionary = s["zat"][zid]
	if z["pos"] >= 0:
		_anim(s, {"k": "zattera", "z": z["id"], "da": z["pos"], "a": c})
	else:
		_anim(s, {"k": "zattera_nuova", "z": z["id"], "a": c})
	z["pos"] = c
	_log(s, "Una zattera arriva sulla casella.")
	_imbarca(s, c, s["turno"])
	return [{"k": "interazione", "c": c}]

# ------------------------------------------------------------------ abilità

static func _usa_abilita(s: Dictionary, p: int, d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][p]
	var b: String = g["abil"][d["i"]]
	g["abil"].remove_at(d["i"])
	_anim(s, {"k": "abilita", "p": p, "b": b})
	_log(s, "%s gioca la tessera %s." % [nome_g(s, p), Dati.RETRI[b]["nome"]])
	match o["k"]:
		"remi":
			var z: Dictionary = s["zat"][o["z"]]
			if o["via"] >= 0:
				_sposta_zattera(s, z, o["via"], p)
				_davanti(s, [{"k": "interazione", "c": o["via"]}, {"k": "remi2", "z": z["id"], "via": o["via"], "a": o["a"]}, {"k": "azione_dec"}])
			else:
				_sposta_zattera(s, z, o["a"], p)
				_davanti(s, [{"k": "interazione", "c": o["a"]}, {"k": "azione_dec"}])
		"delfino":
			var a: Dictionary = s["avv"][o["id"]]
			var da: int = a["pos"]
			_anim(s, {"k": "avv", "id": a["id"], "da": da, "a": o["a"], "m": "delfino", "via": o["via"]})
			_arriva_avv(s, a, o["a"], false)
			var l := []
			if o["a"] < Dati.N:
				l.append({"k": "interazione", "c": o["a"]})
			l.append({"k": "azione_dec"})
			_davanti(s, l)
		"tuffo":
			var x: Dictionary = s["cre"][o["cr"]]
			_anim(s, {"k": "cre", "cr": x["id"], "da": x["pos"], "a": o["a"], "tuffo": true})
			x["pos"] = o["a"]
			_davanti(s, [{"k": "azione_dec"}])
		"dado_abil":
			var col := tira_dado(s)
			s["dado"] = col
			_anim(s, {"k": "dado", "col": col})
			_log(s, "Il dado dà %s." % Dati.NOMI_DADO[col])
			_davanti(s, [{"k": "muovi_colore", "col": col}, {"k": "azione_dec"}])
		"piranha":
			s["spec"][o["a"]] = "piranha"
			_anim(s, {"k": "piranha", "a": o["a"]})
			_davanti(s, [{"k": "interazione", "c": o["a"]}, {"k": "azione_dec"}])


static func _usa_repellente(s: Dictionary, p: int, cr: int) -> void:
	var g: Dictionary = s["giocatori"][p]
	var i: int = g["abil"].find("repellente")
	if i >= 0:
		g["abil"].remove_at(i)
	var x: Dictionary = s["cre"][cr]
	_anim(s, {"k": "abilita", "p": p, "b": "repellente"})
	_anim(s, {"k": "cre_via", "cr": cr, "da": x["pos"]})
	_log(s, "%s spruzza il Repellente: %s se ne va!" % [nome_g(s, p), nome_cre(x["tipo"])])
	x["pos"] = -1

# ------------------------------------------------------------------ marea

static func _rimuovi_tessera(s: Dictionary, p: int, c: int, resta: int) -> void:
	var t: Dictionary = s["tess"][c]
	var b: String = t["b"]
	var info: Dictionary = Dati.RETRI[b]
	_anim(s, {"k": "tessera", "c": c, "t": t["t"], "b": b if info["tipo"] == "effetto" else "", "p": p})
	s["tess"][c] = {}
	s["rimossa"] = c
	for a in avv_in(s, c):
		a["st"] = "acqua"
	var l := []
	if info["tipo"] == "abilita":
		s["giocatori"][p]["abil"].append(b)
		_log(s, "%s toglie una %s e tiene nascosta una tessera abilità." % [nome_g(s, p), Dati.NOMI_TERRENO[t["t"]]])
		_anim(s, {"k": "abil_presa", "p": p, "b": b})
		l.append({"k": "interazione", "c": c})
	else:
		_log(s, "%s toglie una %s: %s!" % [nome_g(s, p), Dati.NOMI_TERRENO[t["t"]], info["nome"]])
		match b:
			"verde", "blu":
				l.append({"k": "interazione", "c": c})
				l.append({"k": "metti_creatura", "col": b, "c": c})
			"zattera":
				var libera := -1
				for z in s["zat"]:
					if z["pos"] == -1:
						libera = z["id"]
						break
				if libera >= 0:
					l += _metti_zattera(s, c, libera)
				else:
					var vuote := []
					for z in s["zat"]:
						if z["pos"] >= 0 and occupanti(s, z).is_empty():
							vuote.append(z["id"])
					if vuote.size() == 1:
						l += _metti_zattera(s, c, vuote[0])
					elif vuote.size() > 1:
						s["dec"] = {"k": "quale_zattera", "chi": p, "ids": vuote, "c": c}
					else:
						_log(s, "Non ci sono zattere libere: non succede nulla.")
			"vortice":
				var celle := [c]
				for w in Dati.vicini[c]:
					if acqua(s, w):
						celle.append(w)
				for w in celle:
					_svuota(s, w, "vortice")
				_anim(s, {"k": "vortice", "c": c})
			"vulcano":
				s["spec"][c] = "vulcano"
				s["vulcani"] += 1
				_svuota(s, c, "vulcano")
				_anim(s, {"k": "vulcano", "c": c, "n": s["vulcani"]})
				_log(s, "Vulcani esplosi: %d su 3." % s["vulcani"])
			"piranha":
				s["spec"][c] = "piranha"
				_svuota(s, c, "piranha")
				var n: int = s["giocatori"].size()
				for i in 5:
					var q: int = (p + i) % n
					s["giocatori"][q]["abil"].append("piranha_verde")
				_log(s, "Le 5 tessere Piranha vanno ai giocatori, una a testa a partire da %s." % nome_g(s, p))
			"uovo":
				var u := -1
				for x in s["uova"]:
					if x["pos"] == -1:
						u = x["id"]
						break
				if u >= 0:
					s["dec"] = {"k": "posa_uovo", "chi": p, "u": u}
	if resta > 0:
		l.append({"k": "marea", "n": resta})
	_davanti(s, l)


## Toglie dal tabellone tutto quello che c'è nella casella c (Vortice, Vulcano, Piranha).
static func _svuota(s: Dictionary, c: int, causa: String) -> void:
	for a in avv_in(s, c):
		_elimina_avv(s, a, causa)
	var z = zat_in(s, c)
	if z != null:
		_anim(s, {"k": "zattera_via", "z": z["id"], "da": c})
		z["pos"] = -1
	for x in cre_in(s, c):
		_anim(s, {"k": "cre_via", "cr": x["id"], "da": c})
		x["pos"] = -1
	for u in s["uova"]:
		if u["pos"] == c:
			_anim(s, {"k": "uovo_via", "u": u["id"], "c": c})
			u["pos"] = -2
			for g in s["giocatori"]:
				g["uova"].erase(u["id"])


static func _elimina_avv(s: Dictionary, a: Dictionary, causa: String) -> void:
	_anim(s, {"k": "morto", "id": a["id"], "da": a["pos"], "causa": causa})
	a["st"] = "morto"
	a["z"] = -1

# ------------------------------------------------------------------ interazioni

static func _interazione(s: Dictionary, e: Dictionary) -> void:
	var c: int = e["c"]
	if c < 0 or c >= Dati.N:
		return
	var rif: Array = e.get("rif", [])
	if s["spec"][c] == "piranha":
		var qualcosa := not avv_in(s, c).is_empty() or zat_in(s, c) != null or not cre_in(s, c).is_empty()
		if qualcosa:
			_log(s, "I Piranha divorano tutto!")
		_svuota(s, c, "piranha")
		return
	var giri := 0
	var cambiato := true
	while cambiato and giri < 10:
		giri += 1
		cambiato = false
		var ordine := ["serpente", "kaiju", "balena", "kraken", "squalo", "pterodattilo"]
		var cre := cre_in(s, c)
		var att: int = e.get("att", -1)
		cre.sort_custom(func(x, y): return (0 if x["id"] == att else 1 + ordine.find(x["tipo"])) < (0 if y["id"] == att else 1 + ordine.find(y["tipo"])))
		for x in cre:
			if x["pos"] != c:
				continue
			var avv := avv_in(s, c)
			var nuot := []
			for a in avv:
				if a["st"] == "acqua":
					nuot.append(a)
			var z = zat_in(s, c)
			# Repellente: chi ha un esploratore coinvolto può scacciare Squalo o Kaiju prima che colpisca
			if x["tipo"] in ["squalo", "kaiju"]:
				var colpiti: Array = nuot if x["tipo"] == "squalo" else avv
				if not colpiti.is_empty():
					var n: int = s["giocatori"].size()
					for i in n:
						var q: int = (s["turno"] + i) % n
						if not s["giocatori"][q]["abil"].has("repellente"):
							continue
						if rif.has("%d:%d" % [q, x["id"]]):
							continue
						var coinvolto := false
						for a in colpiti:
							if s["giocatori"][q]["colori"].has(a["col"]):
								coinvolto = true
						if coinvolto:
							s["dec"] = {"k": "reazione", "chi": q, "cr": x["id"], "c": c, "rif": rif}
							return
			match x["tipo"]:
				"serpente":
					if z != null:
						_log(s, "Il Serpente marino distrugge una zattera!")
						_anim(s, {"k": "zattera_via", "z": z["id"], "da": c})
						z["pos"] = -1
						cambiato = true
					for a in avv:
						_elimina_avv(s, a, "serpente")
						cambiato = true
					if not avv.is_empty():
						_log(s, "Il Serpente marino inghiotte %d esplorator%s." % [avv.size(), "e" if avv.size() == 1 else "i"])
				"squalo":
					for a in nuot:
						_elimina_avv(s, a, "squalo")
						cambiato = true
					if not nuot.is_empty():
						_log(s, "Lo Squalo azzanna %d nuotator%s." % [nuot.size(), "e" if nuot.size() == 1 else "i"])
				"kraken":
					for a in nuot:
						_elimina_avv(s, a, "kraken")
						cambiato = true
					if not nuot.is_empty():
						_log(s, "Il Kraken trascina sott'acqua %d nuotator%s." % [nuot.size(), "e" if nuot.size() == 1 else "i"])
				"balena":
					if z != null:
						_log(s, "La Balena rovescia una zattera: chi era a bordo finisce in acqua.")
						for a in occupanti(s, z):
							a["st"] = "acqua"
							a["z"] = -1
						_anim(s, {"k": "zattera_via", "z": z["id"], "da": c})
						z["pos"] = -1
						cambiato = true
				"pterodattilo":
					for a in avv:
						_elimina_avv(s, a, "pterodattilo")
						cambiato = true
					if not avv.is_empty():
						_log(s, "Lo Pterodattilo piomba sulla preda.")
				"kaiju":
					if z != null:
						_log(s, "Il Kaiju sfascia una zattera!")
						for a in occupanti(s, z):
							a["st"] = "acqua"
							a["z"] = -1
						_anim(s, {"k": "zattera_via", "z": z["id"], "da": c})
						z["pos"] = -1
						cambiato = true
					var da_spingere := 0
					for a in avv_in(s, c):
						if not destinazioni_spinta(s, {"el": "avv", "id": a["id"], "da": c}).is_empty():
							da_spingere += 1
					for y in cre_in(s, c):
						if y["id"] != x["id"] and not destinazioni_spinta(s, {"el": "cre", "id": y["id"], "da": c}).is_empty():
							da_spingere += 1
					if da_spingere > 0:
						_davanti(s, [{"k": "spinta", "kj": x["id"], "c": c}, {"k": "interazione", "c": c, "rif": rif}])
						return


## Il Kaiju spinge via, uno alla volta, gli esploratori e le altre creature della sua casella.
static func _spinta(s: Dictionary, e: Dictionary) -> void:
	var c: int = e["c"]
	var kj: Dictionary = s["cre"][e["kj"]]
	if kj["pos"] != c:
		return
	var p: int = s["turno"]
	for a in avv_in(s, c):
		var d := {"k": "spingi", "chi": p, "el": "avv", "id": a["id"], "da": c, "kj": kj["id"]}
		if destinazioni_spinta(s, d).is_empty():
			continue
		s["dec"] = d
		return
	for y in cre_in(s, c):
		if y["id"] == kj["id"]:
			continue
		var d := {"k": "spingi", "chi": p, "el": "cre", "id": y["id"], "da": c, "kj": kj["id"]}
		if destinazioni_spinta(s, d).is_empty():
			continue
		s["dec"] = d
		return

# ------------------------------------------------------------------ descrizioni

## Testo di un'opzione per pulsanti, telefoni e diario.
static func testo(s: Dictionary, o: Dictionary) -> String:
	match o["k"]:
		"schiera":
			var a: Dictionary = s["avv"][o["id"]]
			return "Esploratore %s da %s" % [Dati.NOMI_COLORE[a["col"]], "cuore" if a["v"] == 0 else str(a["v"])]
		"posa_zattera":
			return "Zattera qui"
		"muovi":
			return "A piedi" if o["m"] == "piedi" else "A nuoto"
		"zattera":
			return "Sposta la zattera"
		"fine":
			return "Fine movimenti"
		"abilita":
			return Dati.RETRI[o["b"]]["nome"]
		"annulla":
			return "Annulla"
		"rimuovi":
			return "Togli questa tessera"
		"tira":
			return "Tira il dado"
		"tipo":
			return Dati.CREATURE[o["tipo"]]["nome"]
		"quale":
			return "Questa creatura"
		"quale_zattera":
			return "Questa zattera"
		"posa_uovo":
			return "Uovo qui"
		"kraken":
			return "Questo esploratore"
		"spingi":
			return "Spingi qui"
		"repellente":
			return "Usa il Repellente"
		"rinuncia":
			return "Non usarlo"
		"dado_abil":
			return "Tira il dado"
	return o["k"]


## Testo della decisione in corso (chi deve fare cosa).
static func titolo(s: Dictionary) -> String:
	var d: Dictionary = s["dec"]
	if s["fine"]:
		return "Partita finita"
	if d.is_empty():
		return ""
	var n := nome_g(s, d["chi"])
	match d["k"]:
		"schiera":
			return "%s: scegli un esploratore e mettilo su una tessera libera" % n
		"posa_zattera":
			return "%s: metti una zattera in acqua accanto all'isola" % n
		"azione":
			if s["mosse"] > 0:
				return "%s: %d moviment%s (esploratori o zattere)" % [n, s["mosse"], "o" if s["mosse"] == 1 else "i"]
			return "%s: puoi ancora usare le tue abilità" % n
		"abil":
			return "%s: %s" % [n, Dati.RETRI[d["b"]]["testo"]]
		"rimuovi":
			return "%s: l'acqua sale, togli una tessera %s" % [n, Dati.NOMI_TERRENO[s["tess"][tessere_rimovibili(s)[0]]["t"]].to_lower()]
		"tira":
			return "%s: tira il dado delle creature" % n
		"muovi_cre":
			return "%s: muovi una creatura %s" % [n, Dati.NOMI_DADO[d["col"]]]
		"tipo":
			return "%s: quale creatura entra in gioco?" % n
		"quale":
			return "%s: quale creatura si sposta qui?" % n
		"quale_zattera":
			return "%s: quale zattera vuota arriva qui?" % n
		"posa_uovo":
			return "%s: metti l'Uovo su una casella d'acqua" % n
		"kraken":
			return "%s: il Kraken deve afferrare un esploratore vicino" % n
		"spingi":
			return "%s: dove spinge il Kaiju %s?" % [n, "questo esploratore" if d["el"] == "avv" else "questa creatura"]
		"reazione":
			return "%s: un tuo esploratore è in pericolo! Vuoi usare il Repellente?" % n
	return n
