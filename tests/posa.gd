extends SceneTree
## Fotografa l'esploratore con una posa di prova: godot -s tests/posa.gd -- out.png "osso:x,y,z;osso:x,y,z"
func _init():
	var args := OS.get_cmdline_user_args()
	var vp := SubViewport.new(); vp.size = Vector2i(900, 600); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var r := Node3D.new(); vp.add_child(r)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); r.add_child(l)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.5,0.6,0.7); env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; r.add_child(env)
	for vista in 2:
		var m: Node3D = load("res://assets/modelli/avventuriero.glb").instantiate()
		r.add_child(m)
		m.position.x = -0.6 + vista * 1.2
		m.rotation_degrees.y = 0 if vista == 0 else 90
		var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		ap.stop()
		var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		sk.reset_bone_poses()
		if args.size() > 1:
			for pz in args[1].split(";", false):
				var kv = pz.split(":")
				var e = kv[1].split(",")
				var i = sk.find_bone(kv[0])
				var q := Quaternion.from_euler(Vector3(deg_to_rad(float(e[0])), deg_to_rad(float(e[1])), deg_to_rad(float(e[2]))))
				sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * q)
	var cam := Camera3D.new(); cam.fov = 40; r.add_child(cam); cam.look_at_from_position(Vector3(0, 0.9, 3.2), Vector3(0, 0.85, 0))
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(args[0])
	quit()
