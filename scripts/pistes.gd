extends Node3D
## Les pistes du gibier, telles que le joueur les voit : empreintes et gouttes de sang posées au
## sol (voir faune.gd). On ne dessine que celles qui l'entourent, et on sait dire ce qu'est celle
## qu'il regarde.

const Faune := preload("res://scripts/faune.gd")

const PORTEE := 55.0   # on ne dessine que les traces à moins de ça

var _calques: Dictionary = {}   # "sabot", "lapin", "sang" -> MultiMeshInstance3D
var _proches: Array = []        # [x, z, yaw, âge, sang, espèce] des traces dessinées
var _sale := true
var _attente := 0.0
var _centre := Vector3(1e9, 0, 0)


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for nom: String in ["sabot", "lapin", "sang"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _forme(nom)
		mm.mesh.surface_set_material(0, mat)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_calques[nom] = mmi
	Net.piste_changed.connect(func() -> void: _sale = true)


func _process(delta: float) -> void:
	_attente -= delta
	if _attente > 0.0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ici := cam.global_position
	if not _sale and Vector2(ici.x - _centre.x, ici.z - _centre.z).length() < 8.0:
		return
	_attente = 0.4
	_sale = false
	_centre = ici
	_dessiner()


func _dessiner() -> void:
	_proches.clear()
	var par_calque := {"sabot": [], "lapin": [], "sang": []}
	for id: int in Net.animals:
		var a: Dictionary = Net.animals[id]
		for t: Array in a.get("piste", []):
			if absf(float(t[0]) - _centre.x) > PORTEE or absf(float(t[1]) - _centre.z) > PORTEE:
				continue
			var trace := [t[0], t[1], t[2], t[3], t[4], a["espece"]]
			_proches.append(trace)
			(par_calque["sang" if int(t[4]) == 1 else ("lapin" if a["espece"] == "lapin" else "sabot")] as Array).append(trace)
	for nom: String in par_calque:
		var liste: Array = par_calque[nom]
		var mm: MultiMesh = (_calques[nom] as MultiMeshInstance3D).multimesh
		mm.instance_count = liste.size()
		for i in liste.size():
			var t: Array = liste[i]
			var vieux := clampf((Net.age - float(t[3])) / Faune.PISTE_VIE, 0.0, 1.0)
			var taille := 1.7   # plus grandes que nature : il faut pouvoir les suivre debout
			var couleur := Color(0.05, 0.035, 0.025, lerpf(0.92, 0.35, vieux))
			if nom == "sang":
				# Le sang frais est rouge vif ; il brunit en séchant.
				couleur = Color(0.55, 0.02, 0.02, 0.95).lerp(Color(0.2, 0.05, 0.04, 0.6), clampf(vieux * 4.0, 0.0, 1.0))
				taille = 0.9 + 0.8 * fposmod(float(t[0]) * 7.3 + float(t[1]) * 3.1, 1.0)
			elif t[5] == "sanglier":
				taille = 2.2
			var base := Basis(Vector3.UP, float(t[2])).scaled(Vector3(taille, 1.0, taille))
			mm.set_instance_transform(i, Transform3D(base, Vector3(float(t[0]), 0.02, float(t[1]))))
			mm.set_instance_color(i, couleur)


## La trace la plus proche de ce point du sol, à moins de "rayon" : {espece, age (s), yaw, sang}, ou {}.
func lire(point: Vector3, rayon := 0.75) -> Dictionary:
	var out := {}
	for t: Array in _proches:
		var d := Vector2(float(t[0]) - point.x, float(t[1]) - point.z).length()
		if d < rayon:
			rayon = d
			out = {"espece": t[5], "age": maxf(0.0, Net.age - float(t[3])), "yaw": float(t[2]), "sang": int(t[4]) == 1}
	return out


## Ce qu'on lit en regardant une trace.
static func texte(trace: Dictionary) -> String:
	if trace["sang"]:
		return "Du sang, %s." % Faune.fraicheur(trace["age"]).replace("toute fraîche", "tout frais").replace("fraîche", "frais").replace("ancienne", "séché")
	var va := Vector2(-sin(trace["yaw"]), -cos(trace["yaw"]))
	return "Empreinte de %s, %s. Elle va vers %s." % [Faune.ESPECES[trace["espece"]]["nom"], Faune.fraicheur(trace["age"]), Faune.cap(va)]


# --- Les formes, à plat sur le sol, la pointe vers -z (le sens de la marche) ---

static func _forme(nom: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_color(Color.WHITE)
	match nom:
		"sabot":
			# Deux pas décalés ; chacun, les deux pinces du sabot, en pointe vers l'avant.
			for pas: Vector2 in [Vector2(-0.09, -0.12), Vector2(0.09, 0.14)]:
				for cote: float in [-1.0, 1.0]:
					_goutte(st, Vector2(pas.x + cote * 0.022, pas.y), 0.018, 0.085)
		"lapin":
			# Les deux grandes pattes arrière devant, côte à côte ; les deux petites derrière, en file.
			for cote: float in [-1.0, 1.0]:
				_goutte(st, Vector2(cote * 0.045, -0.06), 0.02, 0.09)
			_disque(st, Vector2(0.0, 0.07), 0.018, 6)
			_disque(st, Vector2(0.012, 0.13), 0.018, 6)
		_:
			_disque(st, Vector2.ZERO, 0.07, 9)
			_disque(st, Vector2(0.1, 0.03), 0.025, 6)
			_disque(st, Vector2(-0.06, 0.09), 0.02, 6)
			_disque(st, Vector2(-0.03, -0.11), 0.03, 6)
	return st.commit()


static func _disque(st: SurfaceTool, c: Vector2, r: float, cotes: int) -> void:
	for i in cotes:
		var a0 := TAU * float(i) / cotes
		var a1 := TAU * float(i + 1) / cotes
		st.add_vertex(Vector3(c.x, 0, c.y))
		st.add_vertex(Vector3(c.x + cos(a0) * r, 0, c.y + sin(a0) * r))
		st.add_vertex(Vector3(c.x + cos(a1) * r, 0, c.y + sin(a1) * r))


## Une forme en amande : large à l'arrière, pointue vers -z.
static func _goutte(st: SurfaceTool, c: Vector2, demi_large: float, long: float) -> void:
	var contour := [Vector2(0, -long * 0.5), Vector2(demi_large, -long * 0.1), Vector2(demi_large, long * 0.35),
		Vector2(0, long * 0.5), Vector2(-demi_large, long * 0.35), Vector2(-demi_large, -long * 0.1)]
	for i in contour.size():
		var p: Vector2 = contour[i]
		var q: Vector2 = contour[(i + 1) % contour.size()]
		st.add_vertex(Vector3(c.x, 0, c.y))
		st.add_vertex(Vector3(c.x + p.x, 0, c.y + p.y))
		st.add_vertex(Vector3(c.x + q.x, 0, c.y + q.y))
