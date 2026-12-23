extends RefCounted
## À terre, côté hôte : à bout de forces, un joueur tombe sans mourir tout de suite, s'il reste
## quelqu'un pour venir. Un ami appuie sur la plaie et le relève, ou le traîne à l'abri.
## Seul au monde, on meurt là où l'on tombe. (Règles : sim/secours.gd.)

const Secours := preload("res://scripts/sim/secours.gd")
const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")
const Traits := preload("res://scripts/traits.gd")
const Skills := preload("res://scripts/sim/skills.gd")

var srv: Node
var traines: Dictionary = {}    # id réseau de celui qui est à terre -> id de celui qui le traîne
var _presse: Dictionary = {}    # id réseau de celui qui est à terre -> [qui appuie, secondes avant qu'on le croie parti]


func _init(serveur: Node) -> void:
	srv = serveur


func down(peer: int) -> bool:
	return srv._data_of(peer).has("terre")


## Vrai s'il reste quelqu'un debout, ailleurs que ce joueur.
func someone_up(sauf: int) -> bool:
	for peer: int in Net.players:
		if peer != sauf and Net.states.has(peer) and not srv._alive(peer).is_empty() and not down(peer):
			return true
	return false


## Il devrait mourir. Vrai s'il tombe seulement, ou s'accroche encore.
func falls(peer: int, pdata: Dictionary) -> bool:
	if pdata.has("terre"):
		# On s'acharne sur lui : il tient moins longtemps.
		pdata["terre"]["reste"] = float(pdata["terre"]["reste"]) - Secours.COUP
		if float(pdata["terre"]["reste"]) <= 0.0 or not Secours.can_wait(pdata["corps"]["cause"]):
			return false
		pdata["hp"] = 1.0
		return true
	if not Net.states.has(peer) or srv.voitures._seats.has(peer) or not Secours.can_wait(pdata["corps"]["cause"]) or not someone_up(peer):
		return false
	pdata["terre"] = {"reste": Secours.TENIR, "presse": 0.0, "cause": pdata["corps"]["cause"]}
	pdata["hp"] = 1.0
	pdata["dort"] = false
	srv.close_store(peer)
	srv.autonomie._taches.erase(peer)
	_let_go(peer)
	Net.notify(peer, "Tes jambes ne te portent plus. Tu es à terre.")
	var pos: Vector3 = Net.states[peer]["pos"]
	for autre: int in Net.players:
		if autre != peer and Net.states.has(autre) and (Net.states[autre]["pos"] as Vector3).distance_to(pos) < Secours.VU:
			Net.notify(autre, "%s s'effondre !" % Net.players[peer]["name"])
	srv._changed(peer, pdata)
	return true


## Secondes réelles.
func tick(delta: float) -> void:
	for peer: int in _presse.keys():
		_presse[peer][1] = float(_presse[peer][1]) - delta
		if float(_presse[peer][1]) <= 0.0:
			_presse.erase(peer)
	for cible: int in traines.keys():
		if not _can_help(int(traines[cible]), cible, Secours.LACHE):
			_let_go(cible)
	for peer: int in Net.players.keys():
		var pdata: Dictionary = srv._data_of(peer)
		if pdata.is_empty():
			continue
		if float(pdata.get("attente", 0.0)) > 0.0:
			pdata["attente"] = float(pdata["attente"]) - delta
		if not pdata.has("terre"):
			continue
		var fin: String = Secours.step(pdata["terre"], delta, _presse.has(peer))
		if fin == "releve":
			_up(peer, pdata)
		elif fin == "meurt" or not Secours.can_wait(pdata["corps"]["cause"]):
			pdata["corps"]["cause"] = pdata["terre"]["cause"] if fin == "meurt" else pdata["corps"]["cause"]
			pdata["terre"]["reste"] = 0.0
			srv._kill(peer, pdata)


func _up(peer: int, pdata: Dictionary) -> void:
	var qui: int = _presse[peer][0] if _presse.has(peer) else 0
	pdata.erase("terre")
	_presse.erase(peer)
	_let_go(peer)
	pdata["hp"] = Secours.DEBOUT
	Secours.pressed(pdata["corps"])
	Net.notify(peer, "On te remet debout. Tu tiens à peine.")
	if Net.players.has(qui):
		Net.notify(qui, "%s se relève. Ça ne tiendra pas sans un pansement." % Net.players[peer]["name"])
		var aide: Dictionary = srv._alive(qui)
		if not aide.is_empty():
			srv._practice(qui, aide, "secours", float(Skills.GAIN["soin_autre"]))
	srv._changed(peer, pdata)


func _can_help(peer: int, cible: int, portee: float) -> bool:
	if peer == cible or srv._alive(peer).is_empty() or down(peer) or not down(cible) or srv.voitures._seats.has(peer) \
			or not Net.states.has(peer) or not Net.states.has(cible) or srv.prises.held(peer):
		return false
	return (Net.states[peer]["pos"] as Vector3).distance_to(Net.states[cible]["pos"]) <= portee


## Il appuie sur la plaie, tant qu'il tient la touche.
func press(peer: int, cible: int) -> void:
	if not _can_help(peer, cible, Secours.PORTEE) or not srv._reaches(peer, (Net.states[cible]["pos"] as Vector3) + Vector3(0, 0.4, 0)):
		return
	if not _presse.has(cible):
		Net.notify(cible, "%s appuie sur ta plaie." % Net.players[peer]["name"])
	_presse[cible] = [peer, 0.8]


## Le prendre sous les bras, ou le lâcher.
func drag(peer: int, cible: int) -> void:
	if int(traines.get(cible, 0)) == peer:
		_let_go(cible)
		return
	if not _can_help(peer, cible, Secours.PORTEE) or traines.has(cible) or traines.values().has(peer):
		return
	traines[cible] = peer
	Net.notify(peer, "Tu l'empoignes sous les bras.")
	srv._send_status(peer)
	srv._send_status(cible)


func _let_go(cible: int) -> void:
	if not traines.has(cible):
		return
	var peer := int(traines[cible])
	traines.erase(cible)
	for p: int in [peer, cible]:
		if Net.players.has(p):
			srv._send_status(p)


func dragged_by(cible: int) -> int:
	return int(traines.get(cible, 0))


func drags(peer: int) -> int:
	for cible: int in traines:
		if int(traines[cible]) == peer:
			return cible
	return 0


## Tendre à un autre joueur ce qu'on tient.
func give(peer: int, cible: int) -> void:
	var moi: Dictionary = srv._alive(peer)
	var lui: Dictionary = srv._alive(cible)
	if peer == cible or moi.is_empty() or lui.is_empty() or not Net.states.has(peer) or not Net.states.has(cible) \
			or (Net.states[peer]["pos"] as Vector3).distance_to(Net.states[cible]["pos"]) > Secours.TENDRE \
			or not srv._reaches(peer, (Net.states[cible]["pos"] as Vector3) + Vector3(0, 1.0, 0)):
		return
	var it: Dictionary = Grid.held(moi["items"], "main")
	if it.is_empty():
		it = Grid.held(moi["items"], "main2")
	if it.is_empty():
		return
	var type: String = it["type"]
	if Items.TYPES[type].has("sac") or (it.get("etat", {}) as Dictionary).has("contenu"):
		Net.notify(peer, "Pose-le plutôt à ses pieds.")
		return
	(moi["items"] as Array).erase(it)
	srv._give(lui, type, it.get("etat", {}), cible)
	Net.notify(cible, "%s te tend : %s." % [Net.players[peer]["name"], Items.TYPES[type]["nom"]])
	srv._changed(peer, moi)
	srv._changed(cible, lui)


func forget(peer: int) -> void:
	_let_go(peer)
	_let_go(drags(peer))
	_presse.erase(peer)
