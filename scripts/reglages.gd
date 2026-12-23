extends RefCounted
## Les réglages du joueur (souris, son, image, touches) : propres à son PC, gardés dans
## user://reglages_joueur.cfg, appliqués au lancement et à chaque changement (scripts/menu_pause.gd).
## Rien ici ne compte pour la partie : l'hôte n'en sait rien.

const FICHIER := "user://reglages_joueur.cfg"

const DEFAUTS := {
	"souris": 1.0, "souris_inversee": false, "champ": 75.0, "balancement": true,
	"son": 1.0, "son_effets": 1.0, "son_ambiance": 1.0,
	"plein_ecran": false, "synchro": true,
}

## Les actions dont on peut changer la touche, dans l'ordre où le menu les montre.
const ACTIONS := {
	"avancer": "Avancer", "reculer": "Reculer", "gauche": "Aller à gauche", "droite": "Aller à droite",
	"courir": "Courir", "trotter": "Marcher ou trotter", "accroupi": "S'accroupir", "sauter": "Sauter", "interagir": "Agir",
	"interagir2": "Agir autrement", "inventaire": "Sac et établi", "echanger": "Changer de main",
	"lancer": "Lancer", "pousser": "Pousser un meuble", "tirer": "Tirer un meuble",
	"repousser": "Repousser",
}
## Dans les invites du jeu, « [E] » et « [F] » désignent ces deux actions.
const INVITES := {"E": "interagir", "F": "interagir2", "G": "pousser", "H": "tirer", "R": "lancer", "V": "repousser", "X": "echanger"}

static var valeurs: Dictionary = DEFAUTS.duplicate()
static var touches: Dictionary = {}       # action -> touche physique choisie ; absente : celle d'origine
static var menu_ouvert := false           # le menu pause est à l'écran : le joueur ne bouge plus
static var _origine: Dictionary = {}      # action -> touches physiques d'origine


static func lire(quoi: String) -> Variant:
	return valeurs.get(quoi, DEFAUTS[quoi])


static func charger(fichier := FICHIER) -> void:
	valeurs = DEFAUTS.duplicate()
	touches = {}
	var cfg := ConfigFile.new()
	if cfg.load(fichier) == OK:
		for k: String in DEFAUTS:
			var v: Variant = cfg.get_value("reglages", k, DEFAUTS[k])
			if typeof(v) == typeof(DEFAUTS[k]):
				valeurs[k] = v
		valeurs["souris"] = clampf(valeurs["souris"], 0.1, 4.0)
		valeurs["champ"] = clampf(valeurs["champ"], 60.0, 100.0)
		for a: String in ACTIONS:
			var t: Variant = cfg.get_value("touches", a, 0)
			if t is int and int(t) > 0:
				touches[a] = int(t)


static func enregistrer(fichier := FICHIER) -> void:
	var cfg := ConfigFile.new()
	for k: String in valeurs:
		cfg.set_value("reglages", k, valeurs[k])
	for a: String in touches:
		cfg.set_value("touches", a, touches[a])
	cfg.save(fichier)


## Applique tout ce qui ne se relit pas à chaque image : fenêtre, volumes, touches.
static func appliquer() -> void:
	appliquer_touches()
	for bus: Array in [["Master", "son"], ["Effets", "son_effets"], ["Ambiance", "son_ambiance"]]:
		var i := AudioServer.get_bus_index(bus[0])
		if i >= 0:
			var v: float = lire(bus[1])
			AudioServer.set_bus_mute(i, v <= 0.001)
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.0001)))    # au carré : l'oreille suit mieux
	if DisplayServer.get_name() == "headless":
		return
	var plein := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if plein != bool(lire("plein_ecran")):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if lire("plein_ecran") else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if lire("synchro") else DisplayServer.VSYNC_DISABLED)


static func appliquer_touches() -> void:
	for a: String in ACTIONS:
		if not InputMap.has_action(a):
			continue
		if not _origine.has(a):
			var liste: Array = []
			for ev in InputMap.action_get_events(a):
				if ev is InputEventKey:
					liste.append(int((ev as InputEventKey).physical_keycode))
			_origine[a] = liste
		InputMap.action_erase_events(a)
		for t: int in ([touches[a]] if touches.has(a) else _origine[a]):
			var ev := InputEventKey.new()
			ev.physical_keycode = t as Key
			InputMap.action_add_event(a, ev)


## La touche (physique) d'une action, 0 si elle n'en a pas.
static func touche(action: String) -> int:
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				return int((ev as InputEventKey).physical_keycode)
	return 0


## Donne cette touche à cette action. Si une autre l'avait, elle prend l'ancienne en échange :
## aucune action ne se retrouve sans touche.
static func changer_touche(action: String, t: int) -> void:
	var avant := touche(action)
	for a: String in ACTIONS:
		if a != action:
			for ev in InputMap.action_get_events(a):
				if ev is InputEventKey and int((ev as InputEventKey).physical_keycode) == t:
					touches[a] = avant
	touches[action] = t
	appliquer_touches()


static func touches_d_origine() -> void:
	touches = {}
	appliquer_touches()


## Le nom d'une touche tel qu'il est écrit sur le clavier du joueur (« Z » en AZERTY pour avancer).
static func nom_touche(action: String) -> String:
	var t := touche(action)
	if t == 0:
		return "—"
	var noms := {KEY_SPACE: "Espace", KEY_SHIFT: "Maj", KEY_CTRL: "Ctrl", KEY_TAB: "Tab", KEY_ALT: "Alt", KEY_ENTER: "Entrée"}
	if noms.has(t):
		return noms[t]
	var ici := t
	if DisplayServer.get_name() != "headless":
		var vue := int(DisplayServer.keyboard_get_keycode_from_physical(t as Key))
		if vue != 0:
			ici = vue
	return OS.get_keycode_string(ici as Key)


## Ce que montre le cartouche d'une invite écrite « [E] ».
static func cartouche(lettre: String) -> String:
	return nom_touche(INVITES[lettre]) if INVITES.has(lettre) else lettre
