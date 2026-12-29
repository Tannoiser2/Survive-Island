extends Control
## Survive the Island — schermo principale: avvio, menu dei posti, partita (2D e 3D), telefoni, online, fine partita.
##
## Chi decide: s.dec.chi è l'indice del giocatore. Se è del computer pensa l'IA (solo su chi ospita);
## se è umano senza telefono si gioca su questo schermo; se ha un telefono (o è un ospite online) si aspetta la sua mossa.

const VERSIONE := "1.0"
const TIPI_POSTO := ["Umano", "IA Mozzo", "IA Navigatore", "IA Capitano", "Nessuno"]
const DURATE := {"avv": 0.42, "zattera": 0.45, "cre": 0.55, "cre_nuova": 0.7, "tessera": 1.25, "dado": 1.0, "morto": 0.55,
	"salvo": 0.6, "schiera": 0.12, "zattera_nuova": 0.25, "vortice": 1.0, "vulcano": 1.3, "spinto": 0.45, "turno": 0.35,
	"abilita": 0.7, "uovo": 0.5, "piranha": 0.6, "zattera_via": 0.4, "cre_via": 0.4, "uovo_via": 0.3, "fine": 0.3}
## in 3D alcune animazioni (morti, zattere rovesciate, tessere che affondano) hanno bisogno di più tempo
const DURATE_3D := {"morto": 1.25, "zattera_via": 1.0, "tessera": 1.9}

var s: Dictionary = {}
var rete: Rete
var suoni: Suoni
var tavola: Tavola2D
var mondo: Mondo3D
var vista3d := false
var modo := "locale"            # locale | ospite
var velocita := 1.0
var storia := []                # foto di ogni evento, per il replay finale
var registro := {}              # LOG della partita, per addestrare l'IA
var coda_anim := []
var attesa := 0.0
var pensa := 0.0
var _ui_da_fare := true
var sel := ""                   # pezzo scelto (prima metà di una mossa a due tocchi)
var chip := -1                  # esploratore scelto nello schieramento
var mappa_ops := []             # per ogni opzione: [sorgente, cella]
var ops := []
var posti := []                 # configurazione del menu dei posti
var opzioni_partita := {"rosso": 0, "verde": 0, "blu": 0, "piranha": false, "uova": false, "bff": false, "visibili": false}
var stanza_aperta := false
var telefoni := {}              # uid -> nome
var tutorial: Tutorial
var replay_attivo := false
var _replay_i := 0
var _replay_t := 0.0

# nodi dell'interfaccia
var radice: Control
var schermo: Control
var pannello: VBoxContainer
var box_giocatori: VBoxContainer
var lbl_titolo: RichTextLabel
var box_comandi: HFlowContainer
var box_tessere: HFlowContainer
var box_chip: HFlowContainer
var lbl_diario: RichTextLabel
var barra_fasi: HBoxContainer
var lbl_vulcani: Label
var dado_grande: TextureRect
var picker: PanelContainer
var avviso: PanelContainer
var area_tavola: Control
var qr: QR
var lbl_stanza: Label
var box_stanza: VBoxContainer
var lbl_codice: Label


func _ready() -> void:
	Dati.prepara()
	theme = Tema.tema()
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento_rete)
	suoni = Suoni.new()
	add_child(suoni)
	_posti_predefiniti()
	var par := rete.parametri()
	if par.has("s"):
		_entra_online(str(par["s"]), str(par.get("nome", "Ospite")))
		return
	_schermo_avvio()


func _posti_predefiniti() -> void:
	var nomi := ["Anna", "Jean", "Marco", "Sofia", "Luca"]
	posti = []
	for i in 5:
		posti.append({"nome": nomi[i], "tipo": 0 if i == 0 else (2 if i < 4 else 4), "colore": Dati.COLORI[i], "uid": ""})
	var salvato := rete.carica("sti_posti")
	if salvato != "":
		var l = JSON.parse_string(salvato)
		if l is Array and l.size() == 5:
			for i in 5:
				posti[i]["nome"] = str(l[i].get("nome", posti[i]["nome"]))
				posti[i]["tipo"] = int(l[i].get("tipo", posti[i]["tipo"]))
	var op := rete.carica("sti_opzioni")
	if op != "":
		var d = JSON.parse_string(op)
		if d is Dictionary:
			for k in d:
				opzioni_partita[k] = d[k]


func _svuota() -> void:
	for c in get_children():
		if c != rete and c != suoni:
			c.queue_free()
	tavola = null
	mondo = null
	picker = null

# ------------------------------------------------------------------ avvio

func _schermo_avvio() -> void:
	_svuota()
	var fondo := TextureRect.new()
	fondo.texture = load("res://assets/img/copertina.jpg")
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var velo := ColorRect.new()
	velo.color = Color(0.03, 0.06, 0.18, 0.0)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	var grad := TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill_from = Vector2(0, 0)
	g.fill_to = Vector2(0, 1)
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0))
	gr.set_color(1, Color(0.02, 0.05, 0.16, 0.92))
	gr.add_point(0.55, Color(0.02, 0.05, 0.16, 0.15))
	g.gradient = gr
	grad.texture = g
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.anchor_top = 0.62
	box.anchor_bottom = 0.97
	box.anchor_left = 0.2
	box.anchor_right = 0.8
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	var sotto := Tema.etichetta("Fuga dall'isola che affonda", 46, Color("fff1c2"), Tema.titolo)
	sotto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sotto.add_theme_color_override("font_outline_color", Color("2a1545"))
	sotto.add_theme_constant_override("outline_size", 14)
	box.add_child(sotto)
	var info := Tema.etichetta("Un gioco di Julian Courtland-Smith · edizione digitale in italiano con Monster Pack e BFF", 26, Color("e8f2ff"))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	info.add_theme_constant_override("outline_size", 6)
	box.add_child(info)
	var b := Tema.pulsante("Tocca per salpare", _menu, 40)
	b.custom_minimum_size = Vector2(520, 84)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(b)
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "modulate", Color(1, 1, 1, 0.75), 0.9)
	tw.tween_property(b, "modulate", Color.WHITE, 0.9)

# ------------------------------------------------------------------ menu principale

func _menu() -> void:
	_svuota()
	_sfondo_mare()
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 40)
	centro.add_child(riga)
	var cop := TextureRect.new()
	cop.texture = load("res://assets/img/copertina.jpg")
	cop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	cop.custom_minimum_size = Vector2(620, 620)
	riga.add_child(cop)
	var pan := PanelContainer.new()
	pan.custom_minimum_size = Vector2(560, 0)
	riga.add_child(pan)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	pan.add_child(v)
	v.add_child(Tema.fascia("Survive the Island", 40))
	var voci := [
		["Nuova partita", _impostazioni],
		["Riprendi la partita", _riprendi],
		["Tutorial guidato", _avvia_tutorial],
		["Regolamento illustrato", _apri_regolamento],
		["Entra in una partita online", _chiedi_codice],
	]
	for x in voci:
		var b := Tema.pulsante(x[0], x[1], 30)
		b.custom_minimum_size = Vector2(480, 70)
		v.add_child(b)
	if rete.carica("sti_partita") == "":
		v.get_child(2).disabled = true
	var lud := Tema.legno(Tema.pulsante("Torna alla ludoteca", func(): _apri_url("https://tannoiser2.github.io/"), 24))
	v.add_child(lud)
	var ver := Tema.etichetta("versione %s" % VERSIONE, 20, Color("6b4520"))
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(ver)


func _sfondo_mare() -> void:
	var fondo := TextureRect.new()
	fondo.texture = load("res://assets/img/tabellone.jpg")
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.modulate = Color(0.75, 0.8, 0.95)
	add_child(fondo)


func _apri_url(u: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.location.href = '%s'" % u)
	else:
		OS.shell_open(u)

# ------------------------------------------------------------------ menu dei posti e opzioni

func _impostazioni() -> void:
	_svuota()
	_sfondo_mare()
	var marg := MarginContainer.new()
	marg.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		marg.add_theme_constant_override("margin_" + k, 30)
	add_child(marg)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 24)
	marg.add_child(riga)
	# --- posti
	var p1 := PanelContainer.new()
	p1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1.size_flags_stretch_ratio = 1.25
	riga.add_child(p1)
	var v1 := VBoxContainer.new()
	v1.add_theme_constant_override("separation", 12)
	p1.add_child(v1)
	v1.add_child(Tema.fascia("Chi gioca", 34))
	var nota := Tema.etichetta("Da 2 a 5 posti. In due ognuno guida due colori (e quattro zattere). Anche tutti al computer: tu guardi.", 23)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.custom_minimum_size.x = 300
	v1.add_child(nota)
	for i in 5:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		v1.add_child(r)
		var ic := TextureRect.new()
		ic.texture = load("res://assets/img/esploratore_%s.png" % Dati.COLORI[i])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(54, 64)
		r.add_child(ic)
		var nome := LineEdit.new()
		nome.text = posti[i]["nome"]
		nome.max_length = 14
		nome.custom_minimum_size = Vector2(220, 56)
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nome.text_changed.connect(func(t): posti[i]["nome"] = t)
		r.add_child(nome)
		var tipo := OptionButton.new()
		for t in TIPI_POSTO:
			tipo.add_item(t)
		tipo.selected = posti[i]["tipo"]
		tipo.custom_minimum_size = Vector2(250, 56)
		tipo.item_selected.connect(func(k): posti[i]["tipo"] = k; _aggiorna_stanza())
		r.add_child(tipo)
	# --- stanza per telefoni e online
	box_stanza = VBoxContainer.new()
	box_stanza.add_theme_constant_override("separation", 8)
	v1.add_child(box_stanza)
	var rs := HBoxContainer.new()
	rs.add_theme_constant_override("separation", 14)
	box_stanza.add_child(rs)
	var bt := Tema.legno(Tema.pulsante("Telefoni e online", _apri_stanza, 24))
	rs.add_child(bt)
	lbl_stanza = Tema.etichetta("Ogni posto Umano può giocare su questo schermo oppure da un telefono (anche da casa sua).", 21)
	lbl_stanza.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_stanza.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_stanza.custom_minimum_size.x = 200
	rs.add_child(lbl_stanza)
	var rq := HBoxContainer.new()
	rq.add_theme_constant_override("separation", 20)
	box_stanza.add_child(rq)
	qr = QR.new()
	qr.custom_minimum_size = Vector2(0, 0)
	rq.add_child(qr)
	lbl_codice = Tema.etichetta("", 72, Tema.VIOLA, Tema.titolo)
	rq.add_child(lbl_codice)
	var foto := TextureRect.new()
	foto.texture = load("res://assets/img/regole/preparazione.jpg")
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	foto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	foto.custom_minimum_size = Vector2(200, 120)
	v1.add_child(foto)
	# --- opzioni
	var p2 := PanelContainer.new()
	p2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.add_child(p2)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 10)
	p2.add_child(v2)
	v2.add_child(Tema.fascia("Creature e varianti", 34))
	var scelte := {"rosso": ["Serpenti marini", "Kraken", "Serpenti e Kraken"], "verde": ["Squali", "Pterodattili", "Squali e Pterodattili"],
		"blu": ["Kaiju", "Balene", "Kaiju e Balene"]}
	for col in ["rosso", "verde", "blu"]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		v2.add_child(r)
		var ic := TextureRect.new()
		ic.texture = load("res://assets/img/dado_%s.png" % col)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.custom_minimum_size = Vector2(50, 50)
		r.add_child(ic)
		var ob := OptionButton.new()
		for t in scelte[col]:
			ob.add_item(t)
		ob.selected = int(opzioni_partita[col])
		ob.custom_minimum_size = Vector2(330, 54)
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.item_selected.connect(func(k): opzioni_partita[col] = k)
		r.add_child(ob)
	var varianti := [["piranha", "Tessera Piranha (Monster Pack)"], ["uova", "Tessere Uovo (Monster Pack)"], ["bff", "Amici per la pelle (BFF): i due «1» diventano cuori"],
		["visibili", "Valori dei tuoi tesori sempre visibili (più facile)"]]
	for x in varianti:
		var cb := CheckBox.new()
		cb.text = x[1]
		cb.button_pressed = bool(opzioni_partita[x[0]])
		cb.toggled.connect(func(on): opzioni_partita[x[0]] = on)
		cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb.custom_minimum_size.x = 300
		v2.add_child(cb)
	var aiuto := TextureRect.new()
	aiuto.texture = load("res://assets/img/aiuto_base.png")
	aiuto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	aiuto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	aiuto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	aiuto.custom_minimum_size = Vector2(300, 160)
	v2.add_child(aiuto)
	var rb := HBoxContainer.new()
	rb.add_theme_constant_override("separation", 14)
	rb.alignment = BoxContainer.ALIGNMENT_END
	v2.add_child(rb)
	rb.add_child(Tema.legno(Tema.pulsante("Indietro", _menu, 26)))
	var via := Tema.pulsante("Inizia la partita", _inizia_da_menu, 32)
	via.custom_minimum_size = Vector2(340, 72)
	rb.add_child(via)
	if stanza_aperta:
		_aggiorna_stanza()


func _apri_stanza() -> void:
	if not rete.web:
		lbl_stanza.text = "Telefoni e online funzionano nella versione per browser."
		return
	stanza_aperta = true
	lbl_stanza.text = "Apro la stanza..."
	rete.avvia()


func _aggiorna_stanza() -> void:
	if lbl_stanza == null or not is_instance_valid(lbl_stanza) or not stanza_aperta:
		return
	if rete.codice == "":
		return
	var nomi := []
	for i in 5:
		if posti[i]["uid"] != "":
			nomi.append("%s (%s)" % [posti[i]["nome"], Dati.NOMI_COLORE[posti[i]["colore"]]])
	lbl_stanza.text = "Inquadra il QR o apri %s e scrivi il codice qui accanto.\nCollegati: %s" % [rete.url.split("?")[0], ", ".join(nomi) if not nomi.is_empty() else "nessuno"]
	lbl_codice.text = rete.codice
	qr.custom_minimum_size = Vector2(220, 220)
	qr.imposta(rete.qr(rete.url))


func _assegna_telefono(uid: String, nome: String) -> void:
	for i in 5:
		if posti[i]["uid"] == uid:
			return
	for i in 5:
		if posti[i]["tipo"] == 0 and posti[i]["uid"] == "":
			posti[i]["uid"] = uid
			if nome != "":
				posti[i]["nome"] = nome.substr(0, 14)
			return
	for i in 5:
		if posti[i]["tipo"] == 4:
			posti[i]["tipo"] = 0
			posti[i]["uid"] = uid
			posti[i]["nome"] = nome.substr(0, 14) if nome != "" else posti[i]["nome"]
			return


func _inizia_da_menu() -> void:
	var attivi := []
	for i in 5:
		if posti[i]["tipo"] != 4:
			attivi.append(i)
	if attivi.size() < 2:
		_messaggio("Servono almeno due posti occupati.")
		return
	rete.salva("sti_posti", JSON.stringify(posti))
	rete.salva("sti_opzioni", JSON.stringify(opzioni_partita))
	var cfg := _cfg_da_menu(attivi)
	_avvia_partita(cfg)


func _cfg_da_menu(attivi: Array) -> Dictionary:
	var g := []
	var usati := []
	for i in attivi:
		usati.append(posti[i]["colore"])
	for i in attivi:
		var cols := [posti[i]["colore"]]
		if attivi.size() == 2:
			for c in Dati.COLORI:
				if not usati.has(c):
					cols.append(c)
					usati.append(c)
					break
		var t: int = posti[i]["tipo"]
		g.append({"nome": posti[i]["nome"] if posti[i]["nome"].strip_edges() != "" else "Giocatore %d" % (i + 1),
			"tipo": "umano" if t == 0 else "ia", "forza": t if t in [1, 2, 3] else 2, "colori": cols, "uid": posti[i]["uid"]})
	var scel := {"rosso": [["serpente"], ["kraken"], ["serpente", "kraken"]], "verde": [["squalo"], ["pterodattilo"], ["squalo", "pterodattilo"]],
		"blu": [["kaiju"], ["balena"], ["kaiju", "balena"]]}
	var seme := int(Time.get_unix_time_from_system()) % 1000000 + randi() % 1000
	return {"giocatori": g, "rosso": scel["rosso"][opzioni_partita["rosso"]], "verde": scel["verde"][opzioni_partita["verde"]],
		"blu": scel["blu"][opzioni_partita["blu"]], "piranha": opzioni_partita["piranha"], "uova": opzioni_partita["uova"],
		"bff": opzioni_partita["bff"], "visibili": opzioni_partita["visibili"], "seme": seme, "primo": seme % g.size()}

# ------------------------------------------------------------------ partita

func _avvia_partita(cfg: Dictionary, stato := {}) -> void:
	modo = "locale"
	s = stato if not stato.is_empty() else Motore.nuova(cfg)
	storia = []
	registro = {"gioco": "Survive the Island", "versione": VERSIONE, "inizio": Time.get_datetime_string_from_system(), "cfg": s["cfg"], "scelte": []}
	_schermo_gioco()
	_mostra_tutto(true)
	_dopo_cambio()


func _riprendi() -> void:
	var t := rete.carica("sti_partita")
	var d = JSON.parse_string(t) if t != "" else null
	if not (d is Dictionary) or not d.has("dec"):
		_messaggio("Non trovo una partita salvata su questo dispositivo.")
		return
	_normalizza(d)
	_avvia_partita(d["cfg"], d)


## Il JSON trasforma gli interi in decimali: li rimette a posto.
func _normalizza(d: Dictionary) -> void:
	var interi := ["turno", "primo", "mosse", "rimozioni", "vulcani", "rng", "n", "turni", "rimossa"]
	for k in interi:
		if d.has(k):
			d[k] = int(d[k])
	for a in d["avv"]:
		for k in ["id", "v", "pos", "z"]:
			a[k] = int(a[k])
	for z in d["zat"]:
		z["id"] = int(z["id"])
		z["pos"] = int(z["pos"])
	for x in d["cre"]:
		x["id"] = int(x["id"])
		x["pos"] = int(x["pos"])
	for u in d["uova"]:
		for k in ["id", "pos", "p"]:
			u[k] = int(u[k])
	for g in d["giocatori"]:
		g["forza"] = int(g.get("forza", 2))
		var l := []
		for u in g["uova"]:
			l.append(int(u))
		g["uova"] = l
	d["coda"] = _interi_profondi(d["coda"])
	d["dec"] = _interi_profondi(d["dec"])
	if d["dec"].has("chi"):
		d["dec"]["chi"] = int(d["dec"]["chi"])


func _interi_profondi(v):
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _interi_profondi(v[k])
		return o
	if v is Array:
		var o := []
		for x in v:
			o.append(_interi_profondi(x))
		return o
	if v is float and v == floor(v):
		return int(v)
	return v


func _schermo_gioco() -> void:
	_svuota()
	var fondo := ColorRect.new()
	fondo.color = Tema.MARE
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var riga := HBoxContainer.new()
	riga.set_anchors_preset(Control.PRESET_FULL_RECT)
	riga.add_theme_constant_override("separation", 0)
	add_child(riga)
	# --- area del tavolo con la barra delle fasi sopra
	var sinistra := VBoxContainer.new()
	sinistra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sinistra.add_theme_constant_override("separation", 0)
	riga.add_child(sinistra)
	sinistra.add_child(_barra_alta())
	area_tavola = Control.new()
	area_tavola.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area_tavola.clip_contents = true
	sinistra.add_child(area_tavola)
	tavola = Tavola2D.new()
	tavola.set_anchors_preset(Control.PRESET_FULL_RECT)
	tavola.cella_cliccata.connect(_cella)
	area_tavola.add_child(tavola)
	dado_grande = TextureRect.new()
	dado_grande.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dado_grande.custom_minimum_size = Vector2(170, 170)
	dado_grande.size = Vector2(170, 170)
	dado_grande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dado_grande.visible = false
	area_tavola.add_child(dado_grande)
	# --- pannello laterale
	var dx := PanelContainer.new()
	dx.custom_minimum_size = Vector2(540, 0)
	dx.add_theme_stylebox_override("panel", Tema.carta(16))
	riga.add_child(dx)
	pannello = VBoxContainer.new()
	pannello.add_theme_constant_override("separation", 10)
	dx.add_child(pannello)
	box_giocatori = VBoxContainer.new()
	box_giocatori.add_theme_constant_override("separation", 4)
	pannello.add_child(box_giocatori)
	pannello.add_child(HSeparator.new())
	lbl_titolo = Tema.testo_ricco("", 27)
	pannello.add_child(lbl_titolo)
	box_chip = HFlowContainer.new()
	box_chip.add_theme_constant_override("h_separation", 8)
	box_chip.add_theme_constant_override("v_separation", 8)
	pannello.add_child(box_chip)
	box_tessere = HFlowContainer.new()
	box_tessere.add_theme_constant_override("h_separation", 10)
	box_tessere.add_theme_constant_override("v_separation", 10)
	pannello.add_child(box_tessere)
	box_comandi = HFlowContainer.new()
	box_comandi.add_theme_constant_override("h_separation", 10)
	box_comandi.add_theme_constant_override("v_separation", 10)
	pannello.add_child(box_comandi)
	var aiuti := ["aiuto_base"]
	for col in ["rosso", "verde", "blu"]:
		for t in s.get("cfg", {}).get(col, []):
			if t in ["kraken", "pterodattilo", "balena"] and not aiuti.has("aiuto_mostri"):
				aiuti.append("aiuto_mostri")
	for nome in aiuti:
		var aiuto := TextureRect.new()
		aiuto.texture = load("res://assets/img/%s.png" % nome)
		aiuto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		aiuto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		aiuto.size_flags_vertical = Control.SIZE_EXPAND_FILL
		aiuto.custom_minimum_size = Vector2(0, 90)
		aiuto.mouse_filter = Control.MOUSE_FILTER_PASS
		aiuto.tooltip_text = "Aiuto di gioco"
		pannello.add_child(aiuto)
	pannello.add_child(HSeparator.new())
	lbl_diario = Tema.testo_ricco("", 21)
	lbl_diario.fit_content = false
	lbl_diario.custom_minimum_size.y = 170
	lbl_diario.clip_contents = true
	pannello.add_child(lbl_diario)
	_mostra_vista()


func _barra_alta() -> Control:
	var p := PanelContainer.new()
	var st := Tema.scatola(Color("10285a"), Color("071636"), 0, 0, 8)
	p.add_theme_stylebox_override("panel", st)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	p.add_child(r)
	barra_fasi = HBoxContainer.new()
	barra_fasi.add_theme_constant_override("separation", 6)
	barra_fasi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(barra_fasi)
	for t in ["1. Azioni", "2. Marea", "3. Creature"]:
		var f := Tema.fascia(t, 24)
		f.custom_minimum_size.x = 170
		barra_fasi.add_child(f)
	lbl_vulcani = Tema.etichetta("Vulcani 0/3", 24, Color("ffd9a0"), Tema.pennarello)
	r.add_child(lbl_vulcani)
	var b3 := Tema.legno(Tema.pulsante("3D", _cambia_vista, 22))
	b3.name = "Vista"
	b3.custom_minimum_size.x = 70
	r.add_child(b3)
	r.add_child(Tema.legno(Tema.pulsante("Centra", func(): (mondo.centra() if vista3d and mondo else tavola.centra()), 22)))
	r.add_child(Tema.legno(Tema.pulsante("Regole", _apri_regolamento, 22)))
	r.add_child(Tema.legno(Tema.pulsante("Menu", _menu_partita, 22)))
	return p


func _cambia_vista() -> void:
	vista3d = not vista3d
	_mostra_vista()


func _mostra_vista() -> void:
	if vista3d and mondo == null:
		mondo = Mondo3D.new()
		mondo.set_anchors_preset(Control.PRESET_FULL_RECT)
		mondo.cella_cliccata.connect(_cella)
		area_tavola.add_child(mondo)
		area_tavola.move_child(mondo, 1)
		mondo.s = s
		if not s.is_empty():
			mondo.mostra(tavola.f if not tavola.f.is_empty() else Motore.foto(s), true)
	if mondo:
		mondo.visible = vista3d
	tavola.visible = not vista3d
	var b = find_child("Vista", true, false)
	if b:
		b.text = "2D" if vista3d else "3D"
	_evidenzia()


func _viste() -> Array:
	var l := [tavola]
	if mondo:
		l.append(mondo)
	return l


func _mostra_tutto(subito := false) -> void:
	for v in _viste():
		v.s = s
		v.mostra(Motore.foto(s), subito)


func _menu_partita() -> void:
	var l := [["Riprendi a giocare", func(): _chiudi_avviso()],
		["Velocità animazioni: %s" % ("normale" if velocita == 1.0 else ("veloce" if velocita > 1.0 else "lenta")), func(): velocita = {1.0: 2.5, 2.5: 0.6, 0.6: 1.0}[velocita]; _chiudi_avviso(); _menu_partita()],
		["Suoni: %s" % ("sì" if suoni.attivi else "no"), func(): suoni.attiva(not suoni.attivi); rete.attiva_suoni(suoni.attivi); _chiudi_avviso(); _menu_partita()],
		["Schermo intero", func(): rete.schermo_intero(); _chiudi_avviso()],
		["Esci al menu", func(): _chiudi_avviso(); _menu()]]
	_avviso_scelte("Menu", "", l)

# ------------------------------------------------------------------ ciclo

func _process(dt: float) -> void:
	if s.is_empty() or tavola == null:
		return
	if replay_attivo:
		_passo_replay(dt)
		return
	if attesa > 0.0:
		attesa -= dt * velocita
		return
	if not coda_anim.is_empty():
		_riproduci(coda_anim.pop_front())
		return
	if _ui_da_fare:
		_ui_da_fare = false
		_aggiorna_ui()
	if modo != "locale" or s["fine"] or s["dec"].is_empty():
		return
	if tutorial and tutorial.blocca():
		return
	var p: int = s["dec"]["chi"]
	var g: Dictionary = s["giocatori"][p]
	if g["tipo"] == "ia":
		pensa += dt * velocita
		if pensa > 0.45:
			pensa = 0.0
			var o := IA.scegli(s)
			if tutorial:
				o = tutorial.scelta_ia(s, o)
			_applica(o)


func _applica(o: Dictionary, forza := false) -> void:
	if o.is_empty():
		return
	if tutorial and not forza and _decide_qui() and not tutorial.permesso(s, o):
		tutorial.fumetto.modulate = Color(1.3, 1.0, 1.0)
		create_tween().tween_property(tutorial.fumetto, "modulate", Color.WHITE, 0.6)
		return
	if modo == "ospite":
		rete.azione("opz", {"o": o, "n": s["n"]})
		sel = ""
		chip = -1
		_evidenzia()
		return
	var d: Dictionary = s["dec"]
	registro["scelte"].append({"n": s["n"], "chi": d.get("chi", -1), "dec": d.get("k", ""), "o": o})
	Motore.scegli(s, o)
	sel = ""
	chip = -1
	if tutorial:
		tutorial.dopo_scelta(s, o)
	_dopo_cambio()


func _dopo_cambio() -> void:
	var ev: Array = s["anim"]
	s["anim"] = []
	coda_anim += ev
	_ui_da_fare = true
	_salva()
	_trasmetti()
	if s["fine"]:
		registro["fine"] = {"motivo": s["motivo"], "punti": s["punti"], "vincitori": s["vincitori"]}


func _riproduci(e: Dictionary) -> void:
	var k: String = e["k"]
	if e.has("f"):
		storia.append({"k": k, "f": e["f"]})
		if mondo:
			mondo.prepara_evento(e)
		for v in _viste():
			v.mostra(e["f"])
	attesa = DURATE_3D.get(k, DURATE.get(k, 0.3)) if vista3d else DURATE.get(k, 0.3)
	match k:
		"avv", "spinto":
			if e.get("m", "") == "nuoto" or k == "spinto":
				_effetto("splash", e["a"], 0.6)
				suoni.suona("tuffo", -10)
			for v in _viste():
				v.ultima = e["a"]
			if mondo:
				mondo.anima_avv(e)
		"salvo":
			_effetto("salvo", e["a"], 1.0)
			suoni.suona("campana", -8)
			if mondo:
				mondo.festa(e["id"])
		"morto":
			_effetto("morto", e["da"], 0.7)
			suoni.suona("sconfitta", -14, 1.6)
		"tessera":
			var tex: Texture2D = load(Dati.immagine_retro(e["b"])) if e["b"] != "" else load(Dati.immagine_fronte(e["t"]))
			_effetto("tessera", e["c"], 1.2, {"tex": tex})
			suoni.suona("carta", -6)
		"vortice":
			_effetto("vortice", e["c"], 1.2)
			suoni.suona("vento", -6)
		"vulcano":
			_effetto("vulcano", e["c"], 1.4)
			suoni.suona("cannone", -4)
		"dado":
			dado_grande.texture = load("res://assets/img/dado_%s.png" % e["col"])
			dado_grande.position = Vector2(area_tavola.size.x / 2 - 85, 30)
			dado_grande.visible = true
			dado_grande.pivot_offset = Vector2(85, 85)
			dado_grande.rotation = -6.0
			var tw := create_tween()
			tw.tween_property(dado_grande, "rotation", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_interval(0.9)
			tw.tween_callback(func(): dado_grande.visible = false)
			suoni.suona("dadi")
		"cre", "cre_nuova":
			for v in _viste():
				v.ultima = e["a"]
			if k == "cre_nuova":
				_effetto("splash", e["a"], 0.8)
		"zattera":
			for v in _viste():
				v.ultima = e["a"]
			suoni.suona("barile", -14)
		"abilita":
			_effetto_testo("%s gioca %s" % [s["giocatori"][e["p"]]["nome"], Dati.RETRI[e["b"]]["nome"]])
		"turno":
			_ui_da_fare = true
			_aggiorna_ui()
		"fine":
			_ui_da_fare = true
			suoni.suona("vittoria", -6)


func _effetto(tipo: String, c: int, dur := 1.0, dati := {}) -> void:
	for v in _viste():
		v.effetto(tipo, c, dur, dati)


func _effetto_testo(t: String) -> void:
	var l := Tema.etichetta(t, 40, Color("fff1c2"), Tema.titolo)
	l.add_theme_color_override("font_outline_color", Color("2a1545"))
	l.add_theme_constant_override("outline_size", 12)
	l.position = Vector2(area_tavola.size.x / 2 - 300, area_tavola.size.y * 0.42)
	l.size = Vector2(600, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area_tavola.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y - 60, 1.2)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.2).set_delay(0.5)
	tw.tween_callback(l.queue_free)


func _salva() -> void:
	if modo != "locale" or tutorial:
		return
	var t := JSON.stringify(_stato_leggero())
	rete.salva("sti_partita", t if not s["fine"] else "")
	if s["dec"].get("k", "") == "tira" or s["fine"]:
		rete.salva_remoto(t if not s["fine"] else "")


func _stato_leggero() -> Dictionary:
	var c := s.duplicate(true)
	c["anim"] = []
	c["log"] = s["log"].slice(maxi(0, s["log"].size() - 12))
	return c

# ------------------------------------------------------------------ interfaccia della decisione

func _decide_qui() -> bool:
	if s.is_empty() or s["fine"] or s["dec"].is_empty() or replay_attivo:
		return false
	var p: int = s["dec"]["chi"]
	var g: Dictionary = s["giocatori"][p]
	if modo == "ospite":
		return g.get("uid", "") == rete.uid and rete.uid != ""
	return g["tipo"] == "umano" and g.get("uid", "") == ""


func _aggiorna_ui() -> void:
	if pannello == null:
		return
	_aggiorna_giocatori()
	lbl_vulcani.text = "Vulcani %d/3" % s["vulcani"]
	var fase: String = s["fase"]
	var idx := {"azione": 0, "marea": 1, "creature": 2}.get(fase, -1)
	for i in 3:
		barra_fasi.get_child(i).modulate = Color.WHITE if i == idx else Color(1, 1, 1, 0.38)
	var righe := []
	var lg: Array = s["log"]
	for i in range(maxi(0, lg.size() - 6), lg.size()):
		righe.append(lg[i])
	lbl_diario.text = "\n".join(righe)
	for c in box_comandi.get_children():
		c.queue_free()
	for c in box_tessere.get_children():
		c.queue_free()
	for c in box_chip.get_children():
		c.queue_free()
	if s["fine"]:
		lbl_titolo.text = "[b]%s[/b]" % s["motivo"]
		_schermo_fine()
		return
	ops = Motore.opzioni(s)
	mappa_ops = []
	for o in ops:
		mappa_ops.append(_mappa(o))
	var p: int = s["dec"].get("chi", s["turno"])
	var g: Dictionary = s["giocatori"][p]
	var qui := _decide_qui()
	var chi := "[color=#%s]%s[/color]" % [Dati.TINTE[g["colori"][0]].darkened(0.35).to_html(false), g["nome"]]
	var t: String = Motore.titolo(s).replace(g["nome"], chi)
	if not qui:
		if g["tipo"] == "ia":
			t += "\n[i](il computer sta pensando)[/i]"
		elif modo == "locale":
			t += "\n[i](si gioca dal telefono)[/i]"
	lbl_titolo.text = t
	_valori_visibili()
	if qui:
		_comandi()
	_evidenzia()
	if tutorial:
		tutorial.aggiorna(s)


func _aggiorna_giocatori() -> void:
	for c in box_giocatori.get_children():
		c.queue_free()
	for i in s["giocatori"].size():
		var g: Dictionary = s["giocatori"][i]
		var turno: bool = i == s["dec"].get("chi", s["turno"]) and not s["fine"]
		var sfondo := PanelContainer.new()
		sfondo.add_theme_stylebox_override("panel", Tema.scatola(Color("fff3cf") if turno else Color(1, 1, 1, 0.0), Tema.VIOLA if turno else Color(0, 0, 0, 0), 10, 3 if turno else 0, 4))
		box_giocatori.add_child(sfondo)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		sfondo.add_child(r)
		for col in g["colori"]:
			var ic := TextureRect.new()
			ic.texture = load("res://assets/img/esploratore_%s.png" % col)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.custom_minimum_size = Vector2(36, 44)
			r.add_child(ic)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(v)
		var tipo := "  (computer)" if g["tipo"] == "ia" else ("  (telefono)" if g.get("uid", "") != "" else "")
		var nome := Tema.etichetta(g["nome"] + tipo, 25, Tema.INCHIOSTRO, Tema.pennarello)
		nome.clip_text = true
		nome.custom_minimum_size.x = 200
		v.add_child(nome)
		var info := "in salvo %d   eliminati %d   ancora sull'isola %d" % [Motore.salvati(s, i), Motore.eliminati(s, i), Motore.da_salvare(s, i)]
		v.add_child(Tema.etichetta(info, 21, Color("4a3220")))
		var n: int = g["abil"].size()
		if n > 0:
			var ab := HBoxContainer.new()
			ab.add_theme_constant_override("separation", -14)
			r.add_child(ab)
			for k in mini(n, 4):
				var t := TextureRect.new()
				t.texture = _dorso
				t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				t.custom_minimum_size = Vector2(40, 36)
				t.tooltip_text = "%d tessere abilità coperte" % n
				ab.add_child(t)


var _dorso: Texture2D = preload("res://assets/img/tessere/fronte_spiaggia.png")


func _valori_visibili() -> void:
	var vis := {}
	var tutti: bool = s["cfg"].get("visibili", false)
	var p: int = s["dec"].get("chi", -1)
	for a in s["avv"]:
		var q := Motore.giocatore_di(s, a["col"])
		var mio := false
		if modo == "ospite":
			mio = s["giocatori"][q].get("uid", "") == rete.uid
		else:
			mio = q == p and _decide_qui()
		if s["fine"] or (mio and (tutti or s["fase"] == "schieramento")):
			vis[a["id"]] = true
	for v in _viste():
		v.valori_visibili = vis


## Per ogni opzione: [pezzo da toccare prima ("" se basta la casella), casella finale (-1 se è un pulsante)].
func _mappa(o: Dictionary) -> Array:
	match o["k"]:
		"schiera":
			return ["chip%d" % o["id"], o["a"]]
		"posa_zattera", "rimuovi", "posa_uovo", "spingi", "piranha":
			return ["", o["a"]]
		"muovi", "delfino":
			return ["a%d" % o["id"], o["a"]]
		"zattera", "remi":
			return ["z%d" % o["z"], o["a"]]
		"tuffo", "muovi_cre":
			return ["c%d" % o["cr"], o["a"]]
		"kraken":
			return ["", s["avv"][o["id"]]["pos"]]
		"quale":
			return ["", s["cre"][o["cr"]]["pos"]]
		"quale_zattera":
			return ["", s["zat"][o["z"]]["pos"]]
		"repellente":
			if s["dec"]["k"] == "abil":
				return ["", s["cre"][o["cr"]]["pos"]]
	return ["", -1]


func _pos_pezzo(k: String) -> int:
	var id := int(k.substr(1))
	match k.substr(0, 1):
		"a":
			return s["avv"][id]["pos"]
		"z":
			return s["zat"][id]["pos"]
		"c":
			return s["cre"][id]["pos"]
	return -1


func _comandi() -> void:
	var d: Dictionary = s["dec"]
	var p: int = d["chi"]
	# esploratori da schierare: gettoni con il valore
	if d["k"] == "schiera":
		var visti := {}
		for i in ops.size():
			var id: int = ops[i]["id"]
			if visti.has(id):
				continue
			visti[id] = true
			if chip < 0:
				chip = id
			var a: Dictionary = s["avv"][id]
			var b := Button.new()
			b.text = "BFF" if a["v"] == 0 else str(a["v"])
			b.icon = load("res://assets/img/esploratore_%s.png" % a["col"])
			b.expand_icon = true
			b.custom_minimum_size = Vector2(92, 76)
			b.add_theme_font_override("font", Tema.titolo)
			b.add_theme_font_size_override("font_size", 34)
			b.toggle_mode = true
			b.button_pressed = id == chip
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(func(): chip = id; _aggiorna_ui())
			box_chip.add_child(b)
	# tessere abilità in mano: sono i comandi
	var mano: Array = s["giocatori"][p]["abil"]
	if d["k"] in ["azione", "abil"] and not mano.is_empty():
		for i in mano.size():
			var usa := -1
			for j in ops.size():
				if ops[j]["k"] == "abilita" and ops[j]["i"] == i:
					usa = j
			var b := TextureButton.new()
			b.texture_normal = load(Dati.immagine_retro(mano[i]))
			b.ignore_texture_size = true
			b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			b.custom_minimum_size = Vector2(150, 130)
			b.tooltip_text = "%s: %s" % [Dati.RETRI[mano[i]]["nome"], Dati.RETRI[mano[i]]["testo"]]
			var attiva: bool = usa >= 0 or (d["k"] == "abil" and d["i"] == i)
			b.modulate = Color.WHITE if attiva else Color(1, 1, 1, 0.4)
			if d["k"] == "abil" and d["i"] == i:
				b.modulate = Color(1.15, 1.1, 0.8)
			if usa >= 0:
				var o: Dictionary = ops[usa]
				b.pressed.connect(func(): _applica(o))
			box_tessere.add_child(b)
	# pulsanti per le scelte senza casella
	for i in ops.size():
		if mappa_ops[i][1] >= 0 or ops[i]["k"] == "abilita":
			continue
		var o: Dictionary = ops[i]
		var testo := Motore.testo(s, o)
		var b: Button
		match o["k"]:
			"tira", "dado_abil":
				b = Button.new()
				b.text = "  " + testo
				b.icon = load("res://assets/img/dado_rosso.png")
				b.expand_icon = true
				b.custom_minimum_size = Vector2(320, 90)
				b.add_theme_font_size_override("font_size", 32)
			"tipo":
				b = Button.new()
				b.text = testo
				b.icon = load("res://assets/img/ritratti/gettone_%s.png" % o["tipo"])
				b.expand_icon = true
				b.custom_minimum_size = Vector2(230, 90)
			_:
				b = Button.new()
				b.text = testo
				b.custom_minimum_size = Vector2(200, 64)
				if o["k"] in ["annulla", "rinuncia"]:
					Tema.legno(b)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): _applica(o))
		box_comandi.add_child(b)
	if d["k"] == "azione" and s["mosse"] > 0:
		var m := Tema.etichetta("Movimenti rimasti: %d di 3" % s["mosse"], 28, Tema.VIOLA, Tema.pennarello)
		box_comandi.add_child(m)
	if sel != "":
		box_comandi.add_child(Tema.legno(Tema.pulsante("Lascia", func(): sel = ""; _evidenzia(), 22)))


func _evidenzia() -> void:
	if tavola == null:
		return
	var ev := {}
	if _decide_qui() and not ops.is_empty():
		for i in ops.size():
			var m: Array = mappa_ops[i]
			if m[1] < 0:
				continue
			if s["dec"]["k"] == "schiera":
				if m[0] == "chip%d" % chip:
					ev[m[1]] = "scelta"
			elif sel != "":
				if m[0] == sel:
					ev[m[1]] = "pericolo" if _pericolosa(ops[i]) else "dest"
			elif m[0] == "":
				ev[m[1]] = "scelta"
			else:
				var c := _pos_pezzo(m[0])
				if c >= 0:
					ev[c] = "scelta"
		if sel != "":
			var c := _pos_pezzo(sel)
			if c >= 0:
				ev[c] = "sel"
	for v in _viste():
		v.evidenzia = ev


## Vero se la destinazione di una mossa sembra un suicidio (creature che mangiano proprio quel pezzo).
func _pericolosa(o: Dictionary) -> bool:
	var c: int = o.get("a", -1)
	if c < 0 or c >= Dati.N:
		return false
	for x in Motore.cre_in(s, c):
		match x["tipo"]:
			"serpente", "pterodattilo":
				return true
			"squalo", "kraken":
				if o["k"] == "muovi" and o["m"] == "nuoto" and not Motore.terra(s, c) and Motore.zat_in(s, c) == null:
					return true
			"balena":
				if o["k"] in ["zattera", "remi"]:
					return true
	return false


func _cella(c: int) -> void:
	if not _decide_qui() or not coda_anim.is_empty() or attesa > 0.0:
		return
	_chiudi_picker()
	var d: Dictionary = s["dec"]
	if d["k"] == "schiera":
		for i in ops.size():
			if mappa_ops[i][0] == "chip%d" % chip and mappa_ops[i][1] == c:
				_applica(ops[i])
				return
		return
	if sel != "":
		for i in ops.size():
			if mappa_ops[i][0] == sel and mappa_ops[i][1] == c:
				_applica(ops[i])
				return
		sel = ""
	# scelte di un solo tocco su questa casella
	var uno := []
	for i in ops.size():
		if mappa_ops[i][0] == "" and mappa_ops[i][1] == c:
			uno.append(i)
	# pezzi che si possono muovere da questa casella
	var gruppi := {}
	for i in ops.size():
		var m: Array = mappa_ops[i]
		if m[0] == "" or m[0].begins_with("chip"):
			continue
		if _pos_pezzo(m[0]) != c:
			continue
		var g := _gruppo(m[0])
		if not gruppi.has(g):
			gruppi[g] = m[0]
	if uno.size() == 1 and gruppi.is_empty():
		_applica(ops[uno[0]])
		return
	var voci := []
	for i in uno:
		var o: Dictionary = ops[i]
		voci.append([_nome_scelta(o), func(): _applica(o)])
	for g in gruppi:
		var k: String = gruppi[g]
		voci.append([_nome_pezzo(k), func(): sel = k; _aggiorna_ui()])
	if voci.size() == 1 and uno.is_empty():
		sel = gruppi.values()[0]
		_aggiorna_ui()
		return
	if not voci.is_empty():
		_apri_picker(voci)
	else:
		_evidenzia()


## Pezzi uguali (stesso colore, stessa situazione) sono intercambiabili: uno solo nel menu.
func _gruppo(k: String) -> String:
	if k.begins_with("a"):
		var a: Dictionary = s["avv"][int(k.substr(1))]
		var v := str(a["v"]) if tavola.valori_visibili.has(a["id"]) or a["v"] == 0 else ""
		return "a_%s_%s_%d_%d_%s" % [a["col"], a["st"], a["z"], int(a["nu"]), v]
	return k


func _nome_pezzo(k: String) -> String:
	var id := int(k.substr(1))
	match k.substr(0, 1):
		"a":
			var a: Dictionary = s["avv"][id]
			var stato := {"isola": "sulla terra", "acqua": "in acqua", "zattera": "a bordo"}.get(a["st"], "")
			var v := ""
			if a["v"] == 0:
				v = " (cuore)"
			elif tavola.valori_visibili.has(id):
				v = " da %d" % a["v"]
			return "Esploratore %s%s %s%s" % [Dati.NOMI_COLORE[a["col"]].to_lower(), v, stato, " (ha già nuotato)" if a["nu"] else ""]
		"z":
			var z: Dictionary = s["zat"][id]
			return "Zattera (%d a bordo)" % Motore.occupanti(s, z).size()
		"c":
			return Motore.nome_cre(s["cre"][id]["tipo"])
	return k


func _nome_scelta(o: Dictionary) -> String:
	if o["k"] == "kraken":
		return "Afferra: " + _nome_pezzo("a%d" % o["id"])
	if o["k"] == "quale":
		return Motore.nome_cre(s["cre"][o["cr"]]["tipo"])
	return Motore.testo(s, o)


func _apri_picker(voci: Array) -> void:
	_chiudi_picker()
	picker = PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	picker.add_child(v)
	v.add_child(Tema.etichetta("Quale?", 26, Tema.VIOLA, Tema.pennarello))
	for x in voci:
		var b := Tema.pulsante(x[0], func(): _chiudi_picker(); x[1].call(), 22)
		b.custom_minimum_size = Vector2(380, 56)
		v.add_child(b)
	v.add_child(Tema.legno(Tema.pulsante("Annulla", _chiudi_picker, 20)))
	add_child(picker)
	var m := get_local_mouse_position()
	picker.position = Vector2(clampf(m.x + 20, 0, size.x - 420), clampf(m.y - 40, 0, size.y - 80 - voci.size() * 64))


func _chiudi_picker() -> void:
	if picker and is_instance_valid(picker):
		picker.queue_free()
	picker = null

# ------------------------------------------------------------------ avvisi

func _messaggio(t: String) -> void:
	_avviso_scelte("Attenzione", t, [["Va bene", _chiudi_avviso]])


func _avviso_scelte(titolo: String, testo: String, voci: Array) -> void:
	_chiudi_avviso()
	avviso = PanelContainer.new()
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.45)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.name = "VeloAvviso"
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.name = "CentroAvviso"
	add_child(centro)
	centro.add_child(avviso)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	avviso.add_child(v)
	v.add_child(Tema.fascia(titolo, 32))
	if testo != "":
		var l := Tema.etichetta(testo, 26)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(560, 0)
		v.add_child(l)
	for x in voci:
		var b := Tema.pulsante(x[0], x[1], 26)
		b.custom_minimum_size = Vector2(560, 62)
		v.add_child(b)


func _chiudi_avviso() -> void:
	for n in ["VeloAvviso", "CentroAvviso"]:
		var x = get_node_or_null(n)
		if x:
			x.name = n + "_via"
			x.queue_free()
	avviso = null

# ------------------------------------------------------------------ fine partita, replay, LOG

func _schermo_fine() -> void:
	if get_node_or_null("CentroAvviso"):
		return
	var testo := ""
	var ordine := range(s["giocatori"].size())
	ordine.sort_custom(func(a, b): return s["punti"][a] > s["punti"][b])
	for i in ordine:
		var g: Dictionary = s["giocatori"][i]
		var val := []
		var cuori := 0
		for a in s["avv"]:
			if g["colori"].has(a["col"]) and a["st"] == "salvo":
				if a["v"] == 0:
					cuori += 1
				else:
					val.append(str(a["v"]))
		var extra := ""
		if cuori > 0:
			extra = " + cuori %d%s" % [cuori, " (12 punti!)" if cuori >= 2 else " (0 punti)"]
		testo += "%s%s: %d punti — tesori salvati %s%s\n" % ["VINCE " if s["vincitori"].has(i) else "", g["nome"], s["punti"][i], "+".join(val) if not val.is_empty() else "nessuno", extra]
	var voci := [["Replay della partita", _avvia_replay], ["Scarica il LOG per l'IA", _scarica_log], ["Nuova partita", _impostazioni], ["Menu", _menu]]
	if tutorial:
		voci = [["Menu", func(): tutorial = null; _menu()]]
	_avviso_scelte(s["motivo"], testo.strip_edges(), voci)


func _scarica_log() -> void:
	registro["fine_partita"] = Time.get_datetime_string_from_system()
	registro["stato_finale"] = _stato_leggero()
	var nome := "survive_log_%s.json" % Time.get_datetime_string_from_system().replace(":", "-")
	var dove := rete.scarica(nome, JSON.stringify(registro, " "))
	if dove != "":
		_messaggio("LOG salvato in " + dove)


func _avvia_replay() -> void:
	_chiudi_avviso()
	if storia.is_empty():
		return
	replay_attivo = true
	_replay_i = 0
	_replay_t = 0.0
	for v in _viste():
		v.evidenzia = {}
		v.valori_visibili = {}
		v.mostra(storia[0]["f"], true)
	lbl_titolo.text = "[b]Replay della partita[/b]"


## Il replay scorre senza fermarsi: un passo dopo l'altro, i pezzi scivolano di continuo.
func _passo_replay(dt: float) -> void:
	_replay_t += dt * velocita
	if _replay_t < 0.22:
		return
	_replay_t = 0.0
	_replay_i += 1
	if _replay_i >= storia.size():
		replay_attivo = false
		_ui_da_fare = true
		_mostra_tutto()
		_aggiorna_ui()
		return
	var e: Dictionary = storia[_replay_i]
	for v in _viste():
		v.mostra(e["f"])
	if e["k"] == "morto":
		pass

# ------------------------------------------------------------------ rete: telefoni e ospiti

func _evento_rete(e: Dictionary) -> void:
	match e.get("e", ""):
		"stanza":
			_aggiorna_stanza()
		"entra":
			telefoni[e["uid"]] = e.get("nome", "")
			if s.is_empty():
				_assegna_telefono(e["uid"], e.get("nome", ""))
				_aggiorna_stanza()
			else:
				# chi rientra durante la partita ritrova il suo posto
				_trasmetti()
		"azione":
			_azione_remota(e)
		"stato":
			if modo == "ospite":
				var d = JSON.parse_string(e["j"])
				if d is Dictionary and d.has("s"):
					_stato_da_host(d["s"])
		"errore":
			_messaggio("Collegamento: " + str(e.get("msg", "")))


func _trasmetti() -> void:
	if modo != "locale" or rete.codice == "" or s.is_empty():
		return
	var pacco := {"s": _stato_leggero(), "ops": []}
	var p: int = s["dec"].get("chi", -1)
	if p >= 0 and s["giocatori"][p].get("uid", "") != "":
		var l := []
		for o in Motore.opzioni(s):
			var t: Dictionary = o.duplicate()
			t["testo"] = Motore.testo(s, o)
			l.append(t)
		pacco["ops"] = l
	pacco["titolo"] = Motore.titolo(s)
	rete.stato(pacco)


func _azione_remota(e: Dictionary) -> void:
	if modo != "locale" or s.is_empty() or s["dec"].is_empty():
		return
	var p: int = s["dec"]["chi"]
	if s["giocatori"][p].get("uid", "") != e.get("uid", ""):
		return
	var v = e.get("p", {})
	if v is String:
		v = JSON.parse_string(v)
	if not (v is Dictionary) or int(v.get("n", -1)) != int(s["n"]):
		return
	var o = v.get("o", {})
	# l'opzione deve essere una di quelle possibili adesso
	for x in Motore.opzioni(s):
		if _uguali(x, o):
			_applica(x)
			return


func _uguali(a: Dictionary, b) -> bool:
	if not (b is Dictionary):
		return false
	for k in a:
		if not b.has(k):
			return false
		var va = a[k]
		var vb = b[k]
		if (va is int or va is float) and (vb is int or vb is float):
			if int(va) != int(vb):
				return false
		elif str(va) != str(vb):
			return false
	return true


func _chiedi_codice() -> void:
	_svuota()
	_sfondo_mare()
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var p := PanelContainer.new()
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(Tema.fascia("Partita online", 34))
	var l := Tema.etichetta("Scrivi il codice della stanza (4 lettere) e il tuo nome.\nChi ospita ti assegna un posto Umano.", 26)
	v.add_child(l)
	var cod := LineEdit.new()
	cod.placeholder_text = "CODICE"
	cod.max_length = 4
	cod.custom_minimum_size = Vector2(520, 60)
	v.add_child(cod)
	var nome := LineEdit.new()
	nome.placeholder_text = "Il tuo nome"
	nome.max_length = 14
	nome.custom_minimum_size = Vector2(520, 60)
	v.add_child(nome)
	v.add_child(Tema.pulsante("Entra", func(): _entra_online(cod.text.to_upper(), nome.text), 28))
	v.add_child(Tema.legno(Tema.pulsante("Indietro", _menu, 24)))


func _entra_online(codice: String, nome: String) -> void:
	if not rete.web:
		_messaggio("Il gioco online funziona nella versione per browser.")
		return
	modo = "ospite"
	s = {}
	_svuota()
	_sfondo_mare()
	var l := Tema.etichetta("Entro nella stanza %s... aspetto che chi ospita inizi la partita." % codice, 34, Color.WHITE, Tema.pennarello)
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.name = "Attesa"
	add_child(l)
	rete.entra(codice, nome if nome != "" else "Ospite")


func _stato_da_host(d: Dictionary) -> void:
	_normalizza(d)
	var primo := s.is_empty()
	s = d
	if primo or tavola == null:
		_schermo_gioco()
		_mostra_tutto(true)
	else:
		for v in _viste():
			v.s = s
			v.mostra(Motore.foto(s))
	_ui_da_fare = true

# ------------------------------------------------------------------ regolamento e tutorial

func _apri_regolamento() -> void:
	var r := Regolamento.new()
	add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _avvia_tutorial() -> void:
	tutorial = Tutorial.new()
	tutorial.main = self
	var cfg := tutorial.configurazione()
	_avvia_partita(cfg)
	add_child(tutorial)
	tutorial.inizia()
