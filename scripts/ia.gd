class_name IA
extends RefCounted
## Esploratori del computer. Tre forze:
##   1 Mozzo       sceglie la mossa che sembra migliore subito, con un po' di distrazione
##   2 Navigatore  prova le sequenze di movimenti più promettenti (ricerca a fascio)
##   3 Capitano    fascio più largo, attacchi mirati al giocatore in testa, uso accorto delle abilità
##
## Non bara: conosce i valori dei propri esploratori (li ha memorizzati) ma non quelli degli altri
## (per loro usa la media) e non sa cosa c'è sotto le tessere ancora sull'isola.
##
## Linee guida raccolte da recensioni, guide e partite di Survive (Escape from Atlantis / the Island):
## - i tesori alti vanno su montagne e foreste vicine al bordo giusto: affondano per ultime e lasciano tempo;
## - le zattere vanno occupate e controllate presto: tre passi a turno contro uno a nuoto;
## - si nuota il meno possibile: in acqua squali, serpenti e kraken fanno strage;
## - le tessere si tolgono dove ci sono esploratori avversari e vicino alle loro zattere;
## - con il dado si colpisce chi è in testa o chi ha più tesori in mare;
## - si tiene da parte il Repellente per salvare i propri pezzi migliori.
##
## Dai registri di 28 partite vinte dai primi in classifica Elo su Board Game Arena (dicembre 2026, docs/analisi_bga.md):
## - si schierano prima i 5, poi i 4... e gli 1 per ultimi; i 4 e i 5 sempre sulla costa, più vicini alla salvezza;
## - più del 90% dei salvataggi avviene con le zattere: si riempie una zattera, la si porta fino all'isola e si scende;
## - si usano quasi sempre tutti i movimenti; i primi salvataggi arrivano verso metà partita;
## - le tessere si tolgono sotto gli avversari (un quarto delle volte) e mai sotto i propri esploratori;
## - con le creature si colpiscono quasi solo gli avversari (149 eliminati contro 16 propri).

const VALORE_MEDIO := 3.0


static func scegli(s: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	var ops := Motore.opzioni(s)
	if ops.is_empty():
		return {}
	if ops.size() == 1:
		return ops[0]
	var d: Dictionary = s["dec"]
	var p: int = d["chi"]
	var forza: int = s["giocatori"][p].get("forza", 2)
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = int(s.get("rng", 1)) + int(s.get("n", 0)) * 7919
	match d["k"]:
		"schiera":
			return _schiera(s, p, ops, rng, forza)
		"posa_zattera":
			return _posa_zattera(s, p, ops, rng)
		"azione":
			return _azione(s, p, rng, forza)
		"rimuovi":
			return _rimuovi(s, p, ops, rng, forza)
		"tira":
			return ops[0]
		"reazione":
			return _reazione(s, p, d)
	return _migliore_simulato(s, p, ops, rng, forza)

# ------------------------------------------------------------------ valutazione

static func clona(s: Dictionary) -> Dictionary:
	var l = s["log"]
	var a = s["anim"]
	s["log"] = []
	s["anim"] = []
	var c: Dictionary = s.duplicate(true)
	c["rng"] = randi() & 0x7fffffff
	c["sim"] = true     # niente sbirciate nel futuro: il dado simulato è un dado nuovo
	s["log"] = l
	s["anim"] = a
	return c


static func valore_noto(s: Dictionary, a: Dictionary, p: int) -> float:
	if s["giocatori"][p]["colori"].has(a["col"]):
		return 4.0 if a["v"] == 0 else float(a["v"])
	return VALORE_MEDIO


## Punteggio atteso di ciascun giocatore secondo quello che sa p.
## Modello «a movimenti»: ogni giocatore ha circa 3 movimenti per ogni turno che gli resta; ogni esploratore
## costa un certo numero di movimenti per arrivare in salvo (le zattere dividono il costo fra chi è a bordo).
## I movimenti vanno prima ai tesori che rendono di più per movimento: chi resta senza movimenti rischia grosso.
static func attesi(s: Dictionary, p: int) -> Array:
	var n: int = s["giocatori"].size()
	var e := []
	e.resize(n)
	e.fill(0.0)
	var pericoli := _mappa_pericoli(s)
	var tessere := 0
	for c in Dati.isola:
		if not s["tess"][c].is_empty():
			tessere += 1
	var turni_totali := maxf(1.0, tessere - 2.6 + 2.6 * (3 - s["vulcani"]) / 3.0 - 1.0)
	var pezzi := []
	for q in n:
		pezzi.append([])
	for a in s["avv"]:
		var q := Motore.giocatore_di(s, a["col"])
		if q < 0:
			continue
		var v := valore_noto(s, a, p)
		if a["st"] == "salvo":
			e[q] += v * (1.05 + pow(11.0, ESP_DIST) * PESO_DIST)
		elif AVV_VIVO.has(a["st"]):
			var cb := _costo(s, a, q, pericoli)
			pezzi[q].append([v, cb[0], cb[1]])
			# premio per la vicinanza (mai negativo: un esploratore vivo vale sempre più di uno perso)
			e[q] += v * pow(maxf(0.0, 11.0 - _distanza_effettiva(s, a, q)), ESP_DIST) * PESO_DIST
	for q in n:
		var miei_turni := ceilf(turni_totali / n) if q != s["turno"] else ceilf(turni_totali / n) + 0.5
		var mosse := 3.0 * miei_turni
		for b in s["giocatori"][q]["abil"]:
			if b in ["remi", "delfino"]:
				mosse += 1.5
		var l: Array = pezzi[q]
		l.sort_custom(func(x, y): return x[0] / x[1] > y[0] / y[1])
		for k in l:
			var v: float = k[0]
			var costo: float = k[1]
			var base: float = k[2]
			if costo <= mosse:
				mosse -= costo
				e[q] += v * base * 0.95
			else:
				var parte := mosse / costo
				mosse = 0.0
				e[q] += v * base * (0.12 + 0.5 * parte)
	return e

const AVV_VIVO := ["isola", "acqua", "zattera"]
## quanto pesa ogni movimento che manca alla salvezza (spinge a portare avanti i tesori subito)
const PESO_COSTO := 0.0
## quanto pesa ogni casella che separa ciascun esploratore dalla salvezza: una remata avvicina tutti quelli a bordo,
## per questo i migliori di BGA salvano più del 90% dei tesori con le zattere
const PESO_DIST := 0.055
## il premio cresce più che in proporzione avvicinandosi: conviene finire la zattera più vicina invece di spostarle tutte un po'
const ESP_DIST := 1.6


static func _miei_a_bordo(s: Dictionary, z: Dictionary, q: int) -> float:
	var n := 0.0
	for b in Motore.occupanti(s, z):
		if Motore.giocatore_di(s, b["col"]) == q:
			n += 1.0
	return n


## Caselle che separano l'esploratore dalla salvezza: chi è su una zattera che controlla conta la distanza della zattera
## (che lo porta con sé), chi nuota paga un po' di più (in acqua si rischia), chi è a terra un passo in più per imbarcarsi.
static func _distanza_effettiva(s: Dictionary, a: Dictionary, q: int) -> float:
	var d: float = Dati.dist_salvo[a["pos"]]
	match a["st"]:
		"zattera":
			var z = Motore.zat_in(s, a["pos"])
			if z != null and Motore.controlla(s, z, q):
				return d * 0.8
			# zattera condivisa: chi la controlla la porta comunque verso la salvezza (a 3 e 4 giocatori i vincitori
			# di BGA si salvano quasi sempre su zattere con esploratori avversari)
			if z != null and s["giocatori"].size() > 2:
				return d * 0.95 + 0.3
			return d + 0.5
		"acqua":
			return d * 1.25 + 0.5
	return d + 0.6


## [movimenti necessari, probabilità di sopravvivere ai pericoli] di un esploratore.
static func _costo(s: Dictionary, a: Dictionary, q: int, pericoli: Dictionary) -> Array:
	var c: int = a["pos"]
	var d: float = Dati.dist_salvo[c]
	match a["st"]:
		"zattera":
			var z = Motore.zat_in(s, c)
			var bordo := 1
			var mia := false
			if z != null:
				mia = Motore.controlla(s, z, q)
				bordo = 0
				for b in Motore.occupanti(s, z):
					if Motore.giocatore_di(s, b["col"]) == q:
						bordo += 1
			var costo := ((d - 1.0) / maxf(1, bordo) + 1.0) if mia else d + 2.0
			costo = maxf(costo, (d - 1.0) / 3.0)
			var risc: float = pericoli["zatt"].get(c, 0.0)
			return [maxf(0.6, costo), (0.97 if mia else 0.8) * (1.0 - clampf(risc, 0.0, 0.9))]
		"acqua":
			var costo := d * 1.8 + 0.6
			for w in Dati.vicini[c]:
				var z = Motore.zat_in(s, w)
				if z != null and Motore.occupanti(s, z).size() < 3:
					costo = minf(costo, 1.0 + (Dati.dist_salvo[w] - 1.0) / (_miei_a_bordo(s, z, q) + 1.0) + 1.0)
			var risc: float = pericoli["nuot"].get(c, 0.0)
			return [maxf(0.8, costo), 0.75 * (1.0 - clampf(risc, 0.0, 0.92))]
		_:
			var t: String = s["tess"][c].get("t", "spiaggia")
			var costo := d * 1.35 + 1.0
			for w in Dati.vicini[c]:
				var z = Motore.zat_in(s, w)
				if z != null and Motore.occupanti(s, z).size() < 3:
					costo = minf(costo, 1.0 + (Dati.dist_salvo[w] - 1.0) / (_miei_a_bordo(s, z, q) + 1.0) + 1.0)
			var risc: float = pericoli["terra"].get(c, 0.0)
			var affonda := {"spiaggia": 0.85, "foresta": 0.92, "montagna": 0.95}
			return [maxf(1.0, costo), affonda.get(t, 0.9) * (1.0 - clampf(risc, 0.0, 0.9))]


static func valuta(s: Dictionary, p: int) -> float:
	if s["fine"]:
		var pt: Array = s["punti"]
		var mio: float = pt[p]
		var best := -1.0
		for i in pt.size():
			if i != p:
				best = maxf(best, pt[i])
		return (mio - best) * 3.0 + mio
	var e := attesi(s, p)
	var mio: float = e[p]
	var best := 0.0
	var somma := 0.0
	for i in e.size():
		if i == p:
			continue
		best = maxf(best, e[i])
		somma += e[i]
	var media := somma / maxf(1.0, e.size() - 1)
	# in due ogni punto tolto all'avversario vale quanto uno guadagnato; in più giocatori colpire gli altri
	# favorisce soprattutto i terzi: i migliori di BGA lì pensano ai propri tesori
	if e.size() == 2:
		return mio - 0.35 * best - 0.15 * media
	return mio - 0.18 * best - 0.04 * media


## Per ogni casella: quanto è pericolosa per nuotatori, zattere e chi sta sulla terra.
static func _mappa_pericoli(s: Dictionary) -> Dictionary:
	var nuot := {}
	var zatt := {}
	var terra := {}
	for x in s["cre"]:
		if x["pos"] < 0:
			continue
		var c: int = x["pos"]
		match x["tipo"]:
			"serpente":
				_somma_raggio(nuot, c, 1, 0.45)
				_somma_raggio(zatt, c, 1, 0.45)
			"squalo":
				_somma_raggio(nuot, c, 2, 0.4)
			"kraken":
				_somma_raggio(nuot, c, 1, 0.45)
				_somma_raggio(zatt, c, 2, 0.12)
				_somma_raggio(terra, c, 2, 0.1)
			"balena":
				_somma_raggio(zatt, c, 3, 0.25)
			"kaiju":
				_somma_raggio(zatt, c, 2, 0.3)
				_somma_raggio(nuot, c, 2, 0.12)
				_somma_raggio(terra, c, 2, 0.08)
			"pterodattilo":
				for d in 6:
					for w in Dati.linea(c, d):
						nuot[w] = nuot.get(w, 0.0) + 0.12
						zatt[w] = zatt.get(w, 0.0) + 0.1
						terra[w] = terra.get(w, 0.0) + 0.12
	return {"nuot": nuot, "zatt": zatt, "terra": terra}


static func _somma_raggio(m: Dictionary, c: int, r: int, v: float) -> void:
	for w in Dati.entro_r[c][r - 1]:
		m[w] = m.get(w, 0.0) + v * (1.0 if (w == c or Dati.vicini[c].has(w)) else 0.7)


# ------------------------------------------------------------------ schieramento

static func _schiera(s: Dictionary, p: int, ops: Array, rng: RandomNumberGenerator, forza: int) -> Dictionary:
	var best: Dictionary = ops[0]
	var bv := -INF
	var peso_t := {"spiaggia": 0.0, "foresta": 1.0, "montagna": 1.8}
	for o in ops:
		var a: Dictionary = s["avv"][o["id"]]
		var v: float = 4.0 if a["v"] == 0 else float(a["v"])
		var c: int = o["a"]
		var t: String = s["tess"][c]["t"]
		var vic := 0.0
		for w in Dati.vicini[c]:
			if Motore.acqua(s, w):
				vic += 1.0
		# i tesori alti su terreni alti e vicini al bordo; quelli bassi sulle spiagge
		var sc: float = v * (peso_t[t] * 0.9 + vic * 0.35 - Dati.dist_salvo[c] * 0.12) - (5.0 - v) * peso_t[t] * 0.4
		sc += rng.randf() * (2.5 if forza == 1 else 0.6)
		if sc > bv:
			bv = sc
			best = o
	return best


static func _posa_zattera(s: Dictionary, p: int, ops: Array, rng: RandomNumberGenerator) -> Dictionary:
	var best: Dictionary = ops[0]
	var bv := -INF
	var cols: Array = s["giocatori"][p]["colori"]
	for o in ops:
		var c: int = o["a"]
		var sc: float = -Dati.dist_salvo[c] * 0.4
		for w in Dati.vicini[c]:
			for a in Motore.avv_in(s, w):
				sc += (2.0 * valore_noto(s, a, p) / 3.0) if cols.has(a["col"]) else -0.3
			for x in Motore.cre_in(s, w):
				if x["tipo"] == "serpente":
					sc -= 3.0
		sc += rng.randf() * 0.5
		if sc > bv:
			bv = sc
			best = o
	return best

# ------------------------------------------------------------------ movimenti (ricerca a fascio)

static func _azione(s: Dictionary, p: int, rng: RandomNumberGenerator, forza: int) -> Dictionary:
	var larghezza: int = [1, 1, 5, 9][clampi(forza, 1, 3)]
	var rumore: float = [0.0, 0.9, 0.15, 0.0][clampi(forza, 1, 3)]
	var base := valuta(s, p)
	# ogni nodo: [stato, prima opzione, valore]
	var fascio := [[s, {}, base]]
	# fermarsi prima di aver usato i tre movimenti conviene solo se ogni mossa peggiora le cose:
	# i migliori giocatori di BGA usano quasi sempre tutti i movimenti
	var migliore: Array = [{"k": "fine"}, base - 0.6]
	var visti := {}
	for passo in 5:
		var nuovi := []
		for nodo in fascio:
			var st: Dictionary = nodo[0]
			if st["dec"].get("k", "") != "azione" or st["dec"].get("chi", -1) != p:
				continue
			for o in _mosse_candidate(st, p, forza):
				var c := clona(st)
				if o["k"] == "_abil":
					Motore.scegli(c, o["a"])
					if c["dec"].get("k", "") != "abil":
						continue
					Motore.scegli(c, o["b"])
				else:
					Motore.scegli(c, o)
				_risolvi_mie(c, p, rng)
				var chiave := _impronta(c)
				if visti.has(chiave):
					continue
				visti[chiave] = true
				var v := valuta(c, p) + rng.randf() * rumore
				var prima: Dictionary = o if nodo[1].is_empty() else nodo[1]
				nuovi.append([c, prima, v])
				if v > migliore[1]:
					migliore = [prima, v]
		if nuovi.is_empty():
			break
		nuovi.sort_custom(func(x, y): return x[2] > y[2])
		fascio = nuovi.slice(0, larghezza)
	if migliore[0].get("k", "") == "_abil":
		return migliore[0]["a"]
	return migliore[0]


static func _mosse_candidate(s: Dictionary, p: int, forza: int) -> Array:
	var l := []
	for o in Motore.opzioni(s):
		match o["k"]:
			"muovi", "zattera":
				l.append(o)
			"abilita":
				# le abilità si provano come mossa unica (abilità + bersaglio)
				var b: String = o["b"]
				if forza < 2 and b in ["tuffo", "dado"]:
					continue
				var c := clona(s)
				Motore.scegli(c, o)
				var bersagli := Motore.opzioni(c)
				if b == "tuffo":
					bersagli = _tuffi_utili(c, p)
				for o2 in bersagli:
					if o2["k"] != "annulla":
						l.append({"k": "_abil", "a": o, "b": o2})
	return l


## Tuffo: solo le creature che minacciano i propri esploratori, spostate vicino a quelli degli altri.
static func _tuffi_utili(s: Dictionary, p: int) -> Array:
	var cols: Array = s["giocatori"][p]["colori"]
	var miei := []
	var altri := []
	for a in s["avv"]:
		if a["st"] in ["acqua", "zattera"]:
			if cols.has(a["col"]):
				miei.append(a["pos"])
			else:
				altri.append(a["pos"])
	var l := []
	for o in Motore.opzioni(s):
		if o["k"] != "tuffo":
			continue
		var x: Dictionary = s["cre"][o["cr"]]
		var vicino_mio := false
		for c in miei:
			if Dati.distanza(c, x["pos"]) <= 2:
				vicino_mio = true
				break
		if not vicino_mio:
			continue
		var buono := false
		for c in altri:
			if Dati.distanza(c, o["a"]) <= 1:
				buono = true
				break
		if buono:
			l.append(o)
		if l.size() >= 24:
			break
	return l


static func _impronta(s: Dictionary) -> String:
	var t := ""
	for a in s["avv"]:
		t += "%d%s%d," % [a["pos"], a["st"].substr(0, 1), int(a["nu"])]
	for z in s["zat"]:
		t += "%d." % z["pos"]
	for x in s["cre"]:
		t += "%d;" % x["pos"]
	return t + str(s["mosse"]) + str(s["giocatori"][s["turno"]]["abil"].size())


## Quando una mia scelta porta a un'altra mia scelta (Kraken, Kaiju, zattera...), risolve al meglio subito.
static func _risolvi_mie(s: Dictionary, p: int, rng: RandomNumberGenerator) -> void:
	for i in 6:
		var d: Dictionary = s["dec"]
		if d.is_empty() or d.get("chi", -1) != p or d["k"] in ["azione", "rimuovi", "tira", "muovi_cre"]:
			return
		var ops := Motore.opzioni(s)
		if ops.is_empty():
			return
		Motore.scegli(s, _migliore_rapido(s, p, ops))


static func _migliore_rapido(s: Dictionary, p: int, ops: Array) -> Dictionary:
	var best: Dictionary = ops[0]
	var bv := -INF
	for o in ops:
		if o["k"] == "annulla":
			continue
		var c := clona(s)
		Motore.scegli(c, o)
		var v := valuta(c, p)
		if v > bv:
			bv = v
			best = o
	return best


static func _migliore_simulato(s: Dictionary, p: int, ops: Array, rng: RandomNumberGenerator, forza: int) -> Dictionary:
	var best: Dictionary = ops[0]
	var bv := -INF
	var rumore: float = [0.0, 1.2, 0.2, 0.0][clampi(forza, 1, 3)]
	for o in ops:
		if o["k"] == "annulla" and ops.size() > 1:
			continue
		var c := clona(s)
		Motore.scegli(c, o)
		_risolvi_mie(c, p, rng)
		var v := valuta(c, p) + rng.randf() * rumore
		if forza >= 3 and s["dec"]["k"] == "muovi_cre":
			v += _danno_al_leader(s, c, p) * 0.4
		if v > bv:
			bv = v
			best = o
	return best


## Quanto ha perso il giocatore in testa (tra gli avversari) passando da s0 a s1.
static func _danno_al_leader(s0: Dictionary, s1: Dictionary, p: int) -> float:
	var e0 := attesi(s0, p)
	var e1 := attesi(s1, p)
	var leader := -1
	var best := -1.0
	for i in e0.size():
		if i != p and e0[i] > best:
			best = e0[i]
			leader = i
	if leader < 0:
		return 0.0
	return e0[leader] - e1[leader]

# ------------------------------------------------------------------ marea

static func _rimuovi(s: Dictionary, p: int, ops: Array, rng: RandomNumberGenerator, forza: int) -> Dictionary:
	var best: Dictionary = ops[0]
	var bv := -INF
	var rumore: float = [0.0, 1.0, 0.15, 0.0][clampi(forza, 1, 3)]
	for o in ops:
		# simula solo l'acqua che sale (non sa cosa c'è sotto la tessera)
		var c := clona(s)
		var cc: int = o["a"]
		c["tess"][cc] = {}
		for a in Motore.avv_in(c, cc):
			a["st"] = "acqua"
		var v := valuta(c, p) + rng.randf() * rumore
		# le tessere vicine all'acqua aperta liberano spazio alle proprie zattere
		if v > bv:
			bv = v
			best = o
	return best


static func _reazione(s: Dictionary, p: int, d: Dictionary) -> Dictionary:
	var rischio := 0.0
	var x: Dictionary = s["cre"][d["cr"]]
	for a in Motore.avv_in(s, d["c"]):
		if s["giocatori"][p]["colori"].has(a["col"]):
			if x["tipo"] == "kaiju" or a["st"] == "acqua":
				rischio += valore_noto(s, a, p)
	if rischio >= 3.0:
		return {"k": "repellente", "cr": d["cr"]}
	return {"k": "rinuncia"}
