extends SceneTree
## Fabrique les icônes de l'inventaire : une image par type d'objet, rendue depuis la forme 3D
## que le jeu montre (modèle de modeles/ ou dessin de decor_objets.gd), écrite dans
## interface/icones/<type>.png. L'inventaire (scripts/inventory_ui.gd) les lit s'il les trouve.
##
##   godot --path . --script res://modeles/sources/icones.gd            (il faut une fenêtre : pas de --headless)
##   … -- hache batte                                                    seulement ces types
##
## L'objet est vu debout, un peu de trois quarts, sur fond transparent ; l'image est rognée au
## plus près puis ramenée à 160 points pour son grand côté.

const Items := preload("res://scripts/items.gd")
const COTE := 448
const GRAND := 160

var _types: Array = []
var _k := -1
var _attente := 0
var _vue: SubViewport
var _cam: Camera3D
var _objet: Node3D


func _initialize() -> void:
	_types = Array(OS.get_cmdline_user_args())
	if _types.is_empty():
		_types = Items.TYPES.keys()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://interface/icones"))


func _monter() -> void:
	_vue = SubViewport.new()
	_vue.size = Vector2i(COTE, COTE)
	_vue.transparent_bg = true
	_vue.own_world_3d = true
	_vue.msaa_3d = Viewport.MSAA_4X
	_vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vue)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.92, 1.0)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_vue.add_child(env)
	var cle := DirectionalLight3D.new()
	cle.rotation_degrees = Vector3(-38, 32, 0)
	cle.light_energy = 1.25
	_vue.add_child(cle)
	var contre := DirectionalLight3D.new()
	contre.rotation_degrees = Vector3(-10, -140, 0)
	contre.light_energy = 0.45
	contre.light_color = Color(0.8, 0.88, 1.0)
	_vue.add_child(contre)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_vue.add_child(_cam)


func _boite(n: Node, xf: Transform3D, boite: Array) -> void:
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var b := xf * (n as MeshInstance3D).mesh.get_aabb()
		boite[0] = b if boite[0] == null else (boite[0] as AABB).merge(b)
	for e in n.get_children():
		_boite(e, xf, boite)


func _suivant() -> bool:
	_k += 1
	if _k >= _types.size():
		return false
	var type: String = _types[_k]
	if _objet != null:
		_objet.free()
		_objet = null
	if not Items.TYPES.has(type):
		print("inconnu : ", type)
		return true
	_objet = Items.make_mesh(type, false)
	_vue.add_child(_objet)
	var boite := [null]
	_boite(_objet, Transform3D.IDENTITY, boite)
	if boite[0] == null:
		return true
	var b: AABB = boite[0]
	var centre := b.get_center()
	var rayon := b.size.length() * 0.5
	# Un objet plat (livre, planche couchée, vêtement plié) se regarde de plus haut.
	var plat := b.size.y < maxf(b.size.x, b.size.z) * 0.45
	var dir := Vector3(0.42, 1.25 if plat else 0.38, 1.0).normalized()
	_cam.position = centre + dir * (rayon * 3.0 + 1.0)
	_cam.look_at(centre, Vector3.UP)
	_cam.size = rayon * 2.15
	_cam.near = 0.05
	_cam.far = rayon * 6.0 + 4.0
	return true


func _process(_d: float) -> bool:
	if _vue == null:
		_monter()
		_suivant()
		_attente = 4
		return false
	_attente -= 1
	if _attente > 0:
		return false
	if _k < _types.size() and _objet != null:
		var img := _vue.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var utile := img.get_used_rect()
		if utile.size.x > 2 and utile.size.y > 2:
			img = img.get_region(utile.grow(4).intersection(Rect2i(0, 0, COTE, COTE)))
			var f := float(GRAND) / maxf(img.get_width(), img.get_height())
			img.resize(maxi(1, int(img.get_width() * f)), maxi(1, int(img.get_height() * f)), Image.INTERPOLATE_LANCZOS)
			img.save_png("res://interface/icones/%s.png" % _types[_k])
		else:
			print("vide : ", _types[_k])
	if not _suivant():
		print("%d icônes" % _types.size())
		return true
	_attente = 3
	return false
