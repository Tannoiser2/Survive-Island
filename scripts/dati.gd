class_name Dati
extends RefCounted
## Tabellone, tessere, creature e testi fissi di Survive the Island (base, Monster Pack, BFF).
##
## Coordinate «a colonna doppia»: ogni esagono (a punta in alto) ha riga r (da -6 a 6) e colonna dc;
## nelle righe pari dc è pari, nelle dispari è dispari. I vicini sono (±2,0) e (±1,±1).
## Le celle 0..N-1 sono gli esagoni del mare; N..N+3 sono le quattro Isole di Salvataggio negli angoli.

const DIREZIONI := [Vector2i(2, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-2, 0), Vector2i(-1, -1), Vector2i(1, -1)]

const COLORI := ["rosso", "arancio", "giallo", "viola", "blu"]
const NOMI_COLORE := {"rosso": "Rosso", "arancio": "Arancio", "giallo": "Giallo", "viola": "Viola", "blu": "Azzurro"}
const TINTE := {
	"rosso": Color("e8423f"), "arancio": Color("f28a5e"), "giallo": Color("f7d93a"),
	"viola": Color("7a55b0"), "blu": Color("5fb8e8"),
}

## Isole di Salvataggio (angoli): le due caselle con il pontile che le toccano.
const ANGOLI := [
	[Vector2i(-9, -5), Vector2i(-10, -4)],   # in alto a sinistra
	[Vector2i(9, -5), Vector2i(10, -4)],     # in alto a destra
	[Vector2i(-10, 4), Vector2i(-9, 5)],     # in basso a sinistra
	[Vector2i(9, 5), Vector2i(10, 4)],       # in basso a destra
]
const NOMI_ANGOLI := ["Isola di Nord-Ovest", "Isola di Nord-Est", "Isola di Sud-Ovest", "Isola di Sud-Est"]

const PARTENZA_SERPENTI := [Vector2i(0, 0), Vector2i(-9, -5), Vector2i(10, -4), Vector2i(-10, 4), Vector2i(9, 5)]
const PARTENZA_KRAKEN := [Vector2i(-7, -5), Vector2i(7, -5), Vector2i(-7, 5), Vector2i(7, 5)]

## Tessere dell'isola: quante per tipo di terreno e retro.
const TESSERE_BASE := {
	"spiaggia": {"verde": 3, "blu": 3, "zattera": 1, "remi": 2, "delfino": 3, "dado": 2, "repellente": 2},
	"foresta": {"verde": 3, "blu": 2, "zattera": 3, "vortice": 2, "delfino": 1, "tuffo": 2, "dado": 2, "repellente": 1},
	"montagna": {"vortice": 4, "vulcano": 4},
}
const ORDINE_TERRENI := ["spiaggia", "foresta", "montagna"]
const NOMI_TERRENO := {"spiaggia": "Spiaggia", "foresta": "Foresta", "montagna": "Montagna"}

## Retro delle tessere: effetto (subito) o abilità (da tenere).
const RETRI := {
	"verde": {"nome": "Creatura verde", "tipo": "effetto", "testo": "Metti su questa casella una creatura verde (Squalo o Pterodattilo). Se sono già tutte in gioco, spostane qui una."},
	"blu": {"nome": "Creatura blu", "tipo": "effetto", "testo": "Metti su questa casella una creatura blu (Kaiju o Balena). Se sono già tutte in gioco, spostane qui una."},
	"zattera": {"nome": "Zattera", "tipo": "effetto", "testo": "Metti una zattera su questa casella. Se la riserva è vuota, spostaci una zattera vuota già in gioco."},
	"vortice": {"nome": "Vortice", "tipo": "effetto", "testo": "Toglie dal tabellone tutto ciò che c'è su questa casella e sulle caselle d'acqua vicine: avventurieri, creature, zattere e uova."},
	"vulcano": {"nome": "Vulcano", "tipo": "effetto", "testo": "Toglie tutto ciò che c'è su questa casella; il Vulcano resta scoperto e la casella non si può più usare. Al terzo Vulcano la partita finisce."},
	"piranha": {"nome": "Piranha", "tipo": "effetto", "testo": "La tessera resta scoperta e vale come acqua: elimina tutto ciò che vi entra. Le 5 tessere Piranha verdi vanno ai giocatori, una a testa a partire da te."},
	"uovo": {"nome": "Uovo", "tipo": "effetto", "testo": "Metti un Uovo su una casella d'acqua qualsiasi. All'inizio del tuo prossimo turno tira il dado: dall'uovo nasce una creatura di quel colore."},
	"remi": {"nome": "Remi", "tipo": "abilita", "testo": "Muovi di 1 o 2 caselle una zattera vuota o che controlli."},
	"delfino": {"nome": "Delfino", "tipo": "abilita", "testo": "Muovi un tuo nuotatore di 1 o 2 caselle d'acqua. Può finire su terra o su una zattera."},
	"tuffo": {"nome": "Tuffo", "tipo": "abilita", "testo": "Sposta una creatura qualsiasi su una casella d'acqua vuota."},
	"dado": {"nome": "Dado delle creature", "tipo": "abilita", "testo": "Tira il dado e muovi la creatura del colore uscito."},
	"repellente": {"nome": "Repellente", "tipo": "abilita", "testo": "In qualsiasi momento, se un tuo avventuriero è sulla stessa casella di uno Squalo o di un Kaiju: togli la creatura dal tabellone."},
	"piranha_verde": {"nome": "Piranha", "tipo": "abilita", "testo": "Metti questa tessera su una casella d'acqua vicina a un'altra tessera Piranha. Elimina tutto ciò che vi entra."},
}

## Creature: colore del dado, gittata, dove si muove.
const CREATURE := {
	"serpente": {"nome": "Serpente marino", "plur": "Serpenti marini", "colore": "rosso", "min": 1, "max": 1, "terra": false, "pezzi": 5, "pezzi2": 3,
		"testo": "Si muove di 1 casella d'acqua. Elimina le zattere e tutti gli avventurieri (anche i nuotatori)."},
	"kraken": {"nome": "Kraken", "plur": "Kraken", "colore": "rosso", "min": 1, "max": 1, "terra": false, "pezzi": 4, "pezzi2": 2,
		"testo": "Si muove di 1 casella d'acqua ed elimina i nuotatori; poi, con un tentacolo, elimina un avventuriero sulla sua casella o su una vicina."},
	"squalo": {"nome": "Squalo", "plur": "Squali", "colore": "verde", "min": 1, "max": 2, "terra": false, "pezzi": 6, "pezzi2": 3,
		"testo": "Si muove di 1 o 2 caselle d'acqua. Elimina i nuotatori."},
	"pterodattilo": {"nome": "Pterodattilo", "plur": "Pterodattili", "colore": "verde", "min": 1, "max": 99, "terra": true, "pezzi": 3, "pezzi2": 2,
		"testo": "Vola in linea retta in una delle 6 direzioni, di quante caselle vuoi. Si ferma su acqua o terra con al massimo un avventuriero e lo elimina."},
	"kaiju": {"nome": "Kaiju", "plur": "Kaiju", "colore": "blu", "min": 1, "max": 2, "terra": true, "pezzi": 2, "pezzi2": 2,
		"testo": "Si muove di 1 o 2 caselle d'acqua o di terra. Elimina le zattere, spinge via gli avventurieri e scaccia le altre creature."},
	"balena": {"nome": "Balena", "plur": "Balene", "colore": "blu", "min": 1, "max": 3, "terra": false, "pezzi": 5, "pezzi2": 3,
		"testo": "Si muove da 1 a 3 caselle d'acqua. Elimina le zattere."},
}
const COLORI_DADO := ["rosso", "verde", "blu", "rosso", "verde", "blu"]
const NOMI_DADO := {"rosso": "rosso", "verde": "verde", "blu": "blu"}
const TINTE_DADO := {"rosso": Color("b3222e"), "verde": Color("2f9a3a"), "blu": Color("2d5fa8")}

const ZATTERE := 12
const POSTI_ZATTERA := 3
const VALORI := [1, 1, 2, 2, 3, 3, 4, 4, 5, 5]

static var celle: Array = []          # Vector2i(dc, r) per ogni casella di mare (e N.. per gli angoli)
static var indice := {}               # Vector2i -> indice
static var vicini: Array = []         # indice -> Array[int] (solo caselle di mare)
static var salva_da: Array = []       # indice -> angolo raggiungibile (-1 se nessuno)
static var isola: Array = []          # indici delle 40 caselle dell'isola
static var dist_salvo: Array = []     # indice -> passi per arrivare a un'Isola di Salvataggio
static var entro_r: Array = []       # indice -> [caselle a distanza <=1, <=2, <=3]
static var N := 0
static var _pronto := false


static func prepara() -> void:
	if _pronto:
		return
	_pronto = true
	for r in range(-6, 7):
		var lim := 6 if absi(r) == 6 else (10 if r % 2 == 0 else 9)
		var dc := -lim
		while dc <= lim:
			var v := Vector2i(dc, r)
			indice[v] = celle.size()
			celle.append(v)
			dc += 2
	N = celle.size()
	for c in celle:
		var l := []
		for d in DIREZIONI:
			var w: Vector2i = c + d
			if indice.has(w):
				l.append(indice[w])
		vicini.append(l)
	salva_da.resize(N + 4)
	salva_da.fill(-1)
	for a in 4:
		celle.append(Vector2i(999 + a, 999))
		vicini.append([])
		for v in ANGOLI[a]:
			salva_da[indice[v]] = a
			vicini[N + a].append(indice[v])
	for c in N:
		var v: Vector2i = celle[c]
		var r := absi(v.y)
		var dc := absi(v.x)
		var dentro := false
		if r == 0:
			dentro = dc >= 2 and dc <= 6
		elif r == 1:
			dentro = dc <= 7
		elif r == 2:
			dentro = dc <= 4
		elif r == 3:
			dentro = dc <= 3
		if dentro:
			isola.append(c)
	for c in N:
		var l := [[], [], []]
		for w in N:
			var d := distanza(c, w)
			for r in 3:
				if d <= r + 1:
					l[r].append(w)
		entro_r.append(l)
	# distanza (in passi) da ogni casella all'Isola di Salvataggio più vicina
	dist_salvo.resize(N)
	dist_salvo.fill(99)
	var coda := []
	for c in N:
		if salva_da[c] >= 0:
			dist_salvo[c] = 1
			coda.append(c)
	while not coda.is_empty():
		var c: int = coda.pop_front()
		for w in vicini[c]:
			if dist_salvo[w] > dist_salvo[c] + 1:
				dist_salvo[w] = dist_salvo[c] + 1
				coda.append(w)


static func distanza(a: int, b: int) -> int:
	var p: Vector2i = celle[a]
	var q: Vector2i = celle[b]
	var dr := absi(p.y - q.y)
	var dcol := absi(p.x - q.x)
	return dr + maxi(0, (dcol - dr) / 2)


static func cella(v: Vector2i) -> int:
	return indice.get(v, -1)


## Posizione del centro della casella sul tabellone, in frazione del lato (0..1).
## Gli angoli (Isole di Salvataggio) stanno vicino ai pontili.
static func uv(c: int) -> Vector2:
	if c >= N:
		var a := c - N
		return [Vector2(0.075, 0.09), Vector2(0.925, 0.09), Vector2(0.075, 0.91), Vector2(0.925, 0.91)][a]
	var v: Vector2i = celle[c]
	return Vector2(0.5 + v.x * PASSO_X, 0.5 + v.y * PASSO_Y)

const PASSO_X := 58.5 / 1400.0
const PASSO_Y := 101.3 / 1400.0


## Linea retta da una casella in una direzione (per lo Pterodattilo).
static func linea(c: int, d: int) -> Array:
	var l := []
	var v: Vector2i = celle[c]
	while true:
		v += DIREZIONI[d]
		if not indice.has(v):
			break
		l.append(indice[v])
	return l


static func immagine_retro(b: String) -> String:
	return "res://assets/img/tessere/retro_%s.png" % b


static func immagine_fronte(t: String) -> String:
	return "res://assets/img/tessere/fronte_%s.png" % t
