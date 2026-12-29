extends SceneTree
func _init():
	var args := OS.get_cmdline_user_args()
	var vp := SubViewport.new(); vp.size = Vector2i(1600, 500); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var r := Node3D.new(); vp.add_child(r)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); r.add_child(l)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.5,0.6,0.7); env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; r.add_child(env)
	var nome: String = args[1]
	var fix := args.size() > 2
	var aps := []
	for k in 8:
		var m: Node3D = load("res://assets/modelli/avventuriero.glb").instantiate()
		r.add_child(m)
		m.position.x = -3.5 + k * 1.0
		var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		if fix: Voga.sistema_animazioni(ap)
		ap.play(nome); ap.seek(ap.current_animation_length * k / 8.0, true); ap.pause()
	var cam := Camera3D.new(); cam.fov = 40; r.add_child(cam); cam.look_at_from_position(Vector3(0, 2.2, 5.5), Vector3(0, 0.7, 0))
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(args[0])
	quit()
