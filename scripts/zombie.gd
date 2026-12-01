extends CharacterBody3D
## Un zombie. Chez l'hôte, il perçoit, se déplace et attaque.
## Chez les autres joueurs, il se contente de suivre ce que l'hôte envoie.

const WALK_SPEED := 0.9       # quand il erre
const CHASE_SPEED := 4.2      # plus rapide qu'un joueur qui marche, moins qu'un joueur qui court
const SIGHT_RANGE := 20.0
const SIGHT_DOT := 0.26       # champ de vision d'environ 150 degrés
const CLOSE_RANGE := 2.5      # à cette distance, il vous remarque même de dos
const NOISE_RUN := 12.0       # distance à laquelle il entend courir
const NOISE_WALK := 3.5       # distance à laquelle il entend marcher
const MEMORY := 6.0           # secondes pendant lesquelles il continue de chercher
const ATTACK_START := 1.5     # distance à laquelle il lance son coup
const ATTACK_REACH := 2.0     # distance à laquelle le coup touche encore
const ATTACK_WINDUP := 0.45   # temps d'armement : c'est le moment de reculer
const ATTACK_COOLDOWN := 1.1
const ATTACK_DAMAGE := 20
const EYE := Vector3(0, 1.5, 0)
const CHEST := Vector3(0, 1.2, 0)

var zombie_id := 0
var mode := "idle"  # idle, walk, chase, attack, stagger, dead

var _host := false
var _data: Dictionary = {}  # hôte : fiche du zombie dans la sauvegarde {pos, yaw, hp, mode}
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# Trajet en cours (hôte)
var _path := PackedVector3Array()
var _path_index := 0
var _path_goal := Vector3.ZERO
var _repath := 0.0

# Comportement (hôte)
var _target := -1            # joueur poursuivi
var _goal := Vector3.ZERO    # endroit où il se rend
var _memory := 0.0
var _think := 0.0
var _windup := 0.0
var _cooldown := 0.0
var _stagger := 0.0
var _knock := Vector3.ZERO
var _wait := 2.0
var _walk_time := 0.0

# Animation (tout le monde)
var _model: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _step := 0.0
var _attack_anim := -1.0  # temps écoulé depuis le début du coup, -1 si aucun
var _flinch := 0.0


func _ready() -> void:
	_host = Net.server != null
	_data = Net.zombies[zombie_id]
	mode = _data["mode"]
	_build_body()
	collision_layer = 8  # couche "zombies" : bloque les joueurs
	collision_mask = 1   # bloqué par le décor uniquement
	if mode == "dead":
		collision_layer = 0
		_model.rotation.x = PI / 2.0
		_model.position.y = 0.15
	if not _host:
		set_physics_process(false)


func is_dead() -> bool:
	return mode == "dead"


# --- Hôte : comportement ---

func _physics_process(delta: float) -> void:
	if mode == "dead":
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	_repath -= delta
	var move := Vector3.ZERO
	if _stagger > 0.0:
		# Sonné par un coup : il recule et ne fait rien d'autre.
		_stagger -= delta
		move = _knock
		_knock = _knock.move_toward(Vector3.ZERO, 8.0 * delta)
		if _stagger <= 0.0:
			mode = "chase"
	elif _windup > 0.0:
		# Il arme son coup, immobile.
		_windup -= delta
		if _target_alive():
			var target_pos: Vector3 = Net.states[_target]["pos"]
			_face(target_pos - global_position, delta)
		if _windup <= 0.0:
			_strike()
	else:
		_think -= delta
		if _think <= 0.0:
			_think = 0.15
			_perceive()
		_memory = maxf(0.0, _memory - delta)
		move = _chase(delta) if _memory > 0.0 else _wander(delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta
	velocity.x = move.x
	velocity.z = move.z
	move_and_slide()

	_data["pos"] = global_position
	_data["yaw"] = rotation.y
	_data["mode"] = mode
	Net.send_zombie_state(zombie_id, global_position, rotation.y, mode)


## Cherche le joueur le plus proche qu'il voit ou entend.
func _perceive() -> void:
	if _target != -1 and not _target_alive():
		_target = -1
		_memory = 0.0
	var best := -1
	var best_dist := INF
	var forward := -global_transform.basis.z
	for id in Net.players:
		if Net.players[id]["dead"] or not Net.states.has(id):
			continue
		var state: Dictionary = Net.states[id]
		var player_pos: Vector3 = state["pos"]
		var to := _flat(player_pos - global_position)
		var dist := to.length()
		var speed: float = state["speed"]
		var heard := (speed > 4.5 and dist <= NOISE_RUN) or (speed > 1.0 and dist <= NOISE_WALK)
		var seen := false
		if dist <= SIGHT_RANGE and (dist <= CLOSE_RANGE or forward.dot(to / dist) >= SIGHT_DOT):
			seen = Net.world.line_clear(global_position + EYE, player_pos + EYE)
		if (seen or heard) and dist < best_dist:
			best = id
			best_dist = dist
	if best != -1:
		_target = best
		_goal = Net.states[best]["pos"]
		_memory = MEMORY


## Un bruit (un coup, par exemple) l'attire même s'il ne voit personne.
func hear(pos: Vector3, radius: float) -> void:
	if mode == "dead" or _flat(pos - global_position).length() > radius:
		return
	if _memory <= 0.0 or not _target_alive():
		_goal = pos
	_memory = MEMORY


func _chase(delta: float) -> Vector3:
	mode = "chase"
	if _target_alive():
		var target_pos: Vector3 = Net.states[_target]["pos"]
		var to := _flat(target_pos - global_position)
		if to.length() <= ATTACK_START and _can_hit(target_pos):
			_face(to, delta)
			if _cooldown <= 0.0:
				_windup = ATTACK_WINDUP
				mode = "attack"
				Net.send_zombie_event(zombie_id, "attack")
			return Vector3.ZERO
	var dir := _steer(_goal)
	if dir == Vector3.ZERO:
		# Arrivé là où il a vu ou entendu quelque chose : il abandonne vite s'il n'y a plus rien.
		_memory = minf(_memory, 1.5)
		return Vector3.ZERO
	_face(dir, delta)
	return dir * CHASE_SPEED


func _wander(delta: float) -> Vector3:
	_target = -1
	if mode == "walk":
		_walk_time += delta
		var dir := _steer(_goal)
		if dir != Vector3.ZERO and _walk_time < 15.0:
			_face(dir, delta)
			return dir * WALK_SPEED
		_wait = randf_range(3.0, 7.0)
	mode = "idle"
	_wait -= delta
	if _wait <= 0.0:
		var angle := randf() * TAU
		_goal = global_position + Vector3(cos(angle), 0, sin(angle)) * randf_range(3.0, 8.0)
		_walk_time = 0.0
		mode = "walk"
	return Vector3.ZERO


## Fin de l'armement : le coup part, et touche si la cible n'a pas reculé à temps.
func _strike() -> void:
	_cooldown = ATTACK_COOLDOWN
	mode = "chase"
	if not _target_alive():
		return
	var target_pos: Vector3 = Net.states[_target]["pos"]
	if _flat(target_pos - global_position).length() <= ATTACK_REACH and _can_hit(target_pos):
		Net.server.damage_player(_target, ATTACK_DAMAGE)


## Il reçoit un coup (appelé par l'hôte).
func hurt(damage: int, from: Vector3, stagger: float, by_peer: int) -> void:
	if mode == "dead":
		return
	_data["hp"] = int(_data["hp"]) - damage
	_target = by_peer
	_goal = from
	_memory = MEMORY
	if int(_data["hp"]) <= 0:
		mode = "dead"
		_data["mode"] = "dead"
		_data["pos"] = global_position
		Net.send_zombie_state(zombie_id, global_position, rotation.y, mode)
		Net.send_zombie_event(zombie_id, "die")
		Net.server.zombie_killed(by_peer)
		return
	Net.send_zombie_event(zombie_id, "hit")
	if stagger > 0.0:
		_stagger = stagger
		_windup = 0.0
		mode = "stagger"
		_knock = _flat(global_position - from).normalized() * 2.0


func _target_alive() -> bool:
	return _target != -1 and Net.players.has(_target) and not Net.players[_target]["dead"] and Net.states.has(_target)


func _can_hit(target_pos: Vector3) -> bool:
	return absf(target_pos.y - global_position.y) < 2.0 and Net.world.line_clear(global_position + EYE, target_pos + CHEST)


## Direction à suivre pour rejoindre un point en contournant les murs, ou zéro s'il est arrivé.
## Le trajet est une suite de points de passage. On ne compare que les distances au sol :
## ces points flottent un peu au-dessus du terrain, et en tenir compte empêchait le zombie
## de considérer le premier comme atteint, donc d'avancer.
func _steer(goal: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return Vector3.ZERO  # la carte des déplacements n'est pas encore prête
	if _path.is_empty() or (_repath <= 0.0 and _flat(goal - _path_goal).length() > 0.3):
		_path = NavigationServer3D.map_get_path(map, global_position, goal, true)
		_path_index = 0
		_path_goal = goal
		_repath = 0.2
	while _path_index < _path.size() and _flat(_path[_path_index] - global_position).length() < 0.35:
		_path_index += 1
	if _path_index >= _path.size():
		_path = PackedVector3Array()
		return Vector3.ZERO
	return _flat(_path[_path_index] - global_position).normalized()


func _face(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 10.0 * delta))


func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v


# --- Tout le monde : affichage ---

func _process(delta: float) -> void:
	if not _host and Net.zombies.has(zombie_id):
		var state: Dictionary = Net.zombies[zombie_id]
		mode = state["mode"]
		var target: Vector3 = state["pos"]
		if global_position.distance_to(target) > 5.0:
			global_position = target
		else:
			global_position = global_position.lerp(target, minf(1.0, 15.0 * delta))
		rotation.y = lerp_angle(rotation.y, state["yaw"], minf(1.0, 15.0 * delta))
	_animate(delta)


## Réaction visuelle à un événement annoncé par l'hôte.
func play_event(kind: String) -> void:
	match kind:
		"attack":
			_attack_anim = 0.0
		"hit":
			_flinch = 0.45
			_attack_anim = -1.0
		"die":
			mode = "dead"
			collision_layer = 0  # on peut enjamber le corps
			_attack_anim = -1.0


func _animate(delta: float) -> void:
	var blend := minf(1.0, 12.0 * delta)

	# Jambes : balancement quand il marche ou court.
	var swing := 0.0
	if mode == "walk" or mode == "chase":
		_step += delta * (10.0 if mode == "chase" else 4.5)
		swing = sin(_step) * (0.6 if mode == "chase" else 0.3)
	_legs[0].rotation.x = lerpf(_legs[0].rotation.x, swing, blend)
	_legs[1].rotation.x = lerpf(_legs[1].rotation.x, -swing, blend)

	# Bras : pendants au repos, tendus en chasse, levés puis abattus pendant un coup.
	var arm := 0.45
	if mode == "chase" or mode == "attack":
		arm = 1.3 + sin(_step * 0.5) * 0.08
	if _attack_anim >= 0.0:
		_attack_anim += delta
		if _attack_anim < ATTACK_WINDUP:
			arm = lerpf(1.3, 2.7, _attack_anim / ATTACK_WINDUP)
		elif _attack_anim < ATTACK_WINDUP + 0.3:
			arm = lerpf(2.7, 0.7, minf(1.0, (_attack_anim - ATTACK_WINDUP) / 0.1))
		else:
			_attack_anim = -1.0
	if mode == "dead":
		arm = 0.0
	for a in _arms:
		a.rotation.x = lerpf(a.rotation.x, arm, minf(1.0, 16.0 * delta))

	# Corps : penché en arrière quand il est frappé, couché sur le dos quand il est mort.
	_flinch = move_toward(_flinch, 0.0, 1.5 * delta)
	var lean := _flinch
	var height := 0.0
	if mode == "dead":
		lean = PI / 2.0
		height = 0.15
	_model.rotation.x = lerpf(_model.rotation.x, lean, minf(1.0, 8.0 * delta))
	_model.position.y = lerpf(_model.position.y, height, minf(1.0, 8.0 * delta))


func _build_body() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.75
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.875
	add_child(col)

	_model = Node3D.new()
	add_child(_model)
	var skin := Color(0.56, 0.63, 0.5)
	var shirt := Color(0.33, 0.36, 0.3)
	var pants := Color(0.18, 0.19, 0.24)
	var eyes := Color(0.6, 0.05, 0.05)
	_part(_model, Vector3(0.46, 0.6, 0.26), Vector3(0, 1.15, 0), shirt)
	_part(_model, Vector3(0.24, 0.26, 0.24), Vector3(0, 1.6, 0), skin)
	_part(_model, Vector3(0.05, 0.04, 0.02), Vector3(-0.06, 1.63, -0.125), eyes)
	_part(_model, Vector3(0.05, 0.04, 0.02), Vector3(0.06, 1.63, -0.125), eyes)
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0.29 * side, 1.38, 0)
		_model.add_child(arm)
		_part(arm, Vector3(0.11, 0.6, 0.11), Vector3(0, -0.3, 0), skin)
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(0.12 * side, 0.85, 0)
		_model.add_child(leg)
		_part(leg, Vector3(0.18, 0.85, 0.2), Vector3(0, -0.425, 0), pants)
		_legs.append(leg)


func _part(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = pos
	parent.add_child(visual)
