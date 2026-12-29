class_name Tutorial
extends Control
## Tutorial a turni guidati: una partita vera (sempre la stessa) contro il computer, con un fumetto che spiega
## ogni passo e fa provare una cosa alla volta. Le mosse non previste dal passo vengono rifiutate con un consiglio.

var main: Node
var passo := 0
var fumetto: PanelContainer
var lbl: RichTextLabel
var btn: Button
var attende_avanti := false
var auto_schiera := false
var auto_zattere := false
var visti := {}
var _contati := 0

## [testo, condizione per proseguire, filtro sulle mosse permesse]
## condizione: "avanti" (pulsante), oppure il tipo di decisione che deve arrivare
var PASSI := [
	{"t": "[b]Benvenuto sull'isola che affonda![/b]\nIn questo tutorial giochi contro un esploratore del computer. Ognuno guida un solo colore (nel gioco vero, in due si guidano due colori a testa). Ti spiego tutto un passo alla volta.", "su": "avanti"},
	{"t": "[b]Preparazione: lo schieramento.[/b]\nA destra ci sono i tuoi esploratori con il valore del loro tesoro. Tocca un gettone (prova con il [b]5[/b]) e poi una tessera libera dell'isola, evidenziata in giallo.\n[i]Consiglio: i tesori alti stanno meglio su foreste e montagne, che affondano per ultime.[/i]", "fai": "schiera", "volte": 1},
	{"t": "Bene! A turno ognuno mette un esploratore. Mettine ancora uno, poi completo io lo schieramento per farti risparmiare tempo.\n[color=#a3141e]Ricorda: nel gioco vero, appena comincia la partita i valori non si guardano più![/color]", "fai": "schiera", "volte": 1},
	{"t": "Ora le [b]zattere[/b]: si mettono su caselle d'acqua vuote vicine all'isola. Ogni zattera porta 3 esploratori e con le zattere si va molto più veloci che a nuoto. Tocca una casella gialla.", "fai": "posa_zattera", "volte": 1, "auto": true},
	{"t": "[b]Comincia la partita![/b] Il turno ha tre fasi: [b]1. Azioni[/b], [b]2. Marea[/b], [b]3. Creature[/b] (le vedi nella barra in alto).\nNelle Azioni hai [b]3 movimenti[/b] da dividere fra esploratori e zattere.", "su": "avanti", "aspetta": "azione"},
	{"t": "[b]Muovere a piedi:[/b] da una tessera a una tessera vicina (o su una zattera, o su un'Isola di Salvataggio). Tocca un tuo esploratore e poi una casella verde.", "fai": "muovi", "m": "piedi"},
	{"t": "[b]Muovere a nuoto:[/b] quando parti o arrivi in acqua stai nuotando. Ogni esploratore nuota [b]una volta sola per turno[/b], e in acqua gli Squali e i Serpenti sono pericolosi!\nSe un esploratore arriva sulla casella di una zattera con posto, sale subito a bordo. Prova a muovere un esploratore verso il mare o verso una zattera.", "fai": "muovi"},
	{"t": "[b]Muovere una zattera:[/b] puoi muovere una zattera vuota o una che controlli (a bordo hai almeno tanti esploratori quanti ogni avversario). Chi è a bordo viaggia con lei. Usa l'ultimo movimento come preferisci.", "fai": "*azione"},
	{"t": "[b]2. Marea.[/b] L'acqua sale: devi togliere una tessera fra le più basse rimaste (prima tutte le spiagge, poi le foreste, poi le montagne). Chi c'era sopra finisce in acqua!\nTocca una spiaggia, magari vicino agli esploratori avversari.", "fai": "rimuovi", "aspetta": "rimuovi"},
	{"t": "Sotto la tessera c'era qualcosa: un [b]effetto[/b] (bordo rosso) succede subito; un'[b]abilità[/b] (bordo verde) la tieni in mano e la usi in un tuo turno successivo, toccandola nel pannello.", "su": "avanti"},
	{"t": "[b]3. Creature.[/b] Tira il dado: se la creatura di quel colore è sul tabellone, devi muoverla tu. Usala contro gli avversari!", "fai": "tira", "aspetta": "tira"},
	{"t": "Se è uscito un colore con creature in gioco, toccane una e poi la casella dove mandarla. Le creature si fermano appena incontrano qualcosa da mangiare.", "fai": "*", "aspetta_o": "muovi_cre"},
	{"t": "Adesso gioca il computer: guarda cosa fa. Quando tocca di nuovo a te, prova a portare gli esploratori sulle zattere e le zattere verso le [b]Isole di Salvataggio[/b] negli angoli (si entra dalle caselle con il pontile).", "su": "avanti"},
	{"t": "[b]Ora giochi da solo![/b] Ti avviserò quando succede qualcosa di nuovo. Puoi aprire il [b]Regolamento[/b] in alto in qualsiasi momento. Buona fuga!", "su": "avanti", "aspetta": "azione_mia"},
]


func configurazione() -> Dictionary:
	return {"giocatori": [
		{"nome": "Tu", "tipo": "umano", "forza": 2, "colori": ["rosso"]},
		{"nome": "Capitan Jean", "tipo": "ia", "forza": 1, "colori": ["blu"]}],
		"rosso": ["serpente"], "verde": ["squalo"], "blu": ["kaiju"], "seme": 4242, "primo": 0,
		"dadi_forzati": ["verde", "rosso", "verde", "blu"], "visibili": true}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fumetto = PanelContainer.new()
	var st := Tema.carta(18)
	st.bg_color = Color("fff4d2")
	st.border_color = Tema.VIOLA
	st.set_border_width_all(4)
	fumetto.add_theme_stylebox_override("panel", st)
	fumetto.anchor_left = 0.015
	fumetto.anchor_right = 0.5
	fumetto.anchor_top = 1.0
	fumetto.anchor_bottom = 1.0
	fumetto.offset_top = -330
	fumetto.offset_bottom = -20
	fumetto.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(fumetto)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	fumetto.add_child(v)
	var testa := HBoxContainer.new()
	v.add_child(testa)
	testa.add_child(Tema.fascia("Tutorial", 26))
	lbl = Tema.testo_ricco("", 25)
	lbl.custom_minimum_size.x = 600
	v.add_child(lbl)
	btn = Tema.pulsante("Avanti", _avanti, 26)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(btn)


func inizia() -> void:
	passo = 0
	_mostra()


func _mostra() -> void:
	if passo >= PASSI.size():
		fumetto.visible = false
		return
	var p: Dictionary = PASSI[passo]
	lbl.text = p["t"]
	attende_avanti = p.get("su", "") == "avanti"
	btn.visible = attende_avanti
	fumetto.visible = true
	_contati = 0


func _avanti() -> void:
	passo += 1
	_mostra()


func dico(t: String) -> void:
	lbl.text = t
	btn.visible = true
	attende_avanti = true
	fumetto.visible = true
	# dopo un avviso si torna al gioco libero
	passo = PASSI.size()


func blocca() -> bool:
	return attende_avanti and fumetto.visible


## Il computer gioca le scelte del tutorial (e quelle dell'umano quando lo schieramento è automatico).
func scelta_ia(_s: Dictionary, o: Dictionary) -> Dictionary:
	return o


func permesso(s: Dictionary, o: Dictionary) -> bool:
	if passo >= PASSI.size():
		return true
	var p: Dictionary = PASSI[passo]
	if attende_avanti:
		return false
	var fai: String = p.get("fai", "*")
	if fai == "*" or fai == "*azione":
		return true
	if o["k"] != fai:
		return false
	if p.has("m") and o.get("m", "") != p["m"]:
		return false
	return true


func consiglio() -> String:
	if passo < PASSI.size():
		return PASSI[passo]["t"]
	return ""


func dopo_scelta(s: Dictionary, o: Dictionary) -> void:
	# avvisi delle novità (una volta sola)
	for e in s["anim"]:
		var k: String = e["k"]
		var chiave := ""
		var t := ""
		match k:
			"salvo":
				chiave = "salvo"
				t = "[b]In salvo![/b] Un esploratore ha raggiunto un'Isola di Salvataggio: il suo tesoro conta a fine partita."
			"morto":
				chiave = "morto"
				t = "Un esploratore è stato eliminato. Attento ai nuotatori: Squali e Serpenti non perdonano!"
			"abil_presa":
				if e["p"] == 0:
					chiave = "abil"
					t = "Hai preso una [b]tessera abilità[/b]: la trovi nel pannello a destra. Toccala in un tuo turno per usarla."
			"vulcano":
				chiave = "vulcano"
				t = "[b]Un Vulcano![/b] Quando ne esplodono 3 la partita finisce e chi non è in salvo è perso."
	if passo >= PASSI.size():
		return
	var p: Dictionary = PASSI[passo]
	if p.has("fai") and (p["fai"] == "*" or p["fai"] == "*azione" or o["k"] == p["fai"]):
		_contati += 1
		if _contati >= int(p.get("volte", 1)):
			if p["fai"] == "schiera" and passo == 2:
				auto_schiera = true
			if p.get("auto", false):
				auto_zattere = true
			passo += 1
			_mostra()


func aggiorna(s: Dictionary) -> void:
	if passo >= PASSI.size():
		return
	var p: Dictionary = PASSI[passo]
	# alcuni passi aspettano che arrivi il momento giusto
	var asp: String = p.get("aspetta", "")
	var dec: Dictionary = s["dec"]
	if asp == "azione" and not (dec.get("k", "") == "azione" and dec.get("chi", -1) == 0):
		fumetto.visible = false
	elif asp == "azione_mia" and not (dec.get("chi", -1) == 0):
		fumetto.visible = false
	elif asp != "" and asp not in ["azione", "azione_mia"] and dec.get("k", "") != asp:
		fumetto.visible = false
	else:
		fumetto.visible = true
	if p.has("aspetta_o"):
		if dec.get("k", "") != p["aspetta_o"] or dec.get("chi", -1) != 0:
			# niente creature da muovere: si va avanti
			if dec.get("chi", -1) != 0 or dec.get("k", "") in ["azione", "rimuovi", "tira"]:
				passo += 1
				_mostra()


func _process(_dt: float) -> void:
	if main == null or main.s.is_empty():
		return
	var s: Dictionary = main.s
	var dec: Dictionary = s["dec"]
	if dec.is_empty() or not main.coda_anim.is_empty() or main.attesa > 0.0:
		return
	if dec.get("chi", -1) == 0 and ((auto_schiera and dec["k"] == "schiera") or (auto_zattere and dec["k"] == "posa_zattera")):
		main._applica(IA.scegli(s), true)
