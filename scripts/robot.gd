extends Node
## Le robot : il permet à un programme (une IA, un script) de jouer à la place d'un joueur.
## On lui donne des ordres en écrivant une ligne dans le fichier "cmd" de son dossier ; il
## répond dans "out" par ce que son personnage voit, entend et ressent. Voir tests/robots/.
##
## Le monde ne tourne que quand chaque robot a un ordre en cours ; dès que l'un d'eux a fini
## le sien (ou est interrompu par un danger), tout se fige jusqu'à ce qu'il en donne un autre.
## Personne ne meurt pendant qu'un autre réfléchit, et personne ne reste planté sans ordre
## pendant que le monde tourne. Un ordre long (dormir, attendre) n'immobilise que celui qui l'a donné.
## Les ordres qui ne font que regarder ou parler répondent tout de suite, monde figé.
##
## Lancement : --robot=DOSSIER (en plus de --host ou --join). L'hôte tient les tours.

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Corps := preload("res://scripts/corps.gd")

const TOUR := 12.0           # secondes de jeu par tour, au plus
const VITESSE := 3.0         # le monde tourne à cette vitesse pendant un tour
const PATIENCE := 150.0      # secondes réelles d'attente d'un robot muet avant de jouer sans lui
const AIDE := """ORDRES. Le monde est figé tant que tu réfléchis ; il avance pendant que ton ordre s'exécute.
Un ordre s'arrête de lui-même si tu es blessé ou si un zombie fonce sur toi : tu reprends la main.
  regarder            [gratuit] ce que tu vois, entends, ressens, en détail
  sac                 [gratuit] ton sac, ce que tu tiens, comment tu te sens
  aide                [gratuit] cette liste
  dire TEXTE          [gratuit] parler aux autres survivants (les zombies n'entendent pas)
  accroupir / debout  [gratuit] ta posture ; elle tient jusqu'à nouvel ordre, gestes compris
  aller X Z [courir|accroupi]   marcher jusqu'à ce point, 12 s au plus (le trajet contourne les murs)
  attendre S          ne rien faire pendant S secondes (300 au plus)
  prendre ID          ramasser l'objet ID
  utiliser TYPE       manger, boire, bander, etc. (ex. utiliser conserve)
  equiper TYPE        prendre une arme en main ; equiper rien : mains nues
  jeter TYPE          poser un objet par terre
  ouvrir ID [fort]    ouvrir une porte, doucement ou d'un coup ; fermer ID [fort] de même
  verrouiller ID      verrouiller ou déverrouiller, de l'intérieur
  forcer ID           forcer une porte verrouillée
  casser ID           casser la vitre d'une fenêtre ; enjamber ID : passer par la fenêtre cassée
  arracher ID         arracher une planche (porte ou fenêtre) ; barricader ID : en clouer une (planche + marteau)
  fouiller ID         fouiller un meuble
  robinet ID          boire au robinet, ou y remplir une bouteille vide
  feu ID bouillir|nourrir       faire bouillir une bouteille d'eau, ou remettre une planche
  dormir [ID]         se coucher (dans le lit ID, sinon par terre) ; lever : se réveiller
  lampe on|off        la lampe torche
  frapper tete|corps|jambes [ID]   attaquer un zombie (le plus proche si pas d'ID), 12 s au plus
  fuir                courir à l'opposé du zombie le plus proche
  revenir             une fois mort : revenir en nouveau survivant
Les ID sont ceux que donne « regarder ». Les distances sont en mètres, les positions en (x, z)."""

var dossier := ""

var _ordre := ""             # l'ordre du tour, en attente ou en cours
var _en_cours := false
var _temps := 0.0            # temps de jeu écoulé dans ce tour
var _fini := true
var _resultat := ""
var _etape := 0
var _minuteur := 0.0
var _trajet := PackedVector3Array()
var _point := 0
var _bloque := 0.0
var _avant := Vector3.ZERO
var _journal: Array[String] = []   # ce qui s'est passé depuis la dernière réponse
var _lecture := 0.0
var _pret_envoye := false
var _jeton := ""             # ce qui identifie la demande en cours, renvoyé en tête de la réponse
var _accroupi := false       # la posture tient d'un ordre à l'autre
var _notes: Array[String] = []     # ce que le jeu a répondu pendant l'ordre en cours
var _neuf := false
var _sante_debut := 0
var _chasseurs: Dictionary = {}    # les zombies déjà en chasse quand l'ordre a commencé
var _coups := 0
var _dernier_coup := 0.0
var _cible_id := -1
var _photo: Variant = null         # l'état d'avant le geste, pour dire ce qui a changé

# Chez l'hôte : qui joue, qui a donné son ordre, qui a fini.
var _robots: Dictionary = {}   # id réseau -> {pret, fini}
var _attente := 0.0
var _tour_lance := false


func _ready() -> void:
	name = "Robot"
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(dossier)
	for f in ["cmd", "out"]:
		if FileAccess.file_exists(dossier + "/" + f):
			DirAccess.remove_absolute(dossier + "/" + f)
	Net.notice.connect(func(texte: String) -> void:
		_journal.append("message : " + texte)
		# Les annonces faites à tout le monde ne sont pas la réponse à mon geste.
		var annonce := false
		for bout: String in [" a pris : ", " a tué un zombie", " n'a pas survécu", " se relève", " dit : "]:
			annonce = annonce or texte.contains(bout)
		if not annonce and not _notes.has(texte):
			_notes.append(texte))
	Sons.joue.connect(_entendu)
	multiplayer.peer_disconnected.connect(func(id: int) -> void: _robots.erase(id))
	await Net.started
	await get_tree().create_timer(1.0).timeout
	if Net.server == null:
		_inscrire.rpc_id(1)
	else:
		_inscrire()
	get_tree().paused = true
	_ecrire("PRÊT. Tu es %s. Écris « aide » pour la liste des ordres, « regarder » pour voir autour de toi." % Net.my_name)


func _moi() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("local_player")


# --- Les tours (l'hôte décide) ---

@rpc("any_peer", "call_local", "reliable")
func _inscrire() -> void:
	var id := multiplayer.get_remote_sender_id()
	_robots[id if id != 0 else 1] = {"besoin": true}


## Un robot annonce qu'il a reçu son ordre ("pret"), ou qu'il a fini de l'exécuter ("fini").
@rpc("any_peer", "call_local", "reliable")
func _signaler(quoi: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	id = id if id != 0 else 1
	if _robots.has(id):
		_robots[id]["besoin"] = quoi == "fini"


@rpc("authority", "call_local", "reliable")
func _marche(en_marche: bool) -> void:
	get_tree().paused = not en_marche
	Engine.time_scale = VITESSE if en_marche else 1.0
	if en_marche and _ordre == "":
		# Ce robot n'a rien demandé à temps : il attend sur place, sans réponse à écrire.
		_ordre = "attendre %d" % int(TOUR)
		_jeton = "-"
	if en_marche and not _en_cours:
		_en_cours = true
		_fini = false
		_temps = 0.0
		_etape = 0
		_minuteur = 0.0
		_resultat = ""
		_neuf = true
		_notes.clear()
		_coups = 0
		_cible_id = -1
		_photo = null
	_poser_posture()


func _arbitrer(delta: float) -> void:
	if Net.server == null or _robots.is_empty():
		return
	var attendus := 0
	for id: int in _robots:
		if _robots[id]["besoin"]:
			attendus += 1
	if attendus == 0:
		_attente = 0.0
		if not _tour_lance:
			_tour_lance = true
			_marche.rpc(true)
		return
	if _tour_lance:
		_tour_lance = false
		_marche.rpc(false)
	# Un robot muet trop longtemps alors que d'autres attendent : on joue sans lui.
	_attente = _attente + delta / Engine.time_scale if attendus < _robots.size() else 0.0
	if _attente > PATIENCE:
		_attente = 0.0
		for id: int in _robots:
			_robots[id]["besoin"] = false


# --- Lire les ordres, répondre ---

func _process(delta: float) -> void:
	_arbitrer(delta)
	_lecture += delta / Engine.time_scale
	if _lecture < 0.15:
		return
	_lecture = 0.0
	if _ordre != "" or not FileAccess.file_exists(dossier + "/cmd"):
		return
	var texte := FileAccess.get_file_as_string(dossier + "/cmd").strip_edges()
	DirAccess.remove_absolute(dossier + "/cmd")
	_jeton = ""
	if texte.begins_with("@"):
		_jeton = texte.get_slice(" ", 0)
		texte = texte.substr(_jeton.length()).strip_edges()
	if texte == "":
		return
	var mot := texte.split(" ", false)[0]
	if mot == "regarder":
		_ecrire(_voir(true))
	elif mot == "sac":
		_ecrire(_sac())
	elif mot == "aide":
		_ecrire(AIDE)
	elif mot == "dire":
		Net.notice.emit("%s dit : %s" % [Net.my_name, texte.substr(5)])
		_dire.rpc(Net.my_name, texte.substr(5))
		_ecrire("Tu l'as dit.")
	elif mot == "accroupir" or mot == "debout":
		_accroupi = mot == "accroupir"
		_poser_posture()
		_ecrire("Tu es accroupi : tu le restes jusqu'à « debout »." if _accroupi else "Tu es debout.")
	else:
		_ordre = texte
		if Net.server == null:
			_signaler.rpc_id(1, "pret")
		else:
			_signaler("pret")


func _ecrire(texte: String) -> void:
	if _jeton == "-":
		return   # un tour joué d'office : personne n'attend la réponse, le journal la gardera
	var f := FileAccess.open(dossier + "/out.tmp", FileAccess.WRITE)
	f.store_string((_jeton + "\n" if _jeton != "" else "") + texte + "\n")
	f.close()
	DirAccess.rename_absolute(dossier + "/out.tmp", dossier + "/out")


func _terminer(resultat: String) -> void:
	_relacher()
	_fini = true
	_en_cours = false
	_ordre = ""
	if _jeton == "-":
		_journal.append("(tour joué sans toi) " + resultat)
	else:
		_ecrire("%s\n%s" % [resultat, _voir(false)])
	if Net.server == null:
		_signaler.rpc_id(1, "fini")
	else:
		_signaler("fini")


func _relacher() -> void:
	for action in ["avancer", "reculer", "courir"]:
		Input.action_release(action)
	_poser_posture()


func _poser_posture() -> void:
	if _accroupi:
		Input.action_press("accroupir")
	else:
		Input.action_release("accroupir")


## Ce que le jeu a répondu pendant l'ordre, sinon la phrase par défaut.
func _bilan(defaut: String) -> String:
	return " ".join(_notes) if not _notes.is_empty() else defaut


## Vrai si l'ordre en cours doit s'arrêter : une blessure, ou un zombie qui se met à foncer par ici.
func _danger(moi: CharacterBody3D) -> String:
	# Une blessure coupe ce qu'on faisait sur place ; en marche, on continue (on fuit peut-être).
	if Net.health < _sante_debut and not _ordre.begins_with("aller"):
		return "INTERROMPU : tu viens d'être blessé."
	for id: int in Net.world._zombies:
		var z: Node3D = Net.world._zombies[id]
		if z.is_dead() or not (z.mode == "chase" or z.mode == "attack"):
			_chasseurs.erase(id)
			continue
		var d := z.global_position.distance_to(moi.global_position)
		# Seulement s'il vient vers moi : un zombie qui en poursuit un autre ne me regarde pas.
		var vers_moi := (-z.global_transform.basis.z).dot((moi.global_position - z.global_position).normalized()) > 0.5
		# Il faut le voir venir, ou qu'il soit tout près.
		var visible: bool = d < 4.0 or Net.world.line_clear(moi.global_position + Vector3(0, 1.6, 0), z.global_position + Vector3(0, 1.3, 0))
		if d < 12.0 and vers_moi and visible and not _chasseurs.has(id):
			return "INTERROMPU : le zombie %d fonce sur toi, à %.0f m, en (%.0f, %.0f)." % [id, d, z.global_position.x, z.global_position.z]
	return ""


# --- Exécuter un ordre ---

func _physics_process(delta: float) -> void:
	if get_tree().paused or not _en_cours:
		return
	var moi := _moi()
	if moi == null:
		return
	_temps += delta
	var mots := _ordre.split(" ", false)
	var mort: bool = Net.players.get(Net.my_id(), {}).get("dead", false)
	if mort and mots[0] != "revenir":
		if _temps > 1.0:
			_terminer("Tu es mort. Ordre possible : revenir (tu reviens en nouveau survivant, à l'ouest du village).")
		return
	if _neuf:
		_neuf = false
		_sante_debut = Net.health
		_chasseurs.clear()
		for id: int in Net.world._zombies:
			var z: Node3D = Net.world._zombies[id]
			if not z.is_dead() and (z.mode == "chase" or z.mode == "attack") and z.global_position.distance_to(moi.global_position) < 35.0:
				_chasseurs[id] = true
	_sante_debut = maxi(_sante_debut, Net.health) if mots[0] == "dormir" else _sante_debut
	if not mots[0] in ["frapper", "fuir", "revenir"]:
		var alerte := _danger(moi)
		if alerte != "":
			_terminer(alerte)
			return
	var duree_max := TOUR
	if mots[0] == "attendre" or mots[0] == "dormir":
		duree_max = clampf(float(mots[1]) if mots.size() > 1 and mots[1].is_valid_float() else TOUR, 1.0, 300.0)
		if mots[0] == "dormir":
			duree_max = 300.0
	match mots[0]:
		"revenir":
			if _etape == 0:
				Net.request_respawn()
				_etape = 1
			elif _temps > 1.0:
				_journal.clear()
				_accroupi = false
				_terminer("Tu reviens, les mains vides.")
		"attendre":
			if _temps >= duree_max:
				_terminer("Tu as attendu %d s." % int(_temps))
		"aller":
			if mots.size() < 3:
				_terminer("Il manque la position : aller X Z")
				return
			if not mots[1].is_valid_float() or not mots[2].is_valid_float() or absf(float(mots[1])) > 250.0 or absf(float(mots[2])) > 250.0:
				_terminer("Position invalide : aller X Z, avec deux nombres (le village tient entre -48 et 174 en x, -78 et 44 en z).")
				return
			var but := Vector3(float(mots[1]), 0, float(mots[2]))
			var allure := mots[3] if mots.size() > 3 else ""
			if _etape == 0 and allure != "":
				_accroupi = allure == "accroupi"
			var etat := _marcher(moi, but, delta, allure)
			if etat != "":
				_terminer(etat)
			elif _temps >= duree_max:
				_terminer("Tu n'es pas encore arrivé : il reste %.0f m." % Vector2(but.x - moi.global_position.x, but.z - moi.global_position.z).length())
		"fuir":
			var z := _zombie_proche(moi, 60.0)
			if z == null:
				_terminer("Aucun zombie en vue.")
				return
			var loin := moi.global_position + (moi.global_position - z.global_position).normalized() * 25.0
			_marcher(moi, loin, delta, "courir")
			if _temps >= minf(duree_max, 8.0):
				_terminer("Tu as couru.")
		"frapper":
			_frapper(moi, mots, delta)
			if _temps >= duree_max and _en_cours:
				_terminer("Fin de l'assaut : %d coup(s) ont porté, le zombie %d est encore debout." % [_coups, _cible_id])
		"lampe":
			if _etape == 0:
				_etape = 1
				Net.request_torch(mots.size() > 1 and mots[1] == "on")
			if _temps > 0.5:
				_terminer(_bilan("Lampe %s." % ("allumée" if Net.players[Net.my_id()].get("torch", false) else "éteinte")))
		"lever":
			Net.request_sleep(false)
			if _temps > 0.5:
				_terminer("Tu te lèves.")
		"dormir":
			if _etape < 2:
				# Un lit ? On va d'abord jusqu'à lui.
				if mots.size() > 1 and mots[1].is_valid_int():
					var lit := {}
					for m: Dictionary in Layout.meubles(int(mots[1]) / 20):
						if int(m["id"]) == int(mots[1]) and m["genre"] == "lit":
							lit = m
					if lit.is_empty():
						_terminer("Il n'y a pas de lit %s." % mots[1])
						return
					var chevet: Vector3 = (lit["monde"] as Transform3D).origin
					if Vector2(chevet.x - moi.global_position.x, chevet.z - moi.global_position.z).length() > 2.0:
						var etat_lit := _marcher(moi, chevet, delta, "")
						if etat_lit != "" and Vector2(chevet.x - moi.global_position.x, chevet.z - moi.global_position.z).length() > 3.0:
							_terminer("Tu n'arrives pas jusqu'au lit. " + etat_lit)
							return
						if etat_lit == "" and _temps < 30.0:
							return
				_relacher()
				Net.request_sleep(true, int(mots[1]) if mots.size() > 1 and mots[1].is_valid_int() else -1)
				_etape = 2
				_minuteur = _temps
			elif _temps > _minuteur + 1.0 and not Net.players[Net.my_id()].get("asleep", false):
				_terminer(_bilan("Tu ne dors plus (%d s de sommeil)." % int(_temps - _minuteur)))
			elif _temps >= duree_max:
				_terminer("Tu dors encore.")
		"utiliser", "equiper", "jeter":
			_objet(mots)
		_:
			_agir(moi, mots, delta)
			if _temps >= duree_max and _en_cours:
				_terminer("Tu n'as pas eu le temps de finir.")


@rpc("any_peer", "call_remote", "reliable")
func _dire(qui: String, texte: String) -> void:
	_journal.append("message : %s dit : %s" % [qui, texte])


## Marche vers un point en suivant le trajet qui contourne les murs. Renvoie "" tant que ce
## n'est pas fini, sinon ce qui s'est passé.
func _marcher(moi: CharacterBody3D, but: Vector3, delta: float, allure: String) -> String:
	var ici := moi.global_position
	if Vector2(but.x - ici.x, but.z - ici.z).length() < 0.45:
		_relacher()
		return "Tu es arrivé."
	if _trajet.is_empty() or _etape == 0:
		_etape = 1
		_trajet = NavigationServer3D.map_get_path(moi.get_world_3d().navigation_map, ici, but, true)
		_point = 0
		_bloque = 0.0
		_avant = ici
		if _trajet.is_empty():
			_trajet = PackedVector3Array([but])   # hors du village : tout droit
	while _point < _trajet.size() - 1 and Vector2(_trajet[_point].x - ici.x, _trajet[_point].z - ici.z).length() < 0.4:
		_point += 1
	var cible := _trajet[_point]
	if _point == _trajet.size() - 1 and Vector2(cible.x - ici.x, cible.z - ici.z).length() < 0.45:
		_relacher()
		if Vector2(but.x - ici.x, but.z - ici.z).length() > 1.2:
			return "Tu ne peux pas aller plus près : tu es à %.1f m du but (un mur, un meuble ?)." % Vector2(but.x - ici.x, but.z - ici.z).length()
		return "Tu es arrivé."
	var vers := cible - ici
	moi.rotation.y = lerp_angle(moi.rotation.y, atan2(-vers.x, -vers.z), minf(1.0, 10.0 * delta))
	moi._head.rotation.x = lerpf(moi._head.rotation.x, 0.0, minf(1.0, 6.0 * delta))
	Input.action_press("avancer")
	var bas := allure == "accroupi" or (_accroupi and allure != "courir")
	if allure == "courir":
		Input.action_release("accroupir")
		Input.action_press("courir")
	elif bas:
		Input.action_press("accroupir")
	# Bloqué ? (une porte fermée sur le trajet, par exemple)
	_minuteur += delta
	if _minuteur >= 1.0:
		_minuteur = 0.0
		if ici.distance_to(_avant) < (0.25 if bas else 0.5):
			_bloque += 1.0
		else:
			_bloque = 0.0
		_avant = ici
		if _bloque >= 2.0:
			_relacher()
			var porte: int = Net.world.closed_door_near(ici, 1.6)
			if porte >= 0:
				return "Tu es bloqué par la porte %d, fermée." % porte
			return "Tu es bloqué, quelque chose barre le passage."
	return ""


func _zombie_proche(moi: CharacterBody3D, portee: float) -> Node3D:
	var best: Node3D = null
	var dmin := portee
	for z: Node3D in Net.world.zombie_nodes():
		if z.is_dead():
			continue
		var d := z.global_position.distance_to(moi.global_position)
		if d < dmin:
			dmin = d
			best = z
	return best


func _frapper(moi: CharacterBody3D, mots: PackedStringArray, delta: float) -> void:
	var zone := mots[1] if mots.size() > 1 else "tete"
	# On ne se bat pas accroupi, et on ne s'entête pas : deux coups encaissés, on reprend la main.
	if Net.health <= _sante_debut - 30:
		_terminer("Tu encaisses trop : tu romps l'assaut (%d coup(s) ont porté, le zombie %d est encore debout)." % [_coups, _cible_id])
		return
	if _etape == 0:
		_etape = 1
		if zone != "tete" or mots.size() < 3:
			_accroupi = false
			_poser_posture()
		if mots.size() > 2 and mots[2].is_valid_int():
			if not Net.world._zombies.has(int(mots[2])):
				_terminer("Il n'y a pas de zombie %s." % mots[2])
				return
			_cible_id = int(mots[2])
			if Net.world._zombies[_cible_id].is_dead():
				_terminer("Le zombie %d est déjà mort." % _cible_id)
				return
		else:
			var proche := _zombie_proche(moi, 15.0)
			if proche == null:
				_terminer("Aucun zombie à moins de 15 m.")
				return
			_cible_id = proche.zombie_id
	var cible: Node3D = Net.world._zombies.get(_cible_id)
	if cible == null or cible.is_dead():
		_terminer("Le zombie %d est mort." % _cible_id)
		return
	var en_main: String = Net.players[Net.my_id()]["weapon"]
	var arme: Dictionary = Items.arme(en_main)
	if arme.get("feu", false):
		for it in Net.inventory:
			if it["slot"] == "main" and float(it.get("etat", 0.0)) < 1.0:
				_terminer("Ton arme est vide (%d coup(s) ont porté)." % _coups)
				return
	# Un autre zombie plus près, dans les jambes : c'est lui qu'on frappe d'abord.
	var gene := _zombie_proche(moi, 1.7)
	var vise: Node3D = gene if gene != null and gene != cible and gene.global_position.distance_to(moi.global_position) < cible.global_position.distance_to(moi.global_position) else cible
	var vers := vise.global_position - moi.global_position
	var dist := Vector2(vers.x, vers.z).length()
	moi.rotation.y = lerp_angle(moi.rotation.y, atan2(-vers.x, -vers.z), minf(1.0, 12.0 * delta))
	var hauteur := {"tete": 1.62, "corps": 1.1, "jambes": 0.45}.get(zone, 1.62) as float
	hauteur *= float(vise.stature)
	if vise.is_down():
		hauteur = 0.3
	moi._head.rotation.x = atan2(hauteur - 1.6, maxf(dist, 0.3))
	var portee: float = arme["portee"]
	if arme.get("feu", false):
		portee = 9.0   # on tire de près pour être sûr de son coup
	Input.action_release("avancer")
	Input.action_release("reculer")
	if vise.mode == "attack" and dist < 2.3 and not arme.get("feu", false):
		Input.action_press("reculer")   # il arme son coup : un pas en arrière
	elif dist > portee - 0.35:
		Input.action_press("avancer")
	elif _temps > 0.3:
		moi._try_attack()


## Les ordres qui portent sur un objet du sac.
func _objet(mots: PackedStringArray) -> void:
	if _etape == 0:
		_etape = 1
		var type := mots[1] if mots.size() > 1 else ""
		if mots[0] == "equiper" and type == "rien":
			for it in Net.inventory:
				if it["slot"] == "main":
					var libre: Dictionary = preload("res://scripts/grid.gd").find_spot(Net.inventory, it["type"])
					if libre.is_empty():
						_terminer("Pas de place dans le sac.")
						return
					Net.request_move(int(it["uid"]), "sac", libre["x"], libre["y"], libre["rot"])
			return
		var objet := {}
		for it in Net.inventory:
			if it["type"] == type and (objet.is_empty() or it["slot"] == "sac"):
				objet = it
		if objet.is_empty():
			_terminer("Tu n'as pas ça : %s. (Écris le type exact, comme dans « sac ».)" % type)
			return
		match mots[0]:
			"utiliser":
				Net.request_use(int(objet["uid"]))
			"jeter":
				Net.request_drop(int(objet["uid"]))
			"equiper":
				for it in Net.inventory:
					if it["slot"] == "main" and int(it["uid"]) != int(objet["uid"]):
						var libre: Dictionary = preload("res://scripts/grid.gd").find_spot(Net.inventory, it["type"])
						if not libre.is_empty():
							Net.request_move(int(it["uid"]), "sac", libre["x"], libre["y"], libre["rot"])
				_minuteur = -0.4   # le temps de ranger l'autre
				set_meta("a_equiper", int(objet["uid"]))
	elif _etape == 1 and _temps > 0.5:
		if has_meta("a_equiper"):
			Net.request_move(int(get_meta("a_equiper")), "main", 0, 0, false)
			remove_meta("a_equiper")
			_etape = 2
			return
		_terminer(_bilan("Fait."))
	elif _etape == 2 and _temps > 1.0:
		_terminer("Tu tiens : %s." % (Net.players[Net.my_id()]["weapon"] if Net.players[Net.my_id()]["weapon"] != "" else "rien"))


## Les ordres qui portent sur quelque chose du monde : on s'en approche, puis on agit.
func _agir(moi: CharacterBody3D, mots: PackedStringArray, delta: float) -> void:
	if mots.size() < 2 or not mots[1].is_valid_int():
		_terminer("Ordre inconnu ou incomplet : « %s ». Écris « aide »." % _ordre)
		return
	var id := int(mots[1])
	var verbe := mots[0]
	var ou := Vector3.ZERO      # où se tenir
	var geste := 0.0            # durée du geste, une fois sur place
	if verbe in ["ouvrir", "fermer", "verrouiller", "forcer", "casser", "enjamber", "arracher", "barricader"]:
		var spec: Dictionary = Net.world.opening_spec(id)
		if spec.is_empty():
			_terminer("Il n'y a pas d'ouverture %d." % id)
			return
		var centre := Layout.centre_ouverture(spec)
		var cote := 1.0 if (moi.global_position - centre).dot(Layout.dehors(spec)) >= 0.0 else -1.0
		ou = centre + Layout.dehors(spec) * cote * 1.0
		geste = Items.duree_geste({"forcer": "forcer", "arracher": "arracher", "barricader": "barricader"}.get(verbe, ""), Net.players[Net.my_id()]["weapon"], Net.inventory)
	elif verbe == "prendre":
		if not Net.world_items.has(id):
			if _etape >= 3:
				var a_moi := false
				for it in Net.inventory:
					a_moi = a_moi or int(it["uid"]) == id
				_terminer(_bilan("Pris." if a_moi else "Quelqu'un d'autre l'a pris avant toi."))
			else:
				_terminer("Il n'y a pas d'objet %d (quelqu'un l'a peut-être pris)." % id)
			return
		ou = Net.world_items[id]["pos"]
	elif verbe in ["fouiller", "robinet", "dormir"]:
		var meuble := {}
		for m: Dictionary in Layout.meubles(id / 20):
			if int(m["id"]) == id:
				meuble = m
		if meuble.is_empty():
			_terminer("Il n'y a pas de meuble %d." % id)
			return
		var repere: Transform3D = meuble["monde"]
		var devant := 1.0 if (repere.affine_inverse() * moi.global_position).z >= 0.0 else -1.0
		ou = repere * Vector3(0, 0, devant * (float(meuble["taille"].z) / 2.0 + 0.7))
		geste = 2.0 if verbe == "fouiller" else 0.0
	elif verbe == "feu":
		if not Net.fires.has(id):
			_terminer("Il n'y a pas de feu %d." % id)
			return
		ou = Net.fires[id]["pos"] + (moi.global_position - (Net.fires[id]["pos"] as Vector3)).normalized() * 1.2
		geste = 4.0 if mots.size() > 2 and mots[2] == "bouillir" else 0.0
	else:
		_terminer("Ordre inconnu : « %s ». Écris « aide »." % _ordre)
		return
	if _etape < 2:
		var d := Vector2(ou.x - moi.global_position.x, ou.z - moi.global_position.z).length()
		if d > (2.0 if verbe == "prendre" else 0.9):
			var etat := _marcher(moi, ou, delta, "")
			if etat != "" and etat != "Tu es arrivé." and Vector2(ou.x - moi.global_position.x, ou.z - moi.global_position.z).length() > 2.6:
				_terminer("Tu n'arrives pas jusque-là. " + etat)
			return
		_relacher()
		_etape = 2
		_minuteur = 0.0
		return
	_minuteur += delta
	if _minuteur < geste:
		return
	if _etape == 2:
		_etape = 3
		_minuteur = geste
		_notes.clear()
		if verbe in ["ouvrir", "fermer", "verrouiller", "forcer", "casser", "arracher", "barricader"]:
			_photo = (Net.openings[id] as Dictionary).duplicate()
		elif verbe == "fouiller":
			if Net.containers.get(id, false):
				_terminer("Ce meuble a déjà été fouillé.")
				return
			_photo = Net.world_items.keys()
		match verbe:
			"ouvrir", "fermer":
				var ouverte: bool = Net.openings[id].get("ouverte", false)
				if ouverte == (verbe == "ouvrir"):
					_terminer("Elle est déjà %s." % ("ouverte" if ouverte else "fermée"))
					return
				Net.request_opening(id, "basculer")
				if mots.size() > 2 and mots[2] == "fort":
					Net.request_opening(id, "basculer")
			"verrouiller", "forcer", "casser", "arracher", "barricader":
				Net.request_opening(id, verbe)
			"enjamber":
				var etat: Dictionary = Net.openings[id]
				if etat.get("vitre", true) or int(etat.get("planches", 0)) > 0:
					_terminer("On ne passe pas : la vitre est entière ou il y a des planches.")
					return
				moi._vault(id, Net.world.opening_spec(id))
			"prendre":
				Net.request_pickup(id)
			"fouiller":
				Net.request_search(id)
			"robinet":
				Net.request_tap(id)
			"feu":
				Net.request_fire(id, mots[2] if mots.size() > 2 else "nourrir")
		return
	if _minuteur >= geste + (2.2 if verbe in ["ouvrir", "fermer", "enjamber"] else 0.7):
		var defaut := "Fait."
		if verbe == "fouiller":
			var trouve: Array[String] = []
			for objet_id: int in Net.world_items:
				if not (_photo as Array).has(objet_id):
					trouve.append("%s (objet %d)" % [Net.world_items[objet_id]["type"], objet_id])
			if Net.containers.get(id, false):
				defaut = "Tu trouves : %s." % ", ".join(trouve) if not trouve.is_empty() else "Il n'y a rien dedans."
			else:
				defaut = "Tu n'as pas pu le fouiller."
		elif _photo is Dictionary and (_photo as Dictionary) == Net.openings[id]:
			defaut = "Rien n'a changé : ce geste n'est pas possible ici, ou pas de ce côté."
		_terminer(_bilan(defaut))


# --- Ce que le personnage perçoit ---

func _entendu(ev: String, position: Variant) -> void:
	var moi := _moi()
	if position == null or moi == null or ev.begins_with("pas_"):
		return
	var d := (position as Vector3).distance_to(moi.global_position)
	# Les coups portés pendant un assaut, sur la cible ou tout contre soi.
	if ev == "coup_porte" and _en_cours and _ordre.begins_with("frapper") and moi._next_attack > Net.clock and Net.clock - _dernier_coup > 0.25 and d < 3.5:
		_coups += 1
		_dernier_coup = Net.clock
	# On n'entend pas un râle à 40 m : chaque bruit porte plus ou moins loin.
	var loin: float = {"tir": 90.0, "verre": 35.0, "porte_force": 35.0, "porte_cogne": 30.0, "zombie_repos": 10.0, "zombie_alerte": 30.0, "claqueur": 30.0}.get(ev, 20.0)
	if Net.rain:
		loin *= 0.7
	if d > loin or d < 1.5:
		return
	var nom: String = {"coup_porte": "coup qui porte sur un zombie", "porte_cogne": "coups dans une porte", "porte_force": "porte enfoncée"}.get(ev, ev.replace("_", " "))
	var ligne := "bruit : %s à %.0f m, vers (%.0f, %.0f)" % [nom, d, position.x, position.z]
	if _journal.is_empty() or _journal[_journal.size() - 1] != ligne:
		_journal.append(ligne)


func _sac() -> String:
	if Net.players[Net.my_id()].get("dead", false):
		return "TU ES MORT. Ce que tu portais est resté par terre, là où tu es tombé. Ordre possible : revenir."
	var lignes: Array[String] = []
	var en_main := "rien"
	var contenu: Array[String] = []
	for it in Net.inventory:
		var nom: String = it["type"]
		var details: Array[String] = []
		if Items.avarie(it, Net.age):
			details.append("avarié")
		if Items.usure(it) != "" and Items.usure(it) != "bon état":
			details.append(Items.usure(it))
		if Items.is_gun(it["type"]):
			details.append("%d coup(s)" % int(it.get("etat", 0.0)))
		if it["type"] == "lampe" and float(it.get("etat", 900.0)) < 180.0:
			details.append("piles faibles")
		if it["type"] == "cartouches" and int(it.get("etat", 2.0)) == 1:
			details.append("il n'en reste qu'une")
		if not details.is_empty():
			nom += " (%s)" % ", ".join(details)
		if it["slot"] == "main":
			en_main = nom
		else:
			contenu.append(nom)
	lignes.append("EN MAIN : %s" % en_main)
	lignes.append("SAC (%.1f kg) : %s" % [Items.poids(Net.inventory), ", ".join(contenu) if not contenu.is_empty() else "vide"])
	lignes.append("COMMENT TU TE SENS : %s" % " ".join(Corps.ressenti(Net.body)))
	if Net.health < 35:
		lignes.append("Tu tiens à peine debout.")
	elif Net.health < 70:
		lignes.append("Tu as mal partout.")
	return "\n".join(lignes)


## Ce que le personnage voit et entend. "tout" : avec les objets, les meubles et les ouvertures.
func _voir(tout: bool) -> String:
	var moi := _moi()
	if moi == null or Net.world == null:
		return "(la partie n'est pas encore lancée)"
	var ici := moi.global_position
	var oeil := ici + Vector3(0, 1.6, 0)
	var h := Layout.heure(Net.age)
	var nuit := Layout.nuit(h)
	var lampe: bool = Net.players[Net.my_id()].get("torch", false)
	var portee := 45.0 if not nuit else (22.0 if lampe else 9.0)
	var l: Array[String] = []
	var bat := Layout.batiment_ici(ici.x, ici.z)
	var lieu := "dehors"
	if not bat.is_empty():
		var local := Layout.repere_bat(bat["index"]).affine_inverse() * ici
		var devant := Layout.profondeur_devant(bat)
		var piece := ""
		if devant > 0.0:
			piece = ", pièce de devant" if local.z > float(bat["d"]) / 2.0 - devant else ", pièce du fond"
		lieu = "dans le bâtiment %d (%s%s)" % [bat["index"], bat["genre"], piece]
	l.append("%s — %02d h %02d%s%s — tu es en (%.1f, %.1f), %s" % [Net.my_name, int(h), int(fposmod(h, 1.0) * 60.0), ", nuit" if nuit else "", ", il pleut" if Net.rain else "", ici.x, ici.z, lieu])
	var etat: Array[String] = []
	var mort: bool = Net.players[Net.my_id()].get("dead", false)
	if mort:
		etat.append("TU ES MORT (ordre possible : revenir)")
	else:
		if Net.players[Net.my_id()].get("asleep", false):
			etat.append("tu dors")
		etat.append("accroupi" if _accroupi else "debout")
		etat.append("souffle %s" % ("coupé" if moi.winded else ("court" if moi.breath < 40.0 else "bon")))
		etat.append(" ".join(Corps.ressenti(Net.body)))
		if Net.health < 35:
			etat.append("tu tiens à peine debout")
		elif Net.health < 70:
			etat.append("tu as mal partout")
	l.append("État : " + " ; ".join(etat))
	# Le journal : les lignes identiques sont regroupées.
	var compte: Dictionary = {}
	for ligne in _journal:
		compte[ligne] = int(compte.get(ligne, 0)) + 1
	for ligne: String in compte:
		l.append("  " + ligne + (" (×%d)" % compte[ligne] if int(compte[ligne]) > 1 else ""))
	_journal.clear()
	# Les zombies et les autres survivants en vue.
	var vus := 0
	for id: int in Net.world._zombies:
		var z: Node3D = Net.world._zombies[id]
		var d := z.global_position.distance_to(ici)
		if d > portee or not Net.world.line_clear(oeil, z.global_position + Vector3(0, 1.3, 0)):
			continue
		if z.is_dead():
			if tout and d < 12.0:
				l.append("  cadavre de zombie en (%.0f, %.0f)" % [z.global_position.x, z.global_position.z])
			continue
		vus += 1
		var traits: Array[String] = []
		var face0 := (-z.global_transform.basis.z).dot((ici - z.global_position).normalized())
		traits.append({"idle": "immobile", "walk": "erre", "chase": "EN CHASSE, vers toi" if face0 > 0.5 else "en chasse, après quelqu'un d'autre", "attack": "FRAPPE", "stagger": "sonné", "down": "à terre"}.get(z.mode, z.mode))
		if z._perso.casque:
			traits.append("casqué")
		if z.genre == "claqueur":
			traits.append("tête couverte d'excroissances (claqueur)")
		if z.stature > 1.1:
			traits.append("énorme")
		if z._perso.tete_stade > 0:
			traits.append("crâne %s" % ["", "entamé", "enfoncé", "défoncé"][z._perso.tete_stade])
		var face := (-z.global_transform.basis.z).dot((ici - z.global_position).normalized())
		traits.append("te fait face" if face > 0.5 else ("te tourne le dos" if face < -0.5 else "de profil"))
		l.append("  ZOMBIE %d à %.1f m en (%.1f, %.1f) : %s" % [id, d, z.global_position.x, z.global_position.z, ", ".join(traits)])
	if vus == 0:
		l.append("  Aucun zombie en vue." + (" (Il fait nuit : tu ne vois qu'à %d m.)" % int(portee) if nuit else ""))
	for id: int in Net.players:
		if id == Net.my_id() or not Net.states.has(id):
			continue
		var p: Vector3 = Net.states[id]["pos"]
		if p.distance_to(ici) <= portee * 1.3 and Net.world.line_clear(oeil, p + Vector3(0, 1.5, 0)):
			var info: Dictionary = Net.players[id]
			var quoi: String = "mort" if info["dead"] else ("endormi" if info.get("asleep", false) else ("tient " + info["weapon"] if info["weapon"] != "" else "mains nues"))
			l.append("  SURVIVANT %s à %.0f m en (%.1f, %.1f), %s%s" % [info["name"], p.distance_to(ici), p.x, p.z, quoi, ", lampe allumée" if info.get("torch", false) else ""])
	if not tout:
		return "\n".join(l)
	# Les objets, les meubles, les ouvertures, les feux tout près.
	for id: int in Net.world_items:
		var p: Vector3 = Net.world_items[id]["pos"]
		if p.distance_to(ici) <= 9.0 and Net.world.line_clear(oeil, p + Vector3(0, 0.15, 0)):
			l.append("  objet %d : %s en (%.1f, %.1f), à %.1f m" % [id, Net.world_items[id]["type"], p.x, p.z, p.distance_to(ici)])
	for b: Dictionary in Layout.batiments():
		var c: Vector3 = b["c"]
		if c.distance_to(ici) > 26.0:
			continue
		l.append("  BÂTIMENT %d (%s) centré en (%.0f, %.0f)" % [b["index"], b["genre"], c.x, c.z])
		for o: Dictionary in Layout.ouvertures(b["index"]):
			var centre := Layout.centre_ouverture(o)
			if centre.distance_to(ici + Vector3(0, 1.0, 0)) > 14.0:
				continue
			var s: Dictionary = Net.openings[int(o["id"])]
			var desc := ""
			if o["type"] == "porte":
				desc = "porte %s" % ("intérieure " if o["mur"] == "cloison" else ("de derrière " if o["mur"] == "fond" else ""))
				desc += "DÉFONCÉE" if int(s["pv"]) <= 0 else ("ouverte" if s["ouverte"] else "fermée")
				# Le verrou ne se voit que de l'intérieur, de près.
				if s["verrou"] and not s["ouverte"] and centre.distance_to(ici + Vector3(0, 1.0, 0)) < 4.0 and (ici - centre).dot(Layout.dehors(o)) < 0.0:
					desc += ", verrouillée"
				if int(s.get("planches", 0)) > 0:
					desc += ", %d planche(s) clouée(s)" % int(s["planches"])
			else:
				desc = "fenêtre%s, %s" % [" (vitrine)" if float(o["u1"]) - float(o["u0"]) > 1.5 else "", "vitre intacte" if s["vitre"] else "vitre cassée"]
				if int(s["planches"]) > 0:
					desc += ", %d planche(s)" % int(s["planches"])
			l.append("    ouverture %d : %s en (%.1f, %.1f), à %.1f m" % [o["id"], desc, centre.x, centre.z, Vector2(centre.x - ici.x, centre.z - ici.z).length()])
		if bat.is_empty() or int(bat["index"]) != int(b["index"]):
			continue
		for m: Dictionary in Layout.meubles(b["index"]):
			var pm: Vector3 = (m["monde"] as Transform3D).origin
			var note := ""
			if m["butin"] != "":
				note = " — déjà fouillé" if Net.containers.get(int(m["id"]), false) else " — à fouiller"
			elif m["genre"] == "evier":
				note = " — robinet"
			elif m["genre"] == "lit":
				note = " — on peut y dormir"
			l.append("    meuble %d : %s en (%.1f, %.1f)%s" % [m["id"], m["genre"], pm.x, pm.z, note])
	for id: int in Net.fires:
		var pf: Vector3 = Net.fires[id]["pos"]
		if pf.distance_to(ici) < 30.0:
			l.append("  feu %d en (%.1f, %.1f), à %.1f m, encore %d s" % [id, pf.x, pf.z, pf.distance_to(ici), int(Net.fires[id]["reste"])])
	return "\n".join(l)
