class_name Regolamento
extends Control
## Regolamento illustrato, completo (gioco base, FAQ, Monster Pack, BFF e note della versione digitale).
## Si sfoglia come un libro: ogni pagina sta tutta nello schermo, niente barre di scorrimento.

const T := "res://assets/img/tessere/retro_%s.png"
const R := "res://assets/img/regole/%s.jpg"

## Ogni pagina: [titolo, testo (BBCode), [immagini...]]
const PAGINE := [
	["Survive the Island", """Mesi dopo la tua prima spedizione sull'isola sei tornato per recuperare i tesori rimasti… ma all'improvviso la terra trema, i vulcani brontolano e alcune enormi creature antiche si svegliano da un sonno lungo un secolo.

[b]L'isola sta lentamente affondando nel mare.[/b] È il momento di andarsene, carichi di tesori! Non sarai al sicuro finché non avrai rimesso piede sulla terraferma, e anche le altre squadre di esploratori cercano di scappare a bordo delle poche zattere disponibili.

Fuggi dai vulcani e dalle creature che si nascondono sott'acqua o nel folto delle foreste… e soprattutto ricorda: [b]per sopravvivere non ci sono regole![/b]

[i]Da 2 a 5 giocatori, dagli 8 anni, circa 45 minuti. Un gioco di Julian Courtland-Smith.[/i]""", ["res://assets/img/copertina.jpg", R % "foto_esploratori"]],
	["Componenti e scopo del gioco", """[b]Nella scatola[/b]
• 1 tabellone con il mare e le quattro Isole di Salvataggio negli angoli
• 40 tessere isola: 16 spiagge, 16 foreste, 8 montagne
• 50 esploratori (10 per colore) con un tesoro da 1, 2, 3, 4 o 5 sotto la base
• 13 creature: 5 Serpenti marini, 6 Squali, 2 Kaiju
• 12 zattere, ognuna porta al massimo 3 esploratori
• 5 aiuti di gioco (uno per colore) e 1 dado delle creature

[b]Scopo del gioco[/b]
Guidi una squadra di 10 esploratori in fuga da un'isola che affonda. Ognuno porta un tesoro, scritto sotto la base.
Salva più tesori che puoi: porta i tuoi esploratori sulle Isole di Salvataggio senza farli prendere dalle creature… e prima che esplodano 3 dei 4 Vulcani!""", ["res://assets/img/tessere/fronte_spiaggia.png", "res://assets/img/tessere/fronte_foresta.png", "res://assets/img/tessere/fronte_montagna.png", "res://assets/img/ritratti/gettone_serpente.png", "res://assets/img/ritratti/gettone_squalo.png", "res://assets/img/ritratti/gettone_kaiju.png"]],
	["Preparazione", """Inizia chi è tornato per ultimo, sano e salvo, da un'isola (nella versione digitale: a caso).
[b]1.[/b] Mescola le tessere isola e mettile a caso, con il paesaggio in su, dentro il contorno stampato: è l'[b]Isola di Partenza[/b]. Non guardare l'altro lato.
[b]2.[/b] Metti i Serpenti marini sulle caselle con il simbolo del serpente (una al centro, quattro negli angoli). Squali e Kaiju restano accanto al tabellone.
[b]3.[/b] Ognuno sceglie un colore e prende i 10 esploratori, l'aiuto di gioco e 2 zattere. Le altre zattere restano accanto al tabellone.
[i]In due: ognuno sceglie 2 colori, che contano come un colore solo: 20 esploratori, 2 aiuti e 4 zattere a testa.[/i]
[b]4.[/b] In senso orario, ognuno sceglie un suo esploratore e lo mette su una tessera libera, finché tutti sono sull'isola.
[color=#a3141e][b]Da quando inizia la partita non puoi più guardare il valore sotto i tuoi esploratori: cerca di ricordarlo mentre li metti![/b][/color]
[i]In cinque: quando tutte le 40 tessere sono occupate, i restanti esploratori vanno su tessere con un solo esploratore.[/i]
[b]5.[/b] A turno, ognuno mette una zattera su una casella d'acqua vuota accanto a una tessera isola, finché non ha messo entrambe le sue.""", [R % "preparazione"]],
	["Come si gioca", """Si gioca in senso orario. Il turno di ogni giocatore ha 3 fasi:

[b]1. Azioni[/b] — muovi esploratori e/o zattere (fino a 3 movimenti in tutto) e usa le abilità delle tessere che hai in mano.

[b]2. Marea[/b] — togli una tessera dall'isola e guarda il suo retro.

[b]3. Creature[/b] — tira il dado e muovi una creatura del colore uscito.

Quando le 3 fasi sono finite, comincia il turno del giocatore successivo.

L'aiuto di gioco riassume il turno e, per ogni creatura, dove si muove, di quanto e che cosa elimina.""", ["res://assets/img/aiuto_base.png"]],
	["1. Azioni: i movimenti", """Durante la fase delle Azioni, se hai ancora esploratori da salvare, puoi fare [b]fino a 3 movimenti di una casella[/b], divisi come vuoi fra le zattere e i tuoi esploratori.

[b]Muovere un esploratore a piedi[/b] — la casella di partenza [b]e[/b] quella di arrivo sono una tessera isola, una zattera o un'Isola di Salvataggio.

[b]Muovere un esploratore a nuoto[/b] — la casella di partenza [b]oppure[/b] quella di arrivo è una casella d'acqua.
[color=#a3141e]Ogni esploratore può nuotare una sola volta per turno.[/color]

[b]Muovere una zattera[/b] — muovi una zattera vuota, o una che controlli, su una casella d'acqua vicina senza zattere. Chi è a bordo viaggia con lei.
[color=#a3141e]Controlli una zattera se a bordo hai almeno tanti esploratori quanti ciascun avversario.[/color]

[i]Nota: quando un esploratore è sulla stessa casella di una zattera, sale subito a bordo se c'è ancora posto.[/i]""", [R % "turno_valido"]],
	["1. Azioni: le abilità", """Oltre ai movimenti, e in qualsiasi momento della fase delle Azioni, puoi usare quante tessere abilità vuoi: le scarti e ne applichi l'effetto. Le tessere abilità si ottengono nella fase della Marea.

[b]Esempio di fase delle Azioni[/b]
Anna sposta un esploratore a nuoto su una tessera isola, e da lì a piedi su una zattera vicina. Poi sposta un altro esploratore a nuoto su una zattera. Infine usa l'abilità dei Remi per muovere una zattera di 2 caselle.

[b]Nella versione digitale[/b] le tessere che hai in mano compaiono nel pannello a destra: tocca una tessera per usarla, poi tocca sul tabellone il pezzo e la casella che vuoi. Le tessere che in quel momento non si possono usare sono sbiadite.""", [R % "esempio_azione", T % "remi"]],
	["2. Marea", """Togli una tessera qualsiasi fra le più basse rimaste sul tabellone: così i tipi di tessera spariscono poco alla volta. [b]Prima le Spiagge, poi le Foreste e per ultime le Montagne.[/b]

Se sulla tessera c'erano esploratori o creature, mettili sulla casella d'acqua appena scoperta: gli esploratori diventano nuotatori.

Guarda in segreto il retro della tessera:
[color=#a3141e][b]× Se è un Effetto[/b][/color] (bordo rosso), applicalo subito e scarta la tessera.
[i]Eccezione: oltre al loro effetto, i Vulcani fanno partire il conto alla rovescia della fine e restano sulla loro casella. La partita finisce appena viene scoperto il terzo Vulcano.[/i]
[color=#2f7a2a][b]× Se è un'Abilità[/b][/color] (bordo verde), tienila coperta e usala in una delle tue fasi delle Azioni successive.
[i]Eccezione: il Repellente si può usare subito, anche nel turno di un avversario, per difendersi da un attacco.[/i]

[color=#a3141e][b]Se all'inizio del tuo turno non hai più esploratori da salvare, nella fase della Marea togli 2 tessere invece di 1.[/b][/color]""", [T % "vulcano", T % "dado"]],
	["3. Creature", """Tira il dado delle creature. Se la creatura del colore uscito è sul tabellone, [b]devi[/b] muoverla secondo le sue regole. Decidi tu quale creatura muovere e dove.

I Serpenti marini sono sul tabellone fin dall'inizio; Squali e Kaiju arrivano con gli effetti delle tessere Creatura.

[b]Movimenti e interazioni[/b]
Ogni creatura interagisce con certi elementi della sua casella. Le interazioni avvengono quando:
[b]1.[/b] la creatura si muove su una casella con quegli elementi;
[b]2.[/b] quegli elementi vengono mossi sulla casella della creatura;
[b]3.[/b] la creatura entra in gioco (con una tessera Creatura) su una casella con quegli elementi.

[color=#a3141e]Una creatura termina subito il suo movimento se entra in una casella con uno o più elementi con cui interagisce.[/color]
Gli esploratori e le zattere eliminati vanno accanto al tabellone; il valore di un esploratore eliminato non si guarda.""", ["res://assets/img/dado_rosso.png", "res://assets/img/dado_verde.png", "res://assets/img/dado_blu.png"]],
	["Le creature del gioco base", """[b][color=#b3222e]Serpente marino[/color][/b] (dado rosso)
Movimento: 1 casella d'acqua.
Interazione: elimina le zattere e tutti gli esploratori (anche i nuotatori).

[b][color=#2f7a2a]Squalo[/color][/b] (dado verde)
Movimento: 1 o 2 caselle d'acqua.
Interazione: elimina i nuotatori.

[b][color=#2d5fa8]Kaiju[/color][/b] (dado blu)
Movimento: 1 o 2 caselle d'acqua e/o di terra.
Interazione: elimina le zattere, spinge gli esploratori su caselle vicine (anche diverse fra loro) e scaccia le altre creature secondo le loro regole di movimento.
[i]Più creature possono stare sulla stessa casella, tranne i Kaiju: nessuno può entrare nella casella di un Kaiju, tranne un altro Kaiju (che scaccia il primo).[/i]

Un [b]nuotatore[/b] è un esploratore su una casella d'acqua, non a bordo di una zattera.""", [R % "serpente", R % "squalo", R % "kaiju"]],
	["Fine della partita", """La partita finisce [b]quando non restano più esploratori da salvare[/b] oppure [b]quando viene scoperto il terzo Vulcano[/b].

[i]Nota: se è il terzo Vulcano a finire la partita, gli esploratori che non hai portato in salvo valgono 0 punti.[/i]

Si sommano i punti tesoro degli esploratori salvati. Vince chi ha più punti tesoro; in caso di parità, tutti i giocatori in parità condividono la vittoria!

[b]Esempio[/b]
Gianna ha salvato 5 esploratori, mentre 3 sono stati eliminati. Quando esplode il terzo Vulcano, i suoi 2 esploratori rimasti su una zattera sono persi: non ha fatto in tempo a portarli sulle Isole di Salvataggio.
Il suo punteggio è 4+5+1+2+4 = [b]16 punti[/b].""", [R % "esempio_punti", "res://assets/img/tessere/retro_vulcano.png"]],
	["Tessere con effetto (da applicare subito)", """[b]Creatura verde[/b] — Metti uno Squalo su questa casella. Se tutti gli Squali sono già in gioco, spostane uno qui. [i](3 spiagge, 3 foreste)[/i]

[b]Creatura blu[/b] — Metti un Kaiju su questa casella. Se entrambi i Kaiju sono in gioco, spostane uno qui. [i](3 spiagge, 2 foreste)[/i]

[b]Zattera[/b] — Metti una zattera su questa casella. [i](1 spiaggia, 3 foreste)[/i]

[b]Vortice[/b] — Togli dal tabellone tutti gli elementi (esploratori, creature e zattere) su questa casella e sulle caselle d'acqua vicine. [i](2 foreste, 4 montagne)[/i]

[b]Vulcano[/b] — Togli dal tabellone tutti gli elementi (esploratori e creature) su questa casella. Lascia il Vulcano scoperto: la casella non è più accessibile. Al terzo Vulcano la partita finisce! [i](4 montagne)[/i]""", [T % "verde", T % "blu", T % "zattera", T % "vortice", T % "vulcano"]],
	["Tessere con abilità (da tenere)", """Si tengono coperte e si usano in una delle tue fasi delle Azioni successive.

[b]Remi[/b] — Muovi di 1 o 2 caselle una zattera vuota o che controlli. [i](2 spiagge)[/i]

[b]Delfino[/b] — Muovi un tuo nuotatore di 1 o 2 caselle d'acqua. Il movimento può finire sulla terra o su una zattera. [i](3 spiagge, 1 foresta)[/i]

[b]Tuffo[/b] — Sposta una creatura qualsiasi su una casella d'acqua vuota. [i](2 foreste)[/i]

[b]Dado delle creature[/b] — Tira il dado e muovi la creatura corrispondente secondo le sue regole. [i](2 spiagge, 2 foreste)[/i]

[b]Repellente[/b] — Puoi usarlo in qualsiasi momento in cui un tuo esploratore è sulla stessa casella di uno Squalo o di un Kaiju: togli la creatura dal tabellone. [i](2 spiagge, 1 foresta)[/i]""", [T % "remi", T % "delfino", T % "tuffo", T % "dado", T % "repellente"]],
	["Domande frequenti (1)", """[b]Posso muovere un esploratore su una casella dove ce n'è già un altro?[/b]
Sì! Il limite di un esploratore per casella vale solo durante la preparazione. In partita, una casella può avere quanti esploratori vuoi.

[b]Nella fase delle Creature, chi decide dove va la creatura? In che ordine il Kaiju interagisce con gli elementi?[/b]
Il giocatore di turno fa tutte queste scelte e decide l'ordine delle interazioni.

[b]Che succede se una tessera Creatura dovrebbe mettere una creatura su una casella con un Kaiju?[/b]
La creatura non entra in gioco, a meno che non sia un Kaiju: in quel caso scaccia subito quello già presente.

[b]Che succede se scopro una tessera Zattera e la riserva di zattere è finita?[/b]
Sposta sulla casella una zattera vuota già sul tabellone. Se non ci sono zattere vuote, non succede nulla.

[b]Che succede se una zattera entra in una casella con più esploratori che posti a bordo?[/b]
È raro, ma in quel caso il giocatore di turno decide chi sale.""", [T % "zattera"]],
	["Domande frequenti (2)", """[b]Posso usare il Delfino per portare in acqua un esploratore che sta su una tessera o su una zattera?[/b]
No. I delfini stanno in mare: solo i nuotatori possono aggrapparsi alle loro pinne.

[b]Se uso la tessera Dado delle creature, tiro lo stesso il dado nella fase delle Creature?[/b]
Sì!

[b]Se uso il Repellente, i miei esploratori subiscono comunque l'interazione con la creatura?[/b]
No! Tutti gli esploratori e le zattere sulla casella della creatura si salvano e restano lì.

[b]Posso usare un Repellente per togliere più di una creatura?[/b]
No: un Repellente contro una sola creatura.

[b]Esempi di turni non validi[/b]
Un esploratore che nuota due volte nello stesso turno; un esploratore che è già a bordo di una zattera che non controlli e vuole muoverla: non puoi né nuotare di nuovo né muovere la zattera.""", [R % "turno_non_valido", R % "turno_non_valido2"]],
	["Monster Pack: preparazione", """Fra le 6 creature disponibili devi metterne in gioco [b]almeno un tipo per colore[/b]: da 3 a 6 tipi di creature per partita.

[b]Rosso:[/b] Serpente marino, Kraken — [b]Verde:[/b] Squalo, Pterodattilo — [b]Blu:[/b] Kaiju, Balena

[b]Pezzi da usare[/b] (solo quel tipo del suo colore / entrambi i tipi del colore)
Serpente marino 5 / 3 — Kraken 4 / 2
Squalo 6 / 3 — Pterodattilo 3 / 2
Kaiju 2 / 2 — Balena 5 / 3

Metti accanto al tabellone le creature verdi e blu scelte. Poi metti le creature rosse sul tabellone: i Serpenti marini sulle caselle con il serpente, i Kraken sulle caselle con il segno del Kraken.
[i]Con Serpenti e Kraken insieme: un Serpente al centro e le altre creature rosse nei 4 angoli.[/i]

[b]Con due tipi dello stesso colore[/b]
Quando scopri una tessera Creatura verde o blu, metti sulla casella una creatura di quel colore a tua scelta dalla riserva (se sono già tutte in gioco, spostane una qui).
Nella fase delle Creature muovi una creatura qualsiasi del colore uscito.""", [R % "foto_kraken", R % "foto_pterodattilo"]],
	["Le nuove creature", """[b][color=#2d5fa8]Balena[/color][/b] (blu)
Movimento: da 1 a 3 caselle d'acqua.
Interazione: elimina le zattere (chi era a bordo finisce in acqua).

[b][color=#2f7a2a]Pterodattilo[/color][/b] (verde)
Movimento: in linea retta in una delle 6 direzioni, senza limite di caselle. Si ferma su una casella d'acqua o di terra con al massimo un esploratore. Vola sopra qualsiasi cosa, ma non può fermarsi su un Vulcano, su un Kaiju o dove ci sono più esploratori.
Interazione: elimina tutti gli esploratori (anche i nuotatori).

[b][color=#b3222e]Kraken[/color][/b] (rosso)
Movimento: 1 casella d'acqua; poi, risolte le interazioni, elimina [b]un[/b] esploratore (nuotatore o no) sulla sua casella o su una vicina con il suo tentacolo. È obbligatorio, anche se gli unici bersagli sono i tuoi.
Interazione: elimina i nuotatori.
[i]Puoi mettere esploratori accanto a un Kraken, e perfino portare zattere sulla sua casella senza rischi: ma attenzione alla sua prossima mossa![/i]""", [R % "balena", R % "pterodattilo", R % "kraken"]],
	["Piranha e Uova", """[b]Piranha[/b] — Nella preparazione sostituisci una tessera Dado delle creature su spiaggia con la tessera Piranha rossa. Le 5 tessere Piranha verdi restano accanto al tabellone.
Quando nella Marea scopri il Piranha rosso, togli tutti gli elementi dalla casella e lascia la tessera scoperta. Distribuisci tutte le 5 Piranha verdi ai giocatori, una alla volta, a partire da te (con meno di 5 giocatori qualcuno ne riceve più di una). Tienile coperte come le altre abilità.
Nella fase delle Azioni puoi mettere una Piranha verde su una casella d'acqua vicina a un'altra tessera Piranha. Le tessere Piranha valgono come acqua ed [b]eliminano tutto ciò che vi viene messo o vi entra[/b] (esploratori, creature, zattere e uova).

[b]Uova[/b] — Nella preparazione sostituisci una tessera Creatura verde e una Creatura blu su spiaggia con le due tessere Uovo.
Quando scopri un Uovo, metti un segnalino Uovo su una casella d'acqua qualsiasi (vuota o occupata). [b]All'inizio della tua prossima fase delle Azioni[/b] si schiude: tira il dado e sostituisci l'Uovo con una creatura di quel colore dalla riserva; se non ce ne sono, sposta qui una creatura di quel colore già in gioco.""", [T % "piranha", T % "piranha_verde", T % "uovo"]],
	["Domande del Monster Pack e BFF", """[b]Con due tipi dello stesso colore, chi sceglie quale muovere?[/b] Il giocatore di turno, che decide anche l'ordine delle interazioni.
[b]Lo Pterodattilo può sorvolare Vulcani, creature, esploratori, zattere e Piranha? Può fermarsi lì?[/b] Vola sopra a tutto, ma non può fermarsi su un Vulcano, su un Kaiju o dove ci sono più esploratori.
[b]Il Kraken deve eliminare un esploratore anche se ci sono solo i miei?[/b] Sì.
[b]Voglio giocare una Piranha ma non c'è acqua vicina a una Piranha.[/b] Non puoi: aspetta che si scopra una casella d'acqua accanto.
[b]Vortici e Vulcani eliminano le Uova?[/b] Sì. [b]I Vortici eliminano le Piranha?[/b] No.
[b]Devo muovere la creatura anche se la sola casella libera è una Piranha?[/b] Sì.

[b]BFF — Amici per la pelle[/b]
Sostituisci i tuoi due esploratori da 1 con i due esploratori a forma di cuore del tuo colore. Si gioca come sempre. A fine partita, se hai salvato [b]entrambi[/b] i tuoi BFF dello stesso colore guadagni [b]12 punti[/b]; se ne hai salvato uno solo (o nessuno), valgono 0. Gli altri esploratori salvati contano normalmente.""", [T % "uovo"]],
	["La versione digitale", """[b]Toccare per giocare[/b] — Le caselle dove puoi agire hanno il bordo giallo. Tocca un pezzo (diventa viola) e poi una casella verde per muoverlo; il rosso avvisa di una mossa pericolosa. Se su una casella ci sono più pezzi, compare un piccolo menu. Il tasto «Lascia» annulla la scelta.
[b]Tabellone[/b] — Un dito sposta, due dita ingrandiscono e ruotano (anche su iPad); con il mouse si usano trascinamento e rotella. «3D» mostra il tavolo in rilievo, dove due dita inclinano anche la vista. «Centra» rimette tutto a posto.
[b]Chi gioca[/b] — Ogni posto può essere Umano, computer (Mozzo, Navigatore, Capitano) o vuoto; anche tutti al computer.
[b]Telefoni e online[/b] — Con «Telefoni e online» si apre una stanza: inquadrando il codice QR ognuno gioca dal suo telefono, la TV fa da tavolo. Funziona anche a distanza: basta dare il codice.
[b]Valori nascosti[/b] — Come nel gioco vero, dopo la preparazione i valori dei tuoi tesori non si vedono più (con i telefoni li rivedi solo se scegli la variante «sempre visibili»).
[b]Salvataggi[/b] — La partita si salva da sola, anche su Firebase. A fine partita: replay continuo e LOG da scaricare per allenare il computer.""", ["res://assets/img/aiuto_mostri.png"]],
]

var pagina := 0
var box: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.04, 0.12, 0.78)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(velo)
	_mostra()


func _mostra() -> void:
	if box:
		box.queue_free()
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 34)
	add_child(m)
	box = m
	var p := PanelContainer.new()
	var st := Tema.carta(26)
	st.bg_color = Color("f1deb0")
	p.add_theme_stylebox_override("panel", st)
	m.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var testa := HBoxContainer.new()
	v.add_child(testa)
	var f := Tema.fascia(PAGINE[pagina][0], 36)
	testa.add_child(f)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(sp)
	testa.add_child(Tema.etichetta("pagina %d di %d" % [pagina + 1, PAGINE.size()], 24, Color("6b4520"), Tema.pennarello))
	var corpo := HBoxContainer.new()
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corpo.add_theme_constant_override("separation", 30)
	v.add_child(corpo)
	var testo := Tema.testo_ricco(PAGINE[pagina][1], 26)
	testo.size_flags_stretch_ratio = 1.7
	testo.fit_content = false
	testo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	testo.custom_minimum_size = Vector2(700, 300)
	corpo.add_child(testo)
	var imgs: Array = PAGINE[pagina][2]
	var col := GridContainer.new()
	col.columns = 1 if imgs.size() <= 3 else 2
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("h_separation", 14)
	col.add_theme_constant_override("v_separation", 14)
	corpo.add_child(col)
	for im in imgs:
		var t := TextureRect.new()
		t.texture = load(im)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.size_flags_vertical = Control.SIZE_EXPAND_FILL
		t.custom_minimum_size = Vector2(160, 120)
		col.add_child(t)
	var piede := HBoxContainer.new()
	piede.add_theme_constant_override("separation", 12)
	v.add_child(piede)
	var ind := Tema.legno(Tema.pulsante("Indice", _indice, 24))
	piede.add_child(ind)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piede.add_child(sp2)
	var b1 := Tema.pulsante("Indietro", func(): pagina = maxi(0, pagina - 1); _mostra(), 26)
	b1.disabled = pagina == 0
	piede.add_child(b1)
	var b2 := Tema.pulsante("Avanti", func(): pagina = mini(PAGINE.size() - 1, pagina + 1); _mostra(), 26)
	b2.disabled = pagina == PAGINE.size() - 1
	piede.add_child(b2)
	piede.add_child(Tema.legno(Tema.pulsante("Chiudi", queue_free, 26)))


func _indice() -> void:
	if box:
		box.queue_free()
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 34)
	add_child(m)
	box = m
	var p := PanelContainer.new()
	m.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(Tema.fascia("Indice del regolamento", 36))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 10)
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(g)
	for i in PAGINE.size():
		var b := Tema.pulsante("%d. %s" % [i + 1, PAGINE[i][0]], func(): pagina = i; _mostra(), 23)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		g.add_child(b)
	v.add_child(Tema.legno(Tema.pulsante("Chiudi", queue_free, 26)))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		if e.keycode == KEY_RIGHT:
			pagina = mini(PAGINE.size() - 1, pagina + 1)
			_mostra()
		elif e.keycode == KEY_LEFT:
			pagina = maxi(0, pagina - 1)
			_mostra()
		elif e.keycode == KEY_ESCAPE:
			queue_free()
