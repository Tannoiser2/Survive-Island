class_name Tavola2D
extends Control
## Il tabellone visto dall'alto: mare, isola di tessere, zattere, esploratori, creature e uova.
## Disegna la «foto» delle posizioni che gli passa main.gd (con i pezzi che scivolano verso la nuova posizione)
## e segnala le caselle toccate. Si sposta, ingrandisce e ruota con il mouse e con le dita (ToccoMappa).

signal cella_cliccata(c: int)

var s: Dictionary = {}           # stato (per giocatori, colori, terreni)
var f: Dictionary = {}           # foto delle posizioni da mostrare
var evidenzia := {}              # cella -> "sorgente" | "dest" | "pericolo" | "scelta" | "sel"
var valori_visibili := {}        # id esploratore -> true se si può mostrare il valore
var ultima := -1                 # ultima casella toccata dal gioco (cornice)
var zoom := 1.0
var spost := Vector2.ZERO
var rot := 0.0
var tocco := ToccoMappa.new()

var tex_tab: Texture2D
var tex_fronte := {}
var tex_spec := {}
var tex_esp := {}
var tex_cre := {}
var tex_uovo: Texture2D
var tex_bianco: Texture2D
var pos_vis := {}                # chiave pezzo -> posizione disegnata (uv)
var effetti := []                # [tipo, uv, tempo, dati]
var _trascina := false
var _premuto := Vector2.ZERO
var _tempo := 0.0


func _ready() -> void:
	Dati.prepara()
	Tema.prepara()
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	tex_tab = load("res://assets/img/tabellone.jpg")
	for t in Dati.ORDINE_TERRENI:
		tex_fronte[t] = load(Dati.immagine_fronte(t))
	tex_spec["vulcano"] = load(Dati.immagine_retro("vulcano"))
	tex_spec["piranha"] = load(Dati.immagine_retro("piranha"))
	tex_spec["piranha_verde"] = load(Dati.immagine_retro("piranha_verde"))
	for c in Dati.COLORI:
		tex_esp[c] = load("res://assets/img/esploratore_%s.png" % c)
	tex_bianco = load("res://assets/img/esploratore_bianco.png")
	for t in Dati.CREATURE:
		tex_cre[t] = load("res://assets/img/ritratti/gettone_%s.png" % t)
	tex_uovo = load("res://assets/img/uovo.png")


func _process(dt: float) -> void:
	_tempo += dt
	var mosso := false
	for k in pos_vis.keys():
		var obb: Vector2 = _obiettivi.get(k, pos_vis[k])
		var p: Vector2 = pos_vis[k]
		if p.distance_to(obb) > 0.0005:
			pos_vis[k] = p.move_toward(obb, dt * 0.55)
			mosso = true
	var i := 0
	while i < effetti.size():
		effetti[i][2] -= dt
		if effetti[i][2] <= 0.0:
			effetti.remove_at(i)
		else:
			i += 1
	queue_redraw()


## Vero mentre qualche pezzo sta ancora scivolando.
func in_movimento() -> bool:
	for k in pos_vis:
		if pos_vis[k].distance_to(_obiettivi.get(k, pos_vis[k])) > 0.002:
			return true
	return false


var _obiettivi := {}


## Nuova foto da mostrare: calcola dove deve stare ogni pezzo.
func mostra(nuova: Dictionary, subito := false) -> void:
	f = nuova
	_obiettivi = _calcola_posizioni()
	for k in _obiettivi:
		if subito or not pos_vis.has(k):
			pos_vis[k] = _obiettivi[k]
	for k in pos_vis.keys():
		if not _obiettivi.has(k):
			pos_vis.erase(k)
	queue_redraw()


func effetto(tipo: String, c: int, durata := 1.0, dati := {}) -> void:
	if c < 0:
		return
	effetti.append([tipo, Dati.uv(c), durata, dati, durata])

# ------------------------------------------------------------------ geometria

func lato() -> float:
	return minf(size.x, size.y) * 0.98


func a_schermo(uv: Vector2) -> Vector2:
	var L := lato() * zoom
	var c := size / 2.0 + spost
	return c + ((uv - Vector2(0.5, 0.5)) * L).rotated(rot)


func da_schermo(p: Vector2) -> Vector2:
	var L := lato() * zoom
	var c := size / 2.0 + spost
	return (p - c).rotated(-rot) / L + Vector2(0.5, 0.5)


func passo() -> float:
	return Dati.PASSO_X * 2.0          # larghezza di un esagono (da lato a lato), in frazione del tabellone


func cella_in(p: Vector2) -> int:
	var uv := da_schermo(p)
	var best := -1
	var bd := passo() * 0.6
	for c in Dati.N + 4:
		var d := Dati.uv(c).distance_to(uv)
		var lim := bd if c < Dati.N else 0.09
		if d < lim and (best < 0 or d < Dati.uv(best).distance_to(uv)):
			best = c
	return best

# ------------------------------------------------------------------ posizioni dei pezzi

func _calcola_posizioni() -> Dictionary:
	return Tavola2D.posizioni(s, f)


## Dove sta ogni pezzo (in frazione del tabellone): z<i> zattere, a<i> esploratori, c<i> creature, u<i> uova.
static func posizioni(s: Dictionary, f: Dictionary) -> Dictionary:
	var out := {}
	if f.is_empty() or s.is_empty():
		return out
	var w := Dati.PASSO_X * 2.0
	# zattere
	var zpos := {}
	for i in f["z"].size():
		var c: int = f["z"][i]
		if c >= 0:
			out["z%d" % i] = Dati.uv(c)
			zpos[i] = Dati.uv(c)
	# esploratori: a bordo (in fila sulla zattera), in acqua (attorno), sulla terra (a grappolo), in salvo (sull'isola d'angolo)
	var per_cella := {}
	for i in f["a"].size():
		var a: Array = f["a"][i]
		if not (a[1] in ["isola", "acqua", "zattera", "salvo"]):
			continue
		var k := "%d_%s" % [a[0], a[1]]
		if a[1] == "zattera":
			k = "z_%d" % a[2]
		if not per_cella.has(k):
			per_cella[k] = []
		per_cella[k].append(i)
	for k in per_cella:
		var l: Array = per_cella[k]
		var n := l.size()
		for j in n:
			var i: int = l[j]
			var a: Array = f["a"][i]
			var base: Vector2
			if a[1] == "zattera":
				base = zpos.get(a[2], Dati.uv(a[0])) + Vector2((j - (n - 1) / 2.0) * w * 0.25, -w * 0.02)
			elif a[1] == "salvo":
				var ang: int = a[0] - Dati.N
				var verso := Vector2(1 if ang % 2 == 1 else -1, 1 if ang >= 2 else -1)
				var col := j % 5
				var riga := j / 5
				base = Dati.uv(a[0]) - verso * Vector2(0.0, 0.0) + Vector2((col - 2) * w * 0.2, (riga - 1) * w * 0.28)
			elif a[1] == "acqua":
				var ang := TAU * j / maxf(1, n) + 0.6
				base = Dati.uv(a[0]) + (Vector2(cos(ang), sin(ang)) * w * 0.24 if n > 1 else Vector2(0, w * 0.06))
			else:
				var ang := TAU * j / maxf(1, n) - PI / 2
				base = Dati.uv(a[0]) + (Vector2(cos(ang), sin(ang)) * w * 0.2 if n > 1 else Vector2.ZERO)
			out["a%d" % i] = base
	# creature (spostate un po' per non coprire tutto)
	var cre_cella := {}
	for i in f["c"].size():
		var c: int = f["c"][i]
		if c < 0:
			continue
		cre_cella[c] = cre_cella.get(c, 0) + 1
		var j: int = cre_cella[c] - 1
		out["c%d" % i] = Dati.uv(c) + Vector2(w * 0.18 * (j % 2 * 2 - 1) * (1 if j > 0 else 0), -w * 0.16 + j * w * 0.1)
	for i in f["u"].size():
		var c: int = f["u"][i]
		if c >= 0:
			out["u%d" % i] = Dati.uv(c) + Vector2(-w * 0.22, w * 0.16)
	return out

# ------------------------------------------------------------------ disegno

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Tema.MARE)
	if tex_tab == null:
		return
	var L := lato() * zoom
	draw_set_transform(size / 2.0 + spost, rot, Vector2.ONE)
	draw_texture_rect(tex_tab, Rect2(-L / 2, -L / 2, L, L), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if f.is_empty() or s.is_empty():
		return
	var w := passo() * L
	# tessere dell'isola e tessere scoperte (Vulcano, Piranha)
	for i in Dati.isola.size():
		var c: int = Dati.isola[i]
		if f["t"][i] == 1:
			_esagono_img(tex_fronte[s["terreni"][i]], c, w)
	for k in f["s"]:
		var c := int(k)
		var t: String = f["s"][k]
		_esagono_img(tex_spec[t], c, w)
	# evidenze delle caselle
	for c in evidenzia:
		_evidenza(c, evidenzia[c], w)
	if ultima >= 0 and ultima < Dati.N:
		_contorno(ultima, Color(1, 1, 1, 0.55), 3.0, w)
	# zattere
	for i in f["z"].size():
		if f["z"][i] >= 0:
			_zattera(pos_vis.get("z%d" % i, Dati.uv(f["z"][i])), w)
	# uova
	for i in f["u"].size():
		if f["u"][i] >= 0:
			var p := a_schermo(pos_vis.get("u%d" % i, Dati.uv(f["u"][i])))
			draw_texture_rect(tex_uovo, Rect2(p - Vector2(w * 0.17, w * 0.21), Vector2(w * 0.34, w * 0.42)), false)
	# esploratori
	var salvi := {}
	for i in f["a"].size():
		var a: Array = f["a"][i]
		if not (a[1] in ["isola", "acqua", "zattera", "salvo"]):
			continue
		var av: Dictionary = s["avv"][i]
		var p := a_schermo(pos_vis.get("a%d" % i, Dati.uv(a[0])))
		var h := w * (0.36 if a[1] != "salvo" else 0.26)
		if a[1] == "acqua":
			draw_circle(p + Vector2(0, h * 0.18), h * 0.42, Color(0.75, 0.9, 1.0, 0.55))
		var tex: Texture2D = tex_esp[av["col"]]
		var r := Rect2(p - Vector2(h * 0.42, h * 0.62), Vector2(h * 0.84, h))
		draw_texture_rect(tex, Rect2(r.position + Vector2(2, 3), r.size), false, Color(0, 0, 0, 0.35))
		draw_texture_rect(tex, r, false)
		if av["v"] == 0:
			_cuore(p + Vector2(0, h * 0.12), h * 0.16)
		elif valori_visibili.has(i):
			_numero(p + Vector2(0, h * 0.16), str(av["v"]), h * 0.42)
		if a[1] == "acqua":
			draw_arc(p + Vector2(0, h * 0.34), h * 0.46, 0.2, PI - 0.2, 12, Color(1, 1, 1, 0.8), 2.0)
	# conteggio dei salvati sulle Isole di Salvataggio
	for a in 4:
		var n := 0
		for x in f["a"]:
			if x[1] == "salvo" and x[0] == Dati.N + a:
				n += 1
		if n > 0:
			var p := a_schermo(Dati.uv(Dati.N + a)) + Vector2(0, -w * 0.55)
			_numero(p, "%d in salvo" % n, w * 0.28, Color("fff2c0"))
	# creature
	for i in f["c"].size():
		if f["c"][i] < 0:
			continue
		var t: String = s["cre"][i]["tipo"]
		var p := a_schermo(pos_vis.get("c%d" % i, Dati.uv(f["c"][i])))
		var r := w * 0.3
		draw_circle(p + Vector2(2, 4), r, Color(0, 0, 0, 0.35))
		draw_texture_rect(tex_cre[t], Rect2(p - Vector2(r, r), Vector2(r, r) * 2), false)
	# effetti
	for e in effetti:
		_disegna_effetto(e, w)


func _esagono_img(tex: Texture2D, c: int, w: float) -> void:
	# le tessere sono esagoni «coricati»: si ruotano di 90° per combaciare con quelli del tabellone
	var p := a_schermo(Dati.uv(c))
	var lato_img := w / 0.866
	draw_set_transform(p, rot + PI / 2, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-lato_img / 2, -w / 2 * 1.0, lato_img, w), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _punti_esagono(c: int, w: float, scala := 1.0) -> PackedVector2Array:
	var p := a_schermo(Dati.uv(c))
	var R := w / 1.732 * scala
	var pts := PackedVector2Array()
	for k in 7:
		var ang := deg_to_rad(60 * k - 90) + rot
		pts.append(p + Vector2(cos(ang), sin(ang)) * R)
	return pts


func _contorno(c: int, col: Color, spessore: float, w: float) -> void:
	if c >= Dati.N:
		var p := a_schermo(Dati.uv(c))
		draw_arc(p, w * 0.75, 0, TAU, 40, col, spessore)
		return
	draw_polyline(_punti_esagono(c, w, 0.96), col, spessore, true)


func _evidenza(c: int, tipo: String, w: float) -> void:
	var col := Color(1.0, 0.85, 0.25)
	match tipo:
		"dest":
			col = Color(0.45, 1.0, 0.45)
		"pericolo":
			col = Color(1.0, 0.35, 0.3)
		"sel":
			col = Color(0.85, 0.55, 1.0)
		"scelta":
			col = Color(1.0, 0.85, 0.25)
	var pulsa := 0.55 + 0.25 * sin(_tempo * 5.0)
	if c >= Dati.N:
		var p := a_schermo(Dati.uv(c))
		draw_circle(p, w * 0.7, Color(col.r, col.g, col.b, 0.25 * pulsa))
		draw_arc(p, w * 0.7, 0, TAU, 40, col, 4.0)
		return
	var pts := _punti_esagono(c, w, 0.9)
	draw_colored_polygon(pts.slice(0, 6), Color(col.r, col.g, col.b, 0.3 * pulsa))
	draw_polyline(pts, Color(0.12, 0.06, 0.02, 0.85), 8.0, true)
	draw_polyline(pts, col, 4.5, true)


func _zattera(uv: Vector2, w: float) -> void:
	var p := a_schermo(uv)
	var lw := w * 0.78
	var lh := w * 0.36
	draw_set_transform(p, rot, Vector2.ONE)
	draw_rect(Rect2(-lw / 2 + 3, -lh / 2 + 5, lw, lh), Color(0, 0, 0, 0.35))
	for k in 5:
		var x := -lw / 2 + k * lw / 5.0
		draw_rect(Rect2(x + 1, -lh / 2, lw / 5.0 - 2, lh), Color("8b5a2b").lerp(Color("a8743f"), float(k % 2) * 0.6))
		draw_line(Vector2(x + 1, -lh / 2), Vector2(x + 1, lh / 2), Color("4a2c12"), 1.5)
	draw_rect(Rect2(-lw / 2, -lh / 2, lw, lh), Color("3e240e"), false, 2.5)
	draw_line(Vector2(-lw / 2, -lh * 0.2), Vector2(lw / 2, -lh * 0.2), Color("d9c08a"), 2.0)
	draw_line(Vector2(-lw / 2, lh * 0.25), Vector2(lw / 2, lh * 0.25), Color("d9c08a"), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _numero(p: Vector2, t: String, h: float, col := Color.WHITE) -> void:
	var fs := int(maxf(10, h * 0.9))
	var font: Font = Tema.titolo
	var dim := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pos := p + Vector2(-dim.x / 2, dim.y * 0.32)
	for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
		draw_string(font, pos + o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.05, 0.02))
	draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _cuore(p: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for k in 30:
		var t := TAU * k / 30.0
		var x := 16 * pow(sin(t), 3)
		var y := -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))
		pts.append(p + Vector2(x, y) * r / 16.0)
	draw_colored_polygon(pts, Color(1, 1, 1, 0.92))
	pts.append(pts[0])
	draw_polyline(pts, Color(0.2, 0.05, 0.05), 1.5)


func _disegna_effetto(e: Array, w: float) -> void:
	var tipo: String = e[0]
	var p := a_schermo(e[1])
	var t: float = 1.0 - e[2] / e[4]       # 0 → 1
	match tipo:
		"splash":
			for k in 3:
				var r := w * (0.2 + t * 0.6 + k * 0.12)
				draw_arc(p, r, 0, TAU, 32, Color(0.85, 0.95, 1.0, (1.0 - t) * 0.9), 3.0)
		"morto":
			var r := w * (0.25 + t * 0.5)
			draw_circle(p, r, Color(0.8, 0.1, 0.05, (1.0 - t) * 0.45))
			draw_line(p + Vector2(-r, -r) * 0.5, p + Vector2(r, r) * 0.5, Color(1, 1, 1, 1.0 - t), 5)
			draw_line(p + Vector2(r, -r) * 0.5, p + Vector2(-r, r) * 0.5, Color(1, 1, 1, 1.0 - t), 5)
		"salvo":
			for k in 8:
				var ang := TAU * k / 8.0 + t * 2.0
				draw_circle(p + Vector2(cos(ang), sin(ang)) * w * (0.2 + t * 0.6), w * 0.06 * (1.0 - t), Tema.ORO)
		"vortice":
			for k in 4:
				draw_arc(p, w * (0.3 + k * 0.35) * (1.0 - t * 0.4), t * 8.0 + k, t * 8.0 + k + 4.0, 24, Color(0.9, 1, 1, 1.0 - t), 4.0)
		"vulcano":
			for k in 10:
				var ang := TAU * k / 10.0
				draw_line(p, p + Vector2(cos(ang), sin(ang)) * w * (0.3 + t * 1.1), Color(1.0, 0.5 * (1.0 - t), 0.1, 1.0 - t), 6.0)
		"tessera":
			# la tessera tolta si capovolge e mostra il retro
			var tex: Texture2D = e[3].get("tex")
			if tex:
				var sx: float = abs(cos(t * PI * 1.0)) if t < 0.5 else 1.0
				var sc := 1.0 + t * 0.5
				var lato_img := w / 0.866 * sc
				draw_set_transform(p + Vector2(0, -t * w * 0.6), rot, Vector2(sx, 1))
				draw_texture_rect(tex, Rect2(-lato_img / 2, -w * sc / 2, lato_img, w * sc), false, Color(1, 1, 1, 1.0 if t < 0.8 else (1.0 - t) * 5.0))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ------------------------------------------------------------------ input

func _gui_input(e: InputEvent) -> void:
	var g := tocco.evento(e)
	if not g.is_empty():
		if g["dita"] >= 2 or g["zoom"] != 1.0:
			_zoom_a(g["centro"], g["zoom"])
			rot += g["ruota"]
			spost += g["sposta"]
		elif g["sposta"] != Vector2.ZERO:
			spost += g["sposta"]
		if g["clic"]:
			var c := cella_in(g["centro"])
			if c >= 0:
				cella_cliccata.emit(c)
		accept_event()
		return
	if ToccoMappa.mouse_finto(e):
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom_a(e.position, 1.1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom_a(e.position, 1.0 / 1.1)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_premuto = e.position
				_trascina = false
			elif not _trascina:
				var c := cella_in(e.position)
				if c >= 0:
					cella_cliccata.emit(c)
		accept_event()
	elif e is InputEventMouseMotion and (e.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)):
		if e.position.distance_to(_premuto) > 10 or (e.button_mask & MOUSE_BUTTON_MASK_RIGHT):
			_trascina = true
			if e.button_mask & MOUSE_BUTTON_MASK_RIGHT and e.shift_pressed:
				rot += e.relative.x * 0.005
			else:
				spost += e.relative
		accept_event()


func _zoom_a(centro: Vector2, k: float) -> void:
	var nuovo := clampf(zoom * k, 0.6, 4.0)
	k = nuovo / zoom
	var c := size / 2.0 + spost
	spost += (c - centro) * (k - 1.0)
	zoom = nuovo


func centra() -> void:
	zoom = 1.0
	spost = Vector2.ZERO
	rot = 0.0
