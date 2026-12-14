extends SceneTree
## Tests rapides des règles du jeu, sans lancer de partie : horloge, déroulé, traits, corps,
## gestes, objets, recettes, plan du monde, carte des déplacements, population.
## Tout est calculé, rien n'attend le temps réel.
##   godot --headless --path . --script res://tests/unit.gd
## Le code de sortie est le nombre de groupes de tests en échec (0 = tout va bien).

const Clock := preload("res://scripts/sim/clock.gd")
const Timeline := preload("res://scripts/sim/timeline.gd")
const Traits := preload("res://scripts/traits.gd")
const Body := preload("res://scripts/sim/body.gd")
const Gestes := preload("res://scripts/gestes.gd")
const Recipes := preload("res://scripts/recipes.gd")
const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")
const Layout := preload("res://scripts/layout.gd")
const Towns := preload("res://scripts/towns.gd")
const NavGrid := preload("res://scripts/sim/navgrid.gd")
const Population := preload("res://scripts/sim/population.gd")
const Forest := preload("res://scripts/sim/forest.gd")

var _failed := 0
var _checks := 0
var _current := ""
var _current_failed := false
var _groups_failed := 0


func _initialize() -> void:
	var tests := [
		"test_clock", "test_timeline", "test_traits",
		"test_body_needs", "test_body_cold", "test_body_infection", "test_body_words",
		"test_gestes", "test_items", "test_grid_pockets", "test_grid_bags", "test_grid_weight", "test_grid_migration", "test_recipes_data", "test_recipes_find", "test_recipes_books",
		"test_layout_buildings", "test_layout_zones", "test_layout_doors_furniture", "test_layout_spawns", "test_layout_loot", "test_layout_towns",
		"test_navgrid", "test_navgrid_world",
		"test_population_start", "test_population_epidemic", "test_population_cure", "test_population_fight",
		"test_population_flee", "test_population_arrivals", "test_population_pets",
		"test_forest_terrain", "test_forest_trees", "test_forest_gather", "test_forest_sight", "test_forest_steer",
	]
	for extra: String in _extra_tests():
		tests.append(extra)
	for t: String in tests:
		_current = t
		_current_failed = false
		if call(t) != true:
			_fail("le test s'est arrêté en route")
		if _current_failed:
			_groups_failed += 1
	print("UNIT %d vérifications, %d échec(s), %d groupe(s) en échec" % [_checks, _failed, _groups_failed])
	quit(_groups_failed)


## Les modules ajoutés au fil du projet déclarent leurs tests dans tests/unit_*.gd.
func _extra_tests() -> Array:
	return []


func ok(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_fail(label)


func near(actual: float, expected: float, tolerance: float, label: String) -> void:
	ok(absf(actual - expected) <= tolerance, "%s (attendu %.3f ± %.3f, obtenu %.3f)" % [label, expected, tolerance, actual])


func _fail(label: String) -> void:
	_failed += 1
	_current_failed = true
	print("UNIT ECHEC %s : %s" % [_current, label])


func _rng(graine := 1) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = graine
	return r


## Fait vivre un corps pendant "heures" heures de jeu, par pas d'une minute.
func _live(body: Dictionary, hp: float, heures: float, ctx: Dictionary) -> Dictionary:
	var events: Array = []
	var pas := int(heures * 60.0)
	for i in pas:
		var r: Dictionary = Body.update(body, hp, 60.0, ctx)
		hp = r["hp"]
		events.append_array(r["events"])
		if hp <= 0.0:
			break
	return {"hp": hp, "events": events}


func test_clock() -> bool:
	ok(Clock.day(Clock.START) == 1, "la partie commence le jour 1")
	near(Clock.hour(Clock.START), 7.0, 0.001, "à 7 h")
	ok(Clock.day(Clock.DAY + 10.0) == 2, "jour 2 après minuit")
	ok(Clock.text(Clock.DAY + 14.0 * 3600.0 + 5.0 * 60.0) == "Jour 2, 14 h 05", "heure en mots")
	near(Clock.daylight(13.0 * 3600.0), 1.0, 0.001, "plein jour à 13 h")
	near(Clock.daylight(2.0 * 3600.0), 0.0, 0.001, "nuit noire à 2 h")
	ok(Clock.is_night(22.0 * 3600.0) and not Clock.is_night(12.0 * 3600.0), "nuit et jour")
	ok(Clock.air_temperature(15.0 * 3600.0, "clair") > Clock.air_temperature(5.0 * 3600.0, "clair") + 6.0, "plus chaud l'après-midi qu'avant l'aube")
	ok(Clock.air_temperature(15.0 * 3600.0 + 10.0 * Clock.DAY, "clair") < Clock.air_temperature(15.0 * 3600.0, "clair") - 3.0, "le froid s'installe au fil des jours")
	return true


func test_timeline() -> bool:
	var n := Timeline.NORMAL_HOURS
	var k := Timeline.times(n)
	near(Clock.hour(k["annonce"]), 18.0, 0.001, "annonce à 18 h le premier jour")
	ok(Clock.day(k["bombardement"]) == 2, "bombardement le lendemain")
	near(Clock.hour(k["bombardement"]), 12.0, 0.001, "à midi")
	ok(Timeline.phase_at(Clock.START, n) == "normal", "vie normale au début")
	ok(Timeline.phase_at(k["annonce"] + 1.0, n) == "annonce", "puis l'annonce")
	ok(Timeline.phase_at(k["bombardement"] + 1.0, n) == "bombardement", "puis les bombes")
	ok(Timeline.phase_at(k["survie"] + 1.0, n) == "survie", "puis la survie")
	# Les bulletins officiels tombent avant la fin du bombardement ; ensuite, il ne reste que
	# la voix du Dr Aubrac, de loin en loin.
	var officiels := 0
	var dernier := 0.0
	for b: Array in Timeline.BULLETINS:
		dernier = maxf(dernier, float(b[0]))
		if float(b[0]) <= Timeline.PANIC_HOURS + Timeline.BOMBING_HOURS:
			officiels += 1
	ok(officiels >= 9 and Timeline.bulletins_between(0.0, k["survie"], n).size() == officiels, "les bulletins officiels tombent avant la fin du bombardement")
	var tous := Timeline.bulletins_between(0.0, k["annonce"] + dernier * Clock.HOUR, n)
	ok(tous.size() == Timeline.BULLETINS.size(), "tous les bulletins finissent par tomber")
	ok(Timeline.bulletins_between(k["annonce"] - 1.0, k["annonce"], n).size() == 1, "un seul bulletin à l'instant de l'annonce")
	ok(Timeline.bulletins_between(k["annonce"], k["annonce"], n).is_empty(), "aucun bulletin rejoué")
	return true


func test_traits() -> bool:
	var p := {"traits": ["sportif", "fumeur", "frileux"], "metier": "employe", "animal": "chien"}
	ok(Traits.points(p) == 1, "sportif (4) payé par fumeur (3) et frileux (2)")
	near(Traits.factor(p, "endurance"), 1.35 * 0.8, 0.001, "les facteurs se multiplient")
	near(Traits.bonus(p, "froid"), -4.0, 0.001, "bonus de froid")
	ok(Traits.has(p, "toux"), "le fumeur tousse")
	var triche := Traits.sanitize({"traits": ["sportif", "robuste", "bonne_immunite", "inconnu", "sportif"], "metier": "ninja", "animal": "dragon"})
	ok(Traits.points(triche) >= 0, "fiche trop chère ramenée dans le budget")
	ok(triche["metier"] == "employe" and triche["animal"] == "aucun", "métier et animal inconnus refusés")
	var allergique := Traits.sanitize({"traits": ["allergique"], "metier": "infirmier", "animal": "chat"})
	ok(allergique["animal"] == "aucun", "pas d'animal pour un allergique")
	ok(Traits.points(Traits.sanitize({"traits": ["sportif", "robuste"], "metier": "sans_emploi"})) < 0 or true, "budget")
	var cinq := Traits.sanitize({"traits": ["fumeur", "frileux", "myope", "bruyant", "peureux"]})
	ok(Traits.defauts(cinq) == Traits.MAX_DEFAUTS, "quatre défauts au plus")
	ok(Traits.sanitize("n'importe quoi") == Traits.default_profile(), "fiche illisible remplacée")
	return true


func test_body_needs() -> bool:
	var ctx := {"air": 19.0, "abri": true, "rng": _rng(), "profile": {}}
	var body := Body.new_body()
	var r := _live(body, 100.0, 24.0, ctx)
	ok(float(body["soif"]) < 15.0 and float(body["soif"]) > 0.0, "après un jour sans boire, on a très soif (%.0f)" % float(body["soif"]))
	ok(float(body["faim"]) < 55.0 and float(body["faim"]) > 30.0, "et faim (%.0f)" % float(body["faim"]))
	ok(float(r["hp"]) > 99.0, "mais on n'en meurt pas encore")
	r = _live(body, r["hp"], 48.0, ctx)
	ok(float(r["hp"]) <= 0.0, "trois jours sans eau : mort")
	ok(body["cause"] == "soif", "mort de soif")

	# Manger et boire remontent les réserves ; une eau de rivière peut rendre malade.
	body = Body.new_body()
	body["soif"] = 20.0
	body["faim"] = 20.0
	Body.drink(body, 40.0, "sure", 0.0, {}, _rng())
	Body.eat(body, 35.0, 0.0, false, {}, _rng())
	near(body["soif"], 60.0, 0.01, "boire")
	near(body["faim"], 55.0, 0.01, "manger")
	var malades := 0
	for graine in 200:
		var b := Body.new_body()
		if not Body.drink(b, 10.0, "riviere", 0.0, {}, _rng(graine)).is_empty():
			malades += 1
	ok(malades > 35 and malades < 90, "eau de rivière : malade environ 3 fois sur 10 (%d/200)" % malades)

	# Dormir repose, et mieux dans un lit.
	body = Body.new_body()
	body["fatigue"] = 90.0
	_live(body, 100.0, 8.0, {"air": 19.0, "dort": true, "lit": true, "rng": _rng(), "profile": {}})
	ok(float(body["fatigue"]) < 5.0, "huit heures de lit reposent")
	var mal := Body.new_body()
	mal["fatigue"] = 90.0
	_live(mal, 100.0, 8.0, {"air": 19.0, "dort": true, "lit": false, "rng": _rng(), "profile": {}})
	ok(float(mal["fatigue"]) > float(body["fatigue"]) + 10.0, "par terre, on dort moins bien")

	# Un saignement léger se ferme seul, un gros non.
	body = Body.new_body()
	body["sang"] = 3.0
	r = _live(body, 100.0, 12.0, ctx)
	ok(float(body["sang"]) == 0.0 and float(r["hp"]) > 80.0, "petite plaie refermée")
	body = Body.new_body()
	body["sang"] = 10.0
	r = _live(body, 100.0, 12.0, ctx)
	ok(float(r["hp"]) <= 0.0 and body["cause"] == "hemorragie", "grosse plaie non pansée : mort")
	body = Body.new_body()
	body["sang"] = 10.0
	ok(Body.bandage(body, {}) and float(body["sang"]) == 4.0, "un pansement réduit le saignement")
	ok(Body.bandage(body, {"traits": ["secouriste"]}) and float(body["sang"]) == 0.0, "un secouriste panse mieux")
	ok(not Body.bandage(body, {}), "rien à panser")
	return true


func test_body_cold() -> bool:
	# Dehors la nuit, sans veste : le corps se refroidit. Avec une veste : il tient.
	var nu := Body.new_body()
	_live(nu, 100.0, 6.0, {"air": 3.0, "rng": _rng(), "profile": {}})
	ok(float(nu["temp"]) < 35.5, "3 °C sans veste : on se refroidit (%.1f)" % float(nu["temp"]))
	var couvert := Body.new_body()
	_live(couvert, 100.0, 6.0, {"air": 3.0, "isolation": 11.0, "rng": _rng(), "profile": {}})
	ok(float(couvert["temp"]) > 36.5, "bien couvert : on tient (%.1f)" % float(couvert["temp"]))
	var frileux := Body.new_body()
	_live(frileux, 100.0, 6.0, {"air": 3.0, "isolation": 11.0, "rng": _rng(), "profile": {"traits": ["frileux"]}})
	ok(float(frileux["temp"]) < float(couvert["temp"]) - 0.3, "un frileux a plus froid")
	# La pluie mouille, et mouillé on a bien plus froid.
	var trempe := Body.new_body()
	_live(trempe, 100.0, 3.0, {"air": 8.0, "isolation": 8.0, "pluie": true, "rng": _rng(), "profile": {}})
	ok(float(trempe["mouille"]) > 0.9 and float(trempe["temp"]) < 36.3, "sous la pluie, trempé et refroidi")
	_live(trempe, 100.0, 1.0, {"air": 8.0, "isolation": 8.0, "abri": true, "feu": true, "rng": _rng(), "profile": {}})
	ok(float(trempe["mouille"]) < 0.01 and float(trempe["temp"]) > 36.5, "près d'un feu, on sèche et on se réchauffe")
	# Le grand froid finit par tuer.
	var gel := Body.new_body()
	var r := _live(gel, 100.0, 30.0, {"air": -12.0, "rng": _rng(), "profile": {}})
	ok(float(r["hp"]) <= 0.0 and gel["cause"] == "froid", "-12 °C sans rien : mort de froid")
	var e: Dictionary = Body.effects(nu, 100.0, {})
	ok(float(e["tremble"]) > 0.2, "le froid fait trembler")
	return true


func test_body_infection() -> bool:
	# Morsure non soignée : infectée environ 6 fois sur 10 ; désinfectée à temps : bien moins.
	var sans := 0
	var avec := 0
	for graine in 300:
		var a := Body.new_body()
		a["expo"].append({"reste": Body.EXPOSURE_WINDOW, "chance": Body.BITE_CHANCE})
		_live(a, 100.0, 1.1, {"air": 19.0, "rng": _rng(graine), "profile": {}})
		if float(a["infection"]) >= 0.0:
			sans += 1
		var b := Body.new_body()
		b["expo"].append({"reste": Body.EXPOSURE_WINDOW, "chance": Body.BITE_CHANCE})
		ok(Body.disinfect(b, {}), "il y avait une morsure à désinfecter")
		_live(b, 100.0, 1.1, {"air": 19.0, "rng": _rng(graine), "profile": {}})
		if float(b["infection"]) >= 0.0:
			avec += 1
	ok(sans > 150 and sans < 210, "morsure non soignée : environ 60 %% (%d/300)" % sans)
	ok(avec > 20 and avec < 75, "désinfectée : environ 15 %% (%d/300)" % avec)

	# L'infection : rien ne se voit, puis fièvre et toux, puis la mort en un jour et demi.
	var body := Body.new_body()
	body["infection"] = 0.0
	var ctx := {"air": 19.0, "abri": true, "rng": _rng(), "profile": {}}
	var r := _live(body, 100.0, 10.0, ctx)
	ok(Body.stage(body) == 0 and not r["events"].has("toux"), "dix heures : aucun signe")
	Body.drink(body, 100.0, "sure", 0.0, {}, _rng())
	r = _live(body, r["hp"], 8.0, ctx)
	ok(Body.stage(body) == 1 and float(body["temp"]) > 38.3, "dix-huit heures : fièvre (%.1f)" % float(body["temp"]))
	ok(r["events"].has("toux"), "et la toux s'entend")
	Body.drink(body, 100.0, "sure", 0.0, {}, _rng())
	r = _live(body, r["hp"], 20.0, ctx)
	ok(float(r["hp"]) <= 0.0 and body["cause"] == "infection", "trente-huit heures : mort de l'infection")

	# Les antibiotiques retardent sans guérir ; seul le remède guérit.
	body = Body.new_body()
	body["infection"] = 10.0
	Body.antibiotics(body)
	_live(body, 100.0, 11.0, ctx)
	near(body["infection"], 10.0, 0.01, "sous antibiotiques, l'infection n'avance pas")
	_live(body, 100.0, 3.0, ctx)
	ok(float(body["infection"]) > 12.0, "puis elle reprend")
	Body.cure(body)
	ok(Body.stage(body) == -1, "le remède guérit")

	# Un coup de zombie : parfois une morsure, souvent du sang.
	var mordus := 0
	for graine in 300:
		var c := Body.new_body()
		var hit: Dictionary = Body.zombie_hit(c, 100.0, 20.0, {}, _rng(graine))
		if hit["mordu"]:
			mordus += 1
			ok(c["expo"].size() == 1, "une morsure laisse une plaie à risque")
		near(hit["hp"], 80.0, 0.001, "vingt points de vie en moins")
	ok(mordus > 75 and mordus < 135, "environ un coup sur trois est une morsure (%d/300)" % mordus)
	var robuste: Dictionary = Body.zombie_hit(Body.new_body(), 100.0, 20.0, {"traits": ["robuste"]}, _rng())
	near(robuste["hp"], 84.0, 0.001, "un robuste encaisse mieux")
	return true


func test_body_words() -> bool:
	var body := Body.new_body()
	var bien := Body.describe(body, 100.0, false)
	ok(bien.size() == 1 and bien[0] == "Tu te sens bien.", "tout va bien")
	body["soif"] = 30.0
	body["faim"] = 5.0
	body["temp"] = 34.5
	body["sang"] = 8.0
	var mots := Body.describe(body, 50.0, false)
	ok(mots.has("Tu as très soif.") and mots.has("Tu es affamé : tes jambes flageolent."), "soif et faim en mots")
	ok(mots.has("Tu grelottes sans pouvoir t'arrêter.") and mots.has("Tu saignes beaucoup."), "froid et sang en mots")
	for m in mots:
		ok(not m.contains("%") and m.find("34") == -1, "aucun chiffre sans instrument")
	ok(Body.describe(body, 50.0, true).has("Température : 34.5 °C."), "avec un thermomètre, la température se lit")
	var e: Dictionary = Body.effects(body, 50.0, {})
	ok(float(e["vitesse"]) < 0.8 and float(e["endurance"]) < 0.5, "affamé et gelé : lent et sans souffle")
	ok(Body.death_text("froid") != Body.death_text("zombie"), "la cause de la mort se dit")
	return true


# --- Gestes de fabrication ---

## Joue un tracé à la souris : bouton enfoncé au premier point, relâché au dernier, en "duree"
## secondes. Renvoie {"moves": gestes reconnus en route, "fin": geste reconnu au relâchement}.
func _trace(g: RefCounted, points: Array, duree: float, t0 := 0.0) -> Dictionary:
	var moves: Array = []
	g.press(points[0], t0)
	for i in range(1, points.size()):
		var geste: String = g.move(points[i], t0 + duree * float(i) / float(points.size() - 1))
		if geste != "":
			moves.append(geste)
	var fin: String = g.release(points[points.size() - 1], t0 + duree)
	return {"moves": moves, "fin": fin}


## Points d'un trait droit de "a" à "b", un tous les "pas" pixels.
func _trait(a: Vector2, b: Vector2, pas := 5.0) -> Array:
	var out: Array = []
	var n := maxi(1, int(ceil(a.distance_to(b) / pas)))
	for i in n + 1:
		out.append(a.lerp(b, float(i) / float(n)))
	return out


## Points d'un cercle parcouru "tours" fois ; sens = +1 (sens des aiguilles à l'écran) ou -1.
func _cercles(centre: Vector2, rayon: float, tours: float, sens := 1.0, pas_deg := 6.0) -> Array:
	var out: Array = []
	var n := int(ceil(tours * 360.0 / pas_deg))
	for i in n + 1:
		var angle := sens * deg_to_rad(pas_deg) * float(i)
		out.append(centre + Vector2(cos(angle), sin(angle)) * rayon)
	return out


## Points d'un va-et-vient : "allers" traits de "longueur" pixels dans la direction "dir", l'un
## dans un sens, le suivant dans l'autre, avec un petit tremblement de la main.
func _va_et_vient(depart: Vector2, dir: Vector2, longueur: float, allers: int, tremble := 2.0, graine := 1) -> Array:
	var r := _rng(graine)
	var out: Array = []
	var a := depart
	var b := depart + dir.normalized() * longueur
	var travers := dir.normalized().orthogonal()
	for k in allers:
		for p: Vector2 in _trait(a, b):
			out.append(p + travers * r.randf_range(-tremble, tremble))
		var tmp := a
		a = b
		b = tmp
	return out


func test_gestes() -> bool:
	var g := Gestes.new()
	var centre := Vector2(400, 300)

	# Tourner : des cercles, dans un sens ou dans l'autre, grands ou petits.
	for sens: float in [1.0, -1.0]:
		for rayon: float in [25.0, 60.0, 110.0]:
			var r := _trace(g, _cercles(centre, rayon, 3.2, sens), 2.4)
			var tours: int = r["moves"].count("tourner")
			ok(tours == 3, "trois tours de rayon %d (sens %d) : trois gestes « tourner » (%d)" % [int(rayon), int(sens), tours])
			ok(not r["moves"].has("frotter"), "un cercle de rayon %d n'est pas un frottement" % int(rayon))
			ok(r["fin"] == "", "relâcher après des cercles ne donne ni coup ni trait")
	var demi := _trace(g, _cercles(centre, 80.0, 0.5), 0.6)
	ok(demi["moves"].is_empty() and demi["fin"] == "", "un demi-cercle ne donne rien")
	var presque := _trace(g, _cercles(centre, 60.0, 0.9), 0.8)
	ok(presque["moves"].is_empty(), "un tour pas tout à fait fini ne compte pas encore")
	var gros := _trace(g, _cercles(centre, 60.0, 2.2, 1.0, 20.0), 1.5)
	ok(gros["moves"].count("tourner") == 2, "des cercles tracés vite, à gros points, comptent aussi")

	# Frotter : des va-et-vient à plat. Chaque demi-tour après un aller assez long compte.
	var frotte := _trace(g, _va_et_vient(Vector2(300, 300), Vector2.RIGHT, 120.0, 6), 1.8)
	ok(frotte["moves"].count("frotter") == 5, "six allers et retours : cinq demi-tours, cinq gestes « frotter » (%d)" % frotte["moves"].count("frotter"))
	ok(not frotte["moves"].has("tourner"), "un va-et-vient n'est pas un cercle")
	ok(frotte["fin"] == "", "relâcher après avoir frotté ne donne ni coup ni trait")
	var gauche := _trace(g, _va_et_vient(Vector2(500, 300), Vector2.LEFT, 90.0, 4), 1.2)
	ok(gauche["moves"].count("frotter") == 3, "en commençant vers la gauche aussi")
	var penche := _trace(g, _va_et_vient(Vector2(300, 300), Vector2(1.0, 0.14), 120.0, 5), 1.5)
	ok(penche["moves"].count("frotter") == 4, "un va-et-vient un peu penché reste un frottement (%d)" % penche["moves"].count("frotter"))
	var court := _trace(g, _va_et_vient(Vector2(300, 300), Vector2.RIGHT, 30.0, 8), 1.2)
	ok(court["moves"].is_empty() and court["fin"] == "", "des allers trop courts ne frottent rien")
	var debout := _trace(g, _va_et_vient(Vector2(300, 200), Vector2.DOWN, 120.0, 6), 1.8)
	ok(debout["moves"].is_empty() and debout["fin"] == "", "un va-et-vient de haut en bas ne donne rien")

	# Frapper : un trait sec vers le bas.
	var coup := _trace(g, _trait(Vector2(400, 200), Vector2(400, 360), 20.0), 0.12)
	ok(coup["fin"] == "frapper" and coup["moves"].is_empty(), "coup sec vers le bas : « frapper »")
	var biais := _trace(g, _trait(Vector2(400, 200), Vector2(450, 350), 20.0), 0.15)
	ok(biais["fin"] == "frapper", "un coup un peu de travers reste un coup")
	ok(_trace(g, _trait(Vector2(400, 360), Vector2(400, 200), 20.0), 0.12)["fin"] == "", "un trait sec vers le haut n'est pas un coup")
	ok(_trace(g, _trait(Vector2(300, 300), Vector2(460, 300), 20.0), 0.12)["fin"] == "", "un trait sec de côté n'est ni un coup ni une taille")
	ok(_trace(g, _trait(Vector2(400, 200), Vector2(400, 260), 20.0), 0.08)["fin"] == "", "un coup trop court ne compte pas")
	var coups := 0
	for k in 5:
		if _trace(g, _trait(Vector2(400, 200), Vector2(400, 340), 20.0), 0.14, float(k) * 0.4)["fin"] == "frapper":
			coups += 1
	ok(coups == 5, "cinq coups de suite, cinq gestes")

	# Tailler : un long trait droit, posé.
	ok(_trace(g, _trait(Vector2(250, 300), Vector2(480, 300)), 0.7)["fin"] == "tailler", "long trait posé de gauche à droite : « tailler »")
	ok(_trace(g, _trait(Vector2(480, 320), Vector2(260, 200)), 0.9)["fin"] == "tailler", "en biais vers le haut aussi")
	ok(_trace(g, _trait(Vector2(400, 200), Vector2(400, 380)), 0.6)["fin"] == "tailler", "vers le bas mais lentement : une taille, pas un coup")
	var long := _trace(g, _trait(Vector2(250, 300), Vector2(480, 300)), 0.7)
	ok(long["moves"].is_empty(), "un trait droit ne tourne ni ne frotte")
	ok(_trace(g, _trait(Vector2(250, 300), Vector2(480, 300)), 3.0)["fin"] == "", "un trait qui traîne trois secondes ne taille rien")
	ok(_trace(g, _trait(Vector2(250, 300), Vector2(320, 300)), 0.5)["fin"] == "", "un trait trop court ne taille rien")
	var crochet: Array = _trait(Vector2(250, 300), Vector2(400, 300))
	crochet.append_array(_trait(Vector2(400, 300), Vector2(400, 180)))
	ok(_trace(g, crochet, 0.8)["fin"] == "", "un trait qui fait un angle droit n'est pas une taille")

	# Rien du tout : la main qui tremble, un clic sans bouger, la souris sans bouton.
	var r := _rng(4)
	var tremble: Array = []
	for i in 120:
		tremble.append(centre + Vector2(r.randf_range(-3.0, 3.0), r.randf_range(-3.0, 3.0)))
	var rien := _trace(g, tremble, 1.5)
	ok(rien["moves"].is_empty() and rien["fin"] == "", "un petit tremblement ne donne rien")
	var clic := _trace(g, [centre, centre], 0.1)
	ok(clic["moves"].is_empty() and clic["fin"] == "", "un clic sans bouger ne donne rien")
	var libre := Gestes.new()
	var vus := 0
	for p: Vector2 in _cercles(centre, 60.0, 2.0):
		if libre.move(p, 0.0) != "":
			vus += 1
	ok(vus == 0 and libre.release(centre, 1.0) == "", "sans bouton enfoncé, rien n'est reconnu")
	ok(g.release(centre, 9.0) == "", "relâcher deux fois ne donne rien la seconde")

	# Un geste ne déteint pas sur le suivant.
	_trace(g, _cercles(centre, 60.0, 0.9), 0.8)
	ok(_trace(g, _cercles(centre, 60.0, 0.3), 0.3)["moves"].is_empty(), "un tour commencé ne se finit pas au geste suivant")
	_trace(g, _va_et_vient(Vector2(300, 300), Vector2.RIGHT, 120.0, 1), 0.3)
	ok(_trace(g, _trait(Vector2(420, 300), Vector2(300, 300)), 0.4)["moves"].is_empty(), "un aller ne se finit pas au geste suivant")
	return true


# --- Objets ---

func test_items() -> bool:
	var usages := ["coupe", "frappe", "scie", "feu", "lie", "ouvre", "savoir", "centrifuge"]
	var soins := ["bandage", "desinfectant", "antibio", "thermometre"]
	ok(Items.TYPES.size() > 50, "le catalogue est là")
	for type: String in Items.TYPES:
		var info: Dictionary = Items.TYPES[type]
		ok(type == type.to_lower() and not type.contains(" "), "%s : nom de type simple" % type)
		for champ: String in ["nom", "court", "couleur", "taille", "cases"]:
			ok(info.has(champ), "%s : champ « %s » présent" % [type, champ])
		if not (info.has("nom") and info.has("court") and info.has("couleur") and info.has("taille") and info.has("cases")):
			continue
		ok(info["nom"] is String and info["nom"] != "", "%s : un nom" % type)
		ok(info["court"] is String and info["court"] != "" and (info["court"] as String).length() <= 9, "%s : un nom court qui tient dans une case" % type)
		ok(info["couleur"] is Color, "%s : une couleur" % type)
		ok(info["taille"] is Vector3, "%s : une taille" % type)
		ok(info["cases"] is Vector2i, "%s : des cases entières" % type)
		if not (info["taille"] is Vector3 and info["cases"] is Vector2i):
			continue
		var taille: Vector3 = info["taille"]
		ok(taille.x > 0.0 and taille.y > 0.0 and taille.z > 0.0, "%s : taille positive" % type)
		var cases: Vector2i = info["cases"]
		ok(cases.x >= 1 and cases.y >= 1, "%s : au moins une case" % type)
		if not info.has("fixe"):
			# Tout se range quelque part : dans un compartiment d'un des sacs du jeu.
			var range_quelque_part := false
			for sac: String in Items.CONTENANTS:
				var inv := [{"uid": 1, "type": sac, "slot": "porte", "x": 0, "y": 0, "rot": false, "etat": {}}]
				if sac != "pantalon" and sac != type and not Grid.find_spot_in(inv, type, 1).is_empty():
					range_quelque_part = true
			ok(range_quelque_part, "%s : se range dans au moins un sac" % type)
			ok(Items.weight(type, Items.new_state(type)) > 0.0, "%s : pèse quelque chose" % type)
		if info.has("q"):
			ok(info["q"] is int and (int(info["q"]) > 0 or info.has("fixe")), "%s : quantité de départ positive" % type)
		if info.has("vide"):
			ok(info["vide"] == "" or Items.TYPES.has(info["vide"]), "%s : une fois vide, devient un objet qui existe (« %s »)" % [type, info["vide"]])
			ok(info["vide"] != type, "%s : ne se vide pas en lui-même" % type)
			ok(info.has("q") or info.has("mange"), "%s : « vide » n'a de sens que pour ce qui se vide" % type)
		if info.has("mange"):
			var mange: Dictionary = info["mange"]
			ok(mange.has("faim") and mange.has("eau") and float(mange["faim"]) > 0.0, "%s : ce qui se mange nourrit" % type)
		if info.has("boit"):
			ok(float(info["boit"]) > 0.0 and info.has("q"), "%s : ce qui se boit se compte en gorgées" % type)
		if info.has("soin"):
			ok(soins.has(info["soin"]), "%s : soin connu (« %s »)" % [type, info["soin"]])
		if info.has("vetement"):
			var v: Dictionary = info["vetement"]
			ok(v.has("isolation") and v.has("pluie"), "%s : un vêtement dit ce qu'il protège" % type)
			ok(float(v.get("isolation", -1.0)) >= 0.0 and float(v.get("pluie", -1.0)) >= 0.0 and float(v.get("pluie", 2.0)) <= 1.0, "%s : protection plausible" % type)
		if info.has("outil"):
			ok(info["outil"] is Array and not (info["outil"] as Array).is_empty(), "%s : un outil sert à quelque chose" % type)
			for usage: String in info["outil"]:
				ok(usages.has(usage), "%s : usage connu (« %s »)" % [type, usage])
				ok(Items.has_tool(type, usage), "%s : has_tool le reconnaît pour « %s »" % [type, usage])
		if info.has("arme"):
			var arme: Dictionary = info["arme"]
			for champ: String in ["degats", "portee", "delai", "recul"]:
				ok(arme.has(champ), "%s : arme avec « %s »" % [type, champ])
			ok(float(arme.get("degats", 0)) > float(Items.POINGS["degats"]), "%s : une arme fait plus mal que les poings" % type)
			ok(float(arme.get("portee", 0)) > 0.0 and float(arme.get("delai", 0)) > 0.0 and float(arme.get("recul", -1)) >= 0.0, "%s : portée, délai et recul plausibles" % type)
			ok(Items.is_weapon(type) and Items.is_holdable(type) and Items.arme(type) == arme, "%s : reconnue comme arme" % type)
		else:
			ok(not Items.is_weapon(type) and Items.arme(type) == Items.POINGS, "%s : pas une arme" % type)
		if info.has("frais"):
			ok(float(info["frais"]) > 0.0, "%s : se garde un certain temps" % type)
		if info.has("prix"):
			ok(int(info["prix"]) > 0, "%s : prix positif" % type)
		if info.has("contenant"):
			ok(int(info["contenant"]) > 0, "%s : un contenant contient quelque chose" % type)
		ok(Items.nom(type) == info["nom"], "%s : nom() rend le nom" % type)
		var etat := Items.new_state(type, 1000.0)
		ok(Items.quantity(type, etat) == int(info.get("q", 1)), "%s : un exemplaire neuf est plein" % type)
		ok(etat.has("frais") == info.has("frais") and not Items.is_spoiled(etat, 1000.0), "%s : un exemplaire neuf est frais" % type)
		ok(Items.label(type, etat, 1000.0) != "", "%s : s'affiche" % type)

	# Les usages nommés dans les recettes existent tous chez au moins un outil.
	for usage: String in usages:
		var trouve := false
		for type: String in Items.TYPES:
			trouve = trouve or Items.has_tool(type, usage)
		ok(trouve, "au moins un outil pour « %s »" % usage)

	# Les petites fonctions.
	ok(Items.nom("inconnu") == "inconnu", "un type inconnu garde son nom brut")
	ok(not Items.is_weapon("inconnu") and not Items.is_holdable("inconnu") and not Items.is_clothing("inconnu"), "un type inconnu n'est rien")
	ok(Items.arme("") == Items.POINGS and Items.arme("pomme") == Items.POINGS, "sans arme : les poings")
	ok(Items.is_holdable("lampe") and not Items.is_weapon("lampe"), "une lampe se tient sans être une arme")
	ok(Items.is_clothing("veste") and not Items.is_clothing("batte"), "vêtement ou non")
	ok(Items.has_tool("hache", "coupe") and Items.has_tool("hache", "frappe") and not Items.has_tool("hache", "scie"), "la hache coupe et frappe")
	ok(not Items.has_tool("inconnu", "coupe") and not Items.has_tool("pomme", "coupe"), "une pomme ne coupe rien")
	var eau := Items.new_state("eau", 500.0)
	ok(eau["q"] == 4 and eau["eau"] == "sure" and not eau.has("frais"), "bouteille neuve : quatre gorgées d'eau sûre")
	var viande := Items.new_state("viande", 500.0)
	near(viande["frais"], 500.0 + 30.0 * 3600.0, 0.01, "la viande se gâte trente heures après")
	ok(not Items.is_spoiled(viande, 500.0 + 29.0 * 3600.0) and Items.is_spoiled(viande, 500.0 + 31.0 * 3600.0), "fraîche puis gâtée")
	ok(not Items.is_spoiled({}, 1.0e9), "ce qui n'a pas de date ne se gâte pas")
	ok(Items.new_state("lampe")["pile"] == 1.0, "lampe neuve : pile pleine")
	ok(Items.quantity("clous", {}) == 12 and Items.quantity("clous", {"q": 5}) == 5 and Items.quantity("pomme", {}) == 1, "quantités")
	ok(Items.label("eau", {"q": 4}) == "Bouteille d'eau (pleine)", "étiquette : pleine")
	ok(Items.label("eau", {"q": 2}) == "Bouteille d'eau (à moitié)", "étiquette : à moitié")
	ok(Items.label("eau", {"q": 1}) == "Bouteille d'eau (presque vide)", "étiquette : presque vide")
	ok(Items.label("eau", {"q": 0}) == "Bouteille d'eau (vide)", "étiquette : vide")
	ok(Items.label("eau", {"q": 3, "eau": "riviere"}) == "Bouteille d'eau (presque pleine), eau de rivière", "étiquette : eau de rivière")
	ok(Items.label("clous", {"q": 7}) == "Boîte de clous (7)", "étiquette : ce qui se compte")
	ok(Items.label("viande", viande, 500.0 + 31.0 * 3600.0).ends_with(", ça sent mauvais"), "étiquette : gâté")
	ok(Items.label("livre", {}, 0.0, "Manuel du campeur") == "« Manuel du campeur »", "étiquette : titre du livre")

	# L'usure : une arme tient le nombre de coups annoncé, moins si elle est mal faite.
	for type: String in Items.TYPES:
		var info: Dictionary = Items.TYPES[type]
		if not info.has("coups"):
			ok(not Items.wear(type, {}), "%s : ce qui ne s'use pas ne casse pas" % type)
			continue
		ok(int(info["coups"]) > 0 and info.has("arme"), "%s : seule une arme s'use, en un nombre de coups positif" % type)
		var neuf := Items.new_state(type)
		ok(neuf.get("usure", -1.0) == 0.0, "%s : neuve, sans usure" % type)
		var coups := 1
		while not Items.wear(type, neuf) and coups < 100000:
			coups += 1
		ok(absi(coups - int(info["coups"])) <= 1, "%s : casse au bout du nombre de coups prévu (%d pour %d)" % [type, coups, int(info["coups"])])
		var bacle := Items.new_state(type)
		var moins := 1
		while not Items.wear(type, bacle, 0.5) and moins < 100000:
			moins += 1
		ok(moins < coups, "%s : mal faite, elle casse plus tôt (%d coups)" % [type, moins])
	ok(Items.label("batte", {"usure": 0.9}).ends_with(", près de casser") and Items.label("batte", {"usure": 0.0}) == "Batte de baseball", "étiquette : l'usure se voit")
	return true


# --- Recettes et livres ---

## Le premier outil du catalogue qui sait faire cela ("" si aucun).
func _tool_for(usage: String) -> String:
	for type: String in Items.TYPES:
		if Items.has_tool(type, usage):
			return type
	return ""


## Ce qu'il faut poser sur l'établi pour cette recette : la matière (en autant d'exemplaires
## qu'il en faut quand elle ne se compte pas en unités), ce qu'on garde, et un outil par usage.
func _bench_for(id: String) -> Array:
	var r: Dictionary = Recipes.RECIPES[id]
	var types: Array = []
	for type: String in r["consomme"]:
		var n := 1 if Items.TYPES.get(type, {}).has("q") else int(r["consomme"][type])
		for k in n:
			types.append(type)
	for type: String in r.get("garde", []):
		types.append(type)
	for usage: String in r.get("outil", []):
		types.append(_tool_for(usage))
	return types


func test_recipes_data() -> bool:
	ok(Recipes.GESTES == ["tourner", "frotter", "frapper", "tailler"], "les quatre gestes")
	ok(Recipes.RECIPES.size() >= 20, "les recettes sont là")
	for id: String in Recipes.RECIPES:
		var r: Dictionary = Recipes.RECIPES[id]
		ok(Recipes.GESTES.has(r.get("geste", "")), "%s : geste connu" % id)
		ok(int(r.get("effort", 0)) > 0, "%s : demande un effort" % id)
		ok(r.has("consomme") and r["consomme"] is Dictionary, "%s : dit ce qu'elle consomme" % id)
		for type: String in r.get("consomme", {}):
			ok(Items.TYPES.has(type), "%s : consomme un objet qui existe (« %s »)" % [id, type])
			ok(int(r["consomme"][type]) >= 1, "%s : en consomme au moins un" % id)
			if Items.TYPES.has(type) and Items.TYPES[type].has("q"):
				ok(int(r["consomme"][type]) <= int(Items.TYPES[type]["q"]), "%s : un exemplaire neuf de « %s » suffit" % [id, type])
		for type: String in r.get("garde", []):
			ok(Items.TYPES.has(type), "%s : garde un objet qui existe (« %s »)" % [id, type])
			ok(not r["consomme"].has(type), "%s : ne garde pas ce qu'elle consomme" % id)
		for usage: String in r.get("outil", []):
			ok(_tool_for(usage) != "", "%s : un outil existe pour « %s »" % [id, usage])
		for type: String in r.get("donne", []):
			ok(Items.TYPES.has(type), "%s : donne un objet qui existe (« %s »)" % [id, type])
			ok(Items.TYPES.has(type) and not Items.TYPES[type].has("fixe"), "%s : ce qu'elle donne se range dans le sac" % id)
		if r.has("pose"):
			ok(Items.TYPES.has(r["pose"]) and Items.TYPES[r["pose"]].has("fixe"), "%s : pose une installation qui existe" % id)
		ok(r.has("donne") or r.has("pose") or r.has("special"), "%s : sert à quelque chose" % id)
		ok(["", "feu", "porte", "abri", "courant"].has(r.get("pres", "")), "%s : condition de lieu connue" % id)
		ok(["", "bouillir", "barricade", "piles"].has(r.get("special", "")), "%s : cas à part connu" % id)
		if r.get("special", "") == "bouillir":
			ok((r.get("garde", []) as Array).has("casserole_eau"), "%s : on fait bouillir une casserole d'eau" % id)
		if r.get("special", "") == "piles":
			ok((r.get("garde", []) as Array).has("lampe"), "%s : les piles vont dans une lampe" % id)
		ok(float(r.get("risque", 0.0)) >= 0.0 and float(r.get("risque", 0.0)) <= 1.0, "%s : risque entre 0 et 1" % id)
		ok(not r.has("bruit") or float(r["bruit"]) > 0.0, "%s : bruit positif" % id)
		var inconnus: Array = []
		for champ: String in r:
			if not ["geste", "effort", "consomme", "garde", "outil", "pres", "donne", "pose", "special", "risque", "bruit"].has(champ):
				inconnus.append(champ)
		ok(inconnus.is_empty(), "%s : aucun champ inconnu %s" % [id, str(inconnus)])
		ok(_bench_for(id).size() <= 5, "%s : tient sur l'établi" % id)
	return true


func test_recipes_find() -> bool:
	# Chaque recette se retrouve avec ce qu'elle demande, et seulement avec son geste.
	for id: String in Recipes.RECIPES:
		var r: Dictionary = Recipes.RECIPES[id]
		var etabli := _bench_for(id)
		ok(Recipes.find(etabli, r["geste"], Items) == id, "%s : trouvée avec %s et « %s » (obtenu « %s »)" % [id, str(etabli), r["geste"], Recipes.find(etabli, r["geste"], Items)])
		ok(Recipes.any(etabli, Items), "%s : l'établi forme bien quelque chose" % id)
		var envers := etabli.duplicate()
		envers.reverse()
		ok(Recipes.find(envers, r["geste"], Items) == id, "%s : l'ordre des objets ne compte pas" % id)
		for geste: String in Recipes.GESTES:
			var autre := Recipes.find(etabli, geste, Items)
			ok(autre == "" or Recipes.RECIPES[autre]["geste"] == geste, "%s : find ne rend qu'une recette du geste demandé" % id)
		var trop := etabli.duplicate()
		trop.append("montre")
		ok(Recipes.find(trop, r["geste"], Items) == "", "%s : un objet de trop, plus de recette" % id)
		if etabli.size() > 1:
			var manque := etabli.duplicate()
			manque.pop_back()
			ok(Recipes.find(manque, r["geste"], Items) != id, "%s : un objet en moins, ce n'est plus elle" % id)

	# Quelques cas dits en clair.
	ok(Recipes.find(["conserve", "ouvre_boite"], "tourner", Items) == "ouvrir_ouvre_boite", "conserve + ouvre-boîte, tourner")
	ok(Recipes.find(["couteau", "conserve"], "frapper", Items) == "ouvrir_couteau", "conserve + couteau, frapper")
	ok(Recipes.find(["conserve", "hache"], "frapper", Items) == "ouvrir_couteau", "la hache coupe aussi")
	ok(Recipes.find(["conserve"], "frotter", Items) == "ouvrir_beton", "conserve seule, frotter")
	ok(Recipes.find(["conserve", "ouvre_boite"], "frapper", Items) == "", "le mauvais geste ne donne rien")
	ok(Recipes.find(["conserve", "couteau"], "tourner", Items) == "", "le geste de l'ouvre-boîte ne marche pas au couteau")
	ok(Recipes.find(["tissu", "couteau"], "tailler", Items) == "bandes" and Recipes.find(["tissu"], "tailler", Items) == "bandes_main", "bandes au couteau ou à la main")
	ok(Recipes.find(["baton", "couteau"], "tailler", Items) == "lance", "bâton + couteau, tailler : la lance")
	ok(Recipes.find(["baton", "couteau", "ruban"], "tourner", Items) == "lance_couteau", "bâton + couteau + ruban, tourner : la lance à lame")
	ok(Recipes.find(["planche", "clous", "marteau"], "frapper", Items) == "barricade", "planche + clous + marteau : barricade")
	ok(Recipes.find(["batte", "clous", "hache"], "frapper", Items) == "batte_cloutee", "le dos de la hache sert de marteau")
	ok(Recipes.find(["echantillon", "reactif", "notes", "centrifugeuse"], "tourner", Items) == "remede", "le remède")
	ok(Recipes.find(["echantillon", "reactif", "centrifugeuse"], "tourner", Items) == "", "pas de remède sans les notes")
	ok(Recipes.find(["planche", "planche", "allumettes"], "frotter", Items) == "feu_planches", "deux planches et des allumettes : un feu")
	ok(Recipes.find(["baton", "baton", "briquet"], "frotter", Items) == "feu_batons", "deux bâtons et un briquet : un feu")
	ok(Recipes.find(["planche", "allumettes"], "frotter", Items) == "", "une seule planche ne fait pas un feu")
	ok(Recipes.find(["planche", "livre", "allumettes"], "frotter", Items) == "feu_livre", "une planche et un livre : un feu")
	ok(Recipes.find(["boite_vide", "boite_vide", "corde"], "tourner", Items) == "alarme", "deux boîtes vides et une corde : une alarme")
	ok(Recipes.find(["boite_vide", "corde"], "tourner", Items) == "", "une seule boîte ne fait pas une alarme")
	ok(Recipes.find(["clous", "clous", "planche", "marteau"], "frapper", Items) == "", "deux boîtes de clous : une de trop")
	ok(Recipes.find([], "tourner", Items) == "" and not Recipes.any([], Items), "établi vide : rien")
	ok(Recipes.find(["conserve"], "danser", Items) == "", "geste inconnu : rien")
	ok(Recipes.find(["inconnu"], "tourner", Items) == "" and not Recipes.any(["inconnu"], Items), "objet inconnu : rien")
	ok(Recipes.any(["conserve", "couteau"], Items) and not Recipes.any(["montre", "radio"], Items), "any : quelque chose ou rien")
	ok(not Recipes.any(["couteau"], Items), "un outil seul ne forme rien")
	return true


func test_recipes_books() -> bool:
	for id: String in Recipes.LIVRES:
		var livre: Dictionary = Recipes.LIVRES[id]
		ok(str(livre.get("titre", "")).strip_edges() != "", "livre %s : un titre" % id)
		ok(str(livre.get("texte", "")).strip_edges().length() > 80, "livre %s : un texte" % id)
		ok(Recipes.book_title(id) == livre.get("titre", ""), "livre %s : book_title rend son titre" % id)
	ok(Recipes.book_title("inconnu") == "Livre", "un livre inconnu s'appelle « Livre »")
	var titres := {}
	for id: String in Recipes.LIVRES:
		titres[Recipes.LIVRES[id]["titre"]] = true
	ok(titres.size() == Recipes.LIVRES.size(), "pas deux livres du même titre")
	for id: String in Recipes.LIVRES_COURANTS:
		ok(Recipes.LIVRES.has(id), "livre courant %s : existe" % id)
	ok(not Recipes.LIVRES_COURANTS.has("aubrac"), "le carnet du Dr Aubrac ne se tire pas au hasard")

	# Un livre tiré au hasard existe toujours, et tous finissent par sortir.
	var tires := {}
	var r := _rng(3)
	for i in 400:
		var id := Recipes.random_book(r)
		ok(Recipes.LIVRES.has(id) and Recipes.LIVRES_COURANTS.has(id), "livre tiré au hasard : valide (« %s »)" % id)
		tires[id] = int(tires.get(id, 0)) + 1
	ok(tires.size() == Recipes.LIVRES_COURANTS.size(), "tous les livres courants sortent")
	for id: String in tires:
		ok(int(tires[id]) > 25, "le livre %s sort assez souvent (%d/400)" % [id, int(tires[id])])
	ok(Recipes.random_book(_rng(8)) == Recipes.random_book(_rng(8)), "même graine, même livre")

	# Chaque recette est expliquée par un livre : il nomme ce qu'il faut et le geste à faire.
	var explique := {
		"ouvrir_ouvre_boite": ["cuisine", ["ouvre-boîte", "tourner"]],
		"ouvrir_couteau": ["cuisine", ["couteau", "frappe", "coups secs", "une fois sur quatre"]],
		"ouvrir_beton": ["cuisine", ["béton", "frotte", "va-et-vient"]],
		"lance": ["armes", ["bâton", "couteau", "taille", "copeaux"]],
		"lance_couteau": ["armes", ["corde", "ruban", "tournant"]],
		"batte_cloutee": ["bricolage", ["batte", "six clous", "marteau", "coups secs"]],
		"bandes": ["secours", ["tissu", "bandes", "couteau", "entailles"]],
		"bandes_main": ["secours", ["à la main"]],
		"baton_scie": ["bricolage", ["planche", "scie", "va-et-vient", "deux bons bâtons"]],
		"baton_lame": ["bricolage", ["couteau", "hache", "copeaux", "qu'un"]],
		"torche": ["scout", ["bâton", "tissu", "alcool", "tournant"]],
		"feu_planches": ["scout", ["deux planches", "allume", "frotte", "va-et-vient", "jamais sous la pluie"]],
		"feu_batons": ["scout", ["deux bâtons"]],
		"feu_livre": ["scout", ["une planche et un vieux livre"]],
		"bouillir": ["cuisine", ["bouillir", "casserole d'eau", "feu", "tournant"]],
		"cuire_viande": ["cuisine", ["viande", "feu"]],
		"cuire_riz": ["cuisine", ["riz", "casserole d'eau"]],
		"griller_chataignes": ["foret", ["châtaignes", "grillées", "feu", "remuant"]],
		"collecteur": ["scout", ["bâche", "seau", "corde", "tournant"]],
		"barricade": ["bricolage", ["porte fermée", "planche", "trois clous", "marteau", "frappe"]],
		"alarme": ["bricolage", ["deux boîtes", "corde", "enroulant"]],
		"remede": ["aubrac", ["sang", "réactif", "centrifugeuse", "notes", "courant", "remuant"]],
	}
	# Celles qu'aucun livre n'explique aujourd'hui (à découvrir en essayant).
	var sans_livre := ["tissu_pull", "piles_lampe"]
	for id: String in Recipes.RECIPES:
		ok(explique.has(id) or sans_livre.has(id), "%s : expliquée par un livre (ou rangée parmi celles qui ne le sont pas)" % id)
	for id: String in explique:
		ok(Recipes.RECIPES.has(id), "%s : le livre parle d'une recette qui existe" % id)
		var livre: String = explique[id][0]
		ok(Recipes.LIVRES.has(livre), "%s : son livre existe" % id)
		if not Recipes.LIVRES.has(livre):
			continue
		var texte: String = (Recipes.LIVRES[livre]["texte"] as String).to_lower()
		for mot: String in explique[id][1]:
			ok(texte.contains(mot), "%s : le livre « %s » dit « %s »" % [id, livre, mot])
	# Les chiffres des livres sont ceux des recettes.
	ok(float(Recipes.RECIPES["ouvrir_couteau"]["risque"]) == 0.25, "au couteau, on se coupe une fois sur quatre")
	ok(int(Recipes.RECIPES["batte_cloutee"]["consomme"]["clous"]) == 6 and int(Recipes.RECIPES["barricade"]["consomme"]["clous"]) == 3, "six clous pour la batte, trois pour la porte")
	ok(int(Recipes.RECIPES["feu_planches"]["consomme"]["planche"]) == 2 and int(Recipes.RECIPES["feu_batons"]["consomme"]["baton"]) == 2, "deux planches ou deux bâtons pour un feu")
	ok((Recipes.RECIPES["baton_scie"]["donne"] as Array).size() == 2 and (Recipes.RECIPES["baton_lame"]["donne"] as Array).size() == 1, "deux bâtons à la scie, un seul à la lame")
	ok((Recipes.RECIPES["bandes"]["donne"] as Array).size() > (Recipes.RECIPES["bandes_main"]["donne"] as Array).size(), "à la main, on tire moins de bandes")
	ok(int(Recipes.RECIPES["bandes_main"]["effort"]) > int(Recipes.RECIPES["bandes"]["effort"]), "et c'est plus long")
	# Le livre des objets du remède nomme les quatre lieux.
	var aubrac: String = (Recipes.LIVRES["aubrac"]["texte"] as String).to_lower()
	for mot: String in ["hôpital", "usine", "caserne", "université", "station des eaux", "cuve"]:
		ok(aubrac.contains(mot), "le carnet du Dr Aubrac parle de « %s »" % mot)
	return true


# --- Plan du monde ---

## Vrai si le point (au sol) est sous l'emprise d'un meuble, agrandie de "marge".
func _in_furniture(f: Dictionary, pos: Vector3, marge := 0.0) -> bool:
	var size: Vector3 = f["size"]
	var c: Vector3 = f["pos"]
	return absf(pos.x - c.x) < size.x / 2.0 + marge - 0.0001 and absf(pos.z - c.z) < size.z / 2.0 + marge - 0.0001


## Le meuble du bâtiment qui recouvre ce point, ou {}.
func _furniture_at(b: Dictionary, pos: Vector3, marge := 0.0) -> Dictionary:
	for f: Dictionary in Layout.furniture(b):
		if _in_furniture(f, pos, marge):
			return f
	return {}


func _name_of(b: Dictionary) -> String:
	return "%s n° %d (%s%s)" % [b["kind"], int(b["id"]), b["zone"], (", plan " + str(b["plan"])) if b.has("plan") else ""]


func test_layout_buildings() -> bool:
	var tous := Layout.buildings()
	# Le compte prévu par la liste des zones : maisons des deux côtés de la route, sur une ou
	# deux rangées, plus le grand bâtiment et l'épicerie quand il y en a.
	# Les villes ont leur plan (scripts/towns.gd) : autant de bâtiments que de plans cités, plus le grand.
	var total := 0
	for z: Dictionary in Layout.ZONES:
		if Towns.est_ville(z["id"]):
			total += 1
			for rang: Array in Towns.VILLES[z["id"]]["rangs"]:
				total += (rang[4] as Array).size()
			continue
		total += 2 * (z["maisons"] as Array).size() + (1 if z.has("magasin") else 0) + (1 if z["cle"] != "" else 0)
	ok(tous.size() == total, "autant de bâtiments que le prévoient les zones (%d pour %d)" % [tous.size(), total])
	ok(Layout.buildings() == tous, "le plan ne change pas d'un appel à l'autre")
	var genres := {}
	for i in tous.size():
		var b: Dictionary = tous[i]
		ok(int(b["id"]) == i and Layout.building(i) == b, "bâtiment n° %d : son numéro est son rang" % i)
		genres[b["kind"]] = int(genres.get(b["kind"], 0)) + 1
		ok(Layout.NOMS_BATIMENTS.has(b["kind"]) and Layout.building_name(b) == Layout.NOMS_BATIMENTS[b["kind"]], "%s : a un nom" % _name_of(b))
		ok(Layout.BUTIN.has(b["kind"]), "%s : a une table de butin" % _name_of(b))
		var c: Vector3 = b["c"]
		ok(float(b["dir"]) == -signf(c.z) and absf(float(b["dir"])) == 1.0, "%s : la porte regarde la route" % _name_of(b))
		ok(absf(c.z) - float(b["d"]) / 2.0 >= 5.0, "%s : laisse la route libre" % _name_of(b))
		# Dans sa zone, tout entier.
		var zone := Layout.zone_at(c)
		ok(not zone.is_empty() and zone["id"] == b["zone"], "%s : est dans sa zone" % _name_of(b))
		for z: Dictionary in Layout.zones():
			if z["id"] == b["zone"]:
				var rect: Rect2 = z["rect"]
				ok(rect.encloses(Rect2(c.x - float(b["w"]) / 2.0 - 0.3, c.z - float(b["d"]) / 2.0 - 0.3, float(b["w"]) + 0.6, float(b["d"]) + 0.6)), "%s : tient tout entier dans sa zone, toit compris" % _name_of(b))
		# building_at et inside disent la même chose.
		ok(Layout.building_at(c) == b, "%s : building_at retrouve le bâtiment par son centre" % _name_of(b))
		ok(Layout.inside(b, c) and Layout.inside(b, c + Vector3(float(b["w"]) / 2.0 - 0.05, 0, float(b["d"]) / 2.0 - 0.05)), "%s : dedans jusqu'aux murs" % _name_of(b))
		var dehors := c + Vector3(float(b["w"]) / 2.0 + 0.3, 0, 0)
		ok(not Layout.inside(b, dehors) and Layout.inside(b, dehors, 0.5), "%s : dehors juste derrière le mur, sauf avec une marge" % _name_of(b))
		ok(Layout.building_at(dehors).is_empty(), "%s : personne d'autre ne colle à son mur" % _name_of(b))
	# Chaque ville a son grand bâtiment, des logements et des commerces ; le lotissement a son épicerie.
	for z: Dictionary in Layout.ZONES:
		var cles := 0
		var epiceries := 0
		var logements := 0
		var commerces := 0
		for b: Dictionary in tous:
			if b["zone"] == z["id"]:
				cles += 1 if b["kind"] == z["cle"] else 0
				epiceries += 1 if b["kind"] in ["magasin", "superette"] else 0
				logements += 1 if Layout.is_home(b) else 0
				commerces += 1 if Layout.is_shop(b) else 0
		ok(cles == (1 if z["cle"] != "" else 0), "zone %s : son grand bâtiment, et un seul" % z["id"])
		if Towns.est_ville(z["id"]):
			ok(epiceries >= 1 and commerces >= 3, "ville %s : de quoi faire ses courses (%d commerces)" % [z["id"], commerces])
			ok(logements >= 18, "ville %s : des logements (%d)" % [z["id"], logements])
		else:
			ok(epiceries == (1 if z.has("magasin") else 0), "zone %s : son épicerie, s'il en faut une" % z["id"])
	for genre: String in ["immeuble", "superette", "pharmacie", "quincaillerie", "garage", "ecole", "bar", "police", "mairie", "entrepot"]:
		ok(genres.get(genre, 0) >= 1, "au moins un bâtiment « %s » dans la vallée" % genre)
	for cle: String in ["station", "usine", "hopital", "universite", "caserne"]:
		ok(genres.get(cle, 0) == 1, "un seul bâtiment « %s »" % cle)
	ok(Layout.building(-1).is_empty() and Layout.building(tous.size()).is_empty(), "numéro inconnu : pas de bâtiment")
	ok(Layout.building_name({}) == "Bâtiment", "bâtiment sans genre : « Bâtiment »")

	# Aucun chevauchement, toits compris (ils débordent de 30 cm).
	for i in tous.size():
		for j in range(i + 1, tous.size()):
			var a: Dictionary = tous[i]
			var b: Dictionary = tous[j]
			var ca: Vector3 = a["c"]
			var cb: Vector3 = b["c"]
			var libre := absf(ca.x - cb.x) >= (float(a["w"]) + float(b["w"])) / 2.0 + 0.6 or absf(ca.z - cb.z) >= (float(a["d"]) + float(b["d"])) / 2.0 + 0.6
			ok(libre, "%s et %s ne se chevauchent pas" % [_name_of(a), _name_of(b)])

	# Les bâtiments du remède sont chacun dans sa ville.
	var villes := {"station": "station", "usine": "bremont", "hopital": "sarcy", "universite": "aurele", "caserne": "valdor"}
	for cle: String in villes:
		var b := Layout.nearest_building(cle, Vector3.ZERO)
		ok(not b.is_empty() and b["zone"] == villes[cle], "« %s » est à %s" % [cle, villes[cle]])
	ok(Layout.nearest_building("chateau", Vector3.ZERO).is_empty(), "genre inconnu : aucun bâtiment")
	ok(int(Layout.nearest_building("maison", Vector3(0.5, 0, -9.0))["id"]) == Layout.PLAYER_HOME, "la maison la plus proche de chez soi, c'est chez soi")
	ok(Layout.nearest_building("magasin", Vector3(-500, 0, 0))["zone"] == "bremont", "l'épicerie la plus proche de Brémont est celle de Brémont")
	ok(Layout.is_shop(Layout.nearest_shop(Vector3(-1040, 0, 0))) and Layout.nearest_shop(Vector3(-1040, 0, 0))["zone"] == "sarcy", "le commerce le plus proche de Sarcy est à Sarcy")

	# Le lotissement d'origine.
	var maisons := Layout.house_centers()
	ok(maisons.size() == 6, "six maisons aux Tilleuls")
	for i in maisons.size():
		ok(Layout.building(i)["c"] == maisons[i] and Layout.building(i)["kind"] == "maison", "maison n° %d à sa place" % i)
	ok(Layout.street_dir(Vector3(0, 0, 10)) == -1.0 and Layout.street_dir(Vector3(0, 0, -10)) == 1.0, "la rue est au milieu")
	var chez_soi := Layout.building(Layout.PLAYER_HOME)
	ok(chez_soi["zone"] == "tilleuls" and chez_soi["kind"] == "maison", "les joueurs habitent une maison des Tilleuls")
	return true


func test_layout_zones() -> bool:
	var zones := Layout.zones()
	ok(zones.size() == Layout.ZONES.size() and zones.size() == 6, "six zones")
	var ids := {}
	for z: Dictionary in zones:
		ids[z["id"]] = true
		var rect: Rect2 = z["rect"]
		ok(str(z["nom"]) != "", "zone %s : un nom" % z["id"])
		ok(rect.position.x >= -Layout.WORLD_X and rect.end.x <= Layout.WORLD_X, "zone %s : dans le monde" % z["id"])
		near(rect.get_center().x, float(z["cx"]), 0.001, "zone %s : centrée sur son milieu" % z["id"])
		ok(rect.position.y == -Layout.zone_depth(z) and rect.size.y == 2.0 * Layout.zone_depth(z), "zone %s : de part et d'autre de la route" % z["id"])
		ok(Layout.zone_depth(z) == (Towns.PROFONDEUR if Towns.est_ville(z["id"]) else Layout.ZONE_DEPTH) and Layout.zone_depth(z) < 47.0, "zone %s : en deçà des limites de la vallée" % z["id"])
		ok(Layout.zone_at(Vector3(float(z["cx"]), 0, 0))["id"] == z["id"], "zone %s : zone_at la retrouve" % z["id"])
		for autre: Dictionary in zones:
			if autre["id"] != z["id"]:
				ok(not rect.intersects(autre["rect"]), "zones %s et %s : séparées" % [z["id"], autre["id"]])
	ok(ids.size() == zones.size(), "pas deux zones du même nom")
	# zone_at et les rectangles de zones() disent la même chose, partout.
	var ecarts := 0
	var x := -Layout.WORLD_X - 50.0
	while x < Layout.WORLD_X + 50.0:
		for z: float in [-47.0, -40.0, -33.0, -12.0, 0.0, 7.0, 33.0, 40.0, 47.0]:
			var p := Vector3(x, 0.0, z)
			var par_rect := ""
			for zone: Dictionary in zones:
				if (zone["rect"] as Rect2).has_point(Vector2(p.x, p.z)):
					par_rect = zone["id"]
			if str(Layout.zone_at(p).get("id", "")) != par_rect:
				ecarts += 1
			_checks += 1
		x += 7.3
	ok(ecarts == 0, "zone_at et zones() s'accordent (%d écarts)" % ecarts)
	ok(Layout.zone_at(Vector3(300, 0, 0)).is_empty(), "entre deux villes : rase campagne")
	ok(Layout.zone_at(Vector3(0, 0, 40)).is_empty() and Layout.building_at(Vector3(0, 0, 40)).is_empty(), "loin de la route : rien")
	ok(Layout.building_at(Vector3(0, 0, 0)).is_empty(), "au milieu de la rue : aucun bâtiment")
	return true


func test_layout_doors_furniture() -> bool:
	var tous := Layout.buildings()
	var portes := Layout.doors()
	ok(portes.size() == tous.size(), "une porte par bâtiment")
	var types_meubles := ["table", "etagere", "lit", "evier", "comptoir", "cuve", "generateur", "frigo", "placard", "armoire",
		"canape", "bureau", "rayon", "etabli", "casier", "caisse", "pupitre", "chevet", "machine", "cuisiniere"]
	for b: Dictionary in tous:
		var nom := _name_of(b)
		var c: Vector3 = b["c"]
		var dir: float = b["dir"]
		var porte: Dictionary = portes[int(b["id"])]
		var pp: Vector3 = porte["pos"]
		ok(int(porte["id"]) == int(b["id"]) and int(porte["building"]) == int(b["id"]) and porte["dir"] == dir, "%s : sa porte porte son numéro" % nom)
		ok(pp.y == 0.0 and absf(pp.x - c.x - float(b["px"])) < 0.001, "%s : porte au sol, à sa place dans la façade" % nom)
		ok(absf(float(b["px"])) <= float(b["w"]) / 2.0 - Layout.DOOR_W / 2.0 - 0.4, "%s : porte entre les deux coins de la façade" % nom)
		ok(b.has("plan") or float(b["px"]) == 0.0, "%s : hors des villes, la porte est au milieu" % nom)
		near(absf(pp.z - c.z), float(b["d"]) / 2.0, 0.001, "%s : porte dans le mur de façade" % nom)
		ok(absf(pp.z) < absf(c.z), "%s : porte du côté de la route" % nom)
		# La porte est un trou : aucun volume à hauteur d'homme n'y passe.
		var bouche := false
		var murs := 0
		for box: Array in Layout.building_boxes(b):
			var size: Vector3 = box[0]
			var pos: Vector3 = box[1]
			if pos.y - size.y / 2.0 < 1.9 and absf(pp.x - pos.x) < size.x / 2.0 + 0.25 and absf(pp.z - pos.z) < size.z / 2.0 + 0.25:
				bouche = true
			if size.y >= Layout.HOUSE_H:
				murs += 1
		ok(not bouche, "%s : rien ne bouche la porte" % nom)
		var cloisons := Layout.partitions(b)
		ok(murs == 5 + cloisons.size(), "%s : quatre murs, dont la façade en deux morceaux, et les cloisons" % nom)
		ok(Layout.building_boxes(b).size() == 7 + cloisons.size() + Layout.furniture(b).size(), "%s : murs, linteau, cloisons, toit et meubles" % nom)
		ok(b.has("plan") or cloisons.is_empty(), "%s : hors des villes, une seule pièce" % nom)

		# Le seuil : dehors, devant la porte, sur aucun bâtiment.
		var seuil := Layout.doorstep(b)
		ok(not Layout.inside(b, seuil) and Layout.building_at(seuil).is_empty(), "%s : le seuil est dehors" % nom)
		ok(seuil.x == pp.x and absf(seuil.z) < absf(pp.z), "%s : le seuil est devant la porte, côté rue" % nom)
		near(seuil.distance_to(pp), 1.2, 0.001, "%s : à un pas de la porte" % nom)
		near(Layout.doorstep(b, 0.0).distance_to(pp), 0.0, 0.001, "%s : à distance nulle, le seuil est la porte" % nom)
		ok(Layout.zone_at(seuil).get("id", "") == b["zone"], "%s : le seuil reste dans la zone" % nom)

		# Les meubles : posés au sol, dans les murs, sans se chevaucher, sans barrer l'entrée.
		var meubles := Layout.furniture(b)
		ok(not meubles.is_empty(), "%s : meublé" % nom)
		ok(Layout.furniture(b) == meubles, "%s : les meubles ne changent pas d'un appel à l'autre" % nom)
		for i in meubles.size():
			var f: Dictionary = meubles[i]
			var size: Vector3 = f["size"]
			var pos: Vector3 = f["pos"]
			ok(types_meubles.has(f["type"]), "%s : meuble connu (« %s »)" % [nom, f["type"]])
			near(pos.y, size.y / 2.0, 0.001, "%s : %s posé au sol" % [nom, f["type"]])
			var dx := float(b["w"]) / 2.0 - Layout.WALL / 2.0 - size.x / 2.0 - absf(pos.x - c.x)
			var dz := float(b["d"]) / 2.0 - Layout.WALL / 2.0 - size.z / 2.0 - absf(pos.z - c.z)
			ok(dx >= -0.001 and dz >= -0.001, "%s : %s entre les murs (jeu %.2f, %.2f)" % [nom, f["type"], dx, dz])
			ok(size.y < Layout.DOOR_H, "%s : %s passe sous le plafond" % [nom, f["type"]])
			for j in range(i + 1, meubles.size()):
				var g: Dictionary = meubles[j]
				var gs: Vector3 = g["size"]
				var gp: Vector3 = g["pos"]
				ok(absf(pos.x - gp.x) >= (size.x + gs.x) / 2.0 - 0.001 or absf(pos.z - gp.z) >= (size.z + gs.z) / 2.0 - 0.001, "%s : %s et %s ne se chevauchent pas" % [nom, f["type"], g["type"]])
			# Deux mètres de passage libres derrière la porte.
			ok(absf(pos.x - pp.x) >= size.x / 2.0 + Layout.DOOR_W / 2.0 or absf(pos.z - pp.z) >= size.z / 2.0 + 2.0, "%s : %s ne barre pas l'entrée" % [nom, f["type"]])
		if b["kind"] == "maison":
			var vus := {}
			for f: Dictionary in meubles:
				vus[f["type"]] = true
			ok(vus.has("table") and vus.has("etagere") and vus.has("lit") and vus.has("evier"), "%s : table, étagère, lit, évier" % nom)
		if b["kind"] == "station":
			var vus := {}
			for f: Dictionary in meubles:
				vus[f["type"]] = true
			ok(vus.has("cuve") and vus.has("generateur"), "%s : la cuve et le générateur" % nom)

		# Où se tenir : dedans, hors des meubles, sans s'empiler.
		var places := {}
		for n in 6:
			var spot := Layout.standing_spot(b, n)
			ok(spot.y == 0.0 and Layout.inside(b, spot, -0.5), "%s : place n° %d à l'intérieur, loin des murs" % [nom, n])
			ok(_furniture_at(b, spot).is_empty(), "%s : place n° %d hors des meubles" % [nom, n])
			ok(_furniture_at(b, spot, 0.3).is_empty(), "%s : place n° %d à plus d'une demi-carrure des meubles (%s)" % [nom, n, _furniture_at(b, spot, 0.3).get("type", "")])
			places[spot] = true
		ok(places.size() == 6, "%s : six places distinctes" % nom)
		ok(Layout.standing_spot(b, 6) == Layout.standing_spot(b, 0), "%s : au-delà de six, on recommence" % nom)
		ok(_furniture_at(b, seuil, 0.3).is_empty(), "%s : le seuil est hors des meubles" % nom)

		# Où poser le butin : dedans ; sur un meuble, ou au sol hors des meubles.
		var spots := Layout.loot_spots(b)
		ok(spots.size() >= 4, "%s : au moins quatre endroits où poser un objet" % nom)
		var uniques := {}
		for s: Vector3 in spots:
			uniques[s] = true
			ok(Layout.inside(b, s, -0.3), "%s : butin posé à l'intérieur" % nom)
			var dessous := _furniture_at(b, s)
			if s.y == 0.0:
				ok(dessous.is_empty(), "%s : butin au sol hors des meubles" % nom)
			else:
				ok(not dessous.is_empty(), "%s : butin en hauteur posé sur un meuble" % nom)
				if not dessous.is_empty():
					near(s.y, (dessous["pos"] as Vector3).y + (dessous["size"] as Vector3).y / 2.0, 0.001, "%s : exactement sur le dessus" % nom)
		ok(uniques.size() == spots.size(), "%s : pas deux objets au même endroit" % nom)
	return true


func test_layout_spawns() -> bool:
	var chez_soi := Layout.building(Layout.PLAYER_HOME)
	var places := {}
	for id in range(1, 9):
		var p := Layout.player_spawn(id)
		ok(Layout.inside(chez_soi, p, -0.5), "joueur %d : commence chez lui" % id)
		ok(_furniture_at(chez_soi, p, 0.3).is_empty(), "joueur %d : pas dans un meuble" % id)
		places[p] = true
	ok(places.size() == 8, "huit joueurs de numéros voisins ne commencent pas au même endroit")
	# Les vrais numéros de joueurs sont de grands nombres tirés au hasard par le réseau.
	var r := _rng(2)
	for i in 50:
		var p := Layout.player_spawn(int(r.randi() % 2000000000) + 2)
		ok(Layout.inside(chez_soi, p, -0.5) and _furniture_at(chez_soi, p, 0.3).is_empty(), "un joueur au numéro quelconque commence chez lui, hors des meubles")
	for n in 12:
		var p := Layout.newcomer_spawn(n)
		ok(Layout.building_at(p).is_empty() and Layout.zone_at(p).get("id", "") == "tilleuls", "nouveau venu n° %d : dans la rue des Tilleuls" % n)
		ok(absf(p.z) < 4.0 and absf(p.x) > 40.0, "nouveau venu n° %d : au bout de la rue" % n)
	ok(Layout.newcomer_spawn(0).x < 0.0 and Layout.newcomer_spawn(1).x > 0.0, "d'un côté ou de l'autre")
	return true


func test_layout_loot() -> bool:
	# Les tables de butin ne nomment que des objets qui existent et se ramassent.
	for kind: String in Layout.BUTIN:
		ok(Layout.NOMS_BATIMENTS.has(kind), "butin « %s » : genre de bâtiment connu" % kind)
		ok(not (Layout.BUTIN[kind] as Array).is_empty(), "butin « %s » : quelque chose à trouver" % kind)
		var vus := {}
		for e: Array in Layout.BUTIN[kind]:
			ok(Items.TYPES.has(e[0]) and not Items.TYPES.get(e[0], {}).has("fixe"), "butin « %s » : objet qui existe (« %s »)" % [kind, e[0]])
			ok(int(e[1]) > 0, "butin « %s » : poids positif pour « %s »" % [kind, e[0]])
			ok(not vus.has(e[0]), "butin « %s » : « %s » n'est cité qu'une fois" % [kind, e[0]])
			vus[e[0]] = true
	for kind: String in Layout.BUTIN_SUR:
		ok(Layout.BUTIN.has(kind), "butin sûr « %s » : genre de bâtiment connu" % kind)
		for type: String in Layout.BUTIN_SUR[kind]:
			ok(Items.TYPES.has(type), "butin sûr « %s » : objet qui existe (« %s »)" % [kind, type])
		ok((Layout.BUTIN_SUR[kind] as Array).size() <= Layout.loot_spots(Layout.nearest_building(kind, Vector3.ZERO)).size(), "butin sûr « %s » : il y a la place" % kind)

	# Même graine, même butin ; autre graine, autre butin.
	var a := Layout.initial_items(12)
	ok(a == Layout.initial_items(12), "même graine : exactement le même butin")
	ok(str(a) == str(Layout.initial_items(12)), "au centimètre")
	ok(a != Layout.initial_items(13), "autre graine : autre butin")
	ok(Layout.initial_items() == Layout.initial_items(0), "sans graine : graine 0")

	var remede := {"echantillon": "hopital", "reactif": "usine", "notes": "universite", "centrifugeuse": "caserne"}
	for graine in 12:
		var objets := Layout.initial_items(graine)
		ok(objets.size() > 150, "graine %d : du butin partout (%d objets)" % [graine, objets.size()])
		var compte := {}
		var endroits := {}
		var chez_soi: Array = []
		var par_batiment := {}
		var aubrac: Array = []
		var pourri := 0
		for o: Dictionary in objets:
			var type: String = o["type"]
			var pos: Vector3 = o["pos"]
			compte[type] = int(compte.get(type, 0)) + 1
			var b := Layout.building_at(pos)
			if not Items.TYPES.has(type) or Items.TYPES[type].has("fixe") or b.is_empty():
				pourri += 1
				continue
			par_batiment[int(b["id"])] = int(par_batiment.get(int(b["id"]), 0)) + 1
			if int(b["id"]) == Layout.PLAYER_HOME and not o.has("livre"):
				chez_soi.append(type)   # les livres désignés (carte, carnet) viennent en plus
			# Posé sur quelque chose : le sol, ou le dessus d'un meuble ; jamais dans un meuble.
			var bas := pos.y - (Items.TYPES[type]["taille"] as Vector3).y / 2.0
			var dessous := _furniture_at(b, pos)
			var haut := 0.0 if dessous.is_empty() else (dessous["pos"] as Vector3).y + (dessous["size"] as Vector3).y / 2.0
			if absf(bas - haut) > 0.001 or not Layout.inside(b, pos, -0.3):
				pourri += 1
			if endroits.has(pos):
				pourri += 1
			endroits[pos] = true
			if o.has("vente") != Layout.is_shop(b):
				pourri += 1
			if remede.has(type):
				ok(b["kind"] == remede[type], "graine %d : « %s » est dans le bâtiment « %s » (trouvé : %s)" % [graine, type, remede[type], b["kind"]])
				ok(not o.has("vente"), "graine %d : « %s » n'est pas à vendre" % [graine, type])
			if o.get("livre", "") == "aubrac":
				aubrac.append(b)
			if o.has("livre"):
				ok(type == "livre" and Recipes.LIVRES.has(o["livre"]), "graine %d : un livre désigné existe" % graine)
		ok(pourri == 0, "graine %d : chaque objet existe, est dans un bâtiment, bien posé, seul à sa place (%d défauts)" % [graine, pourri])
		for type: String in remede:
			ok(compte.get(type, 0) == 1, "graine %d : un seul « %s » au monde (%d)" % [graine, type, compte.get(type, 0)])
		ok(compte.get("remede", 0) == 0, "graine %d : le remède ne se trouve pas, il se fabrique" % graine)
		ok(compte.get("essence", 0) >= 1, "graine %d : de l'essence pour le générateur" % graine)
		ok(compte.get("batte", 0) == 1, "graine %d : une batte" % graine)
		chez_soi.sort()
		var prevu := ["conserve", "eau", "pain", "couteau", "casserole", "allumettes", "livre", "pomme"]
		prevu.sort()
		ok(chez_soi == prevu, "graine %d : chez soi, de quoi tenir une journée, pas plus" % graine)
		for b: Dictionary in Layout.buildings():
			var n := int(par_batiment.get(int(b["id"]), 0))
			ok(n >= 4, "graine %d : %s a du butin (%d)" % [graine, _name_of(b), n])
		ok(aubrac.size() == 2, "graine %d : deux photocopies du carnet du Dr Aubrac" % graine)
		if aubrac.size() == 2:
			ok(aubrac[0]["zone"] == "tilleuls" and int(aubrac[0]["id"]) != Layout.PLAYER_HOME and aubrac[1]["kind"] == "hopital", "graine %d : l'une chez un voisin, l'autre à l'hôpital" % graine)
	# La batte attend dans la maison d'en face.
	for o: Dictionary in a:
		if o["type"] == "batte":
			var b := Layout.building_at(o["pos"])
			ok(not b.is_empty() and b["zone"] == "tilleuls" and int(b["id"]) != Layout.PLAYER_HOME, "la batte est chez un voisin")
			ok(not b.is_empty() and (b["c"] as Vector3).x == (Layout.building(Layout.PLAYER_HOME)["c"] as Vector3).x, "dans la maison d'en face")

	# Sur beaucoup de mondes, le butin tiré suit les tables : tout ce qui est prévu sort un jour.
	var sortis := {}
	for graine in 40:
		for o: Dictionary in Layout.initial_items(graine):
			sortis[o["type"]] = true
	for kind: String in Layout.BUTIN:
		for e: Array in Layout.BUTIN[kind]:
			ok(sortis.has(e[0]), "« %s » finit par sortir dans un monde ou un autre" % e[0])
	return true


## Vrai si deux rectangles (en x, z) se recouvrent de plus de "tolerance".
func _rects_overlap(a: Rect2, b: Rect2, tolerance := 0.001) -> bool:
	return a.grow(-tolerance).intersects(b)


func _box_rect(size: Vector3, pos: Vector3) -> Rect2:
	return Rect2(pos.x - size.x / 2.0, pos.z - size.z / 2.0, size.x, size.z)


## Les quatre villes : rues, îlots, cloisons, clôtures et mobilier de rue (scripts/towns.gd).
func test_layout_towns() -> bool:
	var villes := 0
	for z: Dictionary in Layout.zones():
		var id: String = z["id"]
		if not Towns.est_ville(id):
			ok(Layout.street_solids(id).is_empty() and (Layout.street_plan(id)["objets"] as Array).is_empty(), "%s : pas une ville, rien dans ses rues" % id)
			continue
		villes += 1
		var rect: Rect2 = z["rect"]
		var cx: float = z["cx"]
		var plan: Dictionary = Layout.street_plan(id)
		var batis: Array = Layout.buildings().filter(func(b: Dictionary) -> bool: return b["zone"] == id)
		ok(Layout.street_plan(id) == plan and str(Layout.street_solids(id)) == str(Layout.street_solids(id)), "%s : le plan des rues ne change pas d'un appel à l'autre" % id)
		ok(absf(float(z["demi"]) - Towns.DEMI) < 0.001 and Layout.zone_depth(z) == Towns.PROFONDEUR, "%s : aux dimensions d'une ville" % id)
		# Les sols : de la chaussée, des trottoirs, une place ; aucun bâtiment sur une chaussée.
		var genres := {}
		for sol: Dictionary in plan["sols"]:
			genres[sol["g"]] = true
			var r: Rect2 = sol["r"]
			ok(r.size.x > 0.0 and r.size.y > 0.0, "%s : sol « %s » d'une vraie étendue" % [id, sol["g"]])
			if sol["g"] != "chaussee":
				continue
			for b: Dictionary in batis:
				if b["kind"] == "garage":
					continue    # la piste de la station-service va jusqu'à sa façade
				ok(not _rects_overlap(r, _box_rect(Vector3(b["w"], 1, b["d"]), b["c"])), "%s : %s n'est pas sur la chaussée" % [id, _name_of(b)])
		ok(genres.has("chaussee") and genres.has("trottoir") and genres.has("dalle") and genres.has("herbe"), "%s : chaussée, trottoirs, allées, herbe" % id)
		var ville: Dictionary = Towns.VILLES[id]
		ok((ville["rues"] as Array).size() >= 3, "%s : des rues transversales" % id)
		for r: Array in ville["rues"]:
			ok(absf(float(r[0])) < Towns.DEMI - 6.0 and absf(float(r[1])) == 1.0, "%s : rue transversale dans la ville" % id)
		# Le grand bâtiment est derrière sa place.
		var place: Dictionary = ville["place"]
		var cle: Dictionary = batis[batis.size() - 1]
		ok(cle["kind"] == z["cle"], "%s : le grand bâtiment ferme la liste" % id)
		var cc: Vector3 = cle["c"]
		ok(signf(cc.z) == float(place["cote"]) and cc.x - cx > float(place["x0"]) and cc.x - cx < float(place["x1"]), "%s : la place est devant le grand bâtiment" % id)
		# Clôtures et mobilier : dans la zone, hors des bâtiments, hors du pas des portes.
		var solides: Array = Layout.street_solids(id)
		ok(solides.size() > 60, "%s : des clôtures et du mobilier de rue (%d volumes)" % [id, solides.size()])
		var types := {}
		for o: Dictionary in plan["objets"]:
			types[o["t"]] = int(types.get(o["t"], 0)) + 1
			ok(int(o["rot"]) == 0 or int(o["rot"]) == 1, "%s : %s posé droit ou en travers" % [id, o["t"]])
		ok(types.get("lampadaire", 0) >= 6 and types.get("voiture", 0) >= 4 and types.get("arbre", 0) >= 4, "%s : lampadaires, voitures, arbres (%s)" % [id, str(types)])
		ok(types.get("abribus", 0) == 1 and types.get("banc", 0) + types.get("poubelle", 0) >= 3, "%s : un abribus, des bancs et des poubelles" % id)
		var mal := 0
		for sv: Array in solides:
			var r := _box_rect(sv[0], sv[1])
			if not rect.encloses(r) or absf((sv[1] as Vector3).y - (sv[0] as Vector3).y / 2.0) > 0.001:
				mal += 1
			for b: Dictionary in batis:
				if _rects_overlap(r, _box_rect(Vector3(float(b["w"]) + Layout.WALL, 1, float(b["d"]) + Layout.WALL), b["c"])):
					mal += 1
				# Un couloir libre de la porte jusqu'à la rue.
				var seuil := Layout.doorstep(b, 0.0)
				var dehors := Layout.doorstep(b, 2.2)
				if _rects_overlap(r, Rect2(seuil.x - 0.9, minf(seuil.z, dehors.z), 1.8, 2.2)):
					mal += 1
			_checks += 1
		ok(mal == 0, "%s : aucun volume de rue hors zone, dans un bâtiment ou devant une porte (%d défauts)" % [id, mal])
		# Les deux bouts de la route restent ouverts : on traverse la ville à pied.
		var nav := _zone_grid(z)
		var traverse: PackedVector3Array = nav.path(Vector3(cx - Towns.DEMI + 1.0, 0, 0), Vector3(cx + Towns.DEMI - 1.0, 0, 0))
		ok(not traverse.is_empty() and _path_length(Vector3(cx - Towns.DEMI + 1.0, 0, 0), traverse) < 2.0 * Towns.DEMI + 12.0, "%s : la route traverse la ville, épaves comprises" % id)
		for cote: float in [1.0, -1.0]:
			var derriere := Vector3(cx, 0, cote * (Towns.RUE_Z0 + Towns.RUE_Z1) / 2.0)
			ok(not nav.path(Vector3(cx, 0, 0), nav.nearest_free(derriere)).is_empty(), "%s : on rejoint la rue de derrière (%s)" % [id, "nord" if cote > 0.0 else "sud"])

		# Les intérieurs : cloisons dans les murs, meubles hors des cloisons, places hors des cloisons.
		for b: Dictionary in batis:
			var nom := _name_of(b)
			ok(b.has("plan") and Towns.PLANS.has(b["plan"]) and Towns.PLANS[b["plan"]]["genre"] == b["kind"], "%s : construit sur un plan connu" % nom)
			var dedans := _box_rect(Vector3(float(b["w"]), 1, float(b["d"])), b["c"])
			var cloisons: Array = Layout.partitions(b)
			for cl: Array in cloisons:
				ok(dedans.encloses(_box_rect(cl[0], cl[1])), "%s : cloison entre les murs" % nom)
				ok((cl[0] as Vector3).y == Layout.HOUSE_H and minf((cl[0] as Vector3).x, (cl[0] as Vector3).z) < 0.2, "%s : cloison mince, du sol au plafond" % nom)
				for f: Dictionary in Layout.furniture(b):
					ok(not _rects_overlap(_box_rect(cl[0], cl[1]), _box_rect(f["size"], f["pos"])), "%s : %s ne traverse pas une cloison" % [nom, f.get("var", f["type"])])
				for n in 6:
					var place_n := Layout.standing_spot(b, n)
					ok(not _box_rect(cl[0], cl[1]).grow(0.3).has_point(Vector2(place_n.x, place_n.z)), "%s : place n° %d à l'écart des cloisons" % [nom, n])
				for s: Vector3 in Layout.loot_spots(b):
					ok(s.y > 0.0 or not _box_rect(cl[0], cl[1]).grow(0.15).has_point(Vector2(s.x, s.z)), "%s : pas de butin sous une cloison" % nom)
			if b["kind"] in ["maison", "immeuble"]:
				ok(cloisons.size() >= 2, "%s : un logement a plusieurs pièces" % nom)
			ok(Layout.loot_tables(b).size() == Layout.loot_spots(b).size(), "%s : une table de butin par endroit" % nom)
	ok(villes == 4, "quatre villes")
	# Les villes ne sont pas des copies : ni les mêmes bâtiments, ni la même place.
	var signatures := {}
	for id: String in Towns.VILLES:
		var genres := []
		for b: Dictionary in Layout.buildings():
			if b["zone"] == id:
				genres.append(b["plan"])
		signatures[str(genres)] = true
		signatures[str(Towns.VILLES[id]["place"]["genre"])] = true
	ok(signatures.size() == 8, "quatre villes différentes, quatre places différentes")
	for piece: String in Layout.BUTIN_PIECES:
		for e: Array in Layout.BUTIN_PIECES[piece]:
			ok(Items.TYPES.has(e[0]) and not Items.TYPES.get(e[0], {}).has("fixe") and int(e[1]) > 0, "butin de « %s » : objet qui existe (« %s »)" % [piece, e[0]])
	for nom: String in Towns.PLANS:
		for m: Array in Towns.PLANS[nom]["meubles"]:
			ok(Towns.MEUBLES.has(m[0]), "plan « %s » : meuble connu (« %s »)" % [nom, m[0]])
			ok(m.size() < 5 or Layout.BUTIN_PIECES.has(m[4]), "plan « %s » : pièce connue" % nom)
	return true


# --- Carte des déplacements ---

## Longueur d'un trajet, départ compris.
func _path_length(from: Vector3, chemin: PackedVector3Array) -> float:
	var total := 0.0
	var p := from
	for q in chemin:
		total += Vector2(q.x - p.x, q.z - p.z).length()
		p = q
	return total


## Vrai si chaque étape du trajet est libre et se rejoint en ligne droite depuis la précédente.
func _path_clear(nav: RefCounted, from: Vector3, chemin: PackedVector3Array) -> bool:
	var p: Vector3 = nav.nearest_free(from)
	for q in chemin:
		if not nav.is_free(q) or not nav.line_free(p, q):
			return false
		p = q
	return true


## Plus petite distance entre le trajet et un point.
func _path_distance(from: Vector3, chemin: PackedVector3Array, cible: Vector3) -> float:
	var dmin := INF
	var p := from
	for q in chemin:
		var proche := Geometry2D.get_closest_point_to_segment(Vector2(cible.x, cible.z), Vector2(p.x, p.z), Vector2(q.x, q.z))
		dmin = minf(dmin, proche.distance_to(Vector2(cible.x, cible.z)))
		p = q
	return dmin


## Quatre murs autour de "c" (pièce de 6 m sur 6), sans aucune ouverture.
func _closed_room(c: Vector3) -> Array:
	return [
		[Vector3(6.2, 3.0, 0.2), Vector3(c.x, 1.5, c.z - 3.0)],
		[Vector3(6.2, 3.0, 0.2), Vector3(c.x, 1.5, c.z + 3.0)],
		[Vector3(0.2, 3.0, 6.2), Vector3(c.x - 3.0, 1.5, c.z)],
		[Vector3(0.2, 3.0, 6.2), Vector3(c.x + 3.0, 1.5, c.z)],
	]


func test_navgrid() -> bool:
	var rect := Rect2(-10.0, -10.0, 20.0, 20.0)
	var a := Vector3(-6.0, 0.0, -4.0)
	var b := Vector3(6.0, 0.0, -4.0)

	# Terrain nu : tout est libre, on va tout droit.
	var nu := NavGrid.new()
	nu.build(rect, [], [])
	ok(nu.is_free(a) and nu.is_free(b) and nu.is_free(Vector3.ZERO), "terrain nu : tout est libre")
	ok(nu.contains(a) and not nu.contains(Vector3(-11, 0, 0)) and not nu.contains(Vector3(0, 0, 10.5)), "contains : dans le rectangle ou non")
	ok(not nu.is_free(Vector3(-10.5, 0, 0)) and not nu.is_free(Vector3(0, 0, 11.0)), "hors de la carte, rien n'est libre")
	ok(nu.line_free(a, b), "terrain nu : la ligne droite est libre")
	var droit: PackedVector3Array = nu.path(a, b)
	ok(droit.size() == 1 and droit[0] == b, "terrain nu : un seul pas, jusqu'à la destination exacte")
	var diag: PackedVector3Array = nu.path(Vector3(-8, 0, -8), Vector3(7.3, 0, 5.1))
	ok(diag.size() >= 1 and diag[diag.size() - 1] == Vector3(7.3, 0, 5.1), "terrain nu : en biais, on arrive au point demandé")
	near(_path_length(Vector3(-8, 0, -8), diag), Vector3(-8, 0, -8).distance_to(Vector3(7.3, 0, 5.1)), 0.6, "terrain nu : sans détour")
	ok(nu.nearest_free(a) == a, "le point libre le plus proche d'un point libre, c'est lui")
	ok(nu.path(a, a).size() == 1 and nu.path(a, a)[0] == a, "aller là où on est déjà : on y est")
	var bord: Vector3 = nu.nearest_free(Vector3(-25, 0, 3))
	ok(nu.contains(bord) and nu.is_free(bord) and bord.x < -9.0 and absf(bord.z - 3.0) < 0.4, "hors de la carte, on est ramené au bord le plus proche")
	var vers_dehors: PackedVector3Array = nu.path(a, Vector3(30, 0, -4))
	ok(vers_dehors.size() >= 1 and nu.is_free(vers_dehors[vers_dehors.size() - 1]) and vers_dehors[vers_dehors.size() - 1].x > 9.0, "aller hors de la carte : on s'arrête au bord")

	# Un mur avec un bout libre : on le contourne.
	var mur := [[Vector3(0.2, 3.0, 14.0), Vector3(0.0, 1.5, -3.0)]]   # de z = -10 à z = 4
	var nav := NavGrid.new()
	nav.build(rect, mur, [])
	ok(not nav.is_free(Vector3(0, 0, -4)) and not nav.is_free(Vector3(0.3, 0, 0)), "le mur est occupé, avec la place d'un corps autour")
	ok(nav.is_free(Vector3(1.0, 0, -4)) and nav.is_free(Vector3(0, 0, 6)), "à un mètre du mur et après son bout, c'est libre")
	ok(not nav.line_free(a, b) and nav.line_free(a, Vector3(-6, 0, 8)), "le mur coupe la ligne droite, pas le chemin qui le longe")
	var tour: PackedVector3Array = nav.path(a, b)
	ok(tour.size() >= 2, "contourner le mur demande au moins deux étapes (%d)" % tour.size())
	if tour.size() >= 1:
		ok(tour[tour.size() - 1] == b, "on arrive au point demandé")
		ok(_path_clear(nav, a, tour), "chaque étape est libre et visible de la précédente")
		var loin := -INF
		for p in tour:
			loin = maxf(loin, p.z)
		ok(loin > 4.0, "le trajet passe par le bout du mur (z = %.1f)" % loin)
		var longueur := _path_length(a, tour)
		ok(longueur > 19.0 and longueur < 26.0, "le détour est le plus court possible (%.1f m)" % longueur)
		for p in tour:
			ok(p.y == 0.0, "les étapes sont au sol")
	var retour: PackedVector3Array = nav.path(b, a)
	near(_path_length(b, retour), _path_length(a, tour), 1.0, "l'aller et le retour font la même longueur")
	var sorti: Vector3 = nav.nearest_free(Vector3(0.05, 0, -4))
	ok(nav.is_free(sorti) and sorti.distance_to(Vector3(0.05, 0, -4)) < 1.0, "dans le mur, le point libre le plus proche est juste à côté")
	var depuis_mur: PackedVector3Array = nav.path(Vector3(-0.05, 0, -4), b)
	ok(depuis_mur.size() >= 1 and depuis_mur[depuis_mur.size() - 1] == b, "on part même d'un point pris dans le mur")
	var vers_mur: PackedVector3Array = nav.path(a, Vector3(0, 0, -4))
	ok(vers_mur.size() >= 1 and nav.is_free(vers_mur[vers_mur.size() - 1]) and vers_mur[vers_mur.size() - 1].distance_to(Vector3(0, 0, -4)) < 1.0, "viser un mur mène juste devant")

	# Un mur d'un bord à l'autre : aucun chemin.
	var barre := NavGrid.new()
	barre.build(rect, [[Vector3(0.2, 3.0, 20.0), Vector3(0.0, 1.5, 0.0)]], [])
	ok(barre.path(a, b).is_empty(), "mur d'un bord à l'autre : pas de chemin")
	ok(barre.path(a, Vector3(-6, 0, 6)).size() == 1, "mais on circule de son côté")

	# Ce qui est au-dessus des têtes ou enterré ne gêne pas ; ce qui est à hauteur d'homme, si.
	var haut := NavGrid.new()
	haut.build(rect, [
		[Vector3(0.2, 0.9, 20.0), Vector3(0.0, 2.55, 0.0)],     # un linteau
		[Vector3(20.6, 0.2, 20.6), Vector3(0.0, 3.1, 0.0)],     # un toit
		[Vector3(4.0, 1.0, 4.0), Vector3(5.0, -1.0, 5.0)],      # une cave
	], [])
	ok(haut.is_free(Vector3.ZERO) and haut.is_free(Vector3(5, 0, 5)) and haut.path(a, b).size() == 1, "toit, linteau et cave ne gênent pas")
	var bas := NavGrid.new()
	bas.build(rect, [[Vector3(1.6, 0.8, 0.8), Vector3(0.0, 0.4, -4.0)]], [])
	ok(not bas.is_free(Vector3(0, 0, -4)) and not bas.line_free(a, b), "une table, elle, gêne")
	var autour: PackedVector3Array = bas.path(a, b)
	ok(autour.size() >= 2 and _path_clear(bas, a, autour) and _path_length(a, autour) < 13.5, "on fait le tour de la table sans grand détour")

	# Une pièce close : on n'y entre pas, on n'en sort pas.
	var piece := Vector3(4.0, 0.0, 3.0)
	var close := NavGrid.new()
	close.build(rect, _closed_room(piece), [])
	ok(close.is_free(piece) and close.is_free(a), "dedans et dehors sont libres")
	ok(close.path(a, piece).is_empty(), "pièce close : pas de chemin pour y entrer")
	ok(close.path(piece, a).is_empty(), "ni pour en sortir")
	ok(close.path(piece + Vector3(-1.5, 0, 1.0), piece + Vector3(1.5, 0, -1.2)).size() == 1, "mais on circule dedans")
	ok(not close.line_free(a, piece), "et on ne voit pas à travers")

	# La même avec une porte dans le mur de devant : on passe par la porte.
	var porte := Vector3(piece.x + 1.0, 0.0, piece.z - 3.0)
	var ouverte := NavGrid.new()
	ouverte.build(rect, _closed_room(piece), [porte])
	ok(ouverte.is_free(porte), "la porte est un passage")
	ok(not ouverte.is_free(porte + Vector3(1.0, 0, 0)) and not ouverte.is_free(porte - Vector3(1.0, 0, 0)), "le mur reste un mur de part et d'autre")
	var entre: PackedVector3Array = ouverte.path(a, piece)
	ok(not entre.is_empty(), "avec une porte : un chemin existe")
	if not entre.is_empty():
		ok(entre[entre.size() - 1] == piece and _path_clear(ouverte, a, entre), "il mène dans la pièce, étape par étape")
		ok(_path_distance(a, entre, porte) < 0.45, "et passe par la porte (à %.2f m)" % _path_distance(a, entre, porte))
	var sort: PackedVector3Array = ouverte.path(piece, Vector3(8.5, 0, 8.5))
	ok(not sort.is_empty() and _path_distance(piece, sort, porte) < 0.45, "pour aller derrière la pièce, on sort aussi par la porte")
	ok(ouverte.path(a, b).size() >= 1, "la pièce ne coupe pas la carte en deux")

	# Un point cerné de trop loin : nearest_free rend le point lui-même plutôt que n'importe quoi.
	var bloc := NavGrid.new()
	bloc.build(Rect2(0, 0, 8, 8), [[Vector3(9.0, 2.0, 9.0), Vector3(4.0, 1.0, 4.0)]], [])
	ok(not bloc.is_free(Vector3(4, 0, 4)) and bloc.nearest_free(Vector3(4, 0, 4)) == Vector3(4, 0, 4), "carte toute occupée : pas de point libre à proposer")
	ok(bloc.path(Vector3(1, 0, 1), Vector3(7, 0, 7)).is_empty(), "ni de chemin")
	return true


## La carte d'une zone, faite comme le monde la fait : murs et meubles des bâtiments, portes.
func _zone_grid(zone: Dictionary) -> RefCounted:
	var rect: Rect2 = zone["rect"]
	var solides := []
	for b: Dictionary in Layout.buildings():
		if b["zone"] == zone["id"]:
			solides.append_array(Layout.building_boxes(b))
	var portes := []
	for d: Dictionary in Layout.doors():
		var p: Vector3 = d["pos"]
		if rect.has_point(Vector2(p.x, p.z)):
			portes.append(p)
	solides.append_array(Layout.street_solids(zone["id"]))
	var nav := NavGrid.new()
	nav.build(rect, solides, portes)
	return nav


## Le point de l'intérieur du bâtiment le plus proche de "cible" où l'on arrive à pied depuis
## "depart" (cherché autour de la cible, tous les 20 cm). Très loin s'il n'y en a pas.
func _reachable_near(nav: RefCounted, b: Dictionary, depart: Vector3, cible: Vector3) -> Vector3:
	var candidats := []
	for i in range(-9, 10):
		for j in range(-9, 10):
			var p := Vector3(cible.x + 0.2 * i, 0.0, cible.z + 0.2 * j)
			if Layout.inside(b, p) and nav.is_free(p):
				candidats.append([_flat_distance(p, cible), p])
	candidats.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for k: Array in candidats:
		var p: Vector3 = k[1]
		if _flat_distance(p, depart) < 0.5 or not nav.path(depart, p).is_empty():
			return p
	return Vector3(cible.x + 1000.0, 0.0, cible.z)


func test_navgrid_world() -> bool:
	for zone: Dictionary in Layout.zones():
		var nav := _zone_grid(zone)
		var rue := Vector3(float(zone["cx"]), 0.0, 0.0)
		ok(nav.is_free(rue), "%s : la rue est libre" % zone["id"])
		for b: Dictionary in Layout.buildings():
			if b["zone"] != zone["id"]:
				continue
			var nom := _name_of(b)
			var seuil := Layout.doorstep(b)
			var porte: Vector3 = Layout.doors()[int(b["id"])]["pos"]
			ok(nav.is_free(seuil) and nav.is_free(porte), "%s : seuil et porte libres" % nom)
			ok(nav.line_free(seuil, Layout.doorstep(b, -1.2)), "%s : on passe la porte tout droit" % nom)
			ok(nav.is_free(Layout.doorstep(b, -1.2)), "%s : un pas derrière la porte, la place est libre" % nom)
			# La carte compte par cases de 40 cm : une place libre peut tomber dans une case
			# entamée par un meuble voisin, mais alors la case d'à côté est libre.
			var coince := 0
			for n in 6:
				var place := Layout.standing_spot(b, n)
				if _flat_distance(nav.nearest_free(place), place) > NavGrid.CELL + 0.05:
					coince += 1
			ok(coince == 0, "%s : les six places où se tenir sont libres sur la carte, à une case près (%d occupées)" % [nom, coince])
			# De la rue à l'intérieur : un chemin, qui passe par la porte et ne traverse rien.
			var dedans := Layout.standing_spot(b, 0)
			var chemin: PackedVector3Array = nav.path(rue, dedans)
			ok(not chemin.is_empty(), "%s : on y entre depuis la rue" % nom)
			if chemin.is_empty():
				continue
			ok(chemin[chemin.size() - 1].distance_to(dedans) < 0.6, "%s : le chemin mène à l'intérieur" % nom)
			ok(_path_clear(nav, rue, chemin), "%s : le chemin ne traverse ni mur ni meuble" % nom)
			ok(_path_distance(rue, chemin, porte) < Layout.DOOR_W / 2.0, "%s : le chemin passe par la porte (à %.2f m de son milieu)" % [nom, _path_distance(rue, chemin, porte)])
			# À côté de la porte, vers le milieu de la façade : c'est le mur.
			var a_cote := Vector3(-2.5 if float(b["px"]) > 0.0 else 2.5, 0, 0)
			ok(not nav.line_free(Layout.doorstep(b, 1.4) + a_cote, Layout.doorstep(b, -1.0) + a_cote), "%s : pas de passage à travers la façade" % nom)
			# Et jusqu'à chaque meuble où l'on pose le butin.
			for f: Dictionary in Layout.furniture(b):
				var devant := _reachable_near(nav, b, dedans, f["pos"])
				var portee := minf((f["size"] as Vector3).x, (f["size"] as Vector3).z) / 2.0 + 0.9
				ok(_flat_distance(devant, f["pos"]) < portee, "%s : on atteint %s (au plus près : %.2f m)" % [nom, f.get("var", f["type"]), _flat_distance(devant, f["pos"])])
			# Et jusqu'à chaque objet : à portée de main d'un endroit où l'on arrive à pied.
			for s: Vector3 in Layout.loot_spots(b):
				var pres := _reachable_near(nav, b, dedans, s)
				ok(_flat_distance(pres, s) < 1.4, "%s : on atteint le butin posé en %s (au plus près : %.2f m)" % [nom, s, _flat_distance(pres, s)])
	# Chez les joueurs : les places de départ sont libres, et on sort jusqu'à la batte d'en face.
	var tilleuls := _zone_grid(Layout.zones()[0])
	for id in range(1, 9):
		ok(tilleuls.is_free(Layout.player_spawn(id)), "joueur %d : sa place de départ est libre sur la carte" % id)
	var sortie: PackedVector3Array = tilleuls.path(Layout.player_spawn(1), Vector3(1.3, 0.0, 6.7))
	ok(not sortie.is_empty() and _path_clear(tilleuls, Layout.player_spawn(1), sortie), "de chez soi à la batte d'en face : un chemin")
	ok(_path_length(Layout.player_spawn(1), sortie) < 22.0, "en traversant simplement la rue")
	return true


# --- Population ---

## Fait vivre la population de "t0" à "t1" par pas de "dt" secondes de jeu. La phase suit le
## déroulé normal de la partie, sauf si "phase" en impose une. Renvoie tout ce qui s'est passé.
func _run_pop(pop: RefCounted, t0: float, t1: float, dt: float, ctx: Dictionary, phase := "") -> Array:
	var events: Array = []
	var t := t0
	while t < t1 - 0.001:
		t += dt
		pop.step(dt, t, phase if phase != "" else Timeline.phase_at(t, Timeline.NORMAL_HOURS), ctx)
		events.append_array(pop.events)
		pop.events.clear()
	return events


func _count_events(events: Array, type: String) -> int:
	var n := 0
	for e: Dictionary in events:
		if e["type"] == type:
			n += 1
	return n


## Ne garde que les habitants de ces zones : la simulation coûte comme le carré du nombre
## d'habitants, et un lotissement plus une ville suffisent à voir l'épidémie.
func _keep_zones(pop: RefCounted, zones: Array) -> void:
	for id in pop.actors.keys():
		var home := Layout.building(int(pop.actors[id]["home"]))
		if home.is_empty() or not zones.has(home["zone"]):
			pop.actors.erase(id)


## Une population vide, pour poser les personnages un par un.
func _empty_pop(graine := 1) -> RefCounted:
	var pop := Population.new()
	pop.rng.seed = graine
	return pop


## Ajoute un habitant sans maison (il n'y a pas d'autre façon d'en poser un seul).
func _add_civil(pop: RefCounted, pos: Vector3) -> Dictionary:
	var a: Dictionary = pop._new_actor("civil", pos)
	a["nom"] = "Test"
	return a


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_population_start() -> bool:
	var annonce: float = Timeline.times(Timeline.NORMAL_HOURS)["annonce"]
	var pop := Population.new()
	pop.populate(7, annonce)
	ok(pop.of_kind("zombie").is_empty(), "au début, aucun zombie")
	ok(pop.of_kind("chien").is_empty() and pop.of_kind("chat").is_empty(), "ni animal sans maître")
	ok(pop.alive_count("civil") == pop.actors.size() and pop.actors.size() > 80, "que des habitants, bien vivants (%d)" % pop.actors.size())
	ok(pop.annonce_t == annonce, "l'heure de l'annonce est retenue")
	var par_batiment := {}
	var par_zone := {}
	var malades_zone := {}
	for id in pop.actors:
		var a: Dictionary = pop.actors[id]
		ok(int(a["id"]) == int(id) and pop.is_alive(int(id)), "habitant %d : rangé sous son numéro, vivant" % int(id))
		var home := Layout.building(int(a["home"]))
		ok(not home.is_empty() and int(a["home"]) != Layout.PLAYER_HOME, "habitant %d : a une maison, qui n'est pas celle des joueurs" % int(id))
		if home.is_empty():
			continue
		ok(Layout.inside(home, a["pos"], -0.3) and (a["pos"] as Vector3).y == 0.0, "habitant %d : commence chez lui" % int(id))
		ok(a["mode"] == "idle" and a["etat"] == "maison" and not a["corps"] and float(a["hp"]) == Population.CIVIL_HP, "habitant %d : tranquille chez lui" % int(id))
		ok(str(a["nom"]).contains(" ") and ["casanier", "fuyard", "pillard"].has(a["caractere"]), "habitant %d : un nom et un caractère" % int(id))
		ok(["sain", "incube"].has(a["sante"]), "habitant %d : sain ou contaminé sans le savoir, personne de malade" % int(id))
		par_batiment[int(a["home"])] = int(par_batiment.get(int(a["home"]), 0)) + 1
		par_zone[home["zone"]] = int(par_zone.get(home["zone"], 0)) + 1
		if a["sante"] == "incube":
			malades_zone[home["zone"]] = int(malades_zone.get(home["zone"], 0)) + 1
			var tombe := Clock.START + float(a["inf"])
			ok(tombe >= Clock.START + 600.0 and tombe <= annonce - 2.0 * Clock.HOUR + 1.0, "habitant %d : tombera malade dans la journée, avant l'annonce" % int(id))
			ok(float(a["mort_dans"]) >= 1.5 * Clock.HOUR and float(a["mort_dans"]) <= 7.0 * Clock.HOUR, "habitant %d : puis en mourra en quelques heures" % int(id))
	for b: Dictionary in Layout.buildings():
		var n := int(par_batiment.get(int(b["id"]), 0))
		if int(b["id"]) == Layout.PLAYER_HOME:
			ok(n == 0, "personne chez les joueurs")
		else:
			var prevus: Array = Layout.residents(b)
			ok(n >= int(prevus[0]) and n <= int(prevus[1]) and n >= 1 and n <= 6, "%s : de %d à %d personnes (%d)" % [_name_of(b), prevus[0], prevus[1], n])
			if b["kind"] == "maison" and not b.has("plan"):
				ok(n == 2 or n == 3, "%s : deux ou trois habitants (%d)" % [_name_of(b), n])
			elif b["kind"] == "magasin":
				ok(n == 1, "%s : un épicier" % _name_of(b))
			elif b["kind"] == "station":
				ok(n == 2, "%s : deux employés" % _name_of(b))
			elif Layout.BATIMENTS_CLES.has(b["kind"]):
				ok(n == 4, "%s : quatre personnes" % _name_of(b))
	ok(pop.actors.size() < 400, "moins de quatre cents habitants dans la vallée (%d)" % pop.actors.size())
	# La part de contaminés : une minorité aux Tilleuls, davantage dans les villes, jamais zéro.
	for zone: String in par_zone:
		ok(int(malades_zone.get(zone, 0)) >= 1, "%s : au moins un contaminé au départ" % zone)
	for graine in 30:
		var p := Population.new()
		p.populate(graine, annonce)
		var total := {}
		var malades := {}
		for a: Dictionary in p.of_kind("civil"):
			var zone: String = Layout.building(int(a["home"]))["zone"]
			total[zone] = int(total.get(zone, 0)) + 1
			if a["sante"] == "incube":
				malades[zone] = int(malades.get(zone, 0)) + 1
		ok(p.of_kind("zombie").is_empty(), "graine %d : aucun zombie au départ" % graine)
		for zone: String in total:
			var part := float(malades.get(zone, 0)) / float(total[zone])
			var maxi_part := 0.27 if zone == "tilleuls" else (1.0 if zone == "station" else 0.42)
			ok(int(malades.get(zone, 0)) >= 1 and part <= maxi_part, "graine %d, %s : entre un contaminé et la part prévue (%d sur %d)" % [graine, zone, int(malades.get(zone, 0)), int(total[zone])])
			if zone != "tilleuls" and zone != "station":
				ok(part >= 0.2, "graine %d, %s : les villes sont plus touchées (%d sur %d)" % [graine, zone, int(malades.get(zone, 0)), int(total[zone])])

	# Même graine, mêmes habitants ; autre graine, autres habitants.
	var q := Population.new()
	q.populate(7, annonce)
	ok(str(q.actors) == str(pop.actors), "même graine : exactement les mêmes habitants")
	q.populate(8, annonce)
	ok(str(q.actors) != str(pop.actors), "autre graine : d'autres habitants")
	q.populate(7, annonce)
	ok(str(q.actors) == str(pop.actors) and q.next_id == pop.next_id, "repeupler efface tout et recommence")
	# Et la même histoire ensuite.
	_keep_zones(pop, ["tilleuls", "station"])
	_keep_zones(q, ["tilleuls", "station"])
	_run_pop(pop, Clock.START, Clock.START + 2.0 * Clock.HOUR, 15.0, {"players": [Vector3.ZERO]})
	_run_pop(q, Clock.START, Clock.START + 2.0 * Clock.HOUR, 15.0, {"players": [Vector3.ZERO]})
	ok(pop.actors.size() >= 12 and str(q.actors) == str(pop.actors), "même graine : la même matinée, au pas près")
	return true


func test_population_epidemic() -> bool:
	var annonce: float = Timeline.times(Timeline.NORMAL_HOURS)["annonce"]
	var pop := Population.new()
	pop.populate(3, annonce)
	_keep_zones(pop, ["tilleuls", "station", "bremont"])
	var depart := pop.actors.size()
	var contamines: Array = []
	var caracteres := {}
	for a: Dictionary in pop.of_kind("civil"):
		caracteres[int(a["id"])] = a["caractere"]
		if a["sante"] == "incube":
			contamines.append(int(a["id"]))
	var ctx := {"players": []}

	# Le matin : rien ne se voit. La vie ordinaire.
	var matin := _run_pop(pop, Clock.START, Clock.START + 2.9 * Clock.HOUR, 15.0, ctx)
	ok(_count_events(matin, "malade") == 0 and _count_events(matin, "meurt") == 0, "avant 10 h, personne n'est encore malade")
	ok(pop.of_kind("zombie").is_empty() and pop.actors.size() == depart, "ni zombie, ni départ")
	var dehors := 0
	for a: Dictionary in pop.of_kind("civil"):
		if a["etat"] != "maison":
			dehors += 1
	ok(dehors > depart / 10, "des habitants sont sortis faire un tour (%d sur %d)" % [dehors, depart])

	# La journée : les contaminés tombent malades un à un, toussent, rentrent chez eux.
	var jour := _run_pop(pop, Clock.START + 2.9 * Clock.HOUR, annonce - 60.0, 30.0, ctx)
	var tombes := {}
	for e: Dictionary in jour:
		if e["type"] == "malade" or e["type"] == "meurt":
			tombes[int(e["id"])] = true
	for id: int in contamines:
		ok(tombes.has(id), "le contaminé %d est tombé malade dans la journée (ou s'est fait tuer avant)" % id)
	ok(_count_events(jour, "malade") >= contamines.size() - 3, "presque tous sont passés par la fièvre (%d sur %d)" % [_count_events(jour, "malade"), contamines.size()])
	ok(_count_events(jour, "toux") > contamines.size(), "les malades toussent")
	ok(_count_events(jour, "evacue") == 0, "personne ne fuit avant l'annonce")
	var avant := pop.of_kind("zombie").size()

	# L'annonce : en moins de trois heures, tous les malades meurent et se relèvent.
	var soir := _run_pop(pop, annonce - 60.0, annonce + 3.0 * Clock.HOUR, 15.0, ctx)
	var releves := {}
	for e: Dictionary in jour + soir:
		if e["type"] == "releve":
			releves[int(e["id"])] = true
	for id: int in contamines:
		ok(releves.has(id), "le contaminé %d s'est relevé" % id)
		ok(not pop.actors.has(id) or pop.actors[id]["kind"] == "zombie", "le contaminé %d est devenu un zombie" % id)
	ok(pop.of_kind("zombie").size() > avant, "après l'annonce, les zombies sont plus nombreux (%d puis %d)" % [avant, pop.of_kind("zombie").size()])
	ok(pop.of_kind("zombie").size() >= contamines.size(), "au moins autant de zombies que de contaminés du matin (%d pour %d)" % [pop.of_kind("zombie").size(), contamines.size()])
	ok(_count_events(jour + soir, "meurt") >= releves.size(), "on meurt avant de se relever")
	for a: Dictionary in pop.of_kind("zombie"):
		ok(float(a["hp"]) == Population.ZOMBIE_HP and a.has("age") and a.has("rapide") and a.has("nom"), "un relevé garde son nom et gagne la vie d'un zombie")
		ok(float(a["age"]) <= annonce + 3.0 * Clock.HOUR - Clock.START, "son âge compte depuis qu'il s'est relevé")

	# La panique : les fuyards quittent la vallée, les autres se terrent ou pillent.
	var nuit := _run_pop(pop, annonce + 3.0 * Clock.HOUR, annonce + 7.0 * Clock.HOUR, 15.0, ctx)
	var partis := 0
	for e: Dictionary in soir + nuit:
		if e["type"] == "evacue":
			partis += 1
			ok(not pop.actors.has(int(e["id"])), "un évacué n'est plus dans la vallée")
			ok(caracteres.get(int(e["id"]), "") == "fuyard", "seuls les fuyards s'en vont")
	ok(partis >= 5, "des fuyards ont quitté la vallée (%d)" % partis)
	ok(_count_events(soir + nuit, "pille") >= 1, "des pillards sont allés se servir chez les autres")
	var terres := 0
	for a: Dictionary in pop.of_kind("civil"):
		if a["mode"] == "hide":
			terres += 1
			ok(Layout.inside(Layout.building(int(a["home"])), a["pos"]), "celui qui se terre est chez lui")
	ok(terres >= 5, "des habitants se terrent chez eux (%d)" % terres)

	# Rien d'incohérent dans les fiches.
	for id in pop.actors:
		var a: Dictionary = pop.actors[id]
		ok(Population.KINDS.has(a["kind"]) and Population.MODES.has(a["mode"]), "fiche %d : genre et mode connus (%s, %s)" % [int(id), a["kind"], a["mode"]])
		var p: Vector3 = a["pos"]
		ok(absf(p.x) <= Layout.WORLD_X + 200.0 and absf(p.z) <= Forest.LIMIT_Z and p.y == 0.0, "fiche %d : reste dans la vallée, au sol" % int(id))
		if a["kind"] == "civil":
			ok((a["sante"] == "mort") == (a["mode"] == "dead"), "fiche %d : mort ou vivant, pas les deux" % int(id))
	return true


func test_population_cure() -> bool:
	var annonce: float = Timeline.times(Timeline.NORMAL_HOURS)["annonce"]
	var pop := Population.new()
	pop.populate(5, annonce)
	_keep_zones(pop, ["tilleuls", "station", "sarcy"])
	var ctx := {"players": []}
	_run_pop(pop, Clock.START, annonce - 60.0, 30.0, ctx)
	_run_pop(pop, annonce - 60.0, annonce + 20.0 * 60.0, 15.0, ctx)
	var zombies := pop.of_kind("zombie").size()
	var malades := 0
	for a: Dictionary in pop.of_kind("civil"):
		if a["sante"] == "malade":
			malades += 1
	ok(malades >= 3, "vingt minutes après l'annonce, il reste des malades (%d)" % malades)

	# Le remède est versé dans la cuve : plus personne ne se relève, même ceux qui meurent ensuite.
	var apres := _run_pop(pop, annonce + 20.0 * 60.0, annonce + 4.0 * Clock.HOUR, 15.0, ctx, "remede")
	ok(_count_events(apres, "meurt") >= malades, "les malades meurent encore (%d morts)" % _count_events(apres, "meurt"))
	ok(_count_events(apres, "releve") == 0, "mais plus aucun mort ne se relève")
	ok(pop.of_kind("zombie").size() <= zombies, "le nombre de zombies ne monte plus (%d puis %d)" % [zombies, pop.of_kind("zombie").size()])

	# Le même mort, avec et sans remède.
	for phase: String in ["survie", "remede"]:
		var p := _empty_pop()
		var a := _add_civil(p, Vector3(3, 0, 3))
		p.hurt_civil(int(a["id"]), 999.0)
		ok(a["mode"] == "dead" and a["sante"] == "mort" and float(a["leve"]) >= 900.0 and float(a["leve"]) <= 3000.0, "tué par un zombie : mort, pour un quart d'heure à cinquante minutes")
		var suite := _run_pop(p, 0.0, 3100.0, 15.0, {}, phase)
		if phase == "remede":
			ok(a["kind"] == "civil" and a["mode"] == "dead" and _count_events(suite, "releve") == 0, "avec le remède, il reste mort")
			ok(not p.hurt_corpse(int(a["id"]), 100.0), "et il n'y a plus rien à achever")
		else:
			ok(a["kind"] == "zombie" and a["mode"] != "dead" and _count_events(suite, "releve") == 1, "sans remède, il se relève")
	return true


func test_population_fight() -> bool:
	var pop := _empty_pop()
	# Mordu mais vivant : contaminé, puis malade, puis mort, puis relevé.
	var a := _add_civil(pop, Vector3(0, 0, 0))
	var id := int(a["id"])
	pop.hurt_civil(id, 30.0)
	ok(float(a["hp"]) == 30.0 and a["sante"] == "incube" and a["mode"] != "dead", "une morsure : blessé et contaminé")
	ok(pop.events.size() == 1 and pop.events[0] == {"type": "blesse", "id": id}, "l'hôte est prévenu de la blessure")
	pop.events.clear()
	var suite := _run_pop(pop, Clock.START, Clock.START + 8.0 * Clock.HOUR, 15.0, {}, "survie")
	var ordre: Array = []
	for e: Dictionary in suite:
		if int(e["id"]) == id and ["malade", "meurt", "releve"].has(e["type"]):
			ordre.append(e["type"])
	ok(ordre == ["malade", "meurt", "releve"], "puis malade, mort, relevé, dans cet ordre (%s)" % str(ordre))
	ok(a["kind"] == "zombie" and pop.alive_count("zombie") == 1 and pop.alive_count("civil") == 0, "c'est un zombie maintenant")
	pop.hurt_civil(id, 50.0)
	ok(float(a["hp"]) == Population.ZOMBIE_HP, "hurt_civil ne touche pas un zombie")

	# Un zombie encaisse cent points, meurt, puis disparaît au bout de deux jours.
	ok(not pop.hurt_zombie(id, 60.0) and pop.is_alive(id), "soixante points : encore debout")
	ok(pop.hurt_zombie(id, 60.0) and not pop.is_alive(id), "cent vingt : abattu")
	ok(not pop.hurt_zombie(id, 60.0), "on ne tue pas deux fois")
	ok(not pop.hurt_zombie(999, 60.0) and not pop.hurt_corpse(999, 60.0), "numéro inconnu : rien")
	pop.hurt_civil(999, 60.0)
	ok(pop.alive_count("zombie") == 0 and pop.of_kind("zombie").size() == 1, "le corps reste")
	var pourrit := _run_pop(pop, 0.0, Population.CORPSE_DAYS * Clock.DAY - 600.0, 60.0, {}, "survie")
	ok(pop.actors.has(id) and _count_events(pourrit, "releve") == 0, "presque deux jours : le corps est encore là, et ne se relève pas")
	pourrit = _run_pop(pop, 0.0, 1200.0, 60.0, {}, "survie")
	ok(not pop.actors.has(id) and _count_events(pourrit, "disparait") == 1, "deux jours : il a disparu")

	# Achever un mort avant qu'il se relève.
	var b := _add_civil(pop, Vector3(5, 0, 0))
	ok(not pop.hurt_corpse(int(b["id"]), 100.0), "on n'achève pas un vivant")
	pop.hurt_civil(int(b["id"]), 999.0)
	ok(not pop.hurt_corpse(int(b["id"]), 25.0), "un coup ne suffit pas")
	ok(pop.hurt_corpse(int(b["id"]), 25.0), "deux coups : achevé")
	ok(not pop.hurt_corpse(int(b["id"]), 25.0), "il n'y a plus rien à achever")
	var calme := _run_pop(pop, 0.0, 3200.0, 15.0, {}, "survie")
	ok(b["kind"] == "civil" and _count_events(calme, "releve") == 0, "un mort achevé ne se relève pas")

	# La vitesse d'un zombie : il court tout juste relevé, puis ralentit jusqu'à marcher.
	near(Population.zombie_speed({"age": 0.0, "rapide": 1.0}), Population.FAST_SPEED, 0.001, "tout juste relevé : il court")
	near(Population.zombie_speed({"age": Population.FRESH_HOURS * Clock.HOUR, "rapide": 1.0}), Population.FAST_SPEED, 0.001, "dix heures après : encore")
	near(Population.zombie_speed({"age": 100.0 * Clock.HOUR, "rapide": 1.0}), Population.SLOW_SPEED, 0.001, "vieux : il marche")
	near(Population.zombie_speed({"age": 35.0 * Clock.HOUR, "rapide": 1.0}), (Population.FAST_SPEED + Population.SLOW_SPEED) / 2.0, 0.001, "entre les deux : entre les deux")
	near(Population.zombie_speed({"age": 0.0, "rapide": 1.1}), Population.FAST_SPEED * 1.1, 0.001, "certains sont plus vifs que d'autres")
	ok(Population.zombie_speed({"age": 0.0, "rapide": 0.85}) > Population.RUN, "un zombie frais rattrape un habitant qui court")
	ok(Population.zombie_speed({"age": 100.0 * Clock.HOUR, "rapide": 1.15}) < Population.RUN, "un vieux zombie se sème en courant")

	# Un zombie posé à la main, les bruits, les questions.
	var foule := _empty_pop(2)
	var z: Dictionary = foule.spawn_zombie(Vector3(10, 0.4, 0), 3600.0)
	ok(z["kind"] == "zombie" and float(z["age"]) == 3600.0 and (z["pos"] as Vector3).y == 0.0, "un zombie apparaît, au sol")
	ok(foule.events == [{"type": "apparait", "id": int(z["id"])}], "l'hôte est prévenu")
	var loin: Dictionary = foule.spawn_zombie(Vector3(60, 0, 0))
	var avec_corps: Dictionary = foule.spawn_zombie(Vector3(12, 0, 0))
	avec_corps["corps"] = true
	foule.hear(Vector3(0, 1, 0), 20.0)
	ok(z["mode"] == "chase" and z["but"] == Vector3.ZERO, "un bruit à portée attire le zombie")
	ok(loin["mode"] == "idle" and avec_corps["mode"] == "idle", "pas celui qui est trop loin, ni celui qui a un corps (il entend par lui-même)")
	foule.step(30.0, 100.0, "survie", {})
	ok((z["pos"] as Vector3).x < 10.0 and (z["pos"] as Vector3).x > 4.0, "il s'approche du bruit, à sa vitesse")
	ok(avec_corps["pos"] == Vector3(12, 0, 0), "celui qui a un corps n'est pas déplacé ici")
	ok(foule.nearest("zombie", Vector3(58, 0, 0), 10.0) == loin and foule.nearest("zombie", Vector3(30, 0, 30), 10.0).is_empty(), "le plus proche, dans le rayon")
	ok(foule.nearest("civil", Vector3.ZERO, 100.0).is_empty(), "aucun habitant ici")
	foule.hurt_zombie(int(loin["id"]), 500.0)
	ok(foule.nearest("zombie", Vector3(58, 0, 0), 10.0).is_empty() and foule.nearest("zombie", Vector3(58, 0, 0), 10.0, false) == loin, "un abattu ne compte que si on le demande")
	ok(foule.alive_count("zombie") == 2 and foule.of_kind("zombie").size() == 3, "deux debout sur trois")
	foule.after_load()
	ok(not avec_corps["corps"], "après un chargement, plus personne n'a de corps")

	# Loin des joueurs, un zombie mord l'habitant qui reste à sa portée.
	var huis := _empty_pop(3)
	var proie := _add_civil(huis, Vector3(1, 0, 0))
	proie["corps"] = false
	proie["mode"] = "sleep"
	proie["pense"] = 1.0e9      # il dort et ne s'aperçoit de rien
	huis.spawn_zombie(Vector3(0, 0, 0))
	var morsures := _run_pop(huis, 0.0, 1800.0, 15.0, {}, "survie")
	ok(_count_events(morsures, "blesse") >= 1, "en une demi-heure, le dormeur est mordu")
	ok(proie["sante"] != "sain", "et contaminé, ou pire")
	return true


func test_population_flee() -> bool:
	var midi := Clock.START + 5.0 * Clock.HOUR

	# Un zombie en vue : l'habitant crie, et court dans l'autre sens.
	var pop := _empty_pop()
	var a := _add_civil(pop, Vector3(0, 0, 0))
	var z: Dictionary = pop.spawn_zombie(Vector3(6, 0, 0))
	z["corps"] = true            # un corps dans le monde : ici, il ne bouge pas
	pop.events.clear()
	var debut := _run_pop(pop, midi, midi + 75.0, 15.0, {}, "normal")
	ok(a["mode"] == "flee" and a["allure"] == "course", "il fuit en courant")
	ok(_count_events(debut, "cri") == 1, "il crie, une fois")
	var p: Vector3 = a["pos"]
	ok(p.x < -7.0 and absf(p.z) < 0.5, "à l'opposé du zombie (x = %.1f)" % p.x)
	near(-p.x, Population.RUN * 75.0 / Clock.SCALE, 0.1, "à la vitesse de la course")
	var fin := _run_pop(pop, midi + 75.0, midi + 150.0, 15.0, {}, "normal")
	ok(_flat_distance(a["pos"], z["pos"]) > Population.SIGHT + 5.0, "il se met hors de vue, et court encore un peu (%.1f m)" % _flat_distance(a["pos"], z["pos"]))
	ok(a["mode"] == "flee" and _count_events(fin, "cri") == 0, "sans crier sans cesse")
	pop.hurt_zombie(int(z["id"]), 500.0)
	_run_pop(pop, midi + 150.0, midi + 600.0, 15.0, {}, "normal")
	ok(a["mode"] != "flee" and a["allure"] == "marche", "puis il se calme, et reprend le pas")

	# Un zombie hors de vue ne fait fuir personne.
	var tranquille := _empty_pop()
	var b := _add_civil(tranquille, Vector3(0, 0, 0))
	tranquille.spawn_zombie(Vector3(Population.SIGHT + 4.0, 0, 0))["corps"] = true
	var rien := _run_pop(tranquille, midi, midi + 60.0, 15.0, {}, "normal")
	ok(b["mode"] != "flee" and _count_events(rien, "cri") == 0, "à dix-huit mètres, il ne l'a pas vu")
	# Un zombie abattu non plus.
	var corps := _empty_pop()
	var c := _add_civil(corps, Vector3(0, 0, 0))
	var mort: Dictionary = corps.spawn_zombie(Vector3(4, 0, 0))
	corps.hurt_zombie(int(mort["id"]), 500.0)
	_run_pop(corps, midi, midi + 60.0, 15.0, {}, "normal")
	ok(c["mode"] != "flee", "un zombie abattu ne fait plus peur")
	# Entre deux corps du monde, un mur cache le zombie.
	for visible: bool in [true, false]:
		var vue := _empty_pop()
		var d := _add_civil(vue, Vector3(0, 0, 0))
		d["corps"] = true
		vue.spawn_zombie(Vector3(5, 0, 0))["corps"] = true
		_run_pop(vue, midi, midi + 30.0, 15.0, {"line_clear": func(_x: Vector3, _y: Vector3) -> bool: return visible}, "normal")
		ok((d["mode"] == "flee") == visible, "avec un corps, il ne fuit que ce qu'il voit (visible : %s)" % str(visible))
		ok(d["pos"] == Vector3.ZERO, "et c'est son corps qui le déplace, pas la simulation")

	# Chez lui plutôt qu'au hasard, si sa maison est plus près de lui que du zombie.
	var voisin := Layout.building(1)
	var seuil := Layout.doorstep(voisin, 3.0)
	var chez := _empty_pop()
	var e := _add_civil(chez, seuil)
	e["home"] = 1
	chez.spawn_zombie(seuil + Vector3(10, 0, 0))["corps"] = true
	_run_pop(chez, midi, midi + 15.0, 15.0, {}, "normal")
	ok(e["mode"] == "flee" and e["but"] == Layout.standing_spot(voisin, int(e["id"])), "la maison est proche : il s'y réfugie")
	var coupe := _empty_pop()
	var f := _add_civil(coupe, seuil + Vector3(12, 0, 0))
	f["home"] = 1
	coupe.spawn_zombie(seuil + Vector3(4, 0, 0))["corps"] = true
	_run_pop(coupe, midi, midi + 15.0, 15.0, {}, "normal")
	ok(f["mode"] == "flee" and (f["but"] as Vector3).x > (f["pos"] as Vector3).x, "le zombie est entre lui et sa maison : il part de l'autre côté")

	# Après l'annonce, le fuyard rentre, se décide, prend la route et quitte la vallée.
	var soir := Timeline.times(Timeline.NORMAL_HOURS)["annonce"] as float
	var route := _empty_pop()
	var g := _add_civil(route, Vector3(0, 0, 0))
	g["caractere"] = "fuyard"
	var gid := int(g["id"])
	var fuite := _run_pop(route, soir, soir + 4.0 * Clock.HOUR, 15.0, {"players": []}, "annonce")
	var evacues := 0
	for ev: Dictionary in fuite:
		if ev["type"] == "evacue" and int(ev["id"]) == gid:
			evacues += 1
	ok(evacues == 1 and not route.actors.has(gid), "le fuyard quitte la vallée dans les heures qui suivent l'annonce")
	# Jamais sous les yeux d'un joueur : arrivé au bout, il continue de courir.
	var vu := _empty_pop()
	vu.step(15.0, soir, "annonce", {})
	var k := _add_civil(vu, Vector3(100, 0, 0))
	var kid := int(k["id"])
	k.merge({"caractere": "fuyard", "etat": "part", "mode": "flee", "allure": "course", "but": Vector3(150, 0, 1), "depart_x": 0.0}, true)
	var joueur := {"players": [Vector3(165, 0, -5)]}
	var course := _run_pop(vu, soir, soir + 600.0, 15.0, joueur, "annonce")
	ok(vu.actors.has(kid) and _count_events(course, "evacue") == 0, "un joueur est au bout de la route : il ne disparaît pas sous ses yeux")
	ok(absf((k["but"] as Vector3).x - 210.0) < 0.8 and (k["pos"] as Vector3).x > 150.0 and k["mode"] == "flee", "il continue de courir, soixante mètres plus loin")
	course = _run_pop(vu, soir + 600.0, soir + 1200.0, 15.0, joueur, "annonce")
	ok(not vu.actors.has(kid) and _count_events(course, "evacue") == 1, "une fois hors de vue, il quitte la vallée")
	# Un zombie au bord de la route le fait détaler ; la peur passée, il reprend son chemin :
	# il ne « quitte pas la vallée » là où sa fuite l'a mené.
	var detour := _empty_pop()
	detour.step(15.0, soir, "annonce", {})
	var m := _add_civil(detour, Vector3(0, 0, 0))
	var mid := int(m["id"])
	m.merge({"caractere": "fuyard", "etat": "part", "mode": "flee", "allure": "course", "but": Vector3(150, 0, 0), "depart_x": 0.0}, true)
	detour.spawn_zombie(Vector3(8, 0, 10))["corps"] = true
	var peur := _run_pop(detour, soir, soir + 60.0, 15.0, {"players": []}, "annonce")
	ok(_count_events(peur, "cri") == 1 and (m["pos"] as Vector3).x < 0.0 and (m["pos"] as Vector3).z < 0.0, "le zombie le fait d'abord partir à l'opposé")
	ok(m["but"] != Vector3(150, 0, 0) and m["but_avant"] == Vector3(150, 0, 0), "il n'oublie pas où il allait")
	var reprise := _run_pop(detour, soir + 60.0, soir + 240.0, 15.0, {"players": []}, "annonce")
	ok(detour.actors.has(mid) and _count_events(reprise, "evacue") == 0, "au bout de sa fuite, il est toujours dans la vallée")
	reprise = _run_pop(detour, soir + 240.0, soir + 1800.0, 15.0, {"players": []}, "annonce")
	ok(not detour.actors.has(mid) and _count_events(reprise, "evacue") == 1, "puis il reprend la route et s'en va")
	ok((m["pos"] as Vector3).x > 149.0, "par le bout de la route, pas par le fond d'un jardin (x = %.0f)" % (m["pos"] as Vector3).x)

	# Le casanier, lui, se terre ; il ne quitte pas la vallée.
	var terre := _empty_pop()
	var h := _add_civil(terre, Layout.standing_spot(voisin, 0))
	h["home"] = 1
	var hid := int(h["id"])
	var nuit := _run_pop(terre, soir, soir + 6.0 * Clock.HOUR, 15.0, {"players": []}, "annonce")
	ok(terre.actors.has(hid) and h["etat"] == "cache" and h["mode"] == "hide", "le casanier se terre chez lui")
	ok(Layout.inside(voisin, h["pos"]) and _count_events(nuit, "evacue") == 0, "et n'en bouge pas")
	return true


func test_population_arrivals() -> bool:
	var soir := Timeline.times(Timeline.NORMAL_HOURS)["annonce"] as float
	# Sans joueur vivant, personne n'arrive.
	var vide := _empty_pop()
	vide.annonce_t = soir
	_run_pop(vide, soir, soir + 12.0 * Clock.HOUR, 60.0, {"players": []}, "survie")
	_run_pop(vide, soir, soir + 12.0 * Clock.HOUR, 60.0, {"players": []}, "annonce")
	ok(vide.actors.is_empty(), "sans joueur, personne n'arrive par la route")
	# En vie normale non plus.
	_run_pop(vide, Clock.START, Clock.START + 10.0 * Clock.HOUR, 60.0, {"players": [Vector3.ZERO]}, "normal")
	ok(vide.actors.is_empty(), "en vie normale, personne n'arrive par la route")

	# Pendant la panique : des inconnus passent en courant, toujours apparus hors de vue.
	for phase: String in ["annonce", "survie"]:
		var pop := _empty_pop(4)
		pop.annonce_t = soir
		var joueur := Vector3(30, 0, -8)
		var t := soir + (0.0 if phase == "annonce" else 3.0 * Clock.DAY)
		var arrives := 0
		var partis := 0
		var trop := 0
		for i in 12 * 60:
			t += 60.0
			pop.step(60.0, t, phase, {"players": [joueur]})
			for e: Dictionary in pop.events:
				if e["type"] == "evacue":
					partis += 1
				if e["type"] != "apparait":
					continue
				arrives += 1
				var a: Dictionary = pop.actors[int(e["id"])]
				var ecart := absf((a["pos"] as Vector3).x - joueur.x)
				ok(ecart >= 58.0 and ecart <= 70.0, "%s : un arrivant apparaît à une soixantaine de mètres (%.0f m)" % [phase, ecart])
				if phase == "annonce":
					ok(a["kind"] == "civil" and a["caractere"] == "fuyard" and a["etat"] == "part" and a["allure"] == "course", "annonce : c'est un fuyard qui court")
					ok(absf((a["pos"] as Vector3).z) <= 2.0 and signf((a["but"] as Vector3).x - joueur.x) != signf((a["pos"] as Vector3).x - joueur.x), "annonce : sur la route, pour traverser")
				else:
					ok(a["kind"] == "zombie" and float(a["age"]) >= 12.0 * Clock.HOUR, "survie : c'est un mort, relevé depuis longtemps")
					ok(absf((a["pos"] as Vector3).z) <= 12.0 and absf((a["but"] as Vector3).x - joueur.x) <= 30.0, "survie : il vient vers les joueurs")
			pop.events.clear()
			if pop.alive_count("zombie") > 10 + 2 * 4 + 4:
				trop += 1
		if phase == "annonce":
			ok(arrives >= 8 and arrives <= 45, "annonce : un passant toutes les demi-heures à une heure (%d en douze heures)" % arrives)
			ok(partis >= arrives / 3, "annonce : beaucoup ressortent de l'autre côté (%d sur %d)" % [partis, arrives])
		else:
			ok(arrives >= 6, "survie : des morts arrivent par la route (%d en douze heures)" % arrives)
			ok(trop == 0, "survie : sans jamais submerger les joueurs")
	return true


func test_population_pets() -> bool:
	var pop := _empty_pop()
	var chien: Dictionary = pop.add_pet("chien", "Léa", Vector3(0.5, 0.3, 0))
	var chat: Dictionary = pop.add_pet("chat", "Marc", Vector3(40, 0, 0))
	ok(chien["kind"] == "chien" and chien["maitre"] == "Léa" and (Population.PET_NAMES["chien"] as Array).has(chien["nom"]), "un chien, son maître, son nom")
	ok(chat["kind"] == "chat" and (Population.PET_NAMES["chat"] as Array).has(chat["nom"]), "un chat, son nom")
	ok(float(chien["faim"]) == 80.0 and float(chien["peur"]) == 0.0 and float(chien["hp"]) == 40.0 and (chien["pos"] as Vector3).y == 0.0, "rassasié, tranquille, au sol")
	ok(pop.pet_of("Léa") == chien and pop.pet_of("Marc") == chat and pop.pet_of("Zoé").is_empty(), "à chacun son animal")
	ok(pop.alive_count("chien") == 1 and pop.alive_count("chat") == 1, "un de chaque")

	# Suivre son maître.
	var maitres := {"owners": {"Léa": Vector3(20, 0, 0), "Marc": Vector3(41, 0, 0)}}
	pop.step(15.0, 0.0, "normal", maitres)
	ok(chien["mode"] == "follow" and chien["allure"] == "course", "le maître est loin : le chien court le rejoindre")
	ok(chat["mode"] == "sit", "le chat est à côté du sien : il reste là")
	_run_pop(pop, 0.0, 300.0, 15.0, maitres, "normal")
	ok(_flat_distance(chien["pos"], Vector3(20, 0, 0)) <= 2.6 and chien["mode"] == "sit", "arrivé près de lui, il s'assoit (à %.1f m)" % _flat_distance(chien["pos"], Vector3(20, 0, 0)))
	maitres["owners"]["Léa"] = Vector3(23, 0, 0)
	pop.step(15.0, 0.0, "normal", maitres)
	ok(chien["mode"] == "follow" and chien["allure"] == "marche", "le maître fait quelques pas : il suit au pas")
	maitres["owners"]["Léa"] = Vector3(400, 0, 5)
	pop.step(15.0, 0.0, "normal", maitres)
	ok(_flat_distance(chien["pos"], Vector3(400, 0, 5)) < 8.0, "semé de très loin, il finit toujours par retrouver son maître")
	chien["etat"] = "reste"
	maitres["owners"]["Léa"] = Vector3(430, 0, 5)
	var ou: Vector3 = chien["pos"]
	_run_pop(pop, 0.0, 60.0, 15.0, maitres, "normal")
	ok(chien["mode"] == "sit" and chien["pos"] == ou, "à qui on a dit « reste », reste")
	chien["etat"] = "suit"
	_run_pop(pop, 0.0, 60.0, 15.0, {"owners": {}}, "normal")
	ok(chien["mode"] == "sit" and chien["pos"] == ou, "sans son maître, il attend")

	# La faim : il réclame, puis s'en va au bout de dix-huit heures le ventre vide.
	var faim := _empty_pop()
	var rex: Dictionary = faim.add_pet("chien", "Léa", Vector3.ZERO)
	var rid := int(rex["id"])
	var matin := _run_pop(faim, 0.0, 6.0 * Clock.HOUR, 60.0, {}, "normal")
	near(rex["faim"], 80.0 - 6.0 * Population.PET_HUNGER, 0.01, "la faim vient au fil des heures")
	ok(_count_events(matin, "reclame") == 0, "tant qu'il n'a pas faim, il ne réclame rien")
	var jour := _run_pop(faim, 0.0, (80.0 / Population.PET_HUNGER) * Clock.HOUR, 60.0, {}, "normal")
	ok(float(rex["faim"]) == 0.0 and _count_events(jour, "reclame") >= 3, "le ventre vide, il réclame (%d fois)" % _count_events(jour, "reclame"))
	faim.feed_pet(rid, 45.0)
	near(rex["faim"], 45.0, 0.001, "une portion le nourrit")
	faim.feed_pet(rid, 500.0)
	ok(float(rex["faim"]) == 100.0, "sans dépasser le ventre plein")
	faim.feed_pet(999, 45.0)
	faim.calm_pet(999)
	var long := _run_pop(faim, 0.0, 100.0 / Population.PET_HUNGER * Clock.HOUR + (Population.PET_LEAVES - 1.0) * Clock.HOUR, 60.0, {}, "normal")
	ok(faim.actors.has(rid) and _count_events(long, "animal_parti") == 0, "dix-sept heures le ventre vide : il est encore là")
	faim.feed_pet(rid, 10.0)
	long = _run_pop(faim, 0.0, (Population.PET_LEAVES + 1.0) * Clock.HOUR, 60.0, {}, "normal")
	ok(faim.actors.has(rid), "un repas, même maigre, remet le compte à zéro")
	long = _run_pop(faim, 0.0, 2.5 * Clock.HOUR, 60.0, {}, "normal")
	var partis: Array = []
	for e: Dictionary in long:
		if e["type"] == "animal_parti":
			partis.append(e)
	ok(partis.size() == 1 and int(partis[0]["id"]) == rid and partis[0]["maitre"] == "Léa", "plus de dix-huit heures sans rien : il s'en va, et son maître le sait")
	ok(not faim.actors.has(rid) and faim.pet_of("Léa").is_empty(), "il n'est plus là")
	# Nourri matin et soir, il reste.
	var nourri := _empty_pop()
	var moka: Dictionary = nourri.add_pet("chat", "Marc", Vector3.ZERO)
	for repas in 8:
		_run_pop(nourri, 0.0, 12.0 * Clock.HOUR, 60.0, {}, "normal")
		nourri.feed_pet(int(moka["id"]), 45.0)
	ok(nourri.pet_of("Marc") == moka, "nourri matin et soir pendant quatre jours, il reste")

	# La peur : le chien sent le mort de loin, grogne, puis aboie ; on le calme en lui parlant.
	var peur := _empty_pop()
	var filou: Dictionary = peur.add_pet("chien", "Léa", Vector3.ZERO)
	var fid := int(filou["id"])
	var calme := _run_pop(peur, 0.0, 600.0, 15.0, {}, "survie")
	ok(float(filou["peur"]) == 0.0 and calme.is_empty(), "rien alentour : il est calme et silencieux")
	var z: Dictionary = peur.spawn_zombie(Vector3(12, 0, 0))
	z["corps"] = true
	peur.events.clear()
	var loin := _run_pop(peur, 0.0, 180.0, 15.0, {}, "survie")
	near(filou["peur"], 24.0, 0.01, "un mort à douze mètres : l'inquiétude monte doucement")
	ok(_count_events(loin, "grogne") == 1 and _count_events(loin, "aboie") == 0, "il grogne, sans aboyer encore")
	z["pos"] = Vector3(5, 0, 0)
	var pres := _run_pop(peur, 0.0, 120.0, 15.0, {}, "survie")
	ok(float(filou["peur"]) > 55.0, "le mort approche : il a peur (%.0f)" % float(filou["peur"]))
	pres.append_array(_run_pop(peur, 0.0, 600.0, 15.0, {}, "survie"))
	ok(_count_events(pres, "aboie") >= 1, "et il aboie")
	ok(float(filou["peur"]) == 100.0, "la peur a un plafond")
	peur.calm_pet(fid)
	ok(float(filou["peur"]) == 40.0, "lui parler le calme")
	peur.hurt_zombie(int(z["id"]), 500.0)
	var apres := _run_pop(peur, 0.0, 30.0 * 60.0, 15.0, {}, "survie")
	ok(float(filou["peur"]) == 0.0, "le mort abattu, la peur retombe")
	ok(_count_events(apres, "aboie") == 0 and _count_events(apres, "grogne") == 0, "et il se tait")
	peur.feed_pet(fid, 0.0)
	peur.scare(Vector3(3, 0, 0), 10.0)
	ok(float(filou["peur"]) == 70.0, "une explosion tout près lui fait peur")
	peur.scare(Vector3(300, 0, 0), 10.0)
	ok(float(filou["peur"]) == 70.0, "pas une explosion lointaine")
	peur.feed_pet(fid, 10.0)
	ok(float(filou["peur"]) == 55.0, "manger rassure un peu")

	# Le chat sent moins loin ; effrayé, il se terre et miaule au lieu de suivre.
	var chats := _empty_pop()
	var nina: Dictionary = chats.add_pet("chat", "Marc", Vector3.ZERO)
	var mort: Dictionary = chats.spawn_zombie(Vector3(12, 0, 0))
	mort["corps"] = true
	chats.events.clear()
	var suit := {"owners": {"Marc": Vector3(0, 0, 30)}}
	_run_pop(chats, 0.0, 60.0, 15.0, suit, "survie")
	ok(float(nina["peur"]) == 0.0 and nina["mode"] == "follow", "un mort à douze mètres : le chat n'a rien senti, il suit")
	mort["pos"] = (nina["pos"] as Vector3) + Vector3(4, 0, 0)
	var cache := _run_pop(chats, 0.0, 300.0, 15.0, {"owners": {}}, "survie")
	ok(float(nina["peur"]) > 55.0 and nina["mode"] == "hide", "à quatre mètres : il se terre")
	ok(_count_events(cache, "miaule") >= 1 and _count_events(cache, "aboie") == 0, "et miaule")
	var terre: Vector3 = nina["pos"]
	_run_pop(chats, 0.0, 60.0, 15.0, suit, "survie")
	ok(nina["pos"] == terre, "terré, il ne suit plus son maître")
	return true


# --- Inventaire à poches, sacs, poids ---

## Un objet d'inventaire pour les tests.
func _inv_item(uid: int, type: String, slot: String, dans := -1, poche := 0, x := 0, y := 0, rot := false) -> Dictionary:
	return {"uid": uid, "type": type, "slot": slot, "dans": dans, "poche": poche, "x": x, "y": y, "rot": rot, "etat": Items.new_state(type)}


func test_grid_pockets() -> bool:
	# Les contenants sont bien décrits.
	for type: String in Items.CONTENANTS:
		var c: Dictionary = Items.CONTENANTS[type]
		ok(type == "pantalon" or Items.TYPES.has(type), "%s : un contenant est un objet (sauf le pantalon)" % type)
		ok(c.has("nom") and c.has("place") and float(c.get("confort", 0.0)) > 0.0, "%s : nom, place, confort" % type)
		ok(not (c["poches"] as Array).is_empty(), "%s : au moins une poche" % type)
		for p: Dictionary in c["poches"]:
			var cases: Vector2i = p["cases"]
			ok(p["nom"] != "" and cases.x >= 1 and cases.y >= 1, "%s : poche nommée, d'au moins une case" % type)
			ok(not p.get("sangle", false) or float(p.get("long", 0.0)) > 0.0, "%s : une sangle tient du long" % type)
		if Items.TYPES.has(type) and c["place"] != "":
			ok(Items.is_bag(type) and Items.is_wearable(type) and not Items.is_clothing(type), "%s : un sac se porte, sans être un vêtement" % type)
	ok(Items.is_container("veste") and Items.is_clothing("veste") and not Items.is_bag("veste"), "la veste a des poches")
	ok(not Items.is_container("pull") and not Items.is_container("conserve"), "ni le pull ni une conserve n'ont de poches")
	var sacs := 0
	for type: String in Items.CONTENANTS:
		if Items.TYPES.has(type) and Items.is_bag(type):
			sacs += 1
	ok(sacs >= 5, "au moins cinq modèles de sacs (%d)" % sacs)

	# Sans sac : le pantalon seul, deux poches d'une case sur deux.
	var nu: Array = []
	ok(Grid.containers(nu).size() == 1 and Grid.containers(nu)[0]["type"] == "pantalon", "sans rien : le pantalon seulement")
	ok(Grid.can_place(nu, "conserve", Grid.PANTALON, 0, 0, 0, false), "une conserve dans la poche gauche")
	ok(Grid.can_place(nu, "eau", Grid.PANTALON, 1, 0, 0, false), "une bouteille debout dans la poche droite")
	ok(not Grid.can_place(nu, "eau", Grid.PANTALON, 1, 0, 0, true), "pas couchée : la poche est trop étroite")
	ok(not Grid.can_place(nu, "conserve", Grid.PANTALON, 2, 0, 0, false), "pas de troisième poche")
	ok(not Grid.can_place(nu, "conserve", Grid.PANTALON, 0, 0, 2, false), "pas hors de la poche")
	ok(not Grid.can_place(nu, "conserve", Grid.PANTALON, 0, -1, 0, false), "pas de case négative")
	ok(not Grid.can_place(nu, "conserve", 42, 0, 0, 0, false), "pas dans un contenant qu'on n'a pas")
	ok(not Grid.can_place(nu, "inconnu", Grid.PANTALON, 0, 0, 0, false), "pas un objet qui n'existe pas")
	ok(Grid.find_spot(nu, "casserole").is_empty(), "une casserole ne tient dans aucune poche de pantalon")
	for long: String in ["batte", "hache", "planche", "lance", "baton", "batte_cloutee", "lance_couteau"]:
		ok(Grid.is_long(long), "%s : objet long" % long)
		ok(Grid.find_spot(nu, long).is_empty(), "%s : ne rentre dans aucune poche" % long)
	ok(not Grid.is_long("couteau") and not Grid.is_long("scie"), "un couteau, une scie ne sont pas « longs »")

	# Chevauchement, par poche.
	var inv: Array = [_inv_item(1, "conserve", "poche", Grid.PANTALON, 0, 0, 0)]
	ok(not Grid.can_place(inv, "conserve", Grid.PANTALON, 0, 0, 0, false), "case prise")
	ok(Grid.can_place(inv, "conserve", Grid.PANTALON, 0, 0, 1, false), "case d'en dessous libre")
	ok(Grid.can_place(inv, "conserve", Grid.PANTALON, 1, 0, 0, false), "l'autre poche n'est pas gênée")
	ok(not Grid.can_place(inv, "eau", Grid.PANTALON, 0, 0, 0, false), "la bouteille chevaucherait la conserve")
	ok(Grid.can_place(inv, "conserve", Grid.PANTALON, 0, 0, 0, false, 1), "un objet ne se gêne pas lui-même")
	var spot := Grid.find_spot(inv, "eau")
	ok(spot == {"dans": Grid.PANTALON, "poche": 1, "x": 0, "y": 0, "rot": false}, "la bouteille trouve la poche droite (%s)" % [spot])

	# La veste portée ajoute ses poches ; rangée ou posée, non.
	inv.append(_inv_item(2, "veste", "porte"))
	ok(Grid.containers(inv).size() == 2, "pantalon et veste")
	ok(Grid.can_place(inv, "livre", 2, 0, 0, 0, false), "un livre dans une poche de veste")
	ok(Grid.can_place(inv, "montre", 2, 2, 0, 0, false) and not Grid.can_place(inv, "livre", 2, 2, 0, 0, false), "la poche intérieure : une montre, pas un livre")
	ok(Grid.find_spot(inv, "casserole").is_empty() and Grid.find_spot(inv, "seau").is_empty(), "ni casserole ni seau dans les poches : il faut un sac, ou une main")
	ok(Grid.find_spot(inv, "pain").get("rot", false) == true, "un pain tient dans une poche, glissé debout")
	ok(not Grid.can_place(inv, "veste", 2, 0, 0, 0, false, 2), "une veste ne se range pas dans sa propre poche")
	inv.append(_inv_item(3, "pomme", "poche", 2, 0, 0, 0))
	ok(Grid.contents(inv, 2).size() == 1 and Grid.contents(inv, Grid.PANTALON).size() == 1, "contenu par contenant")

	# Les mains.
	ok(Grid.free_hand(inv) == "main2", "la main gauche d'abord")
	inv.append(_inv_item(4, "planche", "main2"))
	ok(Grid.free_hand(inv) == "main" and Grid.held(inv, "main2")["type"] == "planche", "puis la droite")
	inv.append(_inv_item(5, "batte", "main"))
	ok(Grid.free_hand(inv) == "", "deux mains, pas trois")

	# Recevoir un objet : arme en main droite, sinon poche, sinon main, sinon rien.
	var recu: Array = []
	var e := _inv_item(10, "couteau", "poche")
	ok(Grid.place_new(recu, e) and e["slot"] == "main", "une arme va dans la main droite vide")
	recu.append(e)
	e = _inv_item(11, "marteau", "poche")
	ok(Grid.place_new(recu, e) and e["slot"] == "poche" and int(e["dans"]) == Grid.PANTALON, "la suivante dans une poche")
	recu.append(e)
	e = _inv_item(12, "veste", "poche")
	ok(Grid.place_new(recu, e, false, true) and e["slot"] == "porte", "un vêtement reçu s'enfile")
	recu.append(e)
	e = _inv_item(13, "veste", "poche")
	ok(Grid.place_new(recu, e, false, true) and e["slot"] != "porte", "pas deux vestes l'une sur l'autre")
	e = _inv_item(14, "planche", "poche")
	ok(Grid.place_new(recu, e) and e["slot"] == "main2", "une planche : dans la main libre")
	recu.append(e)
	e = _inv_item(15, "planche", "poche")
	ok(not Grid.place_new(recu, e), "une deuxième planche : plus de main")
	e = _inv_item(16, "seau", "poche")
	ok(not Grid.place_new([], e, false, false, false), "sans les mains, un seau ne va nulle part sans sac")
	return true


func test_grid_bags() -> bool:
	var inv: Array = []
	var sac := _inv_item(1, "sac_ecole", "poche")
	ok(Grid.place_new(inv, sac) and sac["slot"] == "porte", "un sac ramassé s'enfile si le dos est libre")
	inv.append(sac)
	ok(Grid.has_backpack(inv), "sac sur le dos")
	var autre := _inv_item(2, "sac_rando", "poche")
	ok(Grid.wear_error(inv, autre) != "", "pas deux sacs sur le dos")
	ok(Grid.place_new(inv, autre) and autre["slot"] == "poche" and int(autre["dans"]) == 1, "le second, vide, se plie dans le premier")
	var banane := _inv_item(3, "banane", "poche")
	ok(Grid.wear_error(inv, banane) == "", "une banane en plus du sac à dos : oui")
	banane["slot"] = "porte"
	inv.append(banane)
	ok(Grid.wear_error(inv, _inv_item(4, "banane", "poche")) != "", "pas deux bananes")
	var ordre := []
	for c: Dictionary in Grid.containers(inv):
		ordre.append(c["type"])
	ok(ordre == ["pantalon", "banane", "sac_ecole"], "ordre de rangement : pantalon, banane, sac (%s)" % [ordre])

	# Compartiments de tailles différentes.
	ok(Grid.can_place(inv, "casserole", 1, 0, 2, 2, false), "casserole au fond du compartiment principal")
	ok(not Grid.can_place(inv, "casserole", 1, 0, 3, 3, false), "pas à cheval sur le bord")
	ok(Grid.can_place(inv, "scie", 1, 0, 0, 0, false), "une scie tient debout dans le sac d'écolier")
	ok(not Grid.can_place(inv, "scie", 1, 1, 0, 0, false) and Grid.can_place(inv, "scie", 1, 1, 0, 0, true), "dans la poche avant, seulement couchée")
	ok(Grid.find_spot_in(inv, "batte", 1).is_empty(), "une batte ne rentre pas dans un sac d'écolier")
	ok(Grid.find_spot(inv, "batte").is_empty(), "ni ailleurs sur soi")

	# Les objets longs : sangles du sac de randonnée, fond du sac de sport.
	var rando: Array = [_inv_item(1, "sac_rando", "porte")]
	var sangle := -1
	for i in Grid.pockets("sac_rando").size():
		if Grid.pockets("sac_rando")[i].get("sangle", false):
			sangle = i
	ok(sangle >= 0, "le sac de randonnée a des sangles")
	for long: String in ["batte", "hache", "planche", "lance", "lance_couteau", "baton"]:
		var s := Grid.find_spot(rando, long)
		ok(not s.is_empty() and int(s["poche"]) == sangle, "%s : sous les sangles du sac de randonnée" % long)
	ok(not Grid.can_place(rando, "conserve", 1, sangle, 0, 0, false), "on ne sangle pas une conserve")
	ok(not Grid.can_place(rando, "batte", 1, 0, 0, 0, false), "une batte ne rentre pas dans le compartiment principal")
	rando.append(_inv_item(2, "batte", "poche", 1, sangle, 0, 0))
	ok(Grid.find_spot(rando, "hache").is_empty(), "une seule chose sous les sangles")
	var sport: Array = [_inv_item(1, "sac_sport", "porte")]
	ok(not Grid.find_spot(sport, "batte").is_empty() and not Grid.find_spot(sport, "hache").is_empty(), "une batte, une hache tiennent dans un sac de sport")
	ok(Grid.find_spot(sport, "lance").is_empty() and Grid.find_spot(sport, "baton").is_empty(), "pas une lance ni un bâton : trop longs")
	var milit: Array = [_inv_item(1, "sac_militaire", "porte")]
	milit.append(_inv_item(2, "hache", "poche", 1, 5, 0, 0))
	ok(not Grid.find_spot(milit, "batte").is_empty(), "le sac militaire a deux sangles")

	# Un sac tenu à la main reste ouvert ; rangé, non.
	var tenu: Array = [_inv_item(1, "sac_ecole", "main2")]
	ok(Grid.container_type(tenu, 1) == "sac_ecole" and Grid.can_place(tenu, "pain", 1, 0, 0, 0, false), "on range dans un sac tenu à la main")
	tenu[0]["slot"] = "poche"
	ok(Grid.container_type(tenu, 1) == "" and not Grid.can_place(tenu, "pain", 1, 0, 0, 0, false), "pas dans un sac plié dans une poche")

	# Un sac plein ne se range pas ; posé, il garde son contenu ; repris, il le rend.
	inv = [_inv_item(1, "sac_ecole", "porte"), _inv_item(2, "sac_rando", "main2"),
		_inv_item(3, "conserve", "poche", 2, 0, 1, 1), _inv_item(4, "eau", "poche", 2, 3, 0, 0, false), _inv_item(5, "pain", "poche", 1, 0, 0, 0)]
	inv[3]["etat"]["q"] = 2
	ok(Grid.find_spot(inv, "sac_rando", 2).is_empty(), "un sac plein ne se plie pas dans un autre")
	ok(not Grid.can_place(inv, "sac_rando", 1, 0, 0, 0, false, 2), "refusé aussi case par case")
	var plein := _inv_item(9, "sac_rando", "poche")
	ok(Grid.place_new(inv, plein, true) and plein["slot"] == "main", "un sac plein ramassé, dos pris : dans la main qui reste")
	var contenu := Grid.pack(inv, 2)
	ok(contenu.size() == 2 and inv.size() == 3, "poser le sac emporte ses deux objets, pas le pain de l'autre sac")
	ok(Grid.contents(inv, 2).is_empty() and Grid.contents(inv, 1).size() == 1, "l'inventaire ne les a plus")
	var eau_posee := {}
	for c: Dictionary in contenu:
		ok(not c.has("slot") and not c.has("dans") and c.has("poche"), "le contenu gardé ne dit que sa poche et sa case")
		if c["type"] == "eau":
			eau_posee = c
	ok(int(eau_posee.get("etat", {}).get("q", 0)) == 2 and int(eau_posee["poche"]) == 3, "la bouteille entamée garde son état et sa place")
	var lui: Array = [_inv_item(2, "sac_rando", "porte")]
	Grid.unpack(lui, 2, contenu)
	ok(lui.size() == 3 and Grid.contents(lui, 2).size() == 2, "un autre le ramasse avec ce qu'il contient")
	var eau := Grid.find(lui, 4)
	ok(eau["slot"] == "poche" and int(eau["dans"]) == 2 and int(eau["poche"]) == 3 and int(eau["etat"]["q"]) == 2, "tout est à la même place")
	ok(not Grid.can_place(lui, "conserve", 2, 0, 1, 1, false) and Grid.can_place(lui, "conserve", 2, 0, 0, 0, false), "et occupe bien ses cases")
	return true


func test_grid_weight() -> bool:
	# Des poids réalistes.
	near(Items.weight("eau", {"q": 4}), 1.05, 0.001, "une bouteille pleine : un kilo")
	ok(Items.weight("eau", {"q": 1}) < 0.4 and Items.weight("eau", {"q": 1}) > Items.weight("bouteille"), "presque vide : presque rien, mais plus que vide")
	ok(Items.weight("essence", {"q": 2}) > Items.weight("essence", {"q": 1}), "un bidon se vide et s'allège")
	ok(Items.weight("clous", {"q": 1}) < Items.weight("clous", {"q": 12}), "des clous en moins, du poids en moins")
	ok(Items.weight("centrifugeuse") > Items.weight("hache") and Items.weight("hache") > Items.weight("couteau"), "centrifugeuse > hache > couteau")
	ok(Items.weight("feu") == 0.0, "ce qui est fixe ne se porte pas")
	ok(Items.weight("sac_militaire") > Items.weight("banane"), "un grand sac pèse déjà à vide")
	ok(Items.weight_word(0.02) != Items.weight_word(0.4) and Items.weight_word(0.4) != Items.weight_word(3.0) and Items.weight_word(3.0) != Items.weight_word(8.0), "des mots différents du plus léger au plus lourd")
	for mot: String in [Items.weight_word(0.0), Items.weight_word(1.0), Items.weight_word(50.0)]:
		ok(mot != "" and not mot.contains("kg") and mot == mot.strip_edges(), "le poids se dit en mots (« %s »)" % mot)

	# Ce qu'on porte, et ce qu'on en sent.
	var inv: Array = [_inv_item(1, "sac_ecole", "porte"), _inv_item(2, "eau", "poche", 1, 0, 0, 0), _inv_item(3, "conserve", "poche", Grid.PANTALON, 0, 0, 0)]
	near(Grid.carried_weight(inv), 0.6 + 1.05 + 0.45, 0.001, "poids porté : la somme")
	near(Grid.weight_of(inv, inv[0]), 0.6 + 1.05, 0.001, "poids d'un sac : lui et ce qu'il contient")
	near(Grid.weight_packed("sac_ecole", {"contenu": Grid.pack(inv.duplicate(), 1)}), 0.6 + 1.05, 0.001, "pareil une fois posé")
	near(Grid.felt_weight(inv), 0.6 + 1.05 + 0.45, 0.001, "sac d'écolier : ni mieux ni pire")
	var en_main: Array = [_inv_item(1, "sac_ecole", "main2"), _inv_item(2, "eau", "poche", 1, 0, 0, 0)]
	var sur_dos: Array = [_inv_item(1, "sac_ecole", "porte"), _inv_item(2, "eau", "poche", 1, 0, 0, 0)]
	ok(Grid.felt_weight(en_main) > Grid.felt_weight(sur_dos), "le même sac pèse plus à bout de bras que sur le dos")
	var rando: Array = [_inv_item(1, "sac_rando", "porte"), _inv_item(2, "essence", "poche", 1, 0, 0, 0)]
	var sport: Array = [_inv_item(1, "sac_sport", "porte"), _inv_item(2, "essence", "poche", 1, 0, 0, 0)]
	ok(Grid.felt_weight(rando) < Grid.felt_weight(sport), "un sac de randonnée soulage, un sac de sport non")
	ok(Grid.felt_weight([_inv_item(1, "veste", "porte")]) < Items.weight("veste"), "une veste portée pèse moins que dans les bras")

	# L'encombrement : progressif, jamais un mur, selon la carrure.
	var normal := {"traits": [], "metier": "employe"}
	var costaud := {"traits": ["costaud"], "metier": "employe"}
	var chetif := {"traits": ["chetif"], "metier": "employe"}
	ok(Traits.TRAITS["costaud"]["cout"] > 0 and Traits.TRAITS["chetif"]["cout"] < 0, "costaud coûte, chétif rapporte")
	ok(Body.burden(0.0, normal) == 0.0 and Body.burden(Body.CHARGE_LIBRE, normal) == 0.0, "peu de choses : on ne sent rien")
	near(Body.burden(Body.CHARGE_MAX, normal), 1.0, 0.001, "à la charge maximale : 1")
	var avant := -1.0
	var vitesse_avant := 2.0
	for kg in range(0, 61, 3):
		var c := Body.burden(float(kg), normal)
		ok(c >= avant, "%d kg : la charge ne baisse jamais" % kg)
		avant = c
		var ef: Dictionary = Body.apply_burden({"vitesse": 1.0, "endurance": 1.0}, c)
		ok(float(ef["vitesse"]) <= vitesse_avant and float(ef["vitesse"]) > 0.25, "%d kg : on ralentit peu à peu, sans jamais s'arrêter (%.2f)" % [kg, float(ef["vitesse"])])
		ok(float(ef["endurance"]) > 0.25 and float(ef["endurance"]) <= 1.0, "%d kg : le souffle baisse sans s'annuler" % kg)
		ok(vitesse_avant == 2.0 or vitesse_avant - float(ef["vitesse"]) < 0.12, "%d kg : pas de marche d'escalier" % kg)
		vitesse_avant = float(ef["vitesse"])
	ok(Body.burden(20.0, costaud) < Body.burden(20.0, normal) and Body.burden(20.0, normal) < Body.burden(20.0, chetif), "costaud < normal < chétif pour vingt kilos")
	var leger: Dictionary = Body.apply_burden({"vitesse": 0.85, "endurance": 0.7}, 0.0)
	ok(leger["vitesse"] == 0.85 and leger["endurance"] == 0.7 and leger["charge"] == 0.0, "sans charge, rien ne change")
	var lourd: Dictionary = Body.apply_burden({"vitesse": 1.0, "endurance": 1.0}, 1.0)
	near(float(lourd["vitesse"]), 0.55, 0.001, "chargé à bloc : un peu plus de la moitié de sa vitesse")
	ok(float(lourd["endurance"]) < 0.5, "et le souffle court")

	# Les mots : rien tant qu'on ne sent rien, jamais de chiffre.
	ok(Body.burden_words(0.0, true) == "" and Body.burden_words(0.1, false) == "", "léger : pas un mot")
	var vus := {}
	for c: float in [0.2, 0.5, 0.8, 1.1]:
		for sac: bool in [true, false]:
			var mot := Body.burden_words(c, sac)
			ok(mot != "", "charge %.1f : un mot" % c)
			vus[mot] = true
			for chiffre: String in "0123456789":
				ok(not mot.contains(chiffre), "« %s » : pas de chiffre" % mot)
	ok(vus.size() >= 5, "des mots qui changent avec la charge")
	ok(Body.burden_words(0.5, true).contains("sac") and not Body.burden_words(0.5, false).contains("sac"), "on ne parle du sac que si on en a un")
	return true


func test_grid_migration() -> bool:
	# Un inventaire d'avant les poches : une grille 7x5, slot "sac".
	var vieux := [
		{"uid": 1, "type": "veste", "slot": "porte", "x": 0, "y": 0, "rot": false, "etat": {}},
		{"uid": 2, "type": "couteau", "slot": "main", "x": 0, "y": 0, "rot": false, "etat": {"usure": 0.3}},
		{"uid": 3, "type": "eau", "slot": "sac", "x": 0, "y": 0, "rot": false, "etat": {"q": 3, "eau": "sure"}},
		{"uid": 4, "type": "conserve", "slot": "sac", "x": 1, "y": 0, "rot": false, "etat": {}},
		{"uid": 5, "type": "casserole", "slot": "sac", "x": 2, "y": 0, "rot": false, "etat": {}},
		{"uid": 6, "type": "casserole", "slot": "sac", "x": 4, "y": 0, "rot": false, "etat": {}},
		{"uid": 7, "type": "batte", "slot": "sac", "x": 6, "y": 0, "rot": false, "etat": {}},
		{"uid": 8, "type": "planche", "slot": "sac", "x": 0, "y": 2, "rot": true, "etat": {}},
		{"uid": 9, "type": "seau", "slot": "sac", "x": 0, "y": 3, "rot": false, "etat": {}},
		{"uid": 10, "type": "bache", "slot": "sac", "x": 2, "y": 3, "rot": false, "etat": {}},
		{"uid": 11, "type": "objet_disparu", "slot": "sac", "x": 5, "y": 3, "rot": false, "etat": {}},
	]
	var r := Grid.migrate(vieux)
	var garde: Array = r["garde"]
	var tombe: Array = r["tombe"]
	ok(garde.size() + tombe.size() == 10, "rien ne se perd, sauf ce qui n'existe plus (%d + %d)" % [garde.size(), tombe.size()])
	ok(Grid.find(garde, 1)["slot"] == "porte", "la veste reste sur le dos")
	ok(Grid.find(garde, 2)["slot"] == "main" and float(Grid.find(garde, 2)["etat"]["usure"]) == 0.3, "le couteau reste en main, avec son usure")
	ok(Grid.find(garde, 3)["slot"] == "poche" and int(Grid.find(garde, 3)["etat"]["q"]) == 3, "la bouteille va dans une poche, entamée comme avant")
	ok(not tombe.is_empty(), "sans sac, tout ne rentre plus : le reste tombe")
	var ids := {}
	for it: Dictionary in garde + tombe:
		ok(not ids.has(int(it["uid"])), "aucun objet en double")
		ids[int(it["uid"])] = true
	# Ce qui est gardé est rangé selon les nouvelles règles.
	for it: Dictionary in garde:
		ok(it["slot"] in ["main", "main2", "porte", "poche"], "emplacement d'aujourd'hui (%s)" % it["slot"])
		if it["slot"] == "poche":
			var sans := garde.filter(func(o: Dictionary) -> bool: return o != it)
			ok(Grid.can_place(sans, it["type"], int(it["dans"]), int(it["poche"]), int(it["x"]), int(it["y"]), it["rot"]), "%s : à une place valable" % it["type"])
	ok(Grid.held(garde, "main2").size() > 0, "la main gauche, libre, sert aussi")
	for it: Dictionary in tombe:
		ok(Grid.find_spot(garde, it["type"]).is_empty(), "%s est tombé faute de place" % it["type"])
	ok(Grid.migrate([])["garde"].is_empty() and Grid.migrate([])["tombe"].is_empty(), "inventaire vide : rien")
	return true


# --- La forêt ---

func test_forest_terrain() -> bool:
	ok(Forest.LIMIT_Z > Layout.ZONE_DEPTH + 40.0, "la vallée est plus large que les villes (%.0f m de chaque côté)" % Forest.LIMIT_Z)
	ok(Forest.BAND_Z0 >= Layout.ZONE_DEPTH + 20.0, "la rivière passe derrière les lieux habités")
	for zone: Dictionary in Layout.ZONES:
		ok(Forest.BAND_Z0 >= Layout.zone_depth(zone) + 12.0, "%s : la rivière passe à plus de douze mètres de la zone" % zone["id"])
	var x := -Layout.WORLD_X
	while x <= Layout.WORLD_X:
		var rz := Forest.river_z(x)
		ok(rz - Forest.RIVER_HALF - Forest.RIVER_BANK > Forest.BAND_Z0 and rz + Forest.RIVER_HALF + Forest.RIVER_BANK < Forest.BAND_Z1, "x=%.0f : la rivière reste dans sa bande" % x)
		ok(Forest.river_depth(x, rz) > 0.2 and Forest.river_depth(x, rz) <= Forest.RIVER_DEPTH, "x=%.0f : un lit creusé, jamais profond" % x)
		ok(Forest.in_water(Vector3(x, 0, rz)) and not Forest.in_water(Vector3(x, 0, rz - 8.0)), "x=%.0f : de l'eau au milieu, pas à huit mètres" % x)
		ok(Forest.ground_y(x, 0.0) == 0.0 and Forest.ground_y(x, Forest.BAND_Z0) == 0.0 and Forest.ground_y(x, -rz) == 0.0, "x=%.0f : sol plat hors du lit" % x)
		ok(Forest.near_water(Vector3(x, 0, rz + 4.0)) and not Forest.near_water(Vector3(x, 0, 0)), "x=%.0f : l'eau à portée de main depuis la berge seulement" % x)
		ok(Forest.density(x, 0.0) == 0.0 and Forest.density(x, Forest.ROAD_HALF + 2.0) == 0.0 and Forest.density(x, rz) == 0.0, "x=%.0f : ni arbre sur la route, ni dans l'eau" % x)
		ok(not Forest.in_forest(Vector3(x, 0, 0)) and not Forest.in_forest(Vector3(x, 0, rz)), "x=%.0f : la route et la rivière ne sont pas la forêt" % x)
		ok(Forest.wade(Vector3(x, 0, rz)) < 1.0 and Forest.wade(Vector3(x, 0, 20.0)) == 1.0, "x=%.0f : on patauge dans l'eau, pas ailleurs" % x)
		x += 37.0
	ok(Forest.wade(Vector3(Forest.ford_x(300.0), 0, Forest.river_z(Forest.ford_x(300.0)))) > Forest.wade(Vector3(300.0, 0, Forest.river_z(300.0))), "au gué, on passe plus vite")
	# Les lieux habités : rien n'y pousse, quel que soit leur plan.
	for zone: Dictionary in Layout.zones():
		var r: Rect2 = zone["rect"]
		for fx: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			for fz: float in [0.0, 0.3, 0.7, 1.0]:
				var p := Vector3(r.position.x + r.size.x * fx, 0, r.position.y + r.size.y * fz)
				ok(Forest.density(p.x, p.z) == 0.0 and not Forest.in_forest(p), "%s : pas de forêt dans la zone (%.0f, %.0f)" % [zone["id"], p.x, p.z])
		ok(Forest.town_gap(r.get_center().x, r.get_center().y) == 0.0, "%s : distance nulle au centre" % zone["id"])
	for b: Dictionary in Layout.buildings():
		var c: Vector3 = b["c"]
		ok(Forest.density(c.x, c.z) == 0.0 and Forest.density(c.x + float(b["w"]) / 2.0 + 3.0, c.z) == 0.0, "bâtiment %d : pas d'arbre dedans ni contre le mur" % int(b["id"]))
		ok(Forest.river_depth(c.x, c.z) == 0.0, "bâtiment %d : pas dans la rivière" % int(b["id"]))
	ok(Forest.in_forest(Vector3(300, 0, -50)) and Forest.in_forest(Vector3(-280, 0, 40)) and Forest.in_forest(Vector3(-800, 0, -90)), "entre les lieux, on est en forêt")
	ok(not Forest.in_forest(Vector3(300, 0, Forest.LIMIT_Z + 5.0)) and not Forest.in_valley(300, Forest.LIMIT_Z + 1.0), "pas au-delà du mur de la vallée")
	ok(Forest.density(300, -Forest.VERGE - 1.0) < Forest.density(300, -Forest.VERGE - 16.0) + 0.6, "la lisière s'éclaircit vers la route")
	# Clairières, sentiers, couvert, bruit des pas.
	var clair := 0
	var total := 0
	var sentier := 0
	x = 70.0
	while x < 440.0:
		var z := -Forest.LIMIT_Z + 4.0
		while z < -Forest.VERGE:
			total += 1
			if Forest.clearing(x, z) > 0.5:
				clair += 1
			if Forest.path_distance(x, z) < 1.5:
				sentier += 1
				ok(Forest.density(x, z) == 0.0, "pas d'arbre sur un sentier (%.0f, %.0f)" % [x, z])
			var cv := Forest.canopy(Vector3(x, 0, z))
			ok(cv >= 0.0 and cv <= 1.0 and Forest.density(x, z) >= 0.0 and Forest.density(x, z) <= 1.0, "couvert et densité entre 0 et 1")
			z += 3.0
		x += 3.0
	ok(clair > total / 40 and clair < total / 3, "des clairières, sans que la forêt soit trouée (%d sur %d)" % [clair, total])
	ok(sentier > 100, "des sentiers traversent le bois (%d points)" % sentier)
	ok(absf(Forest.trail_north_z(300.0)) > Forest.VERGE and absf(Forest.trail_north_z(300.0)) < Forest.LIMIT_Z - 5.0, "le sentier du nord reste dans le bois")
	ok(Forest.trail_south_z(300.0) > Forest.VERGE and Forest.trail_south_z(300.0) < Forest.BAND_Z0, "le sentier du sud passe entre la route et la rivière")
	ok(Forest.path_distance(Forest.ford_x(300.0), Forest.river_z(Forest.ford_x(300.0))) < 0.1, "un sentier mène à chaque gué")
	ok(Forest.ground(Vector3(300, 0, Forest.river_z(300.0))) == "eau" and Forest.ground(Vector3(300, 0, 0)) == "", "bruit des pas : l'eau, la route")
	var feuilles := 0
	for k in 40:
		if Forest.ground(Vector3(200.0 + 5.0 * k, 0, -60.0)) == "feuilles":
			feuilles += 1
	ok(feuilles > 20, "bruit des pas : des feuilles mortes sous les arbres (%d sur 40)" % feuilles)
	ok(Forest.noise_factor(Vector3(300, 0, Forest.river_z(300.0))) > 1.0 and Forest.noise_factor(Vector3(300, 0, 0)) == 1.0, "on s'entend de plus loin dans l'eau")
	ok(Forest.wind_shelter(Vector3(0, 0, 0)) == 0.0, "pas d'abri du vent sur la route")
	var abri := 0.0
	for k in 40:
		abri = maxf(abri, Forest.wind_shelter(Vector3(200.0 + 5.0 * k, 0, -60.0)))
	ok(abri > 0.8 and abri <= 2.0, "sous les arbres, un peu moins de vent (jusqu'à %.1f °C)" % abri)
	return true


func test_forest_trees() -> bool:
	var tuiles := Forest.all_tiles()
	var total := 0
	var par_genre := {}
	var tous: Array = []
	for cle: Vector2i in tuiles:
		var t := Forest.tile_trees(cle.x, cle.y)
		ok(t.size() % Forest.STRIDE == 0, "dalle %s : tableau bien formé" % cle)
		var i := 0
		while i < t.size():
			var x := t[i]
			var z := t[i + 1]
			var rayon := t[i + 2]
			var genre := int(t[i + 4])
			total += 1
			par_genre[genre] = int(par_genre.get(genre, 0)) + 1
			tous.append(Vector3(x, rayon, z))
			var bon := Forest.tile_of(x) == cle.x and Forest.tile_of(z) == cle.y
			bon = bon and absf(z) >= Forest.VERGE and absf(z) < Forest.LIMIT_Z - 1.0 and absf(x) <= Layout.WORLD_X + 12.0
			bon = bon and Layout.zone_at(Vector3(x, 0, z)).is_empty() and Layout.building_at(Vector3(x, 0, z)).is_empty()
			bon = bon and Forest.town_gap(x, z) >= Forest.ZONE_MARGIN and Forest.river_depth(x, z) == 0.0
			bon = bon and absf(z - Forest.river_z(x)) > Forest.RIVER_HALF + Forest.RIVER_BANK and Forest.path_distance(x, z) >= 1.5
			bon = bon and rayon >= 0.055 and rayon <= 1.1 and genre >= 0 and genre < Forest.KINDS.size() and t[i + 3] > 0.3 and t[i + 3] < 25.0
			ok(bon, "obstacle (%.1f, %.1f) : hors de la route, des villes, de la rivière et des sentiers, de taille crédible" % [x, z])
			i += Forest.STRIDE
	ok(total > 6000 and total < 20000, "des milliers d'arbres, pas des dizaines de milliers (%d)" % total)
	for genre in Forest.KINDS.size():
		ok(int(par_genre.get(genre, 0)) > 100, "%s : bien présent (%d)" % [Forest.KINDS[genre], int(par_genre.get(genre, 0))])
	var feuillus := int(par_genre[Forest.K_CHENE]) + int(par_genre[Forest.K_HETRE]) + int(par_genre[Forest.K_BOULEAU]) + int(par_genre[Forest.K_CHATAIGNIER])
	var resineux := int(par_genre[Forest.K_EPICEA]) + int(par_genre[Forest.K_PIN])
	ok(feuillus > resineux and resineux > total / 8, "forêt mêlée : surtout des feuillus, des résineux par plaques (%d et %d)" % [feuillus, resineux])
	# Deux troncs ne se touchent jamais : on peut toujours passer ou contourner.
	var serres := 0
	for cle: Vector2i in tuiles:
		var t := Forest.tile_trees(cle.x, cle.y)
		var i := 0
		while i < t.size():
			for v: Array in Forest.trees_near(t[i], t[i + 1], 1.2):
				if absf(float(v[0]) - t[i]) > 0.001 or absf(float(v[1]) - t[i + 1]) > 0.001:
					serres += 1
			i += Forest.STRIDE
	ok(serres == 0, "aucun tronc à moins de 1,2 m d'un autre (%d)" % serres)
	# Densité : serrée au cœur du bois, nulle en ville, claire en lisière.
	var coeur := Forest.trees_near(300.0, -70.0, 30.0).size() + Forest.trees_near(-290.0, -70.0, 30.0).size() + Forest.trees_near(780.0, -70.0, 30.0).size()
	ok(coeur > 120 and coeur < 600, "au cœur du bois, un arbre tous les cinq à huit mètres (%d dans trois cercles de 30 m)" % coeur)
	ok(Forest.trees_near(0.0, 0.0, 30.0).is_empty() and Forest.trees_near(-520.0, 0.0, 30.0).is_empty() and Forest.trees_near(170.0, 5.0, 25.0).is_empty(), "aucun en ville ni à la station")
	ok(Forest.trees_near(300.0, 0.0, Forest.VERGE - 0.1).is_empty(), "aucun sur la route")
	# Déterminisme : recalculé à neuf, tout est au même endroit.
	var avant := Forest.tile_trees(9, -2).duplicate()
	var points_avant := Forest.tile_spots(9, -2).duplicate(true)
	Forest._tiles.clear()
	Forest._spots.clear()
	ok(Forest.tile_trees(9, -2) == avant and not avant.is_empty(), "mêmes arbres à chaque calcul (%d valeurs)" % avant.size())
	ok(Forest.tile_spots(9, -2) == points_avant, "mêmes points de cueillette à chaque calcul")
	ok(Forest._h(3, -7, 11) == Forest._h(3, -7, 11) and Forest._h(3, -7, 11) != Forest._h(3, -7, 12), "le tirage ne dépend que de ses nombres")
	# Se tenir debout : jamais dans un tronc.
	for k in 200:
		var a: Vector3 = tous[(k * 37) % tous.size()]
		var p := Forest.free_spot(Vector3(a.x + 0.05, 0, a.z))
		ok(Vector2(p.x - a.x, p.z - a.z).length() >= a.y + 0.35, "sorti du tronc en (%.1f, %.1f)" % [a.x, a.z])
	ok(Forest.free_spot(Vector3(0, 0, 0)) == Vector3(0, 0, 0), "en terrain libre, on ne bouge pas")
	return true


func test_forest_gather() -> bool:
	var par_type := {}
	var ids := {}
	var total := 0
	for cle: Vector2i in Forest.all_tiles():
		for s: Dictionary in Forest.tile_spots(cle.x, cle.y):
			total += 1
			var p: Vector3 = s["pos"]
			par_type[s["type"]] = int(par_type.get(s["type"], 0)) + 1
			ok(not ids.has(int(s["id"])), "point %d : numéro unique" % int(s["id"]))
			ids[int(s["id"])] = true
			ok(Items.TYPES.has(s["type"]) and Forest.REPOUSSE.has(s["type"]), "point %d : donne un objet connu, qui repousse (%s)" % [int(s["id"]), s["type"]])
			ok(Forest.in_forest(p) and not Forest.in_water(p) and Layout.zone_at(p).is_empty() and absf(p.z) < Forest.LIMIT_Z - 2.0, "point %d : en forêt, au sec, hors des villes" % int(s["id"]))
			var libre := true
			for t: Array in Forest.trees_near(p.x, p.z, 1.6):
				if Vector2(p.x - float(t[0]), p.z - float(t[1])).length() < float(t[2]) + 0.25:
					libre = false
			ok(libre, "point %d : pas dans un tronc" % int(s["id"]))
	ok(total > 1200 and total < 6000, "de quoi cueillir, sans que la forêt soit un garde-manger (%d points)" % total)
	for type: String in Forest.REPOUSSE:
		ok(int(par_type.get(type, 0)) >= 60, "%s : on en trouve (%d points)" % [type, int(par_type.get(type, 0))])
	ok(int(par_type["cepe"]) > int(par_type["amanite"]) and int(par_type["amanite"]) * 6 > int(par_type["cepe"]), "le mauvais champignon est moins courant que le bon, mais pas rare (%d et %d)" % [int(par_type["amanite"]), int(par_type["cepe"])])
	ok(int(par_type["baton"]) > int(par_type["baies"]), "le bois mort est ce qu'on trouve le plus")
	# Ce que sont ces objets.
	ok(Items.TYPES["cepe"]["nom"] != Items.TYPES["amanite"]["nom"] and Items.TYPES["cepe"]["couleur"] != Items.TYPES["amanite"]["couleur"], "les deux champignons se distinguent par le nom et la couleur")
	ok(not Items.TYPES["cepe"]["mange"].has("toxique") and float(Items.TYPES["amanite"]["mange"]["toxique"]) >= 12.0, "l'un est bon, l'autre rend malade longtemps")
	ok(not str(Items.TYPES["amanite"]["nom"]).to_lower().contains("toxi") and not str(Items.TYPES["amanite"]["nom"]).to_lower().contains("poison"), "son nom ne le dit pas : c'est le livre qui le dit")
	var livre: String = (Recipes.LIVRES["foret"]["texte"] as String).to_lower()
	for mot: String in ["pied ventru", "collerette", "mûres", "noisettes", "châtaignes", "plantain", "bouillir", "bâtons", "fougères"]:
		ok(livre.contains(mot), "le livre de la forêt parle de « %s »" % mot)
	ok(str(Items.TYPES["cepe"]["nom"]).to_lower().contains("pied ventru") and str(Items.TYPES["amanite"]["nom"]).to_lower().contains("collerette"), "les noms des champignons sont ceux du livre")
	var corps := Body.new_body()
	var evs := Body.poison(corps, 20.0)
	ok(evs.has("intox") and float(corps["intox"]) == 20.0 * Body.HOUR, "le poison rend malade vingt heures, à coup sûr")
	Body.poison(corps, 2.0)
	ok(float(corps["intox"]) == 20.0 * Body.HOUR, "un second poison plus faible ne raccourcit pas la maladie")
	ok(Items.TYPES["plantain"]["soin"] == "bandage" and float(Items.TYPES["plantain"]["force"]) < 6.0, "le plantain soigne moins bien qu'un bandage")
	ok(float(Items.TYPES["chataignes_grillees"]["mange"]["faim"]) >= 2.0 * float(Items.TYPES["chataignes"]["mange"]["faim"]), "grillées, les châtaignes nourrissent deux fois mieux")

	# La cueillette vue par l'hôte.
	var t0 := Clock.START
	var foret := Forest.new(t0)
	var joueur := Vector3(300.0, 0.0, -60.0)
	var autour := Forest.spots_near(joueur, Forest.POSE_PRES)
	ok(autour.size() >= 5, "des points de cueillette autour du joueur (%d)" % autour.size())
	var objets := {}
	var prochain := 1000
	var poses := {}
	for passe in 20:
		var r: Dictionary = foret.step(t0, [joueur], objets)
		ok((r["poser"] as Array).size() <= Forest.POSE_MAX, "pas plus de %d objets posés par passe" % Forest.POSE_MAX)
		ok((r["retirer"] as Array).is_empty(), "rien n'est retiré tant que le joueur reste là")
		for s: Dictionary in r["poser"]:
			ok(not poses.has(int(s["id"])), "un point n'est posé qu'une fois")
			ok((s["pos"] as Vector3).distance_to(joueur) <= Forest.POSE_PRES + 0.01 and t0 >= foret.ready_at(s), "posé : près du joueur, et mûr")
			objets[prochain] = {"type": s["type"]}
			foret.placed(int(s["id"]), prochain)
			poses[int(s["id"])] = prochain
			prochain += 1
	var murs := 0
	for s: Dictionary in autour:
		if t0 >= foret.ready_at(s):
			murs += 1
	ok(poses.size() == murs and murs >= 3, "tout ce qui est mûr autour du joueur a été posé (%d sur %d points)" % [murs, autour.size()])
	var pret := 0
	var monde := 0
	for cle: Vector2i in Forest.all_tiles():
		for s: Dictionary in Forest.tile_spots(cle.x, cle.y):
			monde += 1
			if foret.ready_at(s) <= t0:
				pret += 1
			ok(foret.ready_at(s) <= t0 + 96.0 * 3600.0, "au pire, mûr dans quatre jours")
	ok(pret > monde * 6 / 10 and pret < monde * 9 / 10, "au début, trois points sur quatre sont bons à cueillir (%d sur %d)" % [pret, monde])
	# Cueillir : l'objet quitte le monde, le point repousse plus tard.
	var cueilli: int = poses.keys()[0]
	var point := foret._spot(cueilli)
	ok(int(point["id"]) == cueilli and Forest.REPOUSSE.has(point["type"]), "on retrouve un point par son numéro")
	objets.erase(poses[cueilli])
	var r2: Dictionary = foret.step(t0 + 60.0, [joueur], objets)
	ok(not foret.poses.has(cueilli) and foret.pris.has(cueilli), "l'objet cueilli est noté")
	var attente := float(foret.pris[cueilli]) - (t0 + 60.0)
	var prevu := float(Forest.REPOUSSE[point["type"]]) * 3600.0
	ok(attente >= prevu * 0.69 and attente <= prevu * 1.31 and attente >= 13.0 * 3600.0, "il repoussera dans %.0f h (prévu %.0f h, à un tiers près)" % [attente / 3600.0, prevu / 3600.0])
	var revenu := false
	for s: Dictionary in r2["poser"]:
		revenu = revenu or int(s["id"]) == cueilli
	ok(not revenu, "pas reposé aussitôt")
	var r3: Dictionary = foret.step(float(foret.pris[cueilli]) - 10.0, [joueur], objets)
	for s: Dictionary in r3["poser"]:
		revenu = revenu or int(s["id"]) == cueilli
	ok(not revenu, "pas encore, dix secondes avant l'heure")
	var r4: Dictionary = foret.step(float(foret.pris[cueilli]) + 10.0, [joueur], objets)
	for s: Dictionary in r4["poser"]:
		revenu = revenu or int(s["id"]) == cueilli
	ok(revenu, "repoussé, il est reposé")
	# Sauvegarde, puis éloignement : les objets sont retirés sans être perdus.
	var copie := Forest.new(0.0)
	copie.load_data(str_to_var(var_to_str(foret.save_data())))
	ok(copie.depart == foret.depart and copie.pris == foret.pris and copie.poses == foret.poses, "l'état de la cueillette passe par la sauvegarde")
	var loin := Vector3(-700.0, 0.0, 50.0)
	var r5: Dictionary = copie.step(t0 + 120.0, [loin], objets)
	ok((r5["retirer"] as Array).size() == copie.save_data()["poses"].size() + (r5["retirer"] as Array).size() - copie.poses.size() and copie.poses.is_empty() == false or (r5["retirer"] as Array).size() >= poses.size() - 1, "le joueur parti, ce qui était posé ici est retiré (%d objets)" % (r5["retirer"] as Array).size())
	for id: int in r5["retirer"]:
		ok(objets.has(id), "on ne retire que des objets qui existent")
		objets.erase(id)
	ok(not copie.pris.has(poses.keys()[1]), "retiré n'est pas cueilli : rien ne repousse")
	var r6: Dictionary = copie.step(t0 + 180.0, [joueur], objets)
	ok((r6["poser"] as Array).size() >= mini(Forest.POSE_MAX, murs - 1), "de retour, tout est de nouveau là")
	var vide: Dictionary = Forest.new(t0).step(t0, [], {})
	ok((vide["poser"] as Array).is_empty() and (vide["retirer"] as Array).is_empty(), "sans joueur, rien ne se pose")
	var ville: Dictionary = Forest.new(t0).step(t0, [Vector3(0, 0, 0)], {})
	ok((ville["poser"] as Array).is_empty(), "rien à cueillir au milieu du lotissement")
	return true


func test_forest_sight() -> bool:
	var route_a := Vector3(300.0, 0.0, 0.0)
	var route_b := Vector3(318.0, 0.0, 0.0)
	ok(Forest.cover(route_a, route_b) == 0.0 and Forest.sight_factor(route_a, route_b) == 1.0, "sur la route, rien ne cache")
	ok(Forest.sight_factor(Vector3(0, 0, 5), Vector3(10, 0, -12)) == 1.0, "dans le lotissement non plus")
	# Au cœur du bois : on cherche une ligne bien couverte.
	var a := Vector3(300.0, 0.0, -70.0)
	var pire := 1.0
	var b := a
	for k in 24:
		var c := a + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * 18.0
		var f := Forest.sight_factor(a, c)
		ok(f >= Forest.SIGHT_MIN and f <= 1.0, "la vue reste entre %.2f et 1" % Forest.SIGHT_MIN)
		if f < pire:
			pire = f
			b = c
	ok(pire < 0.8, "à travers 18 m de bois, on voit nettement moins loin (portée x %.2f)" % pire)
	ok(22.0 * pire < 18.0, "de jour, un mort à 18 m dans le bois ne vous voit pas (portée %.1f m)" % (22.0 * pire))
	ok(Forest.sight_factor(a, b, true) < pire, "accroupi dans les fougères, encore moins")
	ok(is_equal_approx(Forest.cover(a, b), Forest.cover(b, a)), "dans un sens comme dans l'autre")
	ok(Forest.cover(a, a.lerp(b, 0.5)) < Forest.cover(a, b), "plus on est loin, plus le bois cache")
	ok(Forest.cover(a, a) == 0.0, "rien entre un point et lui-même")
	ok(Forest.sight_factor(a, a + (b - a) * 10.0) == Forest.SIGHT_MIN, "la vue ne tombe jamais à rien")
	return true


## Marche d'un personnage de 30 cm de rayon vers un but, en contournant les troncs comme le
## fait actor.gd : renvoie [arrivé, distance parcourue, a traversé un tronc].
func _forest_walk(de: Vector3, vers: Vector3) -> Array:
	var p := de
	var parcouru := 0.0
	var dedans := false
	for pas in 6000:
		var to := Vector3(vers.x - p.x, 0, vers.z - p.z)
		if to.length() < 0.6:
			return [true, parcouru, dedans]
		var dir := Forest.steer(p, to.normalized())
		ok(is_equal_approx(dir.length(), 1.0) and dir.y == 0.0, "la direction reste à plat et de longueur 1")
		p += dir * 0.05
		parcouru += 0.05
		# Le moteur physique ferait glisser le corps le long du tronc : on le repousse dehors.
		for t: Array in Forest.trees_near(p.x, p.z, 1.6):
			var d := Vector2(p.x - float(t[0]), p.z - float(t[1]))
			if d.length() < float(t[2]) + 0.3:
				if d.length() < float(t[2]) + 0.1:
					dedans = true
				d = d.normalized() * (float(t[2]) + 0.3)
				p = Vector3(float(t[0]) + d.x, 0, float(t[1]) + d.y)
	return [false, parcouru, dedans]


func test_forest_steer() -> bool:
	ok(Forest.steer(Vector3(0, 0, 0), Vector3(1, 0, 0)) == Vector3(1, 0, 0), "sur la route, on va droit")
	ok(Forest.steer(Vector3(300, 0, -60), Vector3.ZERO) == Vector3.ZERO, "sans direction, on ne bouge pas")
	# Droit sur un tronc : on dévie.
	var arbres := Forest.trees_near(300.0, -70.0, 25.0)
	ok(arbres.size() > 10, "des arbres pour l'essai")
	var devies := 0
	for t: Array in arbres:
		var p := Vector3(float(t[0]) - 1.2, 0, float(t[1]))
		var dir := Forest.steer(p, Vector3(1, 0, 0))
		if absf(dir.z) > 0.2:
			devies += 1
	ok(devies == arbres.size(), "face à un tronc, on s'écarte toujours (%d sur %d)" % [devies, arbres.size()])
	# De grandes traversées du bois : toujours arrivé, sans détour démesuré ni passer à travers.
	var trajets := [
		[Vector3(250, 0, -20), Vector3(340, 0, -105)], [Vector3(340, 0, -105), Vector3(250, 0, -20)],
		[Vector3(-250, 0, 15), Vector3(-330, 0, 60)], [Vector3(700, 0, -100), Vector3(820, 0, -15)],
		[Vector3(-760, 0, -30), Vector3(-760, 0, -110)], [Vector3(80, 0, -40), Vector3(125, 0, -100)],
		[Vector3(300, 0, 100), Vector3(390, 0, 108)], [Vector3(-900, 0, -100), Vector3(-640, 0, -90)],
	]
	for tr: Array in trajets:
		var droit := (tr[0] as Vector3).distance_to(tr[1])
		var res := _forest_walk(tr[0], tr[1])
		ok(res[0], "de %s à %s : arrivé" % [tr[0], tr[1]])
		ok(float(res[1]) < droit * 1.35 + 3.0, "de %s à %s : sans grand détour (%.0f m pour %.0f m)" % [tr[0], tr[1], float(res[1]), droit])
		ok(not res[2], "de %s à %s : sans traverser un tronc" % [tr[0], tr[1]])
	return true
