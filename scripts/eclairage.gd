extends Node3D
## Ce qu'on voit des lumières de la vallée tant qu'il y a du courant : les lanternes des
## lampadaires et les fenêtres éclairées des logements. Les règles sont dans sim/lights.gd.
## Économe : chaque lanterne et chaque fenêtre n'est qu'une surface lumineuse (deux maillages
## répétés pour toute la vallée) ; seules les quelques-unes proches de la caméra reçoivent une
## vraie lumière, prise dans une petite réserve qu'on déplace.

const Lights := preload("res://scripts/sim/lights.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Layout := preload("res://scripts/layout.gd")

const LUMIERES_RUE := 6        # vraies lumières pour les lampadaires les plus proches
const LUMIERES_MAISON := 3     # … et pour les pièces éclairées les plus proches
const PORTEE_RUE := 60.0
const PORTEE_MAISON := 35.0
const CHAUD := Color(1.0, 0.72, 0.42)
const SODIUM := Color(1.0, 0.63, 0.3)

var _lanternes: MultiMeshInstance3D
var _halos: MultiMeshInstance3D
var _vitres: MultiMeshInstance3D
var _rue: Array[OmniLight3D] = []
var _maison: Array[OmniLight3D] = []
var _pieces: PackedVector3Array = PackedVector3Array()   # l'intérieur de chaque fenêtre éclairée
var _etat := ""
var _quand := 0.0


func _ready() -> void:
	var lampes := Lights.street_lamps()
	# La lanterne : une plaque lumineuse sous la crosse, et un halo qu'on voit de loin.
	var plaque := BoxMesh.new()
	plaque.size = Vector3(0.24, 0.05, 0.52)
	plaque.material = _lumineux(SODIUM, 6.0, false)
	_lanternes = _repete(plaque, lampes.size())
	var rond := QuadMesh.new()
	rond.size = Vector2(1.1, 1.1)
	rond.material = _lumineux(SODIUM, 1.6, true)
	_halos = _repete(rond, lampes.size())
	for i in lampes.size():
		_lanternes.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, lampes[i] + Vector3(0, -0.02, 0)))
		_halos.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, lampes[i] + Vector3(0, -0.06, 0)))
	var carreau := QuadMesh.new()
	carreau.size = Vector2(1.0, 1.0)
	carreau.material = _lumineux(CHAUD, 2.2, false)
	_vitres = _repete(carreau, 0)
	for i in LUMIERES_RUE:
		_rue.append(_lumiere(SODIUM, 5.0, 17.0))
	for i in LUMIERES_MAISON:
		_maison.append(_lumiere(CHAUD, 1.8, 7.0))
	regler(12.0, false, {}, {})


## À appeler quand l'heure, le courant, une fenêtre ou une ruine change.
## "lueurs" : maisons où un survivant a de la lumière (bougie, lampe), courant ou pas.
func regler(heure: float, courant: bool, etats: Dictionary, ruines: Dictionary, lueurs: Array = []) -> void:
	var rue := Lights.street_on(heure, courant)
	var cle := "%s|%d|%d|%d|%d" % [rue, int(heure * 2.0), hash(etats), ruines.size(), hash(lueurs)]
	if cle == _etat:
		return
	_etat = cle
	_lanternes.visible = rue
	_halos.visible = rue
	var allumees := Lights.lit_windows(heure, courant, etats, ruines)
	for id in Lights.glow_windows(lueurs, heure, etats):
		if not allumees.has(id):
			allumees.append(id)
	_vitres.visible = not allumees.is_empty()
	_vitres.multimesh.instance_count = allumees.size()
	_pieces = PackedVector3Array()
	for i in allumees.size():
		var w := Windows.get_window(int(allumees[i]))
		var n: Vector3 = w["n"]
		var p: Vector3 = w["pos"]
		# Un voile clair juste derrière la vitre, tourné vers le dehors.
		var base := Basis(Vector3.UP.cross(n) * (float(w["l"]) - 0.08), Vector3.UP * (float(w["h"]) - 0.08), n)
		_vitres.multimesh.set_instance_transform(i, Transform3D(base, Vector3(p.x, float(w["y0"]) + float(w["h"]) / 2.0, p.z) - n * 0.03))
		_pieces.append(Vector3(p.x, 2.1, p.z) - n * 1.6)
	_quand = 0.0


func _process(delta: float) -> void:
	_quand -= delta
	if _quand > 0.0:
		return
	_quand = 0.5
	var cam := get_viewport().get_camera_3d()
	var ici := cam.global_position if cam != null else Vector3.ZERO
	_poser(_rue, Lights.nearest(Lights.street_lamps(), ici, LUMIERES_RUE, PORTEE_RUE) if _lanternes.visible else [])
	_poser(_maison, Lights.nearest(_pieces, ici, LUMIERES_MAISON, PORTEE_MAISON) if _vitres.visible else [])


## Nombre de vraies lumières allumées en ce moment (pour les tests et pour surveiller le coût).
func lumieres_actives() -> int:
	var n := 0
	for l: OmniLight3D in _rue + _maison:
		if l.visible:
			n += 1
	return n


func fenetres_allumees() -> int:
	return _vitres.multimesh.instance_count if _vitres.visible else 0


func lampadaires_allumes() -> bool:
	return _lanternes.visible


func _poser(reserve: Array[OmniLight3D], ou: Array) -> void:
	for i in reserve.size():
		reserve[i].visible = i < ou.size()
		if i < ou.size():
			reserve[i].position = (ou[i] as Vector3) + Vector3(0, -0.25, 0)


func _lumiere(couleur: Color, energie: float, portee: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = couleur
	l.light_energy = energie
	l.omni_range = portee
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.8
	l.visible = false
	add_child(l)
	return l


func _repete(mesh: Mesh, combien: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = combien
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Les lumières de toute la vallée tiennent dans un seul objet : on ne le masque jamais d'un bloc.
	mmi.custom_aabb = AABB(Vector3(-Layout.WORLD_X - 50.0, -5.0, -400.0), Vector3(Layout.WORLD_X * 2.0 + 100.0, 60.0, 800.0))
	add_child(mmi)
	return mmi


func _lumineux(couleur: Color, energie: float, halo: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(couleur.r * energie, couleur.g * energie, couleur.b * energie, 1.0)
	if halo:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = _disque()
		m.disable_fog = true
	return m


## Un disque qui s'efface vers le bord, pour le halo des lanternes.
func _disque() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t
