extends Node3D
## Banc d'essai des personnages de la vitrine : un trajet réel (départ, arrêt, virage,
## changement d'allure), les actions, et l'export des positions d'articulations image par image.
## Options (après "--") : --perso=zombie|survivant|duo  --scenario=trajet|ligne|actions|chute|repos
##   --vue=profil|face|trois|silhouette|large|portrait|rang|tete --photo=CHEMIN  --csv=CHEMIN  --sol=plat|bosses  --graine=N
##   --rang=N : N personnages côte à côte, graines successives (pour comparer les apparences)
##   --ecart=M : distance entre deux personnages du rang
##   --tour=ANGLE : tourne les personnages du rang (degrés), pour les voir de dos ou de profil

const Personnage := preload("res://scripts/vitrine/personnage.gd")

var _args := {}
var _persos: Array = []
var _cam: Camera3D
var _t := 0.0
var _image := 0
var _csv: FileAccess
var _etapes: Array = []    # par personnage : liste d'étapes restantes
var _attente: Array = []
var _colonnes: Array = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	var vue: String = _args.get("vue", "profil")
	var scenario: String = _args.get("scenario", "trajet")
	var qui: String = _args.get("perso", "zombie")
	_decor(vue)

	var types := ["zombie", "survivant"] if qui == "duo" else [qui]
	var rang := int(_args.get("rang", "0"))
	if rang > 0:
		types = []
		for k in rang:
			types.append("zombie" if qui == "zombie" or (qui == "duo" and k % 2 == 0) else "survivant")
	for k in types.size():
		var p: Node3D = Personnage.new()
		p.type = types[k]
		p.graine = int(_args.get("graine", "0")) + (k if rang > 0 else 0)
		p.casque = _args.has("casque")
		p.champignon = _args.has("champignon")
		p.tete_stade = int(_args.get("crane", "0"))
		if _args.get("sol", "plat") == "bosses":
			p.sol = _bosses
		add_child(p)
		var depart := Vector3(0, 0, -1.6 * k)
		var cap_depart := -PI / 2.0
		if rang > 0:
			depart = Vector3((k - (rang - 1) * 0.5) * float(_args.get("ecart", "0.85")), 0, 0)
			cap_depart = PI + deg_to_rad(float(_args.get("tour", "0")))
		p.placer(depart, cap_depart)
		_persos.append(p)
		_etapes.append(_scenario(scenario, types[k], depart))
		_attente.append(0.0)
		if vue == "silhouette":
			var noir := StandardMaterial3D.new()
			noir.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			noir.albedo_color = Color.BLACK
			noir.cull_mode = BaseMaterial3D.CULL_DISABLED
			p._fab.corps.material_override = noir
		p.impact.connect(func(): print("IMPACT image=%d perso=%s" % [_image, p.type]))

	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	if _args.has("csv"):
		_csv = FileAccess.open(_args["csv"], FileAccess.WRITE)
	_placer_camera()


func _bosses(x: float, z: float) -> float:
	return 0.07 * sin(x * 0.9) + 0.05 * sin(z * 1.3 + x * 0.4) + 0.03 * x * 0.3


func _scenario(nom: String, type: String, d: Vector3) -> Array:
	var lente := "erre" if type == "zombie" else "marche"
	var rapide := "chasse" if type == "zombie" else "course"
	match nom:
		"ligne":
			return [["attend", 0.5], ["va", d + Vector3(30, 0, 0), _args.get("allure", lente)]]
		"trajet":
			var k := 0.45 if type == "zombie" else 1.0
			return [["attend", 0.5], ["va", d + Vector3(5 * k, 0, 0), lente], ["attend", 1.2],
				["va", d + Vector3(9 * k, 0, 3 * k), lente], ["va", d + Vector3(9 * k + 8, 0, 3 * k), rapide],
				["va", d + Vector3(9 * k + 8 + 4 * k, 0, 3 * k - 2 * k), lente], ["attend", 1.5]]
		"actions":
			return [["attend", 0.8], ["joue", "frappe"], ["attend", 0.6], ["joue", "encaisse"], ["attend", 0.8],
				["va", d + Vector3(1.5, 0, 0), lente], ["attend", 0.5], ["joue", "frappe"], ["attend", 1.0]]
		"chute":
			return [["attend", 0.6], ["joue", "encaisse"], ["attend", 0.3], ["joue", "chute"], ["attend", 3.0]]
		"repos":
			return [["attend", 6.0], ["tourne", d + Vector3(0, 0, 5)], ["attend", 4.0]]
	return []


func _process(delta: float) -> void:
	_t += delta
	_image += 1
	for k in _persos.size():
		_avancer(k, delta)
	_placer_camera()
	if _csv != null:
		_exporter()
	# --photo=CHEMIN : enregistre l'image (après --attente images, 40 par défaut) et quitte.
	if _args.has("photo") and _image == int(_args.get("attente", "40")):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_args["photo"])
		get_tree().quit()


func _avancer(k: int, delta: float) -> void:
	var p: Node3D = _persos[k]
	if _attente[k] > 0.0:
		_attente[k] -= delta
		return
	if _etapes[k].is_empty():
		return
	var e: Array = _etapes[k][0]
	match e[0]:
		"attend":
			_attente[k] = e[1]
			_etapes[k].pop_front()
		"va":
			if not e.has("lance"):
				p.aller(e[1], e[2])
				e.append("lance")
				p.arrive.connect(func(): _etapes[k].pop_front(), CONNECT_ONE_SHOT)
		"joue":
			if not e.has("lance"):
				p.direction_coup = Vector3(-1, 0, 0.5) if e[1] != "frappe" else Vector3.ZERO
				p.jouer(e[1])
				e.append("lance")
				p.action_finie.connect(func(_a): _etapes[k].pop_front(), CONNECT_ONE_SHOT)
		"tourne":
			p.tourner_vers(e[1])
			_etapes[k].pop_front()


func _placer_camera() -> void:
	var vue: String = _args.get("vue", "profil")
	var centre := Vector3.ZERO
	for p in _persos:
		centre += p.position_sol()
	centre /= _persos.size()
	var taille := float(_args.get("taille", "2.6"))
	match vue:
		"profil":
			_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			_cam.size = taille
			_cam.position = Vector3(centre.x, 0.95, centre.z + 10)
			_cam.rotation = Vector3.ZERO
		"face":
			_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			_cam.size = taille
			_cam.position = Vector3(centre.x + 10, 0.95, centre.z)
			_cam.rotation = Vector3(0, PI / 2.0, 0)
		"dessus":
			_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			_cam.size = taille
			_cam.position = Vector3(centre.x, 10, centre.z)
			_cam.rotation = Vector3(-PI / 2.0, 0, 0)
		"trois":
			_cam.fov = 35
			_cam.position = centre + Vector3(2.6, 1.5, 3.4)
			_cam.look_at(centre + Vector3(0, 0.95, 0))
		"silhouette":
			_cam.fov = float(_args.get("fov", "12"))
			_cam.position = Vector3(centre.x, 1.6, centre.z + 30)
			_cam.look_at(centre + Vector3(0, 0.9, 0))
		"portrait":
			_cam.fov = 22
			var haut := float(_args.get("haut", "1.55"))
			_cam.position = centre + Vector3(0.5, haut + 0.05, float(_args.get("recul", "2.4")))
			_cam.look_at(centre + Vector3(0, haut, 0))
		"tete":
			# La tête en gros plan, sans perspective : pour juger sa forme (avec --rang=1 --tour=ANGLE).
			_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			_cam.size = float(_args.get("taille", "0.46"))
			# On vise l'os de la tête : un zombie voûté la porte plus bas et plus en avant.
			var sq: Skeleton3D = _persos[0]._sq
			var os_tete := sq.global_transform * sq.get_bone_global_pose(sq.find_bone("tete")).origin
			_cam.position = Vector3(os_tete.x if _persos.size() == 1 else centre.x, os_tete.y + float(_args.get("haut", "0.07")), os_tete.z + 3.0)
			_cam.rotation = Vector3.ZERO
		"rang":
			_cam.fov = 30
			_cam.position = centre + Vector3(0.0, 1.25, float(_args.get("recul", "5.2")))
			_cam.look_at(centre + Vector3(0, 0.95, 0))
		"large":
			_cam.fov = 40
			_cam.position = Vector3(centre.x + 1.0, 1.6, centre.z + 7)
			_cam.look_at(centre + Vector3(0, 0.9, 0))


func _exporter() -> void:
	var p: Node3D = _persos[0]
	var pts: Dictionary = p.points()
	if _colonnes.is_empty():
		_colonnes = pts.keys()
		_colonnes.sort()
		var entete := PackedStringArray(["image", "t", "x", "y", "z", "cap", "vitesse"])
		for c in _colonnes:
			if pts[c] is Vector3:
				entete.append_array(PackedStringArray([c + ".x", c + ".y", c + ".z"]))
			else:
				entete.append(c)
		_csv.store_line(",".join(entete))
	var s: Vector3 = p.position_sol()
	var ligne := PackedStringArray([str(_image), "%.5f" % _t, "%.5f" % s.x, "%.5f" % s.y, "%.5f" % s.z, "%.5f" % p.cap(), "%.5f" % p.vitesse()])
	for c in _colonnes:
		var v = pts.get(c)
		if v is Vector3:
			ligne.append_array(PackedStringArray(["%.5f" % v.x, "%.5f" % v.y, "%.5f" % v.z]))
		elif v is bool:
			ligne.append("1" if v else "0")
		else:
			ligne.append("%.5f" % float(v))
	_csv.store_line(",".join(ligne))
	_csv.flush()


func _decor(vue: String) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.93, 0.93) if vue == "silhouette" else Color(0.62, 0.65, 0.68)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-48, 35, 0)
	soleil.shadow_enabled = true
	soleil.light_energy = 0.8
	soleil.directional_shadow_max_distance = 30.0
	add_child(soleil)
	if vue == "silhouette":
		return
	# Sol rayé tous les 25 cm : le moindre glissement d'un pied se voit.
	var sh := Shader.new()
	sh.code = """shader_type spatial;
varying vec3 p;
uniform bool bosses = false;
float h(vec2 q) { return 0.07 * sin(q.x * 0.9) + 0.05 * sin(q.y * 1.3 + q.x * 0.4) + 0.03 * q.x * 0.3; }
void vertex() { if (bosses) { VERTEX.y += h(VERTEX.xz); } p = VERTEX; }
void fragment() {
	vec2 g = abs(fract(p.xz / 0.25) - 0.5);
	float l = step(0.46, max(g.x, g.y));
	vec2 g2 = abs(fract(p.xz) - 0.5);
	float l2 = step(0.48, max(g2.x, g2.y));
	ALBEDO = mix(vec3(0.36, 0.37, 0.35), vec3(0.27, 0.28, 0.27), l) * (1.0 - 0.35 * l2);
	ROUGHNESS = 0.95;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("bosses", _args.get("sol", "plat") == "bosses")
	var plan := PlaneMesh.new()
	plan.size = Vector2(120, 120)
	plan.subdivide_width = 400
	plan.subdivide_depth = 400
	plan.material = mat
	var sol := MeshInstance3D.new()
	sol.mesh = plan
	add_child(sol)
