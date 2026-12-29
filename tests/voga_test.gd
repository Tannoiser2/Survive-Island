extends SceneTree
func _init():
	var args := OS.get_cmdline_user_args()
	var vp := SubViewport.new(); vp.size = Vector2i(1400, 700); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var r := Node3D.new(); vp.add_child(r)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); r.add_child(l)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.5,0.6,0.7); env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; r.add_child(env)
	var yaw := float(args[1]) if args.size() > 1 else 0.0
	for k in 4:
		var m: Node3D = load("res://assets/modelli/avventuriero.glb").instantiate()
		r.add_child(m)
		m.position.x = -1.8 + k * 1.2
		m.rotation_degrees.y = yaw
		var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		ap.stop()
		var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		var remo := Voga.crea_remo(sk)
		Voga.posa(sk, remo, TAU * k / 4.0, 1)
	var cam := Camera3D.new(); cam.fov = 45; r.add_child(cam); cam.look_at_from_position(Vector3(0, 1.6, 4.2), Vector3(0, 0.7, 0))
	for i in 8: await process_frame
	for sk in r.find_children("*", "Skeleton3D", true, false):
		print("dopo frame mano ", Voga._glob(sk, sk.find_bone("RightHand")).origin)
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(args[0])
	quit()
