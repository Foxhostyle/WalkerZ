extends Node
## Outil : capture le prototype actuel depuis trois points de vue, pour l'avant/après.
##   godot --path . res://scenes/vitrine_avant.tscn -- --host --new --save=FICHIER --port=24998 --avant=DOSSIER

const VUES := {
	"maison": [Vector3(0.0, 1.65, -1.5), Vector3(0.0, 1.5, -10.0)],
	"zombie": [Vector3(18.6, 1.5, 3.2), Vector3(22.0, 1.0, 2.0)],
	"rue": [Vector3(-24.0, 1.65, 1.2), Vector3(10.0, 1.2, 0.0)],
}


func _ready() -> void:
	var dossier := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--avant="):
			dossier = arg.trim_prefix("--avant=")
	add_child(load("res://scenes/main.tscn").instantiate())
	while Net.world == null:
		await get_tree().process_frame
	for i in 40:
		await get_tree().process_frame
	Net.world.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	cam.make_current()
	for nom: String in VUES:
		cam.global_position = VUES[nom][0]
		cam.look_at(VUES[nom][1])
		if nom == "zombie":  # il erre : on le cadre là où il est
			var z: Node3D = Net.world.zombie_nodes()[0]
			cam.global_position = z.global_position + z.global_basis.z * -3.4 + Vector3(1.2, 1.4, 0)
			cam.look_at(z.global_position + Vector3(0, 1.0, 0))
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dossier.path_join("avant-%s.png" % nom))
	get_tree().quit()
