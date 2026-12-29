extends SceneTree
## Fotografa le creature dall'alto (riga sopra, +z in basso nell'immagine) e di lato (riga sotto, +z a destra).
func _init():
	var args := OS.get_cmdline_user_args()
	var vp := SubViewport.new(); vp.size = Vector2i(1500, 560); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var r := Node3D.new(); vp.add_child(r)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-50, 30, 0); r.add_child(l)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55,0.65,0.75); env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_energy = 0.6; r.add_child(env)
	var nomi := ["serpente","squalo","kaiju","kraken","pterodattilo","balena"]
	var t := float(args[1]) if args.size() > 1 else -1.0
	var vista := args[2] if args.size() > 2 else "alto"
	for i in nomi.size():
		var m: Node3D = load("res://assets/modelli/%s.glb" % nomi[i]).instantiate()
		r.add_child(m)
		if t >= 0.0:
			for mat in Mondo3D.anima_creatura(m, nomi[i]):
				(mat as ShaderMaterial).set_shader_parameter("tempo_fisso", t)
				(mat as ShaderMaterial).set_shader_parameter("fase", 0.0)
				(mat as ShaderMaterial).set_shader_parameter("furia", float(args[3]) if args.size() > 3 else 0.0)
		m.position = Vector3(0, 0, 6.25 - i * 2.5) if vista == "lato" else Vector3(-6.25 + i * 2.5, 0, 0)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 6.6 if args.size() < 5 else float(args[4]); r.add_child(cam)
	if vista == "alto":
		cam.look_at_from_position(Vector3(0, 10, 0), Vector3.ZERO, Vector3(0, 0, -1))   # +z verso il basso dell'immagine
	elif vista == "lato":
		cam.look_at_from_position(Vector3(10, 0.4, 0), Vector3(0, 0.4, 0), Vector3.UP)   # +z verso sinistra
	else:
		cam.look_at_from_position(Vector3(0, 0.4, 10), Vector3(0, 0.4, 0), Vector3.UP)   # davanti (+z), +x a destra
	for k in 6: await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(args[0])
	quit()
