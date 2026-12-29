class_name Voga
## Voga procedurale dell'esploratore sulla zattera: il remo si muove lungo il fianco, le due mani lo seguono
## (IK a due ossa nello spazio dello scheletro) e il busto ruota con la pagaiata.
## Lo scheletro di Meshy è in posa A, rivolto verso +z, in centimetri circa (anche 180 di altezza).

const LUNGO_REMO := 175.0


## Crea il remo (asta e pala) come figlio dello scheletro.
static func crea_remo(sk: Skeleton3D) -> Node3D:
	var r := Node3D.new()
	r.name = "Remo"
	var legno := StandardMaterial3D.new()
	legno.albedo_color = Color("8a5a2e")
	legno.roughness = 0.85
	var asta := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 3.2
	cy.bottom_radius = 3.2
	cy.height = LUNGO_REMO
	cy.radial_segments = 6
	asta.mesh = cy
	asta.material_override = legno
	asta.position.y = LUNGO_REMO * 0.5
	r.add_child(asta)
	var pala := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(20, 44, 3.5)
	pala.mesh = bx
	pala.material_override = legno
	pala.position.y = 14
	r.add_child(pala)
	sk.add_child(r)
	r.visible = false
	return r


## Mette lo scheletro nella posa della fase (0..TAU) e il remo dal lato «lato» (+1 destra, -1 sinistra).
static func posa(sk: Skeleton3D, remo: Node3D, fase: float, lato: int) -> void:
	sk.reset_bone_poses()
	var anca := sk.find_bone("Hips")
	var hp := _glob(sk, anca).origin
	# leggero piegamento in avanti e torsione del busto che segue la pagaiata
	var tors := -sin(fase) * 0.45 * lato
	_ruota_globale(sk, sk.find_bone("Spine01"), Quaternion(Vector3.UP, tors * 0.5) * Quaternion(Vector3.RIGHT, 0.18))
	_ruota_globale(sk, sk.find_bone("Spine"), Quaternion(Vector3.UP, tors * 0.5))
	# ginocchia un po' piegate
	for lr in ["Left", "Right"]:
		_ruota_globale(sk, sk.find_bone(lr + "UpLeg"), Quaternion(Vector3.RIGHT, -0.35))
		_ruota_globale(sk, sk.find_bone(lr + "Leg"), Quaternion(Vector3.RIGHT, 0.6))
	sk.set_bone_pose_position(anca, sk.get_bone_pose_position(anca) - Vector3(0, 8, 0))
	# il remo: la pala va dal davanti al dietro lungo il fianco, poi esce dall'acqua e torna avanti più in alto
	var avanti := cos(fase)                       # 1 davanti, -1 dietro
	var in_acqua := sin(fase) > -0.2
	var x := -float(lato)                         # il fianco destro dell'esploratore è verso -x
	var pala := Vector3(x * 118.0, -24.0 if in_acqua else 22.0, 38.0 * avanti)
	var alto := Vector3(x * 4.0, hp.y + 16.0 + (0.0 if in_acqua else 8.0), 24.0 + 8.0 * avanti)
	var asse := (alto - pala).normalized()
	var basso := pala + asse * (alto - pala).length() * 0.68
	remo.visible = true
	remo.transform = Transform3D(Basis(Quaternion(Vector3.UP, asse)), pala - asse * 10.0)
	# mani sull'asta: quella del lato del remo in basso, l'altra in cima
	var m_lato := "Right" if lato > 0 else "Left"
	var m_altra := "Left" if lato > 0 else "Right"
	_ik(sk, m_lato, basso, Vector3(x, -0.5, -0.5))
	_ik(sk, m_altra, alto, Vector3(-x, -0.7, -0.3))


## Ruota l'osso i nello spazio dello scheletro (la rotazione q si applica sopra la posa attuale).
static func _ruota_globale(sk: Skeleton3D, i: int, q: Quaternion) -> void:
	if i < 0:
		return
	var p := sk.get_bone_parent(i)
	var gp := _glob(sk, p) if p >= 0 else Transform3D.IDENTITY
	var g := _glob(sk, i)
	var nuova := Basis(q) * g.basis
	sk.set_bone_pose_rotation(i, (gp.basis.inverse() * nuova).get_rotation_quaternion())


## Orienta l'osso i perché punti (verso il figlio f) nella direzione globale d.
static func _punta(sk: Skeleton3D, i: int, f: int, d: Vector3) -> void:
	var g := _glob(sk, i)
	var gf := _glob(sk, f)
	var ora := (gf.origin - g.origin).normalized()
	if ora.length() < 0.5 or d.length() < 0.001:
		return
	_ruota_globale(sk, i, Quaternion(ora, d.normalized()))


## IK a due ossa del braccio «lr» verso il punto t, con il gomito spinto verso «polo».
static func _ik(sk: Skeleton3D, lr: String, t: Vector3, polo: Vector3) -> void:
	var ib := sk.find_bone(lr + "Arm")
	var iv := sk.find_bone(lr + "ForeArm")
	var im := sk.find_bone(lr + "Hand")
	if ib < 0 or iv < 0 or im < 0:
		return
	var s := _glob(sk, ib).origin
	var a := s.distance_to(_glob(sk, iv).origin)
	var b := _glob(sk, iv).origin.distance_to(_glob(sk, im).origin)
	var st := t - s
	var dd := clampf(st.length(), absf(a - b) + 0.01, a + b - 0.01)
	var dir := st.normalized()
	# distanza del gomito lungo la linea spalla-mano e sua altezza dalla linea
	var x := (a * a - b * b + dd * dd) / (2.0 * dd)
	var h := sqrt(maxf(0.0, a * a - x * x))
	var pv := (polo - dir * polo.dot(dir)).normalized()
	var gomito := s + dir * x + pv * h
	_punta(sk, ib, iv, gomito - s)
	_punta(sk, iv, im, (s + dir * dd) - gomito)


## Posa globale (spazio dello scheletro) calcolata dalle pose locali: non dipende dalla cache dello scheletro.
static func _glob(sk: Skeleton3D, i: int) -> Transform3D:
	var t := Transform3D.IDENTITY
	while i >= 0:
		t = sk.get_bone_pose(i) * t
		i = sk.get_bone_parent(i)
	return t


## Ripulisce le animazioni di Meshy: nell'attesa i fianchi non ruotano più (prima l'omino si girava fino a 80°)
## e nessuna animazione «in posto» sposta l'omino in avanti (la nuotata di Meshy avanza a ogni ciclo).
static func sistema_animazioni(ap: AnimationPlayer) -> void:
	if ap == null or ap.has_meta("sistemate"):
		return
	ap.set_meta("sistemate", true)
	# «fiato» comincia con una corsa: si tiene solo la parte finale, quando l'esploratore si ferma ad ansimare
	for nome in ap.get_animation_list():
		if String(nome).ends_with("fiato"):
			_ritaglia(ap.get_animation(nome), 0.68)
	for nome in ap.get_animation_list():
		var an := ap.get_animation(nome)
		var base := String(nome).get_slice("/", String(nome).get_slice_count("/") - 1)
		for t in an.get_track_count():
			if not String(an.track_get_path(t)).ends_with(":Hips"):
				continue
			var n := an.track_get_key_count(t)
			if n == 0:
				continue
			if an.track_get_type(t) == Animation.TYPE_POSITION_3D and base in ["fermo", "fermo2", "fiato", "guarda", "nuota", "galla", "festa"]:
				var p0: Vector3 = an.track_get_key_value(t, 0)
				if base == "fiato":
					p0 = Vector3(0, 0, 8)      # dopo il taglio l'omino sarebbe rimasto dove finiva la corsa
				for k in n:
					var p: Vector3 = an.track_get_key_value(t, k)
					an.track_set_key_value(t, k, Vector3(p0.x, p.y, p0.z))
			elif an.track_get_type(t) == Animation.TYPE_ROTATION_3D and base in ["fermo", "fermo2", "fiato", "guarda", "galla"]:
				var media := 0.0
				for k in n:
					media += (an.track_get_key_value(t, k) as Quaternion).get_euler(EULER_ORDER_YXZ).y
				media /= n
				for k in n:
					var e := (an.track_get_key_value(t, k) as Quaternion).get_euler(EULER_ORDER_YXZ)
					an.track_set_key_value(t, k, Quaternion.from_euler(Vector3(e.x, media, e.z)))



## Toglie l'inizio di un'animazione (fino alla frazione «da» della durata) e anticipa il resto.
static func _ritaglia(an: Animation, da: float) -> void:
	var t0 := an.length * da
	for t in an.get_track_count():
		var k := an.track_get_key_count(t) - 1
		while k >= 0:
			var tk := an.track_get_key_time(t, k)
			if tk < t0 - 0.0001:
				an.track_remove_key(t, k)
			k -= 1
		for j in an.track_get_key_count(t):
			an.track_set_key_time(t, j, an.track_get_key_time(t, j) - t0)
	an.length = an.length - t0
