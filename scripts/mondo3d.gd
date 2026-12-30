class_name Mondo3D
extends SubViewportContainer
## Il tabellone in 3D: tessere in rilievo (spiagge basse, foreste medie, montagne alte), zattere, esploratori animati
## (modello fatto con Meshy: corrono, nuotano, festeggiano), creature del modulo, uova e il panorama dell'isola attorno.
## Telecamera: un dito o il tasto sinistro spostano, la rotella o il pizzico avvicinano, due dita (o tasto destro)
## ruotano seguendo il verso delle dita e inclinano. I pezzi non seguono mai la telecamera.

signal cella_cliccata(c: int)

const L := 12.0                 # lato del tabellone in metri
const ALTEZZE := {"spiaggia": 0.10, "foresta": 0.17, "montagna": 0.25}
## colori in stile low poly: cima, bordo smussato, fianco alto, fianco basso
const COLORI := {
	"spiaggia": [Color("ffd469"), Color("f2bd55"), Color("d99c45"), Color("a0723c")],
	"foresta": [Color("58b23a"), Color("4b9a33"), Color("7b5a38"), Color("5e432a")],
	"montagna": [Color("9a8fa6"), Color("85798f"), Color("6e6378"), Color("51475b")],
}
## quanto stanno sott'acqua le creature (frazione della loro altezza): si vede solo la parte a pelo d'acqua
const IMMERSIONE := {"squalo": 0.6, "serpente": 0.4, "balena": 0.38, "kraken": 0.58, "kaiju": 0.3}
## giri nell'esagono quando sono ferme: raggio (m) e velocità (rad/s)
const GIRO := {"squalo": [0.17, 1.1], "serpente": [0.12, 0.7], "balena": [0.08, 0.45], "kraken": [0.0, 0.35], "kaiju": [0.05, 0.4], "pterodattilo": [0.24, 1.3]}
const NATURA := ["palmtree_1", "palmtree_3", "palmtree_4", "bush", "bush_large", "bush_flowers", "mountain_a", "mountain_b",
	"mountain_c", "rock_single_a", "rock_single_b", "rock_single_c", "rock_single_d", "rock_single_e"]
const SCALA_AVV := 0.36
const ATTESE := ["fermo", "fermo2", "fiato", "guarda", "guarda"]
## velocità delle animazioni di Meshy: rallentate perché nuotate e corse si riconoscano
const RITMO := {"nuota": 0.85, "galla": 1.1, "corre": 0.75, "cammina": 0.8, "fermo": 1.0, "fermo2": 1.0, "fiato": 0.85, "guarda": 0.8}
## quanto scende chi è in acqua: tenendosi a galla resta fuori dal petto in su, nuotando si vede la schiena
const IMMERSO_GALLA := -0.34
const IMMERSO_NUOTA := -0.1
## livello dell'acqua per i nuotatori: sotto questa quota il corpo si vede velato, come attraverso l'acqua
const LIVELLO_ACQUA := 0.06
const VEL := 1.25               # metri al secondo dei pezzi che si spostano (piano, per vedere nuotate e remate)

var s: Dictionary = {}
var f: Dictionary = {}
var evidenzia := {}:
	set(v):
		evidenzia = v
		_rifai_evidenze()
var valori_visibili := {}:
	set(v):
		valori_visibili = v
		_rifai_valori()
var ultima := -1

var vp: SubViewport
var radice: Node3D
var cam: Camera3D
var bersaglio := Vector3.ZERO
var dist := 15.5
var yaw := 0.0
var pitch := deg_to_rad(68)
var tocco := ToccoMappa.new()
var _premuto := Vector2.ZERO
var _mosso := false
var _tasto := 0
var _t := 0.0

var tessere := {}               # cella -> MeshInstance3D (con le sue decorazioni)
var speciali := {}
var pezzi := {}                 # chiave -> {nodo, anim, obb, ...}
var anelli := []
var etichette := {}
var _mod_avv: PackedScene
var _mod_zat: PackedScene
var _mod_cre := {}
var _mat_avv := {}
var _tex_fronte := {}
var _natura := {}
var _mod_vulcano: PackedScene
## il vulcano di Meshy ha il fumo scolpito sopra il cratere: lo taglio a questa frazione dell'altezza
const TAGLIO_VULCANO := 0.62
var _mat_roccia: StandardMaterial3D
var _morti := {}                # chiave pezzo -> come muore (dall'evento «morto»)
var _zat_via := {}              # chiave zattera -> casella dove viene distrutta o rovesciata


func _ready() -> void:
	Dati.prepara()
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_2X
	vp.handle_input_locally = false
	add_child(vp)
	radice = Node3D.new()
	vp.add_child(radice)
	_ambiente()
	_tavolo()
	_mod_avv = load("res://assets/modelli/avventuriero.glb")
	_mod_zat = load("res://assets/modelli/zattera.glb")
	for t in Dati.CREATURE:
		_mod_cre[t] = load("res://assets/modelli/%s.glb" % t)
	_mod_cre["uovo"] = load("res://assets/modelli/uovo.glb")
	_mod_vulcano = load("res://assets/modelli/vulcano.glb")
	for n in NATURA:
		_natura[n] = load("res://assets/modelli/natura/%s.glb" % n)
	_isole_salvataggio()
	for t in Dati.ORDINE_TERRENI:
		_tex_fronte[t] = load(Dati.immagine_fronte(t))
	cam = Camera3D.new()
	cam.fov = 40
	cam.near = 0.1
	cam.far = 200
	radice.add_child(cam)
	_aggiorna_cam()

# ------------------------------------------------------------------ coordinate

func a3d(uv: Vector2, h := 0.0) -> Vector3:
	return Vector3((uv.x - 0.5) * L, h, (uv.y - 0.5) * L)


func a_uv(v: Vector3) -> Vector2:
	return Vector2(v.x / L + 0.5, v.z / L + 0.5)


func altezza(c: int) -> float:
	if c < 0 or c >= Dati.N or f.is_empty():
		return 0.0
	var i := Dati.isola.find(c)
	if i >= 0 and f["t"][i] == 1:
		return ALTEZZE[s["terreni"][i]]
	if f["s"].has(str(c)):
		return 0.02
	return 0.0

# ------------------------------------------------------------------ scena

func _ambiente() -> void:
	var env := Environment.new()
	var cielo := Sky.new()
	var pm := PanoramaSkyMaterial.new()
	pm.panorama = load("res://assets/img/cielo.jpg")
	pm.energy_multiplier = 0.85
	cielo.sky_material = pm
	env.background_mode = Environment.BG_SKY
	env.sky = cielo
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.94, 1.0)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	var we := WorldEnvironment.new()
	we.environment = env
	radice.add_child(we)
	var sole := DirectionalLight3D.new()
	sole.light_color = Color(1.0, 0.96, 0.88)
	sole.light_energy = 0.55
	sole.rotation_degrees = Vector3(-55, -30, 0)
	sole.shadow_enabled = true
	sole.directional_shadow_max_distance = 40.0
	sole.shadow_opacity = 0.6
	radice.add_child(sole)


func _mat(col: Color, ruv := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = ruv
	return m


func _tavolo() -> void:
	# piano del tavolo in legno sotto il tabellone
	var tav := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(L * 2.6, L * 2.0)
	tav.mesh = pm
	tav.material_override = _mat(Color("5a3a22"), 0.9)
	tav.position = Vector3(0, -0.06, 0)
	radice.add_child(tav)
	# tabellone (con un leggero scintillio dell'acqua)
	var tab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(L, 0.05, L)
	tab.mesh = bm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment() {
	vec4 c = texture(tex, UV);
	float blu = clamp((c.b - max(c.r, c.g)) * 3.0, 0.0, 1.0);
	float onde = sin(UV.x * 90.0 + TIME * 1.3) * sin(UV.y * 80.0 - TIME * 1.1);
	ALBEDO = c.rgb * 0.92 + vec3(0.02, 0.035, 0.05) * onde * blu;
	ROUGHNESS = mix(0.95, 0.6, blu);
	SPECULAR = mix(0.05, 0.2, blu);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tex", load("res://assets/img/tabellone.jpg"))
	# la faccia superiore del BoxMesh usa la parte alta della mappa UV: si usa un piano sopra per l'immagine intera
	tab.material_override = _mat(Color("16336e"))
	tab.position = Vector3(0, -0.025, 0)
	radice.add_child(tab)
	var top := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(L, L)
	top.mesh = pl
	top.material_override = sm
	top.position = Vector3(0, 0.001, 0)
	radice.add_child(top)


## Esagono «a punta in su» in rilievo, con l'immagine della tessera sopra (ruotata di 90°).
func _mesh_esagono(alto: float, tex: Texture2D, lato_col: Color) -> Mesh:
	var w := Dati.PASSO_X * 2.0 * L * 0.985
	var R := w / sqrt(3.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for k in 6:
		var a := deg_to_rad(60 * k - 90)
		pts.append(Vector2(cos(a), sin(a)) * R)
	# faccia superiore: l'immagine è un esagono coricato, quindi u segue z e v segue x
	for k in 6:
		var p0: Vector2 = Vector2.ZERO
		var p1: Vector2 = pts[k]
		var p2: Vector2 = pts[(k + 1) % 6]
		for p in [p0, p2, p1]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5 + p.y / (2.0 * R), 0.5 - p.x / (sqrt(3.0) * R)))
			st.add_vertex(Vector3(p.x, alto, p.y))
	var m := ArrayMesh.new()
	st.generate_tangents()
	st.commit(m)
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = tex
	mt.roughness = 0.95
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, mt)
	# fianchi
	var sl := SurfaceTool.new()
	sl.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		var p1: Vector2 = pts[k]
		var p2: Vector2 = pts[(k + 1) % 6]
		var n := Vector3((p1 + p2).x, 0, (p1 + p2).y).normalized()
		for v in [Vector3(p1.x, 0, p1.y), Vector3(p1.x, alto, p1.y), Vector3(p2.x, alto, p2.y), Vector3(p1.x, 0, p1.y), Vector3(p2.x, alto, p2.y), Vector3(p2.x, 0, p2.y)]:
			sl.set_normal(n)
			sl.add_vertex(v)
	sl.commit(m)
	var ml := _mat(lato_col.darkened(0.15))
	ml.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(1, ml)
	return m


var _mesh_cache := {}


func _tessera(c: int, tipo: String, tex: Texture2D, alto: float, col: Color) -> MeshInstance3D:
	var k := tipo
	if not _mesh_cache.has(k):
		_mesh_cache[k] = _mesh_esagono(alto, tex, col)
	var n := MeshInstance3D.new()
	n.mesh = _mesh_cache[k]
	n.position = a3d(Dati.uv(c))
	radice.add_child(n)
	return n


## Tessera dell'isola in 3D: esagono in rilievo low poly (sabbia, prato, roccia) con palme, cespugli, rocce e
## montagne ai bordi; il centro resta piano e libero per gli esploratori.
func _terreno(c: int, tipo: String) -> MeshInstance3D:
	if not _mesh_cache.has("t_" + tipo):
		_mesh_cache["t_" + tipo] = _mesh_terreno(tipo, ALTEZZE[tipo])
	var n := MeshInstance3D.new()
	n.mesh = _mesh_cache["t_" + tipo]
	n.position = a3d(Dati.uv(c))
	var rng := RandomNumberGenerator.new()
	rng.seed = c * 7919 + 13
	n.rotation.y = deg_to_rad(60 * rng.randi_range(0, 5))
	radice.add_child(n)
	_decora(n, tipo, rng)
	return n


func _mesh_terreno(tipo: String, alto: float) -> ArrayMesh:
	var w := Dati.PASSO_X * 2.0 * L * 0.985
	var R := w / sqrt(3.0)
	var col: Array = COLORI[tipo]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tipo)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# anelli concentrici: centro piano, anello interno piano, anello medio (rilievi), bordo smussato
	var raggi := [0.0, 0.55, 0.82, 0.95, 1.0]
	var anelli := []
	for ri in raggi.size():
		var giro := []
		var passi := 6 if ri < 2 else 12
		for k in passi:
			var ang := deg_to_rad(360.0 * k / passi - 90.0)
			# i punti a metà lato stanno più dentro (l'esagono non è un cerchio)
			var rr: float = raggi[ri] * R * (1.0 if k % 2 == 0 or passi == 6 else cos(deg_to_rad(30)))
			var h := alto
			if ri == 2:
				h += rng.randf_range(-0.006, 0.006) + (rng.randf_range(0.0, 0.05) if tipo == "montagna" else 0.0)
			elif ri == 3:
				h -= 0.012
			elif ri == 4:
				h -= 0.034
			giro.append(Vector3(cos(ang) * rr, h, sin(ang) * rr))
		anelli.append(giro)
	var tinta := func(base: Color) -> Color:
		var k := rng.randf_range(-0.05, 0.05)
		return Color(clampf(base.r + k, 0, 1), clampf(base.g + k, 0, 1), clampf(base.b + k * 0.8, 0, 1))
	var tri := func(a: Vector3, b: Vector3, d: Vector3, cc: Color) -> void:
		var nrm := (d - a).cross(b - a).normalized()
		if nrm.y < 0 and absf(nrm.y) > 0.2:
			nrm = -nrm
		for v in [a, b, d]:
			st.set_color(cc)
			st.set_normal(nrm)
			st.add_vertex(v)
	# centro
	for k in 6:
		tri.call(anelli[0][0], anelli[1][(k + 1) % 6], anelli[1][k], tinta.call(col[0]))
	# dall'anello interno (6 punti) al medio (12 punti)
	for k in 6:
		var i0: Vector3 = anelli[1][k]
		var i1: Vector3 = anelli[1][(k + 1) % 6]
		var m0: Vector3 = anelli[2][k * 2]
		var m1: Vector3 = anelli[2][k * 2 + 1]
		var m2: Vector3 = anelli[2][(k * 2 + 2) % 12]
		tri.call(i0, m1, m0, tinta.call(col[0]))
		tri.call(i0, i1, m1, tinta.call(col[0]))
		tri.call(i1, m2, m1, tinta.call(col[0]))
	# corone esterne a 12 punti
	for ri in [2, 3]:
		for k in 12:
			var a0: Vector3 = anelli[ri][k]
			var a1: Vector3 = anelli[ri][(k + 1) % 12]
			var b0: Vector3 = anelli[ri + 1][k]
			var b1: Vector3 = anelli[ri + 1][(k + 1) % 12]
			var cc: Color = tinta.call(col[0] if ri == 2 else col[1])
			tri.call(a0, a1, b1, cc)
			tri.call(a0, b1, b0, cc)
	# fianchi: una fascia del colore del terreno e sotto la terra (o la roccia), fin sotto il tabellone
	var bordo: Array = anelli[4]
	for k in 12:
		var p0: Vector3 = bordo[k]
		var p1: Vector3 = bordo[(k + 1) % 12]
		var q0 := Vector3(p0.x, p0.y - 0.03, p0.z)
		var q1 := Vector3(p1.x, p1.y - 0.03, p1.z)
		var r0 := Vector3(p0.x * 1.02, -0.03, p0.z * 1.02)
		var r1 := Vector3(p1.x * 1.02, -0.03, p1.z * 1.02)
		var c1: Color = tinta.call(col[2])
		tri.call(p0, q1, p1, c1)
		tri.call(p0, q0, q1, c1)
		var c2: Color = tinta.call(col[3])
		tri.call(q0, r1, q1, c2)
		tri.call(q0, r0, r1, c2)
	var m := ArrayMesh.new()
	st.commit(m)
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.vertex_color_is_srgb = true
	mt.roughness = 0.92
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, mt)
	return m


## Mette un elemento naturale «nome» sulla tessera, in un angolo, alto (o largo) «misura» metri.
func _metti(n: Node3D, nome: String, ang: float, dist: float, misura: float, per_altezza: bool, alto: float, rng: RandomNumberGenerator) -> void:
	var sc: PackedScene = _natura.get(nome)
	if sc == null:
		return
	var m: Node3D = sc.instantiate()
	if nome.begins_with("palm") or nome.begins_with("bush"):
		# la conversione da FBX ha lasciato i modelli di Quaternius sdraiati: li rimetto in piedi
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as Node3D).rotation = Vector3.ZERO
	var box := _aabb(m)
	if box.size == Vector3.ZERO:
		return
	var k := misura / maxf(0.001, box.size.y if per_altezza else maxf(box.size.x, box.size.z))
	var h := Node3D.new()
	h.add_child(m)
	m.scale = Vector3.ONE * k
	m.position = Vector3(-(box.position.x + box.size.x / 2) * k, -box.position.y * k, -(box.position.z + box.size.z / 2) * k)
	h.position = Vector3(cos(ang) * dist, alto - 0.004, sin(ang) * dist)
	# rocce e montagne KayKit nel grigio viola dell'isola, non bianche
	if nome.begins_with("mountain") or nome.begins_with("rock"):
		if not _mat_roccia:
			_mat_roccia = StandardMaterial3D.new()
			for mi in m.find_children("*", "MeshInstance3D", true, false):
				var om = (mi as MeshInstance3D).mesh.surface_get_material(0)
				if om is BaseMaterial3D:
					_mat_roccia.albedo_texture = om.albedo_texture
			_mat_roccia.albedo_color = Color(0.72, 0.66, 0.78)
			_mat_roccia.roughness = 0.95
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = _mat_roccia
	h.rotation.y = rng.randf() * TAU
	n.add_child(h)


func _decora(n: Node3D, tipo: String, rng: RandomNumberGenerator) -> void:
	var w := Dati.PASSO_X * 2.0 * L
	var R := w / sqrt(3.0)
	var alto: float = ALTEZZE[tipo]
	# sei posti, uno per angolo, in ordine casuale
	var posti := [0, 1, 2, 3, 4, 5]
	for i in 6:
		var j := rng.randi_range(i, 5)
		var t: int = posti[i]
		posti[i] = posti[j]
		posti[j] = t
	var ang := func(i: int) -> float:
		return deg_to_rad(60.0 * posti[i] - 90.0 + rng.randf_range(-12, 12))
	var palme := ["palmtree_1", "palmtree_3", "palmtree_4"]
	var rocce := ["rock_single_a", "rock_single_b", "rock_single_c", "rock_single_d", "rock_single_e"]
	match tipo:
		"spiaggia":
			if rng.randf() < 0.7:
				_metti(n, palme[rng.randi() % 3], ang.call(0), R * 0.68, rng.randf_range(0.5, 0.62), true, alto, rng)
			_metti(n, rocce[rng.randi() % 5], ang.call(1), R * 0.72, rng.randf_range(0.07, 0.1), false, alto, rng)
			if rng.randf() < 0.5:
				_metti(n, rocce[rng.randi() % 5], ang.call(2), R * 0.74, rng.randf_range(0.05, 0.07), false, alto, rng)
		"foresta":
			_metti(n, palme[rng.randi() % 3], ang.call(0), R * 0.66, rng.randf_range(0.62, 0.75), true, alto, rng)
			_metti(n, palme[rng.randi() % 3], ang.call(1), R * 0.68, rng.randf_range(0.55, 0.68), true, alto, rng)
			_metti(n, palme[rng.randi() % 3], ang.call(2), R * 0.7, rng.randf_range(0.48, 0.6), true, alto, rng)
			_metti(n, ["bush_large", "bush_flowers"][rng.randi() % 2], ang.call(3), R * 0.7, rng.randf_range(0.2, 0.26), false, alto, rng)
			_metti(n, "bush", ang.call(4), R * 0.72, rng.randf_range(0.16, 0.2), false, alto, rng)
			_metti(n, ["bush_large", "bush"][rng.randi() % 2], ang.call(5), R * 0.74, rng.randf_range(0.14, 0.18), false, alto, rng)
		"montagna":
			_metti(n, ["mountain_a", "mountain_b", "mountain_c"][rng.randi() % 3], ang.call(0), R * 0.55, rng.randf_range(0.48, 0.56), false, alto - 0.02, rng)
			_metti(n, ["mountain_a", "mountain_b"][rng.randi() % 2], ang.call(1), R * 0.62, rng.randf_range(0.3, 0.36), false, alto - 0.02, rng)
			_metti(n, rocce[rng.randi() % 5], ang.call(4), R * 0.7, rng.randf_range(0.1, 0.13), false, alto, rng)
			_metti(n, rocce[rng.randi() % 5], ang.call(2), R * 0.72, rng.randf_range(0.08, 0.11), false, alto, rng)
			_metti(n, rocce[rng.randi() % 5], ang.call(3), R * 0.74, rng.randf_range(0.06, 0.08), false, alto, rng)


## Palme sulle quattro isole di salvataggio agli angoli, dietro gli esploratori in salvo.
func _isole_salvataggio() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var palme := ["palmtree_1", "palmtree_3", "palmtree_4"]
	for ang in 4:
		var verso := Vector2(1 if ang % 2 == 1 else -1, 1 if ang >= 2 else -1)
		var base := a3d(Dati.uv(Dati.N + ang))
		var h := Node3D.new()
		h.position = base
		radice.add_child(h)
		for j in 4:
			var off := Vector2(verso.x * rng.randf_range(0.45, 0.95), verso.y * rng.randf_range(0.45, 0.95))
			_metti(h, palme[j % 3], atan2(off.y, off.x), off.length(), rng.randf_range(0.45, 0.6), true, 0.0, rng)


# ------------------------------------------------------------------ aggiornamento dalla foto

func mostra(nuova: Dictionary, subito := false) -> void:
	if s.is_empty() or nuova.is_empty():
		return
	f = nuova
	# tessere dell'isola
	for i in Dati.isola.size():
		var c: int = Dati.isola[i]
		var c_e: bool = f["t"][i] == 1
		if c_e and not tessere.has(c):
			var t: String = s["terreni"][i]
			tessere[c] = _terreno(c, t)
		elif not c_e and tessere.has(c):
			var n: MeshInstance3D = tessere[c]
			tessere.erase(c)
			if subito:
				n.queue_free()
			else:
				_affonda(n, c)
	for k in f["s"]:
		var c := int(k)
		if not speciali.has(c):
			var t: String = f["s"][k]
			if t == "vulcano":
				speciali[c] = _vulcano(c, subito)
			else:
				speciali[c] = _tessera(c, "spec_" + t, load(Dati.immagine_retro(t)), 0.02, Color("2a8a6a"))
	# pezzi
	var pos := Tavola2D.posizioni(s, f)
	var visti := {}
	for k in pos:
		visti[k] = true
		var uv: Vector2 = pos[k]
		var c := _cella_di(k)
		var h := altezza(c)
		var obb := a3d(uv, h)
		if not pezzi.has(k):
			pezzi[k] = _crea_pezzo(k)
			pezzi[k]["nodo"].position = obb
			pezzi[k]["arrivato"] = true
		var p: Dictionary = pezzi[k]
		if p.has("obb") and p["obb"].distance_to(obb) > 0.01:
			p["arrivato"] = false
		p["obb"] = obb
		p["cella"] = c
		if subito:
			p["nodo"].position = obb
			p["arrivato"] = true
		_stato_pezzo(k, p, subito)
	for k in pezzi.keys():
		if not visti.has(k):
			_togli_pezzo(k)
	_morti.clear()
	_zat_via.clear()
	_rifai_valori()
	_rifai_evidenze()


## Chiamata prima di mostrare la foto di un evento: dice come sparisce chi sparisce.
func prepara_evento(e: Dictionary) -> void:
	match e.get("k", ""):
		"morto":
			_morti["a%d" % e["id"]] = {"causa": e.get("causa", ""), "c": e.get("da", -1)}
		"zattera_via":
			_zat_via["z%d" % e["z"]] = {"c": e.get("da", -1)}


func _cella_di(k: String) -> int:
	var i := int(k.substr(1))
	match k.substr(0, 1):
		"a":
			var a: Array = f["a"][i]
			if a[1] == "zattera":
				return f["z"][a[2]] if a[2] >= 0 else a[0]
			return a[0]
		"z":
			return f["z"][i]
		"c":
			return f["c"][i]
		"u":
			return f["u"][i]
	return -1


func _crea_pezzo(k: String) -> Dictionary:
	var i := int(k.substr(1))
	var n: Node3D
	var p := {"anim": null, "tipo": k.substr(0, 1), "fase": randf() * TAU}
	match k.substr(0, 1):
		"a":
			n = Node3D.new()
			var col: String = s["avv"][i]["col"]
			var m: Node3D = _mod_avv.instantiate()
			m.scale = Vector3.ONE * SCALA_AVV
			var perno := Node3D.new()       # serve al tuffo: il modello salta e fa la capriola dentro il perno
			perno.add_child(m)
			n.add_child(perno)
			_tingi(m, col)
			p["modello"] = perno
			p["anim"] = _trova_anim(m)
			Voga.sistema_animazioni(p["anim"])
			var sks := m.find_children("*", "Skeleton3D", true, false)
			if not sks.is_empty():
				p["sk"] = sks[0]
				p["remo"] = Voga.crea_remo(sks[0])
			if s["avv"][i]["v"] == 0:
				var cuore := Label3D.new()
				cuore.text = "BFF"
				cuore.font = Tema.titolo
				cuore.font_size = 40
				cuore.pixel_size = 0.003
				cuore.rotation_degrees = Vector3(-90, 0, 0)
				cuore.position = Vector3(0, 0.012, 0.12)
				cuore.modulate = Color.WHITE
				cuore.outline_modulate = Color(0.3, 0.05, 0.1)
				n.add_child(cuore)
			n.rotation.y = randf() * TAU
			p["col"] = col
			p["schiuma"] = _anello_schiuma(0.13)
			p["schiuma"].visible = false
			_suona_anim(p, "fermo")
		"z":
			n = Node3D.new()
			var m: Node3D = _mod_zat.instantiate()
			n.add_child(m)
			_adatta(m, Dati.PASSO_X * 2.0 * L * 0.75, false)
			p["modello"] = m
		"c":
			n = Node3D.new()
			var t: String = s["cre"][i]["tipo"]
			var m: Node3D = _mod_cre[t].instantiate()
			if t == "pterodattilo":
				# il modello guarda verso -x con le ali lungo z: lo giro perché voli in avanti
				for mi in m.find_children("*", "MeshInstance3D", true, false):
					(mi as Node3D).rotate_y(PI / 2)
			n.add_child(m)
			p["mat"] = Mondo3D.anima_creatura(m, t)
			_adatta(m, Dati.PASSO_X * 2.0 * L * (0.95 if t in ["kaiju", "balena", "serpente", "kraken"] else 0.8), true)
			p["specie"] = t
			p["galleggia"] = not (t in ["kaiju", "pterodattilo"])
			p["vola"] = t == "pterodattilo"
			p["modello"] = m
			p["alt"] = _aabb(n).size.y
			p["giro"] = GIRO.get(t, [0.1, 0.6])
			p["verso"] = 1.0 if randf() < 0.5 else -1.0
			if t != "pterodattilo":
				p["schiuma"] = _anello_schiuma(0.34 if t in ["balena", "kraken", "serpente", "kaiju"] else 0.22)
			n.scale = Vector3.ONE * 0.01
			create_tween().tween_property(n, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"u":
			n = Node3D.new()
			var m: Node3D = _mod_cre["uovo"].instantiate()
			n.add_child(m)
			_adatta(m, 0.35, true)
	radice.add_child(n)
	p["nodo"] = n
	return p


## Anello di schiuma bianca a pelo d'acqua (attorno alle creature).
func _anello_schiuma(r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r * 0.72
	tm.outer_radius = r
	tm.rings = 16
	tm.ring_segments = 4
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.scale = Vector3(1, 0.08, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	radice.add_child(mi)
	return mi


## Scala un modello perché la sua base sia larga «larg» metri e lo appoggia sul piano.
func _adatta(m: Node3D, larg: float, altezza_max: bool) -> void:
	var aabb := _aabb(m)
	if aabb.size == Vector3.ZERO:
		return
	var dim := maxf(aabb.size.x, aabb.size.z)
	var k := larg / maxf(0.001, dim)
	if altezza_max:
		k = minf(k, larg * 1.1 / maxf(0.001, aabb.size.y))
	m.scale = Vector3.ONE * k
	m.position = Vector3(-(aabb.position.x + aabb.size.x / 2) * k, -aabb.position.y * k, -(aabb.position.z + aabb.size.z / 2) * k)


func _aabb(n: Node) -> AABB:
	var tot := AABB()
	var primo := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var a: AABB = mi.get_aabb()
		var t := Transform3D.IDENTITY
		var x: Node = mi
		while x != n and x != null:
			if x is Node3D:
				t = (x as Node3D).transform * t
			x = x.get_parent()
		a = t * a
		if primo:
			tot = a
			primo = false
		else:
			tot = tot.merge(a)
	return tot


func _trova_anim(n: Node) -> AnimationPlayer:
	var l := n.find_children("*", "AnimationPlayer", true, false)
	return l[0] if not l.is_empty() else null


func _suona_anim(p: Dictionary, nome: String, velocita := 1.0) -> void:
	var ap: AnimationPlayer = p.get("anim")
	if ap == null:
		return
	# l'attesa cambia: ognuno ha la sua posa (tranquilla, un po' diversa, o col fiato corto) e ogni tanto la cambia
	if nome == "fermo":
		if p.get("anim_ora", "") in ATTESE:
			return
		nome = ATTESE[randi() % ATTESE.size()]
		p["attesa_t"] = randf_range(6.0, 13.0)
	if p.get("anim_ora", "") == nome:
		return
	if p.get("voga", false):
		_fine_voga(p)
	for a in ap.get_animation_list():
		if a.ends_with(nome):
			var an := ap.get_animation(a)
			an.loop_mode = Animation.LOOP_NONE if nome in ["festa", "morte"] else Animation.LOOP_LINEAR
			ap.play(a, 0.25)
			# ognuno ha il suo ritmo e il suo punto di partenza: mai tutti all'unisono
			var ciclo := nome in ATTESE or nome in ["galla", "nuota"]
			ap.speed_scale = velocita * (randf_range(0.82, 1.15) if ciclo else 1.0) * float(RITMO.get(nome, 1.0))
			if ciclo:
				ap.seek(randf() * an.length, true)
			p["anim_ora"] = nome
			return


func _inizio_voga(p: Dictionary) -> void:
	var ap: AnimationPlayer = p.get("anim")
	if ap == null or not p.has("sk"):
		return
	ap.stop()
	p["voga"] = true
	p["anim_ora"] = "voga"


func _fine_voga(p: Dictionary) -> void:
	p["voga"] = false
	if p.has("remo"):
		p["remo"].visible = false
	if p.has("sk"):
		p["sk"].reset_bone_poses()


## Colora la camicia bianca dell'esploratore con il colore del giocatore (il resto del modello resta com'è).
func _tingi(m: Node, col: String) -> void:
	for c in m.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		for si in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(si)
			var tex: Texture2D = null
			if orig is BaseMaterial3D:
				tex = (orig as BaseMaterial3D).albedo_texture
			var chiave := "%s_%d" % [col, tex.get_instance_id() if tex else 0]
			if not _mat_avv.has(chiave):
				var sh := Shader.new()
				sh.code = """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 tinta : source_color;
uniform float bagnato = 0.0;
uniform float livello = 0.06;
varying vec3 mondo;
void vertex() {
	mondo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float sotto = bagnato * (1.0 - smoothstep(livello - 0.025, livello + 0.005, mondo.y));
	vec2 onda = vec2(sin(mondo.x * 55.0 + TIME * 3.0), cos(mondo.z * 50.0 + TIME * 2.6)) * 0.012 * sotto;
	vec3 c = texture(tex, UV + onda).rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float bianco = smoothstep(0.62, 0.8, mn) * (1.0 - smoothstep(0.08, 0.2, mx - mn));
	vec3 col = mix(c, tinta * (0.55 + 0.45 * mx), bianco);
	// sott'acqua: velato d'azzurro, più chiaro e meno contrastato, con i riflessi che tremolano
	vec3 acqua = vec3(0.16, 0.5, 0.62);
	col = mix(col, mix(acqua, acqua * 1.4, 0.5 + 0.5 * sin(mondo.x * 30.0 + mondo.z * 24.0 + TIME * 2.0)) * (0.7 + 0.3 * dot(col, vec3(0.33))), sotto * 0.72);
	ALBEDO = col;
	ROUGHNESS = mix(0.8, 0.3, sotto);
}
"""
				var mat := ShaderMaterial.new()
				mat.shader = sh
				mat.set_shader_parameter("tex", tex)
				mat.set_shader_parameter("tinta", Dati.TINTE[col])
				mat.set_shader_parameter("livello", LIVELLO_ACQUA)
				_mat_avv[chiave] = mat
				var bag := mat.duplicate() as ShaderMaterial
				bag.set_shader_parameter("bagnato", 1.0)
				_mat_avv[chiave + "_b"] = bag
			mi.set_surface_override_material(si, _mat_avv[chiave])
			mi.set_meta("chiave_%d" % si, chiave)


func _stato_pezzo(k: String, p: Dictionary, subito := false) -> void:
	if p["tipo"] != "a":
		return
	var a: Array = f["a"][int(k.substr(1))]
	var prima: String = p.get("stato", "")
	if p.get("acqua", false) != (a[1] == "acqua") or not p.has("acqua"):
		_bagna(p, a[1] == "acqua")
	p["acqua"] = a[1] == "acqua"
	p["salvo"] = a[1] == "salvo"
	p["stato"] = a[1]
	p["zat"] = "z%d" % a[2] if a[1] == "zattera" and a[2] >= 0 else ""
	# il posto sulla zattera decide da che lato rema
	if a[1] == "zattera" and pezzi.has(p["zat"]):
		var dx: float = p["obb"].x - pezzi[p["zat"]]["obb"].x
		p["lato"] = 1 if dx <= 0.0 else -1
	# tuffo (dalla terra o dalla zattera in acqua): un salto ad arco, con la capriola se la zattera si rovescia
	if not subito and a[1] == "acqua" and prima in ["isola", "zattera"]:
		p["salto"] = 0.0
		p["capriola"] = prima == "zattera" and not _zat_via.is_empty()


func _bagna(p: Dictionary, si: bool) -> void:
	if not p.has("modello"):
		return
	for c in (p["modello"] as Node).find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		for k in mi.mesh.get_surface_count():
			var chiave: String = mi.get_meta("chiave_%d" % k, "")
			if chiave != "" and _mat_avv.has(chiave):
				mi.set_surface_override_material(k, _mat_avv[chiave + ("_b" if si else "")])


func _togli_pezzo(k: String) -> void:
	var p: Dictionary = pezzi[k]
	pezzi.erase(k)
	var n: Node3D = p["nodo"]
	if etichette.has(k):
		etichette[k].queue_free()
		etichette.erase(k)
	if p.has("schiuma"):
		p["schiuma"].queue_free()
	if _morti.has(k):
		_morte(p, _morti[k])
		return
	if _zat_via.has(k):
		_zattera_via(p, _zat_via[k])
		return
	var tw := create_tween()
	tw.tween_property(n, "position:y", n.position.y - 0.4, 0.5)
	tw.parallel().tween_property(n, "scale", Vector3.ONE * 0.05, 0.5)
	tw.tween_callback(n.queue_free)


## La creatura di tipo «specie» nella casella c (se c'è).
func _creatura_in(c: int, specie: String) -> Dictionary:
	for k in pezzi:
		var p: Dictionary = pezzi[k]
		if p["tipo"] == "c" and p.get("cella", -2) == c and (specie == "" or p.get("specie", "") == specie):
			return p
	return {}


## Come muore un esploratore: la creatura scatta verso di lui e lo azzanna, lo inghiotte o lo trascina giù;
## lo pterodattilo lo porta via in volo, il vortice lo risucchia, il vulcano lo scaglia in aria.
func _morte(p: Dictionary, info: Dictionary) -> void:
	var n: Node3D = p["nodo"]
	var causa: String = info.get("causa", "")
	var cre := _creatura_in(info.get("c", -1), causa)
	var dove := n.position
	if p.get("voga", false):
		_fine_voga(p)
	# la creatura scatta sulla preda e torna al suo posto
	if not cre.is_empty():
		var cn: Node3D = cre["nodo"]
		cre["attacco"] = 1.0
		_infuria(cre)
		var da := cn.position
		var verso := Vector3(dove.x - da.x, 0, dove.z - da.z)
		if verso.length() > 0.01:
			cn.rotation.y = atan2(verso.x, verso.z)
		var tw := create_tween()
		tw.tween_property(cn, "position", Vector3(dove.x, da.y + (0.2 if causa == "squalo" else 0.05), dove.z), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.25)
		tw.tween_property(cn, "position", da, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var tw2 := create_tween()
	match causa:
		"pterodattilo":
			_suona_anim(p, "galla", 2.2)
			tw2.tween_interval(0.3)
			tw2.tween_property(n, "position", dove + Vector3(randf_range(-1.5, 1.5), 2.2, -1.2), 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw2.parallel().tween_property(n, "scale", Vector3.ONE * 0.2, 1.0)
		"vortice":
			_suona_anim(p, "galla", 2.5)
			tw2.tween_property(n, "rotation:y", n.rotation.y + TAU * 3, 1.1)
			tw2.parallel().tween_property(n, "position:y", dove.y - 0.6, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw2.parallel().tween_property(n, "scale", Vector3.ONE * 0.3, 1.1)
			_bolle(dove, 0.25, 1.0)
		"vulcano":
			_suona_anim(p, "morte")
			tw2.tween_property(n, "position", dove + Vector3(randf_range(-0.6, 0.6), 1.4, randf_range(-0.6, 0.6)), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw2.parallel().tween_property(n, "rotation:x", TAU, 1.1)
			tw2.tween_property(n, "position:y", -0.5, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw2.parallel().tween_property(n, "scale", Vector3.ONE * 0.4, 0.55)
		"serpente":
			_suona_anim(p, "morte")
			tw2.tween_interval(0.25)
			var bocca: Vector3 = (cre["nodo"].position if not cre.is_empty() else dove) + Vector3(0, 0.2, 0)
			tw2.tween_property(n, "position", bocca, 0.3)
			tw2.parallel().tween_property(n, "scale", Vector3.ONE * 0.05, 0.35)
			tw2.tween_callback(func(): _particelle(bocca, Color(0.85, 0.95, 1.0), 26, 1.6, 0.6))
		_:
			# squalo, kraken e ogni altra causa: si dibatte e viene trascinato sotto, con bolle e schiuma rossastra
			var in_acqua: bool = p.get("acqua", false)
			_suona_anim(p, "galla" if in_acqua else "morte", 2.8 if in_acqua else 1.0)
			tw2.tween_interval(0.28)
			tw2.tween_callback(func():
				_particelle(dove + Vector3(0, 0.05, 0), Color(0.75, 0.12, 0.1), 22, 1.4, 0.7)
				_particelle(dove + Vector3(0, 0.05, 0), Color(0.9, 0.97, 1.0), 26, 1.8, 0.7))
			if causa == "kraken":
				tw2.tween_property(n, "rotation:y", n.rotation.y + TAU * 1.5, 0.8)
				tw2.parallel().tween_property(n, "position:y", dove.y - 0.7, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			else:
				tw2.tween_property(n, "rotation:z", 0.9, 0.25)
				tw2.tween_property(n, "position:y", dove.y - 0.6, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_bolle(dove, 0.2, 1.2)
	tw2.tween_callback(n.queue_free)


## La zattera sparisce: la balena la rovescia, il kaiju e il serpente la sfasciano, il vortice la risucchia.
func _zattera_via(p: Dictionary, info: Dictionary) -> void:
	var n: Node3D = p["nodo"]
	var c: int = info.get("c", -1)
	var dove := n.position
	var tw := create_tween()
	var balena := _creatura_in(c, "balena")
	var rompe := _creatura_in(c, "kaiju")
	if rompe.is_empty():
		rompe = _creatura_in(c, "serpente")
	if not balena.is_empty():
		var verso := 1.0 if randf() < 0.5 else -1.0
		balena["attacco"] = 0.8
		_infuria(balena)
		tw.tween_property(n, "position:y", dove.y + 0.25, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(n, "rotation:z", PI * verso, 0.55)
		tw.tween_property(n, "position:y", dove.y - 0.02, 0.2)
		tw.tween_callback(func(): _particelle(dove, Color(0.9, 0.97, 1.0), 30, 1.8, 0.7))
		tw.tween_interval(0.35)
		tw.tween_property(n, "position:y", dove.y - 0.4, 0.6)
	elif not rompe.is_empty():
		rompe["attacco"] = 0.8
		_infuria(rompe)
		tw.tween_interval(0.2)
		tw.tween_property(n, "scale", Vector3(1.3, 0.3, 1.3), 0.15)
		tw.tween_callback(func():
			_particelle(dove + Vector3(0, 0.05, 0), Color(0.55, 0.36, 0.18), 34, 2.2, 0.9)
			_particelle(dove, Color(0.9, 0.97, 1.0), 24, 1.6, 0.7))
		tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.25)
		tw.parallel().tween_property(n, "position:y", dove.y - 0.3, 0.25)
	else:
		tw.tween_property(n, "rotation:y", n.rotation.y + TAU * 2, 1.0)
		tw.parallel().tween_property(n, "position:y", dove.y - 0.5, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_bolle(dove, 0.3, 1.0)
	tw.tween_callback(n.queue_free)


## Una tessera che sprofonda: trema, il mare ribolle tutto attorno, si inclina e affonda con le sue palme.
func _affonda(n: Node3D, c: int) -> void:
	var base := n.position
	var tw := create_tween()
	tw.tween_method(func(k: float):
		n.position = base + Vector3(sin(k * 70.0) * 0.025, 0, cos(k * 55.0) * 0.025), 0.0, 1.0, 0.45)
	var inclina := Vector3(randf_range(-0.25, 0.25), n.rotation.y, randf_range(-0.25, 0.25))
	tw.tween_property(n, "position", base + Vector3(0, -0.5, 0), 1.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(n, "rotation", inclina, 1.25)
	tw.tween_callback(n.queue_free)
	var pos := a3d(Dati.uv(c), 0.01)
	_bolle(pos, Dati.PASSO_X * L * 0.95, 1.9)
	# chiazza di schiuma che si allarga e svanisce
	var sc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = Dati.PASSO_X * L * 1.05
	cm.bottom_radius = cm.top_radius
	cm.height = 0.004
	cm.radial_segments = 6
	sc.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.93, 0.98, 1.0, 0.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sc.material_override = m
	sc.rotation.y = deg_to_rad(30)
	sc.position = pos
	sc.scale = Vector3.ONE * 0.7
	sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	radice.add_child(sc)
	var t2 := create_tween()
	t2.tween_property(m, "albedo_color:a", 0.88, 0.5)
	t2.parallel().tween_property(sc, "scale", Vector3(1.0, 1, 1.0), 1.2)
	t2.tween_callback(func(): _particelle(pos, Color(0.9, 0.97, 1.0), 40, 2.2, 0.8))
	t2.tween_property(sc, "scale", Vector3(1.35, 1, 1.35), 1.4)
	t2.parallel().tween_property(m, "albedo_color:a", 0.0, 1.4)
	t2.tween_callback(sc.queue_free)


## Il mare che ribolle: bolle bianche che salgono e scoppiano per «durata» secondi in un raggio.
func _bolle(pos: Vector3, raggio: float, durata: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = int(clampf(raggio * 260.0, 50, 150))
	p.lifetime = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = raggio
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.7
	p.gravity = Vector3(0, -0.6, 0)
	p.scale_amount_min = 0.035
	p.scale_amount_max = 0.1
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.98, 1.0, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = m
	p.scale = Vector3(1, 0.35, 1)
	p.position = pos
	radice.add_child(p)
	p.emitting = true
	get_tree().create_timer(durata).timeout.connect(func(): p.emitting = false)
	get_tree().create_timer(durata + 0.8).timeout.connect(p.queue_free)


func in_movimento() -> bool:
	for k in pezzi:
		if not pezzi[k].get("arrivato", true):
			return true
	return false


func anima_avv(_e: Dictionary) -> void:
	pass


func festa(id: int) -> void:
	var k := "a%d" % id
	if pezzi.has(k):
		pezzi[k]["festa"] = 2.5

# ------------------------------------------------------------------ ogni fotogramma

func _process(dt: float) -> void:
	_t += dt
	for k in pezzi:
		var p: Dictionary = pezzi[k]
		var n: Node3D = p["nodo"]
		var obb: Vector3 = p["obb"]
		var tipo: String = p["tipo"]
		if tipo == "c" and p.get("attacco", 0.0) > 0.0:
			# la creatura sta attaccando: la muove il suo tween
			p["attacco"] -= dt
			continue
		var d := obb - n.position
		var piano := Vector2(d.x, d.z)
		if not p.get("arrivato", true):
			# chi nuota e chi va in zattera procede più piano: si vedono le bracciate e le remate lungo il percorso
			var vel := VEL
			if tipo == "z" or (tipo == "a" and p.get("stato", "") == "zattera"):
				vel = VEL * 0.6
			elif tipo == "a" and p.get("acqua", false):
				vel = VEL * 0.5
			var passo := minf(piano.length(), vel * dt)
			if piano.length() > 0.001:
				var dir := piano.normalized()
				n.position.x += dir.x * passo
				n.position.z += dir.y * passo
				n.rotation.y = lerp_angle(n.rotation.y, atan2(dir.x, dir.y), minf(1.0, dt * 10.0))
				if tipo == "a" and p.get("stato", "") == "zattera" and _zattera_in_moto(p):
					p["yaw_zat"] = atan2(dir.x, dir.y)
			if piano.length() <= 0.01:
				p["arrivato"] = true
			var y := obb.y
			if tipo == "a":
				if p.get("stato", "") == "zattera" and _zattera_in_moto(p):
					# sulla zattera che si muove si rema
					if not p.get("voga", false):
						_inizio_voga(p)
				elif p.get("acqua", false):
					_suona_anim(p, "nuota")
					y += IMMERSO_NUOTA
				else:
					_suona_anim(p, "corre")
					y += 0.05 * absf(sin(_t * 14.0))
			elif tipo == "c":
				p["giro_k"] = 0.0
				y = _quota_creatura(p, obb.y)
			n.position.y = lerpf(n.position.y, y, minf(1.0, dt * 12.0))
		else:
			var y := obb.y
			if tipo == "a":
				n.position.x = obb.x
				n.position.z = obb.z
				if p.get("festa", 0.0) > 0.0:
					p["festa"] -= dt
					_suona_anim(p, "festa")
				elif p.get("acqua", false):
					# si tiene a galla, e ogni tanto fa un giro a nuoto attorno al suo posto
					p["giro_nuoto"] = p.get("giro_nuoto", randf_range(1.0, 5.0)) - dt
					if p["giro_nuoto"] < 0.0:
						var kg: float = -p["giro_nuoto"] / 3.2
						if kg >= 1.0:
							p["giro_nuoto"] = randf_range(3.0, 6.0)
						else:
							_suona_anim(p, "nuota")
							var ang: float = p["fase"] + kg * TAU
							var r := 0.12 * sin(kg * PI)
							n.position.x = obb.x + cos(ang) * r
							n.position.z = obb.z + sin(ang) * r
							n.rotation.y = lerp_angle(n.rotation.y, atan2(-sin(ang), cos(ang)), minf(1.0, dt * 6.0))
							y += IMMERSO_NUOTA
					if p["giro_nuoto"] >= 0.0:
						_suona_anim(p, "galla")
						y += IMMERSO_GALLA
				elif p.get("stato", "") == "zattera":
					# sulla zattera il remo è sempre in mano
					if not p.get("voga", false):
						_inizio_voga(p)
				else:
					_suona_anim(p, "fermo")
			elif tipo == "c":
				# a pelo d'acqua (o in volo) girando nell'esagono
				var g: Array = p["giro"]
				p["fase"] += dt * float(g[1]) * float(p["verso"])
				p["giro_k"] = minf(1.0, p.get("giro_k", 0.0) + dt * 0.8)
				var r: float = float(g[0]) * float(p["giro_k"])
				var ang: float = p["fase"]
				var tang := Vector2(-sin(ang), cos(ang)) * float(p["verso"])
				if r > 0.01:
					n.rotation.y = lerp_angle(n.rotation.y, atan2(tang.x, tang.y), minf(1.0, dt * 4.0))
				else:
					n.rotation.y += dt * float(g[1]) * 0.5
				n.position.x = lerpf(n.position.x, obb.x + cos(ang) * r, minf(1.0, dt * 6.0))
				n.position.z = lerpf(n.position.z, obb.z + sin(ang) * r, minf(1.0, dt * 6.0))
				y = _quota_creatura(p, obb.y) + _gesto(p, dt)
				if p.get("vola", false):
					n.rotation.z = lerpf(n.rotation.z, -0.35 * float(p["verso"]), minf(1.0, dt * 3.0))
				else:
					n.rotation.z = 0.05 * sin(_t * 1.3 + p["fase"])
			else:
				n.position.x = obb.x
				n.position.z = obb.z
			n.position.y = lerpf(n.position.y, y, minf(1.0, dt * 8.0))
		# dopo un po' l'esploratore fermo cambia posa d'attesa
		if tipo == "a" and p.get("anim_ora", "") in ATTESE:
			p["attesa_t"] = p.get("attesa_t", 6.0) - dt
			if p["attesa_t"] <= 0.0:
				var altre: Array = ATTESE.filter(func(x): return x != p["anim_ora"])
				var nuova: String = altre[randi() % altre.size()]
				p["anim_ora"] = ""
				_suona_anim(p, nuova)
				p["attesa_t"] = randf_range(4.0, 9.0)
		# remata
		if tipo == "a" and p.get("voga", false):
			# il remo sta dal lato esterno della zattera (destra dell'esploratore se è sulla destra del centro)
			var zk: String = p.get("zat", "")
			if zk != "" and pezzi.has(zk):
				if p.get("arrivato", true) and not _zattera_in_moto(p):
					n.rotation.y = lerp_angle(n.rotation.y, p.get("yaw_zat", 0.0), minf(1.0, dt * 4.0))
				var dx := Vector2(obb.x - pezzi[zk]["obb"].x, obb.z - pezzi[zk]["obb"].z)
				var destra := Vector2(-cos(n.rotation.y), sin(n.rotation.y))
				if dx.length() > 0.02:
					p["lato"] = 1 if dx.dot(destra) >= 0.0 else -1
			if _zattera_in_moto(p):
				p["fase_voga"] = p.get("fase_voga", randf() * TAU) + dt * 3.6
				Voga.posa(p["sk"], p["remo"], p["fase_voga"], p.get("lato", 1))
			elif p.get("stato", "") == "zattera":
				# anche da fermi si rema: così si capisce subito che sono sulla zattera
				p["fase_voga"] = p.get("fase_voga", randf() * TAU) + dt * 3.2
				Voga.posa(p["sk"], p["remo"], p["fase_voga"], p.get("lato", 1))
			else:
				_suona_anim(p, "fermo")
		# tuffo ad arco
		if tipo == "a" and p.has("salto"):
			p["salto"] += dt / 0.5
			var s2: float = p["salto"]
			var mod: Node3D = p["modello"]
			if s2 >= 1.0:
				p.erase("salto")
				mod.rotation.x = 0.0
				mod.position.y = 0.0
			else:
				mod.position.y = sin(s2 * PI) * 0.28
				if p.get("capriola", false):
					mod.rotation.x = s2 * TAU
		# schiuma a pelo d'acqua
		if p.has("schiuma"):
			var sc: MeshInstance3D = p["schiuma"]
			if tipo == "a":
				sc.visible = p.get("acqua", false) and not p.has("salto")
			sc.position = Vector3(n.position.x, 0.012, n.position.z)
			var pul := 1.0 + 0.08 * sin(_t * 3.0 + p["fase"])
			sc.scale = Vector3(pul, 0.08, pul)
		if tipo == "z":
			n.rotation.z = 0.03 * sin(_t * 1.3 + float(k.hash() % 9))
			n.rotation.x = 0.025 * sin(_t * 1.1 + float(k.hash() % 5))
	for a in anelli:
		var mi: MeshInstance3D = a
		mi.transparency = 0.25 + 0.2 * sin(_t * 5.0)
	# i valori dei tesori stanno sul tavolo davanti al pezzo (non girano con lui né con la telecamera)
	for k in etichette:
		if pezzi.has(k):
			var n: Node3D = pezzi[k]["nodo"]
			etichette[k].position = Vector3(n.position.x, maxf(0.03, n.position.y + 0.03), n.position.z + 0.24)


## Ogni tanto la creatura fa qualcosa che si vede bene: lo squalo esce dall'acqua e azzanna, il serpente si alza e
## spalanca le fauci, il kaiju ruggisce, la balena soffia, il kraken emerge agitando i tentacoli, lo pterodattilo
## scende in picchiata. Restituisce di quanto alzarla (o abbassarla) in questo momento.
const GESTI := {"squalo": [0.16, 2.6], "serpente": [0.2, 2.8], "kaiju": [0.0, 2.8], "balena": [0.08, 3.0], "kraken": [0.16, 2.8], "pterodattilo": [-0.3, 2.6]}

func _gesto(p: Dictionary, dt: float) -> float:
	var sp: String = p.get("specie", "")
	if not GESTI.has(sp):
		return 0.0
	if not p.has("gesto_tra"):
		p["gesto_tra"] = randf_range(1.5, 5.0)
	var g: Array = GESTI[sp]
	if p.get("gesto", -1.0) < 0.0:
		p["gesto_tra"] -= dt
		if p["gesto_tra"] <= 0.0:
			p["gesto"] = 0.0
			p["gesto_tra"] = randf_range(5.0, 10.0)
			for mat in p.get("mat", []):
				(mat as ShaderMaterial).set_shader_parameter("furia", 1.0)
			if sp == "balena":
				_soffio(p)
		var mod0: Node3D = p["modello"]
		mod0.rotation.x = lerpf(mod0.rotation.x, 0.0, minf(1.0, dt * 4.0))
		return 0.0
	p["gesto"] += dt / float(g[1])
	var k: float = p["gesto"]
	var mod: Node3D = p["modello"]
	if k >= 1.0:
		p["gesto"] = -1.0
		for mat in p.get("mat", []):
			(mat as ShaderMaterial).set_shader_parameter("furia", 0.0)
		return 0.0
	# sale piano, resta un attimo con la bocca spalancata, scende piano
	var arco := smoothstep(0.0, 0.35, k) * (1.0 - smoothstep(0.7, 1.0, k))
	for mat in p.get("mat", []):
		(mat as ShaderMaterial).set_shader_parameter("furia", arco)
	# il kaiju piega indietro la testa ruggendo, lo squalo e il serpente si impennano
	match sp:
		"kaiju":
			mod.rotation.x = -0.18 * arco
		"squalo", "serpente":
			mod.rotation.x = -0.2 * arco
		_:
			mod.rotation.x = 0.0
	return float(g[0]) * arco


## Lo spruzzo della balena: una colonna d'acqua bianca che sale e ricade.
func _soffio(p: Dictionary) -> void:
	var n: Node3D = p["nodo"]
	var e := _emettitore(Vector3(0, 0.08, 0.05), 40, 1.0, Vector3.UP, 8.0, 1.3, 1.9, Vector3(0, -2.6, 0), 0.025, 0.05,
		[Color(1, 1, 1, 0.9), Color(0.85, 0.95, 1.0, 0.7), Color(0.8, 0.92, 1.0, 0.0)], true)
	e.one_shot = true
	e.explosiveness = 0.3
	n.add_child(e)
	get_tree().create_timer(1.8).timeout.connect(e.queue_free)


func _zattera_in_moto(p: Dictionary) -> bool:
	var zat: String = p.get("zat", "")
	return zat != "" and pezzi.has(zat) and not pezzi[zat].get("arrivato", true)


## Altezza di una creatura: in volo, a guado (kaiju) o mezza sott'acqua, con un leggero beccheggio.
func _quota_creatura(p: Dictionary, base: float) -> float:
	if p.get("vola", false):
		return base + 0.5 + 0.07 * sin(_t * 2.0 + p["fase"])
	var alt: float = p.get("alt", 0.3)
	return base - alt * float(IMMERSIONE.get(p.get("specie", ""), 0.4)) + 0.015 * sin(_t * 1.7 + p["fase"] * 3.0)

# ------------------------------------------------------------------ evidenze e valori

func _rifai_evidenze() -> void:
	if radice == null:
		return
	for a in anelli:
		a.queue_free()
	anelli = []
	for c in evidenzia:
		var col := Color(1.0, 0.85, 0.25)
		match evidenzia[c]:
			"dest":
				col = Color(0.4, 1.0, 0.4)
			"pericolo":
				col = Color(1.0, 0.3, 0.25)
			"sel":
				col = Color(0.85, 0.55, 1.0)
		var mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var w := Dati.PASSO_X * 2.0 * L
		tm.inner_radius = w * 0.4
		tm.outer_radius = w * 0.48
		tm.rings = 6
		tm.ring_segments = 6
		mi.mesh = tm
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.6
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = m
		mi.scale = Vector3(1, 0.25, 1)
		mi.rotation.y = deg_to_rad(30)
		if c >= Dati.N:
			mi.scale = Vector3(1.6, 0.25, 1.6)
		mi.position = a3d(Dati.uv(c), altezza(c) + 0.03)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		radice.add_child(mi)
		anelli.append(mi)


func _rifai_valori() -> void:
	if radice == null:
		return
	for k in etichette.keys():
		if not valori_visibili.has(int(k.substr(1))) or not pezzi.has(k):
			etichette[k].queue_free()
			etichette.erase(k)
	for id in valori_visibili:
		var k := "a%d" % id
		if etichette.has(k) or not pezzi.has(k) or s["avv"][id]["v"] == 0:
			continue
		var l := Label3D.new()
		l.text = str(s["avv"][id]["v"])
		l.font = Tema.titolo
		l.font_size = 64
		l.pixel_size = 0.0032
		l.rotation_degrees = Vector3(-90, 0, 0)
		l.outline_size = 14
		l.outline_modulate = Color(0.1, 0.05, 0.02)
		l.font_size = 80
		radice.add_child(l)
		etichette[k] = l

# ------------------------------------------------------------------ effetti

func effetto(tipo: String, c: int, durata := 1.0, dati := {}) -> void:
	if c < 0 or radice == null:
		return
	var pos := a3d(Dati.uv(c), altezza(c) + 0.05)
	match tipo:
		"splash":
			_particelle(pos, Color(0.85, 0.95, 1.0), 24, 1.6, 0.7)
		"morto":
			_particelle(pos, Color(0.85, 0.15, 0.1), 30, 1.8, 0.8)
		"salvo":
			_particelle(pos + Vector3(0, 0.3, 0), Color(1.0, 0.82, 0.25), 40, 2.0, 1.2)
		"vortice":
			_particelle(pos, Color(0.8, 1.0, 1.0), 60, 2.5, 1.2)
		"vulcano":
			_particelle(pos, Color(1.0, 0.45, 0.1), 80, 3.5, 1.6)
		"tessera":
			var tex: Texture2D = dati.get("tex")
			if tex:
				var n := MeshInstance3D.new()
				n.mesh = _mesh_esagono(0.02, tex, Color("ddd"))
				n.position = pos
				radice.add_child(n)
				var tw := create_tween()
				n.rotation.z = PI
				n.scale = Vector3.ONE * 0.01
				tw.tween_interval(0.55)
				tw.tween_property(n, "scale", Vector3.ONE, 0.01)
				tw.tween_property(n, "position:y", pos.y + 1.1, 0.4)
				tw.parallel().tween_property(n, "rotation:z", 0.0, 0.45)
				tw.tween_interval(0.6)
				tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.3)
				tw.tween_callback(n.queue_free)


func _particelle(pos: Vector3, col: Color, n: int, forza: float, vita: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = n
	p.lifetime = vita
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = forza * 0.5
	p.initial_velocity_max = forza
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.04
	p.scale_amount_max = 0.09
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = m
	p.position = pos
	radice.add_child(p)
	get_tree().create_timer(vita + 0.3).timeout.connect(p.queue_free)


## Il Vulcano: cono low poly di roccia basaltica con colate di lava che pulsano, cratere di lava che ribolle,
## fontana di lava, fiamme, lapilli e fumo, e una luce arancione tenue che tremola. Emerge dal mare eruttando.
func _vulcano(c: int, subito: bool) -> Node3D:
	if not _mesh_cache.has("vulcano"):
		_mesh_cache["vulcano"] = _mesh_vulcano()
	var n := Node3D.new()
	n.position = a3d(Dati.uv(c))
	radice.add_child(n)
	var cima := Vector3(0, 0.56, 0)
	if _mod_vulcano:
		var m: Node3D = _mod_vulcano.instantiate()
		Mondo3D.materiale_vulcano(m, TAGLIO_VULCANO)
		n.add_child(m)
		_adatta(m, Dati.PASSO_X * 2.0 * L * 1.0, false)
		var b := _aabb(n)
		cima = Vector3(0, b.position.y + b.size.y * (TAGLIO_VULCANO - 0.03), 0)
	else:
		var cono := MeshInstance3D.new()
		cono.mesh = _mesh_cache["vulcano"]
		n.add_child(cono)
	# lava nel cratere
	var lago := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.085
	cm.bottom_radius = 0.085
	cm.height = 0.01
	cm.radial_segments = 10
	lago.mesh = cm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded;
void fragment() {
	vec2 q = UV * 6.0;
	float b = sin(q.x * 2.1 + TIME * 1.7) * sin(q.y * 2.4 - TIME * 1.3) + 0.5 * sin((q.x + q.y) * 3.0 + TIME * 2.6);
	ALBEDO = mix(vec3(1.0, 0.32, 0.04), vec3(1.0, 0.85, 0.25), smoothstep(-0.2, 1.0, b));
}
"""
	var ml := ShaderMaterial.new()
	ml.shader = sh
	lago.material_override = ml
	lago.position.y = cima.y - 0.02
	n.add_child(lago)
	# fontana di lava: gocce incandescenti che zampillano e ricadono sui fianchi
	n.add_child(_emettitore(cima, 40, 1.2, Vector3.UP, 16.0, 1.4, 2.4, Vector3(0, -3.2, 0), 0.018, 0.04,
		[Color(1.0, 0.95, 0.45), Color(1.0, 0.45, 0.06), Color(0.55, 0.1, 0.02)], false))
	# fiamme sulla bocca del cratere
	n.add_child(_emettitore(cima, 26, 0.45, Vector3.UP, 30.0, 0.25, 0.5, Vector3(0, 0.6, 0), 0.04, 0.09,
		[Color(1.0, 0.9, 0.35), Color(1.0, 0.4, 0.05), Color(0.6, 0.08, 0.02, 0.0)], true))
	# lapilli: scintille piccole e veloci
	n.add_child(_emettitore(cima, 20, 0.9, Vector3.UP, 40.0, 1.6, 3.0, Vector3(0, -4.0, 0), 0.008, 0.016,
		[Color(1.0, 1.0, 0.7), Color(1.0, 0.6, 0.1), Color(0.8, 0.2, 0.0)], false))
	# fumo che sale
	var fumo := _emettitore(cima + Vector3(0, 0.06, 0), 16, 3.2, Vector3.UP, 12.0, 0.15, 0.3, Vector3(0.05, 0.06, 0), 0.12, 0.3,
		[Color(0.42, 0.38, 0.38, 0.55), Color(0.32, 0.3, 0.32, 0.35), Color(0.3, 0.3, 0.32, 0.0)], true)
	n.add_child(fumo)
	var luce := OmniLight3D.new()
	luce.light_color = Color(1.0, 0.5, 0.15)
	luce.omni_range = 1.3
	luce.light_energy = 0.7
	luce.position = cima + Vector3(0, 0.15, 0)
	luce.shadow_enabled = false
	n.add_child(luce)
	var tw := create_tween().set_loops()
	tw.tween_property(luce, "light_energy", 0.95, 0.18)
	tw.tween_property(luce, "light_energy", 0.6, 0.27)
	tw.tween_property(luce, "light_energy", 0.85, 0.12)
	tw.tween_property(luce, "light_energy", 0.7, 0.3)
	if not subito:
		# emerge dal mare con un'eruzione
		n.position.y = -0.55
		var t2 := create_tween()
		t2.tween_property(n, "position:y", 0.0, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t2.tween_callback(func():
			_particelle(n.position + cima, Color(1.0, 0.5, 0.08), 50, 3.2, 1.1)
			_particelle(n.position + cima, Color(0.25, 0.22, 0.22), 30, 2.0, 1.3))
		_bolle(a3d(Dati.uv(c), 0.01), Dati.PASSO_X * L * 0.9, 1.4)
	return n


func _emettitore(pos: Vector3, quanti: int, vita: float, dir: Vector3, apertura: float, vmin: float, vmax: float,
		gravita: Vector3, smin: float, smax: float, colori: Array, trasparente: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = quanti
	p.lifetime = vita
	p.direction = dir
	p.spread = apertura
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = gravita
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.04
	var g := Gradient.new()
	g.set_color(0, colori[0])
	g.set_color(1, colori[2])
	g.add_point(0.45, colori[1])
	p.color_ramp = g
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if trasparente:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	p.emitting = true
	return p


## Cono del vulcano: anelli irregolari, colate di lava (maschera nell'alfa del colore) e una conca per il cratere.
func _mesh_vulcano() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var seg := 16
	var anelli := [[0.48, -0.03], [0.46, 0.05], [0.36, 0.2], [0.24, 0.4], [0.13, 0.56], [0.075, 0.51]]
	var punti := []
	for ri in anelli.size():
		var giro := []
		for k in seg:
			var ang := TAU * k / seg + (0.0 if ri % 2 == 0 else PI / seg)
			var r: float = anelli[ri][0] * (rng.randf_range(0.88, 1.1) if ri > 0 and ri < 5 else 1.0)
			var h: float = anelli[ri][1] + (rng.randf_range(-0.02, 0.02) if ri > 0 and ri < 4 else 0.0)
			giro.append(Vector3(cos(ang) * r, h, sin(ang) * r))
		punti.append(giro)
	var colate := {2: true, 7: true, 12: true}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, d: Vector3, cc: Color) -> void:
		var nrm := (d - a).cross(b - a).normalized()
		for v in [a, b, d]:
			st.set_color(cc)
			st.set_normal(nrm)
			st.add_vertex(v)
	for ri in anelli.size() - 1:
		for k in seg:
			var a0: Vector3 = punti[ri][k]
			var a1: Vector3 = punti[ri][(k + 1) % seg]
			var b0: Vector3 = punti[ri + 1][k]
			var b1: Vector3 = punti[ri + 1][(k + 1) % seg]
			var g := rng.randf_range(0.36, 0.48)
			var lava := 0.0
			if colate.has(k) and ri >= 2 and ri <= 3:
				lava = 1.0
			elif colate.has(k) and ri == 1:
				lava = 0.45
			if ri == 4:
				lava = 0.8          # bordo interno del cratere, illuminato dalla lava
			var cc := Color(g * 1.15, g * 0.92, g * 0.85, lava)
			tri.call(a0, a1, b1, cc)
			tri.call(a0, b1, b0, cc)
	var m := ArrayMesh.new()
	st.commit(m)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
varying float lava;
varying vec3 pl;
void vertex() {
	lava = COLOR.a;
	pl = VERTEX;
}
void fragment() {
	vec3 roccia = pow(COLOR.rgb, vec3(2.2));
	float scorre = 0.6 + 0.4 * sin(pl.y * 40.0 + TIME * 3.0 + pl.x * 7.0);
	vec3 rosso = mix(vec3(0.9, 0.18, 0.02), vec3(1.0, 0.62, 0.1), scorre);
	ALBEDO = mix(roccia, rosso, lava * 0.85);
	EMISSION = rosso * lava * (0.7 + 0.5 * scorre);
	ROUGHNESS = 0.95;
}
"""
	var mt := ShaderMaterial.new()
	mt.shader = sh
	m.surface_set_material(0, mt)
	return m

# ------------------------------------------------------------------ telecamera e input

func centra() -> void:
	bersaglio = Vector3(0, 0, 0.3)
	dist = 15.5
	yaw = 0.0
	pitch = deg_to_rad(68)
	_aggiorna_cam()


func _aggiorna_cam() -> void:
	if cam == null:
		return
	pitch = clampf(pitch, deg_to_rad(20), deg_to_rad(89))
	dist = clampf(dist, 3.0, 40.0)
	bersaglio.x = clampf(bersaglio.x, -L * 0.6, L * 0.6)
	bersaglio.z = clampf(bersaglio.z, -L * 0.6, L * 0.6)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	cam.basis = b
	cam.position = bersaglio + b.z * dist


func _sul_piano(p: Vector2) -> Vector3:
	var k := Vector2(vp.size) / size
	var o := cam.project_ray_origin(p * k)
	var d := cam.project_ray_normal(p * k)
	return o + d * ((0.08 - o.y) / d.y) if absf(d.y) > 0.001 else Vector3.ZERO


func _sposta_vista(px: Vector2) -> void:
	var fk := tan(deg_to_rad(cam.fov * 0.5)) * 2.0 / size.y * dist
	var v := Vector3(-px.x * fk, 0, -px.y * fk / maxf(0.4, sin(pitch)))
	bersaglio += v.rotated(Vector3.UP, yaw)


func _clic(p: Vector2) -> void:
	var uv := a_uv(_sul_piano(p))
	var best := -1
	var bd := Dati.PASSO_X * 1.2
	for c in Dati.N + 4:
		var d := Dati.uv(c).distance_to(uv)
		var lim := bd if c < Dati.N else 0.09
		if d < lim and (best < 0 or d < Dati.uv(best).distance_to(uv)):
			best = c
	if best >= 0:
		cella_cliccata.emit(best)


func _gui_input(e: InputEvent) -> void:
	var t := tocco.evento(e)
	if not t.is_empty():
		if t["clic"]:
			_clic(t["centro"])
		elif t["dita"] == 1:
			_sposta_vista(t["sposta"])
		elif t["dita"] >= 2:
			dist /= t["zoom"]
			yaw += t["ruota"]
			pitch += t["inclina"] * 0.006
			_sposta_vista(Vector2(t["sposta"].x, 0.0))
		_aggiorna_cam()
		accept_event()
		return
	if ToccoMappa.mouse_finto(e):
		return
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			dist *= 0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11
			_aggiorna_cam()
		elif e.pressed:
			_tasto = e.button_index
			_premuto = e.position
			_mosso = false
		else:
			if not _mosso and e.button_index == MOUSE_BUTTON_LEFT:
				_clic(e.position)
			_tasto = 0
		accept_event()
	elif e is InputEventMagnifyGesture:
		dist /= e.factor
		_aggiorna_cam()
	elif e is InputEventMouseMotion and _tasto != 0:
		if e.position.distance_to(_premuto) > 6:
			_mosso = true
		if _mosso:
			if _tasto == MOUSE_BUTTON_LEFT and not e.shift_pressed:
				_sposta_vista(e.relative)
			else:
				yaw -= e.relative.x * 0.006
				pitch += e.relative.y * 0.006
			_aggiorna_cam()
		accept_event()


const SPECIE_SHADER := {"squalo": 0, "balena": 1, "serpente": 2, "kaiju": 3, "kraken": 4, "pterodattilo": 5}
const MASCELLE := {"squalo": Vector4(0.78, 0.3, -1.0, 0.75), "balena": Vector4(0.8, 0.42, -1.0, 0.7),
	"serpente": Vector4(0.84, 0.66, 0.52, 1.05), "kaiju": Vector4(0.83, 0.75, 0.6, 0.7)}
static var _shader_cre: Shader


## Dà vita a una creatura senza scheletro con uno shader che ne deforma i vertici: lo squalo e la balena muovono
## la coda e aprono la bocca, il serpente ondeggia e spalanca le fauci, il kaiju agita la coda e ruggisce, il kraken
## muove i tentacoli e pulsa, lo pterodattilo sbatte le ali. Restituisce i materiali (per l'attacco: «furia»).
static func anima_creatura(m: Node3D, specie: String) -> Array:
	if _shader_cre == null:
		_shader_cre = Shader.new()
		_shader_cre.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 colore : source_color = vec4(1.0);
uniform int specie = 0;
uniform vec3 bmin;
uniform vec3 bsize = vec3(1.0);
uniform float fase = 0.0;
uniform float furia = 0.0;
uniform float tempo_fisso = -1.0;
// mascella: x = dove sta la cerniera lungo il corpo, y = linea della bocca, z = sotto questa quota non si muove, w = apertura massima
uniform vec4 bocca = vec4(2.0, 0.0, 0.0, 0.0);

float apertura(float t, float vel) {
	return 0.06 + 0.94 * furia;
}

// apre la mascella inferiore ruotandola verso il basso attorno alla cerniera
vec3 mascella(vec3 p, vec3 n, float a) {
	float w = smoothstep(bocca.x, bocca.x + 0.05, n.z) * (1.0 - smoothstep(bocca.y - 0.02, bocca.y + 0.015, n.y))
		* smoothstep(bocca.z - 0.04, bocca.z, n.y);
	float ang = a * bocca.w * w;
	vec2 c = vec2(bmin.z + bsize.z * bocca.x, bmin.y + bsize.y * bocca.y);
	vec2 d = vec2(p.z, p.y) - c;
	vec2 r = vec2(d.x * cos(ang) + d.y * sin(ang), -d.x * sin(ang) + d.y * cos(ang));
	return vec3(p.x, c.y + r.y, c.x + r.x);
}

void vertex() {
	float t = (tempo_fisso >= 0.0 ? tempo_fisso : TIME) + fase;
	float vel = 1.0 + furia * 0.25;
	vec3 n = (VERTEX - bmin) / bsize;
	vec3 p = VERTEX;
	if (specie == 0 || specie == 1) {
		float u = 1.0 - n.z;                      // 0 la testa, 1 la coda
		float coda = u * u;
		if (specie == 0) {
			p.x += sin(t * 2.4 * vel - u * 3.5) * 0.2 * coda * bsize.z;
		} else {
			p.y += sin(t * 1.3 * vel - u * 3.0) * 0.09 * coda * bsize.z;
			p.x += sin(t * 1.1 - u * 2.0) * 0.03 * coda * bsize.z;
		}
		p = mascella(p, n, apertura(t, vel));
	} else if (specie == 2) {
		p.x += sin(t * 1.4 * vel + n.z * 6.0 + n.y * 3.0) * 0.1 * bsize.x * (1.0 - n.y * 0.4);
		float collo = smoothstep(0.5, 1.0, n.y);
		p.z += sin(t * 1.4) * 0.09 * bsize.z * collo;
		p = mascella(p, n, apertura(t, vel));
	} else if (specie == 3) {
		float c = clamp((0.42 - n.z) / 0.42, 0.0, 1.0);
		p.x += sin(t * 1.4 * vel - c * 4.0) * 0.22 * pow(c, 1.5) * bsize.z;
		p.x += sin(t * 1.3) * 0.06 * bsize.x * n.y;
		p = mascella(p, n, apertura(t, vel));
	} else if (specie == 4) {
		vec2 c = n.xz - vec2(0.5);
		float ang = atan(c.x, c.y);
		float tf = (1.0 - smoothstep(0.2, 0.75, n.y)) * clamp(length(c) * 2.2, 0.0, 1.0);
		p.x += sin(t * 1.3 * vel + ang * 3.0 + n.y * 9.0) * 0.13 * bsize.x * tf;
		p.z += cos(t * 1.2 * vel + ang * 3.0 + n.y * 9.0) * 0.13 * bsize.z * tf;
		p.y += sin(t * 1.5 * vel + ang * 2.0) * 0.05 * bsize.y * tf;
		float mantello = smoothstep(0.55, 1.0, n.y);
		p.x += (n.x - 0.5) * bsize.x * 0.08 * sin(t * 1.6) * mantello;
		p.z += (n.z - 0.5) * bsize.z * 0.08 * sin(t * 1.6) * mantello;
	} else if (specie == 5) {
		// le ali sono lungo z: si alzano e si abbassano attorno al corpo
		float w = abs(n.z - 0.5) * 2.0;
		float ala = smoothstep(0.12, 1.0, w);
		float b = sin(t * 4.2 * vel);
		p.y += b * 0.55 * pow(ala, 1.2) * bsize.z * 0.5;
		p.z = mix(p.z, bmin.z + bsize.z * 0.5, ala * 0.12 * abs(b));
		p.y += sin(t * 3.5) * 0.02 * bsize.y;
	}
	VERTEX = p;
}

void fragment() {
	ALBEDO = texture(tex, UV).rgb * colore.rgb;
	ROUGHNESS = 0.8;
}
"""
	var mats := []
	for c in m.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var om := mi.mesh.surface_get_material(0)
		var mat := ShaderMaterial.new()
		mat.shader = _shader_cre
		if om is BaseMaterial3D:
			mat.set_shader_parameter("tex", (om as BaseMaterial3D).albedo_texture)
			mat.set_shader_parameter("colore", (om as BaseMaterial3D).albedo_color)
		var b := mi.get_aabb()
		mat.set_shader_parameter("bmin", b.position)
		mat.set_shader_parameter("bsize", b.size)
		mat.set_shader_parameter("specie", SPECIE_SHADER.get(specie, 0))
		mat.set_shader_parameter("bocca", MASCELLE.get(specie, Vector4(2, 0, 0, 0)))
		mat.set_shader_parameter("fase", randf() * 10.0)
		mi.material_override = mat
		mats.append(mat)
	return mats


## La creatura attacca: muove coda, ali e bocca più in fretta e spalanca le fauci, poi si calma.
func _infuria(cre: Dictionary) -> void:
	for mat in cre.get("mat", []):
		var m: ShaderMaterial = mat
		m.set_shader_parameter("furia", 1.0)
		var tw := create_tween()
		tw.tween_interval(0.6)
		tw.tween_method(func(v: float): m.set_shader_parameter("furia", v), 1.0, 0.0, 0.8)


## Materiale del vulcano di Meshy: tiene la sua texture e taglia via il fumo scolpito sopra il cratere
## (sopra la frazione «taglio» dell'altezza), che è sostituito da fumo e lava animati.
static func materiale_vulcano(m: Node3D, taglio: float) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float quota_taglio = 10.0;
uniform float quota_centro = 10.0;
uniform vec3 centro;
uniform float raggio_centro = 0.0;
varying vec3 pl;
void vertex() {
	pl = VERTEX;
}
void fragment() {
	float yl = pl.y;
	if (yl > quota_taglio || (yl > quota_centro && length(pl.xz - centro.xz) < raggio_centro)) {
		discard;
	}
	vec3 c = texture(tex, UV).rgb;
	ALBEDO = c;
	// la lava dipinta brilla un poco e pulsa
	float lava = smoothstep(0.35, 0.6, c.r - c.b) * smoothstep(0.4, 0.7, c.r);
	EMISSION = c * lava * (0.45 + 0.25 * sin(TIME * 2.4 + yl * 30.0));
	ROUGHNESS = mix(0.85, 0.35, lava);
}
"""
	for c in m.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var b := mi.get_aabb()
		var mat := ShaderMaterial.new()
		mat.shader = sh
		var om := mi.mesh.surface_get_material(0)
		if om is BaseMaterial3D:
			mat.set_shader_parameter("tex", (om as BaseMaterial3D).albedo_texture)
		mat.set_shader_parameter("quota_taglio", b.position.y + b.size.y * taglio)
		mat.set_shader_parameter("quota_centro", b.position.y + b.size.y * (taglio - 0.07))
		mat.set_shader_parameter("centro", b.get_center())
		mat.set_shader_parameter("raggio_centro", maxf(b.size.x, b.size.z) * 0.1)
		mi.material_override = mat
