class_name Mondo3D
extends SubViewportContainer
## Il tabellone in 3D: tessere in rilievo (spiagge basse, foreste medie, montagne alte), zattere, esploratori animati
## (modello fatto con Meshy: corrono, nuotano, festeggiano), creature del modulo, uova e il panorama dell'isola attorno.
## Telecamera: un dito o il tasto sinistro spostano, la rotella o il pizzico avvicinano, due dita (o tasto destro)
## ruotano seguendo il verso delle dita e inclinano. I pezzi non seguono mai la telecamera.

signal cella_cliccata(c: int)

const L := 12.0                 # lato del tabellone in metri
const ALTEZZE := {"spiaggia": 0.07, "foresta": 0.13, "montagna": 0.21}
const COLORI_LATO := {"spiaggia": Color("d9b77a"), "foresta": Color("3d7a35"), "montagna": Color("5a4a6e")}
const SCALA_AVV := 0.36
const VEL := 2.2                # metri al secondo dei pezzi che si spostano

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

var tessere := {}               # cella -> MeshInstance3D
var speciali := {}
var pezzi := {}                 # chiave -> {nodo, anim, obb, ...}
var anelli := []
var etichette := {}
var _mod_avv: PackedScene
var _mod_zat: PackedScene
var _mod_cre := {}
var _mat_avv := {}
var _tex_fronte := {}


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
			tessere[c] = _tessera(c, t, _tex_fronte[t], ALTEZZE[t], COLORI_LATO[t])
		elif not c_e and tessere.has(c):
			var n: MeshInstance3D = tessere[c]
			tessere.erase(c)
			if subito:
				n.queue_free()
			else:
				var tw := create_tween()
				tw.tween_property(n, "position:y", -0.3, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_callback(n.queue_free)
	for k in f["s"]:
		var c := int(k)
		if not speciali.has(c):
			var t: String = f["s"][k]
			speciali[c] = _tessera(c, "spec_" + t, load(Dati.immagine_retro(t)), 0.02, Color("8a3030") if t == "vulcano" else Color("2a8a6a"))
			if t == "vulcano":
				_fumo(c)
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
		var p: Dictionary = pezzi[k]
		p["obb"] = obb
		p["cella"] = c
		if subito:
			p["nodo"].position = obb
		_stato_pezzo(k, p)
	for k in pezzi.keys():
		if not visti.has(k):
			_togli_pezzo(k)
	_rifai_valori()
	_rifai_evidenze()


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
	var p := {"anim": null, "tipo": k.substr(0, 1)}
	match k.substr(0, 1):
		"a":
			n = Node3D.new()
			var col: String = s["avv"][i]["col"]
			var m: Node3D = _mod_avv.instantiate()
			m.scale = Vector3.ONE * SCALA_AVV
			n.add_child(m)
			_tingi(m, col)
			var base := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.16
			cy.bottom_radius = 0.17
			cy.height = 0.03
			base.mesh = cy
			base.material_override = _mat(Dati.TINTE[col])
			base.position.y = 0.015
			n.add_child(base)
			p["modello"] = m
			p["anim"] = _trova_anim(m)
			p["base"] = base
			if s["avv"][i]["v"] == 0:
				var cuore := Label3D.new()
				cuore.text = "BFF"
				cuore.font = Tema.titolo
				cuore.font_size = 40
				cuore.pixel_size = 0.003
				cuore.rotation_degrees = Vector3(-90, 0, 0)
				cuore.position = Vector3(0, 0.035, 0.0)
				cuore.modulate = Color.WHITE
				cuore.outline_modulate = Color(0.3, 0.05, 0.1)
				n.add_child(cuore)
			n.rotation.y = randf() * TAU
			_suona_anim(p, "fermo")
		"z":
			n = Node3D.new()
			var m: Node3D = _mod_zat.instantiate()
			n.add_child(m)
			_adatta(m, Dati.PASSO_X * 2.0 * L * 0.75, false)
		"c":
			n = Node3D.new()
			var t: String = s["cre"][i]["tipo"]
			var m: Node3D = _mod_cre[t].instantiate()
			n.add_child(m)
			_adatta(m, Dati.PASSO_X * 2.0 * L * (0.95 if t in ["kaiju", "balena", "serpente", "kraken"] else 0.8), true)
			p["galleggia"] = not (t in ["kaiju", "pterodattilo"])
			p["vola"] = t == "pterodattilo"
			p["modello"] = m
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


func _suona_anim(p: Dictionary, nome: String) -> void:
	var ap: AnimationPlayer = p.get("anim")
	if ap == null:
		return
	if p.get("anim_ora", "") == nome:
		return
	for a in ap.get_animation_list():
		if a.ends_with(nome):
			var an := ap.get_animation(a)
			an.loop_mode = Animation.LOOP_NONE if nome == "festa" else Animation.LOOP_LINEAR
			ap.play(a, 0.25)
			p["anim_ora"] = nome
			return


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
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float bianco = smoothstep(0.62, 0.8, mn) * (1.0 - smoothstep(0.08, 0.2, mx - mn));
	ALBEDO = mix(c, tinta * (0.55 + 0.45 * mx), bianco);
	ROUGHNESS = 0.8;
}
"""
				var mat := ShaderMaterial.new()
				mat.shader = sh
				mat.set_shader_parameter("tex", tex)
				mat.set_shader_parameter("tinta", Dati.TINTE[col])
				_mat_avv[chiave] = mat
			mi.set_surface_override_material(si, _mat_avv[chiave])


func _stato_pezzo(k: String, p: Dictionary) -> void:
	if p["tipo"] != "a":
		return
	var a: Array = f["a"][int(k.substr(1))]
	p["acqua"] = a[1] == "acqua"
	p["salvo"] = a[1] == "salvo"


func _togli_pezzo(k: String) -> void:
	var p: Dictionary = pezzi[k]
	pezzi.erase(k)
	var n: Node3D = p["nodo"]
	if etichette.has(k):
		etichette[k].queue_free()
		etichette.erase(k)
	var tw := create_tween()
	tw.tween_property(n, "position:y", n.position.y - 0.4, 0.5)
	tw.parallel().tween_property(n, "scale", Vector3.ONE * 0.05, 0.5)
	tw.tween_callback(n.queue_free)


func in_movimento() -> bool:
	for k in pezzi:
		var p: Dictionary = pezzi[k]
		if p["nodo"].position.distance_to(p["obb"]) > 0.02:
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
		var d := obb - n.position
		var piano := Vector2(d.x, d.z)
		if piano.length() > 0.01:
			var passo := minf(piano.length(), VEL * dt)
			var dir := piano.normalized()
			n.position.x += dir.x * passo
			n.position.z += dir.y * passo
			n.rotation.y = lerp_angle(n.rotation.y, atan2(dir.x, dir.y), minf(1.0, dt * 10.0))
			if p["tipo"] == "a":
				_suona_anim(p, "nuota" if p.get("acqua", false) else "corre")
			# piccolo saltello sulla terra, salita dolce sul rilievo
			n.position.y = lerpf(n.position.y, obb.y + (0.05 * absf(sin(_t * 14.0)) if p["tipo"] == "a" and not p.get("acqua", false) else 0.0), minf(1.0, dt * 12.0))
		else:
			n.position.x = obb.x
			n.position.z = obb.z
			var y := obb.y
			if p["tipo"] == "a":
				if p.get("festa", 0.0) > 0.0:
					p["festa"] -= dt
					_suona_anim(p, "festa")
				else:
					_suona_anim(p, "nuota" if p.get("acqua", false) else "fermo")
				if p.get("acqua", false):
					y -= 0.12
			elif p.get("vola", false):
				y += 0.45 + 0.06 * sin(_t * 2.0 + float(k.hash() % 10))
			elif p.get("galleggia", false):
				y += 0.02 * sin(_t * 1.6 + float(k.hash() % 10))
				n.rotation.z = 0.04 * sin(_t * 1.1 + float(k.hash() % 7))
			n.position.y = lerpf(n.position.y, y, minf(1.0, dt * 8.0))
		if p["tipo"] == "z":
			n.rotation.z = 0.03 * sin(_t * 1.3 + float(k.hash() % 9))
	for a in anelli:
		var mi: MeshInstance3D = a
		mi.transparency = 0.25 + 0.2 * sin(_t * 5.0)
	# i valori dei tesori stanno sul tavolo davanti al pezzo (non girano con lui né con la telecamera)
	for k in etichette:
		if pezzi.has(k):
			var n: Node3D = pezzi[k]["nodo"]
			etichette[k].position = Vector3(n.position.x, maxf(0.03, n.position.y + 0.03), n.position.z + 0.24)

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


func _fumo(c: int) -> void:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 3.0
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.3
	p.gravity = Vector3(0.05, 0.05, 0)
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.3
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.33, 0.36, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = m
	p.position = a3d(Dati.uv(c), 0.1)
	radice.add_child(p)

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
