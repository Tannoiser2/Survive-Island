extends SceneTree
## Raffiche di fotografie delle animazioni 3D durante una partita fra IA:
## xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 --resolution 1280x720 -s tests/anim3d.gd -- /tmp/anim
## (serve --fixed-fps: si disegna solo durante le raffiche)
var main
var out := ""
var n := 0
var visti := 0
var raffica := []      # [nome_evento, fotogramma_iniziale]
var fatte := {}
const CERCA := ["tessera", "morto", "zattera_via", "zattera"]

func _init() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(_d: float) -> bool:
	n += 1
	RenderingServer.render_loop_enabled = not raffica.is_empty()
	if n == 5:
		for i in 4:
			main.posti[i]["tipo"] = 2
		main.posti[4]["tipo"] = 4
		main._inizia_da_menu()
		main.velocita = 1.0
	if n == 20 and not main.vista3d:
		main._cambia_vista()
	if main.s.is_empty():
		return false
	if main.storia.size() > visti:
		for i in range(visti, main.storia.size()):
			var k: String = main.storia[i]["k"]
			if k in CERCA and fatte.get(k, 0) < 2 and raffica.is_empty() and main.s["turni"] >= 2:
				fatte[k] = fatte.get(k, 0) + 1
				raffica = [k + str(fatte[k]), n]
		visti = main.storia.size()
	if not raffica.is_empty():
		var t: int = n - raffica[1]
		if t % 10 == 0 and t > 0:
			root.get_texture().get_image().save_png("%s_%s_%02d.png" % [out, raffica[0], t / 10])
		if t >= 80:
			raffica = []
	var finito: bool = fatte.get("tessera", 0) >= 2 and fatte.get("morto", 0) >= 1 and fatte.get("zattera", 0) >= 1
	return (finito and raffica.is_empty()) or n > 60000 or bool(main.s.get("fine", false))
