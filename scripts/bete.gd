extends Node3D
## L'habillage d'une bête sauvage (chevreuil, lapin, rat, corbeau) : un maillage souple sur sept
## os (modeles/anim_<espèce>.glb), qui suit la fiche de la bête. Ses règles sont dans
## sim/faune.gd et c'est la population qui la déplace, chez l'hôte : ce nœud ne décide rien,
## n'a pas de corps physique et ne bloque personne. Il est le même chez tous les joueurs.
##
## Le chevreuil broute la tête au sol et la relève pour guetter ; le lapin avance par bonds ; le
## rat trottine ; le corbeau marche, picore et s'envole (un second modèle, ailes ouvertes).

const PersoMaillage := preload("res://scripts/vitrine/perso_maillage.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Faune := preload("res://scripts/sim/faune.gd")

const NOMS_OS := PersoMaillage.OS_ANIMAL
const OS_CORPS := 0
const OS_TETE := 1
const OS_QUEUE := 6

## Longueur de la bête (pour la cadence des pas), teinte du pelage (variée d'une bête à l'autre),
## tête baissée pour brouter ou picorer (radians, négatif vers le sol).
const ALLURE := {
	"chevreuil": {"longueur": 1.15, "pas": 0.45, "broute": -0.95, "teintes": [Color(0.5, 0.33, 0.19), Color(0.45, 0.3, 0.18), Color(0.55, 0.38, 0.22)]},
	"lapin": {"longueur": 0.34, "pas": 0.6, "broute": -0.35, "teintes": [Color(0.46, 0.38, 0.29), Color(0.4, 0.34, 0.27), Color(0.52, 0.44, 0.33)]},
	"rat": {"longueur": 0.2, "pas": 0.6, "broute": -0.25, "teintes": [Color(0.33, 0.3, 0.27), Color(0.27, 0.25, 0.23), Color(0.4, 0.36, 0.31)]},
	"corbeau": {"longueur": 0.36, "pas": 0.45, "broute": -0.7, "teintes": [Color(0.07, 0.07, 0.08), Color(0.09, 0.09, 0.1)]},
}

var actor_id := 0
var kind := "lapin"
var mode := "idle"
var coup: Dictionary = {}     # même champ qu'un personnage (le monde peut l'écrire) ; inutilisé

var _data: Dictionary = {}
var _corps: Node3D            # porte le squelette posé : l'altitude et les bonds
var _os: Skeleton3D
var _os_vol: Skeleton3D       # le corbeau en vol : ailes ouvertes
var _trot := 0.0
var _prev := Vector3.ZERO
var _vitesse := 0.0
var _alt := 0.0               # hauteur de vol (corbeau)
var _guette := 0.0            # tête haute : elle vient d'entendre quelque chose
var _broute := 0.0            # tête basse, à brouter ou picorer
var _broute_dans := 0.0
var _cri_dans := 0.0
var _t := 0.0

static var _maillages: Dictionary = {}   # "espèce:teinte" -> {"mesh", "pivots"} ; partagé par toutes les bêtes pareilles


func _ready() -> void:
	_data = Net.actors[actor_id]
	kind = _data["kind"]
	mode = _data["mode"]
	var p: Vector3 = _data["pos"]
	position = Vector3(p.x, Forest.ground_y(p.x, p.z), p.z)
	rotation.y = float(_data["yaw"])
	_prev = position
	_corps = Node3D.new()
	add_child(_corps)
	var teinte := actor_id % (ALLURE[kind]["teintes"] as Array).size()
	_os = _squelette(kind, teinte)
	if kind == "corbeau":
		_os_vol = _squelette("corbeau_vol", teinte)
		if _os_vol != null:
			_os_vol.visible = false
	_t = float(actor_id % 97)
	_broute_dans = randf_range(1.0, 6.0)
	_cri_dans = randf_range(8.0, 40.0)


## Le squelette et son maillage, ou une simple forme si le modèle manque.
func _squelette(nom: String, teinte: int) -> Skeleton3D:
	var cle := "%s:%d" % [nom, teinte]
	if not _maillages.has(cle):
		var c: Color = ALLURE[kind]["teintes"][teinte]
		_maillages[cle] = PersoMaillage.maillage_anime(nom, NOMS_OS, {"poil": c / 0.5, "poil_long": c.lerp(Color(0.9, 0.88, 0.84), 0.7) / 0.62})
	var anime: Dictionary = _maillages[cle]
	if anime.is_empty():
		var mi := MeshInstance3D.new()
		var boite := BoxMesh.new()
		var l: float = ALLURE[kind]["longueur"]
		boite.size = Vector3(l * 0.3, l * 0.3, l)
		mi.mesh = boite
		mi.position.y = l * 0.2
		_corps.add_child(mi)
		return null
	var sq := Skeleton3D.new()
	var pv: Array[Vector3] = anime["pivots"]
	for k in NOMS_OS.size():
		sq.add_bone(NOMS_OS[k])
		sq.set_bone_rest(k, Transform3D(Basis.IDENTITY, pv[k]))
		sq.set_bone_pose_position(k, pv[k])
	_corps.add_child(sq)
	var mi := MeshInstance3D.new()
	mi.mesh = anime["mesh"]
	var l: float = ALLURE[kind]["longueur"]
	(mi.mesh as ArrayMesh).custom_aabb = AABB(Vector3(-l, -0.2, -l), Vector3(l * 2.0, l * 1.6 + 0.4, l * 2.0))   # les os bougent
	sq.add_child(mi)
	mi.skin = sq.create_skin_from_rest_transforms()
	mi.skeleton = NodePath("..")
	return sq


func is_dead() -> bool:
	return mode == "dead"


func is_lying() -> bool:
	return false


func _process(delta: float) -> void:
	if not Net.actors.has(actor_id):
		return
	_data = Net.actors[actor_id]
	mode = _data["mode"]
	_t += delta
	var cible: Vector3 = _data["pos"]
	var sol := Forest.ground_y(cible.x, cible.z)
	var plat := Vector3(position.x, 0.0, position.z)
	var vers := Vector3(cible.x, 0.0, cible.z)
	if plat.distance_to(vers) > 6.0:
		plat = vers
	else:
		plat = plat.lerp(vers, minf(1.0, 10.0 * delta))
	position = Vector3(plat.x, sol, plat.z)
	rotation.y = lerp_angle(rotation.y, float(_data["yaw"]), minf(1.0, 8.0 * delta))
	var v := Vector2(position.x - _prev.x, position.z - _prev.z).length() / maxf(delta, 0.001)
	_prev = position
	_vitesse = lerpf(_vitesse, v, minf(1.0, 8.0 * delta))
	_anime(delta)
	_cris(delta)


func _anime(delta: float) -> void:
	var allure: Dictionary = ALLURE[kind]
	var l: float = allure["longueur"]
	var vol := kind == "corbeau" and mode == "fly"
	# Le corbeau monte quand il s'envole, redescend pour se poser.
	if kind == "corbeau":
		var haut := Faune.PERCHE if vol else 0.0
		_alt = move_toward(_alt, haut, delta * (3.5 if vol else 2.2))
		_corps.position.y = _alt
		var en_vol := _alt > 0.12
		if _os_vol != null:
			_os_vol.visible = en_vol
		if _os != null:
			_os.visible = not en_vol or _os_vol == null
		if en_vol and _os_vol != null:
			var bat := sin(_t * 13.0) * 0.75
			_os_vol.set_bone_pose_rotation(2, Quaternion(Vector3.BACK, -bat))   # aile gauche
			_os_vol.set_bone_pose_rotation(4, Quaternion(Vector3.BACK, bat))    # aile droite
			_os_vol.set_bone_pose_rotation(3, Quaternion(Vector3.RIGHT, -1.1))  # pattes repliées
			_os_vol.set_bone_pose_rotation(5, Quaternion(Vector3.RIGHT, -1.1))
			return
	if _os == null:
		return
	# Les pas : la cadence suit la vitesse et la taille de la bête.
	var avance := clampf(_vitesse / maxf(0.3, l * 2.0), 0.0, 1.0)
	_trot += _vitesse * delta * (7.0 / l) * 0.9
	var amp: float = allure["pas"] * avance
	match kind:
		"lapin":
			# Par bonds : les deux pattes avant ensemble, puis les deux arrière ; le corps saute.
			var s := sin(_trot)
			_os.set_bone_pose_rotation(2, Quaternion(Vector3.RIGHT, s * amp))
			_os.set_bone_pose_rotation(4, Quaternion(Vector3.RIGHT, s * amp))
			_os.set_bone_pose_rotation(3, Quaternion(Vector3.RIGHT, -s * amp * 1.3))
			_os.set_bone_pose_rotation(5, Quaternion(Vector3.RIGHT, -s * amp * 1.3))
			_corps.position.y = absf(sin(_trot)) * 0.06 * avance
		"corbeau":
			# Il marche en sautillant, ailes au corps.
			_os.set_bone_pose_rotation(3, Quaternion(Vector3.RIGHT, sin(_trot) * amp))
			_os.set_bone_pose_rotation(5, Quaternion(Vector3.RIGHT, -sin(_trot) * amp))
			_os.set_bone_pose_rotation(2, Quaternion.IDENTITY)
			_os.set_bone_pose_rotation(4, Quaternion.IDENTITY)
		_:
			# Pattes en diagonale (avant gauche avec arrière droite).
			for i in 4:
				var signe := 1.0 if i % 3 == 0 else -1.0
				_os.set_bone_pose_rotation(2 + i, Quaternion(Vector3.RIGHT, sin(_trot) * amp * signe))
	# La tête : basse pour brouter quand elle ne bouge pas, haute quand elle guette ou fuit.
	_guette = maxf(0.0, _guette - delta)
	_broute_dans -= delta
	if _broute_dans <= 0.0:
		_broute_dans = randf_range(1.5, 7.0) if kind != "corbeau" else randf_range(0.4, 1.6)
		_broute = 0.0 if _broute > 0.5 else 1.0
	var tete := 0.0
	if mode == "idle" and _vitesse < 0.1 and _guette <= 0.0:
		var bas: float = allure["broute"]
		if kind == "corbeau":
			tete = bas * _broute * absf(sin(_t * 9.0))    # il picore
		else:
			tete = bas * _broute
	elif mode == "flee" or _guette > 0.0:
		tete = 0.15
	var q := _os.get_bone_pose_rotation(OS_TETE)
	_os.set_bone_pose_rotation(OS_TETE, q.slerp(Quaternion(Vector3.RIGHT, tete), minf(1.0, 4.0 * delta)))
	# La queue : le chevreuil la relève en fuyant (le miroir blanc), le rat la laisse traîner.
	var queue := 0.0
	match kind:
		"chevreuil":
			queue = 0.6 if mode == "flee" else sin(_t * 1.3) * 0.08
		"rat":
			queue = sin(_t * 2.0 + float(actor_id)) * 0.25
		"lapin":
			queue = 0.3 if mode == "flee" else 0.0
	_os.set_bone_pose_rotation(OS_QUEUE, Quaternion(Vector3.RIGHT, queue) if kind != "rat" else Quaternion(Vector3.UP, queue))


## Le corbeau croasse de temps en temps ; le rat couine dans les coins. Purement local.
func _cris(delta: float) -> void:
	if kind != "corbeau" and kind != "rat":
		return
	_cri_dans -= delta
	if _cri_dans > 0.0:
		return
	_cri_dans = randf_range(15.0, 60.0) if kind == "corbeau" else randf_range(25.0, 90.0)
	if mode != "dead" and Net.world != null:
		Net.world.sound("croasse" if kind == "corbeau" else "couine_rat", global_position + Vector3(0, _alt, 0))


## Ce que l'hôte annonce : elle détale, s'envole, est touchée, meurt.
func play_event(what: String) -> void:
	if Net.world == null:
		return
	match what:
		"fuit":
			_guette = 1.0
			match kind:
				"chevreuil":
					Net.world.sound("chevreuil", global_position)
				"rat":
					Net.world.sound("couine_rat", global_position)
				"lapin":
					Net.world.sound("pas_feuilles", global_position)
		"envol":
			Net.world.sound("envol", global_position)
			Net.world.sound("croasse", global_position + Vector3(0, 1.0, 0))
		"blesse":
			_guette = 1.0
			Net.world.sound("chevreuil" if kind == "chevreuil" else "couine_rat", global_position)
		"meurt":
			mode = "dead"
			Net.world.sound("coup", global_position)
