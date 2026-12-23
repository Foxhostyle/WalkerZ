extends RefCounted
## La population : les habitants, les zombies et les animaux, et l'épidémie qui passe des uns
## aux autres. Tout est fait de données simples que l'hôte fait avancer : les personnages
## proches d'un joueur ont en plus un corps dans le monde (voir actor.gd), les autres vivent
## ici, sans corps. Il n'y a pas d'apparition magique : un zombie est un habitant qui a mal fini,
## ou quelqu'un qui arrive par la route.
##
## Fiche d'un personnage :
##   id, kind ("civil", "zombie", "chien", "chat", ou une bête sauvage : sim/faune.gd), pos, yaw, mode, hp, home (bâtiment ou -1)
##   corps     : vrai si un corps le déplace dans le monde (jamais sauvegardé à vrai)
##   but       : là où il va ; allure : "marche" ou "course"
## Civil :
##   nom, caractere ("casanier", "fuyard", "pillard"), sante ("sain", "incube", "malade", "mort")
##   inf       : secondes avant le stade suivant ; leve : secondes avant de se relever
##   etat      : ce qu'il fait ("maison", "dehors", "retour", "travail", "cache", "part", "pille" ;
##               après la chute : "cherche", "rentre", "suit", "garde", "agresse", voir sim/survivors.gd)
##   poste     : où il se tient chez lui ou au travail (sim/quotidien.gd) ; cap : vers où il regarde ;
##               occupe : secondes avant qu'il change de place ; cause, avec : il discute avec un autre
##   temp      : tempérament, tiré à la naissance ; faim, soif, sac, conf… (sim/survivors.gd)
## Zombie :
##   age       : secondes depuis qu'il s'est relevé (il se dégrade en vieillissant)
##   genre, hp_max, vue, ouie, jambes, rapide : ce qui le distingue des autres (sim/horde.gd)
##   terre     : secondes (réelles) qu'il passe encore à terre avant de se relever
##   appel     : vrai tant qu'il va vers un bruit ou suit un autre mort ; meute : de qui il le tient

const Layout := preload("res://scripts/layout.gd")
const Towns := preload("res://scripts/towns.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Horde := preload("res://scripts/sim/horde.gd")
const Survivors := preload("res://scripts/sim/survivors.gd")
const Faune := preload("res://scripts/sim/faune.gd")
const Quotidien := preload("res://scripts/sim/quotidien.gd")
const Gens := preload("res://scripts/sim/gens.gd")

const KINDS := ["zombie", "civil", "chien", "chat", "chevreuil", "lapin", "rat", "corbeau"]
const MODES := ["idle", "walk", "chase", "attack", "stagger", "dead", "flee", "hide", "sleep", "sick", "sit", "follow", "down", "climb", "fly", "terre", "oeuvre"]

const ZOMBIE_HP := 100.0
const CIVIL_HP := 60.0
const THINK := 15.0            # un civil réfléchit toutes les 15 s de jeu (une demi-seconde réelle)
const SIGHT := 14.0            # distance à laquelle un civil remarque un zombie
const WALK := 1.3
const RUN := 3.6
const FRESH_HOURS := 10.0      # un zombie tout juste relevé court
const OLD_HOURS := 60.0        # après deux jours et demi, il ne fait plus que marcher
const FAST_SPEED := 4.4
const SLOW_SPEED := 1.7
const INITIAL_SICK := 0.2      # part des habitants déjà contaminés par l'eau au début
const CITY_SICK := 0.4         # dans les villes
const CORPSE_DAYS := 2.0       # un zombie abattu finit par disparaître
const GRID_EVERY := 7.5        # la grille des voisins est refaite tous les quarts de seconde réels
const PREY_RANGE := 10.0       # loin des joueurs, un mort remarque un vivant à cette distance
const PACK_RANGE := 16.0       # … et un autre mort qui s'excite
const WANDER_SPEED := 0.9

const PET_HUNGER := 3.6        # points de faim par heure : un repas matin et soir (45 points chacun)
const PET_LEAVES := 18.0       # heures le ventre vide avant qu'il s'en aille
const PET_NAMES := {"chien": ["Rex", "Nouky", "Filou", "Balto", "Mirza"], "chat": ["Moka", "Pacha", "Grisou", "Nina", "Félix"]}
const PRENOMS := ["Marc", "Julie", "Paul", "Nadia", "Luc", "Inès", "Hugo", "Claire", "Rémi", "Léa", "Yann", "Sophie", "Karim", "Anne", "Denis", "Maud"]
const NOMS := ["Garnier", "Morel", "Petit", "Lambert", "Roche", "Faure", "Benali", "Colin", "Masson", "Perrin", "Vidal", "Renard"]

var actors: Dictionary = {}
var next_id := 0
var rng := RandomNumberGenerator.new()
var events: Array = []        # ce qui vient de se passer, à annoncer par l'hôte : [{type, id, ...}]
var annonce_t := 0.0          # instant de l'annonce (les malades du début sont calés dessus)
var graine := 0               # celle de la partie : le tempérament de chacun en découle, sans toucher au hasard commun

var _t := 0.0
var _phase := "normal"
var _arrival := 0.0
var _players: Array = []      # positions des joueurs vivants
var _grille: Dictionary = {}  # qui est où, par cases (sim/horde.gd) : évite de comparer tout le monde à tout le monde
var _grille_t := -INF
var _faune_rng := RandomNumberGenerator.new()   # le hasard des bêtes, à part : la vallée des hommes reste la même
var _vent := Vector2.ZERO    # vers où il souffle : les bêtes sentent
var _faune_dans := {}         # espèce -> secondes de jeu avant qu'une bête manquante revienne
var _vivants: Array = []      # [{pos, bas}] : les joueurs vivants, accroupis ou non (pour les bêtes)
var faune := true             # faux : pas de bêtes sauvages (essais sans habitants, --sans-faune)


# --- Création ---

## Installe les habitants dans les maisons (sauf celle des joueurs). Une partie est déjà
## contaminée par l'eau : ils tomberont malades dans la journée et se relèveront vers l'annonce.
func populate(graine_partie: int, annonce: float) -> void:
	rng.seed = graine_partie
	graine = graine_partie
	_faune_rng.seed = graine_partie ^ 0x0FA0E
	annonce_t = annonce
	actors = {}
	next_id = 0
	for b: Dictionary in Layout.buildings():
		if int(b["id"]) == Layout.PLAYER_HOME:
			continue
		# Deux ou trois par maison, davantage dans un immeuble, ceux qui y travaillent ailleurs.
		var prevus: Array = Layout.residents(b)
		var habitants := rng.randi_range(int(prevus[0]), int(prevus[1]))
		for n in habitants:
			var a := _new_actor("civil", Layout.standing_spot(b, n))
			a["home"] = int(b["id"])
			# Trois au plus sous un même toit : dans un immeuble, chaque palier a sa famille.
			a["logis"] = int(b["id"]) * 8 + n / 3
			a["rang"] = n % 3
			var prenom := rng.randi() % PRENOMS.size()
			while n % 3 > 0 and _porte_ici(PRENOMS[prenom], int(a["logis"]), int(a["id"])):
				prenom = (prenom + 1) % PRENOMS.size()
			a["nom"] = "%s %s" % [PRENOMS[prenom], NOMS[(int(b["id"]) + n / 3 * 5) % NOMS.size()]]
			a["caractere"] = household_plan(int(a["logis"]), graine)
			rng.randi()
			a["etat"] = "maison"
			a["attente"] = rng.randf_range(600.0, 5400.0)
	# Les premiers contaminés. Au moins deux, pour que l'épidémie démarre toujours.
	# Dans les villes, plus peuplées et plus mal servies en eau, c'est pire.
	var par_zone := {}
	for a: Dictionary in of_kind("civil"):
		var zone: String = Layout.building(int(a["home"]))["zone"]
		if not par_zone.has(zone):
			par_zone[zone] = []
		par_zone[zone].append(a)
	for zone: String in par_zone:
		var civils: Array = par_zone[zone]
		var part := INITIAL_SICK if zone == "tilleuls" else CITY_SICK
		var malades := maxi(2, int(round(civils.size() * part)))
		for i in malades:
			var a: Dictionary = civils[rng.randi() % civils.size()]
			if a["sante"] != "sain":
				continue
			a["sante"] = "incube"
			a["inf"] = maxf(600.0, annonce - Clock.START - rng.randf_range(2.0, 10.6) * Clock.HOUR)
			a["mort_dans"] = rng.randf_range(1.5, 7.0) * Clock.HOUR


func _porte_ici(prenom: String, logis: int, sauf: int) -> bool:
	for id in actors:
		var a: Dictionary = actors[id]
		if id != sauf and int(a.get("logis", -1)) == logis and str(a["nom"]).begins_with(prenom + " "):
			return true
	return false


## À l'annonce, une famille décide ensemble : la moitié se terrent, la plupart des autres partent,
## bien peu vont se servir.
static func household_plan(logis: int, graine_partie: int) -> String:
	var n := absi(hash([logis, graine_partie, 5077])) % 100
	return "casanier" if n < 50 else ("fuyard" if n < 91 else "pillard")


## Les bêtes sauvages du premier jour (sim/faune.gd), tirées à part du reste.
func populate_wild(graine_partie: int) -> void:
	if not faune:
		return
	_faune_rng.seed = graine_partie ^ 0x0FA0E
	for e: Dictionary in Faune.plan(graine_partie):
		add_wild(e["kind"], e["pos"])


## Une bête de plus, là (essais, scénarios, naissances).
func add_wild(kind: String, pos: Vector3, gite := Vector3.INF) -> Dictionary:
	var a := _new_actor(kind, pos)
	a["hp"] = float(Faune.spec(kind)["hp"])
	a["gite"] = Vector3(pos.x, 0.0, pos.z) if gite == Vector3.INF else gite
	a["attente"] = _faune_rng.randf_range(0.0, 300.0)
	a["peur"] = 0.0
	return a


func _new_actor(kind: String, pos: Vector3) -> Dictionary:
	var r := _faune_rng if Faune.is_wild(kind) else rng
	var a := {
		"id": next_id, "kind": kind, "pos": Vector3(pos.x, 0.0, pos.z), "yaw": r.randf() * TAU,
		"mode": "idle", "hp": ZOMBIE_HP if kind == "zombie" else CIVIL_HP, "home": -1,
		"corps": false, "but": Vector3(pos.x, 0.0, pos.z), "allure": "marche", "pense": r.randf() * THINK,
	}
	if kind == "civil":
		a.merge({"nom": "", "caractere": "casanier", "sante": "sain", "inf": 0.0, "leve": 0.0,
			"etat": "maison", "attente": 0.0, "fuite": 0.0, "toux": rng.randf_range(600.0, 2400.0), "cri": 0.0})
		# Son tempérament est tiré maintenant, pas le jour où on le rencontre (sans rien prendre
		# au hasard commun : la vallée reste la même d'une version à l'autre).
		Survivors.born(a, graine)
	elif kind == "zombie":
		a.merge({"age": 0.0, "rapide": rng.randf_range(0.85, 1.15)})
		a.merge(Horde.profile(rng, "route"), true)
	actors[next_id] = a
	next_id += 1
	return a


## Un mort de plus, posé là (essais, scénarios). "genre" : "traine", "vif" ou "rampant".
func spawn_zombie(pos: Vector3, age := 0.0, genre := "traine") -> Dictionary:
	var a := _new_actor("zombie", pos)
	a["age"] = age
	# Un mort « ordinaire », toujours le même : solidité et sens moyens, du genre demandé.
	a.merge({"genre": genre, "hp": Horde.HP, "hp_max": Horde.HP, "vue": 1.0, "ouie": 1.0, "rapide": 1.0,
		"jambes": Horde.HP * Horde.LEGS_LIMIT if genre == "rampant" else 0.0}, true)
	events.append({"type": "apparait", "id": a["id"]})
	return a


## Un inconnu arrivé de loin, déjà mort : usé par la route, tiré au sort comme tous les autres.
func spawn_stranger(pos: Vector3, age: float) -> Dictionary:
	var a := _new_actor("zombie", pos)
	a["age"] = age
	events.append({"type": "apparait", "id": a["id"]})
	return a


## Après un chargement : aucun personnage n'a de corps tant que le monde ne lui en donne pas.
func after_load() -> void:
	for id in actors:
		actors[id]["corps"] = false
	# Une sauvegarde d'avant les bêtes sauvages : elles arrivent maintenant.
	_faune_rng.seed = graine ^ 0x0FA0E ^ next_id
	if faune and not actors.values().any(func(a: Dictionary) -> bool: return Faune.is_wild(a["kind"])):
		populate_wild(graine)


## Retire toutes les bêtes sauvages, et n'en fait plus venir.
func no_wild() -> void:
	faune = false
	for id in actors.keys():
		if Faune.is_wild(actors[id]["kind"]):
			actors.erase(id)


# --- Questions ---

func of_kind(kind: String) -> Array:
	var out := []
	for id in actors:
		if actors[id]["kind"] == kind:
			out.append(actors[id])
	return out


func alive_count(kind: String) -> int:
	var n := 0
	for id in actors:
		var a: Dictionary = actors[id]
		if a["kind"] == kind and a["mode"] != "dead":
			n += 1
	return n


func is_alive(id: int) -> bool:
	return actors.has(id) and actors[id]["mode"] != "dead"


## Vitesse de poursuite d'un zombie. La plupart traînent, quelques-uns courent les premières
## heures, certains rampent ; tous ralentissent avec les jours (sim/horde.gd). Une fiche sans
## "genre" (ancienne sauvegarde) garde l'ancienne règle : il court frais, puis ralentit.
static func zombie_speed(a: Dictionary) -> float:
	if a.has("genre"):
		return Horde.speed(a)
	var heures := float(a.get("age", 0.0)) / Clock.HOUR
	var k := clampf((heures - FRESH_HOURS) / (OLD_HOURS - FRESH_HOURS), 0.0, 1.0)
	return lerpf(FAST_SPEED, SLOW_SPEED, k) * float(a.get("rapide", 1.0))


func nearest(kind: String, pos: Vector3, rayon: float, vivant := true) -> Dictionary:
	var best := {}
	var dmin := rayon * rayon
	for id in actors:
		var a: Dictionary = actors[id]
		if a["kind"] != kind or (vivant and a["mode"] == "dead"):
			continue
		var p: Vector3 = a["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length_squared()
		if d < dmin:
			dmin = d
			best = a
	return best


# --- Le temps passe ---

## Fait avancer tout le monde de "dt" secondes de jeu.
## ctx : line_clear (Callable(a, b) -> bool, facultatif), players ([{pos, dead}]).
func step(dt: float, t: float, phase: String, ctx: Dictionary) -> void:
	if phase != _phase:
		_on_phase(phase)
	_t = t
	_phase = phase
	_players = ctx.get("players", [])
	_voit = ctx.get("line_clear", Callable())
	_vivants = []
	var bas: Array = ctx.get("bas", [])
	var vite: Array = ctx.get("vite", [])
	_vent = ctx.get("vent", Vector2.ZERO)
	for i in _players.size():
		_vivants.append({"pos": _players[i], "bas": i < bas.size() and bool(bas[i]), "vite": float(vite[i]) if i < vite.size() else 1.5})
	if absf(t - _grille_t) >= GRID_EVERY:
		_grille_t = t
		_grille = Horde.build_grid(actors)
	for id in actors.keys():
		var a: Dictionary = actors[id]
		match a["kind"]:
			"civil":
				_step_civil(a, dt, ctx)
			"zombie":
				_step_zombie(a, dt, ctx)
			"chien", "chat":
				_step_pet(a, dt, ctx)
			_:
				_step_wild(a, dt)
	_arrivals(dt)
	_wild_arrivals(dt)


func _on_phase(phase: String) -> void:
	if phase == "annonce":
		# Ceux qui étaient malades n'en ont plus pour longtemps ; les autres apprennent la nouvelle.
		for a: Dictionary in of_kind("civil"):
			if a["sante"] == "malade":
				a["inf"] = minf(float(a["inf"]), rng.randf_range(0.1, 2.0) * Clock.HOUR)
			elif a["mode"] != "dead":
				a["pense"] = rng.randf_range(0.0, 600.0)   # ils ne réagissent pas tous à la même seconde
				a["etat"] = "alerte"
				# Ceux d'un même toit se décident en même temps, à quelques minutes près.
				var commun := float(absi(hash([Gens.household(a), graine, 88])) % 1000) / 1000.0
				a["attente"] = commun * 3.0 * Clock.HOUR + rng.randf_range(0.0, 300.0)


# --- Civils ---

func _step_civil(a: Dictionary, dt: float, ctx: Dictionary) -> void:
	if a["mode"] == "dead":
		if float(a["leve"]) > 0.0:
			a["leve"] = float(a["leve"]) - dt
			if float(a["leve"]) <= 0.0:
				_rise(a)
		else:
			_rot(a, dt)    # il ne se relèvera pas : il pourrit, à la même règle qu'un mort abattu
		return
	a["cri"] = maxf(0.0, float(a["cri"]) - dt)
	match a["sante"]:
		"incube":
			a["inf"] = float(a["inf"]) - dt
			if float(a["inf"]) <= 0.0:
				a["sante"] = "malade"
				a["inf"] = float(a.get("mort_dans", rng.randf_range(0.5, 2.0) * Clock.HOUR))
				events.append({"type": "malade", "id": a["id"]})
		"malade":
			a["inf"] = float(a["inf"]) - dt
			a["toux"] = float(a["toux"]) - dt
			if float(a["toux"]) <= 0.0:
				a["toux"] = rng.randf_range(600.0, 2400.0)
				events.append({"type": "toux", "id": a["id"]})
			if float(a["inf"]) <= 0.0:
				if _phase == "normal":
					# Personne ne meurt avant l'annonce : les malades tiennent jusqu'au soir, puis tombent un à un.
					a["inf"] = rng.randf_range(0.1, 1.5) * Clock.HOUR
				else:
					_die(a, rng.randf_range(600.0, 2400.0))
					return
		"sain":
			# Tant que l'eau coule, elle continue de contaminer ceux qui en boivent.
			if _phase == "annonce" and rng.randf() < dt / Clock.HOUR * 0.012:
				a["sante"] = "incube"
				a["inf"] = rng.randf_range(3.0, 9.0) * Clock.HOUR
	for quoi: String in ["parle", "recule"]:
		if float(a.get(quoi, 0.0)) > 0.0:
			a[quoi] = float(a[quoi]) - dt
	a["pense"] = float(a["pense"]) - dt
	if float(a["pense"]) <= 0.0:
		a["pense"] = THINK
		_think_civil(a, ctx)
	if not a["corps"]:
		_move_abstract(a, dt, RUN if a["allure"] == "course" else WALK * Quotidien.pace(int(a["id"])))


func _think_civil(a: Dictionary, ctx: Dictionary) -> void:
	var pos: Vector3 = a["pos"]
	# D'abord le danger : un zombie en vue.
	if a["etat"] == "secourt":
		return    # il court tirer quelqu'un de là : l'hôte le mène (scripts/rencontres.gd)
	var menace := _threat(a, ctx)
	if not menace.is_empty() and _holds(a, menace):
		menace = {}    # terré derrière sa porte : il se tait et ne bouge pas
	if not menace.is_empty() and _fige(a, menace):
		return
	if not menace.is_empty():
		var zpos: Vector3 = menace["pos"]
		if float(a["cri"]) <= 0.0:
			a["cri"] = 120.0
			events.append({"type": "cri", "id": a["id"]})
		a["fuite"] = 90.0
		a["mode"] = "flee"
		a["allure"] = "course"
		var loin := pos - zpos
		loin.y = 0.0
		if loin.length() < 0.1:
			loin = Vector3(1, 0, 0)
		# Là où il allait : il reprendra son chemin, la peur passée. Sans cela, le bout de sa
		# fuite passait pour sa destination (un fuyard « quittait la vallée » à vingt mètres de
		# chez lui, un pillard « pillait » une maison où il n'était pas).
		if not a.has("but_avant"):
			a["but_avant"] = a["but"]
		a["but"] = _clamp_zone(pos + loin.normalized() * 18.0)
		# Sa maison, si elle est plus près de lui que du zombie.
		var home := Layout.building(int(a["home"]))
		if not home.is_empty():
			var seuil := Layout.doorstep(home, 0.0)
			if pos.distance_to(seuil) + 2.0 < zpos.distance_to(seuil):
				a["but"] = Layout.standing_spot(home, int(a["id"]))
		return
	if float(a["fuite"]) > 0.0:
		a["fuite"] = float(a["fuite"]) - THINK
		if float(a["fuite"]) > 0.0:
			return
	if a["etat"] == "agresse":
		return    # il se bat : l'hôte le mène (scripts/habitants.gd)
	if float(a.get("parle", 0.0)) > 0.0 and a["etat"] != "suit":
		a["mode"] = "idle"    # il écoute (scripts/rencontres.gd)
		return
	if float(a.get("cause", 0.0)) > 0.0 and _phase == "normal":
		a["cause"] = float(a["cause"]) - THINK
		a["mode"] = "idle"    # il discute avec quelqu'un (scripts/rencontres.gd)
		return
	if a.has("but_avant"):
		a["but"] = a["but_avant"]
		a.erase("but_avant")
	a["allure"] = "marche"

	if a["sante"] == "malade":
		_go_home(a, "sick")
		return
	match _phase:
		"normal":
			_routine(a)
		_:
			_panic(a)


## Le premier mort qu'il voit debout : une à quatre secondes sans comprendre ; quelques-uns restent
## plantés, quelques autres s'approchent. Vrai tant qu'il en est là.
func _fige(a: Dictionary, z: Dictionary) -> bool:
	if not a["corps"] or _phase != "annonce":
		return false
	if not a.has("vu_mort"):
		a["vu_mort"] = true
		if float(a["fuite"]) > 0.0 or a["etat"] in ["agresse", "suit"]:
			return false
		a["fige"] = Gens.stunned(a) * Gens.REEL
		if Gens.walks_up(a):
			a["fige"] = 5.0 * Gens.REEL
			events.append({"type": "approche", "id": a["id"]})
	if float(a.get("fige", 0.0)) <= 0.0:
		return false
	a["fige"] = float(a["fige"]) - THINK
	var vers: Vector3 = (z["pos"] as Vector3) - (a["pos"] as Vector3)
	vers.y = 0.0
	if float(a["fige"]) <= 0.0 or vers.length() < 1.8:
		a["fige"] = 0.0
		a.erase("cap")
		return false
	if not a.has("but_avant"):
		a["but_avant"] = a["but"]
	a["allure"] = "marche"
	a["cap"] = atan2(-vers.x, -vers.z)
	if Gens.walks_up(a) and vers.length() > 2.4:
		a["mode"] = "walk"
		a["but"] = z["pos"]
	else:
		a["mode"] = "idle"
		a["but"] = a["pos"]
	return true


## Une journée ordinaire : on s'occupe chez soi, on va travailler, on sort faire un tour ou une
## course, on rentre le soir, et au lit. Chacun ses heures (sim/quotidien.gd).
func _routine(a: Dictionary) -> void:
	var h := Clock.hour(_t)
	var id := int(a["id"])
	if float(a.get("enferme", 0.0)) > _t and not Quotidien.asleep(id, h):
		_quitte_poste(a)
		_go_home(a, "idle")    # il a vu tuer quelqu'un : il ne ressort pas de sitôt
		return
	if Quotidien.asleep(id, h):
		_quitte_poste(a)
		_go_home(a, "sleep")
		return
	if a["mode"] == "sleep":
		a["mode"] = "idle"
		a["etat"] = "maison"
		a["attente"] = rng.randf_range(900.0, 5400.0)
	var rentre: bool = Quotidien.evening_in(id, h)
	if rentre and a["etat"] in ["dehors", "pause", "travail"]:
		_quitte_poste(a)
		_go_home(a, "idle")
		a["etat"] = "retour"
	var pos: Vector3 = a["pos"]
	var but: Vector3 = a["but"]
	match a["etat"]:
		"dehors", "retour":
			if _arrived(pos, but):
				if a["etat"] == "dehors" and a.has("travaille") and Quotidien.at_work(id, h):
					a["etat"] = "travail"
				elif a["etat"] == "dehors":
					a["etat"] = "pause"
					a["attente"] = rng.randf_range(120.0, 900.0)
					a["mode"] = "idle"
				else:
					a["etat"] = "maison"
					a["attente"] = rng.randf_range(1200.0, 6000.0)
					a["mode"] = "idle"
			else:
				a["mode"] = "walk"
		"pause":
			a["attente"] = float(a["attente"]) - THINK
			if float(a["attente"]) <= 0.0:
				a["etat"] = "retour"
				_go_home(a, "idle")
				a["etat"] = "retour"
		"travail":
			if Quotidien.at_work(id, h):
				_s_occupe(a, int(a["travaille"]))
			else:
				_quitte_poste(a)
				_go_home(a, "idle")
				a["etat"] = "retour"
		_:
			a["attente"] = float(a["attente"]) - THINK
			if float(a["attente"]) <= 0.0 and not rentre:
				_quitte_poste(a)
				a["etat"] = "dehors"
				a["mode"] = "walk"
				a["but"] = _stroll_point(a)
				a.erase("travaille")
				if Quotidien.at_work(id, h):
					var lieu := Quotidien.work_of(id, int(a["home"]))
					if lieu >= 0:
						a["travaille"] = lieu
						a["but"] = Layout.standing_spot(Layout.building(lieu), id)
			else:
				_s_occupe(a, int(a["home"]))


## Chez soi ou au travail : il choisit une place (le canapé, l'évier, la fenêtre…), y reste un
## moment, puis en change.
func _s_occupe(a: Dictionary, lieu: int) -> void:
	a["occupe"] = float(a.get("occupe", 0.0)) - THINK
	if float(a["occupe"]) <= 0.0 or not a.has("poste"):
		var prises := []
		for autre: Dictionary in Horde.grid_near(_grille, "civil", a["pos"], 16.0):
			if autre.has("poste"):
				prises.append(autre["poste"]["pos"])     # la sienne aussi : il en change
		var p := Quotidien.pick(lieu, prises, rng)
		if p.is_empty():
			a["mode"] = "idle"
			return
		a["poste"] = p
		a["but"] = p["pos"]
		a.erase("cap")
		a["occupe"] = rng.randf_range(500.0, 2400.0) * (1.6 if p["mode"] == "sit" else 1.0)
	var poste: Dictionary = a["poste"]
	a["but"] = poste["pos"]
	if _arrived(a["pos"], poste["pos"]):
		a["mode"] = poste["mode"]
		a["cap"] = float(poste["yaw"])
		if not a["corps"]:
			a["pos"] = poste["pos"]
			a["yaw"] = float(poste["yaw"])
	else:
		a["mode"] = "walk"


func _quitte_poste(a: Dictionary) -> void:
	a.erase("poste")
	a.erase("cap")
	a["occupe"] = 0.0


## Après l'annonce : chacun réagit selon son caractère.
func _panic(a: Dictionary) -> void:
	if a.has("poste"):
		_quitte_poste(a)
	var pos: Vector3 = a["pos"]
	var but: Vector3 = a["but"]
	if a["etat"] == "alerte":
		# Il rentre d'abord chez lui, puis décide.
		a["attente"] = float(a["attente"]) - THINK
		_go_home(a, "idle")
		a["etat"] = "alerte"
		a["allure"] = "course"
		if float(a["attente"]) <= 0.0:
			match a["caractere"]:
				"fuyard":
					a["etat"] = "part"
					a["but"] = Vector3(pos.x + (-150.0 if hash([Gens.household(a), graine]) % 2 == 0 else 150.0), 0.0, rng.randf_range(-2.0, 2.0))    # sa famille part du même côté
					a["depart_x"] = pos.x
					a["mode"] = "flee"
				"pillard":
					_start_loot(a)
				_:
					a["etat"] = "cache"
		return
	match a["etat"]:
		"part":
			a["allure"] = "course"
			a["mode"] = "flee"
			if _arrived(pos, but):
				if _near_player(pos, 40.0):
					a["but"] = Vector3(pos.x + signf(pos.x - float(a.get("depart_x", 0.0)) + 0.01) * 60.0, 0.0, pos.z)
				else:
					events.append({"type": "evacue", "id": a["id"]})
					actors.erase(a["id"])
		"pille":
			if _arrived(pos, but):
				events.append({"type": "pille", "id": a["id"], "building": int(a.get("cible", -1))})
				a["etat"] = "cache"
			else:
				a["mode"] = "walk"
				a["allure"] = "course"
		"cherche":
			# Il va chercher de quoi tenir, là où l'hôte lui a dit qu'il en restait.
			a["mode"] = "walk"
			if _arrived(pos, but):
				a["etat"] = "rentre"
				events.append({"type": "sv_arrive", "id": a["id"], "building": int(a.get("cible", -1))})
		"rentre":
			_go_home(a, "hide")
			if a["etat"] == "maison":
				a["etat"] = "cache"
				events.append({"type": "sv_rentre", "id": a["id"]})
			else:
				a["etat"] = "rentre"
		"suit", "garde", "agresse":
			pass    # l'hôte le mène (scripts/habitants.gd) : il suit quelqu'un, garde un lieu, ou frappe
		_:
			# Terré chez lui. La faim finit par le faire sortir (sim/survivors.gd) ; la nuit, il dort.
			_go_home(a, "sleep" if a.get("dort", false) else "hide")
			a["etat"] = "cache"


func _start_loot(a: Dictionary) -> void:
	var cibles := []
	var home := Layout.building(int(a["home"]))
	for b: Dictionary in Layout.buildings():
		if int(b["id"]) != int(a["home"]) and (home.is_empty() or b["zone"] == home["zone"]):
			cibles.append(b)
	# Les commerces d'abord. On ne force pas la porte du voisin le premier soir.
	var commerces := cibles.filter(func(b: Dictionary) -> bool: return Layout.is_shop(b))
	if not commerces.is_empty():
		cibles = commerces
	if cibles.is_empty():
		a["etat"] = "cache"
		return
	var cible: Dictionary = cibles[rng.randi() % cibles.size()]
	a["etat"] = "pille"
	a["cible"] = int(cible["id"])
	a["but"] = Layout.standing_spot(cible, int(a["id"]))
	a["mode"] = "walk"
	a["attente"] = 0.0


func _go_home(a: Dictionary, mode_arrive: String) -> void:
	var home := Layout.building(int(a["home"]))
	if home.is_empty():
		a["mode"] = mode_arrive
		return
	var spot := Layout.standing_spot(home, int(a["id"]))
	if mode_arrive == "sleep" and not Quotidien.bed_of(int(home["id"]), int(a["id"])).is_empty():
		spot = Quotidien.bed_of(int(home["id"]), int(a["id"]))["pos"]
	a["but"] = spot
	if _arrived(a["pos"], spot):
		a["mode"] = mode_arrive
		a["etat"] = "maison"
	else:
		a["mode"] = "walk"


func _stroll_point(a: Dictionary) -> Vector3:
	# Sur le trottoir, ou devant la porte d'un voisin.
	var home := Layout.building(int(a["home"]))
	var cx: float = (home["c"] as Vector3).x if not home.is_empty() else (a["pos"] as Vector3).x
	if rng.randf() < 0.35:
		# Un commerce du coin : l'épicerie, le bar, la pharmacie… Pas toujours le plus proche.
		var magasin := Layout.nearest_shop(Vector3(cx + rng.randf_range(-45.0, 45.0), 0.0, rng.randf_range(-12.0, 12.0)))
		if not magasin.is_empty() and absf((magasin["c"] as Vector3).x - cx) < 70.0 and int(magasin["id"]) != int(a["home"]):
			return Layout.standing_spot(magasin, int(a["id"]))
	# Le trottoir est plus large en ville.
	var trottoir := 4.6 if home.has("plan") else 3.8
	return Vector3(cx + rng.randf_range(-40.0, 40.0), 0.0, (trottoir if rng.randf() < 0.5 else -trottoir) + rng.randf_range(-0.4, 0.4))


## Le zombie debout le plus proche que ce civil peut voir, ou {}.
func _threat(a: Dictionary, ctx: Dictionary) -> Dictionary:
	var z := _near_fast("zombie", a["pos"], SIGHT)
	if z.is_empty():
		return {}
	var voit: Callable = ctx.get("line_clear", Callable())
	if voit.is_valid() and a["corps"] and z["corps"]:
		var eye := Vector3(0, 1.5, 0)
		if not voit.call(a["pos"] + eye, z["pos"] + eye):
			return {}
	return z


## Un zombie mord ou frappe ce civil.
func hurt_civil(id: int, damage: float) -> void:
	if not actors.has(id):
		return
	var a: Dictionary = actors[id]
	if a["kind"] != "civil" or a["mode"] == "dead":
		return
	a["hp"] = float(a["hp"]) - damage
	events.append({"type": "blesse", "id": id})
	if float(a["hp"]) <= 0.0:
		a["cause_mort"] = "devore"
		_die(a, rng.randf_range(900.0, 3000.0))
	elif a["sante"] == "sain":
		# Mordu mais vivant : il se relèvera plus tard, souvent caché chez lui.
		a["mordu"] = true
		a["sante"] = "incube"
		a["inf"] = rng.randf_range(1.0, 5.0) * Clock.HOUR
		a["mort_dans"] = rng.randf_range(0.5, 2.0) * Clock.HOUR


func _die(a: Dictionary, leve_dans: float) -> void:
	a["mode"] = "dead"
	a["sante"] = "mort"
	a["leve"] = leve_dans
	if not a.has("cause_mort"):
		a["cause_mort"] = "maladie"
	a["corps_hp"] = 40.0
	a["but"] = a["pos"]
	# Ceux qui vivaient avec lui le savent, et le portent.
	var chez := int(a.get("home", -1))
	if chez >= 0:
		for id in actors:
			var b: Dictionary = actors[id]
			if b["kind"] == "civil" and b["mode"] != "dead" and int(b.get("home", -1)) == chez and int(b["id"]) != int(a["id"]):
				if not Gens.kin(a, b):
					continue    # un voisin de palier
				b["deuil"] = _t
				var home := Layout.building(chez)
				b["deuil_de"] = Gens.grief(b, a, not home.is_empty() and Layout.inside(home, a["pos"]))
	events.append({"type": "meurt", "id": a["id"]})


## Un joueur frappe cet habitant. Renvoie vrai s'il en meurt. Sain, il ne se relèvera pas.
func hurt_by_player(id: int, damage: float) -> bool:
	if not actors.has(id):
		return false
	var a: Dictionary = actors[id]
	if a["kind"] != "civil" or a["mode"] == "dead":
		return false
	a["hp"] = float(a["hp"]) - damage
	events.append({"type": "blesse", "id": id})
	if float(a["hp"]) > 0.0:
		return false
	a["cause_mort"] = "coups"
	_die(a, rng.randf_range(600.0, 2400.0) if a["sante"] in ["incube", "malade"] else 0.0)
	return true


## Vrai si cet habitant, terré chez lui, n'a pas à fuir ce mort : il est dedans, l'autre dehors.
func _holds(a: Dictionary, z: Dictionary) -> bool:
	if _phase == "normal" or not a.get("etat", "") in ["cache", "garde", "alerte", "maison"]:
		return false
	var home := Layout.building(int(a.get("home", -1)))
	return not home.is_empty() and Layout.inside(home, a["pos"]) and not Layout.inside(home, z["pos"], -0.2)


## Un corps qui ne se relèvera plus pourrit, quel qu'il soit (mort abattu, habitant achevé,
## joueur mort sans le mal) : au bout de CORPSE_DAYS il disparaît, et l'hôte laisse par terre
## ce qu'il avait sur lui.
func _rot(a: Dictionary, dt: float) -> void:
	a["pourrit"] = float(a.get("pourrit", CORPSE_DAYS * Clock.DAY)) - dt
	if float(a["pourrit"]) <= 0.0:
		events.append({"type": "disparait", "id": a["id"], "pos": a["pos"], "joueur": a.get("joueur", false), "fiche": a})
		actors.erase(a["id"])


## Le mort se relève : même personne, autre chose.
func _rise(a: Dictionary) -> void:
	if _phase == "remede":
		a["leve"] = 0.0   # le remède est dans l'eau : plus personne ne se relève
		return
	a["kind"] = "zombie"
	a["mode"] = "idle"
	a["age"] = 0.0
	# Ce qu'il devient dépend de la façon dont il est mort : la fièvre laisse un corps entier,
	# les morts laissent un corps abîmé, qui rampe souvent.
	a.merge(Horde.profile(rng, a.get("cause_mort", "maladie")), true)
	a["but"] = a["pos"]
	a["pense"] = 0.0
	for id in actors:
		var b: Dictionary = actors[id]
		if b["kind"] == "civil" and int((b.get("deuil_de", {}) as Dictionary).get("id", -1)) == int(a["id"]):
			b["deuil_de"]["releve"] = true
	events.append({"type": "releve", "id": a["id"]})


# --- Zombies ---

func _step_zombie(a: Dictionary, dt: float, ctx: Dictionary) -> void:
	if a["mode"] == "dead":
		_rot(a, dt)
		return
	a["age"] = float(a["age"]) + dt
	# À terre (sonné, jambes fauchées) : il se relève au bout d'un moment, avec ou sans corps.
	if float(a.get("terre", 0.0)) > 0.0:
		a["terre"] = float(a["terre"]) - dt / Clock.SCALE
		if float(a["terre"]) > 0.0:
			a["mode"] = "down"
			return
		a["mode"] = "idle"
		events.append({"type": "debout", "id": a["id"]})
	if a["corps"]:
		return   # son corps dans le monde décide de tout
	# Loin des joueurs : il erre avec les siens, suit ceux qui s'excitent, mord ce qui passe.
	a["pense"] = float(a["pense"]) - dt
	if float(a["pense"]) <= 0.0:
		a["pense"] = 60.0
		_think_zombie(a, ctx)
	_move_abstract(a, dt, zombie_speed(a) if a["mode"] == "chase" else minf(WANDER_SPEED, zombie_speed(a)))


func _think_zombie(a: Dictionary, ctx: Dictionary) -> void:
	var pos: Vector3 = a["pos"]
	var proie := _near_fast("civil", pos, PREY_RANGE * Horde.sight_factor(a))
	if not proie.is_empty() and not proie["corps"]:
		var ppos: Vector3 = proie["pos"]
		a["but"] = ppos
		a["mode"] = "chase"
		a["appel"] = false
		a["meute"] = 0
		# Un vivant enfermé : tant que rien n'est ouvert ou brisé, il faut d'abord enfoncer.
		var ouvert: Callable = ctx.get("ouvert", Callable())
		if ouvert.is_valid():
			var abri := Layout.building_at(ppos)
			if not abri.is_empty() and not Layout.inside(abri, pos) and not ouvert.call(int(abri["id"])):
				a["but"] = Layout.doorstep(abri, 0.6)
				if pos.distance_to(a["but"]) < 3.0:
					events.append({"type": "assiege", "id": a["id"], "building": int(abri["id"])})
				return
		if ppos.distance_to(pos) < 2.5 and rng.randf() < 0.5:
			hurt_civil(int(proie["id"]), 30.0)
		return
	var voisins := Horde.grid_near(_grille, "zombie", pos, Horde.COHESION)
	if a.get("appel", false):
		# Il va vers un bruit, ou suit un autre : arrivé, il traîne là un moment.
		if not _arrived(pos, a["but"]):
			return
		a["appel"] = false
		a["meute"] = 0
	else:
		# Un autre mort s'excite à portée de vue ou d'oreille : il le suit. De proche en proche,
		# mais pas sans fin : au troisième relais, plus personne ne suit.
		var portee := PACK_RANGE * maxf(Horde.sight_factor(a), Horde.hearing_factor(a))
		for v: Dictionary in voisins:
			if v["mode"] != "chase" or int(v["id"]) == int(a["id"]) or int(v.get("meute", 0)) >= 2:
				continue
			var vp: Vector3 = v["pos"]
			if Vector2(vp.x - pos.x, vp.z - pos.z).length() <= portee:
				a["but"] = v["but"]
				a["mode"] = "chase"
				a["appel"] = true
				a["meute"] = int(v.get("meute", 0)) + 1
				return
	if a["mode"] == "chase" and not _arrived(pos, a["but"]):
		return
	if _arrived(pos, a["but"]) or a["mode"] != "walk":
		a["mode"] = "walk"
		a["but"] = _clamp_zone(Horde.wander_goal(a, voisins, int(_t / Clock.DAY), rng))


## Le personnage debout de ce genre le plus proche, par la grille (pendant un pas de simulation).
func _near_fast(kind: String, pos: Vector3, rayon: float) -> Dictionary:
	var best := {}
	var dmin := rayon * rayon
	for a: Dictionary in Horde.grid_near(_grille, kind, pos, rayon):
		if a["mode"] == "dead" or a["kind"] != kind:
			continue
		var p: Vector3 = a["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length_squared()
		if d < dmin:
			dmin = d
			best = a
	return best


## Un bruit attire les zombies sans corps (ceux qui en ont un l'entendent par eux-mêmes).
## Chacun a son oreille : certains l'entendent d'un peu plus loin, d'autres pas du tout.
## "piece" : le bâtiment d'où il vient ; dehors on ne l'entend que jusqu'à "dehors" mètres.
func hear(pos: Vector3, rayon: float, piece := {}, dehors := INF) -> void:
	for a: Dictionary in of_kind("zombie"):
		if a["mode"] in ["dead", "down"] or a["corps"]:
			continue
		var p: Vector3 = a["pos"]
		var d := p.distance_to(pos) / maxf(0.01, Horde.hearing_factor(a))
		if d <= minf(rayon, dehors) or (d <= rayon and not piece.is_empty() and Layout.inside(piece, p)):
			a["but"] = Vector3(pos.x, 0.0, pos.z)
			a["mode"] = "chase"
			a["appel"] = true
			a["meute"] = 0


## Un zombie reçoit un coup. Renvoie vrai s'il en meurt.
func hurt_zombie(id: int, damage: float) -> bool:
	if not actors.has(id):
		return false
	var a: Dictionary = actors[id]
	if a["mode"] == "dead":
		return false
	a["hp"] = float(a["hp"]) - damage
	if float(a["hp"]) > 0.0:
		return false
	a["mode"] = "dead"
	a["terre"] = 0.0
	a["pourrit"] = CORPSE_DAYS * Clock.DAY
	return true


## Un mort renversé reste à terre ce temps-là (secondes).
func knock_down(id: int, secondes: float) -> void:
	if actors.has(id) and actors[id]["mode"] != "dead":
		actors[id]["terre"] = maxf(float(actors[id].get("terre", 0.0)), secondes)
		actors[id]["mode"] = "down"


## Un zombie reçoit un coup porté à un endroit précis ("tete", "torse", "jambes", "sol").
## Renvoie ce que Horde.hit en dit : {degats, mort, tombe, rampant}.
func hit_zombie(id: int, zone: String, damage: float) -> Dictionary:
	if not actors.has(id) or actors[id]["mode"] == "dead":
		return {"degats": 0.0, "mort": false, "tombe": 0.0, "rampant": false}
	var a: Dictionary = actors[id]
	var r: Dictionary = Horde.hit(a, zone, damage, rng)
	if r["mort"]:
		a["mode"] = "dead"
		a["terre"] = 0.0
		a["pourrit"] = CORPSE_DAYS * Clock.DAY
	elif float(r["tombe"]) > 0.0:
		a["terre"] = maxf(float(a.get("terre", 0.0)), float(r["tombe"]))
		a["mode"] = "down"
	return r


## Frapper un mort avant qu'il ne se relève : il ne se relèvera pas.
func hurt_corpse(id: int, damage: float) -> bool:
	if not actors.has(id):
		return false
	var a: Dictionary = actors[id]
	if a["kind"] != "civil" or a["mode"] != "dead" or float(a["leve"]) <= 0.0:
		return false
	a["corps_hp"] = float(a.get("corps_hp", 40.0)) - damage
	if float(a["corps_hp"]) <= 0.0:
		a["leve"] = 0.0
		events.append({"type": "acheve", "id": id})
		return true
	return false


# --- Animaux de compagnie ---

## Un chien ou un chat arrive dans la vie d'un joueur.
func add_pet(kind: String, maitre: String, pos: Vector3) -> Dictionary:
	var a := _new_actor(kind, pos)
	a.merge({"maitre": maitre, "faim": 80.0, "peur": 0.0, "etat": "suit", "voix": 0.0, "jeune": 0.0,
		"nom": PET_NAMES[kind][rng.randi() % PET_NAMES[kind].size()]})
	a["hp"] = 40.0
	return a


func pet_of(maitre: String) -> Dictionary:
	for id in actors:
		var a: Dictionary = actors[id]
		if a.get("maitre", "") == maitre and a["mode"] != "dead":
			return a
	return {}


## ctx.owners : {pseudo: position} des maîtres vivants et présents.
func _step_pet(a: Dictionary, dt: float, ctx: Dictionary) -> void:
	if a["mode"] == "dead":
		return
	var pos: Vector3 = a["pos"]
	var chien: bool = a["kind"] == "chien"
	a["faim"] = maxf(0.0, float(a["faim"]) - dt / Clock.HOUR * PET_HUNGER)
	a["voix"] = maxf(0.0, float(a["voix"]) - dt)
	# La peur : un mort tout près (le chien le sent à travers les murs, avant vous).
	var z := nearest("zombie", pos, 16.0 if chien else 9.0)
	if not z.is_empty():
		var d := (z["pos"] as Vector3).distance_to(pos)
		var sang_froid := float((ctx.get("calme", {}) as Dictionary).get(a["maitre"], 1.0))
		a["peur"] = minf(100.0, float(a["peur"]) + dt / 60.0 * (8.0 if d > 8.0 else 30.0) * sang_froid)
	else:
		a["peur"] = maxf(0.0, float(a["peur"]) - dt / 60.0 * 2.0)
	var peur: float = a["peur"]
	if float(a["voix"]) <= 0.0:
		if peur > 55.0:
			a["voix"] = rng.randf_range(120.0, 300.0)
			events.append({"type": "aboie" if chien else "miaule", "id": a["id"]})
		elif peur > 15.0 and chien and not z.is_empty():
			a["voix"] = rng.randf_range(300.0, 600.0)
			events.append({"type": "grogne", "id": a["id"]})
		elif float(a["faim"]) < 20.0:
			a["voix"] = rng.randf_range(600.0, 1500.0)
			events.append({"type": "reclame", "id": a["id"]})
	# La faim : trop longtemps le ventre vide, il part chercher ailleurs.
	if float(a["faim"]) <= 0.0:
		a["jeune"] = float(a["jeune"]) + dt
		if float(a["jeune"]) > PET_LEAVES * Clock.HOUR:
			events.append({"type": "animal_parti", "id": a["id"], "maitre": a["maitre"]})
			actors.erase(a["id"])
			return
	else:
		a["jeune"] = 0.0
	# Où il va.
	var owners: Dictionary = ctx.get("owners", {})
	if not chien and peur > 55.0:
		a["mode"] = "hide"       # le chat se terre là où il est
	elif a["etat"] == "reste" or not owners.has(a["maitre"]):
		a["mode"] = "sit"
	else:
		var m: Vector3 = owners[a["maitre"]]
		var d := Vector2(m.x - pos.x, m.z - pos.z).length()
		if d > (2.5 if chien else 4.0):
			a["but"] = Vector3(m.x, 0.0, m.z)
			a["mode"] = "follow"
			a["allure"] = "course" if d > 7.0 else "marche"
		else:
			a["mode"] = "sit"
		if d > 60.0:
			a["pos"] = Vector3(m.x - 1.0, 0.0, m.z)   # il finit toujours par vous retrouver
	if not a["corps"]:
		_move_abstract(a, dt, 5.0 if a["allure"] == "course" else 1.6)


func calm_pet(id: int) -> void:
	if actors.has(id) and actors[id].has("peur"):
		actors[id]["peur"] = maxf(0.0, float(actors[id]["peur"]) - 60.0)
		actors[id]["voix"] = 400.0


func feed_pet(id: int, amount: float) -> void:
	if actors.has(id) and actors[id].has("faim"):
		actors[id]["faim"] = minf(100.0, float(actors[id]["faim"]) + amount)
		actors[id]["peur"] = maxf(0.0, float(actors[id]["peur"]) - 15.0)


## Une explosion, un coup de feu : tous les animaux proches prennent peur.
func scare(pos: Vector3, rayon: float) -> void:
	for id in actors:
		var a: Dictionary = actors[id]
		if a.has("peur") and (a["pos"] as Vector3).distance_to(pos) < rayon:
			a["peur"] = minf(100.0, float(a["peur"]) + 70.0)
			a["voix"] = 0.0
			if Faune.is_wild(a["kind"]):
				a["effroi"] = Vector3(pos.x, 0.0, pos.z)
				a["pense"] = 0.0


# --- Bêtes sauvages (règles dans sim/faune.gd) ---

func _step_wild(a: Dictionary, dt: float) -> void:
	if a["mode"] == "dead":
		return
	if Faune.bleed(a, dt):
		a["mode"] = "dead"
		events.append({"type": "bete_morte", "id": a["id"]})
		return
	a["pense"] = float(a["pense"]) - dt
	if float(a["pense"]) <= 0.0:
		var pos: Vector3 = a["pos"]
		var pres := _near_player(pos, Faune.PRES)
		a["pense"] = (Faune.PENSE_PRES if pres else Faune.PENSE_LOIN) * _faune_rng.randf_range(0.8, 1.2)
		var morts := []
		var pm := float(Faune.spec(a["kind"])["morts"])
		if pm > 0.0 and pres:
			for z: Dictionary in Horde.grid_near(_grille, "zombie", pos, pm):
				morts.append(z["pos"])
		var menace := Faune.threat(a, _vivants, morts, _vent) if pres else {}
		var avant: String = a["mode"]
		if Faune.decide(a, menace, _faune_rng, Faune.PENSE_PRES if pres else Faune.PENSE_LOIN, Clock.hour(_t)) == "fuit":
			events.append({"type": "fuit", "id": a["id"]})
		elif a["mode"] == "fly" and avant != "fly":
			events.append({"type": "envol", "id": a["id"]})
	var v := Faune.speed(a)
	if v <= 0.0:
		return
	var pos: Vector3 = a["pos"]
	var but: Vector3 = a["but"]
	var to := Vector3(but.x - pos.x, 0.0, but.z - pos.z)
	var dist := to.length()
	if dist < 0.05:
		return
	var dir := to / dist
	# Dans les bois, elle contourne les troncs (sauf en vol) ; loin des joueurs, on ne regarde pas.
	if a["mode"] != "fly" and a["kind"] != "rat" and _near_player(pos, 60.0):
		dir = Forest.steer(pos, dir, 0.25)
		if dir.length_squared() < 0.0001:
			dir = to / dist
	var pas := minf(dist, v * dt / Clock.SCALE)
	a["pos"] = pos + dir * pas
	a["yaw"] = atan2(-dir.x, -dir.z)
	if float(a.get("saigne", 0.0)) > 0.0 and a["mode"] != "fly":
		a["trace"] = float(a.get("trace", 0.0)) + pas
		if float(a["trace"]) >= Faune.GOUTTE and _near_player(pos, Faune.PRES):
			a["trace"] = 0.0
			events.append({"type": "goutte", "id": a["id"], "pos": a["pos"]})


## Une bête touchée : rend vrai si elle en meurt. Blessée, elle détale loin de « de ».
func hurt_wild(id: int, degats: float, de: Vector3) -> bool:
	var a: Dictionary = actors.get(id, {})
	if a.is_empty() or not Faune.is_wild(a["kind"]) or a["mode"] == "dead":
		return false
	a["hp"] = float(a["hp"]) - degats
	if float(a["hp"]) <= 0.0:
		a["mode"] = "dead"
		return true
	a["peur"] = 100.0
	a["saigne"] = float(a.get("saigne", 0.0)) + degats * Faune.SAIGNE
	a["effroi"] = Vector3(de.x, 0.0, de.z)
	a["pense"] = 0.0
	events.append({"type": "blesse", "id": id})
	return false


## Retire une bête morte : elle devient un objet posé (l'hôte s'en charge).
func remove(id: int) -> void:
	actors.erase(id)


## Quand une espèce manque (chassée, partie), une autre bête arrive, loin des joueurs.
func _wild_arrivals(dt: float) -> void:
	if _players.is_empty() or not faune:
		return
	for kind: String in Faune.KINDS:
		_faune_dans[kind] = float(_faune_dans.get(kind, Faune.renouvelle(kind) * Clock.HOUR)) - dt
		if float(_faune_dans[kind]) > 0.0:
			continue
		_faune_dans[kind] = Faune.renouvelle(kind) * Clock.HOUR * _faune_rng.randf_range(0.7, 1.3)
		var jours := maxf(0.0, (_t - annonce_t) / Clock.DAY) if _phase != "normal" else 0.0
		var corps := []
		if kind == "corbeau":
			for id in actors:
				var c: Dictionary = actors[id]
				if c["mode"] == "dead" and c["kind"] in ["zombie", "civil"] and Layout.building_at(c["pos"]).is_empty():
					corps.append(c["pos"])
		if alive_count(kind) >= Faune.target(kind, jours, corps.size()):
			continue
		var p := Vector3.INF
		var gite := Vector3.INF
		match kind:
			"rat":
				p = Faune.rat_spot(_faune_rng, _players)
			"corbeau":
				if not corps.is_empty():
					gite = corps[_faune_rng.randi() % corps.size()]
					if not _near_player(gite, Faune.LOIN_DES_JOUEURS * 0.6):
						p = gite + Vector3(_faune_rng.randf_range(-2.0, 2.0), 0.0, _faune_rng.randf_range(-2.0, 2.0))
				else:
					p = Faune.forest_spot(_faune_rng, _players)
			_:
				p = Faune.forest_spot(_faune_rng, _players)
		if p != Vector3.INF:
			add_wild(kind, p, gite)


# --- Arrivées par la route ---

## Pendant la panique, des inconnus traversent la rue en courant. Plus tard, des morts arrivent.
var _voit: Callable               # la vue de l'hôte entre deux points, s'il y en a une

## Où quelqu'un peut entrer en scène le long de la route sans surgir sous les yeux de personne :
## assez loin de tous les joueurs et caché d'eux, sinon là où l'on ne distingue plus rien.
func _unseen_x(pres: Vector3, sens: float) -> float:
	for d: float in [rng.randf_range(58.0, 70.0), 85.0, 100.0, 120.0, 145.0]:
		var x := clampf(pres.x + sens * d, -Layout.WORLD_X, Layout.WORLD_X)
		var libre := true
		for p: Vector3 in _players:
			var loin := Vector2(p.x - x, p.z).length()
			if loin < 55.0 or (loin < 115.0 and _voit.is_valid() and _voit.call(p + Vector3(0, 1.6, 0), Vector3(x, 1.2, 0.0))):
				libre = false
				break
		if libre:
			return x
	return INF


func _arrivals(dt: float) -> void:
	_arrival -= dt
	if _arrival > 0.0:
		return
	if _players.is_empty():
		_arrival = 600.0
		return
	# Toujours hors de vue, le long de la route, vers l'un des joueurs.
	var pres: Vector3 = _players[rng.randi() % _players.size()]
	var sens := -1.0 if rng.randf() < 0.5 else 1.0
	var cote := _unseen_x(pres, sens)
	if cote == INF:
		cote = _unseen_x(pres, -sens)
	if cote == INF:
		_arrival = 300.0    # on les verrait surgir : plus tard
		return
	sens = signf(cote - pres.x) if cote != pres.x else sens
	match _phase:
		"annonce":
			_arrival = rng.randf_range(0.3, 1.2) * Clock.HOUR
			var a := _new_actor("civil", Vector3(cote, 0.0, rng.randf_range(-2.0, 2.0)))
			a["nom"] = "%s %s" % [PRENOMS[rng.randi() % PRENOMS.size()], NOMS[rng.randi() % NOMS.size()]]
			a["caractere"] = "fuyard"
			a["etat"] = "part"
			a["mode"] = "flee"
			a["allure"] = "course"
			a["but"] = Vector3(pres.x - sens * 90.0, 0.0, rng.randf_range(-2.0, 2.0))
			a["depart_x"] = cote
			if rng.randf() < 0.3:
				a["sante"] = "incube"
				a["inf"] = rng.randf_range(0.1, 1.5) * Clock.HOUR
				a["mort_dans"] = rng.randf_range(0.2, 1.0) * Clock.HOUR
			events.append({"type": "apparait", "id": a["id"]})
		"survie":
			var jours := maxf(0.0, (_t - annonce_t) / Clock.DAY)
			_arrival = rng.randf_range(1.0, 3.0) * Clock.HOUR / (1.0 + jours * 0.25)
			if _count_near("zombie", pres, 90.0) < 10 + int(jours * 2.0):
				# Qui se cache en forêt n'y est pas seul : les morts y errent aussi.
				var bois := pres.z if Forest.in_forest(pres) else 0.0
				for i in rng.randi_range(1, 2 + int(jours * 0.5)):
					var z := spawn_stranger(_clamp_zone(Vector3(cote, 0.0, bois + rng.randf_range(-12.0, 12.0))), rng.randf_range(12.0, 70.0) * Clock.HOUR)
					z["mode"] = "walk"
					z["but"] = _clamp_zone(Vector3(pres.x + rng.randf_range(-30.0, 30.0), 0.0, bois + rng.randf_range(-12.0, 12.0)))
		_:
			_arrival = Clock.HOUR


# --- Outils ---

func _move_abstract(a: Dictionary, dt: float, speed: float) -> void:
	if a["mode"] in ["idle", "sleep", "hide", "sick", "sit", "oeuvre", "terre", "dead", "attack", "stagger", "down", "climb"]:
		return
	var pos: Vector3 = a["pos"]
	var but: Vector3 = a["but"]
	var to := Vector3(but.x - pos.x, 0.0, but.z - pos.z)
	var dist := to.length()
	if dist < 0.05:
		return
	var pas := minf(dist, speed * dt / Clock.SCALE)
	a["pos"] = pos + to / dist * pas
	a["yaw"] = atan2(-to.x, -to.z)


static func _arrived(pos: Vector3, but: Vector3) -> bool:
	return Vector2(pos.x - but.x, pos.z - but.z).length() < 0.7


## Garde un but dans la vallée. Entre les lieux habités, on peut errer jusqu'au fond de la forêt.
static func _clamp_zone(p: Vector3) -> Vector3:
	var fond := Forest.LIMIT_Z - 6.0 if Forest.in_forest(p) else (Towns.PROFONDEUR - 2.0 if absf(p.x) > 430.0 else 30.0)
	return Vector3(clampf(p.x, -Layout.WORLD_X, Layout.WORLD_X), 0.0, clampf(p.z, -fond, fond))


func _near_player(pos: Vector3, rayon: float) -> bool:
	for p: Vector3 in _players:
		if absf(p.x - pos.x) < rayon and absf(p.z - pos.z) < rayon:
			return true
	return false


func _count_near(kind: String, pos: Vector3, rayon: float) -> int:
	var n := 0
	for id in actors:
		var a: Dictionary = actors[id]
		if a["kind"] == kind and a["mode"] != "dead" and absf((a["pos"] as Vector3).x - pos.x) < rayon:
			n += 1
	return n
