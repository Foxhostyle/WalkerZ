extends RefCounted
## Le corps à corps, côté hôte : un mort agrippe avant de mordre, et on le repousse à deux mains
## (les règles sont dans sim/horde.gd). Tenu, on n'avance presque plus ; tenu par deux morts, on
## ne s'en défait presque jamais seul : il faut quelqu'un pour les tirer de là.

const Horde := preload("res://scripts/sim/horde.gd")
const Mood := preload("res://scripts/sim/mood.gd")
const Traits := preload("res://scripts/traits.gd")
const Wounds := preload("res://scripts/sim/wounds.gd")

var srv: Node
var tenus: Dictionary = {}      # id réseau -> {numéro du mort : secondes avant qu'il morde}
var _pousse: Dictionary = {}    # id réseau -> heure (s) de sa dernière poussée


func _init(serveur: Node) -> void:
	srv = serveur


## Vrai si ce mort tient quelqu'un.
func holds(actor_id: int) -> bool:
	for peer: int in tenus:
		if (tenus[peer] as Dictionary).has(actor_id):
			return true
	return false


func held(peer: int) -> bool:
	return tenus.has(peer)


## Ce mort referme ses mains sur ce joueur. Faux s'il ne peut pas (assis en voiture, invincible).
func grab(peer: int, actor_id: int) -> bool:
	if srv._alive(peer).is_empty() or srv.voitures._seats.has(peer) or srv.cheat(peer, "invincible"):
		return false
	if not tenus.has(peer):
		tenus[peer] = {}
	tenus[peer][actor_id] = Horde.PRISE_MORSURE
	srv.wake(peer, "")
	Net.notify(peer, "Il t'agrippe !" if (tenus[peer] as Dictionary).size() == 1 else "Un autre s'accroche à toi !")
	Net.broadcast_world_event("blesse", (Net.states[peer]["pos"] as Vector3) if not Net.states.has(peer) else _place(actor_id), {"peer": peer})
	srv._send_status(peer)
	srv.rencontres.rescue(Net.states[peer]["pos"], {}, Net.players[peer]["name"])
	return true


func release(peer: int, actor_id: int) -> void:
	if not tenus.has(peer):
		return
	(tenus[peer] as Dictionary).erase(actor_id)
	if (tenus[peer] as Dictionary).is_empty():
		tenus.erase(peer)
		srv._send_status(peer)


func forget(peer: int) -> void:
	tenus.erase(peer)
	_pousse.erase(peer)


func _place(actor_id: int) -> Vector3:
	return srv.pop.actors.get(actor_id, {}).get("pos", Vector3.ZERO)


## À chaque image : qui tient encore, et qui mord.
func tick(delta: float) -> void:
	for peer: int in tenus.keys():
		var pdata: Dictionary = srv._alive(peer)
		if pdata.is_empty() or not Net.states.has(peer) or srv.voitures._seats.has(peer):
			tenus.erase(peer)
			continue
		for id: int in (tenus[peer] as Dictionary).keys():
			var node: Node = Net.world.actor_node(id) if Net.world != null else null
			if node == null or node.mode in ["dead", "down", "stagger", "climb"] or node._stagger > 0.0 \
					or Vector2(node.global_position.x - Net.states[peer]["pos"].x, node.global_position.z - Net.states[peer]["pos"].z).length() > Horde.PRISE_LACHE:
				release(peer, id)
				continue
			tenus[peer][id] = float(tenus[peer][id]) - delta
			if float(tenus[peer][id]) <= 0.0:
				tenus[peer][id] = Horde.PRISE_MORSURE * 1.6
				Net.broadcast_actor_event(id, "attaque")
				srv.zombie_hits(peer, Horde.PRISE_DEGATS, "", node.global_position, 1.0)
				if not tenus.has(peer):
					break


## Repousser à deux mains ce qui est devant : aucun dégât, mais un pas de gagné, et parfois le
## mort tombe. C'est aussi ainsi qu'on arrache un ami à ceux qui le tiennent.
func shove(peer: int) -> void:
	var pdata: Dictionary = srv._alive(peer)
	if pdata.is_empty() or not Net.states.has(peer) or Net.world == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_pousse.get(peer, -10.0)) < Horde.POUSSE_DELAI * 0.85:
		return
	_pousse[peer] = now
	Net.broadcast_player_event(peer, "pousse")
	var feet: Vector3 = Net.states[peer]["pos"]
	var yaw: float = Net.states[peer]["yaw"]
	var devant := Vector3(-sin(yaw), 0, -cos(yaw))
	srv.noise(feet, 4.0)
	var bras: Dictionary = Wounds.apply({}, pdata["corps"])
	var force := float(bras["coup"]) / Traits.factor(pdata["profil"], "combat")
	# D'abord celui qui me tient, où qu'il soit ; sinon le plus proche devant.
	var best: Node = null
	var dmin := INF
	for node in Net.world.actor_nodes("zombie"):
		if node.is_dead() or node.is_lying():
			continue
		var me_tient: bool = tenus.has(peer) and (tenus[peer] as Dictionary).has(int(node.actor_id))
		var d := Vector2(node.global_position.x - feet.x, node.global_position.z - feet.z).length()
		if not me_tient and not srv._in_reach(feet, devant, feet + Vector3(0, 1.6, 0), node.global_position, Horde.POUSSE_PORTEE):
			continue
		if me_tient:
			d -= 10.0
		if d < dmin:
			dmin = d
			best = node
	if best == null:
		return
	var id := int(best.actor_id)
	var combien := (tenus[peer] as Dictionary).size() if tenus.has(peer) else 0
	if combien > 0 and (tenus[peer] as Dictionary).has(id) and srv.rng.randf() >= Horde.break_free(combien, force):
		Net.notify(peer, "Il ne lâche pas.")
		return
	for autre: int in tenus.keys():
		release(autre, id)
	Net.world.sound("coup", best.global_position + Vector3(0, 1.2, 0), -8.0)
	best.pushed(feet, srv.rng.randf() < Horde.POUSSE_CHUTE * force)
	Mood.busy(pdata["corps"])
