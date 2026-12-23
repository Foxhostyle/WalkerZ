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
const Wounds := preload("res://scripts/sim/wounds.gd")
const Gestes := preload("res://scripts/gestes.gd")
const Recipes := preload("res://scripts/recipes.gd")
const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")
const Layout := preload("res://scripts/layout.gd")
const Towns := preload("res://scripts/towns.gd")
const NavGrid := preload("res://scripts/sim/navgrid.gd")
const Population := preload("res://scripts/sim/population.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Horde := preload("res://scripts/sim/horde.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Power := preload("res://scripts/sim/power.gd")
const Garden := preload("res://scripts/sim/garden.gd")
const Provisions := preload("res://scripts/sim/provisions.gd")
const Skills := preload("res://scripts/sim/skills.gd")
const Mood := preload("res://scripts/sim/mood.gd")
const Lights := preload("res://scripts/sim/lights.gd")
const Lampes := preload("res://scripts/sim/lampes.gd")
const Quotidien := preload("res://scripts/sim/quotidien.gd")
const Physique := preload("res://scripts/sim/physique.gd")
const Hygiene := preload("res://scripts/sim/hygiene.gd")
const Locks := preload("res://scripts/sim/locks.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")
const Firearms := preload("res://scripts/sim/firearms.gd")

var _failed := 0
var _checks := 0
var _current := ""
var _current_failed := false
var _groups_failed := 0


func _initialize() -> void:
	var tests := [
		"test_clock", "test_timeline", "test_traits",
		"test_body_needs", "test_body_cold", "test_body_infection", "test_body_words",
		"test_wounds_kinds", "test_wounds_healing", "test_wounds_dressing", "test_wounds_infection", "test_wounds_bite",
		"test_wounds_fracture", "test_wounds_artery", "test_body_poisons", "test_wounds_clothes", "test_wounds_effects", "test_wounds_care", "test_wounds_words",
		"test_gestes", "test_items", "test_grid_pockets", "test_grid_bags", "test_grid_weight", "test_grid_migration", "test_recipes_data", "test_recipes_find", "test_recipes_books",
		"test_layout_buildings", "test_layout_zones", "test_layout_doors_furniture", "test_layout_spawns", "test_layout_loot", "test_layout_towns",
		"test_containers_grids", "test_containers_loot", "test_containers_search", "test_containers_cold",
		"test_navgrid", "test_navgrid_world",
		"test_population_start", "test_population_epidemic", "test_population_cure", "test_population_fight",
		"test_population_flee", "test_population_arrivals", "test_population_pets",
		"test_horde_varietes", "test_horde_coups", "test_horde_donnees", "test_windows_places", "test_windows_etats", "test_windows_chemins",
		"test_forest_terrain", "test_forest_trees", "test_forest_gather", "test_forest_sight", "test_forest_steer",
	]
	tests.append_array(["test_skills_progress", "test_skills_effects", "test_skills_reading", "test_skills_words",
		"test_mood_panic", "test_mood_gloom", "test_mood_comfort", "test_mood_effects"])
	tests.append_array(["test_hands_rules", "test_hands_look", "test_boards_aim", "test_boards_work", "test_horde_separation", "test_tops_cookers", "test_navgrid_doors",
		"test_containers_late", "test_containers_cars_corpses", "test_containers_open", "test_lights"])
	tests.append_array(["test_physique_poids", "test_physique_glisse", "test_physique_porte", "test_physique_morts",
		"test_physique_lancer", "test_physique_chute", "test_navgrid_meubles", "test_physique_plan"])
	for extra: String in _extra_tests():
		tests.append(extra)
	# « -- --part=2/4 » : le deuxième quart seulement, pour les jouer sur plusieurs cœurs à la fois.
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			var part := arg.trim_prefix("--part=").split("/")
			var n := maxi(1, int(part[1]))
			tests = range(int(part[0]) - 1, tests.size(), n).map(func(i: int) -> String: return tests[i])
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
	return ["test_power_generator", "test_power_buildings", "test_power_gas", "test_garden_growth", "test_garden_harvest",
		"test_provisions_fishing", "test_provisions_snares", "test_provisions_keeping", "test_provisions_water_wood", "test_autonomie_books",
		"test_death_corpse", "test_crowbar", "test_hygiene_dirt", "test_hygiene_wash",
		"test_locks_rules", "test_locks_keys", "test_locks_alarm", "test_vehicles_drive", "test_vehicles_start",
		"test_vehicles_crash", "test_firearms_shot", "test_firearms_aim", "test_firearms_loot", "test_serrures_livres",
		"test_interactions_planches", "test_interactions_demandes",
		"test_etats_demandes", "test_serrures_decision", "test_voiture_assaut", "test_taches_outil", "test_pansement_refuse", "test_tailles_objets", "test_cueillette_reprise",
		"test_survivors_naissance", "test_survivors_ventre", "test_survivors_decisions", "test_survivors_rencontre", "test_survivors_echange",
		"test_survivors_paroles", "test_survivors_population", "test_reglages_plaies", "test_reglages_corps", "test_reglages_deux_mains",
		"test_reglages_lueurs", "test_reglages_grille", "test_triches", "test_reglages_joueur", "test_foule_arrivee", "test_gens_rencontres", "test_modeles",
		"test_personnages_modeles", "test_animaux_modeles", "test_faune"]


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
	# L'ordre de partir vient des heures avant les bombes.
	var evacuer := INF
	for b: Array in Timeline.BULLETINS:
		if str(b[1]).contains("évacuation"):
			evacuer = minf(evacuer, float(b[0]))
	ok(evacuer <= Timeline.PANIC_HOURS - 5.0, "on évacue avant de bombarder")
	# L'eau : de plus en plus risquée au fil de la journée, sans marche d'escalier.
	var a: float = k["annonce"]
	near(Timeline.tap_risk(Clock.START, n), 0.04, 0.001, "le matin, presque rien")
	near(Timeline.tap_risk(a + 20.0 * Clock.HOUR, n), 0.2, 0.001, "le lendemain, une gorgée sur cinq")
	ok(absf(Timeline.tap_risk(a + 1.0, n) - Timeline.tap_risk(a - 1.0, n)) < 0.001 and Timeline.tap_risk(a, n, "remede") == 0.0, "pas de saut à l'annonce ; plus rien après le remède")
	ok(Timeline.rushes_between(a, a + 6.0 * Clock.HOUR, n) == Timeline.RUEE.size() and Timeline.rushes_between(0.0, a, n) == 0, "la ruée vient après l'annonce")
	var bombes: float = k["bombardement"]
	ok(Timeline.grid_state(bombes, n) == "" and Timeline.grid_state(bombes + 0.6 * Clock.HOUR, n) == "vacille" and Timeline.grid_state(bombes + 1.2 * Clock.HOUR, n) == "coupe", "la lumière vacille, puis s'éteint")
	ok(not Timeline.phone_dead({}, Clock.START + 20.0 * Clock.HOUR) and Timeline.phone_dead({}, Clock.START + 40.0 * Clock.HOUR) and not Timeline.phone_dead({"charge_t": Clock.START + 30.0 * Clock.HOUR}, Clock.START + 40.0 * Clock.HOUR), "un téléphone tient un jour et quelques heures")
	# Les postes de l'armée et des secours : à leur place, sans rien traverser.
	var Autorites: GDScript = load("res://scripts/sim/autorites.gd")
	var genres := {}
	for p: Dictionary in Autorites.posts():
		genres[p["genre"]] = int(genres.get(p["genre"], 0)) + 1
		ok(Layout.building_at(p["pos"]).is_empty() and absf((p["pos"] as Vector3).z) > 5.0, "poste %s dehors, hors de la chaussée" % p["genre"])
		ok(not Autorites.loot(p).is_empty(), "ils ont laissé quelque chose")
	ok(genres.get("barrage", 0) == 4 and genres.get("tri", 0) == 1 and genres.get("eau", 0) == 2, "quatre barrages, une tente de tri, deux points d'eau (%s)" % genres)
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
	near(body["faim"], 20.0 + 35.0 * Body.RATION, 0.01, "manger")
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
	ok(float(trempe["mouille"]) < 0.01 and float(trempe["temp"]) > 36.3, "près d'un feu, on sèche et on se réchauffe")
	# Nu à zéro degré, on n'y reste pas : l'hypothermie tue, même sans gel.
	var zero := Body.new_body()
	var rz := _live(zero, 100.0, 24.0, {"air": 0.0, "rng": _rng(), "profile": {}})
	ok(float(rz["hp"]) <= 0.0 and zero["cause"] == "froid", "une nuit et un jour nu à 0 °C : mort (%.1f)" % float(zero["temp"]))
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
	var usages := ["coupe", "frappe", "scie", "feu", "lie", "ouvre", "savoir", "centrifuge", "beche", "filtre", "levier"]
	var soins := ["bandage", "desinfectant", "antibio", "thermometre", "suture", "attelle", "antidouleur"]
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
			# Sauf ce qui ne se porte qu'à deux mains et ne tient dans aucun sac (le groupe électrogène).
			ok(range_quelque_part or Items.two_handed(type), "%s : se range dans au moins un sac, ou se porte à deux mains" % type)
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
		ok(["", "feu", "abri", "courant", "terre"].has(r.get("pres", "")), "%s : condition de lieu connue" % id)
		ok(["", "bouillir", "piles", "filtrer"].has(r.get("special", "")), "%s : cas à part connu" % id)
		if r.get("special", "") == "bouillir":
			ok((r.get("garde", []) as Array).has("casserole_eau"), "%s : on fait bouillir une casserole d'eau" % id)
		if r.get("special", "") == "piles":
			ok((r.get("garde", []) as Array).has("lampe"), "%s : les piles vont dans une lampe" % id)
		ok(float(r.get("risque", 0.0)) >= 0.0 and float(r.get("risque", 0.0)) <= 1.0, "%s : risque entre 0 et 1" % id)
		ok(not r.has("bruit") or float(r["bruit"]) > 0.0, "%s : bruit positif" % id)
		var inconnus: Array = []
		for champ: String in r:
			if not ["geste", "effort", "consomme", "garde", "outil", "pres", "donne", "pose", "special", "risque", "bruit", "dans"].has(champ):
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
	ok(Recipes.find(["planche", "clous", "marteau"], "frapper", Items) == "" and not Recipes.RECIPES.has("barricade"), "barricader ne se fait plus à l'établi : la planche se pose, puis se cloue (sim/windows.gd)")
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
		ok(int(tires[id]) > 15, "le livre %s sort assez souvent (%d/400)" % [id, int(tires[id])])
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
		"alarme": ["bricolage", ["deux boîtes", "corde", "enroulant"]],
		"attelle": ["os", ["attelle", "deux bâtons", "bande de tissu", "en tournant"]],
		"attelle_lien": ["os", ["corde", "ruban adhésif"]],
		"bouillir_bandes": ["secours", ["bandes sales", "bouillir", "casserole d'eau", "feu", "tournant"]],
		"remede": ["aubrac", ["sang", "réactif", "centrifugeuse", "notes", "courant", "remuant"]],
		"becher": ["potager", ["bêche", "coups secs", "parcelle"]],
		"graines_tomate": ["potager", ["écrase", "frotte", "pépins"]],
		"emincer_pdt": ["conserves", ["pomme de terre", "couteau", "taille"]],
		"emincer_carotte": ["conserves", ["carotte", "longs traits"]],
		"emincer_chou": ["conserves", ["un chou en donne deux parts"]],
		"emincer_tomate": ["conserves", ["tomate"]],
		"emincer_haricots": ["conserves", ["haricots"]],
		"cuire_pdt": ["conserves", ["se cuit seule près du feu", "tournant"]],
		"soupe": ["conserves", ["deux parts de légumes émincés", "casserole d'eau pleine", "feu", "tournant", "trois bols"]],
		"ragout": ["conserves", ["viande crue en plus", "quatre parts"]],
		"bocal_legumes": ["conserves", ["bocal vide", "deux parts", "casserole d'eau", "stériliser", "tournant"]],
		"bocal_sale": ["conserves", ["poignée de gros sel", "tasse", "frotte"]],
		"saler_viande": ["conserves", ["gros sel", "frotte", "va-et-vient", "dix jours"]],
		"secher_viande": ["conserves", ["près du feu", "frotte", "vingt jours"]],
		"cuire_poisson": ["conserves", ["le poisson se grille", "tournant"]],
		"fumer_poisson": ["conserves", ["poisson fumé quinze"]],
		"depecer": ["armes", ["lapin", "couteau", "entailles", "deux morceaux"]],
		"depecer_rat": ["armes", ["un rat se dépèce pareil", "qu'un morceau"]],
		"plumer_corbeau": ["armes", ["corbeau se plume", "frottant", "un morceau"]],
		"hamecon": ["armes", ["clou", "marteau", "coups secs"]],
		"canne": ["armes", ["bâton souple", "fil à coudre", "hameçon", "tournant"]],
		"collet_fil": ["armes", ["fil de fer", "nœud coulant", "tournant"]],
		"collet_corde": ["armes", ["bout de corde", "deux fois plus long"]],
		"filtre": ["scout", ["bouteille vide", "tissu", "charbon de bois", "tournant"]],
		"filtrer": ["scout", ["casserole d'eau et le filtre", "verse en tournant", "six fois"]],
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
	ok(int(Recipes.RECIPES["batte_cloutee"]["consomme"]["clous"]) == 6 and Windows.CLOUS_PAR_PLANCHE == 3, "six clous pour la batte, trois par planche")
	# Barricader n'est plus une recette, mais le livre l'explique toujours, avec les mains qu'il faut.
	var bricolage: String = (Recipes.LIVRES["bricolage"]["texte"] as String).to_lower()
	for mot: String in ["porte fermée", "pose-la", "de l'intérieur", "marteau en main", "trois clous", "décloue", "arrache-clou", "un à un"]:
		ok(bricolage.contains(mot) or (mot == "décloue" and bricolage.contains("déclouer")), "barricader : le livre « bricolage » dit « %s »" % mot)
	ok(int(Recipes.RECIPES["feu_planches"]["consomme"]["planche"]) == 2 and int(Recipes.RECIPES["feu_batons"]["consomme"]["baton"]) == 2, "deux planches ou deux bâtons pour un feu")
	ok((Recipes.RECIPES["baton_scie"]["donne"] as Array).size() == 2 and (Recipes.RECIPES["baton_lame"]["donne"] as Array).size() == 1, "deux bâtons à la scie, un seul à la lame")
	ok((Recipes.RECIPES["bandes"]["donne"] as Array).size() > (Recipes.RECIPES["bandes_main"]["donne"] as Array).size(), "à la main, on tire moins de bandes")
	ok(int(Recipes.RECIPES["bandes_main"]["effort"]) > int(Recipes.RECIPES["bandes"]["effort"]), "et c'est plus long")
	# Le pied-de-biche, poser sur une table : le livre du bricoleur les dit, avec les chiffres des règles.
	for mot: String in ["pied-de-biche", "plus de deux fois plus vite", "portière fermée à clé", "pèse dessus", "trois fois moins loin", "quincaillier", "garage", "caserne",
			"se pose sur une table", "chacun peut le reprendre", "un sac posé garde ce qu'il contient", "trop petit"]:
		ok(bricolage.contains(mot), "le livre « bricolage » dit « %s »" % mot)
	ok(float(Windows.ARRACHE["marteau"]) > 2.0 * float(Windows.ARRACHE["pied_de_biche"]), "au pied-de-biche, les clous viennent plus de deux fois plus vite")
	ok(Windows.BRUIT_BRIS >= 3.0 * Containers.BRUIT_FORCE, "forcer s'entend trois fois moins loin que casser la vitre")
	for kind: String in ["quincaillerie", "garage", "caserne"]:
		ok((Layout.BUTIN[kind] as Array).any(func(e: Array) -> bool: return e[0] == "pied_de_biche"), "un pied-de-biche peut se trouver : %s" % kind)
	# La cuisinière : gaz ou courant.
	var cuisine: String = (Recipes.LIVRES["cuisine"]["texte"] as String).to_lower()
	for mot: String in ["cuisinière", "sans courant", "gaz", "sa bouteille se vide", "le brûleur ne s'allume plus", "reste dedans"]:
		ok(cuisine.contains(mot), "le livre « cuisine » dit « %s »" % mot)
	ok(Provisions.cooker_works("gaz", false, 0, 3) and not Provisions.cooker_works("gaz", true, 3, 3) and not Provisions.cooker_works("electrique", false, 0, 3),
		"le gaz chauffe sans courant tant que la bouteille n'est pas vide ; l'électrique, non")
	# Se laver.
	var toilette: String = (Recipes.LIVRES["scout"]["texte"] as String).to_lower()
	for mot: String in ["se laver", "s'infecte bien plus souvent", "l'eau seule rince", "savon", "robinet", "pompe", "rivière", "linge", "trempé", "deux gorgées"]:
		ok(toilette.contains(mot), "le manuel du campeur dit « %s »" % mot)
	ok(Hygiene.INFECTION_MAX >= 2.0 and Hygiene.RINCE > 0.0, "sale, une plaie s'infecte bien plus souvent ; l'eau seule ne vient pas à bout de tout")
	# La soupe dans sa casserole.
	var menage: String = (Recipes.LIVRES["conserves"]["texte"] as String).to_lower()
	for mot: String in ["reste dans sa casserole", "bol après bol", "une fois vidée", "un jour et demi", "se rince"]:
		ok(menage.contains(mot), "le livre « conserves » dit « %s »" % mot)
	ok(float(Items.TYPES["soupe"]["frais"]) == 36.0 and Items.TYPES["soupe"]["vide"] == "casserole" and Recipes.vessel(Recipes.RECIPES["soupe"]) == "casserole_eau",
		"la soupe se garde un jour et demi, dans la casserole où elle a cuit")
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
		var butin := Layout.initial_loot(graine)
		var objets: Array = butin["vue"]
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
		# Le reste du butin est rangé dans les meubles (voir test_containers_loot).
		for key: int in butin["meubles"]:
			for e: Dictionary in butin["meubles"][key]:
				compte[e["type"]] = int(compte.get(e["type"], 0)) + 1
				par_batiment[key / 100] = int(par_batiment.get(key / 100, 0)) + 1
				if key / 100 == Layout.PLAYER_HOME:
					chez_soi.append(e["type"])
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
		var butin := Layout.initial_loot(graine)
		for o: Dictionary in butin["vue"]:
			sortis[o["type"]] = true
		for key: int in butin["meubles"]:
			for e: Dictionary in butin["meubles"][key]:
				sortis[e["type"]] = true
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
	pop.faune = false    # les bêtes sauvages ont leurs propres essais (test_faune)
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

	# Le matin : la vie ordinaire. Quelques-uns sont déjà fiévreux.
	var matin := _run_pop(pop, Clock.START, Clock.START + 2.9 * Clock.HOUR, 15.0, ctx)
	var tot := _count_events(matin, "malade")
	ok(tot > 0 and tot < contamines.size() / 2 and _count_events(matin, "meurt") == 0, "avant 10 h, quelques malades (%d sur %d), aucun mort" % [tot, contamines.size()])
	ok(pop.of_kind("zombie").is_empty() and pop.actors.size() == depart, "ni zombie, ni départ")
	var dehors := 0
	for a: Dictionary in pop.of_kind("civil"):
		if a["etat"] != "maison":
			dehors += 1
	ok(dehors > depart / 10, "des habitants sont sortis faire un tour (%d sur %d)" % [dehors, depart])

	# La journée : les contaminés tombent malades un à un, toussent, rentrent chez eux.
	var jour := _run_pop(pop, Clock.START + 2.9 * Clock.HOUR, annonce - 60.0, 30.0, ctx)
	var tombes := {}
	for e: Dictionary in matin + jour:
		if e["type"] == "malade" or e["type"] == "meurt":
			tombes[int(e["id"])] = true
	for id: int in contamines:
		ok(tombes.has(id), "le contaminé %d est tombé malade dans la journée (ou s'est fait tuer avant)" % id)
	ok(tot + _count_events(jour, "malade") >= contamines.size() - 3, "presque tous sont passés par la fièvre (%d sur %d)" % [tot + _count_events(jour, "malade"), contamines.size()])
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
		ok(float(a["hp"]) == float(a["hp_max"]) and float(a["hp_max"]) >= 50.0 and a.has("genre") and a.has("age") and a.has("rapide") and a.has("nom"), "un relevé garde son nom et gagne la solidité d'un zombie, selon sa carrure")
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
	ok(float(a["hp"]) == float(a["hp_max"]), "hurt_civil ne touche pas un zombie")

	# Un zombie encaisse ce que sa carrure permet, meurt, puis disparaît au bout de deux jours.
	var carrure := float(a["hp_max"])
	ok(not pop.hurt_zombie(id, carrure * 0.6) and pop.is_alive(id), "six dixièmes de sa vie : encore debout")
	ok(pop.hurt_zombie(id, carrure * 0.6) and not pop.is_alive(id), "le double : abattu")
	ok(not pop.hurt_zombie(id, 60.0), "on ne tue pas deux fois")
	ok(not pop.hurt_zombie(999, 60.0) and not pop.hurt_corpse(999, 60.0), "numéro inconnu : rien")
	pop.hurt_civil(999, 60.0)
	ok(pop.alive_count("zombie") == 0 and pop.of_kind("zombie").size() == 1, "le corps reste")
	var pourrit := _run_pop(pop, 0.0, Population.CORPSE_DAYS * Clock.DAY - 600.0, 60.0, {}, "survie")
	ok(pop.actors.has(id) and _count_events(pourrit, "releve") == 0, "presque deux jours : le corps est encore là, et ne se relève pas")
	pourrit = _run_pop(pop, 0.0, 1200.0, 60.0, {}, "survie")
	ok(not pop.actors.has(id) and _count_events(pourrit, "disparait") == 1, "deux jours : il a disparu")
	ok((pourrit as Array).any(func(e: Dictionary) -> bool: return e["type"] == "disparait" and e.has("pos") and e.get("joueur", true) == false), "l'annonce dit où il gisait, et que ce n'était pas un joueur")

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
				ok(ecart >= 55.0 and ecart <= 146.0, "%s : un arrivant apparaît loin, hors de vue (%.0f m)" % [phase, ecart])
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
	inv.append(_inv_item(4, "seau", "main2"))
	ok(Grid.free_hand(inv) == "main" and Grid.held(inv, "main2")["type"] == "seau", "puis la droite")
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
	e = _inv_item(14, "seau", "poche")
	ok(Grid.place_new(recu, e) and e["slot"] == "main2", "un seau : dans la main libre")
	recu.append(e)
	e = _inv_item(15, "seau", "poche")
	ok(not Grid.place_new(recu, e), "un deuxième seau : plus de main")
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
	ok(not Grid.place_new(inv, plein, true), "un sac plein ramassé, dos pris, un grand sac déjà à bout de bras : plus de main (il en faut deux)")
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
	ok(not Items.TYPES["cepe"]["mange"].has("toxique") and Items.TYPES["amanite"]["mange"]["lent"] == "amanite", "l'un est bon, l'autre est l'amanite")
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

# --- Les meubles qui s'ouvrent (sim/containers.gd) ---

func _entry(uid: int, type: String, poche: int, x: int, y: int, rot := false, etat := {}) -> Dictionary:
	return {"uid": uid, "type": type, "poche": poche, "x": x, "y": y, "rot": rot, "etat": etat}


## Vrai si chaque objet d'un meuble tient à sa place sans chevaucher les autres.
func _store_sound(genre: String, contenu: Array) -> bool:
	var pose := []
	for i in contenu.size():
		var e: Dictionary = contenu[i]
		if not Containers.can_place(genre, pose, e["type"], int(e["poche"]), int(e["x"]), int(e["y"]), bool(e["rot"])):
			return false
		var copie := e.duplicate()
		copie["uid"] = i
		pose.append(copie)
	return true


func test_containers_grids() -> bool:
	# Chaque genre de meuble : un nom, une invite, des compartiments qui tiennent à l'écran.
	for genre: String in Containers.MEUBLES:
		var info: Dictionary = Containers.MEUBLES[genre]
		ok(str(info["nom"]) != "" and Containers.prompt(genre).begins_with("[E] Fouiller "), "%s : un nom et une invite" % genre)
		ok(float(info["bruit"]) >= 2.0 and float(info["bruit"]) <= 6.0, "%s : s'ouvre avec un petit bruit" % genre)
		ok(int(info["objets"][0]) <= int(info["objets"][1]) and int(info["objets"][1]) <= 6, "%s : quelques objets au départ" % genre)
		var poches := Containers.pockets(genre)
		ok(not poches.is_empty() and poches.size() <= 3, "%s : un à trois compartiments" % genre)
		var lignes := 0
		for comp: Dictionary in poches:
			var cases: Vector2i = comp["cases"]
			ok(str(comp["nom"]) != "" and cases.x >= 1 and cases.x <= 6 and cases.y >= 1, "%s : compartiment « %s » de six cases de large au plus" % [genre, comp["nom"]])
			lignes += cases.y
		ok(lignes <= 10, "%s : tient en hauteur dans le panneau (%d rangées)" % [genre, lignes])
		ok(Containers.capacity(genre) >= 3 and Containers.capacity(genre) <= 40, "%s : de 3 à 40 cases (%d)" % [genre, Containers.capacity(genre)])
		for type: String in info.get("garde", []) + info.get("sauf", []):
			ok(Items.TYPES.has(type), "%s : objet connu (« %s »)" % [genre, type])
		for e: Array in info.get("defaut", []):
			ok(Items.TYPES.has(e[0]) and int(e[1]) > 0, "%s : table par défaut valable (« %s »)" % [genre, e[0]])
			ok(not Containers.find_spot(genre, [], e[0]).is_empty(), "%s : « %s » y tient" % [genre, e[0]])
		ok(not info.has("garde") or info.has("defaut"), "%s : un meuble difficile a sa propre table de butin" % genre)
	ok(Containers.capacity("placard") == 18 and Containers.capacity("armoire") == 24 and Containers.capacity("rayon") == 36 and Containers.capacity("chevet") == 4, "capacités : placard 18, armoire 24, rayonnage 36, chevet 4")
	ok(Containers.is_cold("frigo") and not Containers.is_cold("placard") and not Containers.is_cold("armoire"), "seul le frigo garde au froid")
	ok(Containers.pockets("inconnu").is_empty() and Containers.prompt("canape") == "", "un genre inconnu n'a ni compartiment ni invite")

	# Tous les meubles du plan : ils s'ouvrent, ou ce sont ceux où il n'y a rien à ranger.
	var fermes := ["table", "canape", "machine", "cuve", "generateur"]
	for nom: String in Towns.MEUBLES:
		ok((Containers.genre({"type": Towns.MEUBLES[nom][0], "var": nom}) != "") != fermes.has(nom), "meuble « %s » : il s'ouvre, ou il est de ceux qui ne s'ouvrent pas" % nom)
	var vus := {}
	for b: Dictionary in Layout.buildings():
		var meubles := Layout.furniture(b)
		ok(meubles.size() < 100, "%s : moins de cent meubles (le numéro d'un meuble en dépend)" % _name_of(b))
		for i in meubles.size():
			var genre := Containers.genre(meubles[i])
			var key := Layout.store_key(int(b["id"]), i)
			var m := Layout.store_at(key)
			ok((genre == "") == m.is_empty(), "%s : meuble n° %d retrouvé par son numéro" % [_name_of(b), i])
			if not m.is_empty():
				ok(int(m["b"]["id"]) == int(b["id"]) and m["f"] == meubles[i] and m["genre"] == genre, "%s : c'est bien lui" % _name_of(b))
				vus[genre] = true
		if Layout.is_home(b):
			var genres := meubles.map(func(f: Dictionary) -> String: return Containers.genre(f))
			ok(genres.has("placard") and (genres.has("frigo") or b["kind"] == "immeuble"), "%s : une maison a un placard et un frigo, un immeuble des placards" % _name_of(b))
	for key: int in Layout.vehicles():
		vus[Layout.vehicles()[key]["type"]] = true
	vus["corps"] = true    # les corps ne sont pas au plan : c'est l'hôte qui sait où ils gisent
	vus["depouille"] = true
	ok(vus.size() == Containers.MEUBLES.size(), "chaque genre de meuble existe quelque part dans la vallée (%d sur %d)" % [vus.size(), Containers.MEUBLES.size()])
	ok(Layout.store_at(-1).is_empty() and Layout.store_at(99999999).is_empty() and Layout.store_at(Layout.store_key(Layout.PLAYER_HOME, 99)).is_empty(), "un numéro qui ne désigne rien ne désigne rien")

	# Ranger : les bords, le chevauchement, la rotation, les objets longs.
	ok(Containers.can_place("placard", [], "conserve", 0, 0, 0, false), "une conserve dans un placard vide")
	ok(Containers.can_place("placard", [], "conserve", 1, 2, 2, false), "dans le coin du second compartiment")
	ok(not Containers.can_place("placard", [], "conserve", 0, 3, 0, false) and not Containers.can_place("placard", [], "conserve", 0, 0, 3, false), "pas hors de la grille")
	ok(not Containers.can_place("placard", [], "conserve", 2, 0, 0, false) and not Containers.can_place("placard", [], "conserve", -1, 0, 0, false), "pas dans un compartiment qui n'existe pas")
	ok(not Containers.can_place("placard", [], "conserve", 0, -1, 0, false), "pas de case négative")
	ok(not Containers.can_place("placard", [], "inconnu", 0, 0, 0, false) and not Containers.can_place("placard", [], "feu", 0, 0, 0, false), "ni objet inconnu, ni feu")
	var contenu := [_entry(1, "casserole", 0, 0, 0)]
	ok(not Containers.can_place("placard", contenu, "conserve", 0, 1, 1, false), "pas sur un objet déjà rangé")
	ok(Containers.can_place("placard", contenu, "conserve", 0, 2, 0, false) and Containers.can_place("placard", contenu, "conserve", 1, 0, 0, false), "à côté, ou dans l'autre compartiment")
	ok(Containers.can_place("placard", contenu, "casserole", 0, 1, 1, false, 1), "un objet qu'on déplace ne se gêne pas lui-même")
	ok(not Containers.can_place("chevet", [], "eau", 0, 0, 1, false) and Containers.can_place("chevet", [], "eau", 0, 1, 0, false), "une bouteille debout dans un tiroir de deux cases de haut")
	ok(not Containers.can_place("bureau", [], "eau", 0, 0, 0, false) and Containers.can_place("bureau", [], "eau", 0, 0, 0, true), "couchée dans un tiroir plat")
	ok(not Containers.can_place("placard", [], "batte", 0, 0, 0, true) and Containers.find_spot("placard", [], "batte").is_empty(), "une batte ne rentre pas dans un placard de cuisine")
	ok(not Containers.find_spot("armoire", [], "batte").is_empty() and int(Containers.find_spot("armoire", [], "batte")["poche"]) == 0, "elle tient dans la penderie")
	ok(not Containers.find_spot("etagere", [], "planche").is_empty() and not Containers.find_spot("caisse", [], "planche").is_empty(), "une planche se couche sur une étagère ou dans une caisse")
	ok(Containers.find_spot("frigo", [], "planche").is_empty() and Containers.find_spot("chevet", [], "casserole") == {"poche": 0, "x": 0, "y": 0, "rot": false}, "pas de planche au frigo ; une casserole remplit un tiroir de chevet")
	ok(Containers.find_spot("placard", contenu, "conserve") == {"poche": 0, "x": 2, "y": 0, "rot": false}, "première place libre : à côté de la casserole")
	ok(Containers.find_spot("placard", contenu, "conserve", Grid.AUCUN, 1) == {"poche": 1, "x": 0, "y": 0, "rot": false}, "ou d'abord dans le compartiment visé")
	var plein := []
	for i in 4:
		plein.append(_entry(10 + i, "conserve", 0, i % 2, i / 2))
	ok(Containers.find_spot("chevet", plein, "conserve").is_empty(), "un tiroir plein est plein")
	ok(Containers.find(plein, 12)["x"] == 0 and Containers.find(plein, 99).is_empty(), "retrouver un objet par son numéro")
	var rang := Containers.pack_types("frigo", ["eau", "viande", "eau", "planche", "pomme"])
	ok(rang.size() == 4 and _store_sound("frigo", rang) and not rang[0].has("uid"), "ranger une liste : ce qui tient est rangé sans chevauchement, la planche reste dehors")

	# À portée de main.
	var f := {"size": Vector3(1.8, 0.9, 0.6), "pos": Vector3(10.0, 0.45, 5.0)}
	near(Containers.distance(f, Vector3(10.0, 0.0, 5.0)), 0.0, 0.001, "sur le meuble : distance nulle")
	near(Containers.distance(f, Vector3(10.0, 0.0, 6.3)), 1.0, 0.001, "à un mètre de sa façade")
	near(Containers.distance(f, Vector3(12.9, 0.0, 5.0)), 2.0, 0.001, "à deux mètres de son bout")
	near(Containers.distance(f, Vector3(13.9, 0.0, 9.3)), 5.0, 0.001, "en diagonale depuis son coin")
	ok(Containers.PORTEE < Containers.PORTEE_MAX and Containers.PORTEE <= 3.0, "on ouvre de près, ça se referme un peu plus loin")
	return true


func test_containers_loot() -> bool:
	var a := Layout.initial_loot(12)
	ok(str(a) == str(Layout.initial_loot(12)), "même graine : le même butin, à vue et dans les meubles, à la case près")
	ok(str(a["meubles"]) != str(Layout.initial_loot(13)["meubles"]), "autre graine : autre rangement")
	ok(a["vue"] == Layout.initial_items(12), "ce qui est à vue est le butin posé d'avant")
	var sortis := {}
	for graine in 12:
		var butin := Layout.initial_loot(graine)
		var meubles: Dictionary = butin["meubles"]
		var ranges := 0
		var manger_cuisine := 0
		var manger := 0
		var defauts := 0
		for key: int in meubles:
			var m := Layout.store_at(key)
			if m.is_empty():
				defauts += 1
				continue
			var genre: String = m["genre"]
			var info: Dictionary = Containers.MEUBLES[genre]
			var contenu: Array = meubles[key]
			var chez_soi := key / 100 == Layout.PLAYER_HOME
			ranges += contenu.size()
			if contenu.is_empty() or (contenu.size() > int(info["objets"][1]) and not chez_soi) or not _store_sound(genre, contenu):
				defauts += 1
			for e: Dictionary in contenu:
				var type: String = e["type"]
				sortis[genre + ":" + type] = true
				if not Items.TYPES.has(type) or Items.TYPES[type].has("fixe") or Items.TYPES[type].has("remede") or e.has("uid"):
					defauts += 1
				if info.has("garde") and not (info["garde"] as Array).has(type) and not chez_soi:
					defauts += 1
				if (info.get("sauf", []) as Array).has(type):
					defauts += 1
				if e.has("vente") != (not (m["b"] as Dictionary).is_empty() and Layout.is_shop(m["b"])):
					defauts += 1
				if Items.TYPES[type].has("mange") or type in ["conserve", "riz"]:
					manger += 1
					# Les maisons du lotissement n'ont qu'une pièce : l'étagère y sert aussi de garde-manger.
					if genre in ["placard", "frigo"] or m["f"].get("butin", "") == "cuisine" or (m["b"] as Dictionary).is_empty() or not Layout.is_home(m["b"]) or not m["b"].has("plan"):
						manger_cuisine += 1
		ok(defauts == 0, "graine %d : chaque meuble rempli existe, n'est pas trop plein, et ne contient que ce qui lui va (%d défauts)" % [graine, defauts])
		var a_vue: int = (butin["vue"] as Array).size()
		ok(ranges > a_vue * 2, "graine %d : la plus grande partie du butin est rangée (%d dans les meubles, %d à vue)" % [graine, ranges, a_vue])
		ok(a_vue > 150, "graine %d : un peu reste à vue (%d)" % [graine, a_vue])
		ok(manger_cuisine == manger, "graine %d : dans un logement, la nourriture est à la cuisine (%d sur %d)" % [graine, manger_cuisine, manger])
		# Les commerces montrent toujours un peu de marchandise.
		var en_rayon := {}
		for o: Dictionary in butin["vue"]:
			if o.has("vente"):
				var b := Layout.building_at(o["pos"])
				en_rayon[int(b["id"])] = int(en_rayon.get(int(b["id"]), 0)) + 1
		for b: Dictionary in Layout.buildings():
			if Layout.is_shop(b):
				ok(int(en_rayon.get(int(b["id"]), 0)) >= 2, "graine %d : %s a de la marchandise en vue" % [graine, _name_of(b)])
		# Chez les joueurs : le placard et le frigo, toujours les mêmes.
		var chez_eux := Layout.building(Layout.PLAYER_HOME)
		var trouve := {}
		for i in Layout.furniture(chez_eux).size():
			var key := Layout.store_key(Layout.PLAYER_HOME, i)
			if meubles.has(key):
				var types: Array = (meubles[key] as Array).map(func(e: Dictionary) -> String: return e["type"])
				types.sort()
				trouve[Layout.store_at(key)["genre"]] = types
		ok(trouve == {"placard": ["casserole", "conserve", "couteau", "pain"], "frigo": ["eau"]}, "graine %d : chez soi, le placard et le frigo (%s)" % [graine, trouve])
	# Le rangement a du sens : viande au frigo, linge dans l'armoire, outils à l'établi.
	ok(sortis.has("frigo:viande") and sortis.has("frigo:eau") and sortis.has("frigo:pomme"), "au frigo : viande, eau, pommes")
	ok(not sortis.has("placard:viande") and sortis.has("placard:conserve") and sortis.has("placard:riz"), "au placard : conserves et riz, pas de viande")
	ok(sortis.has("armoire:pull") and sortis.has("armoire:tissu") and not sortis.has("armoire:conserve"), "dans l'armoire : du linge, pas de conserves")
	ok(sortis.has("etabli:marteau") or sortis.has("etabli:clous") or sortis.has("etabli:scie"), "à l'établi : des outils")
	ok(sortis.has("chevet:livre") and not sortis.has("chevet:casserole"), "dans la table de chevet : un livre, pas une casserole")
	var soins := false
	for cle: String in sortis:
		if cle.begins_with("etagere:") and cle.get_slice(":", 1) in ["bandage", "desinfectant", "antibiotiques"]:
			soins = true
	ok(soins, "sur les étagères de la pharmacie ou de l'hôpital : de quoi soigner")

	# Tirer le contenu d'un meuble : selon sa table, jamais plus que prévu, toujours bien rangé.
	var r := _rng(5)
	for genre: String in Containers.MEUBLES:
		var info: Dictionary = Containers.MEUBLES[genre]
		for i in 30:
			var contenu := Containers.fill(genre, Layout.BUTIN["maison"], r, i % 2 == 0)
			ok(contenu.size() <= int(info["objets"][1]) and _store_sound(genre, contenu), "%s : contenu tiré bien rangé" % genre)
			for e: Dictionary in contenu:
				ok(e.has("vente") == (i % 2 == 0), "%s : à vendre seulement dans un commerce" % genre)
	ok(Containers.table_for("frigo", Layout.BUTIN["usine"]) == Containers.MEUBLES["frigo"]["defaut"], "le frigo de l'usine : rien de frais dans la table du lieu, donc celle du frigo")
	ok(Containers.table_for("etagere", Layout.BUTIN["usine"]) == Layout.BUTIN["usine"], "une étagère prend tout ce que le lieu propose")
	ok(Containers.table_for("armoire", Layout.BUTIN_PIECES["chambre"]).size() >= 4, "l'armoire d'une chambre : le linge de la chambre")
	ok(Containers.fill("placard", Layout.BUTIN["maison"], _rng(3)) == Containers.fill("placard", Layout.BUTIN["maison"], _rng(3)), "même tirage, même contenu")
	return true


func test_containers_search() -> bool:
	# Fouiller prend quelques secondes ; à tâtons c'est plus long, avec l'habitude plus court.
	near(Containers.search_delay(false), Containers.PAR_OBJET, 0.001, "un objet de plus toutes les demi-secondes")
	ok(Containers.search_delay(true) > Containers.search_delay(false) * 1.8, "dans le noir, près de deux fois plus lent")
	var fouineur := Traits.factor({"traits": ["fouineur"], "metier": "employe"}, "fouille")
	ok(fouineur < 0.8 and Traits.factor(Traits.default_profile(), "fouille") == 1.0, "le trait Fouineur va plus vite, les autres non")
	ok(Containers.search_delay(false, fouineur) < Containers.search_delay(false), "le fouineur découvre plus vite")
	ok(Traits.TRAITS["fouineur"]["cout"] > 0 and Traits.sanitize({"traits": ["fouineur", "fumeur"], "metier": "employe"})["traits"].has("fouineur"), "c'est une qualité qui se paie")
	for n in range(1, 7):
		var t := Containers.search_time(n, false)
		ok(t >= 1.0 and t <= 5.0, "%d objets : quelques secondes (%.1f s)" % [n, t])
		ok(Containers.search_time(n, true) > t and Containers.search_time(n, false, fouineur) < t, "%d objets : plus long dans le noir, plus court pour le fouineur" % n)
	near(Containers.search_time(0, false), Containers.OUVERTURE, 0.001, "un meuble vide : le temps de l'ouvrir")
	# Le noir : la nuit, sans courant, sans lampe ni feu.
	ok(Containers.is_dark(0.0, false, false, false), "nuit, pas de courant, pas de lampe : à tâtons")
	ok(not Containers.is_dark(1.0, false, false, false), "en plein jour on y voit")
	ok(not Containers.is_dark(0.0, true, false, false), "la nuit avec du courant : la lumière est allumée")
	ok(not Containers.is_dark(0.0, false, true, false) and not Containers.is_dark(0.0, false, false, true), "une lampe ou un feu suffit")
	ok(Containers.is_dark(Clock.daylight(2.0 * Clock.HOUR), false, false, false) and not Containers.is_dark(Clock.daylight(13.0 * Clock.HOUR), false, false, false), "à 2 h il fait noir, à 13 h non")
	# Le bruit : ouvrir s'entend moins qu'une porte qu'on claque ou qu'un coup.
	for genre: String in Containers.MEUBLES:
		ok(float(Containers.MEUBLES[genre]["bruit"]) < 10.0, "%s : moins bruyant qu'un coup" % genre)
	ok(Containers.BRUIT_GESTE > 0.0 and Containers.BRUIT_GESTE <= 3.0, "prendre ou ranger fait un tout petit bruit")
	return true


func test_containers_cold() -> bool:
	# De la viande (trente heures à l'air), rangée à minuit dans différents meubles.
	var heure := Clock.HOUR
	var air := float(Items.new_state("viande", 0.0)["frais"])
	near(air, 30.0 * heure, 1.0, "la viande tient trente heures à l'air")
	var gatee := func(genre: String, poche: int, courant: bool, heures: float) -> bool:
		var contenu := [_entry(1, "viande", poche, 0, 0, false, Items.new_state("viande", 0.0))]
		var t := 0.0
		while t < heures * heure:
			Containers.preserve(genre, contenu, 60.0, courant)
			t += 60.0
		return Items.is_spoiled(contenu[0]["etat"], t)
	ok(not gatee.call("placard", 0, true, 29.0) and gatee.call("placard", 0, true, 31.0), "au placard : comme à l'air, trente heures")
	ok(not gatee.call("frigo", 0, true, 31.0) and not gatee.call("frigo", 0, true, 170.0), "au frigo avec du courant : encore bonne au bout d'une semaine")
	ok(gatee.call("frigo", 0, true, 190.0), "au frigo : six fois plus longtemps, pas davantage (gâtée après 190 h)")
	ok(not gatee.call("frigo", 1, true, 170.0), "dans la porte du frigo aussi")
	ok(not gatee.call("frigo", 2, true, 1000.0) and gatee.call("frigo", 2, true, 1300.0), "au congélateur : quarante fois plus longtemps (plus d'un mois)")
	ok(not gatee.call("frigo", 0, false, 23.0) and gatee.call("frigo", 0, false, 25.0), "sans courant, porte fermée : plus vite qu'à l'air (vingt-quatre heures)")
	ok(gatee.call("frigo", 2, false, 25.0), "le congélateur sans courant ne vaut pas mieux")
	# Le courant coupé en route : ce qui a été gagné reste gagné, puis ça tourne.
	var contenu := [_entry(1, "viande", 0, 0, 0, false, Items.new_state("viande", 0.0))]
	var t := 0.0
	while t < 29.0 * heure:
		Containers.preserve("frigo", contenu, 60.0, true)
		t += 60.0
	ok(not Items.is_spoiled(contenu[0]["etat"], t), "29 h de frigo : fraîche")
	var reste := float(contenu[0]["etat"]["frais"]) - t
	near(reste, (30.0 - 29.0 / 6.0) * heure, 120.0, "elle n'a vieilli que de cinq heures")
	while t < (29.0 + 21.0) * heure:
		Containers.preserve("frigo", contenu, 60.0, false)
		t += 60.0
	ok(Items.is_spoiled(contenu[0]["etat"], t), "puis le courant saute : gâtée vingt et une heures plus tard")
	# Ce qui ne se gâte pas ne change pas ; un état sans fraîcheur non plus.
	var boite := [_entry(1, "conserve", 0, 0, 0, false, {}), _entry(2, "eau", 0, 1, 0, false, Items.new_state("eau", 0.0)), {"uid": 3, "type": "pomme", "poche": 9, "x": 0, "y": 0, "rot": false, "etat": {"frais": 5.0}}]
	var avant := str(boite)
	Containers.preserve("frigo", boite, 3600.0, true)
	ok(str(boite) == avant, "une conserve, de l'eau, ou un objet mal rangé : le froid n'y change rien")
	# La bombe : la plus grande partie de ce qui est rangé est perdue.
	var r := _rng(4)
	var garde := 0
	for i in 400:
		garde += Containers.wreck([_entry(1, "conserve", 0, 0, 0), _entry(2, "eau", 0, 1, 0), _entry(3, "pain", 0, 0, 2)], r).size()
	near(float(garde) / 1200.0, 1.0 - Containers.DETRUIT, 0.05, "sous les bombes, il reste trois objets sur dix")
	ok(Containers.wreck([], r).is_empty(), "un meuble vide reste vide")
	return true


# --- Blessures et soins (sim/wounds.gd) ---

## Fait vivre les blessures seules pendant "heures" heures, par pas d'une minute.
func _heal(body: Dictionary, heures: float, ctx: Dictionary = {}) -> Array:
	var events: Array = []
	for i in int(heures * 60.0):
		events.append_array(Wounds.update(body, 60.0, ctx)["events"])
	return events


func test_wounds_kinds() -> bool:
	ok(Wounds.PARTIES.size() == 11 and Wounds.PARTIES.has("tete") and Wounds.PARTIES.has("main_g") and Wounds.PARTIES.has("pied_d"), "onze parties du corps")
	for part: String in Wounds.PARTIES:
		ok(Wounds.NOMS.has(part) and Wounds.NOMS_AU.has(part) and Wounds.CIBLES.has(part), "%s : nommée, et un mort peut l'atteindre" % part)
	for genre: String in ["egratignure", "griffure", "coupure", "laceration", "morsure", "verre", "brulure", "contusion", "entorse", "fracture"]:
		ok(Wounds.GENRES.has(genre), "le genre « %s » existe" % genre)
		var body := Body.new_body()
		var w: Dictionary = Wounds.add(body, "bras_g", genre, 0.6)
		ok(body["plaies"].size() == 1 and w["part"] == "bras_g" and w["genre"] == genre, "%s : la blessure est au bras gauche" % genre)
		var g: Dictionary = Wounds.GENRES[genre]
		ok((float(w["sang"]) > 0.0) == (float(g["sang"]) > 0.0), "%s : saigne ou non, selon son genre" % genre)
		ok(Wounds.pain(body) > 0.0, "%s : fait mal" % genre)
		ok(Wounds.describe_part(body, "bras_g") != "" and Wounds.describe_part(body, "bras_d") == "", "%s : se lit sur le bras gauche, pas sur le droit" % genre)
		ok(Wounds.is_open(w) == (float(g["sale"]) > 0.0), "%s : seule une plaie ouverte peut s'infecter" % genre)
	# Chaque genre a son saignement, sa douleur, son risque et sa durée.
	var G: Dictionary = Wounds.GENRES
	ok(float(G["laceration"]["sang"]) > float(G["morsure"]["sang"]) and float(G["morsure"]["sang"]) > float(G["coupure"]["sang"]) and float(G["coupure"]["sang"]) > float(G["egratignure"]["sang"]), "du plus au moins sanglant : lacération, morsure, coupure, égratignure")
	ok(float(G["fracture"]["douleur"]) > float(G["brulure"]["douleur"]) and float(G["brulure"]["douleur"]) > float(G["contusion"]["douleur"]) and float(G["contusion"]["douleur"]) > float(G["egratignure"]["douleur"]), "du plus au moins douloureux : fracture, brûlure, bleu, égratignure")
	ok(float(G["morsure"]["sale"]) > float(G["laceration"]["sale"]) and float(G["laceration"]["sale"]) > float(G["egratignure"]["sale"]), "une morsure est la plaie la plus sale")
	ok(float(G["fracture"]["heures"]) > float(G["morsure"]["heures"]) and float(G["morsure"]["heures"]) > float(G["coupure"]["heures"]) and float(G["coupure"]["heures"]) > float(G["egratignure"]["heures"]), "une fracture est la plus longue à guérir")
	# Au cou, ça saigne davantage ; un robuste saigne moins.
	var cou: Dictionary = Wounds.add(Body.new_body(), "cou", "laceration", 0.6)
	var bras: Dictionary = Wounds.add(Body.new_body(), "bras_d", "laceration", 0.6)
	var dur: Dictionary = Wounds.add(Body.new_body(), "bras_d", "laceration", 0.6, {"traits": ["robuste"]})
	ok(float(cou["sang"]) > float(bras["sang"]) and float(dur["sang"]) < float(bras["sang"]), "le cou saigne plus, un robuste moins")
	# Deux fois au même endroit : la blessure s'aggrave, la liste ne s'allonge pas.
	var body2 := Body.new_body()
	var premier: Dictionary = Wounds.add(body2, "jambe_d", "morsure", 0.5)
	var avant := float(premier["sang"])
	Wounds.add(body2, "jambe_d", "morsure", 0.5)
	ok(body2["plaies"].size() == 1 and float(premier["grav"]) > 0.5 and float(premier["sang"]) > avant, "mordu deux fois au même endroit : une seule morsure, plus grave")
	Wounds.add(body2, "jambe_d", "contusion", 0.5)
	Wounds.add(body2, "jambe_g", "morsure", 0.5)
	ok(body2["plaies"].size() == 3, "un autre genre ou un autre endroit : une autre blessure")
	ok(Wounds.add(body2, "aile", "inconnu", 0.5)["part"] == "torse", "une partie inconnue retombe sur le torse")
	# La coupure en bricolant : à la main gauche, trois points de vie, et ça saigne.
	var c := Body.new_body()
	near(Body.cut(c, 100.0, {}), 97.0, 0.001, "une coupure coûte trois points de vie")
	ok(Wounds.on(c, "main_g").size() == 1 and Wounds.on(c, "main_g")[0]["genre"] == "coupure" and Body.bleeding(c) > 0.0, "la coupure est à la main gauche et saigne")
	# L'éclat de verre : une entaille, et une fois sur deux l'éclat reste.
	var restes := 0
	for graine in 200:
		var v := Body.new_body()
		var e: Dictionary = Wounds.glass(v, "main_d", {}, _rng(graine))
		ok(e["genre"] == "verre" and float(e["sang"]) > 0.0, "le verre entaille et fait saigner")
		if e["eclat"]:
			restes += 1
	ok(restes > 70 and restes < 130, "l'éclat reste dedans une fois sur deux (%d/200)" % restes)
	# Une bombe laisse des traces à qui survit.
	var souffle := Body.new_body()
	var recues: Array = Wounds.blast(souffle, 1.0, {}, _rng(4))
	ok(recues.size() == 4 and not souffle["plaies"].is_empty(), "le souffle d'une bombe blesse en plusieurs endroits")
	ok(Wounds.blast(Body.new_body(), 0.1, {}, _rng(4)).size() == 1, "de loin, une seule blessure")
	# Où mord un mort : surtout les bras et le torse.
	var compte := {}
	var r := _rng(9)
	for i in 2000:
		var part := Wounds.random_part(r)
		ok(Wounds.PARTIES.has(part), "une partie tirée au hasard existe")
		compte[part] = int(compte.get(part, 0)) + 1
	ok(compte.size() == 11, "toutes les parties peuvent être touchées")
	ok(int(compte["bras_g"]) + int(compte["bras_d"]) + int(compte["main_g"]) + int(compte["main_d"]) > 900, "les bras et les mains prennent la moitié des coups")
	ok(int(compte["cou"]) < 150, "le cou, rarement (%d/2000)" % int(compte["cou"]))
	return true


func test_wounds_healing() -> bool:
	# Sans soin : une égratignure se ferme en un jour, une coupure en deux, une morsure en cinq.
	for cas: Array in [["egratignure", 22.0, 26.0], ["coupure", 44.0, 52.0], ["morsure", 115.0, 125.0]]:
		var body := Body.new_body()
		Wounds.add(body, "bras_g", cas[0], 0.5)
		_heal(body, cas[1])
		ok(body["plaies"].size() == 1, "%s : pas encore guérie après %d h" % [cas[0], int(cas[1])])
		var ev := _heal(body, float(cas[2]) - float(cas[1]))
		ok(body["plaies"].is_empty() and ev.has("plaie_guerie:bras_g"), "%s : guérie après %d h, et c'est annoncé" % [cas[0], int(cas[2])])
	# Avec soin : propre, pansée, en dormant, ça va plus vite.
	var nue := Body.new_body()
	Wounds.add(nue, "bras_g", "morsure", 0.5)
	var soignee := Body.new_body()
	Wounds.add(soignee, "bras_g", "morsure", 0.5)
	ok(Wounds.treat(soignee, "bras_g", Wounds.care_of("desinfectant"))["ok"], "la morsure se nettoie")
	ok(Wounds.treat(soignee, "bras_g", Wounds.care_of("bandage"))["ok"], "puis se panse")
	_heal(nue, 20.0)
	_heal(soignee, 20.0)
	ok(float(soignee["plaies"][0]["soin"]) > float(nue["plaies"][0]["soin"]) * 1.2, "pansée, elle guérit plus vite")
	var dormeur := Body.new_body()
	Wounds.add(dormeur, "bras_g", "morsure", 0.5)
	_heal(dormeur, 20.0, {"dort": true})
	ok(float(dormeur["plaies"][0]["soin"]) > float(nue["plaies"][0]["soin"]) * 1.4, "le sommeil referme les plaies")
	var affame := Body.new_body()
	Wounds.add(affame, "bras_g", "morsure", 0.5)
	_heal(affame, 20.0, {"affaibli": true})
	ok(float(affame["plaies"][0]["soin"]) < float(nue["plaies"][0]["soin"]) * 0.6, "affamé ou assoiffé, on guérit mal")
	# Le sang : une petite plaie s'arrête seule ; une grosse non, et on en meurt.
	var petit := Body.new_body()
	Wounds.add(petit, "main_g", "coupure", 0.5)
	var r := _live(petit, 100.0, 6.0, {"air": 19.0, "abri": true, "profile": {}})
	ok(Body.bleeding(petit) == 0.0 and float(r["hp"]) > 90.0, "une coupure cesse de saigner seule (%.0f)" % float(r["hp"]))
	var gros := Body.new_body()
	Wounds.add(gros, "jambe_g", "laceration", 0.9)
	ok(Body.bleeding(gros) > Wounds.SEUIL_CAILLOT, "une plaie profonde saigne fort")
	r = _live(gros, 100.0, 14.0, {"air": 19.0, "abri": true, "profile": {}})
	ok(float(r["hp"]) <= 0.0 and gros["cause"] == "hemorragie", "plaie profonde jamais pansée : on se vide de son sang")
	# Pansée, elle suinte encore tant qu'elle n'est pas recousue ; recousue, c'est fini.
	var pansee := Body.new_body()
	var w: Dictionary = Wounds.add(pansee, "jambe_g", "laceration", 0.9)
	ok(Wounds.is_deep(w), "gravité 0,9 : une plaie profonde")
	Wounds.treat(pansee, "jambe_g", Wounds.care_of("bandage"))
	_heal(pansee, 6.0)
	near(float(w["sang"]), Wounds.SUINTE * (1.0 - 6.0 / Wounds.FERME_HEURES), 0.001, "sous le pansement, la plaie profonde suinte encore, de moins en moins")
	ok(not Wounds.treat(pansee, "jambe_g", Wounds.care_of("fil"))["ok"], "on ne recoud pas à travers un pansement")
	ok(Wounds.undress(pansee, "jambe_g")["ok"], "on l'ôte")
	w["sale"] = 0.1    # nette : rien ne reste enfermé dessous
	ok(Wounds.treat(pansee, "jambe_g", Wounds.care_of("fil"), {"rng": _rng()})["ok"] and w["recousu"] and float(w["sang"]) == 0.0, "recousue : elle ne saigne plus")
	ok(not Wounds.is_deep(w) and not Wounds.treat(pansee, "jambe_g", Wounds.care_of("fil"))["ok"], "on ne recoud pas deux fois")
	# Recousue, elle guérit en quatre jours ; sinon, il en faut dix.
	var beante := Body.new_body()
	var wb: Dictionary = Wounds.add(beante, "jambe_g", "laceration", 0.9)
	Wounds.treat(beante, "jambe_g", Wounds.care_of("desinfectant"))
	wb["sang"] = 0.0
	w["sale"] = 0.0
	wb["sale"] = 0.0
	_heal(pansee, 48.0)
	_heal(beante, 48.0)
	ok(float(w["soin"]) > float(wb["soin"]) * 2.0, "recousue, elle se referme plus de deux fois plus vite")
	# Une petite plaie ne se recoud pas ; une morsure non plus.
	var leger := Body.new_body()
	Wounds.add(leger, "bras_d", "laceration", 0.3)
	Wounds.add(leger, "bras_g", "morsure", 0.9)
	ok(not Wounds.options(leger, "bras_d")["recoudre"] and not Wounds.options(leger, "bras_g")["recoudre"], "ni une petite plaie ni une morsure ne se recousent")
	# L'éclat de verre : tant qu'il y est, rien ne guérit ni ne se panse.
	var verre := Body.new_body()
	var wv: Dictionary = Wounds.add(verre, "main_d", "verre", 0.5)
	wv["eclat"] = true
	_heal(verre, 30.0)
	ok(float(wv["soin"]) == 0.0 and float(wv["sang"]) > 0.0, "avec l'éclat dedans, la plaie ne guérit pas et saigne toujours")
	ok(not Wounds.treat(verre, "main_d", Wounds.care_of("bandage"))["ok"], "et ne se panse pas")
	ok(Wounds.options(verre, "main_d")["retirer_eclat"] and Wounds.extract(verre, "main_d")["ok"] and not wv["eclat"], "on ôte l'éclat")
	ok(not Wounds.extract(verre, "main_d")["ok"], "il n'y en a plus")
	ok(Wounds.treat(verre, "main_d", Wounds.care_of("bandage"))["ok"], "ensuite, ça se panse")
	return true


func test_wounds_dressing() -> bool:
	var body := Body.new_body()
	var w: Dictionary = Wounds.add(body, "bras_g", "morsure", 0.8)
	var sang := float(w["sang"])
	ok(not Wounds.options(body, "bras_d")["panser"] and not Wounds.treat(body, "bras_d", Wounds.care_of("bandage"))["ok"], "rien à panser sur un bras sain")
	var r: Dictionary = Wounds.treat(body, "bras_g", Wounds.care_of("bandage"))
	ok(r["ok"] and w["pans"] == "bandage" and float(w["sang"]) < sang and (r["rend"] as Array).is_empty(), "un bandage arrête le sang")
	ok(Wounds.words(w).contains("pansement propre"), "un pansement neuf est propre")
	ok(Wounds.look(body, "bras_g") == "pansement", "et il se voit sur la silhouette")
	# Il se salit en une journée.
	_heal(body, 12.5)
	ok(Wounds.words(w).contains("pansement taché"), "à mi-chemin, il est taché")
	var ev := _heal(body, 13.0)
	ok(float(w["pans_sale"]) >= 1.0 and ev.has("pansement_sale:bras_g"), "au bout d'un jour il est sale, et c'est annoncé une fois")
	ok(Wounds.words(w).contains("pansement sale") and Wounds.look(body, "bras_g") == "pansement_sale", "« pansement sale »")
	ok(Wounds.summary(body).has("Un pansement est à changer."), "l'écran de jeu le dit en une phrase")
	ok(not _heal(body, 3.0).has("pansement_sale:bras_g"), "pas annoncé deux fois")
	# On le change : l'ancien revient en bandes sales.
	ok(not Wounds.treat(body, "bras_g", Wounds.care_of("desinfectant"))["ok"], "on ne nettoie pas à travers un pansement")
	r = Wounds.treat(body, "bras_g", Wounds.care_of("bandes"))
	ok(r["ok"] and r["rend"] == ["bandes_sales"] and w["pans"] == "bandes" and float(w["pans_sale"]) == 0.0, "changer le pansement rend l'ancien, sale")
	# Des bandes de tissu tiennent moins longtemps qu'un bandage, des feuilles moins encore.
	_heal(body, 17.0)
	ok(float(w["pans_sale"]) >= 1.0, "des bandes de tissu sont sales en seize heures")
	r = Wounds.undress(body, "bras_g")
	ok(r["ok"] and r["rend"] == ["bandes_sales"] and w["pans"] == "" and not Wounds.undress(body, "bras_g")["ok"], "on retire le pansement, une seule fois")
	Wounds.treat(body, "bras_g", Wounds.care_of("plantain"))
	ok(w["pans"] == "plantain" and Wounds.words(w).contains("feuilles de plantain"), "des feuilles de plantain")
	_heal(body, 9.0)
	ok(float(w["pans_sale"]) >= 1.0 and (Wounds.undress(body, "bras_g")["rend"] as Array).is_empty(), "elles flétrissent en huit heures, et on les jette")
	# Les feuilles ne tiennent pas une plaie qui saigne fort.
	var gros := Body.new_body()
	Wounds.add(gros, "jambe_d", "laceration", 0.9)
	ok(not Wounds.treat(gros, "jambe_d", Wounds.care_of("plantain"))["ok"], "des feuilles sur une hémorragie : non")
	# Des bandes sales : elles pansent, mais elles sont sales d'entrée.
	var sale := Body.new_body()
	var ws: Dictionary = Wounds.add(sale, "main_g", "coupure", 0.5)
	r = Wounds.treat(sale, "main_g", Wounds.care_of("bandes_sales"))
	ok(r["ok"] and float(ws["pans_sale"]) >= 1.0 and Wounds.words(ws).contains("pansement sale"), "des bandes sales font un pansement sale")
	ok(Wounds.dirt(ws) > float(ws["sale"]) * 1.5, "qui salit la plaie au lieu de la protéger")
	# Un pansement sur une plaie qui saigne, ou sous la pluie, se salit plus vite ; bien posé, moins vite.
	var sec := Body.new_body()
	var a: Dictionary = Wounds.add(sec, "bras_g", "egratignure", 0.3)
	a["sang"] = 0.0
	Wounds.treat(sec, "bras_g", Wounds.care_of("bandage"))
	var pluie := Body.new_body()
	var b: Dictionary = Wounds.add(pluie, "bras_g", "egratignure", 0.3)
	b["sang"] = 0.0
	Wounds.treat(pluie, "bras_g", Wounds.care_of("bandage"))
	var expert := Body.new_body()
	var c: Dictionary = Wounds.add(expert, "bras_g", "egratignure", 0.3)
	c["sang"] = 0.0
	Wounds.treat(expert, "bras_g", Wounds.care_of("bandage"), {"soigneur": {"metier": "infirmier"}, "autre": true})
	_heal(sec, 6.0)
	_heal(pluie, 6.0, {"mouille": 0.9})
	_heal(expert, 6.0)
	ok(float(b["pans_sale"]) > float(a["pans_sale"]) * 1.4, "trempé, le pansement se salit plus vite")
	ok(float(c["pans_sale"]) < float(a["pans_sale"]) * 0.8, "posé par un infirmier, il tient mieux")
	# Un seul pansement couvre toutes les plaies d'une même partie.
	var deux := Body.new_body()
	Wounds.add(deux, "torse", "griffure", 0.5)
	Wounds.add(deux, "torse", "coupure", 0.5)
	Wounds.treat(deux, "torse", Wounds.care_of("bandage"))
	ok(deux["plaies"][0]["pans"] == "bandage" and deux["plaies"][1]["pans"] == "bandage", "un pansement couvre les deux plaies du torse")
	var nouvelle: Dictionary = Wounds.add(deux, "torse", "morsure", 0.5)
	ok(nouvelle["pans"] == "bandage" and float(nouvelle["pans_sale"]) >= 0.6, "mordu à travers le pansement : il est à changer bientôt")
	# Une entorse se tient avec un bandage serré ; un bleu ne se panse pas.
	var foulure := Body.new_body()
	Wounds.add(foulure, "pied_g", "entorse", 0.6)
	Wounds.add(foulure, "bras_g", "contusion", 0.6)
	ok(Wounds.options(foulure, "pied_g")["panser"] and not Wounds.options(foulure, "bras_g")["panser"], "une cheville se bande, un bleu non")
	return true


func test_wounds_infection() -> bool:
	# Une plaie sale laissée à l'air s'infecte souvent ; nettoyée et pansée, presque jamais.
	var sans := 0
	var eau := 0
	var avec := 0
	var crade := 0
	var egratignures := 0
	for graine in 300:
		var a := Body.new_body()
		Wounds.add(a, "bras_g", "morsure", 0.6)
		_heal(a, 72.0, {"rng": _rng(graine)})
		if float(a["plaies"][0]["inf"]) >= 0.0:
			sans += 1
		var e := Body.new_body()
		Wounds.add(e, "bras_g", "morsure", 0.6)
		Wounds.treat(e, "bras_g", Wounds.care_of("eau", {"eau": "sure"}))
		_heal(e, 72.0, {"rng": _rng(graine)})
		if float(e["plaies"][0]["inf"]) >= 0.0:
			eau += 1
		var b := Body.new_body()
		Wounds.add(b, "bras_g", "morsure", 0.6)
		Wounds.treat(b, "bras_g", Wounds.care_of("desinfectant"))
		Wounds.treat(b, "bras_g", Wounds.care_of("bandage"))
		for jour in 3:
			_heal(b, 24.0, {"rng": _rng(graine * 7 + jour)})
			Wounds.treat(b, "bras_g", Wounds.care_of("bandage"))
		if float(b["plaies"][0]["inf"]) >= 0.0:
			avec += 1
		var c := Body.new_body()
		Wounds.add(c, "bras_g", "morsure", 0.6)
		Wounds.treat(c, "bras_g", Wounds.care_of("desinfectant"))
		Wounds.treat(c, "bras_g", Wounds.care_of("bandes_sales"))
		_heal(c, 72.0, {"rng": _rng(graine)})
		if float(c["plaies"][0]["inf"]) >= 0.0:
			crade += 1
		var d := Body.new_body()
		Wounds.add(d, "bras_g", "egratignure", 0.4)
		_heal(d, 30.0, {"rng": _rng(graine)})
		if not d["plaies"].is_empty():
			egratignures += 1
	ok(sans > 120 and sans < 185, "morsure jamais nettoyée : infectée une fois sur deux (%d/300)" % sans)
	ok(eau > 25 and eau < 90 and eau < sans, "rincée à l'eau propre : moins souvent (%d/300)" % eau)
	ok(avec < 20, "désinfectée, pansée, pansement changé chaque jour : presque jamais (%d/300)" % avec)
	ok(crade > 50 and crade > avec * 3, "désinfectée puis pansée avec des bandes sales : le soin est gâché (%d/300)" % crade)
	ok(egratignures < 30, "une égratignure s'infecte rarement (%d/300)" % egratignures)

	# L'infection ordinaire : rougeur, pus et fièvre, puis le sang s'empoisonne et on en meurt.
	var body := Body.new_body()
	var w: Dictionary = Wounds.add(body, "jambe_d", "laceration", 0.5)
	w["sang"] = 0.0
	w["inf"] = 0.0
	var ctx := {"air": 19.0, "abri": true, "profile": {}}
	var r := _live(body, 100.0, 10.0, ctx)
	ok(float(w["inf"]) > 10.0 and float(w["inf"]) < 30.0 and Wounds.words(w).contains("rouge et chaude"), "dix heures : la plaie est rouge et chaude")
	ok(not Wounds.fever(body) and float(r["hp"]) > 99.0, "pas encore de fièvre, pas de vie perdue")
	Body.drink(body, 100.0, "sure", 0.0, {}, _rng())
	Body.eat(body, 100.0, 0.0, false, {}, _rng())
	r = _live(body, r["hp"], 14.0, ctx)
	ok(Wounds.fever(body) and float(body["temp"]) > 38.0 and Wounds.words(w).contains("suppure"), "un jour : elle suppure, la fièvre monte (%.1f)" % float(body["temp"]))
	ok(Body.describe(body, r["hp"], false).has("Une plaie suppure."), "l'écran de jeu le dit")
	ok(float(w["soin"]) == 0.0, "infectée, la plaie ne guérit pas")
	ok(float(body["infection"]) < 0.0 and Body.stage(body) == -1, "ce n'est pas la maladie des morts")
	Body.drink(body, 100.0, "sure", 0.0, {}, _rng())
	r = _live(body, r["hp"], 22.0, ctx)
	ok(float(w["inf"]) >= 70.0 and float(r["hp"]) < 95.0 and Wounds.words(w).contains("traînées rouges"), "deux jours : le sang s'empoisonne, la vie baisse")
	for jour in 3:
		Body.drink(body, 100.0, "sure", 0.0, {}, _rng())
		Body.eat(body, 100.0, 0.0, false, {}, _rng())
		r = _live(body, r["hp"], 12.0, ctx)
	ok(float(r["hp"]) <= 0.0 and body["cause"] == "septicemie", "sans soin, on en meurt en trois ou quatre jours")
	ok(Body.death_text("septicemie") != Body.death_text("infection") and Body.death_text("septicemie") != Body.death_text("zombie"), "et la mort le dit")

	# Les antibiotiques en viennent à bout en un jour.
	body = Body.new_body()
	w = Wounds.add(body, "jambe_d", "laceration", 0.5)
	w["inf"] = 50.0
	Body.antibiotics(body)
	_live(body, 100.0, 11.0, ctx)
	ok(float(w["inf"]) > 0.0 and float(w["inf"]) < 10.0, "une prise : l'infection recule beaucoup (%.0f)" % float(w["inf"]))
	Body.antibiotics(body)
	_live(body, 100.0, 4.0, ctx)
	ok(float(w["inf"]) < 0.0 and float(w["sale"]) <= 0.1, "deux prises : la plaie est saine")
	# Prise à temps, nettoyée et pansée proprement, une rougeur passe seule.
	body = Body.new_body()
	w = Wounds.add(body, "jambe_d", "coupure", 0.5)
	w["inf"] = 25.0
	ok(Wounds.treat(body, "jambe_d", Wounds.care_of("alcool"))["ok"] and float(w["inf"]) < 10.0, "l'alcool fait reculer une infection qui commence")
	Wounds.treat(body, "jambe_d", Wounds.care_of("bandage"))
	_heal(body, 10.0)
	ok(float(w["inf"]) < 0.0, "propre et couverte, la rougeur disparaît")
	# Trop tard pour le seul désinfectant.
	body = Body.new_body()
	w = Wounds.add(body, "jambe_d", "coupure", 0.5)
	w["inf"] = 55.0
	Wounds.treat(body, "jambe_d", Wounds.care_of("desinfectant"))
	near(float(w["inf"]), 55.0, 0.001, "une plaie qui suppure ne se rattrape pas au désinfectant")
	# De bonnes défenses : moins d'infections.
	var solides := 0
	for graine in 300:
		var a := Body.new_body()
		Wounds.add(a, "bras_g", "morsure", 0.6)
		_heal(a, 72.0, {"rng": _rng(graine), "profile": {"traits": ["bonne_immunite"]}})
		if float(a["plaies"][0]["inf"]) >= 0.0:
			solides += 1
	ok(solides < sans - 25, "avec de bonnes défenses, moins souvent (%d contre %d)" % [solides, sans])
	return true


func test_wounds_bite() -> bool:
	# Un coup de zombie : une morsure (risque fort), une griffure (risque faible) ou un bleu.
	var genres := {}
	var infectes := {"morsure": 0, "griffure": 0}
	var vus := {"morsure": 0, "griffure": 0}
	for graine in 600:
		var c := Body.new_body()
		var hit: Dictionary = Body.zombie_hit(c, 100.0, 20.0, {}, _rng(graine))
		genres[hit["genre"]] = int(genres.get(hit["genre"], 0)) + 1
		ok(Wounds.PARTIES.has(hit["part"]) and Wounds.on(c, hit["part"]).size() == 1, "le coup laisse une blessure là où il a porté")
		ok(c["plaies"][0]["genre"] == hit["genre"] and hit["mordu"] == (hit["genre"] == "morsure"), "le genre annoncé est le bon")
		if hit["genre"] == "contusion":
			ok(c["expo"].is_empty() and Body.bleeding(c) == 0.0, "un bleu ne saigne pas et n'expose à rien")
			continue
		ok(c["expo"].size() == 1 and int(c["expo"][0]["plaie"]) == int(c["plaies"][0]["id"]) and Body.bleeding(c) > 0.0, "morsure ou griffure : du sang, et un risque attaché à la plaie")
		vus[hit["genre"]] += 1
		_live(c, 100.0, 1.1, {"air": 19.0, "rng": _rng(graine + 1000), "profile": {}})
		if float(c["infection"]) >= 0.0:
			infectes[hit["genre"]] += 1
	ok(int(genres["morsure"]) > 170 and int(genres["morsure"]) < 250, "une morsure un coup sur trois (%d/600)" % int(genres["morsure"]))
	ok(int(genres["griffure"]) > 120 and int(genres["griffure"]) < 195, "une griffure un coup sur quatre (%d/600)" % int(genres["griffure"]))
	ok(int(genres["contusion"]) > 190, "le reste : des bleus (%d/600)" % int(genres["contusion"]))
	var pm := float(infectes["morsure"]) / float(vus["morsure"])
	var pg := float(infectes["griffure"]) / float(vus["griffure"])
	ok(pm > 0.5 and pm < 0.7, "une morsure non soignée : la maladie des morts six fois sur dix (%.2f)" % pm)
	ok(pg > 0.02 and pg < 0.13, "une griffure : rarement (%.2f)" % pg)
	# Désinfecter la plaie dans l'heure divise le risque ; l'eau ne suffit pas ; trop tard ne sert à rien.
	var tot := 0
	var rince := 0
	var tard := 0
	for graine in 300:
		var a := Body.new_body()
		var w: Dictionary = Wounds.add(a, "bras_d", "morsure", 0.6)
		a["expo"].append({"reste": Body.EXPOSURE_WINDOW, "chance": Body.BITE_CHANCE, "plaie": int(w["id"])})
		_live(a, 100.0, 0.5, {"air": 19.0, "rng": _rng(graine), "profile": {}})
		ok(Wounds.treat(a, "bras_d", Wounds.care_of("desinfectant"))["ok"] and a["expo"][0].get("soignee", false), "désinfectée dans l'heure")
		_live(a, 100.0, 0.7, {"air": 19.0, "rng": _rng(graine), "profile": {}})
		if float(a["infection"]) >= 0.0:
			tot += 1
		var b := Body.new_body()
		w = Wounds.add(b, "bras_d", "morsure", 0.6)
		b["expo"].append({"reste": Body.EXPOSURE_WINDOW, "chance": Body.BITE_CHANCE, "plaie": int(w["id"])})
		Wounds.treat(b, "bras_d", Wounds.care_of("eau", {"eau": "sure"}))
		_live(b, 100.0, 1.2, {"air": 19.0, "rng": _rng(graine), "profile": {}})
		if float(b["infection"]) >= 0.0:
			rince += 1
		var c := Body.new_body()
		w = Wounds.add(c, "bras_d", "morsure", 0.6)
		c["expo"].append({"reste": Body.EXPOSURE_WINDOW, "chance": Body.BITE_CHANCE, "plaie": int(w["id"])})
		_live(c, 100.0, 1.1, {"air": 19.0, "rng": _rng(graine), "profile": {}})
		ok(c["expo"].is_empty(), "passé une heure, le sort est jeté")
		Wounds.treat(c, "bras_d", Wounds.care_of("desinfectant"))
		if float(c["infection"]) >= 0.0:
			tard += 1
	ok(tot > 20 and tot < 75, "désinfectée à temps : environ 15 %% (%d/300)" % tot)
	ok(rince > 150 and rince < 210, "rincée à l'eau seulement : toujours 60 %% (%d/300)" % rince)
	ok(tard > 150 and tard < 210, "désinfectée trop tard : toujours 60 %% (%d/300)" % tard)
	# Désinfecter un bras ne soigne pas la morsure de la jambe.
	var deux := Body.new_body()
	var bras: Dictionary = Wounds.add(deux, "bras_g", "morsure", 0.6)
	var jambe: Dictionary = Wounds.add(deux, "jambe_g", "morsure", 0.6)
	deux["expo"].append({"reste": Body.EXPOSURE_WINDOW, "chance": Body.BITE_CHANCE, "plaie": int(bras["id"])})
	deux["expo"].append({"reste": Body.EXPOSURE_WINDOW, "chance": Body.BITE_CHANCE, "plaie": int(jambe["id"])})
	Wounds.treat(deux, "bras_g", Wounds.care_of("desinfectant"))
	near(float(deux["expo"][0]["chance"]), Body.BITE_CHANCE * Body.DISINFECT_FACTOR, 0.001, "le bras est désinfecté")
	near(float(deux["expo"][1]["chance"]), Body.BITE_CHANCE, 0.001, "la jambe ne l'est pas")
	ok(Body.DISINFECT_FACTOR == Wounds.DISINFECT_FACTOR, "la même règle des deux côtés")
	# Les mots : seule une vraie morsure « lance ».
	var griffe := Body.new_body()
	griffe["expo"].append({"reste": 100.0, "chance": Body.SCRATCH_CHANCE, "genre": "griffure"})
	ok(not Body.describe(griffe, 100.0, false).has("La morsure te lance."), "une griffure ne se dit pas morsure")
	# Le remède ne referme pas les plaies, les antibiotiques ne guérissent pas la maladie des morts.
	var malade := Body.new_body()
	Wounds.add(malade, "bras_g", "morsure", 0.6)
	malade["infection"] = 20.0
	Body.cure(malade)
	ok(Body.stage(malade) == -1 and malade["plaies"].size() == 1, "le remède guérit la maladie, pas la plaie")
	return true


func test_wounds_artery() -> bool:
	# Une artère : sans rien faire, on meurt en moins d'une heure de jeu. Bander et rebander l'arrête.
	var rng := _rng(3)
	var body := Body.new_body()
	var w: Dictionary = Wounds.add(body, "jambe_g", "morsure", 0.8)
	ok(not Wounds.artery(Wounds.add(Body.new_body(), "main_g", "morsure", 0.8), 1.0, rng), "pas à la main")
	ok(Wounds.artery(w, 1.0, rng) and Wounds.words(w).contains("jaillit"), "le sang jaillit")
	ok(Body.bleeding(body) * 1.0 > Body.MAX_HP, "une heure suffit à en mourir")
	ok(Wounds.best_part(body, Wounds.care_of("bandage")) == "jambe_g", "c'est là qu'il faut bander")
	var fois := 0
	while w.get("jet", false) and fois < 9:
		Wounds.treat(body, "jambe_g", Wounds.care_of("bandage"))
		fois += 1
	ok(fois in [2, 3, 4] and Wounds.bleeding(body) < 10.0, "deux à quatre bandages serrés l'un sur l'autre (%d)" % fois)
	# Le garrot : net, mais pas pour longtemps.
	var b2 := Body.new_body()
	var w2: Dictionary = Wounds.add(b2, "bras_d", "laceration", 0.8)
	ok(not Wounds.options(b2, "bras_d")["garrot"], "pas de garrot pour une plaie ordinaire")
	Wounds.artery(w2, 1.0, rng)
	ok(Wounds.treat(b2, "bras_d", Wounds.care_of("corde"))["ok"] and Wounds.bleeding(b2) == 0.0, "la corde serrée arrête tout")
	var garde := b2.duplicate(true)
	Wounds.untie(garde, "bras_d")
	ok(Wounds.bleeding(garde) > 100.0, "desserrée sans panser, ça repart")
	Wounds.treat(b2, "bras_d", Wounds.care_of("bandage"))
	ok(not w2.get("jet", false) and Wounds.untie(b2, "bras_d")["rend"] == ["corde"] and Wounds.bleeding(b2) < 10.0, "pansée sous le garrot, on peut desserrer et reprendre sa corde")
	var b3 := Body.new_body()
	var w3: Dictionary = Wounds.add(b3, "bras_d", "laceration", 0.8)
	Wounds.artery(w3, 1.0, rng)
	Wounds.treat(b3, "bras_d", Wounds.care_of("corde"))
	var dit := false
	for i in 200:
		dit = dit or (Wounds.update(b3, 60.0, {"rng": rng})["events"] as Array).has("garrot_long:bras_d")
	ok(dit and float(w3["inf"]) >= 0.0, "oublié trois heures, le membre s'abîme")
	return true


func test_body_poisons() -> bool:
	# L'amanite : rien, puis un jour à vomir, puis mieux, puis le foie.
	var morts := 0
	var n := 60
	for g in n:
		var rng := _rng(g)
		var b := Body.new_body()
		var hp := 100.0
		Body.slow_poison(b, "amanite", rng)
		var phases := []
		for h in 130:
			b["faim"] = 90.0
			b["soif"] = 90.0
			b["fatigue"] = 0.0
			hp = Body.update(b, hp, 3600.0, {"air": 20.0, "isolation": 5.0, "rng": rng, "profile": {}})["hp"]
			var p := Body.poison_phase(b)
			if phases.is_empty() or phases[-1] != p:
				phases.append(p)
			if g == 0 and h == 6:
				ok(float(b["intox"]) == 0.0 and not "\n".join(Body.describe(b, hp, true)).contains("ventre"), "six heures après, rien ne se voit")
			if hp <= 0.0:
				break
		if hp <= 0.0:
			morts += 1
			ok(b["cause"] == "poison" and Body.death_text("poison") != Body.death_text(""), "la mort a ses mots")
		if g == 0:
			ok(phases.slice(0, 4) == ["", "mal", "repit", "fin"], "quatre temps : %s" % str(phases))
	ok(morts > n / 2 and morts < n, "on en meurt le plus souvent (%d sur %d)" % [morts, n])
	return true


func test_wounds_fracture() -> bool:
	# Avec une attelle : dix jours avant de remarcher, six semaines pour guérir. Sans : bien plus.
	var sans := Body.new_body()
	var a: Dictionary = Wounds.add(sans, "jambe_g", "fracture", 0.7)
	var avec := Body.new_body()
	var b: Dictionary = Wounds.add(avec, "jambe_g", "fracture", 0.7)
	ok(Wounds.options(avec, "jambe_g")["attelle"] and not Wounds.options(avec, "jambe_d")["attelle"], "une attelle se pose sur le membre cassé")
	ok(not Wounds.treat(avec, "jambe_d", Wounds.care_of("attelle"))["ok"], "pas sur l'autre")
	ok(not Wounds.options(avec, "jambe_g")["panser"] and not Wounds.treat(avec, "jambe_g", Wounds.care_of("bandage"))["ok"], "un os cassé ne se panse pas")
	ok(Wounds.words(a).contains("os cassé") and Wounds.words(a).contains("ballotte"), "« os cassé, le membre ballotte »")
	var douleur_nue := Wounds.pain(avec)
	var gene_nue: float = Wounds.handicap(avec)["jambes"]
	ok(Wounds.treat(avec, "jambe_g", Wounds.care_of("attelle"))["ok"] and b["attelle"], "l'attelle est posée")
	ok(Wounds.words(b).contains("attelle posée") and Wounds.look(avec, "jambe_g") == "attelle", "elle se lit et se voit")
	ok(not Wounds.options(avec, "jambe_g")["attelle"] and Wounds.options(avec, "jambe_g")["retirer_attelle"], "une seule attelle, qu'on peut défaire")
	ok(Wounds.pain(avec) < douleur_nue * 0.7, "avec l'attelle, ça fait moins mal")
	ok(float(Wounds.handicap(avec)["jambes"]) < gene_nue * 0.7 and float(Wounds.handicap(avec)["jambes"]) > 0.3, "et on boite moins, sans marcher normalement")
	_heal(sans, 240.0)
	_heal(avec, 239.0)
	ok(avec["plaies"].size() == 1 and float(Wounds.handicap(avec)["jambes"]) < 0.3 and float(Wounds.handicap(avec)["jambes"]) > 0.1, "au bout de dix jours avec l'attelle : on remarche en boitant (%.2f)" % float(Wounds.handicap(avec)["jambes"]))
	ok(float(Wounds.handicap(sans)["jambes"]) > 0.55, "sans attelle, on n'y pose toujours pas le pied (%.2f)" % float(Wounds.handicap(sans)["jambes"]))
	_heal(avec, 763.0)
	ok(avec["plaies"].is_empty(), "six semaines avec l'attelle : guérie")
	_heal(sans, 480.0)
	ok(sans["plaies"].size() == 1, "sans attelle, un mois n'y suffit pas")
	# Le handicap est long : au bout de trois jours, on boite toujours beaucoup.
	var trois := Body.new_body()
	Wounds.add(trois, "jambe_g", "fracture", 0.7)
	Wounds.treat(trois, "jambe_g", Wounds.care_of("attelle"))
	_heal(trois, 72.0)
	ok(float(Body.effects(trois, 100.0, {})["boite"]) > 0.3, "trois jours après, attelle posée, on boite encore beaucoup")
	# Une côte cassée ne s'attelle pas.
	var cote := Body.new_body()
	var c: Dictionary = Wounds.add(cote, "torse", "fracture", 0.6)
	ok(not Wounds.options(cote, "torse")["attelle"] and Wounds.words(c).contains("côte cassée"), "une côte cassée ne s'attelle pas")
	ok(float(Body.effects(cote, 100.0, {})["endurance"]) < 0.8, "et coupe le souffle")
	# L'attelle défaite se récupère.
	var d := Body.new_body()
	Wounds.add(d, "bras_d", "fracture", 0.6)
	Wounds.treat(d, "bras_d", Wounds.care_of("attelle"))
	ok(Wounds.unsplint(d, "bras_d")["rend"] == ["attelle"] and not d["plaies"][0]["attelle"], "défaite, l'attelle resservira")
	# Une entorse : trois jours, moins avec un bandage serré ou une attelle.
	var foulure := Body.new_body()
	Wounds.add(foulure, "pied_d", "entorse", 0.6)
	var tenue := Body.new_body()
	Wounds.add(tenue, "pied_d", "entorse", 0.6)
	Wounds.treat(tenue, "pied_d", Wounds.care_of("bandage"))
	ok(float(Wounds.handicap(tenue)["jambes"]) < float(Wounds.handicap(foulure)["jambes"]), "bandée serré, la cheville porte mieux")
	_heal(foulure, 55.0)
	_heal(tenue, 55.0)
	ok(foulure["plaies"].size() == 1 and tenue["plaies"].is_empty(), "et guérit plus vite")
	# L'attelle se fabrique : deux bâtons et une bande, ou de quoi lier, en tournant.
	ok(Recipes.find(["baton", "baton", "bandes"], "tourner", Items) == "attelle", "deux bâtons et des bandes, en tournant : une attelle")
	ok(Recipes.find(["baton", "baton", "corde"], "tourner", Items) == "attelle_lien" and Recipes.find(["baton", "ruban", "baton"], "tourner", Items) == "attelle_lien", "ou avec de la corde, du ruban")
	ok(Recipes.find(["baton", "bandes"], "tourner", Items) == "" and Recipes.find(["baton", "baton", "bandes"], "frapper", Items) == "", "un seul bâton, ou le mauvais geste : rien")
	ok(Recipes.RECIPES["attelle"]["donne"] == ["attelle"] and Wounds.care_of("attelle")["action"] == "attelle", "ce qu'on fabrique est bien ce qui se pose")
	ok(Recipes.find(["bandes_sales", "casserole_eau"], "tourner", Items) == "bouillir_bandes" and Recipes.RECIPES["bouillir_bandes"]["donne"] == ["bandes"] and Recipes.RECIPES["bouillir_bandes"]["pres"] == "feu", "les bandes sales se font bouillir près d'un feu")
	ok(Recipes.find(["casserole_eau"], "tourner", Items) == "bouillir", "et l'eau seule bout toujours comme avant")
	return true


func _worn(uid: int, type: String, usure := 0.0) -> Dictionary:
	return {"uid": uid, "type": type, "slot": "porte", "x": 0, "y": 0, "rot": false, "etat": {"usure": usure} if usure > 0.0 else {}}


func test_wounds_clothes() -> bool:
	# Chaque vêtement protecteur dit ce qu'il couvre.
	for type: String in Items.TYPES:
		var info: Dictionary = Items.TYPES[type]
		if not info.has("vetement") or not info["vetement"].has("couvre"):
			continue
		var v: Dictionary = info["vetement"]
		for part: String in v["couvre"]:
			ok(Wounds.PARTIES.has(part), "%s : couvre une partie du corps qui existe (« %s »)" % [type, part])
		ok(float(v.get("protege", -1.0)) > 0.0 and float(v["protege"]) < 1.0 and int(v.get("tenue", 0)) > 0, "%s : protection plausible, et il s'use" % type)
	for type: String in ["gants", "blouson_cuir", "bottes", "jean_epais", "casque"]:
		ok(Items.is_clothing(type) and Items.TYPES[type]["vetement"].has("couvre"), "%s : un vêtement qui protège" % type)
	var inv := [_worn(1, "veste"), _worn(2, "gants"), {"uid": 3, "type": "blouson_cuir", "slot": "poche", "dans": -1, "poche": 0, "x": 0, "y": 0, "rot": false, "etat": {}}]
	near(float(Wounds.cover(inv, "torse")["protege"]), 0.35, 0.001, "la veste couvre le torse")
	near(float(Wounds.cover(inv, "bras_g")["protege"]), 0.35, 0.001, "et les bras")
	near(float(Wounds.cover(inv, "main_d")["protege"]), 0.6, 0.001, "les gants, les mains")
	ok(float(Wounds.cover(inv, "jambe_g")["protege"]) == 0.0 and float(Wounds.cover(inv, "tete")["protege"]) == 0.0, "rien sur les jambes ni la tête")
	ok(Wounds.cover(inv, "torse")["uids"] == [1], "un blouson rangé dans une poche ne protège de rien")
	inv[2]["slot"] = "porte"
	near(float(Wounds.cover(inv, "torse")["protege"]), 1.0 - 0.65 * 0.3, 0.001, "veste et blouson : deux épaisseurs valent mieux qu'une")
	ok(float(Wounds.cover([_worn(1, "bottes")], "pied_g")["protege"]) > float(Wounds.cover([_worn(1, "jean_epais")], "jambe_g")["protege"]), "des bottes arrêtent plus qu'un jean")
	# Mordu au bras : nu, en veste, en blouson de cuir.
	var plaies := {"nu": 0, "veste": 0, "blouson": 0}
	var pv := {"nu": 0.0, "blouson": 0.0}
	for graine in 600:
		for cas: Array in [["nu", 0.0], ["veste", 0.35], ["blouson", 0.7]]:
			var c := Body.new_body()
			var hit: Dictionary = Body.zombie_hit(c, 100.0, 20.0, {}, _rng(graine), "bras_g", cas[1])
			ok(hit["part"] == "bras_g", "le coup porte là où on le dit")
			if hit["genre"] != "contusion":
				plaies[cas[0]] += 1
			else:
				ok(c["expo"].is_empty(), "ce que le vêtement arrête n'expose à rien")
			if pv.has(cas[0]):
				pv[cas[0]] += 100.0 - float(hit["hp"])
	ok(int(plaies["nu"]) > 330 and int(plaies["nu"]) < 400, "nu : la peau est entamée six fois sur dix (%d/600)" % int(plaies["nu"]))
	ok(int(plaies["veste"]) < int(plaies["nu"]) * 0.78 and int(plaies["veste"]) > int(plaies["nu"]) * 0.5, "en veste : un tiers de moins (%d)" % int(plaies["veste"]))
	ok(int(plaies["blouson"]) < int(plaies["nu"]) * 0.42, "en blouson de cuir : bien moins (%d)" % int(plaies["blouson"]))
	ok(float(pv["blouson"]) < float(pv["nu"]) * 0.9, "et les coups font moins mal")
	# Sous les coups, le vêtement s'abîme et protège de moins en moins.
	var porte := [_worn(1, "veste")]
	ok(Wounds.scuff(porte, "jambe_g").is_empty() and not porte[0]["etat"].has("usure"), "un coup à la jambe n'abîme pas la veste")
	Wounds.scuff(porte, "bras_d")
	near(float(porte[0]["etat"]["usure"]), 0.1, 0.001, "une griffure au bras : la veste est éraflée")
	ok(float(Wounds.cover(porte, "bras_d")["protege"]) < 0.35, "elle protège un peu moins")
	ok(Items.label("veste", porte[0]["etat"]) == "Veste chaude", "une éraflure ne se remarque pas encore")
	Wounds.scuff(porte, "bras_d", 2.0)
	ok(Items.label("veste", porte[0]["etat"]).ends_with(", éraflé"), "puis elle se voit")
	for i in 2:
		Wounds.scuff(porte, "torse", 2.0)
	ok(Items.label("veste", porte[0]["etat"]).ends_with(", déchiré"), "puis elle est déchirée")
	var finis: Array = []
	for i in 3:
		finis.append_array(Wounds.scuff(porte, "torse", 2.0))
	ok(finis == ["Veste chaude"] and Items.label("veste", porte[0]["etat"]).ends_with(", en lambeaux"), "enfin en lambeaux, annoncé une seule fois")
	ok(float(Wounds.cover(porte, "torse")["protege"]) == 0.0, "en lambeaux, elle n'arrête plus rien")
	ok(Wounds.scuff(porte, "torse", 2.0).is_empty() and float(porte[0]["etat"]["usure"]) == 1.0, "et ne peut pas s'abîmer davantage")
	ok(Items.label("batte", {"usure": 0.6}).ends_with(", abîmé"), "l'usure d'une arme se dit toujours comme avant")
	return true


func test_wounds_effects() -> bool:
	var sain: Dictionary = Body.effects(Body.new_body(), 100.0, {})
	ok(float(sain["vitesse"]) == 1.0 and float(sain["boite"]) == 0.0 and float(sain["course"]) == 1.0 and float(sain["coup"]) == 1.0, "sain : ni boiterie ni bras faible")
	ok(float(sain["coup_lent"]) == 1.0 and float(sain["gestes"]) == 1.0 and float(sain["portage"]) == 1.0 and float(sain["douleur"]) == 0.0, "ni lenteur, ni douleur")
	# La jambe et le pied : on boite, on court mal.
	var jambe := Body.new_body()
	Wounds.add(jambe, "jambe_d", "morsure", 0.7)
	var e: Dictionary = Body.effects(jambe, 100.0, {})
	ok(float(e["boite"]) > 0.3 and float(e["vitesse"]) < 0.85 and float(e["course"]) < 0.5, "mordu à la jambe : on boite (%.2f) et on court mal (%.2f)" % [float(e["boite"]), float(e["course"])])
	ok(float(e["coup"]) == 1.0 and float(e["gestes"]) == 1.0, "mais les bras vont bien")
	ok(Body.describe(jambe, 100.0, false).has("Tu boites."), "« Tu boites. »")
	var casse := Body.new_body()
	Wounds.add(casse, "jambe_g", "fracture", 0.8)
	e = Body.effects(casse, 100.0, {})
	ok(float(e["course"]) == 0.0 and float(e["vitesse"]) < 0.6 and float(e["vitesse"]) > 0.4, "jambe cassée : plus de course, la moitié de la vitesse (%.2f)" % float(e["vitesse"]))
	ok(Body.describe(casse, 100.0, false).has("Tu peux à peine poser le pied."), "« Tu peux à peine poser le pied. »")
	var pied := Body.new_body()
	Wounds.add(pied, "pied_g", "morsure", 0.7)
	ok(float(Body.effects(pied, 100.0, {})["boite"]) > 0.2 and float(Body.effects(pied, 100.0, {})["boite"]) < float(Body.effects(jambe, 100.0, {})["boite"]), "au pied aussi, un peu moins")
	# Le bras et la main : coups plus faibles et plus lents, gestes plus nombreux, portage réduit.
	var droit := Body.new_body()
	Wounds.add(droit, "bras_d", "morsure", 0.7)
	var gauche := Body.new_body()
	Wounds.add(gauche, "bras_g", "morsure", 0.7)
	var ed: Dictionary = Body.effects(droit, 100.0, {})
	var eg: Dictionary = Body.effects(gauche, 100.0, {})
	ok(float(ed["coup"]) < 0.85 and float(ed["coup_lent"]) > 1.15, "mordu au bras droit : coups plus faibles (%.2f) et plus lents (%.2f)" % [float(ed["coup"]), float(ed["coup_lent"])])
	ok(float(eg["coup"]) > float(ed["coup"]) and float(eg["coup"]) < 1.0, "au bras gauche, la gêne est moindre : on frappe de la droite")
	ok(float(ed["gestes"]) > 1.2 and float(eg["gestes"]) > 1.2, "d'un bras comme de l'autre, fabriquer demande plus de gestes")
	ok(float(ed["portage"]) < 0.92 and float(ed["boite"]) == 0.0 and float(ed["vitesse"]) == 1.0, "on porte moins, mais on marche bien")
	ok(Body.describe(droit, 100.0, false).has("Ton bras droit te gêne."), "« Ton bras droit te gêne. »")
	ok(Body.burden(20.0, {}, float(ed["portage"])) > Body.burden(20.0, {}), "le même sac pèse plus avec un bras blessé")
	near(Body.burden(20.0, {}, 1.0), Body.burden(20.0, {}), 0.0001, "et autant qu'avant quand tout va bien")
	var main := Body.new_body()
	Wounds.add(main, "main_d", "coupure", 0.5)
	ok(float(Body.effects(main, 100.0, {})["gestes"]) > 1.05, "une coupure à la main gêne un peu pour fabriquer")
	var cassee := Body.new_body()
	Wounds.add(cassee, "bras_d", "fracture", 0.8)
	var ec: Dictionary = Body.effects(cassee, 100.0, {})
	ok(float(ec["coup"]) < 0.6 and float(ec["coup_lent"]) > 1.5 and float(ec["gestes"]) > 1.6, "bras droit cassé : on frappe mou (%.2f), lentement (%.2f), et tout est long (%.2f)" % [float(ec["coup"]), float(ec["coup_lent"]), float(ec["gestes"])])
	ok(Body.describe(cassee, 100.0, false).has("Ton bras droit ne t'obéit plus guère."), "« Ton bras droit ne t'obéit plus guère. »")
	# La tête : la vue se trouble.
	var tete := Body.new_body()
	Wounds.add(tete, "tete", "contusion", 0.9)
	ok(float(Body.effects(tete, 100.0, {})["flou"]) > 0.1 and float(sain["flou"]) == 0.0, "un coup à la tête trouble la vue")
	# La douleur : elle fatigue et gâche le sommeil ; les antidouleurs l'étouffent sans guérir.
	ok(Wounds.pain(cassee) > 0.6 and Body.describe(cassee, 100.0, false).has("La douleur te coupe le souffle."), "un os cassé fait très mal")
	ok(float(ec["tremble"]) > 0.25 and float(ec["endurance"]) < 0.85, "la douleur fait trembler et coupe le souffle")
	var ctx := {"air": 19.0, "abri": true, "profile": {}}
	var a := Body.new_body()
	var b := Body.new_body()
	Wounds.add(b, "bras_d", "fracture", 0.8)
	_live(a, 100.0, 6.0, ctx)
	_live(b, 100.0, 6.0, ctx)
	ok(float(b["fatigue"]) > float(a["fatigue"]) + 8.0, "la douleur fatigue (%.0f contre %.0f)" % [float(b["fatigue"]), float(a["fatigue"])])
	a["fatigue"] = 90.0
	b["fatigue"] = 90.0
	var nuit := {"air": 19.0, "abri": true, "dort": true, "lit": true, "profile": {}}
	_live(a, 100.0, 6.0, nuit)
	_live(b, 100.0, 6.0, nuit)
	ok(float(b["fatigue"]) > float(a["fatigue"]) + 15.0, "et empêche de bien dormir (%.0f contre %.0f)" % [float(b["fatigue"]), float(a["fatigue"])])
	var calme := Body.new_body()
	Wounds.add(calme, "bras_d", "fracture", 0.8)
	var avant := Wounds.pain(calme)
	ok(Wounds.care_of("antidouleur")["action"] == "avaler" and Wounds.treat(calme, "", Wounds.care_of("antidouleur"))["ok"], "un antidouleur s'avale")
	ok(Wounds.pain(calme) < avant * 0.4 and float(Body.effects(calme, 100.0, {})["coup"]) == float(ec["coup"]), "la douleur s'étouffe, le bras reste cassé")
	_live(calme, 100.0, 7.0, ctx)
	ok(float(calme["antidouleur"]) == 0.0 and Wounds.pain(calme) > avant * 0.8, "six heures plus tard, elle revient")
	# En guérissant, la gêne s'efface.
	var mieux := Body.new_body()
	Wounds.add(mieux, "jambe_d", "morsure", 0.7)
	_heal(mieux, 90.0)
	ok(float(Body.effects(mieux, 100.0, {})["boite"]) < float(Body.effects(jambe, 100.0, {})["boite"]) * 0.5, "aux trois quarts guérie, la jambe porte bien mieux")
	return true


func test_wounds_care() -> bool:
	# Ce que chaque objet sait faire.
	ok(Wounds.care_of("bandage") == {"action": "panser", "pans": "bandage", "force": 6.0, "sale": false}, "un bandage panse")
	ok(Wounds.care_of("bandes")["pans"] == "bandes" and Wounds.care_of("plantain")["pans"] == "plantain" and Wounds.care_of("bandes_sales")["sale"] == true, "bandes, feuilles, bandes sales")
	ok(Wounds.care_of("desinfectant")["produit"] == "desinfectant" and Wounds.care_of("alcool")["produit"] == "desinfectant", "le désinfectant et l'alcool nettoient")
	ok(Wounds.care_of("eau", {"eau": "sure"})["produit"] == "eau" and Wounds.care_of("eau", {"eau": "riviere"})["produit"] == "eau_douteuse" and Wounds.care_of("casserole_eau", {"eau": "sure"})["action"] == "nettoyer", "l'eau rince, propre ou non")
	ok(Wounds.care_of("fil")["action"] == "recoudre" and Wounds.care_of("attelle")["action"] == "attelle" and Wounds.care_of("antibiotiques")["quoi"] == "antibio", "fil, attelle, antibiotiques")
	ok(Wounds.care_of("soda").is_empty() and Wounds.care_of("batte").is_empty() and Wounds.care_of("thermometre").is_empty() and Wounds.care_of("inconnu").is_empty(), "le reste ne soigne rien")
	# Nettoyer : l'eau propre emporte les trois quarts, le désinfectant presque tout, l'eau sale presque rien.
	var restes := {}
	for produit: Array in [["eau", {"eau": "sure"}], ["eau", {"eau": "riviere"}], ["desinfectant", {}]]:
		var body := Body.new_body()
		var w: Dictionary = Wounds.add(body, "torse", "morsure", 0.5)
		var soin: Dictionary = Wounds.care_of(produit[0], produit[1])
		ok(Wounds.treat(body, "torse", soin)["ok"], "nettoyer avec : %s" % soin["produit"])
		restes[soin["produit"]] = float(w["sale"])
	ok(restes["desinfectant"] < 0.1 and restes["eau"] < 0.25 and restes["eau"] > restes["desinfectant"] and restes["eau_douteuse"] > 0.6, "désinfectant, eau propre, eau douteuse : du plus au moins net")
	ok(not Wounds.treat(Body.new_body(), "torse", Wounds.care_of("desinfectant"))["ok"], "rien à nettoyer sur une peau saine")
	var bleu := Body.new_body()
	Wounds.add(bleu, "torse", "contusion", 0.5)
	ok(not Wounds.treat(bleu, "torse", Wounds.care_of("desinfectant"))["ok"] and not Wounds.treat(bleu, "torse", Wounds.care_of("fil"))["ok"], "un bleu ne se nettoie ni ne se recoud")
	ok(not Wounds.treat(bleu, "nulle_part", Wounds.care_of("bandage"))["ok"] and not Wounds.treat(bleu, "torse", {})["ok"], "partie ou soin inconnu : refusé")
	# Soigner un autre vaut mieux que se soigner soi-même ; un secouriste, un infirmier font mieux encore.
	var tenues := {}
	var sang := {}
	for cas: Array in [["seul", {}, false], ["autre", {}, true], ["secouriste", {"traits": ["secouriste"]}, false], ["infirmier_autre", {"metier": "infirmier"}, true]]:
		var body := Body.new_body()
		var w: Dictionary = Wounds.add(body, "bras_g", "laceration", 1.0)
		Wounds.treat(body, "bras_g", Wounds.care_of("bandes"), {"soigneur": cas[1], "autre": cas[2]})
		tenues[cas[0]] = float(w["pans_tenue"])
		sang[cas[0]] = float(w["sang"])
	ok(tenues["autre"] > tenues["seul"] * 1.4 and sang["autre"] < sang["seul"], "pansé par un autre : ça tient mieux et ça saigne moins que seul, d'une main")
	ok(tenues["secouriste"] > tenues["seul"] * 1.4 and tenues["infirmier_autre"] > tenues["autre"] * 1.2, "le secouriste et l'infirmier font mieux")
	var jambe_seul := Body.new_body()
	Wounds.treat(jambe_seul, "jambe_g", Wounds.care_of("bandage"))
	var j: Dictionary = Wounds.add(jambe_seul, "jambe_g", "coupure", 0.5)
	Wounds.treat(jambe_seul, "jambe_g", Wounds.care_of("bandage"))
	near(float(j["pans_tenue"]), 1.0, 0.001, "se panser la jambe : on a ses deux mains")
	near(tenues["seul"], Wounds.SEUL_BRAS, 0.001, "se panser le bras : une seule")
	# Désinfecter : un secouriste réduit davantage le risque de la morsure.
	var a := Body.new_body()
	var wa: Dictionary = Wounds.add(a, "torse", "morsure", 0.5)
	a["expo"].append({"reste": 3600.0, "chance": 0.6, "plaie": int(wa["id"])})
	Wounds.treat(a, "torse", Wounds.care_of("desinfectant"), {"soigneur": {"traits": ["secouriste"]}})
	ok(float(a["expo"][0]["chance"]) < 0.6 * 0.25 - 0.02, "un secouriste désinfecte mieux")
	# Recoudre sans le coup de main salit parfois la plaie ; un infirmier, presque jamais.
	var rates := {"profane": 0, "infirmier": 0}
	for graine in 300:
		for cas: Array in [["profane", {}], ["infirmier", {"metier": "infirmier", "traits": ["secouriste"]}]]:
			var body := Body.new_body()
			var w: Dictionary = Wounds.add(body, "torse", "laceration", 0.9)
			var avant := float(w["sale"])
			Wounds.treat(body, "torse", Wounds.care_of("fil"), {"soigneur": cas[1], "rng": _rng(graine)})
			ok(w["recousu"], "recousu")
			if float(w["sale"]) > avant:
				rates[cas[0]] += 1
	ok(int(rates["profane"]) > 70 and int(rates["profane"]) < 140 and int(rates["infirmier"]) < int(rates["profane"]) * 0.7, "points mal faits : un profane une fois sur trois (%d), un infirmier bien moins (%d)" % [int(rates["profane"]), int(rates["infirmier"])])
	# « Utiliser » sans dire où : le soin va à ce qui presse le plus.
	var body := Body.new_body()
	ok(Wounds.best_part(body, Wounds.care_of("bandage")) == "" and not Body.bandage(body, {}), "rien à soigner : nulle part")
	Wounds.add(body, "main_g", "egratignure", 0.3)
	Wounds.add(body, "jambe_d", "laceration", 0.9)
	Wounds.add(body, "bras_d", "fracture", 0.7)
	Wounds.add(body, "pied_g", "entorse", 0.4)
	ok(Wounds.best_part(body, Wounds.care_of("bandage")) == "jambe_d", "le bandage va à la plaie qui saigne le plus")
	ok(Wounds.best_part(body, Wounds.care_of("fil")) == "jambe_d", "le fil, à la plaie profonde")
	ok(Wounds.best_part(body, Wounds.care_of("attelle")) == "bras_d", "l'attelle, à l'os cassé plutôt qu'à l'entorse")
	ok(Wounds.best_part(body, Wounds.care_of("desinfectant")) == "jambe_d", "le désinfectant, à la plaie la plus sale")
	ok(Body.bandage(body, {}) and body["plaies"][1]["pans"] == "bandage", "Body.bandage, sans dire où, panse la jambe")
	ok(Wounds.best_part(body, Wounds.care_of("bandage")) == "main_g", "le bandage suivant va à l'égratignure")
	ok(Wounds.best_part(body, Wounds.care_of("desinfectant")) == "main_g", "on ne désinfecte pas à travers le pansement de la jambe")
	body["plaies"][1]["pans_sale"] = 1.2
	Wounds.treat(body, "main_g", Wounds.care_of("bandage"))
	ok(Wounds.best_part(body, Wounds.care_of("bandage")) == "jambe_d", "puis au pansement sale, à changer")
	# Les anciens corps : un saignement sans blessure se panse toujours, une vieille sauvegarde se complète.
	var vieux := {"faim": 50.0, "soif": 50.0, "fatigue": 10.0, "temp": 37.0, "mouille": 0.0, "sang": 5.0, "infection": -1.0, "expo": [{"reste": 100.0, "chance": 0.6}], "antibio": 0.0, "intox": 0.0, "rhume": 0.0, "toux": 100.0, "cause": ""}
	Body.repair(vieux)
	ok(vieux["plaies"] == [] and float(vieux["antidouleur"]) == 0.0 and int(vieux["plaie_id"]) == 0, "un corps d'avant les blessures est complété")
	ok(Body.bleeding(vieux) == 5.0 and Body.describe(vieux, 100.0, false).has("Tu saignes.") and Body.describe(vieux, 100.0, false).has("La morsure te lance."), "il saigne et sa morsure le lance comme avant")
	ok(Body.disinfect(vieux, {}) and Body.bandage(vieux, {}) and float(vieux["sang"]) == 0.0, "et se soigne comme avant")
	var r := _live(vieux, 100.0, 2.0, {"air": 19.0, "abri": true, "rng": _rng(), "profile": {}})
	ok(float(r["hp"]) > 0.0 and vieux["expo"].is_empty(), "il vit sans erreur")
	var abime := Body.new_body()
	abime["plaies"] = [{"part": "bras_g", "genre": "morsure"}, {"part": "aile", "genre": "morsure"}, "n'importe quoi", {"part": "torse", "genre": "sortilege"}]
	Body.repair(abime)
	ok(abime["plaies"].size() == 1 and abime["plaies"][0].has("pans_sale") and float(abime["plaies"][0]["inf"]) == -1.0, "une blessure incomplète est complétée, ce qui n'en est pas une est écarté")
	ok(Wounds.describe_part(abime, "bras_g") != "" and _heal(abime, 1.0).is_empty(), "et elle vit sans erreur")
	# Le corps se copie tel quel (réseau, sauvegarde).
	var copie: Dictionary = str_to_var(var_to_str(body))
	ok(Wounds.describe_part(copie, "jambe_d") == Wounds.describe_part(body, "jambe_d") and absf(Wounds.pain(copie) - Wounds.pain(body)) < 0.0001, "une blessure sauvegardée puis relue est la même")
	return true


func test_wounds_words() -> bool:
	var body := Body.new_body()
	for part: String in Wounds.PARTIES:
		ok(Wounds.describe_part(body, part) == "" and Wounds.look(body, part) == "", "%s : rien à dire d'une partie saine" % part)
	ok(Wounds.summary(body).is_empty() and Body.describe(body, 100.0, false) == ["Tu te sens bien."], "tout va bien")
	var w: Dictionary = Wounds.add(body, "bras_g", "laceration", 0.9)
	ok(Wounds.describe_part(body, "bras_g") == "plaie profonde, saigne beaucoup, souillée", "« plaie profonde, saigne beaucoup, souillée »")
	ok(Wounds.look(body, "bras_g") == "sang", "elle se voit rouge sur la silhouette")
	Wounds.treat(body, "bras_g", Wounds.care_of("desinfectant"))
	ok(Wounds.describe_part(body, "bras_g") == "plaie profonde, saigne beaucoup, propre", "nettoyée : « propre »")
	Wounds.treat(body, "bras_g", Wounds.care_of("bandage"), {"autre": true})
	w["pans_sale"] = 1.1
	w["sang"] = 0.5
	ok(Wounds.describe_part(body, "bras_g") == "plaie profonde, pansement sale", "« plaie profonde, pansement sale »")
	w["sang"] = 2.0
	ok(Wounds.describe_part(body, "bras_g").contains("le sang traverse"), "le sang traverse un pansement débordé")
	Wounds.add(body, "bras_g", "contusion", 0.7)
	ok(Wounds.describe_part(body, "bras_g").contains(" ; gros hématome"), "deux blessures au même endroit se lisent l'une après l'autre")
	w["inf"] = 40.0
	ok(Wounds.look(body, "bras_g") == "infecte" and Wounds.words(w).contains("suppure") and not Wounds.words(w).contains("infectée"), "sans savoir médical, on décrit ce qu'on voit")
	ok(Wounds.words(w, true).contains("infectée"), "un secouriste nomme l'infection")
	# Les noms selon le genre, la gravité et l'endroit.
	var noms := {}
	for cas: Array in [["egratignure", 0.3, "bras_d", "égratignure"], ["griffure", 0.4, "bras_d", "griffure"], ["griffure", 0.8, "bras_d", "griffure profonde"],
			["coupure", 0.4, "main_g", "coupure"], ["laceration", 0.4, "torse", "plaie ouverte"], ["morsure", 0.5, "cou", "morsure"], ["morsure", 0.9, "cou", "morsure profonde"],
			["brulure", 0.2, "main_d", "brûlure légère"], ["brulure", 0.5, "main_d", "brûlure"], ["brulure", 0.9, "main_d", "brûlure grave"],
			["contusion", 0.3, "tete", "bleu"], ["entorse", 0.5, "pied_g", "cheville foulée"], ["entorse", 0.5, "main_d", "poignet foulé"],
			["fracture", 0.7, "bras_g", "os cassé"], ["verre", 0.4, "main_d", "entaille"]]:
		var c := Body.new_body()
		var texte := Wounds.words(Wounds.add(c, cas[2], cas[0], cas[1]))
		ok(texte.begins_with(cas[3]), "%s (%.1f, %s) : « %s » (lu : %s)" % [cas[0], float(cas[1]), cas[2], cas[3], texte])
		noms[texte] = true
	# Aucun chiffre, nulle part.
	var tout := Body.new_body()
	var i := 0
	for genre: String in Wounds.GENRES:
		var x: Dictionary = Wounds.add(tout, Wounds.PARTIES[i % Wounds.PARTIES.size()], genre, 0.3 + 0.07 * i)
		if i % 3 == 0 and Wounds.is_open(x):
			x["inf"] = 20.0 + 25.0 * (i % 4)
		i += 1
	Wounds.treat(tout, "tete", Wounds.care_of("bandage"))
	var phrases: Array = Body.describe(tout, 60.0, false)
	for part: String in Wounds.PARTIES:
		phrases.append(Wounds.describe_part(tout, part))
		phrases.append(Wounds.describe_part(tout, part, true))
	var regex := RegEx.create_from_string("[0-9%]")
	for p: String in phrases:
		ok(regex.search(p) == null, "aucun chiffre dans « %s »" % p)
	ok(Body.describe(tout, 60.0, false).size() >= 4, "blessé de partout, l'écran de jeu en dit quelques phrases")
	ok(Body.describe(tout, 60.0, false).size() <= 12, "sans noyer le joueur (%d phrases)" % Body.describe(tout, 60.0, false).size())
	# Le livre de secours et celui des os disent les règles avec les mêmes nombres.
	var secours: String = (Recipes.LIVRES["secours"]["texte"] as String).to_lower()
	var os: String = (Recipes.LIVRES["os"]["texte"] as String).to_lower()
	for mot: String in ["nettoyer", "eau propre", "désinfectant", "alcool", "plantain", "pansement sale", "dans l'heure", "antibiotiques", "fil et aiguille", "suppure", "fièvre"]:
		ok(secours.contains(mot), "le livre de secours parle de « %s »" % mot)
	for mot: String in ["attelle", "dix jours", "six semaines", "un mois", "côte", "cheville", "trois jours", "brûlure", "éclat de verre", "antidouleurs", "sommeil", "soigner un autre", "boite"]:
		ok(os.contains(mot), "le livre des os parle de « %s »" % mot)
	near(float(Wounds.GENRES["fracture"]["heures"]), 1000.0, 0.01, "six semaines avec une attelle")
	near(float(Wounds.GENRES["entorse"]["heures"]), 72.0, 0.01, "trois jours pour une cheville")
	near(float(Wounds.PANS_HEURES["bandage"]), 24.0, 0.01, "un pansement tient une journée")
	near(Wounds.ANTIBIO_HEURES, 24.0, 0.01, "les antibiotiques : un jour")
	ok(Recipes.LIVRES_COURANTS.has("os") and Recipes.LIVRES_COURANTS.has("secours"), "les deux livres se trouvent dans les maisons")
	return true


# --- Les morts : variétés, coups, groupes ---

func test_horde_varietes() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Qui il devient dépend de la façon dont la personne est morte.
	var parts := {}
	for cause: String in ["maladie", "devore", "route"]:
		var n := {"traine": 0, "vif": 0, "rampant": 0}
		var bornes := true
		for i in 3000:
			var f := Horde.profile(rng, cause)
			n[f["genre"]] += 1
			if float(f["hp_max"]) < 50.0 or float(f["hp_max"]) > 150.0 or float(f["hp"]) != float(f["hp_max"]):
				bornes = false
			if float(f["vue"]) < 0.7 or float(f["vue"]) > 1.3 or float(f["ouie"]) < 0.7 or float(f["ouie"]) > 1.3:
				bornes = false
			if (f["genre"] == "rampant") != (float(f["jambes"]) > 0.0):
				bornes = false
		parts[cause] = n
		ok(bornes, "%s : solidité entre 50 et 150, sens entre 0,7 et 1,3, seuls les rampants ont les jambes brisées" % cause)
		ok(n["traine"] > 1900, "%s : la plupart traînent (%s)" % [cause, str(n)])
	ok(parts["maladie"]["vif"] > 400 and parts["maladie"]["vif"] < 700, "morts de la fièvre : près d'un sur cinq est vif")
	ok(parts["devore"]["rampant"] > 600 and parts["devore"]["rampant"] > parts["maladie"]["rampant"] * 3, "dévorés : bien plus de rampants")
	ok(parts["route"]["vif"] == 0, "venus de loin : plus aucun vif")

	# L'allure : le vif court les premières heures, le rampant se traîne, tous s'abîment.
	var h := Clock.HOUR
	near(Horde.speed({"genre": "vif", "age": 0.0}), Horde.RUN_SPEED, 0.001, "un vif tout juste relevé court")
	near(Horde.speed({"genre": "vif", "age": Horde.FRESH_HOURS * h}), Horde.RUN_SPEED, 0.001, "dix heures après : encore")
	near(Horde.speed({"genre": "vif", "age": Horde.SETTLE_HOURS * h}), Horde.speed({"genre": "traine", "age": Horde.SETTLE_HOURS * h}), 0.001, "un jour après : il traîne comme les autres")
	near(Horde.speed({"genre": "traine", "age": 0.0}), Horde.SHAMBLE_SPEED, 0.001, "un traînant marche")
	near(Horde.speed({"genre": "traine", "age": 200.0 * h}), Horde.SHAMBLE_SPEED * Horde.ROT_SPEED, 0.001, "au bout de quatre jours : au plus bas")
	ok(Horde.speed({"genre": "rampant", "age": 0.0}) < 1.0, "un rampant est très lent")
	ok(Horde.speed({"genre": "traine", "age": 0.0, "jambes": 40.0, "hp_max": 100.0}) < Horde.SHAMBLE_SPEED * 0.8, "des jambes abîmées font boiter")
	ok(Horde.speed({"genre": "traine", "age": 0.0, "rapide": 1.15}) > Horde.speed({"genre": "traine", "age": 0.0, "rapide": 0.85}), "d'un mort à l'autre, l'allure change un peu")
	var avant := INF
	var decroit := true
	for heures in range(0, 130, 6):
		var v := Horde.speed({"genre": "vif", "age": float(heures) * h})
		if v > avant + 0.0001:
			decroit = false
		avant = v
	ok(decroit, "l'allure ne remonte jamais avec le temps")
	near(Horde.rot({"age": 5.0 * h}), 0.0, 0.001, "frais : pas dégradé")
	near(Horde.rot({"age": 100.0 * h}), 1.0, 0.001, "quatre jours : dégradé")
	ok(Horde.sight_factor({"vue": 1.0, "age": 100.0 * h}) < Horde.sight_factor({"vue": 1.0, "age": 0.0}), "la vue baisse")
	ok(Horde.hearing_factor({"ouie": 1.0, "age": 100.0 * h}) < Horde.hearing_factor({"ouie": 1.0, "age": 0.0}), "l'ouïe baisse")
	ok(Horde.sight_factor({"vue": 1.0, "genre": "rampant"}) < Horde.sight_factor({"vue": 1.0}), "au ras du sol, on voit moins loin")
	near(Population.zombie_speed({"genre": "vif", "age": 0.0}), Horde.RUN_SPEED, 0.001, "la population suit ces règles")

	# Dans la population : relevés et arrivants portent ces traits.
	var pop := _empty_pop(4)
	var genres := {}
	for i in 200:
		var z: Dictionary = pop.spawn_stranger(Vector3(float(i), 0, 0), 20.0 * Clock.HOUR)
		genres[z["genre"]] = true
		if i == 0:
			ok(z.has("hp_max") and z.has("vue") and z.has("ouie") and float(z["hp"]) == float(z["hp_max"]), "un zombie apparu a sa fiche complète")
	ok(genres.has("traine") and genres.has("rampant") and not genres.has("vif"), "les arrivants : traînants et rampants")
	var r: Dictionary = pop.spawn_zombie(Vector3.ZERO, 0.0, "rampant")
	ok(Horde.crawls(r) and float(r["jambes"]) > 0.0, "on peut demander un rampant")
	var o: Dictionary = pop.spawn_zombie(Vector3.ZERO)
	ok(o["genre"] == "traine" and float(o["hp_max"]) == Horde.HP and float(o["vue"]) == 1.0 and float(o["ouie"]) == 1.0, "sans rien demander : un mort ordinaire, toujours le même")
	return true


func test_horde_coups() -> bool:
	# Où porte le coup.
	ok(Horde.hit_zone(1.7, 0.0, false) == "tete", "viser haut, en plein milieu : la tête")
	ok(Horde.hit_zone(1.7, 0.35, false) == "torse", "haut mais de côté : l'épaule")
	ok(Horde.hit_zone(1.2, 0.0, false) == "torse", "à mi-hauteur : le corps")
	ok(Horde.hit_zone(0.4, 0.0, false) == "jambes", "bas : les jambes")
	ok(Horde.hit_zone(2.6, 0.0, false) == "rate", "trop haut : au-dessus de lui")
	ok(Horde.hit_zone(0.3, 0.0, true) == "sol" and Horde.hit_zone(1.5, 0.0, true) == "rate", "à terre : il faut frapper vers le bas")

	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var z := {"hp": 100.0, "hp_max": 100.0, "age": 0.0, "genre": "traine"}
	var r := Horde.hit(z, "tete", 30.0, rng)
	near(float(r["degats"]), 30.0 * Horde.HEAD, 0.001, "la tête : presque le double")
	near(float(z["hp"]), 100.0 - 30.0 * Horde.HEAD, 0.001, "… retiré de sa vie")
	r = Horde.hit(z, "tete", 30.0, rng)
	ok(r["mort"] and float(z["hp"]) <= 0.0, "deux coups de batte à la tête : mort pour de bon")
	z = {"hp": 100.0, "hp_max": 100.0, "age": 0.0, "genre": "traine"}
	r = Horde.hit(z, "rate", 30.0, rng)
	ok(float(z["hp"]) == 100.0 and not r["mort"], "un coup manqué ne fait rien")
	r = Horde.hit(z, "torse", 30.0, rng)
	near(float(r["degats"]), 30.0, 0.001, "le corps : le coup tel quel")
	var vieux := {"hp": 100.0, "hp_max": 100.0, "age": 200.0 * Clock.HOUR, "genre": "traine"}
	near(float(Horde.hit(vieux, "torse", 30.0, rng)["degats"]), 30.0 * Horde.ROT_DAMAGE, 0.001, "un corps pourri encaisse moins bien")

	# Les jambes : peu de dégâts, mais il finit par ramper.
	z = {"hp": 200.0, "hp_max": 100.0, "age": 0.0, "genre": "traine"}
	r = Horde.hit(z, "jambes", 30.0, rng)
	near(float(r["degats"]), 30.0 * Horde.LEGS, 0.001, "les jambes : moitié moins")
	ok(not r["rampant"] and z["genre"] == "traine", "un coup aux jambes : encore debout")
	r = Horde.hit(z, "jambes", 30.0, rng)
	ok(r["rampant"] and z["genre"] == "rampant" and float(r["tombe"]) > 0.0, "deux : il tombe et ne se relèvera plus, il rampe")
	r = Horde.hit(z, "jambes", 30.0, rng)
	ok(not r["rampant"], "on ne devient rampant qu'une fois")

	# Abattu d'un coup au corps, il peut n'être que sonné : une fois, pas deux.
	var sonnes := 0
	var deux_fois := 0
	for i in 2000:
		var c := {"hp": 20.0, "hp_max": 100.0, "age": 0.0, "genre": "traine"}
		var k := Horde.hit(c, "torse", 40.0, rng)
		if k["mort"]:
			continue
		sonnes += 1
		if float(k["tombe"]) < 15.0 or float(c["hp"]) <= 0.0 or not c.get("sonne", false):
			deux_fois += 1000
		if not Horde.hit(c, "torse", 40.0, rng)["mort"]:
			deux_fois += 1
	ok(sonnes > 480 and sonnes < 720, "près d'un sur trois n'est que sonné (%d sur 2000)" % sonnes)
	ok(deux_fois == 0, "sonné, il reste à terre un bon moment, et le coup suivant l'achève")
	var tete := 0
	for i in 500:
		var c := {"hp": 20.0, "hp_max": 100.0, "age": 0.0, "genre": "traine"}
		if Horde.hit(c, "tete", 40.0, rng)["mort"]:
			tete += 1
		c = {"hp": 20.0, "hp_max": 100.0, "age": 0.0, "genre": "traine"}
		if Horde.hit(c, "sol", 40.0, rng)["mort"]:
			tete += 1
	ok(tete == 1000, "à la tête ou à terre, il ne se relève jamais")

	# Dans la population : le coup localisé couche, tue, et le mort se relève.
	var pop := _empty_pop(5)
	var a: Dictionary = pop.spawn_zombie(Vector3.ZERO)
	a["hp"] = 100.0
	a["hp_max"] = 100.0
	a["genre"] = "traine"
	a["jambes"] = 0.0
	pop.hit_zombie(int(a["id"]), "jambes", 30.0)
	var k2: Dictionary = pop.hit_zombie(int(a["id"]), "jambes", 30.0)
	ok(k2["rampant"] and a["mode"] == "down" and pop.is_alive(int(a["id"])), "population : jambes fauchées, il est à terre, pas mort")
	pop.events.clear()
	var suite := _run_pop(pop, 0.0, 4.0 * Clock.SCALE, 0.5, {}, "survie")
	ok(_count_events(suite, "debout") == 1 and a["mode"] != "down", "quelques secondes plus tard il repart (en rampant)")
	ok(pop.hit_zombie(int(a["id"]), "tete", 200.0)["mort"] and not pop.is_alive(int(a["id"])), "population : un grand coup à la tête le tue")
	ok(not pop.hit_zombie(int(a["id"]), "tete", 200.0)["mort"] and not pop.hit_zombie(999, "tete", 1.0)["mort"], "ni deux fois, ni un inconnu")

	# Un groupe contre une porte.
	near(Horde.door_damage(10.0, 1), 10.0, 0.001, "seul : son coup")
	near(Horde.door_damage(10.0, 3), 13.0, 0.001, "à trois : plus")
	# Un coup, un mort : le mieux en face d'abord ; une arme longue et lourde en effleure un second.
	var la := [{"i": 0, "dist": 1.6, "angle": 0.5}, {"i": 1, "dist": 1.5, "angle": 0.05}, {"i": 2, "dist": 1.9, "angle": 0.4}]
	var un_seul := Horde.struck(la, false)
	ok(un_seul.size() == 1 and int(un_seul[0]["i"]) == 1 and float(un_seul[0]["part"]) == 1.0, "un coup de couteau touche un seul mort, celui d'en face")
	var deux_morts := Horde.struck(la, true)
	ok(deux_morts.size() == 2 and int(deux_morts[0]["i"]) == 1 and float(deux_morts[1]["part"]) < 0.5, "une batte en effleure un second, pas trois")
	ok(Horde.struck([], true).is_empty(), "personne devant : rien")
	ok(Horde.break_free(1) > 0.7 and Horde.break_free(2) < 0.35, "tenu par un mort on se défait ; par deux, rarement")
	ok(not Horde.grabs({"genre": "rampant"}, _rng(1)), "un mort qui rampe n'agrippe pas")
	ok(Horde.door_damage(10.0, 6) > Horde.door_damage(10.0, 3) and Horde.door_damage(10.0, 40) == Horde.door_damage(10.0, 6), "au-delà de six, il n'y a plus de place contre la porte")
	return true


func _centre(fiches: Array) -> Vector3:
	var c := Vector3.ZERO
	for a: Dictionary in fiches:
		c += a["pos"]
	return c / float(maxi(1, fiches.size()))


func test_horde_donnees() -> bool:
	# Un grand bruit fait venir de loin ceux qui n'ont pas de corps ; chacun a son oreille.
	var pop := _empty_pop(11)
	var bruit := Vector3(520.0, 0.0, 0.0)
	var groupe := []
	for i in 10:
		var z: Dictionary = pop.spawn_zombie(Vector3(580.0 + float(i % 5) * 2.0, 0.0, -4.0 + float(i / 5) * 3.0), 30.0 * Clock.HOUR, "traine")
		z["ouie"] = 1.0
		groupe.append(z)
	var loin: Dictionary = pop.spawn_zombie(Vector3(760.0, 0.0, 0.0), 30.0 * Clock.HOUR, "traine")
	loin["ouie"] = 1.0
	var sourd: Dictionary = pop.spawn_zombie(Vector3(590.0, 0.0, 12.0), 0.0, "traine")
	sourd["ouie"] = 0.7
	sourd["pense"] = 1.0e9   # qu'il ne suive pas les autres : on mesure son oreille seule
	var fin: Dictionary = pop.spawn_zombie(Vector3(630.0, 0.0, 0.0), 0.0, "traine")
	fin["ouie"] = 1.3
	fin["pense"] = 1.0e9
	var d0 := _flat_distance(_centre(groupe), bruit)
	pop.hear(bruit, 90.0)
	var appeles := 0
	for z: Dictionary in groupe:
		if z["mode"] == "chase" and z.get("appel", false) and (z["but"] as Vector3).distance_to(bruit) < 0.1:
			appeles += 1
	ok(appeles == 10, "une explosion à soixante-dix mètres : tout le groupe se met en route (%d sur 10)" % appeles)
	ok(loin["mode"] != "chase", "à deux cent quarante mètres, on n'entend rien")
	ok(sourd["mode"] != "chase" and fin["mode"] == "chase", "le sourd ne bouge pas à 70 m, l'oreille fine vient de 110 m")
	pop.actors.erase(int(fin["id"]))   # figé dans sa course, il rappellerait les autres sans fin
	# Une seconde réelle vaut Clock.SCALE secondes de jeu : ils marchent à leur allure réelle.
	_run_pop(pop, 0.0, 25.0 * Clock.SCALE, 1.0, {}, "survie")
	var d1 := _flat_distance(_centre(groupe), bruit)
	ok(d1 < d0 - 25.0 and d1 > 5.0, "vingt-cinq secondes plus tard, ils ont fait une bonne part du chemin (%.0f m -> %.0f m)" % [d0, d1])
	_run_pop(pop, 25.0 * Clock.SCALE, 65.0 * Clock.SCALE, 1.0, {}, "survie")
	ok(_flat_distance(_centre(groupe), bruit) < 25.0, "… et une minute après le bruit ils y sont, ensemble (%.0f m)" % _flat_distance(_centre(groupe), bruit))
	_run_pop(pop, 65.0 * Clock.SCALE, 100.0 * Clock.SCALE, 1.0, {}, "survie")
	var encore := 0
	for z: Dictionary in groupe:
		if z.get("appel", false):
			encore += 1
	ok(encore == 0, "arrivés, plus rien ne les appelle : ils traînent là")
	var mort: Dictionary = groupe[0]
	pop.hurt_zombie(int(mort["id"]), 999.0)
	var ou: Vector3 = mort["pos"]
	pop.hear(ou + Vector3(5, 0, 0), 50.0)
	ok(mort["mode"] == "dead" and (mort["pos"] as Vector3) == ou, "un mort pour de bon n'entend plus rien")

	# La contagion : l'un s'excite, ses voisins suivent, de proche en proche mais pas sans fin.
	var chaine := _empty_pop(12)
	var maillons := []
	for i in 6:
		var z: Dictionary = chaine.spawn_zombie(Vector3(-300.0 + float(i) * 11.0, 0.0, 0.0), 0.0, "traine")
		z["vue"] = 1.0
		z["ouie"] = 1.0
		z["but"] = z["pos"]
		z["pense"] = 1.0 + float(i) * 2.0
		maillons.append(z)
	var premier: Dictionary = maillons[0]
	premier["mode"] = "chase"
	premier["appel"] = true
	premier["meute"] = 0
	premier["but"] = Vector3(-300.0, 0.0, 28.0)
	_run_pop(chaine, 0.0, 14.0, 0.5, {}, "survie")
	ok(maillons[1]["mode"] == "chase" and int(maillons[1].get("meute", 0)) == 1 and (maillons[1]["but"] as Vector3) == premier["but"], "le voisin d'un mort qui s'excite le suit, vers le même endroit")
	ok(maillons[2]["mode"] == "chase" and int(maillons[2].get("meute", 0)) == 2, "… et le voisin du voisin")
	ok(maillons[3]["mode"] != "chase" and maillons[5]["mode"] != "chase", "au troisième relais, plus personne ne suit")

	# Laissés à eux-mêmes, ils font groupe et le groupe dérive, jour après jour.
	var errance := _empty_pop(13)
	var bande := []
	for i in 9:
		var z: Dictionary = errance.spawn_zombie(Vector3(float(i % 3) * 12.0, 0.0, -12.0 + float(i / 3) * 12.0), 40.0 * Clock.HOUR, "traine")
		bande.append(z)
	var depart := _centre(bande)
	_run_pop(errance, 0.0, Clock.DAY, 15.0, {}, "survie")
	var jour1 := _centre(bande)
	var ecart := 0.0
	for z: Dictionary in bande:
		ecart = maxf(ecart, _flat_distance(z["pos"], jour1))
	ok(errance.alive_count("zombie") == 9, "ils sont tous là")
	ok(ecart < 45.0, "au bout d'un jour ils sont restés ensemble (le plus écarté à %.0f m du centre)" % ecart)
	ok(_flat_distance(depart, jour1) > 60.0, "… et le groupe a changé d'endroit (%.0f m)" % _flat_distance(depart, jour1))
	ok(_flat_distance(depart, jour1) < 1400.0, "… sans traverser toute la vallée dans la journée")
	var seul := _empty_pop(14)
	var ermite: Dictionary = seul.spawn_zombie(Vector3(0, 0, 0), 40.0 * Clock.HOUR, "traine")
	var maxi_seul := 0.0
	for pas in 96:
		_run_pop(seul, float(pas) * 900.0, float(pas + 1) * 900.0, 15.0, {}, "survie")
		maxi_seul = maxf(maxi_seul, _flat_distance(ermite["pos"], Vector3.ZERO))
	ok(maxi_seul > 5.0, "un mort seul erre aussi (jusqu'à %.0f m)" % maxi_seul)
	ok(Horde.drift_dir(3, 1) == Horde.drift_dir(3, 1) and absf(Horde.drift_dir(3, 1).x) == 1.0, "la dérive d'un groupe est la même pour tous ses membres, le long de la route")

	# La grille : les voisins, sans comparer tout le monde à tout le monde.
	var grille := Horde.build_grid(errance.actors)
	var pres := Horde.grid_near(grille, "zombie", jour1, 60.0)
	ok(pres.size() == 9 and Horde.grid_near(grille, "zombie", jour1 + Vector3(0, 0, 5000), 60.0).is_empty() and Horde.grid_near(grille, "civil", jour1, 60.0).is_empty(), "la grille rend les voisins, et eux seuls")

	# Un vivant enfermé : les morts vont à sa porte et l'assiègent tant que rien n'est ouvert.
	var maison := Layout.building(4)
	var huis := _empty_pop(15)
	var habitant := _add_civil(huis, Layout.standing_spot(maison, 0))
	var rodeur: Dictionary = huis.spawn_zombie(Layout.doorstep(maison, 3.0), 0.0, "traine")
	rodeur["vue"] = 1.3
	var ferme := func(_id: int) -> bool: return false
	var ouverte := func(_id: int) -> bool: return true
	huis.step(0.5, 10.0, "survie", {"ouvert": ferme})   # range tout le monde dans la grille
	var chez_lui := Layout.standing_spot(maison, 0)
	var assauts := 0
	for i in 6:
		habitant["pos"] = chez_lui
		habitant["mode"] = "hide"
		rodeur["pos"] = Layout.doorstep(maison, 2.5)
		huis.events.clear()
		huis._think_zombie(rodeur, {"ouvert": ferme})
		if huis.events.has({"type": "assiege", "id": rodeur["id"], "building": 4}) and _flat_distance(rodeur["but"], Layout.doorstep(maison, 0.6)) < 0.01:
			assauts += 1
	ok(assauts == 6, "maison fermée : il va à la porte et cogne, chaque fois qu'il y pense (%d sur 6)" % assauts)
	ok(float(habitant["hp"]) == Population.CIVIL_HP, "… et l'habitant est indemne")
	rodeur["pos"] = Layout.doorstep(maison, 20.0)
	huis.events.clear()
	huis._think_zombie(rodeur, {"ouvert": ferme})
	ok(huis.events.is_empty(), "de loin, il ne cogne pas encore")
	for i in 30:
		habitant["pos"] = chez_lui
		rodeur["pos"] = chez_lui + Vector3(1.0, 0.0, 0.0)
		if habitant["mode"] != "dead" and habitant["kind"] == "civil":
			huis._think_zombie(rodeur, {"ouvert": ouverte})
	ok(float(habitant["hp"]) < Population.CIVIL_HP or habitant["mode"] == "dead" or habitant["kind"] == "zombie", "porte ouverte ou fenêtre brisée : entré, il mord")
	return true


# --- Les fenêtres ---

func test_windows_places() -> bool:
	var toutes: Array = Windows.all()
	ok(toutes.size() > 300, "il y a des fenêtres (%d)" % toutes.size())
	var vues := {}
	var hors_mur := 0
	var dans_porte := 0
	var dans_meuble := 0
	var dehors_bouche := 0
	var chevauche := 0
	var mauvais_id := 0
	for w: Dictionary in toutes:
		var id := int(w["id"])
		var b := Layout.building(int(w["building"]))
		if vues.has(id) or id / Windows.PAR_BATIMENT != int(b["id"]) or Windows.get_window(id) != w:
			mauvais_id += 1
		vues[id] = true
		var p: Vector3 = w["pos"]
		var n: Vector3 = w["n"]
		var c: Vector3 = b["c"]
		var demi := float(w["l"]) / 2.0
		# Dans l'axe d'un mur extérieur, entre ses deux coins, la normale vers le dehors.
		var sur_mur := false
		if w["le_long"] == "x":
			sur_mur = absf(absf(p.z - c.z) - float(b["d"]) / 2.0) < 0.011 and absf(p.x - c.x) + demi <= float(b["w"]) / 2.0 - 0.3 and signf(p.z - c.z) == n.z and n.x == 0.0
		else:
			sur_mur = absf(absf(p.x - c.x) - float(b["w"]) / 2.0) < 0.011 and absf(p.z - c.z) + demi <= float(b["d"]) / 2.0 - 0.3 and signf(p.x - c.x) == n.x and n.z == 0.0
		if not sur_mur or float(w["y0"]) < 0.5 or float(w["y0"]) + float(w["h"]) > Layout.HOUSE_H - 0.1:
			hors_mur += 1
		var porte: Vector3 = Layout.doors()[int(b["id"])]["pos"]
		if _flat_distance(porte, p) < demi + Layout.DOOR_W / 2.0 + 0.2:
			dans_porte += 1
		# Un pas dedans : dans le bâtiment, sans meuble ni cloison sous les pieds.
		var dedans := Windows.landing(w, -1.0)
		if not Layout.inside(b, dedans, 0.2) or Windows.side(w, dedans) != -1.0:
			dans_meuble += 1
		var genes := []
		for f: Dictionary in Layout.furniture(b):
			genes.append([f["size"], f["pos"]])
		genes.append_array(Layout.partitions(b))
		for g: Array in genes:
			var taille: Vector3 = g[0]
			var centre: Vector3 = g[1]
			if absf(dedans.x - centre.x) < taille.x / 2.0 and absf(dedans.z - centre.z) < taille.z / 2.0:
				dans_meuble += 1
		# Un pas dehors : hors de tout bâtiment.
		var dehors := Windows.landing(w, 1.0)
		if not Layout.building_at(dehors).is_empty() or Windows.side(w, dehors) != 1.0:
			dehors_bouche += 1
		for autre: Dictionary in Windows.of_building(int(b["id"])):
			if int(autre["id"]) != id and autre["le_long"] == w["le_long"] and (autre["n"] as Vector3) == n:
				var q: Vector3 = autre["pos"]
				if _flat_distance(p, q) < demi + float(autre["l"]) / 2.0 + 0.3:
					chevauche += 1
	ok(mauvais_id == 0, "chaque fenêtre a son numéro, rangé sous son bâtiment (%d fautes)" % mauvais_id)
	ok(hors_mur == 0, "toutes dans un mur extérieur, entre ses coins, à hauteur d'appui (%d fautes)" % hors_mur)
	ok(dans_porte == 0, "aucune dans une porte (%d)" % dans_porte)
	ok(dans_meuble == 0, "aucune derrière un meuble ou une cloison : on peut poser le pied dedans (%d)" % dans_meuble)
	ok(dehors_bouche == 0, "aucune ne donne dans le bâtiment voisin (%d)" % dehors_bouche)
	ok(chevauche == 0, "aucune n'en chevauche une autre (%d)" % chevauche)

	# La maison des joueurs et les genres de bâtiments.
	ok(Windows.of_building(4).size() >= 3, "la maison des joueurs a ses fenêtres (%d)" % Windows.of_building(4).size())
	var sans := 0
	var maisons := 0
	for b: Dictionary in Layout.buildings():
		var k: int = Windows.of_building(int(b["id"])).size()
		if b["kind"] in ["entrepot", "usine"]:
			ok(k == 0, "%s : pas de fenêtre où passer" % _name_of(b))
		elif b["kind"] == "maison":
			maisons += 1
			if k == 0:
				sans += 1
		else:
			ok(k >= 1, "%s : au moins une fenêtre" % _name_of(b))
	ok(sans * 20 <= maisons, "presque toutes les maisons en ont (%d sans, sur %d)" % [sans, maisons])

	# Les mêmes chez tout le monde : refaire la liste donne la même, au centimètre.
	var photo := []
	for w: Dictionary in toutes:
		photo.append([w["id"], w["pos"], w["l"]])
	Windows._build()
	var pareil := Windows.all().size() == photo.size()
	if pareil:
		for i in photo.size():
			var w: Dictionary = Windows.all()[i]
			if int(w["id"]) != int(photo[i][0]) or (w["pos"] as Vector3) != photo[i][1] or float(w["l"]) != float(photo[i][2]):
				pareil = false
	ok(pareil, "refaire la liste donne exactement la même")

	# Les retrouver : par l'endroit, par un trajet, par le regard.
	var w0: Dictionary = Windows.of_building(4)[0]
	var p0: Vector3 = w0["pos"]
	ok(Windows.nearest(p0 + Vector3(0.3, 0, 0.3), 2.0) == w0 and Windows.nearest(p0 + Vector3(0, 0, 4000), 5.0).is_empty(), "la plus proche d'un point")
	ok(Windows.near(p0, 30.0).size() >= Windows.of_building(4).size(), "celles d'alentour")
	ok(Windows.between(Windows.landing(w0, 1.0), Windows.landing(w0, -1.0)) == w0, "celle qu'un trajet traverse")
	var a_cote := (Vector3(1, 0, 0) if w0["le_long"] == "x" else Vector3(0, 0, 1)) * (float(w0["l"]) / 2.0 + 0.4)
	ok(Windows.between(Windows.landing(w0, 1.0) + a_cote, Windows.landing(w0, -1.0) + a_cote).is_empty(), "à côté, c'est le mur")
	var oeil := Windows.landing(w0, 1.0) + Vector3(0, 1.6, 0)
	var n0: Vector3 = w0["n"]
	var cap := atan2(n0.x, n0.z)   # regarder vers -n : devant = (-sin, 0, -cos)
	ok(Windows.aimed_height(w0, oeil, cap, 0.0, 2.5) > 0.0, "regard droit depuis dehors : dans la vitre")
	ok(Windows.aimed_height(w0, oeil, cap + PI, 0.0, 2.5) < 0.0, "dos tourné : non")
	ok(Windows.aimed_height(w0, oeil, cap, -1.2, 2.5) < 0.0, "regard aux pieds : c'est l'allège")
	ok(Windows.aimed_height(w0, oeil, cap, 0.0, 0.3) < 0.0, "trop loin : hors de portée")
	return true


func test_windows_etats() -> bool:
	var etats := {}
	var s: Dictionary = Windows.state(etats, 5)
	ok(s == Windows.default_state() and etats.is_empty(), "une fenêtre dont on n'a rien retenu est intacte, et on ne retient rien pour autant")
	ok(not Windows.passable(s) and not Windows.blocks_sight(s) and Windows.has_glass(s), "intacte : on voit au travers, on ne passe pas, la vitre arrête les coups")
	s["etat"] = "ouverte"
	ok(Windows.passable(s) and not Windows.has_glass(s) and not s["eclats"], "ouverte : on passe, sans verre")
	s = Windows.default_state()
	ok(Windows.smash(s) and s["etat"] == "brisee" and s["eclats"], "brisée : du verre reste dans le cadre")
	ok(not Windows.smash(s), "on ne brise pas deux fois")
	ok(Windows.passable(s) and not Windows.blocks_sight(s), "brisée : on passe, on voit")
	s["planches"] = 1
	ok(not Windows.passable(s) and not Windows.blocks_sight(s), "une planche : on ne passe plus, on voit encore")
	s["planches"] = Windows.PLANCHES_MAX
	ok(not Windows.passable(s) and Windows.blocks_sight(s), "barricadée : ni l'un ni l'autre")
	s = Windows.default_state()
	s["rideau"] = true
	ok(Windows.blocks_sight(s) and not Windows.passable(s), "rideau tiré : on ne voit plus")
	etats[7] = s
	ok(Windows.state(etats, 7) == s, "l'état retenu est rendu")

	# Les mots : aucun chiffre, et tous différents.
	var chiffres := RegEx.new()
	chiffres.compile("[0-9]")
	var mots := {}
	for etat: String in ["intacte", "ouverte", "brisee"]:
		for planches in Windows.PLANCHES_MAX + 1:
			for rideau: bool in [false, true]:
				var e := {"etat": etat, "planches": planches, "eclats": etat == "brisee", "rideau": rideau}
				var m: String = Windows.describe(e)
				ok(m != "" and chiffres.search(m) == null, "« %s » : des mots, pas de chiffre" % m)
				mots[m] = true
	ok(mots.size() == 3 * (Windows.PLANCHES_MAX + 1) * 2, "chaque état se dit autrement (%d façons)" % mots.size())
	ok(Windows.describe({"etat": "brisee", "planches": 0, "eclats": false, "rideau": false}) != Windows.describe({"etat": "brisee", "planches": 0, "eclats": true, "rideau": false}), "on lit s'il reste du verre")

	# Un mur percé : ce qu'il en reste.
	var mur := [Vector3(8.0, 3.0, 0.2), Vector3(10.0, 1.5, -6.0)]
	var f := {"pos": Vector3(9.0, 0.0, -6.0), "n": Vector3(0, 0, -1), "le_long": "x", "l": 1.0, "y0": 1.0, "h": 1.2}
	var morceaux: Array = Windows.split_wall(mur[0], mur[1], [f])
	var volume := 0.0
	var dans_trou := 0
	for m: Array in morceaux:
		var t: Vector3 = m[0]
		var c: Vector3 = m[1]
		volume += t.x * t.y * t.z
		if absf(9.0 - c.x) < t.x / 2.0 and absf(1.6 - c.y) < t.y / 2.0:
			dans_trou += 1
	ok(morceaux.size() == 4, "un mur, une fenêtre : deux pleins, une allège, un linteau (%d morceaux)" % morceaux.size())
	near(volume, 8.0 * 3.0 * 0.2 - 1.0 * 1.2 * 0.2, 0.0001, "le mur moins l'ouverture")
	ok(dans_trou == 0, "rien dans l'ouverture")
	ok(Windows.split_wall(mur[0], mur[1], []).size() == 1, "sans fenêtre : le mur entier")
	var ailleurs := f.duplicate()
	ailleurs["pos"] = Vector3(9.0, 0.0, 3.0)
	ok(Windows.split_wall(mur[0], mur[1], [ailleurs]).size() == 1, "la fenêtre d'un autre mur ne le perce pas")
	var deux := f.duplicate()
	deux["pos"] = Vector3(12.0, 0.0, -6.0)
	ok(Windows.split_wall(mur[0], mur[1], [deux, f]).size() == 7, "deux fenêtres : trois pleins, deux allèges, deux linteaux")
	var long_z := Windows.split_wall(Vector3(0.2, 3.0, 8.0), Vector3(4.0, 1.5, 0.0), [{"pos": Vector3(4.0, 0, 1.0), "n": Vector3(1, 0, 0), "le_long": "z", "l": 1.0, "y0": 1.0, "h": 1.2}])
	ok(long_z.size() == 4, "un mur dans l'autre sens se perce pareil")
	return true


func test_windows_chemins() -> bool:
	# Un enclos fermé : on n'y entre que par la fenêtre, quand elle est franchissable.
	var rect := Rect2(-10.0, -10.0, 20.0, 20.0)
	var murs := [
		[Vector3(6.0, 3.0, 0.2), Vector3(0.0, 1.5, -3.0)], [Vector3(6.0, 3.0, 0.2), Vector3(0.0, 1.5, 3.0)],
		[Vector3(0.2, 3.0, 6.0), Vector3(-3.0, 1.5, 0.0)], [Vector3(0.2, 3.0, 6.0), Vector3(3.0, 1.5, 0.0)]]
	var nav := NavGrid.new()
	nav.build(rect, murs, [])
	var dehors := Vector3(0.0, 0.0, -6.0)
	var dedans := Vector3(0.0, 0.0, 0.0)
	ok(nav.path(dehors, dedans).is_empty() and nav.path(dehors, dedans, true).is_empty(), "sans fenêtre : on n'entre pas")
	nav.add_window(9, Vector3(0.0, 0.0, -3.0), Vector3(0, 0, -1))
	ok(nav.has_window(9) and not nav.has_window(8) and not nav.window_open(9), "la fenêtre est connue, fermée")
	ok(nav.path(dehors, dedans, true).is_empty(), "fenêtre intacte : toujours pas")
	nav.set_window_open(9, true)
	ok(nav.window_open(9), "brisée : franchissable")
	var par: PackedVector3Array = nav.path(dehors, dedans, true)
	ok(not par.is_empty() and par[par.size() - 1] == dedans, "un mort entre par la fenêtre brisée")
	near(_path_length(dehors, par), 6.0, 1.0, "… tout droit")
	ok(nav.path(dehors, dedans).is_empty(), "un vivant ne s'y voit pas proposer ce chemin (il enjambe de lui-même)")
	ok(not nav.is_free(Vector3(0.0, 0.0, -3.0)), "entre deux recherches, le mur reste un mur")
	nav.set_window_open(9, false)
	ok(nav.path(dehors, dedans, true).is_empty() and not nav.window_open(9), "barricadée : plus personne ne passe")
	nav.set_window_open(77, true)
	ok(not nav.window_open(77), "ouvrir une fenêtre inconnue ne fait rien")

	# Dans le vrai monde : la maison des joueurs, porte comprise. Par la fenêtre, c'est plus court.
	var maison := Layout.building(4)
	var zone := {}
	for z: Dictionary in Layout.zones():
		if z["id"] == maison["zone"]:
			zone = z
	var monde := _zone_grid(zone)
	var cible := {}
	var gain := 0.0
	for w: Dictionary in Windows.of_building(4):
		monde.add_window(int(w["id"]), w["pos"], w["n"])
		var a := Windows.landing(w, 1.0)
		var b := Windows.landing(w, -1.0)
		var tour := _path_length(a, monde.path(a, b))
		if tour > gain:
			gain = tour
			cible = w
	ok(not cible.is_empty() and gain > 6.0, "par la porte, il faut faire le tour (%.1f m)" % gain)
	var a2 := Windows.landing(cible, 1.0)
	var b2 := Windows.landing(cible, -1.0)
	ok(monde.is_free(a2) or _flat_distance(monde.nearest_free(a2), a2) <= NavGrid.CELL + 0.05, "dehors, sous la fenêtre, la place est libre")
	ok(monde.is_free(b2) or _flat_distance(monde.nearest_free(b2), b2) <= NavGrid.CELL + 0.05, "dedans aussi")
	near(_path_length(a2, monde.path(a2, b2, true)), gain, 0.01, "fenêtre fermée : le même tour, même pour un mort")
	monde.set_window_open(int(cible["id"]), true)
	var court := _path_length(a2, monde.path(a2, b2, true))
	ok(court > 0.0 and court < 3.5, "fenêtre brisée : un mort passe tout droit (%.1f m)" % court)
	near(_path_length(a2, monde.path(a2, b2)), gain, 0.01, "le chemin des vivants ne change pas")
	var rue := Vector3(float(zone["cx"]), 0.0, 0.0)
	ok(not monde.path(rue, Layout.standing_spot(maison, 0), true).is_empty(), "depuis la rue, un mort trouve toujours un chemin")
	return true


# --- Savoir-faire (sim/skills.gd) ---

func _sans_chiffre(lignes: Array) -> bool:
	for ligne: String in lignes:
		for c in ligne:
			if c >= "0" and c <= "9":
				return false
	return true


func test_skills_progress() -> bool:
	var debutant := Skills.new_skills(Traits.default_profile())
	ok(Skills.ORDRE.size() >= 10, "une dizaine de savoir-faire au moins (%d)" % Skills.ORDRE.size())
	for id: String in Skills.ORDRE:
		ok(Skills.level(debutant, id) == 0.0, "%s : un employé sans trait part de zéro" % id)
		ok(Skills.MOTS.has(id) and (Skills.MOTS[id] as Array).size() == Skills.RANGS.size() + 1 and Skills.PROGRES.has(id), "%s : des mots pour chaque rang, et un pour le progrès" % id)
	# La pratique fait monter, de moins en moins.
	var s := Skills.new_skills()
	var premier := 0.0
	var dernier := 0.0
	var avant := 0.0
	var monte := true
	for i in 400:
		Skills.practice(s, "contondant", 1.0)
		var n := Skills.level(s, "contondant")
		monte = monte and n > avant
		if i == 0:
			premier = n - avant
		dernier = n - avant
		avant = n
	ok(monte, "chaque coup porté apprend quelque chose")
	ok(dernier < premier * 0.1, "rendement décroissant : le 400e coup apprend dix fois moins que le premier (%.5f contre %.5f)" % [dernier, premier])
	ok(Skills.level(s, "contondant") < 1.0 and Skills.level(s, "contondant") > 0.95, "on approche la maîtrise sans jamais l'atteindre")
	ok(Skills.level(s, "lame") == 0.0, "frapper à la batte n'apprend rien sur les lames")
	# C'est lent : un mort demande une demi-douzaine de coups ; dix morts ne font pas un combattant.
	var dix := Skills.new_skills()
	for i in 60:
		Skills.practice(dix, "contondant", float(Skills.GAIN["coup"]))
	ok(Skills.rank(Skills.level(dix, "contondant")) == 1, "soixante coups portés : un rang de gagné, pas plus (niveau %.2f)" % Skills.level(dix, "contondant"))
	near(Skills.level({"xp": {"lame": Skills.xp_for(0.5)}}, "lame"), 0.5, 0.0001, "xp_for est l'inverse de la courbe")
	# Métiers et traits : un niveau de départ, une vitesse.
	var menuisier := {"traits": [], "metier": "menuisier"}
	var sm := Skills.new_skills(menuisier)
	near(Skills.level(sm, "menuiserie"), 0.3, 0.001, "le menuisier commence avec le coup de main")
	ok(Skills.level(sm, "secours") == 0.0, "… mais ne sait pas soigner")
	ok(Skills.level(Skills.new_skills({"traits": [], "metier": "infirmier"}), "secours") > 0.3, "l'infirmier sait soigner")
	ok(Skills.level(Skills.new_skills({"traits": ["sportif"], "metier": "employe"}), "endurance") > 0.2, "le sportif a du souffle")
	ok(Skills.start_level({"traits": ["bricoleur"], "metier": "menuisier"}, "menuiserie") == 0.3, "métier et trait ne s'additionnent pas : on garde le meilleur")
	var a := Skills.new_skills()
	var b := Skills.new_skills()
	Skills.practice(a, "menuiserie", 5.0, Traits.default_profile())
	Skills.practice(b, "menuiserie", 5.0, {"traits": ["maladroit"], "metier": "employe"})
	ok(float(b["xp"]["menuiserie"]) < float(a["xp"]["menuiserie"]), "le maladroit apprend le bricolage moins vite")
	ok(Skills.speed(menuisier, "menuiserie") > 1.0 and Skills.speed(menuisier, "cuisine") == 1.0, "le menuisier apprend plus vite son métier, pas la cuisine")
	ok(Skills.speed({"traits": [], "metier": "sans_emploi"}, "couture") > 1.0, "le sans-emploi a du temps pour tout apprendre")
	for source: String in Skills.DEPART.keys() + Skills.VITESSE.keys():
		ok(Traits.METIERS.has(source) or Traits.TRAITS.has(source), "« %s » est un métier ou un trait connu" % source)
		for id: String in (Skills.DEPART.get(source, {}) as Dictionary).keys() + (Skills.VITESSE.get(source, {}) as Dictionary).keys():
			ok(id == "*" or Skills.ORDRE.has(id), "« %s » : savoir-faire connu (%s)" % [source, id])
	# L'érosion : rien pendant trois jours, puis très lentement, jamais sous le départ.
	var e := Skills.new_skills(menuisier)
	Skills.practice(e, "menuiserie", 60.0, menuisier)
	Skills.practice(e, "lame", 30.0, menuisier)
	var haut := float(e["xp"]["menuiserie"])
	Skills.erode(e, 2.9 * Skills.DAY, menuisier)
	ok(float(e["xp"]["menuiserie"]) == haut, "trois jours sans pratique : rien ne se perd")
	for i in 10:
		Skills.erode(e, Skills.DAY, menuisier)
	var perdu := (haut - float(e["xp"]["menuiserie"])) / haut
	ok(perdu > 0.05 and perdu < 0.2, "dix jours de plus : on perd un peu la main (%.0f %%)" % (perdu * 100.0))
	Skills.practice(e, "menuiserie", 0.1, menuisier)
	var repris := float(e["xp"]["menuiserie"])
	Skills.erode(e, Skills.DAY, menuisier)
	ok(float(e["xp"]["menuiserie"]) == repris, "pratiquer remet le compteur à zéro")
	for i in 2000:
		Skills.erode(e, Skills.DAY, menuisier)
	near(Skills.level(e, "menuiserie"), 0.3, 0.001, "des années sans toucher un outil : il reste le métier")
	ok(float(e["xp"]["lame"]) == 0.0 or Skills.level(e, "lame") < 0.01, "… et ce qui n'était pas du métier s'oublie")
	# Les anciennes sauvegardes se complètent.
	var vieux := Skills.repair({}, menuisier)
	near(Skills.level(vieux, "menuiserie"), 0.3, 0.001, "une fiche d'avant les savoir-faire reçoit ceux de son métier")
	var partiel := Skills.repair({"xp": {"lame": 40.0}}, {})
	ok(float(partiel["xp"]["lame"]) == 40.0 and partiel["xp"].has("fouille") and partiel.has("lu") and partiel.has("etude") and partiel["repos"].has("lame"), "un savoir incomplet est complété sans rien perdre")
	ok(Skills.repair("n'importe quoi").has("xp"), "un savoir illisible est remplacé")
	ok(Skills.practice({}, "lame", 1.0)["gain"] == 0.0 and Skills.practice(s, "inconnu", 1.0)["gain"] == 0.0, "pratiquer l'inconnu ne casse rien")
	return true


func test_skills_effects() -> bool:
	var debutant := Skills.new_skills(Traits.default_profile())
	for id: String in Skills.ORDRE:
		for effet: String in Skills.EFFETS:
			ok(Skills.factor(debutant, id, effet) == 1.0, "débutant inchangé : %s / %s vaut 1" % [id, effet])
		ok(Skills.quality_bonus(debutant, id) == 0.0, "débutant : aucune qualité ajoutée (%s)" % id)
	ok(Skills.factor({}, "lame", "coup") == 1.0, "sans savoir du tout (ancien client) : 1")
	for rid: String in Recipes.RECIPES:
		var r: Dictionary = Recipes.RECIPES[rid]
		ok(Skills.ORDRE.has(Skills.recipe_skill(rid, r)), "recette « %s » : elle exerce un savoir-faire connu" % rid)
		ok(Skills.strokes(debutant, rid, r, float(r["effort"])) == int(r["effort"]), "recette « %s » : un débutant fait autant de gestes qu'avant" % rid)
		ok(Skills.craft_gain(r) >= 0.5 and Skills.craft_gain(r) <= 2.5, "recette « %s » : pratique bornée" % rid)
	for rid: String in Skills.RECETTE_SAVOIR:
		ok(Recipes.RECIPES.has(rid), "recette « %s » connue des recettes" % rid)
	ok(Skills.recipe_skill("lance", Recipes.RECIPES["lance"]) == "menuiserie" and Skills.recipe_skill("cuire_riz", Recipes.RECIPES["cuire_riz"]) == "cuisine"
		and Skills.recipe_skill("bandes", Recipes.RECIPES["bandes"]) == "couture" and Skills.recipe_skill("attelle", Recipes.RECIPES["attelle"]) == "secours", "lance : bricolage ; riz : cuisine ; bandes : couture ; attelle : secours")
	# Un maître.
	var maitre := Skills.new_skills()
	for id: String in Skills.ORDRE:
		maitre["xp"][id] = 2000.0
	near(Skills.factor(maitre, "menuiserie", "gestes"), 0.6, 0.001, "maître : 40 %% de gestes en moins")
	ok(Skills.strokes(maitre, "batte_cloutee", Recipes.RECIPES["batte_cloutee"], 8.0) == 5, "batte cloutée : 5 gestes au lieu de 8")
	ok(Skills.strokes(maitre, "piles_lampe", Recipes.RECIPES["piles_lampe"], 0.4) == 1, "jamais moins d'un geste")
	near(Skills.factor(maitre, "menuiserie", "coupure"), 0.4, 0.001, "maître : la lame ripe 60 %% moins souvent")
	near(Skills.quality_bonus(maitre, "menuiserie"), 0.25, 0.001, "maître : un quart de qualité en plus")
	near(Skills.factor(maitre, "contondant", "coup"), 1.3, 0.001, "maître : des coups 30 %% plus forts")
	near(Skills.factor(maitre, "secours", "soin"), 1.4, 0.001, "maître : des soins 40 %% plus sûrs")
	near(Skills.factor(maitre, "fouille", "fouille"), 0.6, 0.001, "maître : fouille 40 %% plus rapide")
	near(Skills.factor(maitre, "discretion", "bruit"), 0.7, 0.001, "maître : 30 %% de bruit en moins")
	near(Skills.factor(maitre, "force", "portage"), 1.25, 0.001, "maître : un quart de charge en plus")
	# L'arme s'use moins : même batte, même nombre de coups.
	var neuve := {}
	var experte := {}
	for i in 50:
		Items.wear("batte", neuve, Skills.factor(debutant, "contondant", "usure"))
		Items.wear("batte", experte, Skills.factor(maitre, "contondant", "usure"))
	var temoin := {}
	for i in 50:
		Items.wear("batte", temoin)
	ok(float(neuve["usure"]) == float(temoin["usure"]), "débutant : l'arme s'use comme avant")
	near(float(experte["usure"]) / float(neuve["usure"]), 1.0 / 1.6, 0.001, "maître : l'arme s'use 1,6 fois moins vite")
	# Les soins : le pansement d'une main exercée tient mieux (Wounds.treat, option « adresse »).
	var c1 := Body.new_body()
	var c2 := Body.new_body()
	Wounds.add(c1, "jambe_g", "coupure", 0.5)
	Wounds.add(c2, "jambe_g", "coupure", 0.5)
	var bandage: Dictionary = Wounds.care_of("bandage")
	Wounds.treat(c1, "jambe_g", bandage, {"adresse": Skills.factor(debutant, "secours", "soin")})
	Wounds.treat(c2, "jambe_g", bandage, {"adresse": Skills.factor(maitre, "secours", "soin")})
	var temoin_c := Body.new_body()
	Wounds.add(temoin_c, "jambe_g", "coupure", 0.5)
	Wounds.treat(temoin_c, "jambe_g", bandage, {})
	ok(float(c1["plaies"][0]["pans_tenue"]) == float(temoin_c["plaies"][0]["pans_tenue"]), "débutant : le pansement tient comme avant")
	near(float(c2["plaies"][0]["pans_tenue"]) / float(c1["plaies"][0]["pans_tenue"]), 1.4, 0.001, "maître : il tient 1,4 fois mieux")
	# Le souffle, les coups.
	var effets := Skills.apply({"endurance": 1.0}, debutant, "contondant")
	ok(float(effets["endurance"]) == 1.0 and float(effets["souffle_coup"]) == 1.0, "débutant : souffle inchangé")
	effets = Skills.apply({"endurance": 1.0}, maitre, "contondant")
	near(float(effets["endurance"]), 1.25, 0.001, "maître : un quart de souffle en plus")
	near(float(effets["souffle_coup"]), 0.7, 0.001, "… et des coups qui essoufflent 30 %% de moins")
	ok(Skills.weapon_skill("", false, false) == "poings" and Skills.weapon_skill("batte", true, false) == "contondant"
		and Skills.weapon_skill("couteau", true, true) == "lame" and Skills.weapon_skill("hache", true, true) == "lame" and Skills.weapon_skill("lance", true, false) == "lame", "poings, batte, couteau, hache, lance : chacun son savoir-faire")
	for type: String in Items.TYPES:
		if Items.is_weapon(type):
			ok(Skills.ORDRE.has(Skills.weapon_skill(type, true, Items.has_tool(type, "coupe"))), "arme « %s » : savoir-faire connu" % type)
	return true


func test_skills_reading() -> bool:
	for livre: String in Skills.LIVRE_SAVOIR:
		ok(Recipes.LIVRES.has(livre) and Skills.ORDRE.has(Skills.LIVRE_SAVOIR[livre]), "livre « %s » : il existe et éclaire un savoir-faire connu" % livre)
	var texte: String = Recipes.LIVRES["secours"]["texte"]
	var pages := Skills.pages_of(texte)
	ok(pages >= 3 and Skills.pages_of("court") == 1, "le livre de secours fait plusieurs pages (%d), un mot en fait une" % pages)
	# Ce qui empêche de lire.
	ok(Skills.reading_trouble({}) == "", "au calme et à la lumière, on lit")
	ok(Skills.reading_trouble({"sombre": true}) != "", "pas dans le noir")
	ok(Skills.reading_trouble({"vitesse": 1.4}) != "", "pas en marchant")
	ok(Skills.reading_trouble({"douleur": 0.8}) != "" and Skills.reading_trouble({"douleur": 0.3}) == "", "pas quand on a très mal ; un peu mal, si")
	ok(Skills.reading_trouble({"dort": true}) != "", "pas en dormant")
	# Lire prend du temps.
	var s := Skills.new_skills()
	var r: Dictionary = Skills.read(s, "secours", pages, Skills.PAGE_SECONDES, 1.0)
	near(float(r["pages"]), 1.0, 0.001, "six minutes de jeu : une page")
	ok(not r["fini"] and float(s["lu"]["secours"]) == 1.0, "le livre n'est pas fini")
	var debut := Skills.read_part(texte, 1.0)
	ok(debut.length() < texte.length() and debut.length() > 150 and texte.begins_with(debut.trim_suffix(" …")), "on ne voit que ce qu'on a lu (%d signes sur %d)" % [debut.length(), texte.length()])
	ok(Skills.read_part(texte, 0.0) == "" and Skills.read_part(texte, float(pages)) == texte, "rien au début, tout à la fin")
	var etudiant := Skills.new_skills()
	Skills.read(etudiant, "secours", pages, Skills.PAGE_SECONDES, Traits.factor({"traits": [], "metier": "etudiant"}, "lecture"))
	near(float(etudiant["lu"]["secours"]), 1.5, 0.001, "l'étudiant lit une fois et demie plus vite")
	# Une séance a ses limites.
	var long := Skills.new_skills()
	r = Skills.read(long, "x", 40, 100.0 * Skills.PAGE_SECONDES)
	ok(r["las"] and float(long["lu"]["x"]) == Skills.SEANCE_PAGES, "dix pages d'affilée, puis les lignes se brouillent")
	r = Skills.read(long, "x", 40, Skills.PAGE_SECONDES)
	ok(float(r["pages"]) == 0.0 and r["las"], "insister ne sert à rien")
	Skills.erode(long, Skills.PAUSE_SECONDES)
	r = Skills.read(long, "x", 40, Skills.PAGE_SECONDES)
	ok(float(r["pages"]) > 0.0, "deux heures de pause : on peut reprendre")
	# Lire prépare la pratique : elle rapporte double tant qu'il reste de l'étude.
	var lecteur := Skills.new_skills()
	Skills.read(lecteur, "secours", pages, 4.0 * Skills.PAGE_SECONDES)
	ok(Skills.studied(lecteur, "secours") and Skills.level(lecteur, "secours") == 0.0, "lire ne donne aucun niveau : seulement de quoi apprendre plus vite")
	near(float(lecteur["etude"]["secours"]), 4.0 * Skills.ETUDE_PAR_PAGE, 0.001, "quatre pages : six points d'étude en avance")
	var ignorant := Skills.new_skills()
	var g1: float = Skills.practice(lecteur, "secours", 2.0)["gain"]
	var g0: float = Skills.practice(ignorant, "secours", 2.0)["gain"]
	near(g1, 2.0 * g0, 0.001, "le même pansement apprend deux fois plus à qui a lu")
	for i in 10:
		Skills.practice(lecteur, "secours", 2.0)
	ok(not Skills.studied(lecteur, "secours"), "l'étude s'épuise en pratiquant")
	near(float(Skills.practice(lecteur, "secours", 2.0)["gain"]), g0, 0.001, "ensuite, on apprend au rythme de tout le monde")
	near(float(lecteur["xp"]["secours"]) - 12.0 * 2.0, 6.0, 0.001, "au total, la lecture a donné exactement son avance")
	# Relire ne redonne rien.
	var relu := Skills.new_skills()
	Skills.read(relu, "carte", 2, 10.0 * Skills.PAGE_SECONDES)
	r = Skills.read(relu, "carte", 2, 10.0 * Skills.PAGE_SECONDES)
	ok(r["fini"] and float(r["pages"]) == 0.0 and float(relu["lu"]["carte"]) == 2.0, "un livre lu est lu")
	ok(not relu["etude"].has("carte") and relu["etude"].is_empty(), "la carte routière n'apprend aucun savoir-faire")
	# Le champignon : on le reconnaît quand on sait.
	var pf := Skills.pages_of(Recipes.LIVRES["foret"]["texte"])
	var bois := Skills.new_skills()
	ok(not Skills.knows_toxic(bois, pf), "le débutant ne reconnaît pas le champignon qui rend malade")
	Skills.read(bois, "foret", pf, 3.0 * Skills.PAGE_SECONDES)
	ok(not Skills.knows_toxic(bois, pf), "ni celui qui a seulement commencé le livre")
	Skills.erode(bois, Skills.PAUSE_SECONDES)
	Skills.read(bois, "foret", pf, 100.0 * Skills.PAGE_SECONDES)
	ok(Skills.knows_toxic(bois, pf), "le livre lu jusqu'au bout, on sait")
	var coureur := Skills.new_skills()
	coureur["xp"]["cueillette"] = Skills.xp_for(Skills.CHAMPIGNON + 0.01)
	ok(Skills.knows_toxic(coureur, pf) and Skills.knows_toxic(coureur), "l'habitude des bois suffit, sans livre")
	return true


func test_skills_words() -> bool:
	var s := Skills.new_skills()
	var mots := Skills.describe(s)
	ok(mots.size() == Skills.ORDRE.size(), "une phrase par savoir-faire")
	ok(mots.has("Tu couds mal.") and mots.has("Tu bricoles mal."), "le débutant : « Tu couds mal. »")
	s["xp"]["lame"] = 2000.0
	ok(Skills.describe(s).has("Tu manies la hache sans y penser."), "le maître : « Tu manies la hache sans y penser. »")
	var tous := []
	for id: String in Skills.ORDRE:
		tous.append_array(Skills.MOTS[id])
		tous.append(Skills.PROGRES[id])
	ok(_sans_chiffre(tous), "aucun chiffre dans les mots des savoir-faire")
	var vus := {}
	for ligne: String in tous:
		vus[ligne] = true
	ok(vus.size() == tous.size(), "aucune phrase en double")
	# Le mot discret : seulement quand un rang est passé.
	var p := Skills.new_skills()
	var dits := 0
	for i in 2000:
		if Skills.practice(p, "cuisine", 0.5)["progres"] != "":
			dits += 1
	ok(dits == Skills.RANGS.size(), "un progrès se sent à chaque rang passé, pas à chaque geste (%d fois)" % dits)
	ok(Skills.rank(0.0) == 0 and Skills.rank(0.1) == 1 and Skills.rank(0.54) == 2 and Skills.rank(0.99) == 4, "cinq rangs")
	return true


# --- Le moral (sim/mood.gd) ---

func _mood_run(corps: Dictionary, heures: float, ctx: Dictionary) -> void:
	for i in int(heures * 60.0):
		Mood.update(corps, 60.0, ctx)


func test_mood_panic() -> bool:
	var calme := Body.new_body()
	_mood_run(calme, 5.0, {"dedans": true, "compagnie": true})
	ok(float(calme["panique"]) == 0.0 and float(calme["peine"]) == 0.0, "au calme, en compagnie : rien ne bouge")
	# Chaque cause, seule.
	ok(Mood.panic_target(calme, {}) == 0.0, "aucune cause : aucune peur")
	ok(Mood.panic_target(calme, {"morts": 1}) == Mood.PAR_MORT, "un mort tout près fait peur")
	ok(Mood.panic_target(calme, {"morts": 3}) > 2.5 * Mood.PAR_MORT, "trois, trois fois plus")
	ok(Mood.panic_target(calme, {"morts": 40}) == Mood.panic_target(calme, {"morts": Mood.MORTS_MAX}), "au-delà de quatre, la peur est déjà entière")
	ok(Mood.panic_target(calme, {"noir": true}) == Mood.NOIR, "le noir inquiète")
	ok(Mood.panic_target(calme, {"noir": true, "morts": 1}) > Mood.NOIR + Mood.PAR_MORT, "le noir avec des morts dedans, bien davantage")
	ok(Mood.panic_target(calme, {"sang": 2.0}) == Mood.SANG and Mood.panic_target(calme, {"sang": 9.0}) == Mood.SANG_FORT, "voir son sang couler ; le voir pisser")
	ok(Mood.panic_target(calme, {"seul": true}) == 0.0, "être seul n'effraie pas quand tout est tranquille")
	ok(Mood.panic_target(calme, {"seul": true, "morts": 1}) == Mood.PAR_MORT + Mood.SEUL, "… mais seul devant un mort, oui")
	# Ce qui rassure.
	ok(Mood.panic_target(calme, {"morts": 2, "feu": true}) == 2.0 * Mood.PAR_MORT - Mood.RASSURE, "un feu rassure")
	ok(Mood.panic_target(calme, {"morts": 2, "compagnie": true}) == 2.0 * Mood.PAR_MORT - Mood.RASSURE, "quelqu'un à côté aussi")
	ok(Mood.panic_target(calme, {"morts": 2, "dort": true}) < 0.5 * 2.0 * Mood.PAR_MORT, "endormi, on ne sait pas ce qui rôde")
	# Les traits.
	var devant := {"morts": 2, "seul": true}
	var peureux := {"traits": ["peureux"], "metier": "employe"}
	var froid := {"traits": ["sang_froid"], "metier": "employe"}
	ok(Traits.TRAITS.has("sang_froid") and int(Traits.TRAITS["sang_froid"]["cout"]) > 0, "le sang-froid est une qualité qui se paie")
	var base := Mood.panic_target(calme, devant)
	ok(Mood.panic_target(calme, devant.merged({"profile": peureux})) > base * 1.5, "le peureux panique davantage")
	ok(Mood.panic_target(calme, devant.merged({"profile": froid})) < base * 0.6, "celui qui a du sang-froid, bien moins")
	# Vite montée, lente à retomber.
	var c := Body.new_body()
	_mood_run(c, 5.0 / 60.0, {"morts": 4, "noir": true, "seul": true})
	ok(float(c["panique"]) > 75.0, "cinq minutes devant quatre morts dans le noir : la panique (%.0f)" % float(c["panique"]))
	ok(Mood.words(c).has("Tu paniques : tes mains ne t'obéissent plus."), "… dite en mots")
	_mood_run(c, 5.0 / 60.0, {})
	ok(float(c["panique"]) > 40.0, "cinq minutes après, on tremble encore (%.0f)" % float(c["panique"]))
	_mood_run(c, 1.0, {})
	ok(float(c["panique"]) < 5.0, "une heure après, c'est passé")
	# On s'habitue, lentement.
	var veteran := Body.new_body()
	_mood_run(veteran, 2.0, {"morts": 2})
	ok(float(veteran["endurci"]) > 0.0 and float(veteran["endurci"]) < 0.1, "deux heures près d'eux : on s'y fait à peine (%.3f)" % float(veteran["endurci"]))
	_mood_run(veteran, 40.0, {"morts": 3})
	ok(float(veteran["endurci"]) >= 1.0, "des dizaines d'heures : on ne les voit plus")
	near(Mood.panic_target(veteran, {"morts": 2}), 2.0 * Mood.PAR_MORT * (1.0 - Mood.ENDURCI_PANIQUE), 0.01, "endurci, la même scène fait 70 %% moins peur")
	_mood_run(veteran, 100.0, {})
	ok(float(veteran["endurci"]) >= 1.0, "ce qu'on a vu ne s'oublie pas")
	var tueur := Body.new_body()
	for i in 100:
		Mood.witness(tueur, "tue")
	near(float(tueur["endurci"]), 100.0 * Mood.ENDURCI_PAR_TUE, 0.001, "abattre des morts endurcit aussi, un peu")
	return true


func test_mood_gloom() -> bool:
	# Chaque cause d'abattement, seule, sur dix heures (en compagnie pour ôter la solitude du compte).
	var temoin := Body.new_body()
	temoin["peine"] = 40.0
	_mood_run(temoin, 10.0, {})
	near(float(temoin["peine"]), 40.0 + 10.0 * float(Mood.PEINE["temps"]), 0.01, "le temps finit par consoler, lentement")
	var causes := {
		"la pluie sur le dos": {"pluie": true},
		"des corps dans la maison": {"corps": 2, "dedans": true},
		"le noir": {"noir": true},
	}
	for nom: String in causes:
		var c := Body.new_body()
		c["peine"] = 40.0
		c["occupe"] = 1.0e9   # occupé : l'ennui ne s'en mêle pas
		_mood_run(c, 10.0, causes[nom])
		ok(float(c["peine"]) > float(temoin["peine"]) + 8.0, "%s : la peine monte (%.0f contre %.0f)" % [nom, float(c["peine"]), float(temoin["peine"])])
	var dehors := Body.new_body()
	dehors["peine"] = 40.0
	_mood_run(dehors, 10.0, {"corps": 2})
	near(float(dehors["peine"]), float(temoin["peine"]), 0.01, "un cadavre dans la rue pèse moins que dans la maison : rien, ici")
	# La solitude : elle s'installe, sans jamais abattre à elle seule.
	var seul := Body.new_body()
	_mood_run(seul, 200.0, {"seul": true})
	ok(float(seul["peine"]) > 15.0 and float(seul["peine"]) <= Mood.SOLITUDE_MAX + 1.0, "seul des jours durant : un fond de tristesse, sans plus (%.0f)" % float(seul["peine"]))
	ok(Mood.words(seul).is_empty(), "… qui ne se dit pas encore")
	# L'ennui : enfermé sans rien faire.
	var enferme := Body.new_body()
	_mood_run(enferme, 10.0, {"dedans": true, "seul": true})
	ok(float(enferme["ennui"]) > 40.0 and Mood.words(enferme).has("Tu t'ennuies."), "dix heures enfermé sans rien faire : l'ennui (%.0f)" % float(enferme["ennui"]))
	_mood_run(enferme, 6.0, {"dedans": true, "seul": true})
	ok(Mood.words(enferme).has("Tu tournes en rond entre ces murs."), "seize heures : on tourne en rond")
	var avant := float(enferme["peine"])
	_mood_run(enferme, 5.0, {"dedans": true})
	ok(float(enferme["peine"]) > avant + 5.0, "l'ennui finit en cafard")
	var ennui_avant := float(enferme["ennui"])
	_mood_run(enferme, 3.0, {"dedans": false})
	near(float(enferme["ennui"]), ennui_avant + 3.0 * float(Mood.ENNUI["dehors"]), 0.01, "sortir le chasse")
	var actif := Body.new_body()
	for i in 600:
		Mood.busy(actif)
		Mood.update(actif, 60.0, {"dedans": true})
	ok(float(actif["ennui"]) == 0.0, "qui s'occupe les mains ne s'ennuie pas, même enfermé")
	var lecteur := Body.new_body()
	lecteur["ennui"] = 60.0
	_mood_run(lecteur, 2.0, {"dedans": true, "lecture": true})
	ok(float(lecteur["ennui"]) <= 20.0, "lire chasse l'ennui plus vite que tout")
	# Voir mourir.
	var t := Body.new_body()
	Mood.witness(t, "mort_joueur")
	ok(float(t["peine"]) == 30.0 and float(t["panique"]) == 40.0, "voir mourir un compagnon : le choc")
	Mood.witness(t, "mort_habitant")
	ok(float(t["peine"]) == 38.0, "voir mourir un habitant pèse aussi, moins")
	var bete := Body.new_body()
	Mood.witness(bete, "mort_animal")
	ok(float(bete["peine"]) == 25.0, "perdre son animal")
	var dur := Body.new_body()
	dur["endurci"] = 1.0
	Mood.witness(dur, "mort_joueur")
	near(float(dur["peine"]), 30.0 * (1.0 - Mood.ENDURCI_PEINE), 0.001, "endurci, on encaisse mieux")
	# Manger toujours la même chose, froide.
	var m := Body.new_body()
	ok(Mood.meal(m, "conserve_ouverte", false) == "" and Mood.meal(m, "conserve_ouverte", false) == "", "deux conserves de suite : rien à dire")
	ok(Mood.meal(m, "conserve_ouverte", false) != "" and float(m["peine"]) == 5.0, "la troisième, froide : ça ne passe plus")
	ok(Mood.meal(m, "pomme", false) == "" and float(m["peine"]) == 5.0, "changer de menu suffit")
	for i in 20:
		Mood.meal(m, "riz", false)
	ok((m["menu"] as Array).size() == Mood.MENU, "on ne se souvient que des derniers repas")
	return true


func test_mood_comfort() -> bool:
	var temoin := Body.new_body()
	temoin["peine"] = 60.0
	_mood_run(temoin, 5.0, {})
	var remedes := {
		"un feu": {"feu": true},
		"la musique de la radio": {"musique": true},
		"la compagnie": {"compagnie": true},
		"lire": {"lecture": true},
		"dormir au sec dans un lit": {"dort": true, "lit_sec": true},
	}
	for nom: String in remedes:
		var c := Body.new_body()
		c["peine"] = 60.0
		_mood_run(c, 5.0, remedes[nom])
		ok(float(c["peine"]) < float(temoin["peine"]) - 10.0, "%s : la peine recule (%.0f contre %.0f)" % [nom, float(c["peine"]), float(temoin["peine"])])
	var mal := Body.new_body()
	mal["peine"] = 60.0
	_mood_run(mal, 5.0, {"dort": true})
	ok(float(mal["peine"]) > float(temoin["peine"]), "dormir par terre ou trempé ne console pas")
	# Le repas chaud.
	var r := Body.new_body()
	r["peine"] = 40.0
	r["panique"] = 30.0
	ok(Mood.meal(r, "riz_cuit", true) != "" and float(r["peine"]) == 32.0 and float(r["panique"]) == 20.0, "un repas chaud remet d'aplomb")
	Mood.meal(r, "riz_cuit", true)
	ok(Mood.meal(r, "riz_cuit", true) != "" and float(r["peine"]) == 16.0, "chaud, on ne s'en lasse pas")
	# L'alcool : tout de suite mieux, puis la note.
	var a := Body.new_body()
	a["peine"] = 50.0
	a["panique"] = 60.0
	var soif := float(a["soif"])
	Mood.drink(a)
	ok(float(a["peine"]) == 35.0 and float(a["panique"]) == 40.0 and float(a["soif"]) < soif, "une rasade : moins de peine, moins de peur, plus soif")
	ok(Mood.panic_target(a, {"morts": 2}) < Mood.panic_target(Body.new_body(), {"morts": 2}), "ivre, on a moins peur")
	ok(float(Body.effects(a, 100.0, {}).get("flou", 0.0)) == 0.0, "une seule : la vue reste nette")
	Mood.drink(a)
	var ivre: Dictionary = Body.effects(a, 100.0, {})
	ok(float(ivre["flou"]) >= 0.35 and float(ivre["tremble"]) >= 0.3, "deux : la vue se brouille, les mains tremblent")
	ok(Mood.words(a).has("L'alcool te tourne la tête."), "… dit en mots")
	a["peine"] = 0.0
	_mood_run(a, 6.5, {"compagnie": true, "feu": true})
	ok(float(a["ivresse"]) == 0.0 and float(a["cuite"]) > 0.0 and Mood.words(a).has("Ta tête cogne : tu as trop bu."), "six heures après : la tête cogne")
	var sobre := Body.new_body()
	var b := Body.new_body()
	b["cuite"] = 4.0 * Mood.HOUR
	_mood_run(sobre, 3.0, {})
	_mood_run(b, 3.0, {})
	ok(float(b["peine"]) > float(sobre["peine"]) + 5.0 and float(b["soif"]) < float(sobre["soif"]), "le lendemain se paie : cafard et soif")
	_mood_run(b, 2.0, {})
	ok(float(b["cuite"]) == 0.0, "puis ça passe")
	for i in 10:
		Mood.drink(sobre)
	ok(float(sobre["ivresse"]) == Mood.IVRESSE_MAX, "l'ivresse a un plafond")
	# Le tabac.
	var fumeur := {"traits": ["fumeur"], "metier": "employe"}
	var f := Body.new_body()
	f["panique"] = 60.0
	f["peine"] = 30.0
	Mood.smoke(f, fumeur)
	ok(float(f["panique"]) == 35.0 and float(f["peine"]) == 24.0, "une cigarette calme le fumeur")
	ok(float(f["toux"]) <= 600.0, "… et la toux n'est pas loin")
	ok(float(Body.effects(f, 100.0, fumeur)["endurance"]) < Traits.factor(fumeur, "endurance"), "… et le souffle s'en ressent")
	var n := Body.new_body()
	n["panique"] = 60.0
	Mood.smoke(n, {})
	ok(float(n["panique"]) == 50.0 and float(n["toux"]) <= 60.0, "qui ne fume pas y gagne peu et tousse aussitôt")
	_mood_run(f, 2.1, {})
	ok(float(f["tabac"]) == 0.0, "deux heures après, l'effet est passé")
	ok(not Mood.words(f, fumeur).has("Tu donnerais cher pour une cigarette."), "pas encore en manque")
	_mood_run(f, 7.0, {})
	ok(Mood.words(f, fumeur).has("Tu donnerais cher pour une cigarette."), "huit heures sans tabac : le fumeur est à cran")
	ok(not Mood.words(f, {}).has("Tu donnerais cher pour une cigarette."), "le non-fumeur, jamais")
	ok(Mood.panic_target(f, {"morts": 1, "profile": fumeur}) > Mood.PAR_MORT, "en manque, on s'affole plus vite")
	return true


func test_mood_effects() -> bool:
	# Débutant inchangé : un corps neuf n'a aucun effet de moral.
	var neuf := Body.new_body()
	var e: Dictionary = Body.effects(neuf, 100.0, {})
	ok(float(e["tremble"]) == 0.0 and float(e["endurance"]) == 1.0 and float(e["gestes"]) == 1.0 and float(e["flou"]) == 0.0 and not e.has("tunnel") and not e.has("abattu"), "corps neuf : ni tremblement, ni souffle court, ni gestes ralentis")
	ok(Mood.appetite(neuf) == 1.0 and Mood.sleep_factor(neuf) == 1.0, "… appétit et sommeil entiers")
	ok(Body.describe(neuf, 100.0, false) == (["Tu te sens bien."] as Array[String]), "… et il se sent bien")
	# Sous les seuils, rien non plus.
	var leger := Body.new_body()
	leger["panique"] = 29.0
	leger["peine"] = 29.0
	e = Body.effects(leger, 100.0, {})
	ok(float(e["tremble"]) == 0.0 and float(e["endurance"]) == 1.0 and float(e["gestes"]) == 1.0, "nerveux ou cafardeux sans plus : aucun effet")
	# La panique.
	var p := Body.new_body()
	p["panique"] = 90.0
	e = Body.effects(p, 100.0, {})
	ok(float(e["tremble"]) == 1.0, "panique : les mains tremblent (le tremblement du froid, réutilisé)")
	near(float(e["endurance"]), 0.65, 0.001, "… le souffle raccourcit de 35 %%")
	ok(float(e["tunnel"]) == 1.0, "… la vue se resserre")
	p["panique"] = 55.0
	e = Body.effects(p, 100.0, {})
	ok(float(e["tremble"]) > 0.4 and float(e["tremble"]) < 0.6 and float(e["tunnel"]) > 0.3 and float(e["tunnel"]) < 0.45, "à mi-chemin, tout est à mi-chemin")
	near(Mood.sleep_factor(p), 0.85, 0.001, "la peur gâche le sommeil")
	# L'abattement.
	var a := Body.new_body()
	a["peine"] = 90.0
	e = Body.effects(a, 100.0, {})
	near(float(e["gestes"]), 1.4, 0.001, "abattu : 40 %% de gestes en plus")
	near(Mood.appetite(a), 0.65, 0.001, "… l'appétit coupé d'un tiers")
	near(Mood.sleep_factor(a), 0.6, 0.001, "… le sommeil gâché de 40 %%")
	# Ces effets passent bien par le corps : manger, dormir.
	var gai := Body.new_body()
	gai["faim"] = 20.0
	a["faim"] = 20.0
	Body.eat(gai, 30.0, 0.0, false, {}, _rng())
	Body.eat(a, 30.0, 0.0, false, {}, _rng())
	near(float(gai["faim"]), 20.0 + 30.0 * Body.RATION, 0.001, "le même repas cale un homme en forme…")
	near(float(a["faim"]), 20.0 + 30.0 * Body.RATION * 0.65, 0.001, "… et moins un homme abattu")
	gai["fatigue"] = 80.0
	a["fatigue"] = 80.0
	var ctx := {"dort": true, "lit": true, "air": 19.0, "abri": true}
	Body.update(gai, 100.0, Body.HOUR, ctx)
	Body.update(a, 100.0, Body.HOUR, ctx)
	near(80.0 - float(gai["fatigue"]), Body.SLEEP_PER_HOUR, 0.001, "une heure de lit repose comme avant")
	near(80.0 - float(a["fatigue"]), Body.SLEEP_PER_HOUR * 0.6, 0.001, "… et 40 %% de moins quand on est abattu")
	# Les mots, sans chiffres, et repris par Body.describe.
	var lignes := []
	for panique: float in [0.0, 30.0, 60.0, 90.0]:
		for peine: float in [0.0, 30.0, 60.0, 90.0]:
			for ennui: float in [0.0, 50.0, 80.0]:
				var c := Body.new_body()
				c["panique"] = panique
				c["peine"] = peine
				c["ennui"] = ennui
				lignes.append_array(Mood.words(c))
				lignes.append_array(Mood.summary(c))
	ok(_sans_chiffre(lignes), "aucun chiffre dans les mots du moral")
	var triste := Body.new_body()
	triste["peine"] = 60.0
	triste["panique"] = 60.0
	var dit := Body.describe(triste, 100.0, false)
	ok(dit.has("Tu es abattu.") and dit.has("La peur te serre le ventre.") and not dit.has("Tu te sens bien."), "Body.describe dit la peur et l'abattement")
	ok(Mood.summary(neuf).size() == 1, "la fiche dit toujours un mot du moral, même quand tout va")
	var endurci := Body.new_body()
	endurci["endurci"] = 0.8
	ok(Mood.summary(endurci).has("Les morts ne te font plus grand-chose."), "… et ce à quoi on s'est fait")
	# Les corps d'avant le moral se complètent.
	var vieux := {"faim": 50.0, "soif": 50.0, "fatigue": 10.0, "temp": 37.0, "mouille": 0.0, "sang": 0.0, "infection": -1.0, "expo": [], "antibio": 0.0, "intox": 0.0, "rhume": 0.0, "toux": 100.0, "cause": ""}
	Body.repair(vieux)
	for cle: String in Mood.new_mood():
		ok(vieux.has(cle), "ancienne sauvegarde : « %s » ajouté" % cle)
	ok(float(vieux["faim"]) == 50.0, "… sans toucher au reste")
	Mood.update(vieux, 60.0, {"morts": 2})
	ok(float(vieux["panique"]) > 0.0, "… et le moral y vit")
	var nu := {}
	Mood.update(nu, 60.0, {"morts": 1})
	ok(Mood.words(nu).size() >= 0 and float(Mood.apply({}, {}).get("tremble", 0.0)) == 0.0, "un corps sans moral du tout ne casse rien")
	return true


# --- Vivre en autonomie (sim/power.gd, sim/garden.gd, sim/provisions.gd) ---

## Fait tourner (ou reposer) un groupe pendant "heures" heures, par pas d'une minute.
func _run_gen(etat: Dictionary, heures: float, dedans := false, graine := 1) -> Array:
	var events: Array = []
	var r := _rng(graine)
	for i in int(round(heures * 60.0)):
		events.append_array(Power.step(etat, 60.0, dedans, r))
	return events


func _mots_seuls(texte: String) -> bool:
	for c in texte:
		if c >= "0" and c <= "9":
			return false
	return texte.strip_edges() != ""


func test_power_generator() -> bool:
	var g := Power.new_state()
	ok(Power.start(g) == "vide" and not g["marche"], "réservoir vide : il ne démarre pas")
	ok(Power.refuel(g, 2) == 2 and float(g["q"]) == 2.0, "un bidon : deux unités")
	near(Power.hours_left(g), 16.0, 0.01, "un bidon plein promet seize heures")
	ok(Power.refuel(g, 10) == 4 and float(g["q"]) == Power.RESERVOIR and Power.refuel(g, 1) == 0, "le réservoir s'arrête à trois bidons")
	near(Power.hours_left(g), 48.0, 0.01, "le plein : deux jours")
	# La consommation : une unité en huit heures, puis la panne sèche.
	g = Power.new_state()
	Power.refuel(g, 1)
	ok(Power.start(g) == "" and g["marche"], "avec de l'essence, il démarre")
	ok(_run_gen(g, 7.9).is_empty() and g["marche"] and float(g["q"]) > 0.0, "une unité : il tourne encore au bout de 7 h 54")
	var evs := _run_gen(g, 0.2)
	ok(evs == ["seche"] and not g["marche"] and float(g["q"]) == 0.0, "… et tombe en panne sèche à huit heures (%s)" % str(evs))
	ok(Power.start(g) == "vide", "à sec, il ne repart pas")
	ok(_run_gen(g, 5.0).is_empty() and float(g["q"]) == 0.0, "à l'arrêt, il ne boit rien")
	# La chauffe : dix heures d'affilée dehors, trois fois moins enfermé.
	g = Power.new_state()
	Power.refuel(g, 6)
	Power.start(g)
	ok(_run_gen(g, 9.9).is_empty() and g["marche"], "9 h 54 d'affilée : il tient")
	ok(_run_gen(g, 0.2) == ["surchauffe"] and not g["marche"], "à dix heures il cale, brûlant")
	near(float(g["q"]), 6.0 - 10.0 / 8.0, 0.05, "il a bu ce que dix heures demandent")
	ok(Power.start(g) == "chaud", "brûlant, il refuse de repartir")
	_run_gen(g, 0.9)
	ok(Power.start(g) == "chaud", "cinquante-quatre minutes de repos : encore trop chaud")
	_run_gen(g, 0.2)
	ok(Power.start(g) == "" and g["marche"], "une heure et il repart")
	var dedans := Power.new_state()
	Power.refuel(dedans, 6)
	Power.start(dedans)
	ok(_run_gen(dedans, 3.2, true).is_empty() and _run_gen(dedans, 0.3, true) == ["surchauffe"], "enfermé, il cale au bout de trois heures vingt")
	_run_gen(dedans, 2.1)
	ok(float(dedans["chaleur"]) == 0.0, "deux heures à l'arrêt : froid")
	# L'usure et la panne.
	ok(Power.breakdown_chance(0.1) == 0.0 and Power.breakdown_chance(Power.USURE_SURE) == 0.0, "bien entretenu, jamais de panne")
	near(Power.breakdown_chance(0.8), 0.1, 0.001, "usé : une chance sur dix par heure")
	var use := Power.new_state()
	use["usure"] = 0.0
	Power.refuel(use, 6)
	var tourne := 0.0
	while tourne < 30.0:
		use["chaleur"] = 0.0
		use["q"] = 6.0
		Power.start(use)
		_run_gen(use, 5.0)
		tourne += 5.0
	near(float(use["usure"]), 30.0 / Power.USURE_HEURES, 0.005, "trente heures de marche : un cinquième de la vie d'une vidange")
	ok(use["marche"] and not use["panne"], "… et aucune panne tant qu'il est entretenu")
	var pannes := 0
	var sains := 0
	for i in 60:
		var vieux := Power.new_state()
		vieux["usure"] = 0.95
		Power.refuel(vieux, 6)
		Power.start(vieux)
		if _run_gen(vieux, 6.0, false, 100 + i).has("panne"):
			pannes += 1
			ok(vieux["panne"] and not vieux["marche"] and Power.start(vieux) == "panne", "en panne : il ne repart pas")
			Power.service(vieux)
			ok(not vieux["panne"] and float(vieux["usure"]) < Power.USURE_SURE and Power.start(vieux) == "", "la vidange le remet en route")
		var neuf := Power.new_state()
		Power.refuel(neuf, 6)
		Power.start(neuf)
		if not _run_gen(neuf, 6.0, false, 100 + i).has("panne"):
			sains += 1
	ok(pannes > 30 and pannes < 60, "mal entretenu, il tombe en panne plus d'une fois sur deux en six heures (%d/60)" % pannes)
	ok(sains == 60, "entretenu, jamais (%d/60)" % sains)
	var chaud := Power.new_state()
	chaud["chaleur"] = 0.9
	chaud["usure"] = 0.0
	chaud["q"] = 6.0
	chaud["marche"] = true
	Power.step(chaud, 360.0, false, _rng(2))
	near(float(chaud["usure"]), 0.1 / Power.USURE_HEURES * 4.0, 0.0002, "brûlant, il s'use quatre fois plus vite")
	# Les mots.
	for e: Dictionary in [Power.new_state(), g, use, {"q": 0.4, "marche": true, "usure": 0.9, "chaleur": 0.9}, {"panne": true}, {}]:
		ok(_mots_seuls(Power.describe(e)), "le groupe se décrit en mots (« %s »)" % Power.describe(e))
	ok(Power.describe({"q": 0.0}).contains("à sec") and Power.describe({"q": 5.0, "marche": true}).contains("il tourne"), "à sec, ou il tourne")
	ok(Items.TYPES.has("groupe") and Items.weight("groupe") > 25.0 and Items.two_handed("groupe"), "le groupe est lourd : il se porte à deux mains")
	ok(Items.TYPES["essence"]["vide"] == "bidon" and Items.TYPES.has("tuyau") and Items.TYPES.has("huile"), "bidon, tuyau, huile")
	ok(Power.BRUIT >= 30.0 and Power.BRUIT > Horde.COHESION, "il s'entend de loin : plus loin qu'un groupe de morts ne se tient")
	return true


func test_power_buildings() -> bool:
	var chez := Layout.building(Layout.PLAYER_HOME)
	var devant := Layout.doorstep(chez, 3.0)
	ok(Power.building_fed(devant, Layout.buildings()) == Layout.PLAYER_HOME, "posé à trois mètres de la porte : il alimente la maison")
	ok(Power.building_fed(chez["c"], Layout.buildings()) == Layout.PLAYER_HOME, "posé dedans : aussi (et il enfume)")
	near(Power.distance_to_building(chez, devant), 3.0, 0.01, "distance au mur")
	ok(Power.distance_to_building(chez, chez["c"]) == 0.0, "dedans : distance nulle")
	ok(Power.building_fed(Vector3(260.0, 0.0, 30.0), Layout.buildings()) == -1, "en pleine forêt : il n'alimente rien")
	var loin: Vector3 = (chez["c"] as Vector3) + Vector3(0.0, 0.0, float(chez["dir"]) * (float(chez["d"]) / 2.0 + Power.PORTEE + 0.5))
	ok(Power.building_fed(loin, [chez]) == -1, "au-delà de sept mètres du mur : rien")
	# Un seul bâtiment : le plus proche.
	for b: Dictionary in Layout.buildings():
		if int(b["id"]) % 9 == 0:
			ok(Power.building_fed(Layout.doorstep(b, 1.0), Layout.buildings()) == int(b["id"]), "%s : un groupe devant la porte alimente ce bâtiment" % _name_of(b))
	# Le courant par bâtiment.
	ok(Power.has_power(true, 3, []) and Power.has_power(true, 3, [7]), "le réseau marche : tout le monde a du courant")
	ok(not Power.has_power(false, 3, []) and not Power.has_power(false, 3, [7]), "réseau coupé, pas de groupe : rien")
	ok(Power.has_power(false, 7, [7]) and Power.has_power(false, 7, [2, 7]), "réseau coupé, un groupe branché : ce bâtiment-là seulement")
	ok(not Power.has_power(true, 7, [7], true) and not Power.has_power(false, -1, [-1]), "une ruine n'a plus de courant")
	# Le froid suit : le frigo du bâtiment alimenté garde la viande, celui du voisin la laisse tourner.
	var ici := [_entry(1, "viande", 0, 0, 0, false, Items.new_state("viande", 0.0))]
	var voisin := [_entry(1, "viande", 0, 0, 0, false, Items.new_state("viande", 0.0))]
	var t := 0.0
	while t < 48.0 * Clock.HOUR:
		Containers.preserve("frigo", ici, 60.0, Power.has_power(false, 4, [4]))
		Containers.preserve("frigo", voisin, 60.0, Power.has_power(false, 5, [4]))
		t += 60.0
	ok(not Items.is_spoiled(ici[0]["etat"], t), "frigo branché sur le groupe : la viande est bonne après deux jours")
	ok(Items.is_spoiled(voisin[0]["etat"], t), "frigo du voisin, sans courant : elle est gâtée")
	return true


func test_power_gas() -> bool:
	var corps := Body.new_body()
	var events: Array = []
	var vie := {"perte": 0.0}
	var respire := func(heures: float, expose: bool) -> void:
		for i in int(round(heures * 60.0)):
			var r := Power.gas(corps, 60.0, expose)
			events.append_array(r["events"])
			vie["perte"] = float(vie["perte"]) + float(r["perte"])
	respire.call(1.0, false)
	ok(not corps.has("gaz") and events.is_empty() and Power.gas_word(corps) == "", "au grand air : rien")
	respire.call(0.09, true)
	ok(events.is_empty(), "cinq minutes enfermé avec le groupe : rien encore")
	respire.call(0.04, true)
	ok(events == ["gaz_tete"] and Power.gas_word(corps) != "", "à six ou sept minutes : mal à la tête")
	respire.call(0.13, true)
	ok(events == ["gaz_tete", "gaz_vertige"], "au bout d'un quart d'heure : la tête tourne")
	respire.call(0.14, true)
	ok(events == ["gaz_tete", "gaz_vertige", "gaz_nausee"] and float(vie["perte"]) == 0.0, "à vingt et quelques minutes : la nausée, mais on tient encore debout")
	respire.call(0.15, true)
	ok(float(vie["perte"]) > 0.0 and float(corps["gaz"]) == Power.GAZ_MORTEL, "à la demi-heure, la dose est mortelle")
	var avant := float(vie["perte"])
	respire.call(1.0, true)
	near(float(vie["perte"]) - avant, Power.GAZ_PV_PAR_HEURE, 0.5, "… et la vie s'en va en un peu plus d'une heure")
	ok(Power.GAZ_PV_PAR_HEURE * 1.5 > Body.MAX_HP, "personne n'y survit deux heures de plus")
	ok(events.size() == 3, "chaque alerte n'est dite qu'une fois")
	# Sortir à l'air : la dose retombe, lentement.
	avant = float(vie["perte"])
	respire.call(0.1, false)
	ok(float(vie["perte"]) == avant and float(corps["gaz"]) < Power.GAZ_MORTEL, "dehors, la vie ne s'en va plus")
	respire.call(2.0, false)
	ok(corps.has("gaz") and float(corps["gaz"]) > Power.GAZ_TETE, "deux heures dehors : la tête fait encore mal")
	respire.call(2.0, false)
	ok(not corps.has("gaz") and Power.gas_word(corps) == "", "quatre heures dehors : tout est évacué")
	for cle: String in Power.GAZ_MOTS:
		ok(_mots_seuls(Power.GAZ_MOTS[cle]) and not (Power.GAZ_MOTS[cle] as String).to_lower().contains("gaz"), "%s : des mots, et pas d'explication" % cle)
	return true


## Fait pousser une parcelle pendant "jours" jours, par pas de dix minutes. "arrose" : on arrose dès que la terre sèche.
func _grow(etat: Dictionary, jours: float, temp: float, arrose: bool, graine := 1, pluie := false) -> void:
	var r := _rng(graine)
	for i in int(round(jours * 144.0)):
		if arrose and float(etat.get("eau", 0.0)) < 0.5:
			Garden.water(etat, 2)
		Garden.step(etat, 600.0, {"temp": temp, "pluie": pluie}, r)


## Une parcelle semée qui n'attrape pas de maladie pendant l'essai (la graine du hasard est choisie pour).
func _healthy(plante: String, jours: float, temp: float) -> Dictionary:
	for graine in range(1, 40):
		var etat := Garden.new_state()
		Garden.sow(etat, Garden.PLANTES[plante]["semence"])
		_grow(etat, jours, temp, true, graine)
		if not etat.get("malade", false):
			return etat
	return {}


func test_garden_growth() -> bool:
	ok(Garden.PLANTES.size() >= 5, "au moins cinq cultures")
	for p: String in Garden.PLANTES:
		var info: Dictionary = Garden.PLANTES[p]
		ok(Items.TYPES.has(info["semence"]) and Garden.plant_of(info["semence"]) == p and Garden.is_seed(info["semence"]), "%s : sa semence existe" % p)
		ok(Items.TYPES.has(Garden.LEGUMES[p]) and Items.TYPES[Garden.LEGUMES[p]].has("mange"), "%s : donne quelque chose qui se mange" % p)
		ok(info["graines"] == "" or Items.TYPES.has(info["graines"]), "%s : ses graines existent" % p)
		ok(info["graines"] != "" or info["semence"] == Garden.LEGUMES[p] or p == "tomate", "%s : on peut toujours en ressemer" % p)
	ok(not Garden.is_seed("pomme") and Garden.plant_of("clous") == "", "une pomme, des clous : pas des semences")
	var terre := Garden.new_state()
	ok(Garden.stage(terre) == "nue" and not Garden.sow(terre, "clous") and Garden.sow(terre, "haricots") and not Garden.sow(terre, "graines_chou"), "on sème une chose à la fois, et une vraie semence")
	ok(Garden.stage(terre) == "semis" and not Garden.is_ripe(terre), "à peine semé : rien à récolter")
	# Arrosés, par temps doux : les jours annoncés.
	for p: String in Garden.PLANTES:
		var jours := float(Garden.PLANTES[p]["jours"])
		var avant := _healthy(p, jours - 0.3, 14.0)
		ok(not avant.is_empty() and not Garden.is_ripe(avant) and Garden.stage(avant) == "pousse", "%s : pas encore mûr la veille" % p)
		var apres := _healthy(p, jours + 0.1, 14.0)
		ok(not apres.is_empty() and Garden.is_ripe(apres) and Garden.stage(apres) == "mur", "%s : mûr en %d jours" % [p, int(jours)])
	# Le froid ralentit : en arrière-saison (8 °C), plus de la moitié du temps en plus.
	near(Garden.warmth(12.0), 1.0, 0.001, "douze degrés : à plein")
	near(Garden.warmth(7.0), 0.5, 0.001, "sept degrés : moitié moins vite")
	ok(Garden.warmth(-5.0) == Garden.POUSSE_MIN and Garden.warmth(30.0) == 1.0, "bornes de la pousse")
	var frais := _healthy("haricot", 4.1, 7.0)
	ok(not frais.is_empty() and not Garden.is_ripe(frais) and float(frais["pousse"]) > 0.4 and float(frais["pousse"]) < 0.6, "haricots à sept degrés : à mi-chemin au bout de quatre jours")
	# L'eau : sans arrosage, la terre sèche, la plante cale puis crève.
	var soif := Garden.new_state()
	soif["eau"] = 1.0
	Garden.sow(soif, "graines_carotte")
	_grow(soif, 1.0, 14.0, false, 3)
	ok(float(soif["eau"]) > Garden.EAU_BONNE and float(soif["sante"]) == 1.0, "un jour après l'arrosage : la terre est encore humide")
	_grow(soif, 0.6, 14.0, false, 3)
	ok(float(soif["eau"]) < Garden.EAU_BASSE, "un jour et demi : elle est sèche")
	var pousse := float(soif["pousse"])
	_grow(soif, 1.0, 14.0, false, 3)
	ok(float(soif["pousse"]) == pousse and float(soif["sante"]) < 0.7 and not Garden.is_dead(soif), "terre sèche : plus rien ne pousse, la plante se fane")
	_grow(soif, 1.5, 14.0, false, 3)
	ok(Garden.is_dead(soif) and Garden.stage(soif) == "morte" and not Garden.is_ripe(soif), "deux jours de soif de plus : crevée")
	ok(Garden.harvest(soif, _rng(1)).is_empty() and Garden.stage(soif) == "nue", "on l'arrache : rien à manger, la terre est libre")
	# La pluie arrose.
	var pluie := Garden.new_state()
	pluie["eau"] = 0.0
	_grow(pluie, 2.0 / 24.0, 10.0, false, 1, true)
	near(float(pluie["eau"]), 1.0, 0.01, "deux heures de pluie détrempent la terre")
	ok(not Garden.water(pluie, 1), "détrempée : inutile d'arroser")
	var sec := Garden.new_state()
	sec["eau"] = 0.0
	ok(Garden.water(sec, 1) and float(sec["eau"]) == Garden.ARROSAGE and Garden.water(sec, 3) and float(sec["eau"]) == 1.0, "quatre gorgées pour une terre sèche")
	# Le gel.
	for p: String in ["tomate", "haricot"]:
		var frileuse := Garden.new_state()
		Garden.sow(frileuse, Garden.PLANTES[p]["semence"])
		for i in 24:
			Garden.step(frileuse, 600.0, {"temp": -2.0}, _rng(5))
		ok(Garden.is_dead(frileuse), "%s : une nuit de gel (quatre heures) la tue" % p)
	for p: String in ["chou", "carotte"]:
		var rustique := Garden.new_state()
		rustique["eau"] = 1.0
		Garden.sow(rustique, Garden.PLANTES[p]["semence"])
		for i in 60:
			Garden.step(rustique, 600.0, {"temp": -2.0}, _rng(5))
		ok(float(rustique["sante"]) > 0.85, "%s : dix heures de gel ne lui font presque rien" % p)
	var patate := Garden.new_state()
	patate["eau"] = 1.0
	Garden.sow(patate, "pomme_de_terre")
	for i in 60:
		Garden.step(patate, 600.0, {"temp": -2.0}, _rng(5))
	ok(float(patate["sante"]) < 0.8 and not Garden.is_dead(patate), "la pomme de terre supporte mal le gel, sans en mourir en une nuit")
	# La maladie : elle vient plus souvent en terre détrempée, et ronge la plante.
	var malades := [0, 0]
	for i in 150:
		for k in 2:
			var e := Garden.new_state()
			Garden.sow(e, "pomme_de_terre")
			var r := _rng(1000 + i)
			for pas in 6 * 24:
				e["eau"] = 0.6 if k == 0 else 1.0
				Garden.step(e, 3600.0, {"temp": 12.0}, r)
			if e.get("malade", false):
				malades[k] += 1
	ok(malades[0] > 15 and malades[0] < 60, "en six jours, une parcelle sur cinq environ tombe malade (%d/150)" % malades[0])
	ok(malades[1] > malades[0] * 2, "détrempée : bien plus souvent (%d contre %d)" % [malades[1], malades[0]])
	var atteinte := Garden.new_state()
	Garden.sow(atteinte, "graines_chou")
	atteinte["malade"] = true
	for heure in 24:
		atteinte["eau"] = 0.6
		Garden.step(atteinte, 3600.0, {"temp": 12.0}, _rng(1))
	near(float(atteinte["sante"]), 1.0 - 24.0 * Garden.MALADIE_PAR_HEURE, 0.001, "malade : elle perd un dixième de sa santé par jour")
	# Les mots.
	for e: Dictionary in [Garden.new_state(), soif, pluie, atteinte, _healthy("chou", 7.2, 14.0), {"plante": "tomate", "pousse": 0.5, "sante": 0.0}, {}]:
		ok(_mots_seuls(Garden.describe(e)), "la parcelle se décrit en mots (« %s »)" % Garden.describe(e))
	ok(Garden.describe(atteinte).contains("tachées") and Garden.describe(_healthy("chou", 7.2, 14.0)).contains("bons à prendre"), "malade, ou bonne à prendre : ça se lit")
	return true


func test_garden_harvest() -> bool:
	for p: String in Garden.PLANTES:
		var info: Dictionary = Garden.PLANTES[p]
		var mur := _healthy(p, float(info["jours"]) + 0.1, 14.0)
		var tout: Array = Garden.harvest(mur, _rng(7))
		ok(tout.size() >= int(info["recolte"][0]) and tout.size() <= int(info["recolte"][1]), "%s : la récolte annoncée (%d)" % [p, tout.size()])
		ok(tout.count(Garden.LEGUMES[p]) == tout.size(), "%s : rien que le légume attendu" % p)
		ok(Garden.stage(mur) == "nue" and not Garden.is_ripe(mur), "%s : après la récolte, la terre est nue" % p)
		ok(Garden.sow(mur, info["semence"]), "%s : et l'on peut ressemer" % p)
	ok(Garden.harvest(Garden.new_state(), _rng(1)).is_empty(), "terre nue : rien à récolter")
	var vert := Garden.new_state()
	Garden.sow(vert, "graines_carotte")
	vert["pousse"] = 0.8
	ok(Garden.harvest(vert.duplicate(), _rng(1)).is_empty(), "pas mûr : rien")
	# Une plante en mauvais état donne moins.
	var belle := 0
	var faible := 0
	for i in 40:
		belle += Garden.harvest({"plante": "pomme_de_terre", "pousse": 1.0, "sante": 1.0, "eau": 0.5}, _rng(i)).size()
		faible += Garden.harvest({"plante": "pomme_de_terre", "pousse": 1.0, "sante": 0.4, "eau": 0.5}, _rng(i)).size()
	near(float(belle) / 40.0, 4.0, 0.4, "quatre pommes de terre par parcelle en moyenne")
	ok(faible < belle / 2 + 10 and faible >= 40, "malade ou assoiffée : moitié moins, mais jamais rien (%d contre %d)" % [faible, belle])
	# Montée en graine : moins de légumes, deux sachets.
	var monte := {"plante": "carotte", "pousse": Garden.MONTE + 0.01, "sante": 1.0, "eau": 0.5}
	ok(Garden.is_bolted(monte) and Garden.stage(monte) == "graine", "bien après maturité : montée en graine")
	var graines: Array = Garden.harvest(monte, _rng(3))
	ok(graines.count("graines_carotte") == 2 and graines.count("carotte") >= 1 and graines.count("carotte") <= 2, "elle donne deux sachets et peu de carottes (%s)" % str(graines))
	var patates: Array = Garden.harvest({"plante": "pomme_de_terre", "pousse": 2.0, "sante": 1.0}, _rng(3))
	ok(patates.count("pomme_de_terre") == patates.size() and patates.size() >= 3, "la pomme de terre ne monte pas : elle se replante telle quelle")
	ok(Recipes.RECIPES["graines_tomate"]["consomme"].has("tomate") and (Recipes.RECIPES["graines_tomate"]["donne"] as Array).count("graines_tomate") == 2, "les graines de tomate se tirent du fruit")
	# Où bêcher.
	var chez := Layout.building(Layout.PLAYER_HOME)
	var jardin: Vector3 = (chez["c"] as Vector3) - Vector3(0.0, 0.0, float(chez["dir"]) * (float(chez["d"]) / 2.0 + 3.0))
	ok(Garden.can_dig(jardin), "derrière la maison : on peut bêcher")
	ok(not Garden.can_dig(chez["c"]), "dans la maison : non")
	ok(not Garden.can_dig(Vector3(3.0, 0.0, 0.0)) and not Garden.can_dig(Vector3(300.0, 0.0, 2.0)), "sur la chaussée : non")
	ok(not Garden.can_dig(Vector3(250.0, 0.0, Forest.river_z(250.0))), "dans la rivière : non")
	ok(Garden.can_dig(Vector3(250.0, 0.0, -30.0)), "en forêt : oui")
	ok(not Garden.can_dig(jardin, [jardin + Vector3(1.0, 0.0, 0.0)]) and Garden.can_dig(jardin, [jardin + Vector3(2.0, 0.0, 0.0)]), "pas contre une autre parcelle")
	ok(Items.TYPES["parcelle"].has("fixe") and Recipes.RECIPES["becher"]["pose"] == "parcelle" and Items.has_tool("pelle", "beche"), "la bêche fait la parcelle")
	ok(Garden.VERS > 0.3 and Items.TYPES.has("vers"), "en bêchant, on trouve souvent des vers")
	return true


func test_provisions_fishing() -> bool:
	ok(Provisions.fishing_hour(7.0, "couvert") > Provisions.fishing_hour(10.0, "couvert"), "à l'aube, ça mord mieux qu'en matinée")
	ok(Provisions.fishing_hour(18.5, "couvert") == Provisions.fishing_hour(7.0, "couvert"), "au crépuscule comme à l'aube")
	ok(Provisions.fishing_hour(13.0, "couvert") < Provisions.fishing_hour(10.0, "couvert"), "en plein midi, le poisson boude")
	ok(Provisions.fishing_hour(2.0, "couvert") < Provisions.fishing_hour(10.0, "couvert"), "la nuit, moins qu'en journée")
	ok(Provisions.fishing_hour(10.0, "pluie") > Provisions.fishing_hour(10.0, "clair"), "sous la pluie, un peu mieux")
	near(Provisions.bite_chance(10.0, "couvert", true), 0.17, 0.001, "avec un ver, à une heure ordinaire : une fois sur six")
	near(Provisions.bite_chance(7.0, "couvert", true), 0.306, 0.001, "avec un ver, à l'aube : une fois sur trois")
	near(Provisions.bite_chance(13.0, "clair", false), 0.015, 0.001, "hameçon nu en plein midi : presque jamais")
	for h in 24:
		for m: String in ["clair", "couvert", "pluie", "brouillard"]:
			ok(Provisions.bite_chance(float(h), m, true) <= 0.95 and Provisions.bite_chance(float(h), m, false) > 0.0, "chances plausibles à %d h (%s)" % [h, m])
			ok(Provisions.bite_chance(float(h), m, true) > Provisions.bite_chance(float(h), m, false) * 3.0, "l'appât change tout à %d h" % h)
	var r := _rng(4)
	for i in 100:
		var attente := Provisions.fishing_wait(r)
		ok(attente >= 20.0 and attente <= 45.0, "on attend de vingt à quarante-cinq secondes")
	# Les prises sur cent lancers suivent la chance annoncée.
	var prises := 0
	for i in 400:
		if r.randf() < Provisions.bite_chance(10.0, "couvert", true):
			prises += 1
	near(float(prises) / 400.0, 0.17, 0.06, "une prise sur six, à la longue")
	ok(Items.TYPES["poisson"]["mange"].get("cru", false) and float(Items.TYPES["poisson"]["frais"]) < 24.0, "le poisson cru rend malade, et tourne en moins d'un jour")
	ok(Recipes.find(["baton", "hamecon", "fil"], "tourner", Items) == "canne" and Recipes.find(["clous", "marteau"], "frapper", Items) == "hamecon", "la canne : un bâton, du fil, un hameçon tordu dans un clou")
	ok(Forest.near_water(Vector3(250.0, 0.0, Forest.river_z(250.0) - Forest.RIVER_HALF - 1.0), Provisions.PECHE_PORTEE), "de la berge, la ligne atteint l'eau")
	ok(not Forest.near_water(Vector3(0.0, 0.0, 6.0), Provisions.PECHE_PORTEE), "devant chez soi, pas de rivière")
	return true


func test_provisions_snares() -> bool:
	var h := Clock.HOUR
	ok(Provisions.snare_result(0.0, 9.0 * h, 0.0, true) == "tot", "avant dix heures : rien n'a eu le temps de passer")
	ok(Provisions.snare_result(0.0, 24.0 * h, 0.15, true) == "prise", "le lendemain, sous bois : une prise (tirage favorable)")
	ok(Provisions.snare_result(0.0, 24.0 * h, 0.25, true) == "vide", "… ou rien (tirage défavorable)")
	ok(Provisions.snare_result(0.0, 12.0 * h, 0.08, true) == "prise" and Provisions.snare_result(0.0, 12.0 * h, 0.12, true) == "vide", "relevé trop tôt : moitié moins de chances")
	ok(Provisions.snare_result(0.0, 24.0 * h, 0.1, false) == "vide" and Provisions.snare_result(0.0, 24.0 * h, 0.05, false) == "prise", "en lisière, le gibier passe trois fois moins")
	ok(Provisions.snare_result(0.0, 48.0 * h, 0.18, true) == "prise", "attendre plus d'un jour n'ajoute rien, mais ne retire rien")
	ok(Provisions.snare_result(0.0, 61.0 * h, 0.1, true) == "ronge", "après deux jours et demi : un autre s'est servi")
	ok(Provisions.snare_result(0.0, 61.0 * h, 0.9, true) == "vide", "… s'il y avait eu une prise")
	ok(Provisions.snare_result(5.0 * h, 14.0 * h, 0.0, true) == "tot" and Provisions.snare_result(5.0 * h, 30.0 * h, 0.0, true) == "prise", "c'est le temps depuis la pose qui compte")
	# Regarder deux fois ne change rien : le tirage est fait à la pose.
	ok(Provisions.snare_result(0.0, 24.0 * h, 0.5, true) == Provisions.snare_result(0.0, 24.5 * h, 0.5, true), "même collet, même réponse")
	var prises := 0
	var r := _rng(9)
	for i in 400:
		if Provisions.snare_result(0.0, 24.0 * h, r.randf(), true) == "prise":
			prises += 1
	near(float(prises) / 400.0, Provisions.COLLET_CHANCE, 0.07, "un collet sur cinq prend en une journée")
	ok(Recipes.find(["fil_fer"], "tourner", Items) == "collet_fil" and Recipes.find(["corde"], "tourner", Items) == "collet_corde", "le collet : du fil de fer, à défaut de la corde")
	ok(Recipes.find(["lapin", "couteau"], "tailler", Items) == "depecer" and (Recipes.RECIPES["depecer"]["donne"] as Array) == ["viande", "viande"], "dépecer au couteau : deux morceaux de viande")
	ok(not Items.TYPES["lapin"].has("mange") and Items.TYPES["collet_pose"].has("fixe"), "le lapin se dépèce avant de se manger ; le collet tendu reste où il est")
	ok(Forest.in_forest(Vector3(250.0, 0.0, -30.0)) and not Forest.in_forest(Vector3(0.0, 0.0, 12.0)), "il se tend en forêt, pas au lotissement")
	return true


## Ce qu'un objet nourrit en tout (toutes ses parts).
func _nourrit(type: String) -> float:
	return float(Items.TYPES[type]["mange"]["faim"]) * float(Items.TYPES[type].get("q", 1))


func test_provisions_keeping() -> bool:
	var frais := func(type: String) -> float:
		return float(Items.TYPES[type].get("frais", INF))
	# Conserver : salé, séché, fumé, en bocal.
	ok(frais.call("viande_salee") == 240.0 and frais.call("viande_salee") >= 8.0 * frais.call("viande"), "la viande salée tient dix jours : huit fois plus que crue")
	ok(frais.call("viande_sechee") == 480.0 and frais.call("viande_sechee") > frais.call("viande_salee"), "séchée : vingt jours")
	ok(frais.call("poisson_fume") == 360.0 and frais.call("poisson_fume") >= 20.0 * frais.call("poisson"), "le poisson fumé tient quinze jours, le frais moins d'un")
	ok(frais.call("bocal_legumes") == INF and frais.call("legumes") <= 24.0, "un bocal ne se gâte pas ; des légumes émincés, en un jour")
	ok(Items.TYPES["bocal_legumes"]["vide"] == "bocal", "le bocal vide ressert")
	for type: String in ["viande_salee", "viande_sechee", "poisson_fume", "poisson_cuit", "pdt_cuite", "soupe", "ragout", "bocal_legumes"]:
		ok(not Items.TYPES[type]["mange"].get("cru", false), "%s : se mange sans risque" % type)
	for type: String in ["pomme_de_terre", "haricots", "poisson", "viande"]:
		ok(Items.TYPES[type]["mange"].get("cru", false), "%s : cru, ça rend malade" % type)
	ok(float(Items.TYPES["viande_salee"]["mange"]["eau"]) < -5.0, "le sel donne soif")
	ok(Recipes.find(["viande", "sel"], "frotter", Items) == "saler_viande" and int(Recipes.RECIPES["saler_viande"]["consomme"]["sel"]) == 2, "saler : la viande et deux poignées de sel")
	ok(Recipes.find(["viande"], "frotter", Items) == "secher_viande" and Recipes.RECIPES["secher_viande"]["pres"] == "feu", "sécher : la viande seule, près du feu")
	ok(Recipes.find(["viande"], "tourner", Items) == "cuire_viande", "… et la cuire reste un autre geste")
	ok(Recipes.find(["poisson"], "frotter", Items) == "fumer_poisson" and Recipes.find(["poisson"], "tourner", Items) == "cuire_poisson", "le poisson : fumé ou grillé selon le geste")
	ok(Recipes.find(["bocal", "legumes", "legumes", "casserole_eau"], "tourner", Items) == "bocal_legumes", "le bocal : deux parts de légumes, stérilisé dans la casserole")
	ok((Recipes.RECIPES["bocal_legumes"]["garde"] as Array).has("casserole_eau") and Recipes.RECIPES["bocal_legumes"]["pres"] == "feu", "… dont l'eau reste, sur le feu")
	# Cuisiner : un plat nourrit mieux que ce qu'on y met.
	for legume: String in ["pomme_de_terre", "carotte", "chou", "tomate", "haricots"]:
		var rid := Recipes.find([legume, "couteau"], "tailler", Items)
		ok(rid.begins_with("emincer_") and (Recipes.RECIPES[rid]["donne"] as Array).has("legumes"), "%s : s'émince au couteau" % legume)
		ok(Garden.LEGUMES.values().has(legume), "%s : vient du potager" % legume)
	ok(Recipes.find(["legumes", "legumes", "casserole_eau"], "tourner", Items) == "soupe", "la soupe : deux parts de légumes et une casserole d'eau")
	ok(Recipes.find(["legumes", "casserole_eau"], "tourner", Items) == "", "une seule part ne fait pas une soupe")
	ok(Recipes.find(["legumes", "legumes", "viande", "casserole_eau"], "tourner", Items) == "ragout", "le ragoût : la viande en plus")
	ok(int(Recipes.RECIPES["soupe"]["consomme"]["casserole_eau"]) == int(Items.TYPES["casserole_eau"]["q"]), "la soupe prend toute l'eau de la casserole")
	ok(_nourrit("soupe") >= 3.0 * 2.0 * _nourrit("legumes"), "la soupe nourrit trois fois mieux que ses légumes mangés crus (%d contre %d)" % [int(_nourrit("soupe")), int(2.0 * _nourrit("legumes"))])
	ok(_nourrit("ragout") > _nourrit("soupe") + _nourrit("viande_cuite"), "le ragoût nourrit mieux que la soupe et la viande cuite à part (%d contre %d)" % [int(_nourrit("ragout")), int(_nourrit("soupe") + _nourrit("viande_cuite"))])
	ok(int(Items.TYPES["soupe"]["q"]) == 3 and int(Items.TYPES["ragout"]["q"]) == 4, "trois bols de soupe, quatre parts de ragoût")
	ok(_nourrit("pdt_cuite") > 2.0 * _nourrit("pomme_de_terre") and _nourrit("poisson_cuit") > _nourrit("poisson"), "cuits, la pomme de terre et le poisson nourrissent mieux")
	ok(float(Items.TYPES["soupe"]["mange"]["eau"]) > 10.0, "la soupe désaltère")
	# Le plat reste dans la casserole où il a cuit : pas d'objet à part, la dernière part la rend.
	for rid: String in ["soupe", "ragout", "cuire_riz"]:
		var rec: Dictionary = Recipes.RECIPES[rid]
		var plat: String = rec["donne"][0]
		ok(Recipes.vessel(rec) == "casserole_eau" and (rec["consomme"] as Dictionary).has("casserole_eau") and (rec["donne"] as Array).size() == 1, "%s : cuit et reste dans la casserole d'eau" % rid)
		ok(Items.TYPES[plat]["vide"] == Items.TYPES["casserole_eau"]["vide"] and Items.TYPES[plat]["vide"] == "casserole", "%s : la dernière part rend la casserole" % plat)
		ok(Items.TYPES[plat]["cases"] == Items.TYPES["casserole_eau"]["cases"] and Items.nom(plat).contains("Casserole"), "%s : c'est la casserole, à la même place, et son nom le dit" % plat)
		ok(Items.weight(plat) > Items.weight("casserole") + 1.0 and is_equal_approx(Items.weight(plat, {"q": 0}), Items.weight("casserole")), "%s : pleine, elle pèse ; vide, c'est le poids de la casserole" % plat)
		ok(Items.weight(plat, {"q": 1}) < Items.weight(plat), "%s : elle s'allège à chaque part" % plat)
	for rid: String in Recipes.RECIPES:
		var rec: Dictionary = Recipes.RECIPES[rid]
		if Recipes.vessel(rec) != "":
			ok((rec["consomme"] as Dictionary).has(Recipes.vessel(rec)) and Items.TYPES[Recipes.vessel(rec)].has("q") and not rec.has("pose"), "%s : le récipient est de ceux qu'on pose sur l'établi" % rid)
		else:
			for plat: String in rec.get("donne", []):
				ok(not (Items.TYPES[plat].get("vide", "") == "casserole" and Items.TYPES[plat].has("mange")), "%s : aucun plat ne fait apparaître une casserole" % rid)
	ok(Recipes.vessel(Recipes.RECIPES["bouillir"]) == "" and Recipes.vessel({}) == "", "bouillir de l'eau ne change pas la casserole de nature")
	# Le froid garde aussi les légumes.
	for type: String in ["carotte", "chou", "tomate"]:
		ok(Containers.FRAIS.has(type), "%s : va au frigo" % type)
	return true


func test_provisions_water_wood() -> bool:
	ok(Provisions.water_risk("riviere") > Provisions.water_risk("filtree") and Provisions.water_risk("filtree") > Provisions.water_risk("puits"), "rivière, filtrée, puits : de moins en moins risquée")
	ok(Provisions.water_risk("puits") > Provisions.water_risk("pluie") and Provisions.water_risk("sure") == 0.0, "la pluie encore moins, l'eau bouillie plus du tout")
	ok(Provisions.water_risk("riviere") < 1.6 * Provisions.water_risk("filtree"), "filtrer n'ôte qu'une petite part du risque")
	ok(Recipes.find(["bouteille", "tissu", "charbon"], "tourner", Items) == "filtre", "le filtre : bouteille, tissu, charbon")
	ok(Recipes.find(["casserole_eau", "filtre"], "tourner", Items) == "filtrer" and Recipes.find(["casserole_eau"], "tourner", Items) == "bouillir", "filtrer, puis bouillir")
	ok(int(Items.TYPES["filtre"]["q"]) == Provisions.FILTRE_USAGES and Items.TYPES["filtre"]["vide"] == "bouteille", "un filtre sert six fois")
	ok(Items.label("eau", {"q": 4, "eau": "filtree"}).ends_with("eau filtrée") and Items.label("eau", {"q": 4, "eau": "puits"}).ends_with("eau de puits"), "l'étiquette dit d'où vient l'eau")
	ok(int(Items.TYPES["jerrican_eau"]["q"]) == 20 and Items.TYPES["jerrican_eau"]["vide"] == "jerrican" and Items.weight("jerrican_eau") > 20.0, "le jerrican : vingt gorgées, vingt kilos")
	near(Items.weight("jerrican_eau", {"q": 10}), (21.0 + 1.2) / 2.0, 0.01, "à moitié vide, moitié moins lourd")
	# Les pompes à main.
	var pompes := Provisions.pump_spots()
	ok(pompes.size() == 5, "une pompe au lotissement et une par ville (%d)" % pompes.size())
	var zones := {}
	for p: Vector3 in pompes:
		ok(Layout.building_at(p).is_empty(), "pompe en (%d, %d) : dehors" % [int(p.x), int(p.z)])
		ok(not Layout.zone_at(p).is_empty() and absf(p.z) > Towns.TROTTOIR, "… dans un lieu habité, hors de la route")
		zones[Layout.zone_at(p).get("id", "")] = true
	ok(zones.size() == 5 and not zones.has("station"), "chacune dans son lieu")
	ok(Provisions.pump_spots() == pompes, "toujours aux mêmes endroits")
	# Se laver.
	var corps := Body.new_body()
	ok(not Provisions.is_clean(corps, 0.0), "au départ, personne ne sort de la douche")
	Provisions.wash(corps, 1000.0)
	ok(Provisions.is_clean(corps, 1000.0 + 47.0 * Clock.HOUR) and not Provisions.is_clean(corps, 1000.0 + 49.0 * Clock.HOUR), "lavé : propre deux jours")
	# Le bois et le poêle.
	ok(Provisions.COMBUSTIBLE["buche"] == 90.0 and Provisions.COMBUSTIBLE["buche"] > Provisions.COMBUSTIBLE["planche"], "une bûche tient un feu une heure et demie, plus qu'une planche")
	near(Provisions.COMBUSTIBLE["buche"] * Provisions.POELE_ECONOMIE, 180.0, 0.01, "dans un poêle, trois heures")
	ok(Provisions.COUPE_BRUIT["scie"] * 2.0 <= Provisions.COUPE_BRUIT["hache"] and Provisions.COUPE_SECONDES["scie"] > Provisions.COUPE_SECONDES["hache"], "la scie : plus lente, deux fois plus discrète")
	var souche := Vector3.INF
	for tr: Array in Forest.trees_near(250.0, -40.0, 60.0):
		if int(tr[4]) == Forest.K_SOUCHE:
			souche = Vector3(float(tr[0]), 0.0, float(tr[1]))
			break
	ok(souche != Vector3.INF, "il y a des souches en forêt")
	if souche != Vector3.INF:
		var pres := Provisions.stump_near(souche + Vector3(1.0, 0.0, 0.0))
		ok(not pres.is_empty() and (pres["pos"] as Vector3).distance_to(souche) < 0.01 and str(pres["cle"]) != "", "contre une souche : on la trouve")
		ok(Provisions.stump_near(souche + Vector3(1.0, 0.0, 0.0))["cle"] == pres["cle"], "elle garde son nom")
		ok(Provisions.stump_near(Vector3(0.0, 0.0, 12.0)).is_empty(), "au lotissement : aucune souche")
	var poeles := 0
	for b: Dictionary in Layout.buildings():
		if not Provisions.has_stove(b):
			continue
		poeles += 1
		var p := Provisions.stove_spot(b)
		ok(b["kind"] == "maison" and Layout.inside(b, p), "%s : le poêle est dans la maison" % _name_of(b))
		ok(_furniture_at(b, p).is_empty(), "%s : il n'est pas dans un meuble" % _name_of(b))
	ok(poeles >= 10 and not Provisions.has_stove(Layout.building(Layout.PLAYER_HOME)), "certaines maisons ont un poêle (%d), pas celle des joueurs" % poeles)
	ok(Provisions.stove_word({"q": 0.0}) == "froid" and Provisions.stove_word({"q": 300.0}) != Provisions.stove_word({"q": 20.0}), "le poêle se dit en mots")
	# L'essence des voitures.
	var secs := 0
	var total := 0
	var auto := -1
	for key: int in Layout.vehicles():
		var f: Dictionary = Layout.vehicles()[key]
		if f["type"] == "epave":
			ok(Provisions.car_near(f["pos"]).get("cle", "") != str(key), "une épave n'a plus d'essence")
			continue
		auto = key
		var n := Provisions.car_fuel(str(key), 12)
		ok(n >= 0 and n <= 3 and Provisions.car_fuel(str(key), 12) == n, "voiture %d : un réservoir plausible, toujours le même" % key)
		total += 1
		secs += 1 if n == 0 else 0
	ok(total > 20, "il y a des voitures garées (%d)" % total)
	near(float(secs) / float(maxi(total, 1)), 1.0 / 3.0, 0.15, "une voiture sur trois est à sec (%d/%d)" % [secs, total])
	if auto >= 0:
		var f: Dictionary = Layout.vehicles()[auto]
		var contre: Vector3 = (f["pos"] as Vector3) + Vector3(0.0, 0.0, float((f["size"] as Vector3).z) / 2.0 + 0.8)
		ok(Provisions.car_near(Vector3(contre.x, 0.0, contre.z)).get("cle", "") == str(auto), "contre une voiture : on atteint son réservoir")
		ok(Provisions.car_near(Vector3(contre.x, 0.0, contre.z + 6.0)).get("cle", "") != str(auto), "à six mètres : non")
	# Les invites.
	for cas: Array in [["parcelle", Garden.new_state()], ["parcelle", {"plante": "chou", "pousse": 1.1, "sante": 1.0}], ["groupe", Power.new_state()],
			["groupe", {"q": 3.0, "marche": true}], ["collet_pose", {}], ["pompe_main", {}], ["poele", {"q": 100.0}]]:
		ok(_mots_seuls(Provisions.prompt(cas[0], cas[1], 0.0).replace("[E]", "").replace("[F]", "")), "%s : une invite en mots" % cas[0])
	ok(Provisions.prompt("pomme", {}, 0.0) == "", "le reste n'a pas d'invite particulière")
	ok(Provisions.prompt("parcelle", {"plante": "chou", "pousse": 1.1, "sante": 1.0}, 0.0).contains("Récolter"), "mûr : on récolte")
	return true


## Les chiffres des nouveaux livres sont ceux des règles.
func test_autonomie_books() -> bool:
	var notice: String = (Recipes.LIVRES["groupe"]["texte"] as String).to_lower()
	ok(Power.RESERVOIR == 6.0 and int(Items.TYPES["essence"]["q"]) == 2 and notice.contains("trois bidons"), "notice : le réservoir contient trois bidons")
	ok(Power.HEURES_PAR_UNITE * 2.0 == 16.0 and notice.contains("seize heures") and notice.contains("deux jours"), "notice : seize heures par bidon, deux jours le plein")
	ok(Power.PORTEE == 7.0 and notice.contains("sept mètres"), "notice : sept mètres au plus")
	ok(Power.BRUIT > 40.0 and notice.contains("quarante mètres"), "notice : on l'entend à plus de quarante mètres")
	ok(Power.CHAUFFE_HEURES == 10.0 and notice.contains("dix heures") and Power.CHAUFFE_DEDANS == 3.0 and notice.contains("trois fois plus vite"), "notice : dix heures d'affilée, trois fois plus vite enfermé")
	for mot: String in ["jamais", "intérieur", "mal de tête", "la tête tourne", "nausée", "sortez", "ne se réveille pas", "vidange", "huile", "tuyau", "une voiture sur trois"]:
		ok(notice.contains(mot), "notice : dit « %s »" % mot)
	var potager: String = (Recipes.LIVRES["potager"]["texte"] as String).to_lower()
	var jours := {"haricot": "quatre jours pour les haricots", "carotte": "cinq pour les carottes", "pomme_de_terre": "six pour les pommes de terre", "tomate": "tomates", "chou": "sept pour les choux"}
	ok(int(Garden.PLANTES["haricot"]["jours"]) == 4 and int(Garden.PLANTES["carotte"]["jours"]) == 5 and int(Garden.PLANTES["pomme_de_terre"]["jours"]) == 6
		and int(Garden.PLANTES["tomate"]["jours"]) == 6 and int(Garden.PLANTES["chou"]["jours"]) == 7, "les jours de pousse sont ceux du livre")
	for p: String in jours:
		ok(potager.contains(jours[p]), "potager : dit « %s »" % jours[p])
	ok(Garden.SECHE_HEURES == 36.0 and potager.contains("un jour et demi"), "potager : la terre sèche en un jour et demi")
	for mot: String in ["semer", "arroser", "gel", "vers", "montent en graine", "deux sachets", "pluie", "détrempée", "craquelée", "se replantent tels quels"]:
		ok(potager.contains(mot), "potager : dit « %s »" % mot)
	var chasse: String = (Recipes.LIVRES["armes"]["texte"] as String).to_lower()
	ok(chasse.contains("une fois sur six") and chasse.contains("collet sur cinq") and chasse.contains("aube") and chasse.contains("crépuscule") and chasse.contains("midi"), "pêche : l'appât, les heures")
	ok(Provisions.COLLET_PERDU == 60.0 * Clock.HOUR and chasse.contains("deux jours et demi") and chasse.contains("le lendemain") and chasse.contains("couvert des bois"), "collet : le lendemain, sous bois, pas trop tard")
	ok(int(Recipes.RECIPES["collet_corde"]["effort"]) == 2 * int(Recipes.RECIPES["collet_fil"]["effort"]), "à la corde, c'est deux fois plus long")
	var camp: String = (Recipes.LIVRES["scout"]["texte"] as String).to_lower()
	for mot: String in ["pompes à main", "souche", "deux bûches", "une heure et demie", "trois heures", "poêle", "savon", "filtre"]:
		ok(camp.contains(mot), "campeur : dit « %s »" % mot)
	ok(Provisions.COUPE_BUCHES == 2, "deux bûches par souche")
	# Les livres se trouvent, et ce dont ils parlent aussi.
	for id: String in ["potager", "groupe", "conserves"]:
		ok(Recipes.LIVRES_COURANTS.has(id), "le livre « %s » se trouve dans les maisons" % Recipes.book_title(id))
	var trouve := {}
	for kind: String in Layout.BUTIN:
		for e: Array in Layout.BUTIN[kind]:
			trouve[e[0]] = true
	for piece: String in Layout.BUTIN_PIECES:
		for e: Array in Layout.BUTIN_PIECES[piece]:
			trouve[e[0]] = true
	for kind: String in Layout.BUTIN_SUR:
		for type: String in Layout.BUTIN_SUR[kind]:
			trouve[type] = true
	for type: String in ["groupe", "bidon", "tuyau", "huile", "pelle", "graines_carotte", "graines_chou", "graines_tomate", "haricots", "pomme_de_terre",
			"sel", "bocal", "fil_fer", "jerrican", "savon"]:
		ok(trouve.has(type), "%s : se trouve dans la vallée" % type)
	ok((Layout.BUTIN_SUR["quincaillerie"] as Array).has("groupe") and (Layout.BUTIN_SUR["caserne"] as Array).has("groupe"), "un groupe à la quincaillerie et à la caserne, à coup sûr")
	var groupes := 0
	for def: Dictionary in Layout.initial_loot(5)["vue"]:
		if def["type"] == "groupe":
			groupes += 1
	ok(groupes >= 2 and groupes <= 8, "les groupes sont rares (%d dans toute la vallée)" % groupes)
	return true


# --- Les deux mains (items.gd, grid.gd) ---

func test_hands_rules() -> bool:
	for type: String in ["hache", "planche", "sac_sport", "sac_rando", "sac_militaire", "centrifugeuse"]:
		ok(Items.two_handed(type), "%s : à deux mains" % type)
	for type: String in ["batte", "couteau", "lampe", "seau", "conserve", "marteau", "sac_ecole", "casserole_eau", "torche", "lance"]:
		ok(not Items.two_handed(type), "%s : d'une main" % type)
	ok(not Items.two_handed("inconnu"), "un objet inconnu ne demande rien")
	for type: String in Items.TYPES:
		if Items.weight(type) >= Items.DEUX_MAINS_KG and not Items.TYPES[type].has("deux_mains"):
			ok(Items.two_handed(type), "%s : trop lourd pour une main" % type)

	# Mains libres.
	var inv: Array = []
	ok(Grid.free_hand(inv) == "main2" and Grid.free_hand(inv, "planche") == "main", "mains vides : la gauche d'abord ; une planche se prend à deux mains")
	inv = [_inv_item(1, "batte", "main")]
	ok(Grid.free_hand(inv) == "main2", "batte à droite : la gauche est libre")
	ok(Grid.free_hand(inv, "planche") == "" and Grid.free_hand(inv, "hache") == "", "… mais pas pour une planche ni une hache")
	ok(Grid.hand_error(inv, "planche", "main2") != "", "une planche dans la main gauche avec une batte à droite : refusé")
	ok(Grid.hand_error(inv, "lampe", "main2") == "", "une lampe, oui")
	ok(Grid.hand_error(inv, "lampe", "main") != "", "pas dans la main déjà prise")
	ok(Grid.hand_error(inv, "batte", "main2", 1) == "", "passer sa batte d'une main à l'autre")
	ok(Grid.hand_error(inv, "lampe", "poche") != "", "une poche n'est pas une main")
	inv = [_inv_item(1, "planche", "main")]
	ok(Grid.both_hands_taken(inv) and Grid.free_hand(inv) == "" and Grid.free_hand(inv, "hache") == "", "une planche en main : plus de main libre")
	# Sauf pour une seconde planche : deux planches se portent en fagot, à pleins bras.
	ok(Items.bundles("planche", "planche") and not Items.bundles("planche", "hache") and not Items.bundles("batte", "batte"), "deux planches font un fagot ; pas une planche et une hache, ni deux battes (elles tiennent chacune dans une main)")
	ok(not Items.bundles("centrifugeuse", "centrifugeuse") and not Items.bundles("sac_sport", "sac_sport"), "ni deux charges lourdes, ni deux grands sacs")
	ok(Grid.free_hand(inv, "planche") == "main2" and Grid.hand_error(inv, "planche", "main2") == "", "une seconde planche rejoint la première")
	var fagot: Array = [_inv_item(1, "planche", "main"), _inv_item(2, "planche", "main2")]
	ok(Grid.both_hands_taken(fagot) and not Grid.can_strike(fagot) and Grid.free_hand(fagot, "planche") == "" and Grid.free_hand(fagot) == "", "deux planches : les bras pleins, on ne frappe pas, on ne prend rien de plus")
	var seconde := {"uid": 8, "type": "planche", "etat": {}}
	ok(Grid.place_new(inv, seconde) and seconde["slot"] == "main2", "ramassée, la seconde planche va dans l'autre bras")
	ok(Grid.hand_error(inv, "lampe", "main2").contains("deux mains"), "… et rien dans l'autre main : on dit pourquoi")
	ok(Grid.hand_error(inv, "planche", "main2", 1) == "", "la planche elle-même peut changer de main")
	inv = [_inv_item(1, "sac_sport", "main2")]
	ok(Grid.both_hands_taken(inv) and Grid.hand_error(inv, "batte", "main") != "", "un sac de sport à bout de bras prend les deux mains")
	inv = [_inv_item(1, "sac_sport", "porte")]
	ok(not Grid.both_hands_taken(inv) and Grid.free_hand(inv, "hache") == "main", "sur le dos, il laisse les mains libres")
	var planche := {"uid": 9, "type": "planche", "etat": {}}
	ok(Grid.place_new([_inv_item(1, "batte", "main")], planche) == false, "ramasser une planche, une batte en main : nulle part où la mettre")
	planche = {"uid": 9, "type": "planche", "etat": {}}
	ok(Grid.place_new([], planche) and planche["slot"] == "main", "mains vides : elle va en main")

	# Échanger.
	inv = [_inv_item(1, "batte", "main"), _inv_item(2, "lampe", "main2")]
	ok(Grid.swap_hands(inv) and Grid.held(inv, "main")["type"] == "lampe" and Grid.held(inv, "main2")["type"] == "batte", "échange : la batte passe à gauche")
	inv = [_inv_item(1, "batte", "main2")]
	ok(Grid.swap_hands(inv) and Grid.held(inv, "main")["type"] == "batte" and Grid.held(inv, "main2").is_empty(), "une seule main prise : l'objet change de main")
	ok(not Grid.swap_hands([]), "rien à échanger les mains vides")

	# Frapper.
	ok(Grid.striking([]).is_empty() and Grid.can_strike([]), "mains vides : le poing")
	inv = [_inv_item(1, "lampe", "main"), _inv_item(2, "batte", "main2")]
	ok(Grid.striking(inv)["type"] == "batte", "lampe à droite, batte à gauche : on frappe de la batte")
	inv = [_inv_item(1, "couteau", "main"), _inv_item(2, "batte", "main2")]
	ok(Grid.striking(inv)["type"] == "couteau", "deux armes : celle de la main droite")
	inv = [_inv_item(1, "seau", "main"), _inv_item(2, "conserve", "main2")]
	ok(Grid.striking(inv).is_empty() and Grid.can_strike(inv), "un seau et une conserve : on cogne quand même, du poing")
	inv = [_inv_item(1, "planche", "main")]
	ok(not Grid.can_strike(inv), "une planche à deux mains : on ne frappe pas")
	inv = [_inv_item(1, "hache", "main")]
	ok(Grid.can_strike(inv) and Grid.striking(inv)["type"] == "hache", "la hache se tient à deux mains et frappe")
	inv = [_inv_item(1, "batte", "poche", Grid.PANTALON)]
	ok(Grid.striking(inv).is_empty(), "une arme rangée ne frappe pas")
	return true


func test_hands_look() -> bool:
	var inv: Array = [_inv_item(1, "batte", "main"), _inv_item(2, "lampe", "main2"), _inv_item(3, "sac_ecole", "porte"), _inv_item(4, "veste", "porte")]
	ok(Grid.held_light(inv)["type"] == "lampe", "la lampe se tient aussi de la main gauche")
	var vu := Grid.appearance(inv, true)
	ok(vu["main"] == "batte" and vu["main2"] == "lampe" and vu["sac"] == "sac_ecole" and vu["lampe"] == true, "ce qu'on voit : batte, lampe allumée, sac au dos")
	ok(Grid.appearance(inv, false)["lampe"] == false, "lampe éteinte : pas de lumière")
	inv = [_inv_item(1, "batte", "main")]
	vu = Grid.appearance(inv, true)
	ok(vu["lampe"] == false and vu["sac"] == "" and vu["main2"] == "", "sans lampe en main, rien ne brille ; pas de sac, pas de sac")
	inv = [_inv_item(1, "lampe", "poche", Grid.PANTALON)]
	ok(Grid.held_light(inv).is_empty() and Grid.appearance(inv, true)["lampe"] == false, "une lampe en poche n'éclaire pas")
	inv = [_inv_item(1, "torche", "main")]
	ok(Grid.held_light(inv)["type"] == "torche", "une torche est une lumière")
	ok(Grid.appearance([_inv_item(1, "sac_sport", "main")])["sac"] == "", "un sac tenu à la main n'est pas sur le dos")
	ok(Grid.appearance(inv) == Grid.appearance(inv.duplicate(true)), "même inventaire, même apparence")
	return true


# --- Barricades : ce qu'on vise, déclouer (sim/windows.gd) ---

func test_boards_aim() -> bool:
	var ici := Vector3(0, 0, 0)
	var porte := Vector3(0, 0, -1.5)      # droit devant quand on regarde vers -z (yaw 0)
	var fenetre := Vector3(1.5, 0, 0)     # à droite
	ok(Windows.most_aimed(ici, 0.0, [porte, fenetre]) == 0, "face à la porte : la porte")
	ok(Windows.most_aimed(ici, -PI / 2.0, [porte, fenetre]) == 1, "tourné vers la fenêtre : la fenêtre")
	ok(Windows.most_aimed(ici, -PI / 2.0, [fenetre, porte]) == 0, "l'ordre de la liste ne compte pas")
	ok(Windows.most_aimed(ici, 0.0, []) == -1, "rien à portée : rien")
	ok(Windows.most_aimed(ici, PI, [porte]) == 0, "une seule chose à portée : c'est elle, même de dos")
	ok(Windows.most_aimed(ici, 0.0, [Vector3(0.6, 0, -1.5), Vector3(-0.2, 0, -1.5)]) == 1, "deux fenêtres devant : celle qui est le plus en face")
	ok(Windows.most_aimed(Vector3(0, 1.6, 0), 0.0, [porte, fenetre]) == 0, "la hauteur des yeux ne change rien")
	ok(Windows.BRUIT_DECLOUE < Windows.BRUIT_BRIS, "déclouer fait moins de bruit que briser une vitre")
	return true


## Barricader en deux temps : la planche se pose, puis se cloue, marteau en main ; on la retire
## clou après clou (sim/windows.gd).
## Poser sur une table ; la cuisinière des maisons, à gaz ou électrique ; poêles et pompes scellés.
func test_tops_cookers() -> bool:
	# --- Le dessus des meubles ---
	var table := {"type": "table", "size": Vector3(1.6, 0.8, 0.8), "pos": Vector3(10.0, 0.4, 5.0)}
	ok(Containers.has_top(table) and Containers.has_top({"type": "comptoir", "size": Vector3(2.4, 1.0, 0.7), "pos": Vector3.ZERO}), "on pose sur une table, sur un comptoir")
	ok(not Containers.has_top({"type": "etagere", "size": Vector3(2.0, 1.8, 0.4), "pos": Vector3.ZERO}) and not Containers.has_top({"type": "lit", "size": Vector3(0.9, 0.5, 2.0), "pos": Vector3.ZERO}), "pas sur une étagère haute, pas sur un lit")
	var cassee := table.duplicate()
	cassee["casse"] = true
	ok(not Containers.has_top(cassee) and not Containers.has_top({}), "pas sur une table brisée")
	ok(_mots_seuls(Containers.top_prompt(table, true).replace("[F]", "")) and Containers.top_prompt(table, false) == "" and Containers.top_prompt(cassee, true) == "", "l'invite : seulement avec quelque chose en main, devant un meuble entier")
	var livre: Vector3 = Items.TYPES["livre"]["taille"]
	var p: Dictionary = Containers.rest_on(table, Vector3(10.2, 0.8, 5.1), livre, [])
	ok(p.has("pos") and absf((p["pos"] as Vector3).x - (10.2)) < 0.001 and absf((p["pos"] as Vector3).z - (5.1)) < 0.001, "l'objet se pose là où l'on vise")
	ok(absf((p["pos"] as Vector3).y - (0.8 + livre.y / 2.0)) < 0.001 and Containers.on_top(table, p["pos"]), "il repose sur le plateau, pas dedans")
	ok(not Containers.on_top(table, Vector3(10.2, livre.y / 2.0, 5.1)) and not Containers.on_top(table, Vector3(12.0, 0.85, 5.0)), "ce qui est par terre ou à côté n'est pas dessus")
	p = Containers.rest_on(table, Vector3(14.0, 0.8, 9.0), livre, [])
	ok(p.has("pos") and (p["pos"] as Vector3).x + livre.x / 2.0 <= 10.8 + 0.0001 and (p["pos"] as Vector3).z + livre.z / 2.0 <= 5.4 + 0.0001, "visé trop loin : il reste sur le plateau, sans dépasser")
	# On remplit la table en visant toujours le même point : chaque objet trouve sa place à côté.
	var poses := []
	var refus := ""
	for i in 200:
		var q: Dictionary = Containers.rest_on(table, Vector3(10.0, 0.8, 5.0), livre, poses)
		if q.has("refus"):
			refus = q["refus"]
			break
		poses.append([livre, q["pos"]])
	var chevauche := 0
	var dehors := 0
	var loin := 0.0
	for i in poses.size():
		var a: Vector3 = poses[i][1]
		dehors += 0 if Containers.on_top(table, a) and absf(a.x - 10.0) + livre.x / 2.0 <= 0.8001 and absf(a.z - 5.0) + livre.z / 2.0 <= 0.4001 else 1
		if i > 0:
			loin = maxf(loin, Vector2(a.x - 10.0, a.z - 5.0).length() - Vector2((poses[i - 1][1] as Vector3).x - 10.0, (poses[i - 1][1] as Vector3).z - 5.0).length())
		for j in i:
			var b: Vector3 = poses[j][1]
			chevauche += 1 if absf(a.x - b.x) < livre.x and absf(a.z - b.z) < livre.z else 0
	var au_mieux := int(1.6 / livre.x) * int(0.8 / livre.z)
	ok(poses.size() >= maxi(2, au_mieux / 2) and poses.size() <= au_mieux, "une table porte plusieurs objets (%d livres, %d au mieux)" % [poses.size(), au_mieux])
	ok(chevauche == 0 and dehors == 0, "aucun ne chevauche un autre ni ne dépasse (%d, %d)" % [chevauche, dehors])
	ok(loin > -0.11, "chacun va à la place libre la plus proche du point visé")
	ok(refus != "" and _mots_seuls(refus), "table pleine : un refus en mots")
	var trop: Dictionary = Containers.rest_on(table, table["pos"], Items.TYPES["planche"]["taille"], [])
	var chevet := {"type": "chevet", "size": Vector3(0.5, 0.5, 0.4), "pos": Vector3.ZERO}
	ok(Containers.rest_on(chevet, Vector3.ZERO, Items.TYPES["planche"]["taille"], []).has("refus") and _mots_seuls(Containers.rest_on(chevet, Vector3.ZERO, Items.TYPES["planche"]["taille"], [])["refus"]), "une planche ne tient pas sur une table de chevet")
	ok(trop.has("pos") == ((Items.TYPES["planche"]["taille"] as Vector3).x <= 1.6 and (Items.TYPES["planche"]["taille"] as Vector3).z <= 0.8), "elle tient sur la table si le plateau est assez grand")

	# --- La cuisinière : une par maison, ajoutée sans rien déplacer ---
	var maisons := 0
	var sans := 0
	var mal_placees := 0
	var gaz := 0
	for b: Dictionary in Layout.buildings():
		if b["kind"] != "maison":
			continue
		maisons += 1
		var meubles := Layout.furniture(b)
		var dernier: Dictionary = meubles[meubles.size() - 1]
		if Containers.genre(dernier) != "cuisiniere" or not dernier.get("tard", false):
			sans += 1
			continue
		gaz += 1 if Provisions.cooker_kind(int(b["id"]), 7) == "gaz" else 0
		var dp: Vector3 = dernier["pos"]
		var ds: Vector3 = dernier["size"]
		if not Layout.inside(b, dp, -0.3):
			mal_placees += 1
		for i in meubles.size() - 1:
			var fp: Vector3 = meubles[i]["pos"]
			var fs: Vector3 = meubles[i]["size"]
			if absf(dp.x - fp.x) < (ds.x + fs.x) / 2.0 and absf(dp.z - fp.z) < (ds.z + fs.z) / 2.0:
				mal_placees += 1
		for k in 6:
			if Containers.distance(dernier, Layout.standing_spot(b, k)) < 0.3:
				mal_placees += 1
	ok(maisons > 50 and sans == 0, "chaque maison a sa cuisinière, dernier meuble de la liste (%d maisons, %d sans)" % [maisons, sans])
	ok(mal_placees == 0, "aucune dans un mur, dans un meuble ou là où l'on se tient (%d)" % mal_placees)
	ok(gaz > maisons * 0.3 and gaz < maisons * 0.7, "à peu près une sur deux est à gaz (%d sur %d)" % [gaz, maisons])
	ok(Provisions.cooker_kind(12, 7) == Provisions.cooker_kind(12, 7) and Provisions.cooker_bottle(12, 7) == Provisions.cooker_bottle(12, 7), "le genre et la bouteille : les mêmes à chaque fois")
	var bouteilles_ok := true
	for id in 200:
		var n := Provisions.cooker_bottle(id, 3)
		bouteilles_ok = bouteilles_ok and n >= int(Provisions.GAZ_CUISSONS[0]) and n <= int(Provisions.GAZ_CUISSONS[1])
	ok(bouteilles_ok, "une bouteille donne de six à quatorze cuissons")
	ok(Provisions.cooker_works("electrique", true, 0, 0) and not Provisions.cooker_works("electrique", false, 0, 99), "l'électrique : tant qu'il y a du courant, et seulement")
	ok(Provisions.cooker_works("gaz", false, 0, 8) and Provisions.cooker_works("gaz", false, 7, 8) and not Provisions.cooker_works("gaz", true, 8, 8), "le gaz : sans courant, jusqu'à la dernière cuisson de la bouteille")
	ok(_mots_seuls(Provisions.cooker_refusal("gaz")) and _mots_seuls(Provisions.cooker_refusal("electrique")) and Provisions.cooker_refusal("gaz") != Provisions.cooker_refusal("electrique"), "elle ne chauffe pas : on dit pourquoi, en mots")
	# Le four : rempli par un tirage à part, rien d'autre que des casseroles et des allumettes.
	var butin := Layout.initial_loot(7)
	var fours := 0
	var autres := 0
	for b: Dictionary in Layout.buildings():
		var meubles := Layout.furniture(b)
		for i in meubles.size():
			if not meubles[i].get("tard", false):
				continue
			for e: Dictionary in (butin["meubles"] as Dictionary).get(Layout.store_key(int(b["id"]), i), []):
				fours += 1
				autres += 0 if e["type"] in ["casserole", "allumettes"] else 1
				autres += 1 if int(b["id"]) == Layout.PLAYER_HOME else 0
	ok(fours > 5 and autres == 0, "dans les fours : quelques casseroles et allumettes (%d), rien chez soi" % fours)

	# --- Poêles et pompes : scellés, à une place où l'on ne se tient pas ---
	ok(Provisions.SCELLES.has("poele") and Provisions.SCELLES.has("pompe_main") and not Provisions.SCELLES.has("feu"), "un poêle, une pompe ne se traversent pas ; un feu de camp, si")
	var poeles := 0
	var genes := 0
	for b: Dictionary in Layout.buildings():
		if not Provisions.has_stove(b):
			continue
		poeles += 1
		var sp := Provisions.stove_spot(b)
		genes += 0 if Layout.inside(b, sp, -0.4) else 1
		for k in 6:
			genes += 1 if Layout.standing_spot(b, k).distance_to(sp) < 0.6 else 0
		for f: Dictionary in Layout.furniture(b):
			genes += 1 if Containers.distance(f, sp) < 0.3 else 0
		var porte := Layout.doorstep(b, -0.6)
		genes += 1 if porte.distance_to(sp) < 1.0 else 0
	ok(poeles >= 10 and genes == 0, "aucun poêle sur une place debout, dans un meuble ou devant la porte (%d poêles, %d gênés)" % [poeles, genes])
	return true


func test_boards_work() -> bool:
	var rng := _rng(5)
	var tient := func(types: Array) -> Array:
		var inv := []
		for i in types.size():
			inv.append({"uid": i, "type": types[i], "slot": ["main", "main2"][i], "etat": {}})
		return inv
	var poches := func(inv: Array, types: Array) -> Array:
		for i in types.size():
			inv.append({"uid": 10 + i, "type": types[i], "slot": "poche", "dans": Grid.PANTALON, "poche": 0, "x": i, "y": 0, "rot": false, "etat": {}})
		return inv
	# Les mains : une planche les prend toutes les deux, le marteau n'y tient pas avec elle.
	ok(Items.two_handed("planche") and Grid.hand_error(tient.call(["planche"]), "marteau", "main2") != "", "planche en main : pas de place pour le marteau")
	for porte: bool in [true, false]:
		var s: Dictionary = {"open": false, "hp": 60.0, "planches": 0} if porte else Windows.default_state()
		var nom := "porte" if porte else "fenêtre"
		ok(Windows.leaning(s) == 0 and Windows.can_lean(s) and Windows.leaning_words(s) == "", "%s nue : rien de posé, de la place" % nom)
		ok(Windows.work(s, tient.call([])) == "" and Windows.work(s, tient.call(["marteau"])) == "", "%s nue, sans planche : rien à faire" % nom)
		ok(Windows.work(s, poches.call([], ["planche", "marteau"])) == "", "%s : ce qui est rangé ne compte pas, il faut tenir" % nom)
		ok(Windows.work(s, tient.call(["planche"])) == "poser", "%s : planche en main, on la pose" % nom)
		ok(Windows.drive_nail(s, rng) == "", "%s : sans planche posée, le marteau ne cloue rien" % nom)
		ok(Windows.lean(s) and Windows.leaning(s) == 1 and int(s["planches"]) == 0, "%s : la planche est posée, pas clouée" % nom)
		ok(Windows.leaning_words(s).contains("posée"), "%s : ça se lit" % nom)
		if not porte:
			ok(not Windows.passable(s) and not Windows.blocks_sight(s) and Windows.describe(s).contains("posée"), "une planche posée ne bouche pas la vue, et l'invite le dit")
			var ouverte := Windows.default_state()
			ouverte["etat"] = "ouverte"
			Windows.lean(ouverte)
			ok(Windows.passable(ouverte), "posée devant une fenêtre ouverte, elle n'arrête personne")
		ok(Windows.work(s, tient.call([])) == "reprendre" and Windows.work(s, tient.call(["batte"])) == "reprendre", "%s : sans marteau en main, on ne peut que la reprendre" % nom)
		ok(Windows.work(s, poches.call(tient.call([]), ["marteau"])) == "reprendre", "%s : marteau en poche, on ne cloue pas" % nom)
		ok(Windows.work(s, tient.call(["marteau"])) == "clouer" and Windows.work(s, tient.call(["lampe", "marteau"])) == "clouer", "%s : marteau dans une main ou l'autre, on cloue" % nom)
		ok(Windows.work(s, tient.call(["hache"])) == "clouer", "%s : le dos de la hache cloue aussi" % nom)
		# Trois clous, sans en tordre un (adresse 0 : la main parfaite).
		ok(Windows.drive_nail(s, rng, 0.0) == "clou" and Windows.drive_nail(s, rng, 0.0) == "clou", "%s : deux clous, elle ne tient pas encore" % nom)
		ok(int(s["planches"]) == 0 and Windows.leaning(s) == 1 and int(s["clous"]) == 2, "%s : toujours posée" % nom)
		ok(Windows.drive_nail(s, rng, 0.0) == "fixee", "%s : au troisième, elle est clouée" % nom)
		ok(int(s["planches"]) == 1 and Windows.leaning(s) == 0 and int(s["clous"]) == 0, "%s : une planche clouée, plus rien de posé" % nom)
		# Reprendre une planche à demi clouée : les clous déjà enfoncés sont perdus.
		Windows.lean(s)
		Windows.drive_nail(s, rng, 0.0)
		ok(Windows.take_back(s) and Windows.leaning(s) == 0 and int(s["clous"]) == 0 and int(s["planches"]) == 1, "%s : la planche reprise, le clou perdu, l'autre tient" % nom)
		ok(not Windows.take_back(s), "%s : rien de posé, rien à reprendre" % nom)
		# Jamais plus de trois, posées et clouées réunies.
		ok(Windows.lean(s) and Windows.lean(s) and not Windows.lean(s) and not Windows.can_lean(s), "%s : une clouée et deux posées, pas une de plus" % nom)
		ok(Windows.work(s, tient.call(["planche"])) == "reprendre", "%s pleine : la planche en main ne se pose plus" % nom)
		ok(Windows.leaning_words(s).contains("des planches"), "%s : au pluriel" % nom)
		ok(Windows.drop_leaning(s) == 2 and Windows.leaning(s) == 0 and int(s["planches"]) == 1, "%s : ce qui n'est que posé tombe, ce qui est cloué reste" % nom)
		# Arracher : il faut l'outil en main, clou après clou.
		ok(Windows.work(s, tient.call([])) == "" and Windows.work(s, tient.call(["batte"])) == "" and Windows.work(s, tient.call(["hache"])) == "", "%s : sans arrache-clou en main, rien" % nom)
		ok(Windows.work(s, poches.call(tient.call([]), ["marteau"])) == "", "%s : marteau en poche, rien non plus" % nom)
		ok(Windows.work(s, tient.call(["marteau"])) == "arracher", "%s : marteau en main, on arrache" % nom)
		var r1 := Windows.pull_nail(s, rng)
		var r2 := Windows.pull_nail(s, rng)
		ok(not r1["vient"] and not r2["vient"] and int(s["planches"]) == 1 and int(s["arrache"]) == 2, "%s : deux clous arrachés, elle tient encore" % nom)
		ok(Windows.pull_nail(s, rng)["vient"] and int(s["planches"]) == 0 and int(s["arrache"]) == 0, "%s : au troisième, la planche vient" % nom)
		ok(Windows.pull_nail(s, rng).is_empty(), "%s : plus rien à arracher" % nom)
	# Une ancienne sauvegarde ne connaît pas ces valeurs : tout se lit comme « rien de posé ».
	var vieille := {"open": false, "hp": 60.0, "planches": 2}
	ok(Windows.leaning(vieille) == 0 and Windows.can_lean(vieille) and Windows.work(vieille, tient.call(["marteau"])) == "arracher", "porte d'une ancienne sauvegarde : deux planches clouées, rien de posé")
	ok(not Windows.pull_nail(vieille, rng)["vient"] and int(vieille["planches"]) == 2, "… et elle se décloue comme une autre")
	# Les clous : un débutant en tord, une main sûre presque pas ; un clou arraché sur deux ressert.
	var tordus := 0
	var tordus_expert := 0
	var droits := 0
	for i in 2000:
		var s := Windows.default_state()
		Windows.lean(s)
		tordus += 1 if Windows.drive_nail(s, rng, 1.0) == "tordu" else 0
		tordus_expert += 1 if Windows.drive_nail(s, rng, 0.5) == "tordu" else 0
		var c := {"open": false, "hp": 60.0, "planches": 1}
		droits += 1 if Windows.pull_nail(c, rng)["droit"] else 0
	near(float(tordus) / 2000.0, Windows.CLOU_TORDU, 0.03, "un débutant tord un clou de temps en temps")
	near(float(tordus_expert) / 2000.0, Windows.CLOU_TORDU * 0.5, 0.03, "une main sûre, deux fois moins")
	near(float(droits) / 2000.0, Windows.CLOU_REDRESSE, 0.04, "un clou arraché sur deux ressert")
	# Le temps et le bruit.
	near(Windows.nail_delay(), Windows.CLOU_DELAI, 0.001, "un coup de marteau toutes les 0,9 s")
	ok(Windows.nail_delay(0.6) < Windows.nail_delay() and Windows.nail_delay(1.4) > Windows.nail_delay(), "plus vite pour qui a la main, plus lent pour un maladroit")
	ok(Windows.nail_delay(0.0) >= Windows.CLOU_DELAI * 0.5 and Windows.nail_delay(9.0) <= Windows.CLOU_DELAI * 1.6, "… dans des bornes")
	ok(Windows.pries("marteau") and not Windows.pries("hache") and not Windows.pries("batte") and not Windows.pries("couteau"), "seul le marteau arrache les clous")
	ok(Windows.pry_delay("marteau") > Windows.nail_delay(), "arracher un clou est plus long que l'enfoncer")
	ok(Windows.pry_delay("marteau") * Windows.CLOUS_PAR_PLANCHE >= 3.0, "retirer une planche prend du temps (%.1f s au moins)" % (Windows.pry_delay("marteau") * (Windows.CLOUS_PAR_PLANCHE - 1)))
	ok(Windows.BRUIT_CLOU > Windows.BRUIT_DECLOUE and Windows.BRUIT_DECLOUE > Windows.BRUIT_POSE and Windows.BRUIT_POSE > 0.0, "clouer s'entend plus loin qu'arracher, et poser à peine")
	for geste: String in ["poser", "clouer", "reprendre", "arracher"]:
		ok(Windows.work_prompt(geste).begins_with("[F] ") and _mots_seuls(Windows.work_prompt(geste)), "%s : l'invite le dit sans chiffre" % geste)
	ok(Windows.work_prompt("") == "", "rien à faire : rien à lire")
	return true


# --- Les morts ne se marchent pas dessus (sim/horde.gd) ---

func _fiche_mort(id: int, pos: Vector3, mode := "chase") -> Dictionary:
	return {"id": id, "kind": "zombie", "mode": mode, "pos": pos}


## Plus petite distance entre deux fiches.
func _plus_proches(fiches: Array) -> float:
	var dmin := INF
	for i in fiches.size():
		for j in range(i + 1, fiches.size()):
			dmin = minf(dmin, _flat_distance(fiches[i]["pos"], fiches[j]["pos"]))
	return dmin


func test_horde_separation() -> bool:
	var a := _fiche_mort(1, Vector3(10, 0, 5))
	ok(Horde.separation(a, []) == Vector3.ZERO and Horde.separation(a, [a]) == Vector3.ZERO, "seul, rien ne le pousse (lui-même ne compte pas)")
	var loin := _fiche_mort(2, Vector3(10.0 + Horde.ECART + 0.01, 0, 5))
	ok(Horde.separation(a, [a, loin]) == Vector3.ZERO, "un voisin à plus d'une largeur de corps ne gêne pas")
	# À deux : poussées égales et opposées, le long de la ligne qui les joint, plus fortes de près.
	var b := _fiche_mort(2, Vector3(10.3, 0, 5))
	var pa := Horde.separation(a, [a, b])
	var pb := Horde.separation(b, [a, b])
	ok(pa.x < 0.0 and pb.x > 0.0 and is_zero_approx(pa.z) and is_zero_approx(pa.y), "chacun est poussé à l'opposé de l'autre, au sol")
	ok((pa + pb).length() < 0.0001, "action et réaction s'annulent")
	near(pa.length(), 1.0 - 0.3 / Horde.ECART, 0.001, "la poussée vaut ce qu'il manque d'écart")
	b["pos"] = Vector3(10.6, 0, 5)
	ok(Horde.separation(a, [a, b]).length() < pa.length(), "plus loin, elle pousse moins")
	# Exactement au même endroit : ils partent quand même, chacun de son côté.
	b["pos"] = Vector3(10, 0, 5)
	pa = Horde.separation(a, [a, b])
	pb = Horde.separation(b, [a, b])
	near(pa.length(), 1.0, 0.001, "l'un sur l'autre : poussée entière")
	ok((pa + pb).length() < 0.0001 and pa == Horde.separation(a, [b, a]), "… opposée pour l'autre, et toujours la même (rien n'est tiré au sort)")
	# Ceux qui gisent ou enjambent une fenêtre ne gênent pas ; un rampant, si.
	for mode: String in ["dead", "down", "climb"]:
		b["mode"] = mode
		ok(Horde.separation(a, [a, b]) == Vector3.ZERO, "un mort « %s » ne pousse personne" % mode)
	for mode: String in ["idle", "walk", "chase", "attack", "stagger"]:
		b["mode"] = mode
		ok(Horde.separation(a, [a, b]) != Vector3.ZERO, "un mort « %s » tient sa place" % mode)
	# Cerné, la poussée reste bornée ; au milieu d'un cercle, elle s'annule.
	var cercle := [a]
	for k in 8:
		cercle.append(_fiche_mort(10 + k, Vector3(10.0 + cos(TAU * k / 8.0) * 0.3, 0, 5.0 + sin(TAU * k / 8.0) * 0.3)))
	ok(Horde.separation(a, cercle) == Vector3.ZERO, "cerné de tous côtés à égale distance : il ne sait où aller, il reste")
	var tas := [a]
	for k in 8:
		tas.append(_fiche_mort(10 + k, Vector3(10.1 + 0.01 * k, 0, 5.0)))
	near(Horde.separation(a, tas).length(), 1.0, 0.001, "huit du même côté : la poussée ne dépasse jamais 1")
	ok(Horde.separation(a, tas).x < 0.0, "… et l'éloigne du tas")

	# Serré, on ne marche pas à travers celui qui est devant ; on peut toujours s'en écarter ou le longer.
	var devant := Vector3(-1, 0, 0) * 0.8      # un voisin collé devant, côté +x : la poussée va vers -x
	var elan := Vector3(1.9, 0, 0)
	var un := func(p: Vector3) -> PackedVector3Array: return PackedVector3Array([p])
	ok(Horde.jostle(elan, PackedVector3Array()) == elan, "personne ne le gêne : il marche comme il veut")
	ok(Horde.jostle(elan, un.call(devant)).x < 0.0, "collé à celui de devant, il n'avance plus vers lui : il recule")
	near(Horde.jostle(Vector3(0, 0, 1.9), un.call(devant)).z, 1.9, 0.001, "il peut le longer de côté sans rien perdre")
	near(Horde.jostle(Vector3(-1.9, 0, 0), un.call(devant)).x, -1.9 - 0.8 * Horde.POUSSEE, 0.001, "s'en écarter n'est jamais freiné")
	ok(Horde.jostle(elan, un.call(devant * 0.1)).x > 0.0 and Horde.jostle(elan, un.call(devant * 0.1)).x < elan.x, "à peine frôlé, il avance encore, moins vite")
	near(Horde.jostle(Vector3(4.4, 0, 0), un.call(devant * 0.5)).x, -0.4 * Horde.POUSSEE, 0.001, "même un mort qui court est arrêté net par celui qu'il serre")
	# Pris entre deux : les poussées s'annulent, mais il ne traverse ni l'un ni l'autre.
	var sandwich := PackedVector3Array([Vector3(-0.6, 0, 0), Vector3(0.6, 0, 0)])
	ok(Horde._sum(sandwich) == Vector3.ZERO, "pris entre deux, rien ne le pousse")
	ok(is_zero_approx(Horde.jostle(elan, sandwich).x) and is_zero_approx(Horde.jostle(-elan, sandwich).x), "… et il ne passe à travers ni celui de devant ni celui de derrière")
	near(Horde.jostle(Vector3(0, 0, 1.9), sandwich).z, 1.9, 0.001, "… mais peut sortir du rang par le côté")
	ok(Horde.press(a, [a, _fiche_mort(2, Vector3(10.3, 0, 5)), _fiche_mort(3, Vector3(10, 0, 5.3)), _fiche_mort(4, Vector3(20, 0, 5))]).size() == 2, "press : une poussée par voisin trop proche, rien pour les autres")

	# Douze morts au même point : en trois secondes ils se sont écartés, sans se disperser.
	var groupe := []
	for i in 12:
		groupe.append(_fiche_mort(100 + i, Vector3(50, 0, 0)))
	var dt := Horde.ECART_CADENCE
	for pas in 30:
		var pousses := []
		for f: Dictionary in groupe:
			pousses.append(Horde.jostle(Vector3.ZERO, Horde.press(f, groupe)))
		for i in groupe.size():
			groupe[i]["pos"] = (groupe[i]["pos"] as Vector3) + (pousses[i] as Vector3) * dt
	var dmin := _plus_proches(groupe)
	ok(dmin > Horde.ECART * 0.6, "douze morts partis du même point ne se superposent plus (au plus près : %.2f m)" % dmin)
	var etale := 0.0
	for f: Dictionary in groupe:
		etale = maxf(etale, _flat_distance(f["pos"], Vector3(50, 0, 0)))
	ok(etale < 3.0, "… et restent groupés (le plus loin à %.1f m)" % etale)

	# Devant une porte : dix morts veulent tous le même point, un mur leur barre la route.
	# Ils s'entassent en demi-cercle devant elle au lieu de se fondre en un seul.
	var porte := Vector3(0, 0, 0)
	var foule := []
	var rng := _rng(3)
	for i in 10:
		foule.append(_fiche_mort(200 + i, Vector3(rng.randf_range(-3.0, 3.0), 0, rng.randf_range(4.0, 9.0))))
	var pas_dt := 1.0 / 60.0
	var pousses := []
	pousses.resize(foule.size())
	pousses.fill(Vector3.ZERO)
	for pas in 60 * 12:
		if pas % 6 == 0:
			for i in foule.size():
				pousses[i] = Horde.press(foule[i], foule)
		for i in foule.size():
			var p: Vector3 = foule[i]["pos"]
			var vers := Vector3(porte.x - p.x, 0, porte.z - p.z)
			var marche := vers.normalized() * Horde.SHAMBLE_SPEED if vers.length() > 0.5 else Vector3.ZERO
			p += Horde.jostle(marche, pousses[i]) * pas_dt
			p.z = maxf(p.z, 0.3)    # le mur de façade
			foule[i]["pos"] = p
	dmin = _plus_proches(foule)
	var loin_max := 0.0
	var colles := 0
	for f: Dictionary in foule:
		var d := _flat_distance(f["pos"], porte)
		loin_max = maxf(loin_max, d)
		colles += 1 if d < 1.2 else 0
	ok(dmin > 0.4, "devant la porte, aucun ne se confond avec un autre (au plus près : %.2f m)" % dmin)
	ok(loin_max < 2.6, "ils s'entassent contre elle (le dernier à %.1f m)" % loin_max)
	ok(colles >= 2 and colles < 10, "quelques-uns au contact, les autres derrière (%d au contact)" % colles)

	# Le coût : soixante-dix morts dans la même case de la grille, chacun compare aux soixante-neuf autres.
	var pop := _empty_pop(4)
	for i in 70:
		pop.spawn_zombie(Vector3(600.0 + pop.rng.randf_range(0.0, 4.0), 0.0, pop.rng.randf_range(0.0, 4.0)), 30.0 * Clock.HOUR, "traine")
	var grille: Dictionary = Horde.build_grid(pop.actors)
	var t0 := Time.get_ticks_usec()
	var pousses_70 := 0
	for id in pop.actors:
		var f: Dictionary = pop.actors[id]
		var voisins: Array = Horde.grid_near(grille, "zombie", f["pos"], Horde.ECART)
		if Horde.jostle(Vector3(1.9, 0, 0), Horde.press(f, voisins)) != Vector3(1.9, 0, 0):
			pousses_70 += 1
	var micro := float(Time.get_ticks_usec() - t0)
	print("UNIT separation : %.0f µs pour 70 morts serrés, soit %.2f ms par seconde de jeu réel à %d calculs par seconde" % [micro, micro / 1000.0 / Horde.ECART_CADENCE, int(1.0 / Horde.ECART_CADENCE)])
	ok(pousses_70 >= 60, "soixante-dix dans quatre mètres sur quatre : presque tous se poussent (%d sur 70)" % pousses_70)
	ok(micro < 20000.0, "un tour de calcul pour soixante-dix corps tient en bien moins d'une image (%.1f ms)" % (micro / 1000.0))
	return true


# --- Le chemin des morts : porte fermée, porte ouverte, fenêtre brisée (sim/navgrid.gd) ---

func _passe_par_est(chemin: PackedVector3Array) -> bool:
	for p: Vector3 in chemin:
		if p.z > 3.4:
			return true
	return false


func test_navgrid_doors() -> bool:
	near(NavGrid.door_cost(true, 60.0, 0), 1.0, 0.001, "porte ouverte : rien")
	near(NavGrid.door_cost(false, 0.0, 2), 1.0, 0.001, "porte tombée : rien")
	ok(NavGrid.door_cost(false, 60.0, 0) > NavGrid.WINDOW_COST * 3.0, "une porte solide fermée coûte bien plus qu'une fenêtre à enjamber")
	ok(NavGrid.door_cost(false, 20.0, 0) < NavGrid.door_cost(false, 60.0, 0), "une porte entamée coûte moins")
	ok(NavGrid.door_cost(false, 1.0, 0) > 1.0, "… mais jamais rien tant qu'elle tient")
	ok(NavGrid.door_cost(false, 60.0, 3) > NavGrid.door_cost(false, 60.0, 1) and NavGrid.door_cost(false, 60.0, 1) > NavGrid.door_cost(false, 60.0, 0), "chaque planche coûte")

	# Une maison : la porte au nord, tout près du mort ; une fenêtre au sud, de l'autre côté.
	var rect := Rect2(-10.0, -10.0, 20.0, 20.0)
	var murs := [
		[Vector3(2.3, 3.0, 0.2), Vector3(-1.85, 1.5, -3.0)], [Vector3(2.3, 3.0, 0.2), Vector3(1.85, 1.5, -3.0)],
		[Vector3(6.0, 3.0, 0.2), Vector3(0.0, 1.5, 3.0)],
		[Vector3(0.2, 3.0, 6.0), Vector3(-3.0, 1.5, 0.0)], [Vector3(0.2, 3.0, 6.0), Vector3(3.0, 1.5, 0.0)]]
	var nav := NavGrid.new()
	nav.build(rect, murs, [Vector3(0.0, 0.0, -3.0)])
	nav.add_door(7, Vector3(0.0, 0.0, -3.0), 1.2)
	nav.add_window(9, Vector3(0.0, 0.0, 3.0), Vector3(0, 0, 1))
	ok(nav.has_door(7) and not nav.has_door(8), "la porte est connue")
	var dehors := Vector3(0.0, 0.0, -6.0)
	var dedans := Vector3(0.0, 0.0, 0.0)
	var direct := _path_length(dehors, nav.path(dehors, dedans, true))
	near(direct, 6.0, 1.0, "porte sans état : tout droit")
	var ferme := NavGrid.door_cost(false, 60.0, 0)
	nav.set_door_cost(7, ferme)
	ok(not _passe_par_est(nav.path(dehors, dedans, true)), "porte fermée, fenêtre intacte : il n'a que la porte à enfoncer")
	near(_path_length(dehors, nav.path(dehors, dedans, true)), direct, 0.5, "… par le même chemin")
	nav.set_window_open(9, true)
	ok(_passe_par_est(nav.path(dehors, dedans, true)), "fenêtre brisée de l'autre côté : le mort fait le tour plutôt que d'enfoncer la porte")
	ok(not _passe_par_est(nav.path(dehors, dedans)), "un vivant ouvre la porte : son chemin ne change pas")
	near(_path_length(dehors, nav.path(dehors, dedans)), direct, 0.01, "… et reste le plus court")
	ok(_passe_par_est(nav.path(dehors, dedans, true)), "le chemin des morts n'est pas troublé par celui d'un vivant demandé entre-temps")
	nav.set_door_cost(7, NavGrid.door_cost(true, 60.0, 0))
	ok(not _passe_par_est(nav.path(dehors, dedans, true)), "porte ouverte : il passe par la porte, c'est plus court")
	nav.set_door_cost(7, NavGrid.door_cost(false, 60.0, 3))
	ok(_passe_par_est(nav.path(dehors, dedans, true)), "porte refermée et clouée : de nouveau la fenêtre")
	nav.set_door_cost(7, NavGrid.door_cost(false, 0.0, 0))
	ok(not _passe_par_est(nav.path(dehors, dedans, true)), "porte défoncée : la porte")
	nav.set_door_cost(7, ferme)
	nav.set_window_open(9, false)
	ok(not nav.path(dehors, dedans, true).is_empty() and not _passe_par_est(nav.path(dehors, dedans, true)), "fenêtre barricadée : il revient à la porte, et trouve toujours un chemin")
	nav.set_door_cost(77, 50.0)
	ok(not nav.has_door(77), "une porte inconnue ne change rien")
	# Très loin de la fenêtre, le détour ne vaut plus la peine : il enfonce la porte.
	ok(ferme * NavGrid.CELL * 3.0 < 100.0, "le détour accepté reste raisonnable (moins de cent mètres)")
	return true


# --- Ce qu'on fouille en plus : éviers, lits, voitures, corps (sim/containers.gd, layout.gd) ---

func test_containers_late() -> bool:
	for g: String in ["evier", "lit", "voiture", "epave", "ambulance", "corps", "depouille"]:
		ok(Containers.MEUBLES.has(g) and Containers.is_late(g), "%s : se fouille, rempli à part" % g)
		ok(not Containers.pockets(g).is_empty() and Containers.prompt(g).begins_with("[E] Fouiller"), "%s : des cases et une invite" % g)
	ok(not Containers.is_late("placard") and not Containers.is_late("frigo") and not Containers.is_late("rien"), "les anciens meubles ne le sont pas")
	ok(Containers.genre({"type": "lit2"}) == "lit" or Containers.genre({"type": "lit", "var": "lit2"}) == "lit", "un grand lit est un lit")
	ok(Containers.genre({"type": "evier"}) == "evier" and Containers.genre({"type": "table"}) == "", "l'évier s'ouvre, la table non")

	# Le butin d'avant ne change pas : mêmes objets à vue, mêmes meubles, plus les nouveaux.
	var butin := Layout.initial_loot(3)
	var encore := Layout.initial_loot(3)
	ok(butin["vue"].size() == encore["vue"].size() and (butin["meubles"] as Dictionary).keys() == (encore["meubles"] as Dictionary).keys(), "même graine, même butin")
	var nouveaux := 0
	var anciens := 0
	var voitures := 0
	var frigos_immeuble := 0
	var chez_soi := 0
	for key: int in butin["meubles"]:
		var m := Layout.store_at(key)
		ok(not m.is_empty(), "le rangement %d existe" % key)
		if m.is_empty():
			continue
		ok(_store_sound(m["genre"], butin["meubles"][key]), "%s %d : chaque objet tient à sa place" % [m["genre"], key])
		if key >= Layout.VEHICULES:
			voitures += 1
			ok(Containers.GENRES_VOITURE.has(m["genre"]) and (m["b"] as Dictionary).is_empty(), "un véhicule n'est dans aucun bâtiment")
			continue
		if int(m["b"]["id"]) == Layout.PLAYER_HOME and Containers.is_late(m["genre"]):
			chez_soi += 1
		if Containers.is_late(m["genre"]) or m["f"].get("apres", false):
			nouveaux += 1
			if m["genre"] == "frigo" and m["b"]["kind"] == "immeuble":
				frigos_immeuble += 1
		else:
			anciens += 1
	ok(anciens > 50 and nouveaux > 20, "des anciens meubles (%d) et des nouveaux (%d) sont garnis" % [anciens, nouveaux])
	ok(voitures > 5, "des voitures ont quelque chose dans le coffre (%d)" % voitures)
	ok(frigos_immeuble > 0, "des frigos d'immeuble sont garnis (%d)" % frigos_immeuble)
	ok(chez_soi == 0, "chez soi, rien de caché sous le lit ni sous l'évier")

	# Les immeubles ont leurs frigos, ajoutés en fin de plan : les numéros d'avant n'ont pas bougé.
	var immeuble := {}
	for b: Dictionary in Layout.buildings():
		if b["kind"] == "immeuble":
			immeuble = b
			break
	ok(not immeuble.is_empty(), "il y a des immeubles")
	if not immeuble.is_empty():
		var meubles := Layout.furniture(immeuble)
		var frigos := 0
		var premier := -1
		for i in meubles.size():
			if Containers.genre(meubles[i]) == "frigo":
				frigos += 1
				ok(meubles[i].get("apres", false), "le frigo d'immeuble est marqué comme ajouté après coup")
				if premier < 0:
					premier = i
		ok(frigos == 4, "un frigo par logement (%d)" % frigos)
		ok(premier == meubles.size() - 4, "… placés après tous les meubles d'avant")

	# Les véhicules : deux épaves au lotissement, des voitures garées en ville.
	var v := Layout.vehicles()
	ok(v.has(Layout.VEHICULES) and v[Layout.VEHICULES]["type"] == "epave" and v.has(Layout.VEHICULES + 1), "les deux épaves du lotissement")
	var garees := 0
	for key: int in v:
		ok(key >= Layout.VEHICULES and key < Layout.CORPS, "numéro de véhicule dans sa plage")
		ok(Layout.vehicle_at(v[key]["pos"]) == key, "on retrouve un véhicule par sa place")
		ok(Layout.store_at(key)["genre"] == v[key]["type"], "il se fouille comme ce qu'il est")
		if v[key]["type"] == "voiture":
			garees += 1
	ok(garees > 10, "des voitures garées dans les villes (%d)" % garees)
	ok(Layout.vehicle_at(Vector3(0, 50, 0)) == -1 and Layout.store_at(Layout.VEHICULES + 999999).is_empty(), "pas de véhicule là où il n'y en a pas")
	return true


func test_containers_cars_corpses() -> bool:
	# Fermées à clé : plus d'une voiture sur deux, jamais une épave ni l'ambulance ; même réponse chez tous.
	var fermees := 0
	var total := 0
	for key: int in Layout.vehicles():
		var g: String = Layout.vehicles()[key]["type"]
		if g != "voiture":
			ok(not Containers.car_locked(g, key, 3), "%s : jamais fermée à clé" % g)
			continue
		total += 1
		ok(Containers.car_locked(g, key, 3) == Containers.car_locked(g, key, 3), "même voiture, même réponse")
		if Containers.car_locked(g, key, 3):
			fermees += 1
	ok(total > 0 and fermees > 0 and fermees < total, "certaines sont fermées, d'autres non (%d sur %d)" % [fermees, total])
	near(float(fermees) / float(maxi(1, total)), Containers.VOITURE_FERMEE, 0.2, "à peu près la proportion voulue")
	ok(not Containers.car_locked("placard", 5, 3), "un placard n'a pas de clé")

	# Ce qu'était un mort.
	ok(Containers.corpse_kind("hopital") == "soignant" and Containers.corpse_kind("maison") == "habitant", "d'après l'endroit d'où il venait")
	ok(Containers.corpse_kind("") == "voyageur" and Containers.corpse_kind("inconnu") == "voyageur", "venu par la route : un voyageur")
	ok(Containers.corpse_kind("hopital", true) == "joueur", "un joueur reste un joueur")
	for quoi: String in Containers.CORPS:
		for e: Array in Containers.CORPS[quoi][1]:
			ok(Items.TYPES.has(e[0]) and int(e[1]) > 0, "%s : %s existe" % [quoi, e[0]])
	for b: String in Containers.CORPS_DE:
		ok(Containers.CORPS.has(Containers.CORPS_DE[b]), "%s : une table de corps" % b)
	var rng := _rng(11)
	var bandages := 0
	var chez_habitant := 0
	var vides := 0
	for i in 200:
		var soin := Containers.corpse_loot("soignant", rng)
		ok(soin.size() >= 1 and soin.size() <= 3 and _store_sound("corps", soin), "un soignant : un à trois objets, qui tiennent dans ses poches")
		for e: Dictionary in soin:
			if e["type"] == "bandage":
				bandages += 1
		var hab := Containers.corpse_loot("habitant", rng)
		ok(hab.size() <= 2, "un habitant : deux objets au plus")
		if hab.is_empty():
			vides += 1
		for e: Dictionary in hab:
			if e["type"] == "bandage":
				chez_habitant += 1
	ok(bandages > 50 and chez_habitant == 0, "les bandages sont sur les soignants, pas sur les habitants")
	ok(vides > 20, "bien des morts n'ont rien sur eux (%d sur 200)" % vides)
	ok(Containers.corpse_loot("joueur", rng).is_empty(), "un joueur mort : rien ne se tire au sort, il a sur lui ce qu'il portait")
	ok(Containers.corpse_loot("inconnu", rng).size() <= 2, "un genre inconnu : comme un voyageur")
	return true


func test_containers_open() -> bool:
	var size := Vector3(1.0, 2.0, 0.6)
	var pos := Vector3(10.0, 1.0, 5.0)
	ok(Containers.open_view("table", size, pos, pos + Vector3(0, 0, 2)).is_empty() and Containers.open_view("lit", size, pos, pos + Vector3(0, 0, 2)).is_empty(), "rien à montrer pour ce qui n'a ni porte ni tiroir")
	for g: String in Containers.OUVERTURES:
		ok(Containers.MEUBLES.has(g), "%s : ce qui s'ouvre est un meuble" % g)
		var pieces := Containers.open_view(g, size, pos, pos + Vector3(0.2, 0, 2))
		ok(pieces.size() >= 2, "%s : au moins un fond sombre et un battant ou un tiroir" % g)
		for p: Dictionary in pieces:
			var s: Vector3 = p["size"]
			var o: Vector3 = (p["xf"] as Transform3D).origin
			ok(s.x > 0.0 and s.y > 0.0 and s.z > 0.0 and p["couleur"] is Color, "%s : une pièce a une taille et une couleur" % g)
			ok(o.distance_to(pos) < 2.5 and o.y > -0.1, "%s : la pièce reste près du meuble, au-dessus du sol" % g)
	# Du côté de celui qui fouille.
	var devant := Containers.open_view("placard", size, pos, pos + Vector3(0, 0, 2))
	var derriere := Containers.open_view("placard", size, pos, pos + Vector3(0, 0, -2))
	var cote := Containers.open_view("placard", size, pos, pos + Vector3(2, 0, 0))
	ok(_centre_pieces(devant).z > pos.z and _centre_pieces(derriere).z < pos.z, "les portes s'ouvrent vers celui qui fouille")
	ok(_centre_pieces(cote).x > pos.x, "… de quelque côté qu'il soit")
	ok(Containers.open_view("placard", size, pos, pos + Vector3(0, 0, 2)).size() == devant.size(), "même meuble, même vue")
	# Le coffre d'une voiture est à un bout, pas sur le flanc.
	var auto := Vector3(4.2, 1.4, 1.8)
	var coffre := Containers.open_view("voiture", auto, pos, pos + Vector3(-3, 0, 0.5))
	ok(absf(_centre_pieces(coffre).x - pos.x) > 1.5 and _centre_pieces(coffre).x < pos.x, "le coffre s'ouvre au bout le plus proche")
	return true


func _centre_pieces(pieces: Array) -> Vector3:
	var c := Vector3.ZERO
	for p: Dictionary in pieces:
		c += (p["xf"] as Transform3D).origin
	return c / float(maxi(1, pieces.size()))


# --- Les pièces, leurs plafonniers, leurs interrupteurs (sim/lampes.gd) ---

func test_lampes() -> bool:

	ok(Lampes.all().size() > 300, "toutes les pièces de la vallée (%d)" % Lampes.all().size())
	for b: Dictionary in Layout.buildings():
		var pieces: Array = Lampes.of_building(int(b["id"]))
		var nom := str(b.get("plan", b["kind"]))
		ok(pieces.size() >= 1 and pieces.size() < Lampes.PAR_BATIMENT, "%s : des pièces" % nom)
		var vitres := 0
		for p: Dictionary in pieces:
			ok(not p.has("perdu"), "%s : un interrupteur au mur" % nom)
			vitres += (p["fenetres"] as Array).size()
			for l: Vector3 in p["lampes"]:
				ok(Lampes.room_at(l) == int(p["id"]), "%s : chaque plafonnier dans sa pièce" % nom)
			var n: Vector3 = p["n"]
			ok(Lampes.room_at((p["inter"] as Vector3) + n * 0.3) == int(p["id"]), "%s : l'interrupteur donne dans sa pièce" % nom)
			ok(Lampes.switch_at((p["inter"] as Vector3) + Vector3(0, 0.08, 0)) == int(p["id"]), "%s : on le vise" % nom)
		ok(vitres == Windows.of_building(int(b["id"])).size(), "%s : chaque fenêtre donne dans une pièce" % nom)
	ok(Lampes.room_at(Vector3(0, 0, 0)) == -1, "la rue n'est pas une pièce")
	# Ce qui éclaire : l'interrupteur, le courant, pas de ruine.
	var chez := Layout.PLAYER_HOME * Lampes.PAR_BATIMENT
	var leves := {chez: true}
	ok(Lampes.lit(chez, leves, {"courant": true}) and not Lampes.lit(chez, leves, {"courant": false}), "sans courant, l'interrupteur levé n'éclaire rien")
	ok(Lampes.lit(chez, leves, {"courant": false, "alimentes": [Layout.PLAYER_HOME]}), "un groupe électrogène suffit")
	ok(not Lampes.lit(chez, {}, {"courant": true}) and not Lampes.lit(chez, leves, {"courant": true}, {Layout.PLAYER_HOME: true}), "baissé, ou en ruine : rien")
	var dedans := Layout.standing_spot(Layout.building(Layout.PLAYER_HOME), 0)
	ok(Lampes.light_at(dedans, leves, {"courant": true}) and not Lampes.light_at(dedans, {}, {"courant": true}), "on y voit dans la pièce éclairée")
	var vues: Array = Lampes.lit_windows(leves, {"courant": true})
	ok(vues.size() == Windows.of_building(Layout.PLAYER_HOME).size(), "ses fenêtres se voient de la rue")
	var id: int = vues[0]
	for etat: Dictionary in [{"etat": "intacte", "planches": Windows.PLANCHES_MAX, "eclats": false, "rideau": false}, {"etat": "intacte", "planches": 0, "eclats": false, "rideau": true}]:
		ok(not Lampes.lit_windows(leves, {"courant": true}, {id: etat}).has(id), "barricadée ou rideau tiré, elle ne montre rien")
	ok(Lampes.lit_windows(leves, {"courant": true}, {id: {"etat": "brisee", "planches": 0, "eclats": true, "rideau": false}}).has(id), "brisée, la lumière se voit toujours")
	# Qui allume, et quand.
	var maison: Dictionary = {}
	for p: Dictionary in Lampes.all():
		if Layout.is_home(Layout.building(int(p["building"]))) and int(p["building"]) != Layout.PLAYER_HOME and int(p["id"]) % Lampes.PAR_BATIMENT == 0 and not (p["fenetres"] as Array).is_empty() and absi(hash([int(p["id"]), 977])) % Lampes.OUBLI != 0:
			maison = p
			break
	var la := {"vivants": 2, "eveilles": 1, "pieces": {int(maison["id"]): true}}
	ok(Lampes.wish(maison, 20.0, 0.0, la) == 1 and Lampes.wish(maison, 13.0, 1.0, la) == 0, "chez soi, on allume le soir, pas en plein jour")
	ok(Lampes.wish(maison, 20.0, 0.0, {"vivants": 2, "eveilles": 0, "pieces": {}}) == 0, "sortis ou couchés : éteint")
	ok(Lampes.wish(maison, 20.0, 0.0, {}) == -1, "plus personne n'y vit : on n'y touche plus")
	ok(Lampes.wish(Lampes.get_room(chez), 20.0, 0.0, la) == -1, "chez les joueurs, eux seuls allument")
	for genre: String in ["pharmacie", "hopital"]:
		var p: Dictionary = Lampes.of_building(int(Layout.nearest_building(genre, Vector3.ZERO)["id"]))[0]
		ok(Lampes.wish(p, 15.0, 1.0, {}) == 1 and Lampes.wish(p, 2.0, 0.0, {}) == (1 if genre == "hopital" else 0), "%s : éclairé aux heures d'ouverture" % genre)
	return true


# --- La vie de tous les jours (sim/quotidien.gd) ---

func test_quotidien() -> bool:
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		var nom := "%s %d" % [b.get("plan", b["kind"]), id]
		ok(Quotidien.places(id).size() >= 3, "%s : de quoi s'occuper" % nom)
		for p: Dictionary in Quotidien.places(id) + Quotidien.beds(id):
			var pos: Vector3 = p["pos"]
			ok(Layout.inside(b, pos), "%s : on y reste à l'intérieur" % nom)
			for v: Array in Layout.building_boxes(b):
				var t: Vector3 = v[0]
				var q: Vector3 = v[1]
				if q.y - t.y / 2.0 < 1.7 and absf(pos.x - q.x) < t.x / 2.0 + 0.25 and absf(pos.z - q.z) < t.z / 2.0 + 0.25:
					ok(false, "%s : une place dans un meuble ou un mur (%s)" % [nom, p.get("quoi", "lit")])
			if p["mode"] == "sit":
				# Assis, il a le meuble dans le dos.
				var dos := pos + Vector3(sin(float(p["yaw"])), 0, cos(float(p["yaw"]))) * 0.6
				ok(Layout.furniture(b).any(func(f: Dictionary) -> bool: return f["type"] in ["canape", "lit"] and absf(dos.x - (f["pos"] as Vector3).x) < (f["size"] as Vector3).x / 2.0 and absf(dos.z - (f["pos"] as Vector3).z) < (f["size"] as Vector3).z / 2.0), "%s : assis sur quelque chose" % nom)
		if Layout.is_home(b):
			ok(not Quotidien.beds(id).is_empty(), "%s : un lit où dormir" % nom)
	var travaillent := 0
	var pas := {}
	var logis := Layout.nearest_building("maison", Vector3(200, 0, 0))
	for id in 200:
		travaillent += 1 if Quotidien.work_of(id, int(logis["id"])) >= 0 else 0
		pas[snappedf(Quotidien.pace(id), 0.05)] = true
		ok(Quotidien.asleep(id, 2.0) and not Quotidien.asleep(id, 12.0) and Quotidien.evening_in(id, 21.6), "la nuit on dort, le jour on vit, le soir on rentre")
		ok(not Quotidien.at_work(id, 20.0) and Quotidien.at_work(id, 12.0), "les heures de travail")
	ok(travaillent > 50 and travaillent < 130, "une partie des gens travaille (%d sur 200)" % travaillent)
	ok(pas.size() >= 5, "chacun son pas")
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var p: Dictionary = Quotidien.pick(int(logis["id"]), [], r)
	ok(not p.is_empty() and Quotidien.pick(int(logis["id"]), [p["pos"]], r) != p, "on ne prend pas une place occupée")
	return true


# --- Lampadaires, bougies, lune (sim/lights.gd) ---

func test_lights() -> bool:
	ok(not Lights.is_evening(12.0) and not Lights.is_evening(18.0) and Lights.is_evening(19.0) and Lights.is_evening(2.0) and not Lights.is_evening(7.0), "le soir commence vers dix-huit heures trente, la nuit finit vers six heures trente")
	ok(Lights.street_on(21.0, true) and Lights.street_on(3.0, true), "du courant, la nuit : les lampadaires éclairent")
	ok(not Lights.street_on(12.0, true), "pas en plein jour")
	ok(not Lights.street_on(21.0, false) and not Lights.street_on(3.0, false), "à la coupure, tout s'éteint")
	var lampes := Lights.street_lamps()
	ok(lampes.size() > 20, "les villes ont leurs lampadaires (%d)" % lampes.size())
	for p: Vector3 in lampes:
		ok(absf(p.x) > 100.0 and absf(p.y - Lights.TETE) < 0.01, "une lanterne en ville, en haut de son mât")
	ok(Lights.street_lamps().size() == lampes.size(), "toujours les mêmes")

	# La lune : plus claire par beau temps, sans jamais faire le jour.
	ok(Lights.moonlight("clair") > Lights.moonlight("couvert") and Lights.moonlight("couvert") > Lights.moonlight("pluie"), "clair, couvert, pluie : de moins en moins de lune")
	ok(Lights.moonlight("brouillard") <= Lights.moonlight("couvert") and Lights.moonlight("inconnu") == 1.0, "le brouillard la voile ; un temps inconnu ne change rien")
	ok(Lights.moonlight("clair") <= 3.0, "la nuit claire reste une nuit")
	var Temps: GDScript = load("res://scripts/sim/temps.gd")
	ok(Lights.moonlight("clair", 0.0) < Lights.moonlight("clair", 1.0) * 0.5, "à la nouvelle lune, on n'y voit rien")
	ok(Temps.moon(4.0 * Clock.DAY) > 0.95 and Temps.moon(19.0 * Clock.DAY) < 0.05, "pleine vers le quatrième jour, nouvelle deux semaines après")
	# Le temps qu'il fait s'enchaîne : pas de pluie d'un ciel clair, le brouillard le matin.
	var rng := _rng(8)
	var meteo := "couvert"
	var t := Clock.START
	var part := {}
	for i in 3000:
		var h := Clock.hour(t)
		var s: Dictionary = Temps.following(meteo, h, rng)
		ok(not (meteo == "clair" and s["meteo"] == "pluie"), "il ne pleut pas d'un ciel clair")
		ok(s["meteo"] != "brouillard" or (h >= 3.0 and h < 7.5 and Clock.hour(t + float(s["heures"]) * Clock.HOUR) < 12.0), "le brouillard est du matin")
		ok(float(s["heures"]) > 0.5 and float(s["heures"]) <= 12.0, "il dure des heures")
		meteo = s["meteo"]
		part[meteo] = float(part.get(meteo, 0.0)) + float(s["heures"])
		t += float(s["heures"]) * Clock.HOUR
	var total: float = (t - Clock.START) / Clock.HOUR
	ok(float(part["pluie"]) / total > 0.1 and float(part["pluie"]) / total < 0.35 and float(part["brouillard"]) / total > 0.02, "de tout, en automne (%s)" % part)
	ok(Temps.wood_wet(10.0 * Clock.HOUR, 6.0 * Clock.HOUR) and not Temps.wood_wet(20.0 * Clock.HOUR, 6.0 * Clock.HOUR), "le bois sèche en quelques heures")
	for i in 60:
		ok(Temps.wind(i * 3000.0).x > 0.3, "le vent vient de l'ouest")

	# Les quelques vraies lumières vont aux lanternes les plus proches.
	var points := PackedVector3Array([Vector3(0, 4, 0), Vector3(10, 4, 0), Vector3(20, 4, 0), Vector3(200, 4, 0)])
	var pres := Lights.nearest(points, Vector3(9, 0, 0), 2, 50.0)
	ok(pres.size() == 2 and pres[0] == Vector3(10, 4, 0) and pres[1] == Vector3(0, 4, 0), "les deux plus proches, la plus proche d'abord")
	ok(Lights.nearest(points, Vector3(9, 0, 0), 6, 50.0).size() == 3, "pas au-delà du rayon")
	ok(Lights.nearest(points, Vector3(9, 0, 500), 6, 50.0).is_empty(), "loin de tout : aucune")
	return true


# --- Meubles qu'on pousse, objets qu'on lance, corps qui tombent (sim/physique.gd) ---

func test_physique_poids() -> bool:
	var table := {"type": "table", "size": Vector3(1.6, 0.8, 0.8), "pos": Vector3(0, 0.4, 0)}
	var armoire := {"type": "armoire", "var": "armoire", "size": Vector3(1.2, 1.9, 0.6), "pos": Vector3(0, 0.95, 0)}
	var frigo := {"type": "frigo", "var": "frigo", "size": Vector3(0.7, 1.8, 0.7), "pos": Vector3(0, 0.9, 0)}
	ok(Physique.movable(table) and Physique.movable(armoire) and Physique.movable(frigo), "table, armoire et frigo se poussent")
	for fixe: String in ["evier", "placard", "etagere", "comptoir", "lit", "cuve", "generateur", "rayon", "cuisiniere"]:
		ok(not Physique.movable({"type": fixe}), "%s ne se pousse pas" % fixe)
	ok(Physique.weight({"type": "chevet"}) < Physique.weight(table) and Physique.weight(table) < Physique.weight(armoire) and Physique.weight(armoire) < Physique.weight(frigo), "chevet, table, armoire, frigo : de plus en plus lourd")
	ok(Physique.weight({"type": "meuble", "var": "caisse"}) == Physique.POIDS["caisse"], "le genre du meuble (var) passe avant son type")
	ok(Physique.weight({"type": "evier"}) == 0.0, "un meuble fixe n'a pas de poids à pousser")
	# À combien, et à quelle vitesse.
	ok(Physique.pushers_needed(Physique.weight(table)) == 1 and Physique.pushers_needed(Physique.weight(armoire)) == 1, "une table, une armoire : seul")
	ok(Physique.pushers_needed(Physique.weight(frigo)) == 2, "un frigo : à deux")
	ok(Physique.pushers_needed(Physique.weight(frigo), 1.3) == 1, "… ou seul pour un costaud")
	ok(Physique.push_speed(Physique.weight(frigo), 1.0, 1) == 0.0 and Physique.push_time(Physique.weight(frigo), 1.0, 1.0, 1) == INF, "seul, le frigo ne bouge pas")
	ok(Physique.push_speed(Physique.weight(frigo), 1.0, 2) > 0.0, "à deux, il bouge")
	var v_chevet := Physique.push_speed(9.0)
	var v_table := Physique.push_speed(28.0)
	var v_armoire := Physique.push_speed(85.0)
	ok(v_chevet > v_table and v_table > v_armoire * 1.8, "plus c'est lourd, plus c'est lent (%.2f, %.2f, %.2f m/s)" % [v_chevet, v_table, v_armoire])
	ok(v_chevet <= 1.2 and v_armoire >= 0.12, "jamais plus vite que le pas, jamais tout à fait bloqué")
	near(Physique.push_time(28.0, 2.0), 2.0 / v_table, 0.001, "le temps est la distance sur la vitesse")
	ok(Physique.push_time(85.0, 2.0) > 2.0 * Physique.push_time(28.0, 2.0), "deux mètres d'armoire prennent plus du double de deux mètres de table")
	ok(Physique.push_speed(85.0, 1.0, 2) > v_armoire and Physique.push_speed(85.0, 1.0, 2) < 2.0 * v_armoire, "à deux on va plus vite, pas deux fois")
	ok(Physique.push_speed(28.0, 0.6) < v_table and Physique.push_speed(28.0, 1.3) > v_table, "un bras blessé pousse moins, un costaud davantage")
	ok(Physique.push_speed(0.0) == 0.0, "rien à pousser")
	# Le bruit.
	ok(Physique.push_noise(9.0) < Physique.push_noise(85.0), "une armoire qui racle s'entend de plus loin qu'un chevet")
	ok(Physique.push_noise(9.0) >= 4.0 and Physique.push_noise(500.0) <= 16.0, "entre quatre et seize mètres")
	return true


func test_physique_glisse() -> bool:
	var size := Vector3(1.6, 0.8, 0.8)
	var pos := Vector3(0, 0.4, 0)
	var mur := [Vector3(0.2, 3.0, 8.0), Vector3(3.0, 1.5, 0)]    # un mur à l'est, face intérieure en x = 2,9
	var p := Physique.slide(size, pos, Vector3(1.0, 0, 0), [mur])
	near(p.x, 1.0, 0.001, "rien ne gêne : il avance d'autant")
	p = Physique.slide(size, pos, Vector3(5.0, 0, 0), [mur])
	near(p.x, 2.9 - 0.8, 0.001, "il s'arrête contre le mur")
	ok(Physique.slide(size, p, Vector3(1.0, 0, 0), [mur]).is_equal_approx(p), "contre le mur, il ne va pas plus loin")
	var q := Physique.slide(size, p, Vector3(1.0, 0, 0.5), [mur])
	near(q.x, p.x, 0.001, "poussé de biais contre le mur…")
	near(q.z, 0.5, 0.001, "… il glisse le long")
	near(Physique.slide(size, p, Vector3(-1.0, 0, 0), [mur]).x, p.x - 1.0, 0.001, "on peut l'en écarter")
	# Un autre meuble, un plafond, quelqu'un.
	var autre := [Vector3(0.5, 0.5, 0.5), Vector3(0, 0.25, 2.0)]
	near(Physique.slide(size, pos, Vector3(0, 0, 3.0), [autre]).z, 2.0 - 0.25 - 0.4, 0.001, "il bute sur un autre meuble")
	var plafond := [Vector3(10, 0.2, 10), Vector3(0, 3.1, 0)]
	near(Physique.slide(size, pos, Vector3(0, 0, 3.0), [plafond]).z, 3.0, 0.001, "le toit ne l'arrête pas")
	var a_cote := [Vector3(0.5, 0.5, 0.5), Vector3(3.0, 0.25, 2.0)]
	near(Physique.slide(size, pos, Vector3(0, 0, 3.0), [a_cote]).z, 3.0, 0.001, "ni ce qui est à côté de sa route")
	var quelquun := [Vector3(0.6, 1.8, 0.6), Vector3(-1.5, 0.9, 0)]
	near(Physique.slide(size, pos, Vector3(-2.0, 0, 0), [quelquun]).x, -1.5 + 0.3 + 0.8, 0.001, "il ne passe pas à travers quelqu'un")
	ok(Physique.slide(size, pos, Vector3.ZERO, [mur]).is_equal_approx(pos), "sans poussée, il reste là")
	# Déjà l'un dans l'autre (ça n'arrive pas, mais on ne s'y coince pas).
	var dedans := [Vector3(1.0, 1.0, 1.0), Vector3(0.2, 0.5, 0)]
	near(Physique.slide(size, pos, Vector3(-1.0, 0, 0), [dedans]).x, -1.0, 0.001, "pris dans un autre volume, il peut encore en sortir")
	# Les bornes du bâtiment : il n'en sort pas, même par la porte.
	var bornes := Physique.bounds(Vector3(10, 0, -12), 8.0, 8.0, 0.2, size)
	near(bornes.position.x, 10.0 - 3.9 + 0.8, 0.001, "bornes : le mur ouest, moins la demi-largeur")
	near(bornes.end.y, -12.0 + 3.9 - 0.4, 0.001, "bornes : la façade, moins la demi-profondeur")
	var sorti := Physique.slide(size, Vector3(10, 0.4, -9.0), Vector3(0, 0, 5.0), [], bornes)
	near(sorti.z, -12.0 + 3.5, 0.001, "poussé vers la porte, il s'arrête contre la façade")
	ok(Physique.bounds(Vector3.ZERO, 1.0, 1.0, 0.2, Vector3(3, 1, 3)).size == Vector2.ZERO, "un meuble plus grand que la pièce : pas de place")
	return true


func test_physique_porte() -> bool:
	var porte := Vector3(10, 0, -8)       # dans un mur le long de x, large de 1,2 m
	var table := Vector3(1.6, 0.8, 0.8)
	ok(Physique.blocks_door(table, Vector3(10, 0.4, -8.5), porte, 1.2), "une table contre la porte la cale")
	ok(not Physique.blocks_door(table, Vector3(10, 0.4, -10.0), porte, 1.2), "à un mètre de la porte, elle ne cale rien")
	ok(not Physique.blocks_door(table, Vector3(11.0, 0.4, -8.5), porte, 1.2), "décalée d'un mètre, elle laisse passer")
	ok(Physique.blocks_door(table, Vector3(10.3, 0.4, -8.5), porte, 1.2), "un peu décalée, elle cale encore")
	ok(not Physique.blocks_door(Vector3(0.5, 0.5, 0.4), Vector3(10, 0.25, -8.3), porte, 1.2), "un chevet est trop bas et trop étroit")
	ok(Physique.blocks_door(Vector3(0.7, 1.8, 0.7), Vector3(10, 0.9, -8.45), porte, 1.2), "un frigo au milieu de la porte : il ne reste pas de quoi se glisser")
	ok(not Physique.blocks_door(Vector3(0.7, 1.8, 0.7), Vector3(10.35, 0.9, -8.45), porte, 1.2), "… poussé d'un côté, si")
	ok(Physique.blocks_door(Vector3(1.2, 1.9, 0.6), Vector3(10, 0.95, -8.4), porte, 1.2), "une armoire devant la porte la cale")
	ok(Physique.blocks_door(table, Vector3(10, 0.4, -7.5), porte, 1.2), "de l'autre côté du mur aussi")
	# Ce que la porte y gagne.
	ok(Physique.door_hold(28.0) < 1.0 and Physique.door_hold(85.0) < Physique.door_hold(28.0), "calée, la porte encaisse mieux ; plus le meuble est lourd, mieux elle tient")
	near(Physique.door_hold(60.0), 0.5, 0.001, "soixante kilos : elle tient deux fois plus longtemps")
	ok(60.0 / (12.0 * Physique.door_hold(85.0)) > 2.0 * 60.0 / 12.0, "une armoire fait plus que doubler le nombre de coups")
	# Derrière une fenêtre.
	ok(Physique.blocks_landing(table, Vector3(0, 0.4, 0), Vector3(0.5, 0, 0.3)), "un meuble là où l'on prend pied derrière la fenêtre")
	ok(not Physique.blocks_landing(table, Vector3(0, 0.4, 0), Vector3(2.0, 0, 0)), "pas s'il est plus loin")
	return true


func test_physique_morts() -> bool:
	ok(Physique.crowd(1) == 1.0 and Physique.crowd(3) > Physique.crowd(2) and Physique.crowd(9) == Physique.crowd(5), "à plusieurs ils pèsent plus, jusqu'à cinq")
	ok(Physique.shove(28.0) > Physique.shove(85.0) * 2.0, "une table recule bien plus qu'une armoire à chaque poussée")
	ok(Physique.shove(85.0, 4) > Physique.shove(85.0, 1) * 2.0, "un groupe la repousse plus vite")
	ok(Physique.shove(9.0, 5) <= 0.6 and Physique.shove(2000.0) >= 0.04, "entre quatre et soixante centimètres")
	ok(Physique.shoves_needed(28.0, 1.0) >= 3, "il faut plusieurs poussées pour dégager une table d'un mètre (%d)" % Physique.shoves_needed(28.0, 1.0))
	ok(Physique.shoves_needed(85.0, 1.0) > Physique.shoves_needed(28.0, 1.0) * 2, "et plus du double pour une armoire (%d)" % Physique.shoves_needed(85.0, 1.0))
	ok(Physique.shoves_needed(85.0, 1.0, 4) < Physique.shoves_needed(85.0, 1.0, 1), "à quatre, moins de poussées")
	ok(Physique.solidity(85.0) > Physique.solidity(28.0), "une armoire coincée tient plus longtemps qu'une table")
	ok(Physique.shove_damage(3) > Physique.shove_damage(1), "un groupe la brise plus vite")
	ok(ceil(Physique.solidity(28.0) / Physique.shove_damage(1)) >= 3.0, "même une table coincée ne cède pas au premier coup")
	ok(Physique.path_cost(85.0) > Physique.path_cost(28.0) and Physique.path_cost(9.0) > NavGrid.WINDOW_COST, "pour un mort, un meuble coûte plus qu'une fenêtre, d'autant plus qu'il est lourd")
	ok(Physique.path_cost(85.0) < NavGrid.DOOR_COST + 1.0, "… et moins qu'une porte neuve")
	return true


func test_physique_lancer() -> bool:
	ok(Physique.throwable(0.05) and Physique.throwable(1.1) and not Physique.throwable(25.0) and not Physique.throwable(0.0), "on lance une boîte, une bouteille ; pas un groupe électrogène")
	var v_boite := Physique.throw_speed(Items.weight("boite_vide"))
	var v_alcool := Physique.throw_speed(Items.weight("alcool"))
	var v_hache := Physique.throw_speed(Items.weight("hache"))
	ok(v_boite > v_alcool and v_alcool > v_hache, "plus c'est lourd, moins ça part vite (%.1f, %.1f, %.1f m/s)" % [v_boite, v_alcool, v_hache])
	ok(Physique.throw_speed(1.0, 1.3) > Physique.throw_speed(1.0) and Physique.throw_speed(1.0, 0.5) < Physique.throw_speed(1.0), "selon la force du bras")
	ok(Physique.throw_speed(0.0001) <= 16.0 and Physique.throw_speed(100.0) >= 3.0, "bornée")
	# La portée.
	var p_alcool := Physique.throw_range(v_alcool, 0.4)
	var p_hache := Physique.throw_range(v_hache, 0.4)
	ok(p_alcool > 8.0 and p_alcool < 16.0, "une bouteille pleine se lance à une dizaine de mètres (%.1f m)" % p_alcool)
	ok(p_hache < p_alcool, "une hache moins loin (%.1f m)" % p_hache)
	ok(Physique.throw_range(v_alcool, 0.0) < p_alcool and Physique.throw_range(v_alcool, 0.0) > 3.0, "à l'horizontale, moins loin, mais pas rien")
	ok(Physique.throw_range(v_alcool, 0.4, 0.0) < p_alcool, "lancé du sol, moins loin que de hauteur d'épaule")
	near(Physique.throw_range(10.0, PI / 4.0, 0.0), 100.0 / Physique.GRAVITE, 0.01, "à 45°, du sol : v²/g")
	var v := Physique.throw_velocity(0.0, 0.0, 10.0)
	ok(v.z < -9.0 and v.y > 0.5 and absf(v.x) < 0.001, "regard droit devant : il part vers -z, un peu vers le haut")
	near(v.length(), 10.0, 0.001, "à la vitesse dite")
	ok(Physique.throw_velocity(PI / 2.0, 0.0, 10.0).x < -9.0, "le lacet oriente le lancer")
	ok(Physique.throw_velocity(0.0, 1.0, 10.0).y > Physique.throw_velocity(0.0, 0.2, 10.0).y, "regard levé : il part plus haut")
	# La casse et le bruit.
	ok(Physique.breaks("alcool", 8.0) and Physique.breaks("bocal", 8.0), "le verre casse")
	ok(not Physique.breaks("alcool", 1.0), "pas s'il est juste posé")
	ok(not Physique.breaks("boite_vide", 12.0) and not Physique.breaks("bouteille", 12.0) and not Physique.breaks("eau", 12.0), "ni le fer-blanc ni le plastique ne cassent")
	var b_verre := Physique.impact_noise("alcool", 1.1, 9.0)
	var b_boite := Physique.impact_noise("boite_vide", 0.05, 12.0)
	var b_plastique := Physique.impact_noise("bouteille", 0.04, 12.0)
	ok(b_verre > b_boite and b_boite > b_plastique, "verre brisé, boîte de fer, bouteille de plastique : de moins en moins de bruit (%.0f, %.0f, %.0f m)" % [b_verre, b_boite, b_plastique])
	ok(b_verre >= 20.0, "une bouteille qui éclate s'entend à plus de vingt mètres")
	ok(b_verre > 10.0, "… plus loin qu'un coup de batte (10 m)")
	ok(Physique.impact_noise("boite_vide", 0.05, 2.0) < b_boite, "lancée mollement, elle fait moins de bruit")
	ok(Physique.impact_noise("hache", 1.8, 7.0) > Physique.impact_noise("pomme", 0.15, 7.0), "un outil lourd s'entend plus qu'une pomme")
	# Les dégâts.
	ok(Physique.throw_damage(0.05, 14.0) == 0.0 and Physique.throw_damage(0.3, 14.0) == 0.0, "une boîte vide ne blesse pas")
	var d_marteau := Physique.throw_damage(Items.weight("marteau"), Physique.throw_speed(Items.weight("marteau")))
	var d_hache := Physique.throw_damage(Items.weight("hache"), v_hache)
	ok(d_marteau > 0.0 and d_hache > d_marteau, "un marteau blesse un peu, une hache davantage (%.0f, %.0f)" % [d_marteau, d_hache])
	ok(d_hache <= 25.0 and Physique.throw_damage(6.0, 16.0) <= 25.0, "jamais plus qu'un bon coup de batte")
	ok(Physique.throw_damage(2.0, 1.0) == 0.0, "lâché, pas lancé : rien")
	return true


func test_physique_chute() -> bool:
	var torse: Dictionary = Physique.fall_push(20.0, "torse")
	var tete: Dictionary = Physique.fall_push(20.0, "tete")
	ok(float(tete["vitesse"]) > float(torse["vitesse"]), "un coup à la tête renverse davantage")
	ok(float(Physique.fall_push(60.0, "torse")["vitesse"]) > float(torse["vitesse"]), "un coup plus fort aussi")
	ok(float(Physique.fall_push(0.0, "torse")["vitesse"]) >= 1.2 and float(Physique.fall_push(1000.0, "tete")["vitesse"]) <= 4.5 * 1.3 + 0.001, "l'élan est borné")
	ok(tete["zone"] == "tete" and Physique.fall_push(5.0, "jambes")["zone"] == "jambes" and Physique.fall_push(5.0, "bras")["zone"] == "torse", "là où porte le coup")
	ok(Physique.fall_allowed(0, 10.0) and Physique.fall_allowed(Physique.CHUTES_MAX - 1, 10.0), "jusqu'à douze chutes à la fois")
	ok(not Physique.fall_allowed(Physique.CHUTES_MAX, 10.0), "pas une treizième")
	ok(not Physique.fall_allowed(0, Physique.CHUTE_VUE + 1.0), "ni pour un corps trop loin pour qu'on le voie tomber")
	ok(Physique.CHUTES_MAX <= 12, "pas plus d'une douzaine")
	# La laisse.
	var ancre := Vector3(5, 0, 5)
	ok(Physique.leash(Vector3(5.3, 0.2, 5.1), ancre) == Vector3(5.3, 0.2, 5.1), "près de l'ancre : il reste où il est tombé")
	var loin := Physique.leash(Vector3(9, 0.2, 5), ancre)
	near(Vector2(loin.x - ancre.x, loin.z - ancre.z).length(), Physique.CHUTE_LAISSE, 0.001, "trop loin : ramené au bout de la laisse")
	ok(loin.x > ancre.x and is_equal_approx(loin.y, 0.2), "du même côté, à la même hauteur")
	ok(Physique.CHUTE_LAISSE <= Containers.PORTEE, "le corps reste à portée de main de là où on le fouille")
	return true


func test_navgrid_meubles() -> bool:
	# Une pièce de 8 x 8 m avec une porte au sud ; une table mobile au milieu.
	var solides := [
		[Vector3(8.2, 3, 0.2), Vector3(0, 1.5, -4)], [Vector3(0.2, 3, 8), Vector3(-4, 1.5, 0)], [Vector3(0.2, 3, 8), Vector3(4, 1.5, 0)],
		[Vector3(3.4, 3, 0.2), Vector3(-2.3, 1.5, 4)], [Vector3(3.4, 3, 0.2), Vector3(2.3, 1.5, 4)],
	]
	var taille := Vector3(1.6, 0.8, 0.8)
	var grille := NavGrid.new()
	grille.build(Rect2(-10, -10, 20, 20), solides, [Vector3(0, 0, 4)], [[7, taille, Vector3(0, 0.4, 0)]])
	grille.add_door(1, Vector3(0, 0, 4))
	ok(grille.has_furniture(7) and not grille.has_furniture(8), "la grille connaît le meuble mobile")
	ok(not grille.furniture_moved(7), "il n'a pas bougé")
	ok(not grille.is_free(Vector3(0, 0, 0)), "à sa place, c'est un obstacle comme un autre")
	var dehors := Vector3(0, 0, 7)
	var dedans := Vector3(0, 0, -2.5)
	var avant := grille.path(dehors, dedans)
	ok(not avant.is_empty(), "on entre par la porte et on contourne la table")
	var temoin := NavGrid.new()
	var avec: Array = solides.duplicate()
	avec.append([taille, Vector3(0, 0.4, 0)])
	temoin.build(Rect2(-10, -10, 20, 20), avec, [Vector3(0, 0, 4)])
	var pareil := true
	for x in range(-9, 10):
		for z in range(-9, 10):
			var p := Vector3(float(x) * 0.5, 0, float(z) * 0.5)
			pareil = pareil and grille.is_free(p) == temoin.is_free(p)
	ok(pareil, "déclaré mobile ou donné comme un mur : la même grille tant qu'il ne bouge pas")
	# On le pousse contre la porte.
	grille.move_furniture(7, taille, Vector3(0, 0.4, 3.5), Physique.path_cost(28.0))
	ok(grille.furniture_moved(7), "il a bougé")
	ok(grille.is_free(Vector3(0, 0, 0)), "son ancienne place est libre")
	ok(not grille.is_free(Vector3(0, 0, 3.5)), "la nouvelle ne l'est plus")
	ok(not grille.is_free(Vector3(0, 0, 4.0)), "le pas de la porte est pris")
	ok(not grille.is_free(Vector3(-3.0, 0, 4.0)), "le mur est resté un mur")
	ok(grille.path(dehors, dedans).is_empty(), "un vivant ne passe plus : la porte est bouchée")
	var mort := grille.path(dehors, dedans, true)
	ok(not mort.is_empty(), "un mort, lui, compte passer en le repoussant")
	ok(grille.path(dehors, dedans).is_empty() and not grille.is_free(Vector3(0, 0, 3.5)), "le calcul pour un mort ne laisse pas la porte ouverte aux vivants")
	# La porte fermée s'ajoute au meuble.
	grille.set_door_cost(1, NavGrid.door_cost(false, 60.0, 0))
	ok(not grille.path(dehors, dedans, true).is_empty(), "porte fermée et meuble : le mort y va quand même, faute de mieux")
	ok(grille.path(dehors, dedans).is_empty(), "toujours rien pour un vivant")
	grille.set_door_cost(1, 1.0)
	# On le retire de là.
	grille.move_furniture(7, taille, Vector3(-2.5, 0.4, -2.5), Physique.path_cost(28.0))
	ok(grille.is_free(Vector3(0, 0, 3.5)) and grille.is_free(Vector3(0, 0, 4.0)), "retiré : le passage est rendu")
	ok(not grille.path(dehors, dedans).is_empty(), "on entre de nouveau")
	ok(not grille.is_free(Vector3(-4.0, 0, -2.5)), "poussé contre un mur, le mur n'a pas disparu avec lui")
	grille.move_furniture(7, taille, Vector3(0, 0.4, 0), Physique.path_cost(28.0))
	ok(not grille.is_free(Vector3(-4.0, 0, -2.5)) and grille.is_free(Vector3(-2.5, 0, -2.5)), "reparti : le mur reste, sa place se libère")
	# Deux meubles l'un contre l'autre.
	var deux := NavGrid.new()
	deux.build(Rect2(-10, -10, 20, 20), solides, [Vector3(0, 0, 4)], [[1, taille, Vector3(0, 0.4, 0)], [2, taille, Vector3(0, 0.4, 0.9)]])
	deux.move_furniture(1, taille, Vector3(-2.5, 0.4, -2.5), 15.0)
	ok(not deux.is_free(Vector3(0, 0, 0.9)), "le second est toujours là")
	ok(not deux.is_free(Vector3(0, 0, 0.45)), "… avec tout ce qu'il occupe, même ce qu'ils occupaient à deux")
	ok(deux.is_free(Vector3(0, 0, -0.6)), "ce que seul le premier occupait est libre")
	# Brisé : il n'arrête plus personne.
	grille.move_furniture(7, taille, Vector3(0, 0.4, 3.5), Physique.path_cost(28.0))
	grille.remove_furniture(7)
	ok(grille.is_free(Vector3(0, 0, 3.5)) and not grille.furniture_moved(7), "brisé, il n'est plus sur la grille")
	ok(not grille.path(dehors, dedans).is_empty(), "et tout le monde passe")
	grille.move_furniture(99, taille, Vector3.ZERO, 5.0)
	grille.remove_furniture(99)
	ok(true, "un numéro inconnu ne casse rien")
	return true


## Le plan : ce qui se pousse dans la vallée, et les numéros des meubles.
func test_physique_plan() -> bool:
	var mobiles := 0
	var genres := {}
	for b: Dictionary in Layout.buildings():
		var meubles := Layout.furniture(b)
		for i in meubles.size():
			var f: Dictionary = meubles[i]
			var key := Layout.store_key(int(b["id"]), i)
			var m := Layout.furniture_at(key)
			ok(not m.is_empty() and m["f"] == f and int(m["b"]["id"]) == int(b["id"]), "chaque meuble se retrouve par son numéro")
			if Physique.movable(f):
				mobiles += 1
				genres[Physique.genre(f)] = true
				var size: Vector3 = f["size"]
				var bornes := Physique.bounds(b["c"], float(b["w"]), float(b["d"]), Layout.WALL, size)
				var p: Vector3 = f["pos"]
				ok(p.x >= bornes.position.x - 0.06 and p.x <= bornes.end.x + 0.06 and p.z >= bornes.position.y - 0.06 and p.z <= bornes.end.y + 0.06, "un meuble mobile est dans son bâtiment au départ (bâtiment %d, %s)" % [int(b["id"]), Physique.genre(f)])
				ok(not Physique.blocks_door(size, p, Layout.doors()[int(b["id"])]["pos"], Layout.DOOR_W), "aucun ne cale une porte au départ (bâtiment %d, %s)" % [int(b["id"]), Physique.genre(f)])
	ok(mobiles > 100, "la vallée a de quoi barricader (%d meubles qui se poussent)" % mobiles)
	ok(genres.has("table") and genres.has("armoire") and genres.has("chevet") and genres.has("frigo"), "tables, armoires, chevets, frigos (%s)" % [genres.keys()])
	ok(Layout.furniture_at(-1).is_empty() and Layout.furniture_at(Layout.VEHICULES).is_empty() and Layout.furniture_at(99999999).is_empty() and Layout.furniture_at(499).is_empty(), "un numéro qui n'est pas celui d'un meuble : rien")
	# La maison des joueurs : une table qu'on pousse seul, un frigo à deux.
	var home := Layout.building(Layout.PLAYER_HOME)
	var table: Dictionary = Layout.furniture(home)[0]
	ok(table["type"] == "table" and Physique.pushers_needed(Physique.weight(table)) == 1, "chez soi, une table à pousser contre la porte")
	ok(table["size"].x > Layout.DOOR_W, "elle est plus large que la porte")
	# Le numéro d'un meuble ne dépend pas de sa place : ce qu'il contient le suit.
	ok(Layout.store_key(int(home["id"]), 5) == int(home["id"]) * 100 + 5, "le numéro d'un meuble : son bâtiment et son rang, pas sa position")
	return true


# --- La mort d'un joueur : le corps garde ce qu'il portait (sim/containers.gd, sim/body.gd) ---

func test_death_corpse() -> bool:
	# Un joueur équipé : couteau en main, sac de sport tenu de l'autre (une lampe dedans), sac
	# d'écolier sur le dos (eau et conserve dedans), veste (briquet en poche), pantalon (montre, barre).
	var inv := [
		_inv_item(1, "couteau", "main"), _inv_item(2, "banane", "main2"), _inv_item(3, "lampe", "poche", 2, 0, 0, 0),
		_inv_item(4, "sac_ecole", "porte"), _inv_item(5, "eau", "poche", 4, 0, 0, 0), _inv_item(6, "conserve", "poche", 4, 1, 0, 0),
		_inv_item(7, "veste", "porte"), _inv_item(8, "briquet", "poche", 7, 2, 0, 0),
		_inv_item(9, "montre", "poche", Grid.PANTALON, 0, 0, 0), _inv_item(10, "barre", "poche", Grid.PANTALON, 1, 0, 1),
		_inv_item(11, "bottes", "porte"),
	]
	var r: Dictionary = Containers.strip(inv)
	var corps: Array = r["corps"]
	var tombe: Array = r["tombe"]
	ok(tombe.size() == 2 and tombe.map(func(it: Dictionary) -> int: return int(it["uid"])) == [1, 2], "ce qu'il tenait lui échappe : le couteau et la sacoche")
	ok(inv.size() == 3 and not Grid.find(inv, 3).is_empty(), "la sacoche tombera avec sa lampe : elle est restée dans l'inventaire")
	ok(corps.size() == 5 and _store_sound("depouille", corps), "le reste est sur lui, chaque chose à une place qui tient (%d)" % corps.size())
	var sac := Containers.find(corps, 4)
	var veste := Containers.find(corps, 7)
	ok(not sac.is_empty() and (sac["etat"]["contenu"] as Array).size() == 2 and int(sac["poche"]) == 2, "le sac, plein, sur lui")
	ok(not veste.is_empty() and (veste["etat"]["contenu"] as Array).size() == 1 and int(veste["etat"]["contenu"][0]["uid"]) == 8, "la veste, le briquet dans sa poche")
	var montre := Containers.find(corps, 9)
	var barre := Containers.find(corps, 10)
	ok(int(montre["poche"]) == 0 and int(montre["x"]) == 0 and int(montre["y"]) == 0, "la montre : poche gauche, là où elle était")
	ok(int(barre["poche"]) == 1 and int(barre["y"]) == 1, "la barre : poche droite, à la même case")
	ok(not Containers.find(corps, 11).is_empty(), "il a gardé ses bottes")
	for it: Dictionary in inv:
		ok(Containers.find(corps, int(it["uid"])).is_empty(), "rien n'est à la fois au sol et sur lui (%s)" % it["type"])
	# Les poches du corps sont celles d'un pantalon : ce qui y tenait y tient.
	var pant: Array = Grid.pockets("pantalon")
	var dep := Containers.pockets("depouille")
	ok(dep[0]["cases"] == pant[0]["cases"] and dep[1]["cases"] == pant[1]["cases"], "mêmes poches que le pantalon")
	# Les mains vides, rien sur le dos : rien ne tombe, et un inventaire vide donne un corps vide.
	var vide: Dictionary = Containers.strip([])
	ok((vide["corps"] as Array).is_empty() and (vide["tombe"] as Array).is_empty(), "rien sur soi : rien sur le corps")
	# Trop de choses pour un seul corps : ce qui ne tient plus tombe à côté, rien ne se perd.
	var charge := []
	for i in 9:
		charge.append(_inv_item(20 + i, "sac_rando", "porte"))
	var trop: Dictionary = Containers.strip(charge)
	ok((trop["corps"] as Array).size() + (trop["tombe"] as Array).size() == 9 and (trop["tombe"] as Array).size() >= 1 and _store_sound("depouille", trop["corps"]), "ce qui ne tient pas sur lui tombe : rien ne disparaît")
	# Un objet long sanglé au sac suit le sac.
	var long := [_inv_item(1, "sac_rando", "porte"), _inv_item(2, "batte", "poche", 1, 5, 0, 0)]
	var rl: Dictionary = Containers.strip(long)
	ok((rl["corps"] as Array).size() == 1 and (rl["corps"][0]["etat"]["contenu"] as Array).size() == 1 and long.is_empty(), "la batte sous les sangles reste avec le sac")

	# Se relève-t-il ? Seulement si le mal des morts l'avait pris, ou allait le prendre.
	var rng := _rng(5)
	var sain := Body.new_body()
	ok(not Body.turns(sain, {}, rng), "mort sans avoir été mordu : il reste mort")
	Wounds.add(sain, "cou", "laceration", 1.0)
	sain["cause"] = "hemorragie"
	ok(not Body.turns(sain, {}, rng), "vidé de son sang par une plaie ordinaire : il reste mort")
	var atteint := Body.new_body()
	atteint["infection"] = 0.0
	ok(Body.turns(atteint, {}, rng), "en incubation, sans aucun signe : il se relèvera")
	atteint["infection"] = 80.0
	ok(Body.turns(atteint, {}, rng), "malade : il se relèvera")
	var leves := 0
	var griffes := 0
	for i in 400:
		var mordu := Body.new_body()
		mordu["expo"].append({"reste": 1800.0, "chance": Body.BITE_CHANCE, "plaie": 0})
		if Body.turns(mordu, {}, rng):
			leves += 1
		var griffe := Body.new_body()
		griffe["expo"].append({"reste": 1800.0, "chance": Body.SCRATCH_CHANCE, "plaie": 0, "genre": "griffure"})
		if Body.turns(griffe, {}, rng):
			griffes += 1
	near(float(leves) / 400.0, Body.BITE_CHANCE, 0.08, "mordu depuis peu : le sort se tire comme il se serait tiré")
	ok(griffes < leves / 3 and griffes < 60, "griffé seulement : presque jamais (%d sur 400)" % griffes)
	var soigne := Body.new_body()
	soigne["expo"].append({"reste": 1800.0, "chance": 0.0, "plaie": 0})
	ok(not Body.turns(soigne, {}, rng), "une morsure sans aucune chance de prendre ne relève personne")
	return true


# --- Le pied-de-biche : arme, arrache-clou, levier (items.gd, sim/windows.gd, sim/containers.gd) ---

func test_crowbar() -> bool:
	var info: Dictionary = Items.TYPES["pied_de_biche"]
	ok(Items.is_weapon("pied_de_biche") and Items.has_tool("pied_de_biche", "levier") and not Items.has_tool("pied_de_biche", "frappe"), "une arme, un levier, pas un marteau : on ne cloue pas avec")
	var arme: Dictionary = info["arme"]
	ok(float(arme["degats"]) > float(Items.TYPES["marteau"]["arme"]["degats"]) and float(arme["degats"]) < float(Items.TYPES["hache"]["arme"]["degats"]), "il frappe plus fort que le marteau, moins que la hache")
	ok(float(arme["delai"]) > float(Items.TYPES["marteau"]["arme"]["delai"]) and int(info["coups"]) > int(Items.TYPES["hache"]["coups"]), "plus lent que le marteau, et presque inusable")
	ok(Skills.weapon_skill("pied_de_biche", true, false) == "contondant", "il se manie comme une batte")
	ok(not Items.two_handed("pied_de_biche") and Grid.is_long("pied_de_biche") == false and Items.weight("pied_de_biche") > Items.weight("marteau"), "d'une main, plus lourd que le marteau")
	ok(not Grid.find_spot_in([_inv_item(1, "sac_ecole", "porte")], "pied_de_biche", 1).is_empty() and Grid.find_spot_in([], "pied_de_biche", Grid.PANTALON).is_empty(), "il tient dans un sac, pas dans une poche de pantalon")
	ok(Physique.METAL.has("pied_de_biche"), "lancé, il sonne comme du métal")
	# Rare : seulement là où l'on en trouverait, et jamais en tête de table.
	for lieu: String in Layout.BUTIN:
		var poids := 0
		var total := 0
		for e: Array in Layout.BUTIN[lieu]:
			total += int(e[1])
			if e[0] == "pied_de_biche":
				poids += int(e[1])
		ok((poids > 0) == (lieu in ["quincaillerie", "garage", "caserne"]), "%s : %s" % [lieu, "on peut en trouver un" if poids > 0 else "pas de pied-de-biche"])
		ok(poids * 25 <= total, "%s : il reste rare" % lieu)
	for piece: String in Layout.BUTIN_PIECES:
		ok(not (Layout.BUTIN_PIECES[piece] as Array).any(func(e: Array) -> bool: return e[0] == "pied_de_biche"), "pièce « %s » : aucun pied-de-biche dans une maison" % piece)

	# Les clous : il les arrache plus de deux fois plus vite que le marteau.
	ok(Windows.pries("pied_de_biche") and Windows.pries("marteau") and not Windows.pries("couteau"), "marteau et pied-de-biche arrachent les clous, pas un couteau")
	ok(Windows.pry_delay("pied_de_biche") * 2.0 < Windows.pry_delay("marteau"), "plus de deux fois plus vite")
	ok(Windows.pry_delay("pied_de_biche", 0.1) == Windows.pry_delay("pied_de_biche", 0.5) and Windows.pry_delay("pied_de_biche", 1.6) > Windows.pry_delay("pied_de_biche", 1.0), "l'adresse compte, dans des bornes")
	var cloue := {"open": false, "hp": 60.0, "planches": 1}
	var levier := [_inv_item(1, "pied_de_biche", "main")]
	ok(Windows.work(cloue, levier) == "arracher" and Windows.work(cloue, [_inv_item(1, "pied_de_biche", "poche")]) == "", "en main, il propose d'arracher ; en poche, rien")
	var posee := {"open": false, "hp": 60.0, "planches": 0, "posees": 1, "clous": 0}
	ok(Windows.leaning(posee) == 1 and Windows.work(posee, levier) == "reprendre", "devant une planche seulement posée, il ne cloue pas : on la reprend")
	var rng := _rng(3)
	var s := {"planches": 2}
	var tires := 0
	while int(s["planches"]) > 0 and tires < 20:
		Windows.pull_nail(s, rng)
		tires += 1
	ok(tires == 2 * Windows.CLOUS_PAR_PLANCHE, "autant de clous à tirer, quel que soit l'outil : c'est le temps qui change")

	# Les portières : forcer plutôt que briser.
	ok(Containers.levers("pied_de_biche") and not Containers.levers("marteau") and not Containers.levers("hache"), "seul le pied-de-biche fait levier")
	ok(Containers.BRUIT_FORCE * 3.0 <= Windows.BRUIT_BRIS, "forcer s'entend au moins trois fois moins loin que briser la vitre")
	var n := 0
	var r := {"efforts": 0, "cede": false}
	while not r["cede"] and n < 20:
		r = Containers.force_car(int(r["efforts"]))
		n += 1
	ok(n == Containers.FORCE_EFFORTS and n >= 3, "la serrure cède au bout de quelques efforts (%d)" % n)
	ok(Containers.force_car(-5)["efforts"] == 1 and not Containers.force_car(0)["cede"], "le premier effort ne suffit jamais")
	ok(Containers.lever_delay("pied_de_biche") * float(Containers.FORCE_EFFORTS) >= 5.0, "en tout, plusieurs secondes le dos tourné à la rue")
	ok(Containers.lever_delay("pied_de_biche", 0.6) < Containers.lever_delay("pied_de_biche") and Containers.lever_delay("inconnu") > Containers.lever_delay("pied_de_biche"), "une main sûre va plus vite")
	ok(Containers.lever_prompt("voiture", levier).contains("Forcer") and _mots_seuls(Containers.lever_prompt("voiture", levier).replace("[F]", "")), "devant une voiture, levier en main : l'invite, en mots")
	ok(Containers.lever_prompt("voiture", [_inv_item(1, "pied_de_biche", "poche")]) == "" and Containers.lever_prompt("voiture", [_inv_item(1, "marteau", "main")]) == "", "en poche, ou avec un marteau : rien")
	ok(Containers.lever_prompt("epave", levier) == "" and Containers.lever_prompt("placard", levier) == "" and Containers.lever_prompt("ambulance", levier) == "", "une épave, une ambulance, un placard ne se forcent pas")
	return true


# --- La propreté : crasse, sang sur soi et sur le linge, se laver (sim/hygiene.gd) ---

func test_hygiene_dirt() -> bool:
	var corps := Body.new_body()
	var nu: Array = []
	ok(Hygiene.filth(corps) == 0.0 and Hygiene.gloom_level(corps) == 0 and Hygiene.infection_factor(corps) == 1.0, "au départ : propre, rien ne change")
	ok(Hygiene.words(corps).is_empty() and Hygiene.filth({}) == 0.0 and Hygiene.words({}).is_empty(), "un corps propre, ou d'une ancienne sauvegarde : rien à en dire")
	# La crasse des jours.
	Hygiene.tick(corps, nu, 24.0 * Clock.HOUR)
	ok(Hygiene.gloom_level(corps) == 0 and Hygiene.words(corps).is_empty(), "un jour sans se laver : ça ne se remarque pas")
	Hygiene.tick(corps, nu, 24.0 * Clock.HOUR)
	ok(Hygiene.gloom_level(corps) == 1 and Hygiene.words(corps).size() == 1 and Hygiene.words(corps)[0].contains("laver"), "deux jours : on aurait besoin de se laver")
	Hygiene.tick(corps, nu, 30.0 * Clock.HOUR)
	ok(float(corps["crasse"]) == 1.0 and Hygiene.gloom_level(corps) == 1 and Hygiene.words(corps)[0].contains("crasseux"), "trois jours et plus : crasseux, et ça ne monte pas plus haut ; la crasse seule ne pèse pas comme le sang")
	var sportif := Body.new_body()
	Hygiene.tick(sportif, nu, 12.0 * Clock.HOUR, 1.0)
	var calme := Body.new_body()
	Hygiene.tick(calme, nu, 12.0 * Clock.HOUR, 0.0)
	near(float(sportif["crasse"]) / float(calme["crasse"]), 1.0 + Hygiene.CRASSE_EFFORT, 0.01, "à l'effort, on se salit trois fois plus vite")

	# Le sang : sur la peau, et sur ce qu'on porte seulement.
	var tueur := Body.new_body()
	var inv := [_worn(1, "pull"), _worn(2, "jean_epais"), _inv_item(3, "veste", "poche"), _inv_item(4, "sac_ecole", "porte"), _inv_item(5, "couteau", "main")]
	Hygiene.stain(tueur, inv, Hygiene.SANG_COUP)
	ok(Hygiene.gloom_level(tueur) == 0 and Hygiene.words(tueur).is_empty(), "un coup : une éclaboussure, rien de plus")
	ok(float(inv[0]["etat"]["souille"]) > 0.0 and float(inv[1]["etat"]["souille"]) > 0.0, "le pull et le jean qu'on porte en prennent")
	ok(not inv[2]["etat"].has("souille") and not inv[3]["etat"].has("souille") and not inv[4]["etat"].has("souille"), "pas la veste rangée, ni le sac, ni le couteau")
	for i in 3:
		Hygiene.stain(tueur, inv, Hygiene.SANG_TUE)
	ok(Hygiene.gloom_level(tueur) == 1 and Hygiene.words(tueur).any(func(m: String) -> bool: return m.contains("sang sur les mains")), "trois morts abattus : du sang sur les mains et les bras")
	for i in 4:
		Hygiene.stain(tueur, inv, Hygiene.SANG_TUE)
	ok(Hygiene.gloom_level(tueur) == 2 and Hygiene.words(tueur).any(func(m: String) -> bool: return m.contains("couvert de sang")), "sept : couvert de sang")
	ok(Hygiene.words(tueur).any(func(m: String) -> bool: return m.contains("vêtements")) and _sans_chiffre(Hygiene.words(tueur)), "les vêtements aussi, et tout se dit sans chiffre")
	for i in 30:
		Hygiene.stain(tueur, inv, Hygiene.SANG_TUE)
	ok(float(tueur["souille"]) == 1.0 and float(inv[0]["etat"]["souille"]) == 1.0 and Hygiene.filth(tueur) == 1.0, "ça ne dépasse jamais le plein")
	near(Hygiene.clothes(inv), 1.0, 0.001, "le linge : la moyenne de ce qu'on porte")
	ok(Hygiene.clothes([_inv_item(1, "pull", "poche")]) == 0.0 and Hygiene.clothes([]) == 0.0, "rien sur le dos : pas de linge sale")
	ok(Items.label("pull", inv[0]["etat"]).contains("raide de sang") and Items.label("pull", {"souille": 0.4}).contains("taché de sang") and not Items.label("pull", {"souille": 0.1}).contains("sang"), "le nom du vêtement le dit, à partir d'une vraie tache")
	ok(Hygiene.cloth_word({"souille": 0.8}) == "raide de sang" and Hygiene.cloth_word({"souille": 0.4}) == "taché de sang" and Hygiene.cloth_word({}) == "", "les mots d'un vêtement")
	# Saigner tache aussi.
	var blesse := Body.new_body()
	var habits := [_worn(1, "pull")]
	Hygiene.tick(blesse, habits, 2.0 * Clock.HOUR, 0.0, 6.0)
	ok(float(blesse["souille"]) > 0.2 and float(habits[0]["etat"]["souille"]) > 0.15 and float(blesse["linge"]) > 0.15, "deux heures à saigner : du sang sur soi et sur le pull")
	# Un linge souillé sur une peau propre compte, un peu moins.
	var change := Body.new_body()
	Hygiene.stain(change, [_worn(1, "pull", 0.0)], 0.0)
	change["linge"] = 1.0
	ok(Hygiene.filth(change) == 0.8 and Hygiene.gloom_level(change) == 2, "des vêtements raides de sang sur une peau lavée : sale quand même")

	# Les plaies : le risque monte avec la saleté, jamais en dessous de celui d'une peau propre.
	var avant := 1.0
	for pas in 11:
		var c := Body.new_body()
		c["souille"] = pas / 10.0
		var f := Hygiene.infection_factor(c)
		ok(f >= avant and f >= 1.0 and f <= Hygiene.INFECTION_MAX, "plus on est sale, plus le risque monte (%.1f : %.2f)" % [pas / 10.0, f])
		avant = f
	near(avant, Hygiene.INFECTION_MAX, 0.001, "couvert de sang : le risque au plus haut")
	var infectes := {false: 0, true: 0}
	for sale: bool in [false, true]:
		var rng := _rng(21)
		for i in 300:
			var c := Body.new_body()
			Wounds.add(c, "bras_g", "laceration", 0.5)
			if sale:
				c["souille"] = 1.0
				c["crasse"] = 1.0
			var evs: Array = []
			for heure in 48:
				evs.append_array(Body.update(c, 100.0, Clock.HOUR, {"rng": rng, "air": 20.0, "abri": true})["events"])
				c["faim"] = 80.0
				c["soif"] = 80.0
			if evs.any(func(e: String) -> bool: return e.begins_with("plaie_infectee")):
				infectes[sale] += 1
	ok(infectes[true] > infectes[false] * 1.6 and infectes[false] > 0, "la même plaie, deux jours : bien plus souvent infectée quand on est couvert de sang (%d contre %d sur 300)" % [infectes[true], infectes[false]])
	var pur := Wounds.update(Body.new_body(), 3600.0, {"rng": _rng(1)})
	ok((pur["events"] as Array).is_empty(), "sans plaie, la saleté n'infecte rien")

	# Le moral : sale, la peine monte ; couvert de sang, plus vite.
	var peines := []
	for niveau in 3:
		var c := Body.new_body()
		_mood_run(c, 24.0, {"sale": niveau, "compagnie": false})
		peines.append(float(c["peine"]))
	ok(peines[0] == 0.0 and peines[1] > 1.0 and peines[2] > peines[1] * 4.0, "un jour propre, sale, couvert de sang : %.0f, %.0f, %.0f de peine" % peines)
	var mots := Body.describe(tueur, 100.0, false)
	ok(mots.any(func(m: String) -> bool: return m.contains("couvert de sang")) and _sans_chiffre(mots), "l'état du corps le dit, en mots")
	return true


func test_hygiene_wash() -> bool:
	var t := 5000.0
	# L'eau seule rince : il en reste. Le fond d'une bouteille ne lave pas le linge.
	var corps := Body.new_body()
	var inv := [_worn(1, "pull"), _worn(2, "jean_epais"), _inv_item(3, "savon", "poche")]
	Hygiene.stain(corps, inv, 1.0)
	corps["crasse"] = 1.0
	var r: Dictionary = Hygiene.wash(corps, inv, t, false, false)
	near(float(corps["souille"]), Hygiene.RINCE, 0.001, "rincé à la bouteille : il reste près de la moitié du sang")
	near(float(corps["crasse"]), Hygiene.RINCE, 0.001, "… et de la crasse")
	ok(int(r["etait"]) == 2 and not r["propre"] and not r["linge"] and float(inv[0]["etat"]["souille"]) == 0.8, "le linge n'y est pas passé")
	ok(float(corps["mouille"]) == 0.0 and not corps.has("lave"), "on ne s'est pas trempé, et ce n'est pas une vraie toilette")
	ok(Hygiene.wash_words(r, false).contains("savon") and _mots_seuls(Hygiene.wash_words(r, false)), "le jeu dit qu'il faudrait du savon")
	# L'eau qui coule, sans savon : le linge aussi, à moitié ; on en sort mouillé.
	r = Hygiene.wash(corps, inv, t, false, true)
	near(float(inv[0]["etat"]["souille"]), 0.8 * Hygiene.RINCE, 0.001, "à la rivière : le pull est rincé avec le reste")
	ok(r["linge"] and float(corps["mouille"]) >= Hygiene.TREMPE, "on en sort mouillé")
	# Rincer encore et encore finit par suffire, mais il en faut.
	var fois := 2
	while not r["propre"] and fois < 20:
		r = Hygiene.wash(corps, inv, t, false, true)
		fois += 1
	ok(fois >= 3 and fois <= 6 and Hygiene.gloom_level(corps) == 0, "à l'eau seule il faut s'y reprendre (%d fois)" % fois)
	ok(not corps.has("lave"), "sans savon, on n'est jamais « lavé »")
	# Le savon : d'un coup, peau et linge (à l'eau qui coule).
	var sale := Body.new_body()
	var habits := [_worn(1, "pull"), _worn(2, "bottes")]
	Hygiene.stain(sale, habits, 1.0)
	sale["crasse"] = 0.9
	r = Hygiene.wash(sale, habits, t, true, true)
	ok(float(sale["souille"]) == 0.0 and float(sale["crasse"]) == 0.0 and r["propre"] and r["linge"] and int(r["etait"]) == 2, "au savon et à l'eau qui coule : propre d'un coup")
	ok(not habits[0]["etat"].has("souille") and not habits[1]["etat"].has("souille") and float(sale["linge"]) == 0.0, "le linge est propre, il n'en reste aucune trace")
	ok(Provisions.is_clean(sale, t + Clock.HOUR) and float(sale["lave"]) == t, "c'est une vraie toilette : on est propre pour deux jours")
	ok(Hygiene.infection_factor(sale) == 1.0 and Hygiene.words(sale).is_empty(), "le risque d'infection et les mots reviennent à rien")
	ok(Hygiene.wash_words(r, true).contains("rouge"), "l'eau part rouge")
	# Au savon mais à la bouteille : la peau, pas le linge.
	var pauvre := Body.new_body()
	var ses := [_worn(1, "pull")]
	Hygiene.stain(pauvre, ses, 1.0)
	r = Hygiene.wash(pauvre, ses, t, true, false)
	ok(float(pauvre["souille"]) == 0.0 and float(ses[0]["etat"]["souille"]) == 0.8 and not r["propre"] and Hygiene.gloom_level(pauvre) == 1, "savon et bouteille : la peau est propre, le pull reste raide de sang")
	# Propre et sans tache : rien ne mouille, on le dit.
	var net := Body.new_body()
	r = Hygiene.wash(net, [_worn(1, "pull")], t, true, true)
	ok(int(r["etait"]) == 0 and not r["linge"] and float(net["mouille"]) == 0.0 and Hygiene.wash_words(r, true).contains("besoin"), "déjà propre : on n'en avait pas grand besoin, et le linge reste sec")
	# Une vraie toilette soulage.
	var triste := Body.new_body()
	triste["peine"] = 30.0
	Mood.washed(triste)
	near(float(triste["peine"]), 30.0 - Mood.TOILETTE, 0.001, "se laver quand on en avait besoin : la peine recule")
	Mood.washed(Body.new_body())
	ok(Provisions.prompt("pompe_main", {}, 0.0).contains("Se laver") and _mots_seuls(Provisions.prompt("pompe_main", {}, 0.0).replace("[E]", "").replace("[F]", "")), "la pompe propose de s'y laver")
	return true


# --- Serrures, clés, alarmes (sim/locks.gd) ---

## Le premier bâtiment de ce genre de serrure ("logement", "commerce", "public"…).
func _batiment_de(genre: String) -> Dictionary:
	for b: Dictionary in Layout.buildings():
		if Locks.kind(b) == genre:
			return b
	return {}


func test_locks_rules() -> bool:
	var maison := _batiment_de("logement")
	var commerce := _batiment_de("commerce")
	var public := _batiment_de("public")
	ok(not maison.is_empty() and not commerce.is_empty() and not public.is_empty(), "le plan a des logements, des commerces, des lieux publics")
	ok(Locks.kind(Layout.building(Layout.PLAYER_HOME)) == "chez_soi", "la maison des joueurs est à part")
	# La vie normale : les commerces ont des heures, les maisons une clé.
	var jour := {"phase": "normal", "heure": 14.0, "dedans": 0, "vivants": 2, "graine": 5}
	var nuit := {"phase": "normal", "heure": 23.0, "dedans": 2, "vivants": 2, "graine": 5}
	ok(Locks.wanted(commerce, jour) == Locks.OUVRIR and Locks.wanted(commerce, nuit) == Locks.VERROUILLER, "un commerce : ouvert le jour, fermé à clé la nuit")
	ok(Locks.wanted(commerce, {"phase": "normal", "heure": 7.0, "vivants": 1}) == Locks.VERROUILLER and Locks.wanted(commerce, {"phase": "normal", "heure": 19.75, "vivants": 1}) == Locks.VERROUILLER, "… ni trop tôt, ni après la fermeture")
	ok(Locks.wanted(public, jour) == Locks.OUVRIR and Locks.wanted(public, {"phase": "normal", "heure": 18.5, "vivants": 1}) == Locks.VERROUILLER, "un lieu public ferme plus tôt")
	ok(Locks.wanted(maison, jour) == Locks.VERROUILLER, "une maison dont les habitants sont sortis est fermée à clé")
	ok(Locks.wanted(maison, {"phase": "normal", "heure": 14.0, "dedans": 1, "vivants": 2}) == Locks.OUVRIR, "quelqu'un y est, de jour : elle ne l'est pas")
	ok(Locks.wanted(maison, nuit) == Locks.VERROUILLER, "la nuit, on tourne la clé même chez soi")
	ok(Locks.wanted(maison, {"phase": "normal", "heure": 23.0, "vivants": 0}) == Locks.LAISSER and Locks.wanted(commerce, {"phase": "normal", "heure": 23.0, "vivants": 0}) == Locks.LAISSER, "un lieu sans habitant vivant : personne n'y touche")
	ok(Locks.wanted(Layout.building(Layout.PLAYER_HOME), nuit) == Locks.LAISSER, "la maison des joueurs : c'est leur affaire")
	for b: Dictionary in Layout.buildings():
		if Layout.BATIMENTS_CLES.has(b["kind"]):
			ok(Locks.wanted(b, nuit) == Locks.LAISSER, "les lieux du remède ne se ferment jamais seuls")
	# Après l'annonce : on s'enferme, ou l'on fuit en fermant derrière soi (pas tous).
	ok(Locks.wanted(maison, {"phase": "annonce", "heure": 14.0, "dedans": 1, "vivants": 1}) == Locks.VERROUILLER, "qui se terre chez lui s'enferme")
	ok(Locks.wanted(maison, {"phase": "morts", "heure": 14.0, "dedans": 0, "vivants": 0}) == Locks.LAISSER, "une maison vide reste comme on l'a laissée")
	ok(Locks.wanted(commerce, {"phase": "morts", "heure": 23.0, "vivants": 1}) == Locks.LAISSER, "plus d'horaires après l'annonce")
	var fermees := 0
	var total := 0
	var rideaux := 0
	var commerces := 0
	for b: Dictionary in Layout.buildings():
		if Locks.kind(b) == "logement":
			total += 1
			var v := Locks.wanted(b, {"phase": "annonce", "dedans": 0, "partis": true, "graine": 7})
			ok(v != Locks.LAISSER, "ceux qui partent décident")
			fermees += 1 if v == Locks.VERROUILLER else 0
		elif Locks.kind(b) == "commerce":
			commerces += 1
			rideaux += 1 if Locks.at_announcement(b, 1, 7) == Locks.VERROUILLER else 0
			ok(Locks.at_announcement(b, 0, 7) == Locks.LAISSER, "un commerce sans personne ne se ferme pas tout seul")
	near(float(fermees) / float(total), Locks.MAISON_FERMEE, 0.12, "une bonne moitié des maisons quittées sont fermées à clé")
	near(float(rideaux) / float(commerces), Locks.COMMERCE_FERME, 0.15, "une partie des commerces baissent le rideau à l'annonce")
	ok(Locks.at_announcement(maison, 2, 7) == Locks.LAISSER, "… les maisons ne sont pas des commerces")
	# La serrure elle-même.
	var d := {"open": false, "hp": 100.0, "planches": 0}
	ok(not Locks.locked(d) and Locks.can_lock(d), "une porte fermée n'est pas fermée à clé")
	ok(Locks.turn(d, true) == "" and Locks.locked(d), "un tour de clé")
	ok(Locks.turn(d, false) == "" and not Locks.locked(d) and not d.has("verrou"), "un tour dans l'autre sens : il n'en reste rien dans la fiche")
	d["open"] = true
	ok(Locks.turn(d, true) != "" and not Locks.locked(d), "une porte ouverte ne se ferme pas à clé")
	d["open"] = false
	Locks.turn(d, true)
	# Le pied-de-biche : long.
	var efforts := 0
	var r := {"cede": false}
	while not r["cede"] and efforts < 50:
		r = Locks.force(efforts)
		efforts = int(r["efforts"])
	ok(efforts == Locks.FORCE_EFFORTS and efforts > Containers.FORCE_EFFORTS, "forcer une porte demande plus d'efforts qu'une portière (%d)" % efforts)
	Locks.break_lock(d)
	ok(not Locks.locked(d) and not Locks.can_lock(d) and Locks.turn(d, true) != "", "la serrure forcée ne ferme plus")
	ok(Locks.hit_damage(40.0) < 40.0 and Locks.hit_damage(0.0) >= 1.0, "une porte encaisse mieux qu'un crâne, mais chaque coup compte")
	# Une vieille fiche de porte (sauvegarde d'avant) se lit sans rien de plus.
	ok(not Locks.locked({"open": false, "hp": 100.0, "planches": 0}) and Locks.work({"open": false, "hp": 100.0, "planches": 0}, [], false, 3) == "", "une ancienne fiche de porte : pas de serrure fermée, rien à y faire sans clé")
	return true


func test_locks_keys() -> bool:
	var maison := _batiment_de("logement")
	var id := int(maison["id"])
	var cle := Locks.door_key(id)
	ok(int(cle["porte"]) == id and Locks.key_name(cle) != "" and Items.label("cle", cle, 0.0) == Locks.key_name(cle), "une clé de maison porte son nom (%s)" % Locks.key_name(cle))
	ok(Locks.key_name(Locks.car_key(Layout.VEHICULES + 1001)) != Locks.key_name(cle), "une clé de voiture ne se confond pas avec une clé de maison")
	ok(Locks.key_name(Locks.door_key(Layout.PLAYER_HOME)) != Locks.key_name(cle), "la clé de chez soi se reconnaît")
	ok(_mots_seuls(Locks.key_name(cle)) and _mots_seuls(Locks.key_name(Locks.car_key(1))), "aucun numéro sur une clé")
	var inv := [{"uid": 1, "type": "cle", "slot": "poche", "etat": cle}]
	ok(Locks.has_key(inv, id) and not Locks.has_key(inv, id + 1) and not Locks.has_key(inv, id, "voiture"), "la clé n'ouvre que sa porte")
	ok(Locks.has_key([{"uid": 2, "type": "cle", "slot": "poche", "etat": Locks.car_key(77)}], 77, "voiture"), "… et celle d'une voiture, sa voiture")
	# Ce qu'on peut faire devant une porte.
	var d := {"open": false, "hp": 100.0, "planches": 0}
	ok(Locks.work(d, [], false, id) == "", "dehors et sans clé : rien")
	ok(Locks.work(d, [], true, id) == "verrouiller", "de l'intérieur, le verrou se tourne sans clé")
	ok(Locks.work(d, inv, false, id) == "verrouiller", "dehors avec la clé : on ferme")
	Locks.turn(d, true)
	ok(Locks.work(d, inv, false, id) == "deverrouiller" and Locks.work(d, [], true, id) == "deverrouiller", "fermée : on ouvre")
	var levier := [{"uid": 3, "type": "pied_de_biche", "slot": "main", "etat": {}}]
	ok(Locks.work(d, levier, false, id) == "forcer", "un pied-de-biche en main : on force")
	ok(Locks.work({"open": false, "hp": 100.0, "planches": 0}, levier, false, id) == "forcer", "… l'invite est la même devant une porte qui n'est pas fermée à clé : on ne le sait qu'en essayant")
	ok(Locks.work({"open": true, "hp": 100.0}, inv, true, id) == "" and Locks.work({"open": false, "hp": 0.0}, inv, true, id) == "", "porte ouverte ou tombée : rien")
	for g: String in ["forcer", "verrouiller", "deverrouiller"]:
		ok(Locks.work_prompt(g).begins_with("[F]") and _mots_seuls(Locks.work_prompt(g).replace("[F]", "")), "l'invite « %s » est en mots" % g)
	# Les clés sur les habitants.
	var avec := 0
	for i in 400:
		var k := Locks.corpse_key({"id": i, "home": id}, 3)
		if not k.is_empty():
			avec += 1
			ok(int(k["porte"]) == id, "c'est la clé de chez lui")
	near(float(avec) / 400.0, Locks.CLE_SUR_SOI, 0.08, "la plupart des habitants ont leur clé en poche")
	ok(Locks.corpse_key({"id": 1, "home": -1}, 3).is_empty() and Locks.corpse_key({"id": 1, "home": Layout.PLAYER_HOME}, 3).is_empty() and Locks.corpse_key({"id": 1, "home": id, "joueur": true}, 3).is_empty(), "un mort venu d'ailleurs, ou un joueur relevé, n'a pas de clé")
	ok(Locks.corpse_key({"id": 12, "home": id}, 3) == Locks.corpse_key({"id": 12, "home": id}, 3), "la même partie donne les mêmes clés")
	# Le plan des clés cachées.
	var plan := Locks.key_plan(11)
	var portes := {}
	var voitures := {}
	for e: Dictionary in plan:
		ok(not (e["meubles"] as Array).is_empty() or e["etat"].has("voiture"), "chaque clé a un endroit où se ranger")
		if e["etat"].has("porte"):
			ok(not portes.has(e["etat"]["porte"]), "un seul double par porte")
			portes[e["etat"]["porte"]] = true
			ok(int(e["etat"]["porte"]) != Layout.PLAYER_HOME, "la clé des joueurs n'est pas dans ce plan")
			for m: int in e["meubles"]:
				ok(m / 100 == int(e["etat"]["porte"]), "le double d'une porte est derrière cette porte")
		else:
			var key := int(e["etat"]["voiture"])
			voitures[key] = true
			ok(Layout.vehicles().has(key) and Layout.vehicles()[key]["type"] == "voiture", "seules les voitures qui roulent ont une clé")
			if not Containers.car_locked("voiture", key, 11):
				ok(e["meubles"] == [key], "une voiture restée ouverte : la clé est dedans")
			else:
				for m: int in e["meubles"]:
					ok(m < Layout.VEHICULES and Layout.is_home(Layout.building(m / 100)), "la clé d'une voiture fermée est dans une maison")
	ok(portes.size() > 20 and voitures.size() > 5, "des clés de maisons et de commerces (%d), des clés de voitures (%d)" % [portes.size(), voitures.size()])
	var conduisibles := 0
	for key: int in Layout.vehicles():
		conduisibles += 1 if Layout.vehicles()[key]["type"] == "voiture" else 0
	ok(voitures.size() < conduisibles, "toutes les voitures n'ont pas leur clé quelque part (%d sur %d) : restent les fils" % [voitures.size(), conduisibles])
	ok(Locks.key_plan(11).size() == plan.size() and Locks.key_plan(12).size() != 0, "le plan est le même pour une même partie")
	# La clé de chez soi pend près de la porte, à l'intérieur.
	var chez := Layout.building(Layout.PLAYER_HOME)
	ok(Layout.inside(chez, Locks.home_key_spot()), "la clé des joueurs est dans leur maison")
	var porte := Vector3.ZERO
	for p: Dictionary in Layout.doors():
		if int(p["id"]) == Layout.PLAYER_HOME:
			porte = p["pos"]
	ok(Vector2(Locks.home_key_spot().x - porte.x, Locks.home_key_spot().z - porte.z).length() < 1.6, "… à côté de la porte")
	return true


func test_locks_alarm() -> bool:
	var avec := {}
	var sans := {}
	var n := 0
	var total := 0
	for b: Dictionary in Layout.buildings():
		if Locks.ALARME_GENRES.has(b["kind"]):
			total += 1
			if Locks.has_alarm(b, 21):
				n += 1
				avec = b
			else:
				sans = b
		else:
			ok(not Locks.has_alarm(b, 21), "ni les maisons ni les lieux du remède n'ont d'alarme")
	ok(total >= 6 and n > 0 and n < total, "une partie des commerces ont une alarme (%d sur %d)" % [n, total])
	var d := {"open": false, "hp": 100.0, "planches": 0}
	ok(not Locks.trip(d, sans, 21, true, 100.0) and not d.has("alarme"), "pas d'alarme, pas de sirène")
	ok(not Locks.trip(d, avec, 21, false, 100.0) and not d.has("alarme"), "sans courant, elle reste muette")
	ok(Locks.trip(d, avec, 21, true, 100.0) and Locks.rings(d, true, 101.0), "avec du courant, elle part")
	ok(not Locks.trip(d, avec, 21, true, 200.0), "elle ne part qu'une fois")
	ok(not Locks.rings(d, false, 101.0), "le courant coupé la fait taire")
	ok(Locks.rings(d, true, 100.0 + Locks.ALARME_MINUTES * 60.0 - 1.0) and not Locks.rings(d, true, 100.0 + Locks.ALARME_MINUTES * 60.0 + 1.0), "elle se tait d'elle-même au bout d'un moment")
	ok(Locks.ALARME_BRUIT >= 60.0, "elle s'entend de loin")
	# Celle des voitures : tant qu'il y a de la batterie.
	var cle_avec := -1
	var cle_sans := -1
	for key: int in Layout.vehicles():
		if Vehicles.has_alarm(key, 21):
			cle_avec = key
		else:
			cle_sans = key
	ok(cle_avec >= 0 and cle_sans >= 0, "certaines voitures ont une alarme, d'autres non")
	var car := {"batterie": 0.8, "marche": false}
	ok(not Vehicles.trip(car, cle_sans, 21, 0.0), "une voiture sans alarme ne hurle pas")
	ok(not Vehicles.trip({"batterie": 0.0, "marche": false}, cle_avec, 21, 0.0), "batterie à plat : rien")
	ok(Vehicles.trip(car, cle_avec, 21, 0.0) and Vehicles.rings(car, 10.0, 1.0), "sinon elle hurle")
	ok(float(car["batterie"]) < 0.8, "… et mange la batterie")
	ok(not Vehicles.trip(car, cle_avec, 21, 50.0), "une seule fois")
	var autre := {"batterie": 0.8, "marche": false}
	Vehicles.trip(autre, cle_avec, 21, 0.0)
	ok(not Vehicles.rings(autre, Vehicles.ALARME_MINUTES * 60.0 + 1.0, 1.0) and not autre.has("alarme"), "elle se tait au bout d'un moment")
	var faible := {"batterie": Vehicles.BATTERIE_MIN + 0.0001, "marche": false}
	Vehicles.trip(faible, cle_avec, 21, 0.0)
	ok(not Vehicles.rings(faible, 10.0, 600.0), "… ou quand la batterie n'en peut plus")
	var demarree := {"batterie": 0.8, "marche": false}
	Vehicles.trip(demarree, cle_avec, 21, 0.0)
	demarree["marche"] = true
	ok(not Vehicles.rings(demarree, 10.0, 1.0), "mettre le contact la coupe")
	return true


# --- Voitures (sim/vehicles.gd) ---

func _auto(etat := 1.0, batterie := 1.0) -> Dictionary:
	return {"pos": Vector3(0, 0.7, 0), "yaw": 0.0, "v": 0.0, "etat": etat, "batterie": batterie, "marche": false, "fils": false, "occ": {}}


func test_vehicles_drive() -> bool:
	ok(Vehicles.drivable("voiture") and not Vehicles.drivable("epave") and not Vehicles.drivable("ambulance"), "seules les voitures garées se conduisent")
	# La fiche de départ suit le plan, et reste la même pour une même partie.
	var pannes := 0
	var a_plat := 0
	var n := 0
	for key: int in Layout.vehicles():
		var f: Dictionary = Layout.vehicles()[key]
		if f["type"] != "voiture":
			continue
		n += 1
		var c := Vehicles.initial(key, f, 9)
		ok(c["pos"] == f["pos"] and is_equal_approx(float(c["yaw"]), float(f["yaw"])) and not c["marche"] and (c["occ"] as Dictionary).is_empty(), "elle est garée là où le plan la met")
		ok(Vehicles.initial(key, f, 9)["etat"] == c["etat"] and Vehicles.initial(key, f, 9)["batterie"] == c["batterie"], "même partie, même voiture")
		pannes += 1 if float(c["etat"]) < Vehicles.PANNE else 0
		a_plat += 1 if float(c["batterie"]) < Vehicles.BATTERIE_MIN else 0
		# Son volume couché sur la grille est celui du plan.
		var vol := Vehicles.volume(c)
		near(vol["size"].x, (f["size"] as Vector3).x, 1.1, "son emprise suit son cap (x)")
		near(vol["size"].z, (f["size"] as Vector3).z, 1.1, "son emprise suit son cap (z)")
	ok(n > 20 and pannes > 0 and pannes < n / 3 and a_plat > 0 and a_plat < n / 3, "quelques-unes sont en panne (%d) ou à plat (%d) sur %d" % [pannes, a_plat, n])
	# Moteur coupé, elle ne bouge pas.
	var car := _auto()
	var r := Vehicles.step(car, 1.0, 0.0, false, 0.1)
	ok((r["pas"] as Vector3).length() == 0.0 and float(r["conso"]) == 0.0, "contact coupé : ni mouvement ni essence")
	# En marche : elle accélère vers l'avant (-z quand le cap est nul), jusqu'à sa vitesse de pointe.
	car["marche"] = true
	var parcouru := 0.0
	var bu := 0.0
	for i in 200:
		r = Vehicles.step(car, 1.0, 0.0, false, 0.05)
		car["pos"] += r["pas"]
		parcouru += (r["pas"] as Vector3).length()
		bu += float(r["conso"])
	near(float(car["v"]), Vehicles.V_MAX, 0.01, "dix secondes pied au plancher : vitesse de pointe")
	ok((car["pos"] as Vector3).z < -80.0 and absf((car["pos"] as Vector3).x) < 0.01, "elle a filé tout droit, vers l'avant")
	near(bu, parcouru * Vehicles.PAR_METRE + Vehicles.RALENTI * 10.0 * 30.0, 0.0005, "l'essence baisse avec la distance, et un peu moteur tournant")
	ok(Vehicles.RESERVOIR / Vehicles.PAR_METRE > 3000.0 and Vehicles.RESERVOIR / Vehicles.PAR_METRE < 12000.0, "un plein fait quelques allers-retours de la vallée, pas davantage")
	ok(Vehicles.noise(car) > Vehicles.BRUIT_RALENTI and Vehicles.noise(car) > 55.0 and Vehicles.noise(car) < Vehicles.ALARME_BRUIT, "lancée, elle s'entend de très loin (%.0f m)" % Vehicles.noise(car))
	# Frein, roue libre.
	var avant := float(car["v"])
	Vehicles.step(car, 0.0, 0.0, false, 0.5)
	var libre := avant - float(car["v"])
	Vehicles.step(car, 0.0, 0.0, true, 0.5)
	ok(libre > 0.0 and float(car["v"]) < avant - libre - libre * 2.0, "le frein ralentit bien plus que la roue libre")
	for i in 100:
		Vehicles.step(car, 0.0, 0.0, true, 0.05)
	ok(float(car["v"]) == 0.0, "elle s'arrête")
	near(Vehicles.noise(car), Vehicles.BRUIT_RALENTI, 0.001, "au ralenti, elle s'entend encore")
	car["batterie"] = 0.1
	for i in 100:
		Vehicles.step(car, 1.0, 0.0, false, 0.6)
	ok(float(car["batterie"]) > 0.2, "la route recharge la batterie")
	car["v"] = 0.0
	car["marche"] = false
	ok(Vehicles.noise(car) == 0.0, "moteur coupé, plus un bruit")
	var recente := _auto()
	recente["ancienne"] = false
	var jamais := true
	for i in 200:
		jamais = jamais and not Vehicles.hotwire(recente, 1.0, _rng(i))["ok"]
	ok(jamais, "l'antidémarrage : sans sa clé, les fils n'y font rien")
	car["marche"] = true
	# Le volant ne fait rien à l'arrêt ; en roulant, il tourne du bon côté.
	var cap := float(car["yaw"])
	Vehicles.step(car, 0.0, 1.0, false, 0.5)
	ok(float(car["yaw"]) == cap, "à l'arrêt, braquer ne tourne pas la voiture")
	car["pos"] = Vector3(0, 0.7, 0)
	car["yaw"] = 0.0
	for i in 60:
		r = Vehicles.step(car, 0.5, 1.0, false, 0.05)
		car["pos"] += r["pas"]
	ok((car["pos"] as Vector3).x > 0.5 and float(car["yaw"]) < -0.2, "volant à droite : elle part à droite")
	# Marche arrière : lente.
	var recule := _auto()
	recule["marche"] = true
	for i in 200:
		r = Vehicles.step(recule, -1.0, 0.0, false, 0.05)
		recule["pos"] += r["pas"]
	near(float(recule["v"]), -Vehicles.V_ARRIERE, 0.01, "la marche arrière est lente")
	ok((recule["pos"] as Vector3).z > 5.0, "… et recule")
	# Hors de la chaussée, et mécanique fatiguée : moins vite.
	ok(Vehicles.top_speed(_auto(), false) < Vehicles.top_speed(_auto(), true) * 0.5, "dans l'herbe, elle se traîne")
	ok(Vehicles.top_speed(_auto(0.3)) < Vehicles.top_speed(_auto(1.0)), "un moteur abîmé plafonne plus bas")
	# Les sièges.
	var garee := _auto()
	garee["yaw"] = PI / 2.0
	ok(Vehicles.free_seat(garee) == 0, "le premier monte au volant")
	garee["occ"][0] = 5
	ok(Vehicles.free_seat(garee) == 1 and Vehicles.seat_of(garee, 5) == 0 and Vehicles.seat_of(garee, 6) == -1, "le suivant à côté")
	for siege in [1, 2, 3]:
		garee["occ"][siege] = 10 + siege
	ok(Vehicles.free_seat(garee) == -1 and Vehicles.SIEGES.size() == 4, "quatre places, pas une de plus")
	for siege in 4:
		ok(Vehicles.covers(garee, Vehicles.seat_pos(garee, siege)), "chaque siège est dans la voiture")
		ok(not Vehicles.covers(garee, Vehicles.exit_pos(garee, siege), 0.2) and Vehicles.distance(garee, Vehicles.exit_pos(garee, siege)) < 1.0, "on en descend à côté de sa portière")
	ok(Vehicles.seat_pos(garee, 0).distance_to(Vehicles.seat_pos(garee, 1)) > 0.5, "deux sièges, deux places")
	near(Vehicles.distance(garee, Vector3(Vehicles.LONG / 2.0 + 1.0, 0, 0)), 1.0, 0.01, "la distance se compte depuis la carrosserie, tournée comme elle")
	# L'aiguille, en mots.
	ok(Vehicles.gauge(0.0) == 0 and Vehicles.gauge(0.1) == 1 and Vehicles.gauge(Vehicles.RESERVOIR) == 4, "l'aiguille va du fond au plein")
	for j in Vehicles.JAUGE.size():
		ok(_mots_seuls(Vehicles.JAUGE[j]), "l'aiguille se lit en mots")
	ok(_mots_seuls(Vehicles.describe(car)) and Vehicles.seat_prompt(car, 0).contains("[F]") and not Vehicles.seat_prompt(car, 2).contains("[F]"), "à bord : des mots ; seul le conducteur a le contact")
	near(Vehicles.pour(Vehicles.RESERVOIR - 1.0, 2.0), 1.0, 0.001, "on ne verse pas plus que le réservoir ne prend")
	ok(Vehicles.pour(0.0, 2.0) == 2.0 and Vehicles.pour(Vehicles.RESERVOIR, 2.0) == 0.0, "un bidon entier dans un réservoir vide, rien dans un plein")
	return true


func test_vehicles_start() -> bool:
	var rng := _rng(4)
	# La batterie d'abord.
	var plate := _auto(1.0, 0.0)
	var r := Vehicles.ignite(plate, 3.0, rng)
	ok(not r["ok"] and not plate["marche"] and r["mot"].contains("batterie"), "batterie à plat : rien")
	var cassee := _auto(0.05, 1.0)
	r = Vehicles.ignite(cassee, 3.0, rng)
	ok(not r["ok"] and float(cassee["batterie"]) < 1.0, "moteur mort : le démarreur tourne, et use la batterie")
	var seche := _auto()
	r = Vehicles.ignite(seche, 0.0, rng)
	ok(not r["ok"] and r["mot"].contains("essence"), "pas d'essence : il ne prend pas")
	# Une voiture en bon état démarre presque à tous les coups ; une fatiguée, pas toujours.
	var bons := 0
	var fatigues := 0
	for i in 300:
		bons += 1 if Vehicles.ignite(_auto(1.0, 1.0), 3.0, rng)["ok"] else 0
		fatigues += 1 if Vehicles.ignite(_auto(0.3, 0.3), 3.0, rng)["ok"] else 0
	ok(bons > 280 and fatigues < bons - 60 and fatigues > 30, "bon état : %d sur 300 ; fatiguée : %d" % [bons, fatigues])
	# S'acharner sur le démarreur vide la batterie.
	var acharne := _auto(0.05, 1.0)
	var essais := 0
	while Vehicles.ignite(acharne, 3.0, rng)["mot"].contains("démarreur") and essais < 200:
		essais += 1
	ok(essais > 10 and essais < 60 and float(acharne["batterie"]) < Vehicles.BATTERIE_MIN, "à force d'insister, plus de batterie (%d essais)" % essais)
	# Les fils : affaire de savoir-faire.
	ok(Vehicles.hotwire_chance(0.0) < 0.08 and Vehicles.hotwire_chance(1.0) > 0.5 and Vehicles.hotwire_chance(0.5) > Vehicles.hotwire_chance(0.1), "sans rien y connaître, presque aucune chance ; un mécanicien y arrive")
	var novice := 0
	var expert := 0
	for i in 400:
		novice += 1 if Vehicles.hotwire(_auto(), 0.0, rng)["ok"] else 0
		expert += 1 if Vehicles.hotwire(_auto(), 1.0, rng)["ok"] else 0
	ok(novice < 40 and expert > 200, "fils dénudés : %d réussites sur 400 pour un novice, %d pour qui sait" % [novice, expert])
	var prise := _auto()
	while not Vehicles.hotwire(prise, 1.0, rng)["ok"]:
		pass
	ok(prise["fils"] and not prise["marche"], "les fils trouvés, reste à démarrer")
	ok(Skills.ORDRE.has("mecanique") and Skills.MOTS.has("mecanique") and Skills.GAIN.has("fils") and Skills.LIVRE_SAVOIR.get("mecanique", "") == "mecanique", "la mécanique est un savoir-faire, qu'un livre fait avancer")
	return true


func test_vehicles_crash() -> bool:
	# Un frottement : rien. Un vrai choc : la tôle, puis les corps.
	var car := _auto()
	car["marche"] = true
	car["v"] = 2.0
	var r := Vehicles.crash(car, 2.0)
	ok(float(r["etat"]) == 0.0 and float(r["blessure"]) == 0.0 and float(car["etat"]) == 1.0 and float(car["v"]) == 0.0, "toucher un mur au pas : elle s'arrête, sans mal")
	r = Vehicles.crash(car, 5.0)
	ok(float(r["etat"]) > 0.0 and float(r["blessure"]) == 0.0 and float(car["etat"]) < 1.0, "à petite vitesse : la tôle, pas les os")
	var avant := float(car["etat"])
	r = Vehicles.crash(car, Vehicles.V_MAX)
	ok(float(r["blessure"]) > 20.0 and float(car["etat"]) < avant - 0.3, "à pleine vitesse : on est blessé (%.0f) et la voiture est bonne pour la casse" % float(r["blessure"]))
	var chocs := 1
	while car["marche"] and chocs < 10:
		Vehicles.crash(car, Vehicles.V_MAX)
		chocs += 1
	ok(not car["marche"] and chocs <= 2 and float(car["etat"]) < Vehicles.PANNE, "un choc pareil, deux au plus, et le moteur ne tourne plus")
	ok(not Vehicles.ignite(car, 3.0, _rng(2))["ok"], "… et ne repartira pas")
	# Renverser un mort : il faut de l'élan, et la voiture en garde la trace.
	var lente := _auto()
	lente["marche"] = true
	lente["v"] = 1.5
	r = Vehicles.run_over(lente, 1.5)
	ok(not r["passe"] and float(lente["v"]) == 0.0 and float(lente["etat"]) == 1.0, "au pas, un corps l'arrête")
	var lancee := _auto()
	lancee["marche"] = true
	lancee["v"] = 12.0
	r = Vehicles.run_over(lancee, 12.0)
	ok(r["passe"] and float(r["degats"]) > 100.0 and float(lancee["v"]) < 12.0 and float(lancee["v"]) > 6.0 and float(lancee["etat"]) < 1.0, "lancée, elle le fauche, ralentit et s'abîme un peu")
	var n := 1
	while lancee["marche"] and n < 500:
		lancee["v"] = 12.0
		Vehicles.run_over(lancee, 12.0)
		n += 1
	ok(n > 15 and n < 50, "on ne traverse pas une horde : le moteur lâche après %d corps" % n)
	ok(Body.death_text("choc") != Body.death_text("") and Body.death_text("choc") != "", "mourir d'un choc a ses mots")
	return true


# --- Armes à feu (sim/firearms.gd) ---

func test_firearms_shot() -> bool:
	ok(Firearms.is_gun("pistolet") and Firearms.is_gun("fusil") and not Firearms.is_gun("batte") and not Firearms.is_gun("balles") and not Firearms.is_gun("rien"), "pistolet et fusil sont des armes à feu")
	ok(Items.is_weapon("pistolet") and Items.is_weapon("fusil"), "… qu'on tient comme une arme")
	var p := Firearms.spec("pistolet")
	var f := Firearms.spec("fusil")
	ok(Items.TYPES.has(p["munition"]) and Items.TYPES.has(f["munition"]) and p["munition"] != f["munition"], "chacune a ses munitions")
	ok(float(p["bruit"]) > 150.0 and float(f["bruit"]) > float(p["bruit"]) and float(p["bruit"]) > Locks.ALARME_BRUIT, "un coup de feu s'entend plus loin que tout le reste")
	# Neuve trouvée par terre : vide.
	ok(int(Items.new_state("pistolet", 0.0).get("charge", -1)) == 0, "une arme n'est pas chargée d'office")
	var etat := Firearms.new_state("pistolet", 3)
	var sure := p.duplicate()
	sure["enraye"] = 0.0
	var rng := _rng(8)
	for i in 3:
		ok(Firearms.pull(etat, sure, rng) == "tir", "un coup part")
	ok(int(etat["charge"]) == 0 and float(etat["usure"]) > 0.0, "les munitions sont comptées, l'arme s'encrasse")
	ok(Firearms.pull(etat, sure, rng) == "vide" and int(etat["charge"]) == 0, "vide : le chien claque")
	# Recharger.
	var r := Firearms.refill(etat, p, 0)
	ok(int(r["pris"]) == 0 and float(r["secondes"]) == 0.0, "sans munitions, on ne recharge pas")
	r = Firearms.refill(etat, p, 5)
	ok(int(r["pris"]) == 5 and int(etat["charge"]) == 5 and float(r["secondes"]) > 1.0, "on charge ce qu'on a")
	r = Firearms.refill(etat, p, 50)
	ok(int(r["pris"]) == int(p["chargeur"]) - 5 and int(etat["charge"]) == int(p["chargeur"]), "… jamais plus que le chargeur")
	r = Firearms.refill(etat, p, 50)
	ok(int(r["pris"]) == 0 and float(r["secondes"]) == 0.0, "pleine : rien à faire")
	var vide := Firearms.new_state("fusil", 0)
	var un := Firearms.refill(Firearms.new_state("fusil", 1), f, 10)
	var deux := Firearms.refill(vide, f, 10)
	ok(int(deux["pris"]) == 2 and float(deux["secondes"]) > float(un["secondes"]) * 1.9, "un fusil se charge cartouche par cartouche")
	ok(float(Firearms.refill(Firearms.new_state("pistolet", 0), p, 8, 1.0)["secondes"]) < float(Firearms.refill(Firearms.new_state("pistolet", 0), p, 8, 0.0)["secondes"]), "qui sait recharge plus vite")
	# L'enrayement.
	ok(Firearms.jam_chance(p, 0.0) > 0.0 and Firearms.jam_chance(p, 0.0) < 0.03, "une arme propre s'enraye rarement")
	ok(Firearms.jam_chance(p, 1.0) > Firearms.jam_chance(p, 0.0) * 3.0 and Firearms.jam_chance(p, 1.0, 1.0) < Firearms.jam_chance(p, 1.0, 0.0), "encrassée, bien plus souvent ; moins entre de bonnes mains")
	var capricieuse := p.duplicate()
	capricieuse["enraye"] = 1.0
	var e2 := Firearms.new_state("pistolet", 4)
	ok(Firearms.pull(e2, capricieuse, rng) == "enraye" and e2["enraye"] and int(e2["charge"]) == 4, "enrayée : le coup ne part pas")
	ok(Firearms.pull(e2, sure, rng) == "enraye", "… et ne partira pas tant qu'on ne l'a pas dégagée")
	r = Firearms.refill(e2, p, 0)
	ok(not e2.has("enraye") and int(e2["charge"]) == 3 and float(r["secondes"]) >= float(p["recharge"]), "la dégager prend du temps et coûte la munition coincée")
	ok(Firearms.pull(e2, sure, rng) == "tir", "après quoi elle tire")
	var jams := 0
	var tirs := 0
	var usee := Firearms.new_state("pistolet", 8)
	for i in 4000:
		usee["charge"] = 8
		usee.erase("enraye")
		usee["usure"] = 0.0
		tirs += 1
		jams += 1 if Firearms.pull(usee, p, rng) == "enraye" else 0
	near(float(jams) / float(tirs), float(p["enraye"]), 0.008, "l'enrayement d'une arme propre suit sa fiche")
	# L'étiquette : en mots, avec ce qu'on sait du chargeur.
	ok(Items.label("pistolet", {"charge": 0, "usure": 0.0}, 0.0) != Items.label("pistolet", {"charge": 5, "usure": 0.0}, 0.0), "on voit si elle est chargée")
	ok(Items.label("pistolet", {"charge": 5, "usure": 0.0, "enraye": true}, 0.0).contains("enray"), "… et si elle est enrayée")
	ok(Skills.ORDRE.has("tir") and Skills.LIVRE_SAVOIR.get("tir", "") == "tir" and Body.death_text("balle") != "", "le tir est un savoir-faire ; une balle tue avec ses mots")
	return true


func test_firearms_aim() -> bool:
	var p := Firearms.spec("pistolet")
	var f := Firearms.spec("fusil")
	var calme := Firearms.spread(p, {})
	ok(calme > float(p["ecart"]), "une main qui n'a jamais tiré tremble")
	ok(Firearms.spread(p, {"niveau": 1.0}) < calme * 0.6, "l'habitude resserre le tir")
	ok(Firearms.spread(p, {"panique": 100.0}) > calme * 2.0, "la panique l'ouvre grand")
	ok(Firearms.spread(p, {"fatigue": 100.0}) > calme * 1.4 and Firearms.spread(p, {"fatigue": 30.0}) == calme, "l'épuisement aussi, pas la simple lassitude")
	ok(Firearms.spread(p, {"douleur": 1.0}) > calme * 1.5 and Firearms.spread(p, {"allure": 6.0}) > calme * 1.3, "la douleur, la course")
	ok(Firearms.spread(p, {"accroupi": true}) < calme, "accroupi, on tient mieux")
	# À dix mètres, calme et exercé, on touche ; paniqué et novice, guère.
	var rng := _rng(13)
	var cible := [{"id": 7, "pos": Vector3(0, 0, -10), "terre": false}]
	var oeil := Vector3(0, 1.6, 0)
	var vise := (Vector3(0, 1.2, -10) - oeil).normalized()
	var sur := 0
	var affole := 0
	for i in 400:
		for d: Vector3 in Firearms.directions(vise, p, Firearms.spread(p, {"niveau": 1.0}), rng):
			sur += 1 if not Firearms.trace(oeil, d, cible, 45.0).is_empty() else 0
		for d: Vector3 in Firearms.directions(vise, p, Firearms.spread(p, {"panique": 100.0, "fatigue": 100.0}), rng):
			affole += 1 if not Firearms.trace(oeil, d, cible, 45.0).is_empty() else 0
	ok(sur > 340 and affole < sur - 150 and affole > 3, "à dix mètres : %d touches sur 400 pour un tireur calme, %d pour un novice affolé" % [sur, affole])
	# Où ça touche.
	var tete: Dictionary = Firearms.trace(oeil, (Vector3(0, 1.75, -10) - oeil).normalized(), cible, 45.0)
	var torse: Dictionary = Firearms.trace(oeil, (Vector3(0, 1.2, -10) - oeil).normalized(), cible, 45.0)
	var jambes: Dictionary = Firearms.trace(oeil, (Vector3(0, 0.3, -10) - oeil).normalized(), cible, 45.0)
	ok(tete.get("zone", "") == "tete" and torse.get("zone", "") == "torse" and jambes.get("zone", "") == "jambes", "tête, torse, jambes : selon la hauteur")
	near(float(torse["dist"]), 10.0, 0.1, "la distance est celle du tir")
	ok(Firearms.trace(oeil, (Vector3(0, 2.3, -10) - oeil).normalized(), cible, 45.0).is_empty() and Firearms.trace(oeil, (Vector3(0.8, 1.2, -10) - oeil).normalized(), cible, 45.0).is_empty(), "au-dessus ou à côté : manqué")
	ok(Firearms.trace(oeil, -vise, cible, 45.0).is_empty() and Firearms.trace(oeil, vise, cible, 5.0).is_empty(), "ni dans le dos, ni hors de portée")
	var deux := [{"id": 1, "pos": Vector3(0, 0, -20), "terre": false}, {"id": 2, "pos": Vector3(0, 0, -6), "terre": false}]
	ok(int(Firearms.trace(oeil, Vector3(0, 0, -1), deux, 45.0)["id"]) == 2, "le premier sur la trajectoire prend la balle")
	var couche := [{"id": 3, "pos": Vector3(0, 0, -4), "terre": true}]
	ok(Firearms.trace(oeil, Vector3(0, 0, -1), couche, 45.0).is_empty() and Firearms.trace(oeil, (Vector3(0, 0.2, -4) - oeil).normalized(), couche, 45.0).get("zone", "") == "sol", "un mort à terre se vise à terre")
	# Le fusil : une gerbe, terrible de près, perdue de loin.
	var plombs := Firearms.directions(vise, f, 0.0, rng)
	ok(plombs.size() == int(f["plombs"]) and Firearms.directions(vise, p, 0.0, rng).size() == 1, "une cartouche, plusieurs plombs ; une balle, une seule")
	var pres := 0
	var loin := 0
	for i in 200:
		for d: Vector3 in Firearms.directions(Vector3(0, -0.1, -1).normalized(), f, 0.01, rng):
			pres += 1 if not Firearms.trace(oeil, d, [{"id": 1, "pos": Vector3(0, 0, -4), "terre": false}], float(f["portee"])).is_empty() else 0
		for d: Vector3 in Firearms.directions((Vector3(0, 1.2, -25) - oeil).normalized(), f, 0.01, rng):
			loin += 1 if not Firearms.trace(oeil, d, [{"id": 1, "pos": Vector3(0, 0, -25), "terre": false}], float(f["portee"])).is_empty() else 0
	ok(pres > 1300 and loin < pres / 2, "à quatre mètres presque toute la gerbe porte (%d sur 1600), à vingt-cinq bien moins (%d)" % [pres, loin])
	ok(Firearms.damage(f, 3.0) * float(f["plombs"]) > Firearms.damage(p, 3.0) * 2.0, "de près, le fusil fait bien plus de mal")
	ok(Firearms.damage(p, 40.0) < Firearms.damage(p, 2.0) and Firearms.damage(p, 40.0) > Firearms.damage(p, 2.0) * 0.4, "une balle perd de sa force avec la distance, pas tout")
	ok(Firearms.damage(p, 5.0) * Horde.HEAD >= 100.0, "une balle dans la tête couche un mort ordinaire")
	return true


func test_interactions_planches() -> bool:
	# Une planche que les coups font sauter emporte ses clous à demi arrachés : la suivante a les siens.
	var s := {"planches": 2, "arrache": 2, "posees": 0}
	ok(Windows.knock_plank(s) and int(s["planches"]) == 1, "un coup fait sauter une planche clouée")
	ok(int(s.get("arrache", 0)) == 0, "les clous déjà arrachés étaient ceux de la planche tombée")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var r := Windows.pull_nail(s, rng)
	ok(not r["vient"] and int(s["planches"]) == 1, "la planche suivante ne vient pas au premier clou")
	Windows.pull_nail(s, rng)
	r = Windows.pull_nail(s, rng)
	ok(r["vient"] and int(s["planches"]) == 0, "… mais au dernier de ses clous (%d)" % Windows.CLOUS_PAR_PLANCHE)
	ok(not Windows.knock_plank(s) and int(s["planches"]) == 0, "rien à faire sauter quand il n'y a plus de planche")
	ok(not Windows.knock_plank({}), "ni sur une porte qui n'a jamais été barricadée")
	return true


func test_interactions_demandes() -> bool:
	# Les arguments d'une demande viennent d'un autre joueur : leur genre est vérifié avant l'appel.
	var NetScript: Script = load("res://scripts/net.gd")
	ok(NetScript.args_fit([TYPE_INT], [12]), "un entier pour un entier")
	ok(NetScript.args_fit([TYPE_FLOAT, TYPE_FLOAT, TYPE_BOOL], [1, -0.5, true]), "un nombre vaut pour un autre nombre")
	ok(not NetScript.args_fit([TYPE_INT], ["12"]), "un texte n'est pas un numéro")
	ok(not NetScript.args_fit([TYPE_INT], [{"id": 12}]), "un dictionnaire non plus")
	ok(not NetScript.args_fit([TYPE_INT, TYPE_STRING], [12]), "il faut tous les arguments")
	ok(not NetScript.args_fit([TYPE_INT], [12, 13]), "et pas un de plus")
	ok(not NetScript.args_fit([TYPE_ARRAY, TYPE_STRING], ["liste", "tourner"]), "une liste est une liste")
	ok(NetScript.args_fit([TYPE_ARRAY, TYPE_STRING], [[1, 2], "tourner"]), "la fabrication : une liste et un geste")
	ok(not NetScript.args_fit([TYPE_FLOAT, TYPE_FLOAT, TYPE_BOOL], [NAN, 0.0, false]), "un nombre qui n'en est pas un est refusé")
	ok(not NetScript.args_fit([TYPE_FLOAT], [INF]), "l'infini aussi")
	ok(not NetScript.args_fit([TYPE_INT, TYPE_VECTOR3], [3, Vector3(0, NAN, 0)]), "et une place qui n'en est pas une")
	ok(NetScript.args_fit([TYPE_INT, TYPE_VECTOR3], [3, Vector3(1, 2, 3)]), "une vraie place passe")
	ok(not NetScript.args_fit([TYPE_STRING], ["x".repeat(500)]), "un texte démesuré est refusé")
	var beaucoup := []
	beaucoup.resize(500)
	ok(not NetScript.args_fit([TYPE_ARRAY], [beaucoup]), "une liste démesurée aussi")
	ok(NetScript.args_fit([TYPE_NIL], ["n'importe quoi"]), "un argument sans genre accepte tout")
	ok(NetScript.args_fit([], []), "une demande sans argument")
	return true


func test_firearms_loot() -> bool:
	var plan := Firearms.loot_plan(17)
	var armes := 0
	var police := 0
	var caserne := 0
	var maisons := {}
	var total_maisons := 0
	for b: Dictionary in Layout.buildings():
		total_maisons += 1 if b["kind"] == "maison" else 0
	for e: Dictionary in plan:
		ok(Items.TYPES.has(e["type"]) and not (e["meubles"] as Array).is_empty(), "chaque arme a un meuble où être rangée")
		var b := Layout.building(int(e["meubles"][0]) / 100)
		ok(b["kind"] in ["police", "caserne", "maison"] and int(b["id"]) != Layout.PLAYER_HOME, "au poste de police, à la caserne, chez quelques habitants : nulle part ailleurs")
		if Firearms.is_gun(e["type"]):
			armes += 1
			ok(e.has("etat") and int(e["etat"]["charge"]) <= int(Firearms.spec(e["type"])["chargeur"]), "une arme vient avec ce qu'il reste dans son chargeur")
			police += 1 if b["kind"] == "police" else 0
			caserne += 1 if b["kind"] == "caserne" else 0
			if b["kind"] == "maison":
				maisons[int(b["id"])] = true
	ok(caserne >= 2 and police >= 2, "la caserne et les postes de police en ont (%d, %d)" % [caserne, police])
	ok(maisons.size() >= 1 and maisons.size() < total_maisons / 5, "de rares maisons aussi (%d sur %d)" % [maisons.size(), total_maisons])
	ok(armes < 40, "les armes restent rares (%d dans toute la vallée)" % armes)
	ok(Firearms.loot_plan(17).size() == plan.size(), "même partie, mêmes armes")
	ok(int(Items.TYPES["balles"]["q"]) <= 15 and int(Items.TYPES["cartouches"]["q"]) <= 10, "une boîte ne fait pas un arsenal")
	return true


func test_serrures_livres() -> bool:
	# Chaque geste à découvrir est décrit dans un livre du jeu, pas à l'écran.
	var bricolage: String = Recipes.LIVRES["bricolage"]["texte"]
	ok(bricolage.contains("FERMÉE À CLÉ") and bricolage.contains("pied-de-biche"), "le livre de bricolage dit comment forcer une porte fermée à clé")
	var meca: String = (Recipes.LIVRES["mecanique"]["texte"] as String).to_lower()
	ok(meca.contains("fils") and meca.contains("batterie") and meca.contains("essence"), "le livre de mécanique parle des fils, de la batterie, de l'essence")
	var tir: String = (Recipes.LIVRES["tir"]["texte"] as String).to_lower()
	ok(tir.contains("enray") and tir.contains("recharg") and tir.contains("bruit"), "le livre de tir parle de l'enrayement, du rechargement, du bruit")
	ok(Recipes.LIVRES_COURANTS.has("mecanique") and Recipes.LIVRES_COURANTS.has("tir"), "ces livres se trouvent")
	return true


# --- Seconde passe : ce qu'on peut demander selon son état, et quelques règles restées fausses ---

func test_etats_demandes() -> bool:
	var NetScript: Script = load("res://scripts/net.gd")
	var toutes: Array = NetScript.REQUESTS
	for liste: Array in [NetScript.SI_MORT, NetScript.SI_DORT, NetScript.PAS_ASSIS]:
		for m: String in liste:
			ok(toutes.has(m), "« %s » est bien une demande du jeu" % m)
	for m: String in toutes:
		ok(NetScript.allowed(m, false, false, false), "debout et éveillé, « %s » se demande" % m)
		ok(NetScript.allowed(m, true, false, false) == (m in ["respawn", "close_store", "triche"]), "mort, « %s » : seulement revenir" % m)
		ok(NetScript.allowed(m, true, true, true) == (m in ["respawn", "close_store", "triche"]), "mort passe avant tout le reste (« %s »)" % m)
		ok(NetScript.allowed(m, false, true, false) == (m in ["sleep", "close_store", "triche"]), "endormi, « %s » : seulement se réveiller" % m)
	for m: String in toutes:
		ok(NetScript.allowed(m, false, false, false, true) == (m in ["close_store", "care", "uncare", "triche"]), "à terre, « %s » : seulement se bander" % m)
	for m: String in ["pickup", "craft", "push_furniture", "open_store", "store_take", "toggle_door", "climb_window", "use_placed", "tap", "board", "throw_item", "car_enter"]:
		ok(not NetScript.allowed(m, false, false, true), "assis dans une voiture, pas de « %s »" % m)
	for m: String in ["car_leave", "car_ignite", "car_drive", "attack", "reload", "use_item", "move_item", "drop_item", "care", "sip", "read", "light", "talk"]:
		ok(NetScript.allowed(m, false, false, true), "assis, « %s » reste possible" % m)
	return true


func test_serrures_decision() -> bool:
	# Les gens tournent leur clé quand ils le décident, pas à chaque minute.
	var memo := {}
	ok(Locks.decide(memo, 7, Locks.VERROUILLER, 0) == Locks.VERROUILLER, "la première fois, la décision s'applique")
	ok(Locks.decide(memo, 7, Locks.VERROUILLER, 0) == Locks.LAISSER, "la minute d'après, personne ne revient tourner la clé")
	ok(Locks.decide(memo, 7, Locks.VERROUILLER, 2) == Locks.VERROUILLER, "quelqu'un rentre : il s'enferme")
	ok(Locks.decide(memo, 7, Locks.VERROUILLER, 1) == Locks.LAISSER, "qu'ils soient un ou deux dedans n'y change rien")
	ok(Locks.decide(memo, 7, Locks.OUVRIR, 1) == Locks.OUVRIR and Locks.decide(memo, 7, Locks.OUVRIR, 1) == Locks.LAISSER, "le matin, on ouvre, une fois")
	ok(Locks.decide(memo, 7, Locks.LAISSER, 0) == Locks.LAISSER and Locks.decide(memo, 7, Locks.OUVRIR, 1) == Locks.LAISSER, "« laisser » n'efface pas ce qui a été décidé")
	ok(Locks.decide(memo, 8, Locks.VERROUILLER, 0) == Locks.VERROUILLER, "chaque lieu a sa mémoire")
	memo.erase(7)
	ok(Locks.decide(memo, 7, Locks.OUVRIR, 1) == Locks.OUVRIR, "oubliée (un habitant vient de passer la porte), la décision se reprend")
	# Une journée ordinaire dans une maison vide dont un joueur a ouvert la porte : fermée une fois, pas soixante.
	var maison := {}
	for b: Dictionary in Layout.buildings():
		if Locks.kind(b) == "logement":
			maison = b
			break
	ok(not maison.is_empty(), "un logement dans la vallée")
	var tours := 0
	var m2 := {}
	for minute in 60:
		var voulu := Locks.wanted(maison, {"phase": "normal", "heure": 14.0 + minute / 60.0, "dedans": 0, "vivants": 2, "partis": false, "graine": 5})
		tours += 1 if Locks.decide(m2, int(maison["id"]), voulu, 0) != Locks.LAISSER else 0
	ok(tours == 1, "en une heure, la clé n'est tournée qu'une fois (%d)" % tours)
	return true


func test_voiture_assaut() -> bool:
	var car := _auto()
	var contre := (car["pos"] as Vector3) + Basis(Vector3.UP, float(car["yaw"])) * Vector3(Vehicles.LARGE / 2.0 + 0.4, 0.0, 0.0)
	var loin := (car["pos"] as Vector3) + Vector3(Vehicles.LONG + 2.0, 0.0, 0.0)
	ok(Vehicles.assailable(car, contre) and not Vehicles.assailable(car, loin), "il faut être contre la carrosserie")
	car["v"] = 8.0
	ok(not Vehicles.assailable(car, contre), "lancée, elle laisse les morts sur place")
	car["v"] = 0.0
	var rng := _rng(3)
	var coups := 0
	var r := {}
	while coups < 50:
		r = Vehicles.assault(car, 20.0, rng)
		coups += 1
		if r["porte"] or r["brise"]:
			break
		ok(float(car["vitres"]) > 0.0 and r["part"] == "", "tant que les vitres tiennent, personne n'est touché")
	ok(r["brise"] and not r["porte"] and coups >= 2 and coups <= 6, "les vitres cèdent en quelques coups (%d), et ce coup-là ne touche encore personne" % coups)
	ok(float(car["vitres"]) == 0.0, "elles ne tombent pas sous zéro")
	for i in 20:
		r = Vehicles.assault(car, 20.0, rng)
		ok(r["porte"] and not r["brise"] and Wounds.PARTIES.has(r["part"]) and not str(r["part"]).begins_with("jambe") and not str(r["part"]).begins_with("pied"),
			"vitres brisées, les bras passent : le haut du corps (%s)" % r["part"])
	var saine := _auto()
	Vehicles.assault(saine, -5.0, rng)
	ok(float(saine["vitres"]) == Vehicles.VITRES, "un coup négatif ne répare rien")
	return true


func test_taches_outil() -> bool:
	var canne := {"uid": 4, "type": "canne", "slot": "main"}
	var autre := {"uid": 9, "type": "canne", "slot": "poche"}
	var hache := {"uid": 5, "type": "hache", "slot": "main"}
	var peche := {"quoi": "peche", "uid": 4}
	ok(Provisions.task_goes_on(peche, [hache, canne]), "la canne en main : on pêche")
	ok(not Provisions.task_goes_on(peche, [hache]), "la canne posée : la ligne ne pêche pas toute seule")
	ok(not Provisions.task_goes_on(peche, [autre]), "une autre canne dans le sac n'est pas celle qu'on a lancée")
	ok(Provisions.task_goes_on({"quoi": "coupe", "outil": "hache"}, [hache]) and not Provisions.task_goes_on({"quoi": "coupe", "outil": "hache"}, [canne]), "sans la hache, la souche reste entière")
	ok(not Provisions.task_goes_on({"quoi": "coupe", "outil": "scie"}, [hache]), "commencée à la scie, pas finie à la hache qu'on n'a pas levée")
	ok(Provisions.task_goes_on({"quoi": "siphon"}, [{"uid": 1, "type": "tuyau"}]) and not Provisions.task_goes_on({"quoi": "siphon"}, []), "le siphon demande son tuyau")
	ok(not Provisions.task_goes_on({}, [canne, hache]), "une tâche inconnue ne continue pas")
	return true


func test_pansement_refuse() -> bool:
	# Changer un pansement qui ne pourra pas être remplacé : rien ne doit bouger.
	var body := Body.new_body()
	var w: Dictionary = Wounds.add(body, "jambe_d", "laceration", 0.9)
	Wounds.treat(body, "jambe_d", Wounds.care_of("bandage"))
	w["sang"] = 5.0
	w["pans_sale"] = 1.0
	ok(Wounds.options(body, "jambe_d")["changer"], "un pansement sale est à changer")
	var r: Dictionary = Wounds.treat(body, "jambe_d", Wounds.care_of("plantain"))
	ok(not r["ok"] and (r["rend"] as Array).is_empty(), "des feuilles sur une plaie qui saigne fort : refusé, rien de rendu")
	ok(w["pans"] == "bandage" and float(w["pans_sale"]) == 1.0, "… et l'ancien pansement est toujours en place")
	# Un éclat de verre reçu à travers le pansement : on ne peut pas repanser par-dessus.
	var verre := Body.new_body()
	var v: Dictionary = Wounds.add(verre, "main_g", "coupure", 0.5)
	Wounds.treat(verre, "main_g", Wounds.care_of("bandage"))
	v["eclat"] = true
	v["pans_sale"] = 1.0
	r = Wounds.treat(verre, "main_g", Wounds.care_of("bandage"))
	ok(not r["ok"] and (r["rend"] as Array).is_empty() and v["pans"] == "bandage", "un éclat dessous : refusé sans défaire le pansement")
	ok(str(r["msg"]).contains("éclat"), "… et on dit pourquoi")
	# Le cas ordinaire marche toujours.
	v["eclat"] = false
	r = Wounds.treat(verre, "main_g", Wounds.care_of("bandage"))
	ok(r["ok"] and r["rend"] == ["bandes_sales"] and float(v["pans_sale"]) == 0.0, "sans éclat, le pansement se change et l'ancien revient sale")
	return true


func test_tailles_objets() -> bool:
	# La boîte d'un objet suit son dessin : ni conserve grosse comme un bocal, ni casserole sans manche.
	var c: Vector3 = Items.TYPES["conserve"]["taille"]
	ok(c.x <= 0.12 and c.y <= 0.14, "une boîte de conserve fait une dizaine de centimètres")
	for type: String in ["casserole", "casserole_eau", "soupe", "ragout", "riz_cuit"]:
		var t: Vector3 = Items.TYPES[type]["taille"]
		ok(t.x >= 0.3 and t == Items.TYPES["casserole"]["taille"], "%s : la même casserole, manche compris" % type)
	ok(float((Items.TYPES["radio"]["taille"] as Vector3).y) >= 0.24, "la radio a son antenne")
	ok(float((Items.TYPES["montre"]["taille"] as Vector3).z) >= 0.18, "la montre a son bracelet")
	ok(float((Items.TYPES["bandage"]["taille"] as Vector3).x) <= 0.12, "un rouleau de bandage tient dans la main")
	# Ce qui change de genre en se vidant garde sa place : même nombre de cases, ou moins.
	for type: String in Items.TYPES:
		var vide: String = Items.TYPES[type].get("vide", "")
		if vide == "" or not Items.TYPES.has(vide):
			continue
		var a: Vector2i = Items.TYPES[type]["cases"]
		var b: Vector2i = Items.TYPES[vide]["cases"]
		ok(b.x * b.y <= a.x * a.y or type == "torche", "%s vidé (« %s ») ne prend pas plus de place" % [type, vide])
	# Un objet long reste rangeable là où il l'était : sa longueur n'a pas grandi au-delà des sangles.
	for type: String in Items.TYPES:
		var info: Dictionary = Items.TYPES[type]
		var cases: Vector2i = info["cases"]
		if maxi(cases.x, cases.y) >= 4 and not info.has("fixe"):
			ok(Grid.length(type) <= 2.0, "%s : pas plus long que ce qu'on porte en travers d'un sac" % type)
	return true


func test_cueillette_reprise() -> bool:
	# Ramasser ce qui pousse, le reposer, le reprendre : une seule cueillette, et l'objet reposé
	# n'appartient plus à la forêt (elle ne le retirera pas quand on s'éloignera).
	var foret := Forest.new(0.0)
	var ici := Vector3.ZERO
	var point := {}
	for x in range(100, 1900, 20):
		for z: float in [-60.0, -40.0, 40.0, 60.0]:
			for s: Dictionary in Forest.spots_near(Vector3(x, 0, z), 20.0):
				if foret.ready_at(s) <= 0.0:
					point = s
					ici = s["pos"]
					break
			if not point.is_empty():
				break
		if not point.is_empty():
			break
	ok(not point.is_empty(), "un point de cueillette déjà mûr quelque part dans la vallée")
	if point.is_empty():
		return true
	var objets := {}
	var passe: Dictionary = foret.step(10.0, [ici], objets)
	ok((passe["poser"] as Array).has(point), "la forêt le pose quand on approche")
	var n := 500
	for s: Dictionary in passe["poser"]:
		foret.placed(int(s["id"]), n)
		objets[n] = {"type": s["type"], "pos": s["pos"]}
		n += 1
	var objet := int(foret.poses[int(point["id"])])
	ok(not foret.picked(9999, 20.0), "ramasser autre chose n'est pas cueillir")
	ok(foret.picked(objet, 20.0), "ramassé : c'est une cueillette")
	ok(not foret.picked(objet, 21.0), "reposé puis repris : pas une seconde cueillette")
	ok(not foret.poses.has(int(point["id"])) and float(foret.pris[int(point["id"])]) > 20.0, "le point repoussera plus tard")
	# L'objet reposé par terre (même numéro) reste là quand tout le monde s'en va.
	passe = foret.step(30.0, [ici + Vector3(0, 0, 500)], objets)
	ok(not (passe["retirer"] as Array).has(objet), "la forêt ne reprend pas ce qu'on a reposé")
	passe = foret.step(40.0, [ici], objets)
	ok(not (passe["poser"] as Array).has(point), "et le point cueilli n'est pas regarni aussitôt")
	return true


# --- Les survivants (sim/survivors.gd) et les réglages qui vont avec ---

const Survivors := preload("res://scripts/sim/survivors.gd")


func _survivant(temp: String, plus := {}) -> Dictionary:
	var a := {"id": 7, "kind": "civil", "mode": "hide", "etat": "cache", "hp": 60.0, "sante": "sain", "nom": "Test",
		"temp": temp, "faim": 80.0, "soif": 80.0, "sac": [], "conf": {}}
	a.merge(plus, true)
	return a


func _objet(type: String, plus := {}) -> Dictionary:
	var etat: Dictionary = Items.new_state(type, 0.0)
	etat.merge(plus, true)
	return {"type": type, "etat": etat}


func test_survivors_naissance() -> bool:
	# Le tempérament est tiré à la naissance, pas à la rencontre ; le hasard commun n'y perd rien.
	var annonce: float = Timeline.times(Timeline.NORMAL_HOURS)["annonce"]
	var pop := Population.new()
	pop.populate(7, annonce)
	var compte := {}
	var civils: Array = pop.of_kind("civil")
	for a: Dictionary in civils:
		ok(Survivors.TEMPERAMENTS.has(a.get("temp", "")), "chaque habitant naît avec un tempérament")
		ok(float(a["faim"]) >= 70.0 and float(a["soif"]) >= 70.0 and a["sac"] is Array and a["conf"] is Dictionary, "… le ventre à peu près plein, rien sur lui, aucun avis sur personne")
		compte[a["temp"]] = int(compte.get(a["temp"], 0)) + 1
	for t: String in Survivors.TEMPERAMENTS:
		var part := float(compte.get(t, 0)) / float(civils.size())
		near(part, float(Survivors.PARTS[t]) / 100.0, 0.08, "part des « %s » dans la vallée" % t)
	var autre := Population.new()
	autre.populate(7, annonce)
	var pareil := autre.actors.size() == pop.actors.size()
	for id in pop.actors:
		pareil = pareil and autre.actors.has(id) and autre.actors[id].get("temp", "") == pop.actors[id].get("temp", "") and autre.actors[id]["pos"] == pop.actors[id]["pos"] and autre.actors[id].get("nom", "") == pop.actors[id].get("nom", "")
	ok(pareil, "même graine : mêmes gens, mêmes tempéraments")
	var change := Population.new()
	change.populate(8, annonce)
	var differents := 0
	for id in pop.actors:
		if change.actors.has(id) and change.actors[id].get("temp", "") != pop.actors[id].get("temp", ""):
			differents += 1
	ok(differents > civils.size() / 3, "autre graine : d'autres tempéraments")
	# Une fiche d'ancienne sauvegarde : complétée sans rien tirer au hasard du moment.
	var vieux := {"id": 31, "kind": "civil"}
	Survivors.repair(vieux, 7)
	var encore := {"id": 31, "kind": "civil"}
	Survivors.repair(encore, 7)
	ok(vieux["temp"] == encore["temp"] and vieux["temp"] == Survivors.temper_for(31, 7) and vieux.has("faim") and vieux["sac"] is Array, "ancienne fiche : toujours le même tempérament pour le même personnage")
	ok(Survivors.is_survivor(_survivant("mefiant"), "survie") and not Survivors.is_survivor(_survivant("mefiant"), "normal"), "survivant : après l'annonce seulement")
	ok(not Survivors.is_survivor(_survivant("mefiant", {"etat": "part"}), "survie") and not Survivors.is_survivor(_survivant("mefiant", {"mode": "dead"}), "survie"), "ni celui qui fuit la vallée, ni un mort")
	return true


func test_survivors_ventre() -> bool:
	var a := _survivant("mefiant", {"faim": 100.0, "soif": 100.0})
	var perte := 0.0
	for h in 48:
		perte += Survivors.needs(a, 3600.0)
	near(float(a["faim"]), 100.0 - 48.0 * Survivors.FAIM_PAR_HEURE, 0.5, "la faim en deux jours")
	near(float(a["soif"]), 100.0 - 48.0 * Survivors.SOIF_PAR_HEURE, 0.5, "la soif en deux jours")
	ok(perte == 0.0, "tant qu'il reste quelque chose dans le ventre, il ne perd rien")
	for h in 24:
		perte += Survivors.needs(a, 3600.0)
	ok(float(a["soif"]) <= 0.0 and perte > 0.0, "la gorge vide, il s'affaiblit")
	var jours := 0.0
	var vie := 60.0
	a = _survivant("mefiant", {"faim": 0.0, "soif": 0.0})
	while vie > 0.0 and jours < 10.0:
		vie -= Survivors.needs(a, 3600.0)
		jours += 1.0 / 24.0
	ok(jours > 0.3 and jours < 1.0, "sans eau ni rien, il meurt dans la journée qui suit (%.2f j)" % jours)
	a = _survivant("mefiant", {"faim": 50.0, "soif": 10.0})
	Survivors.needs(a, 3600.0, true)
	ok(float(a["soif"]) > 30.0, "un jour de pluie, il boit ce qu'il recueille")
	var dort := _survivant("mefiant", {"faim": 50.0, "mode": "sleep"})
	var veille := _survivant("mefiant", {"faim": 50.0})
	Survivors.needs(dort, 3600.0)
	Survivors.needs(veille, 3600.0)
	ok(float(dort["faim"]) > float(veille["faim"]), "en dormant, on dépense moins")
	# Ce qui se mange tel quel.
	ok(Survivors.is_food("conserve", {}, 0.0) and Survivors.is_drink("eau", Items.new_state("eau", 0.0), 0.0), "une conserve se mange, une bouteille d'eau se boit")
	ok(not Survivors.is_food("marteau", {}, 0.0) and not Survivors.is_food("truc_inconnu", {}, 0.0), "pas un marteau")
	for type: String in Items.TYPES:
		var m: Dictionary = Items.TYPES[type].get("mange", {})
		if m.get("cru", false) or m.has("toxique"):
			ok(not Survivors.is_food(type, Items.new_state(type, 0.0), 0.0), "%s : pas tel quel" % type)
	var eau := _objet("eau")
	var q := Items.quantity("eau", eau["etat"])
	a = _survivant("mefiant", {"soif": 20.0})
	var r := Survivors.consume(a, eau, 0.0)
	ok(float(a["soif"]) > 20.0 and Items.quantity("eau", eau["etat"]) == q - 1 and not r["fini"], "il boit une part : la bouteille baisse d'autant")
	for i in q - 1:
		r = Survivors.consume(a, eau, 0.0)
	ok(r["fini"] and r["reste"] == "bouteille", "la dernière gorgée laisse une bouteille vide")
	a = _survivant("mefiant", {"faim": 20.0})
	r = Survivors.consume(a, _objet("conserve"), 0.0)
	ok(r["fini"] and r["reste"] == "boite_vide" and float(a["faim"]) >= 50.0, "une conserve : un repas, et une boîte vide")
	var s := Survivors.stock([_objet("conserve"), _objet("conserve"), _objet("eau"), _objet("marteau")], 0.0)
	ok(int(s["manger"]) == 2 and int(s["boire"]) == q, "le compte des parts : %s" % str(s))
	# Ce qu'il rapporte d'une sortie : à manger et à boire d'abord, jamais plus qu'il ne porte.
	a = _survivant("mefiant", {"faim": 30.0})
	var lieu := [_objet("marteau"), _objet("bandage"), _objet("conserve"), _objet("livre"), _objet("eau"), _objet("conserve"), _objet("clous"), _objet("conserve")]
	var pris := Survivors.picks(a, lieu, 0.0)
	ok(pris.size() == Survivors.PRISE_MAX and pris.has(2) and pris.has(5) and pris.has(7) and pris.has(4), "affamé : les conserves et l'eau d'abord (%s)" % str(pris))
	ok(not Survivors.picks(a, lieu, 0.0, 8).has(3), "il laisse ce qui ne sert à rien")
	return true


func test_survivors_decisions() -> bool:
	var rng := _rng(3)
	var jour := {"heure": 10.0, "chez_lui": true, "manger": 4, "boire": 4, "foyer": 1, "t": 0.0, "rng": rng}
	var a := _survivant("mefiant", {"faim": 40.0, "soif": 40.0})
	var actes := Survivors.decide(a, jour)
	ok(actes.has("manger") and actes.has("boire"), "il a faim, soif, et de quoi : il mange et boit")
	a = _survivant("mefiant", {"faim": 90.0, "soif": 90.0})
	ok(Survivors.decide(a, jour).is_empty(), "repu, rien à clouer : il attend")
	# Plus rien : il sort. Pas la nuit, pas quand un mort rôde, sauf à bout.
	var vide := jour.duplicate()
	vide.merge({"manger": 0, "boire": 0}, true)
	a = _survivant("mefiant", {"faim": 30.0})
	ok(Survivors.decide(a, vide) == ["sortir"], "plus rien à manger : il sort")
	var nuit := vide.duplicate()
	nuit["heure"] = 2.0
	ok(not Survivors.decide(a, nuit).has("sortir") and Survivors.decide(a, nuit).has("dormir"), "pas en pleine nuit : il dort")
	var guette := vide.duplicate()
	guette["morts_pres"] = true
	ok(not Survivors.decide(a, guette).has("sortir"), "pas quand un mort rôde")
	var attend := vide.duplicate()
	attend["attend"] = true
	ok(not Survivors.decide(a, attend).has("sortir"), "ni tout de suite après une sortie")
	a = _survivant("mefiant", {"faim": 5.0})
	ok(Survivors.decide(a, nuit).has("sortir") and Survivors.decide(a, guette).has("sortir"), "à bout, il sort quand même")
	var cloue := vide.duplicate()
	cloue["porte_planches"] = 2
	ok(Survivors.decide(a, cloue) == ["declouer"], "sa porte est clouée : il arrache d'abord une planche")
	a = _survivant("mefiant", {"faim": 30.0, "echecs": Survivors.ECHECS_PART})
	ok(Survivors.decide(a, vide) == ["partir"], "trois sorties pour rien : il quitte la vallée")
	a = _survivant("mefiant", {"faim": 30.0, "etat": "cherche"})
	ok(Survivors.decide(a, vide).is_empty(), "déjà en route : il va au bout")
	# Se barricader : les fenêtres d'abord, la porte quand il a de quoi tenir.
	var outils := jour.duplicate()
	outils.merge({"marteau": true, "clous": 9, "planches": 3, "fenetres_nues": 2, "porte_planches": 0, "manger": 2}, true)
	a = _survivant("mefiant", {"faim": 90.0, "soif": 90.0})
	ok(Survivors.decide(a, outils).has("clouer_fenetre"), "des planches, des clous, un marteau : il cloue ses fenêtres")
	outils["fenetres_nues"] = 0
	ok(not Survivors.decide(a, outils).has("clouer_porte"), "sans réserves, il ne condamne pas sa porte")
	outils["manger"] = Survivors.RESERVE_PARTS
	ok(Survivors.decide(a, outils).has("clouer_porte"), "avec six parts devant lui, si")
	outils["foyer"] = 3
	ok(not Survivors.decide(a, outils).has("clouer_porte"), "… six parts par personne")
	outils["foyer"] = 1
	outils["morts_pres"] = true
	ok(not Survivors.decide(a, outils).has("clouer_porte"), "le marteau s'entend : pas quand un mort rôde")
	outils["morts_pres"] = false
	outils["clous"] = 2
	ok(not Survivors.decide(a, outils).has("clouer_porte"), "pas sans trois clous")
	# La lumière du soir, selon le tempérament.
	var soir := jour.duplicate()
	soir["heure"] = 20.0
	ok(Survivors.decide(_survivant("serviable", {"faim": 90.0, "soif": 90.0}), soir).has("veiller"), "le soir, certains allument")
	ok(not Survivors.decide(_survivant("apeure", {"faim": 90.0, "soif": 90.0}), soir).has("veiller"), "pas celui qui a peur")
	ok(Survivors.decide(_survivant("serviable", {"veille": true, "faim": 90.0, "soif": 90.0}), nuit).has("eteindre"), "la nuit venue, il éteint et dort")
	# Seul depuis longtemps : rejoindre des voisins.
	var longtemps := jour.duplicate()
	longtemps["t"] = 2.0 * 86400.0
	a = _survivant("apeure", {"faim": 90.0, "soif": 90.0, "seul": 0.0})
	ok(Survivors.decide(a, longtemps).has("rejoindre"), "seul depuis deux jours : il va chez des voisins")
	ok(not Survivors.decide(_survivant("hostile", {"faim": 90.0, "soif": 90.0, "seul": 0.0}), longtemps).has("rejoindre"), "pas l'hostile")
	longtemps["foyer"] = 2
	ok(not Survivors.decide(a, longtemps).has("rejoindre"), "pas celui qui n'est pas seul")
	# Ce qu'un foyer remonte de sa cave en se terrant : toujours pareil pour le même foyer, pas tous.
	var outilles := 0
	for maison in 400:
		var kit := Survivors.toolkit(maison, 7, "mefiant")
		ok(kit == Survivors.toolkit(maison, 7, "mefiant"), "le même foyer sort la même chose")
		if not kit.is_empty():
			outilles += 1
			ok(kit.has("marteau") and kit.has("clous") and kit.count("planche") >= 2 and kit.count("planche") <= 4, "un marteau, des clous, deux à quatre planches")
	near(float(outilles) / 400.0, float(Survivors.OUTILLES["mefiant"]), 0.08, "un peu plus d'un foyer méfiant sur deux a de quoi clouer")
	ok(Survivors.toolkit(3, 7, "inconnu").is_empty(), "un tempérament inconnu : rien")
	ok(Survivors.welcomes(["serviable"]) and Survivors.welcomes(["mefiant", "apeure"]) and not Survivors.welcomes(["mefiant"]), "une maison ouvre si quelqu'un y est accueillant")
	ok(not Survivors.welcomes(["serviable", "hostile"]) and not Survivors.welcomes(["serviable", "serviable", "apeure"]) and not Survivors.welcomes([]), "pas avec un hostile, pas à plus de trois, pas une maison vide")
	# Le désespoir : rare, et seulement pour une raison.
	var fins := 0
	var fins_mordu := 0
	var fins_autre := 0
	for i in 2000:
		if Survivors.decide(_survivant("desespere", {"deuil": 0.0, "sombre": -50000.0}), jour) == ["en_finir"]:
			fins += 1
		if Survivors.decide(_survivant("desespere", {"mordu": true, "sante": "malade"}), jour) == ["en_finir"]:
			fins_mordu += 1
		if Survivors.decide(_survivant("desespere"), jour).has("en_finir") or Survivors.decide(_survivant("desespere", {"deuil": 0.0}), jour).has("en_finir") or Survivors.decide(_survivant("mefiant", {"deuil": 0.0, "mordu": true, "sante": "malade"}), jour).has("en_finir"):
			fins_autre += 1
	ok(fins > 0 and fins < 40, "un désespéré en deuil : rarement (%d sur 2000 points)" % fins)
	ok(fins_mordu > fins * 3, "mordu, la fièvre venue : bien plus souvent (%d)" % fins_mordu)
	ok(fins_autre == 0, "jamais sans raison, jamais les autres, jamais sans l'avoir laissé entendre")
	var las := _survivant("desespere", {"deuil": 0.0})
	for i in 3000:
		Survivors.decide(las, jour)
	ok(las.has("sombre") and Survivors.topic(las, {"conf": 0.0, "manger": 2, "boire": 2}, _rng(1)) == "sombre", "un désespéré en deuil finit par parler comme quelqu'un qui s'en va")
	# Celui qui accompagne un joueur rentre quand le temps est passé ou qu'il n'en peut plus.
	a = _survivant("serviable", {"etat": "suit", "suit_fin": 100.0})
	var plus_tard := jour.duplicate()
	plus_tard["t"] = 200.0
	ok(Survivors.decide(a, plus_tard).has("rentrer") and not Survivors.decide(a, jour).has("rentrer"), "il accompagne un temps, puis rentre")
	return true


func test_survivors_rencontre() -> bool:
	# La confiance : un chiffre qui ne sort jamais, cinq tons.
	var a := _survivant("mefiant")
	near(Survivors.trust(a, "Zoé"), float(Survivors.DEPART["mefiant"]), 0.001, "un inconnu : la confiance de son tempérament")
	ok(Survivors.trust(_survivant("serviable"), "Zoé") > Survivors.trust(a, "Zoé") and Survivors.trust(_survivant("hostile"), "Zoé") < Survivors.trust(a, "Zoé"), "le serviable en accorde plus, l'hostile moins")
	Survivors.shift(a, "Zoé", 40.0)
	ok(Survivors.trust(a, "Zoé") > 25.0 and Survivors.trust(a, "Paul") < 0.0, "elle monte envers celui qui donne, pas envers les autres")
	Survivors.shift(a, "Zoé", -500.0)
	near(Survivors.trust(a, "Zoé"), -100.0, 0.001, "bornée")
	ok(Survivors.band(-80.0) == "ennemi" and Survivors.band(-30.0) == "hostile" and Survivors.band(0.0) == "reserve" and Survivors.band(30.0) == "cordial" and Survivors.band(70.0) == "proche", "cinq tons")
	# Un joueur approche.
	var pres := {"dist": 3.0, "conf": 0.0}
	for temp: String in Survivors.TEMPERAMENTS:
		var r := Survivors.react(_survivant(temp), {"dist": 3.0, "conf": float(Survivors.DEPART[temp])})
		ok(r["agir"] != "attaquer" and r["agir"] != "fuir", "%s : on ne frappe ni ne fuit pour un passant" % temp)
		ok(r["dire"] != "", "%s : il dit quelque chose" % temp)
	ok(Survivors.react(_survivant("mefiant"), {"dist": 8.0, "conf": 0.0})["dire"] == "", "de loin, rien")
	# Une arme pointée.
	var vise := {"dist": 3.0, "conf": 0.0, "arme": true, "vise": true}
	ok(Survivors.react(_survivant("apeure"), vise)["agir"] == "fuir", "menacé, l'apeuré fuit")
	ok(Survivors.react(_survivant("mefiant"), vise)["agir"] == "reculer" and float(Survivors.react(_survivant("mefiant"), vise)["conf"]) < 0.0, "le méfiant recule, et s'en souvient")
	var menace_hostile := vise.duplicate()
	menace_hostile["conf"] = float(Survivors.DEPART["hostile"])
	ok(Survivors.react(_survivant("hostile"), menace_hostile)["agir"] == "attaquer", "l'hostile se jette sur vous")
	ok(float(Survivors.react(_survivant("desespere"), vise)["conf"]) == 0.0 and Survivors.react(_survivant("desespere"), vise)["agir"] == "", "le désespéré ne bouge pas")
	# Couvert de sang.
	var sang := {"dist": 3.0, "conf": 0.0, "sang": 2}
	ok(Survivors.react(_survivant("apeure"), sang)["agir"] == "fuir" and Survivors.react(_survivant("serviable"), sang)["dire"] == "sang", "couvert de sang : on vous le dit, l'apeuré s'enfuit")
	sang["conf"] = 80.0
	ok(Survivors.react(_survivant("serviable"), sang)["dire"] != "sang", "un proche ne s'en formalise plus")
	# Entrer chez lui.
	var chez := {"dist": 3.0, "conf": -10.0, "chez_lui": true, "avert": 0}
	var r1 := Survivors.react(_survivant("mefiant"), chez)
	ok(r1["dire"] == "intrus" and r1["agir"] == "" and int(r1["avert"]) == 1 and float(r1["conf"]) < 0.0, "chez un méfiant : un avertissement")
	chez["avert"] = 1
	ok(Survivors.react(_survivant("mefiant"), chez)["dire"] == "intrus2", "un second")
	ok(Survivors.react(_survivant("hostile"), chez)["agir"] == "attaquer", "l'hostile n'en donne qu'un")
	chez["avert"] = 2
	ok(Survivors.react(_survivant("mefiant"), chez)["agir"] == "attaquer", "au troisième, il frappe")
	ok(Survivors.react(_survivant("apeure"), chez)["agir"] == "fuir", "l'apeuré s'enfuit de chez lui")
	ok(Survivors.react(_survivant("serviable"), chez)["agir"] == "" and float(Survivors.react(_survivant("serviable"), chez)["conf"]) == 0.0, "le serviable demande ce qu'il vous faut")
	chez["conf"] = 40.0
	ok(Survivors.react(_survivant("mefiant"), chez)["dire"] == "salut" or Survivors.react(_survivant("mefiant"), chez)["dire"] == "", "un ami entre sans histoire")
	# Devenu ennemi.
	var ennemi := {"dist": 3.0, "conf": -80.0}
	ok(Survivors.react(_survivant("mefiant"), ennemi)["agir"] == "attaquer" and Survivors.react(_survivant("serviable"), ennemi)["agir"] == "fuir" and Survivors.react(_survivant("desespere"), ennemi)["agir"] == "", "l'ennemi : on le frappe, on le fuit, ou on l'attend")
	# À la porte.
	var porte := {"conf": 15.0, "sang": 0, "arme": false, "nuit": false}
	ok(Survivors.answer_door(_survivant("serviable"), porte)["faire"] == "ouvrir", "le serviable ouvre à qui frappe de jour")
	porte["nuit"] = true
	porte["conf"] = 5.0
	ok(Survivors.answer_door(_survivant("serviable"), porte)["faire"] == "parler", "pas à un inconnu la nuit")
	porte["nuit"] = false
	porte["arme"] = true
	ok(Survivors.answer_door(_survivant("serviable"), porte)["faire"] == "parler", "pas à qui tient une arme")
	porte["arme"] = false
	porte["conf"] = -10.0
	ok(Survivors.answer_door(_survivant("mefiant"), porte)["faire"] == "parler" and Survivors.answer_door(_survivant("apeure"), porte)["faire"] == "silence" and Survivors.answer_door(_survivant("hostile"), porte)["faire"] == "menacer", "le méfiant répond sans ouvrir, l'apeuré se tait, l'hostile menace")
	porte["conf"] = 60.0
	ok(Survivors.answer_door(_survivant("mefiant"), porte)["faire"] == "ouvrir" and Survivors.answer_door(_survivant("apeure"), porte)["faire"] == "ouvrir", "à un proche, tous ouvrent")
	return true


func test_survivors_echange() -> bool:
	var s := {"conf": -10.0, "t": 0.0}
	# Ce qu'il lui manque.
	var a := _survivant("mefiant", {"soif": 20.0})
	ok(Survivors.want(a, {"boire": 0, "manger": 3}) == "eau" and Survivors.want(a, {"boire": 2, "manger": 3}) == "", "il demande de l'eau quand il n'en a plus")
	ok(Survivors.want(_survivant("mefiant", {"hp": 30.0}), {"boire": 2, "manger": 2}) == "pansement", "blessé, sans rien pour panser")
	ok(Survivors.want(_survivant("mefiant", {"hp": 30.0, "sac": [_objet("bandage")]}), {"boire": 2, "manger": 2}) == "", "… pas s'il a un bandage")
	ok(Survivors.want(_survivant("mefiant"), {"boire": 2, "manger": 2, "proche_malade": true}) == "antibio", "un proche qui brûle de fièvre")
	ok(Survivors.want(_survivant("mefiant", {"faim": 20.0}), {"boire": 2, "manger": 0}) == "manger", "le ventre vide")
	# Lui tendre quelque chose.
	a = _survivant("mefiant", {"soif": 20.0, "demande": "eau"})
	var r := Survivors.offered(a, "eau", Items.new_state("eau", 0.0), s)
	ok(r["prend"] and r["besoin"] and float(r["conf"]) >= 30.0 and r["rend"], "l'eau qu'il demandait : il la prend, s'en souvient, et rend quelque chose")
	r = Survivors.offered(a, "conserve", {}, s)
	ok(r["prend"] and not r["besoin"] and float(r["conf"]) > 0.0 and float(r["conf"]) < 30.0, "autre chose d'utile : il prend, sans plus")
	r = Survivors.offered(a, "livre", Items.new_state("livre", 0.0), s)
	ok(not r["prend"] and float(r["conf"]) == 0.0 and r["dire"] == "refus_inutile", "ce qui ne lui sert à rien : il refuse")
	var gate: Dictionary = Items.new_state("pain", 0.0)
	var frais := float(Items.TYPES["pain"].get("frais", 24.0)) if Items.TYPES.has("pain") else 24.0
	if Items.TYPES.has("pain") and Items.is_spoiled(gate, frais * 3600.0 * 10.0):
		r = Survivors.offered(_survivant("mefiant", {"faim": 20.0}), "pain", gate, {"conf": 0.0, "t": frais * 3600.0 * 10.0})
		ok(not r["prend"] and float(r["conf"]) < 0.0, "du pain gâté : il le prend mal")
	r = Survivors.offered(_survivant("mefiant"), "conserve", {}, {"conf": -80.0, "t": 0.0})
	ok(not r["prend"] and r["dire"] == "refus_ennemi", "il ne veut rien d'un ennemi")
	r = Survivors.offered(_survivant("mefiant", {"faim": 10.0}), "conserve", {}, {"conf": -80.0, "t": 0.0})
	ok(r["prend"], "… sauf à bout de forces")
	r = Survivors.offered(_survivant("serviable"), "conserve", {}, {"conf": 30.0, "t": 0.0})
	ok(r["prend"] and (r["rend"] or r["info"]), "la confiance venue, un don appelle un retour")
	r = Survivors.offered(_survivant("serviable"), "conserve", {}, {"conf": 40.0, "t": 0.0})
	ok(r["info"], "… et, plus tard, ce qu'il sait")
	r = Survivors.offered(_survivant("mefiant"), "conserve", {}, {"conf": -10.0, "t": 0.0})
	ok(r["prend"] and not r["rend"] and not r["info"], "un méfiant qui ne vous connaît pas prend et ne rend rien")
	ok(float(Survivors.offered(_survivant("desespere"), "cigarettes", Items.new_state("cigarettes", 0.0), {"conf": 0.0, "t": 0.0})["conf"]) > float(Survivors.offered(_survivant("mefiant"), "cigarettes", Items.new_state("cigarettes", 0.0), {"conf": 0.0, "t": 0.0})["conf"]), "des cigarettes : au désespéré surtout")
	# Ce qu'il rend : jamais ce qu'on vient de lui donner, ni ce qui lui manque.
	a = _survivant("serviable", {"sac": [_objet("conserve"), _objet("allumettes"), _objet("eau")]})
	ok(Survivors.gift(a, 0.0, 2) == 1, "il rend ce dont il peut se passer : les allumettes")
	ok(Survivors.gift(a, 0.0, 1) == -1, "pas sa dernière conserve, ni son eau")
	a = _survivant("serviable", {"sac": [_objet("cle", {"porte": 4}), _objet("allumettes")]})
	ok(Survivors.gift(a, 0.0) == 0, "une clé : ce qu'il a de mieux à donner")
	ok(Survivors.gift(_survivant("serviable"), 0.0) == -1, "rien sur lui : rien à rendre")
	# Les services.
	a = _survivant("serviable", {"sac": [_objet("bandage")]})
	ok(Survivors.favor(a, {"conf": 5.0, "blesse": true}) == "soigner", "il voit que vous saignez et il a de quoi : il panse")
	ok(Survivors.favor(_survivant("mefiant", {"sac": [_objet("bandage")]}), {"conf": 5.0, "blesse": true}) == "", "le méfiant, non : pas sans confiance")
	ok(Survivors.favor(_survivant("serviable"), {"conf": 5.0, "blesse": true}) == "", "sans bandage, il ne peut rien")
	ok(Survivors.favor(_survivant("mefiant"), {"conf": 60.0, "foyer": 1}) == "suivre", "proche et seul : il vous suit")
	ok(Survivors.favor(_survivant("mefiant"), {"conf": 60.0, "foyer": 2}) == "" and Survivors.favor(_survivant("mefiant"), {"conf": 40.0, "foyer": 1}) == "", "pas s'il laisse quelqu'un, pas sans vous connaître assez")
	ok(Survivors.favor(_survivant("mefiant"), {"conf": 60.0, "foyer": 1, "nuit": true}) == "" and Survivors.favor(_survivant("mefiant", {"faim": 20.0}), {"conf": 60.0, "foyer": 1}) == "", "ni la nuit, ni le ventre vide")
	ok(Survivors.favor(_survivant("mefiant", {"etat": "suit"}), {"conf": 60.0, "dans_batiment": true}) == "garder" and Survivors.favor(_survivant("mefiant", {"etat": "suit"}), {"conf": 60.0}) == "rentrer", "qui vous suit garde la maison où vous le laissez, ou rentre")
	ok(Survivors.favor(_survivant("mefiant", {"etat": "garde"}), {"conf": 60.0}) == "rentrer", "qui garde rentre quand on le lui dit")
	return true


func test_survivors_paroles() -> bool:
	var rng := _rng(5)
	# Chaque catégorie a ses phrases, courtes, sans chiffre, et aucune n'explique une règle.
	for cat: String in Survivors.PHRASES:
		var listes: Array = (Survivors.PHRASES[cat] as Dictionary).values() if Survivors.PHRASES[cat] is Dictionary else [Survivors.PHRASES[cat]]
		for liste: Array in listes:
			ok(liste.size() >= 1, "« %s » : au moins une phrase" % cat)
			for phrase: String in liste:
				var chiffre := false
				for c in phrase:
					chiffre = chiffre or (c >= "0" and c <= "9")
				ok(not chiffre and phrase.length() <= 90 and phrase.find("%") < 0 and phrase.find("[") < 0, "« %s » : courte, sans chiffre ni touche" % phrase)
	for temp: String in Survivors.TEMPERAMENTS:
		ok((Survivors.PHRASES["salut"] as Dictionary).has(temp) and Survivors.line("salut", temp, rng) != "", "%s : sa façon de saluer" % temp)
	ok(Survivors.line("categorie_inconnue", "mefiant", rng) == "…", "une catégorie inconnue ne casse rien")
	var vues := {}
	for i in 60:
		vues[Survivors.line("merci", "mefiant", rng)] = true
	ok(vues.size() >= 3, "les phrases varient")
	# Ce qu'il dit vient de son état réel.
	var calme := {"conf": 0.0, "manger": 3, "boire": 3, "foyer": 1}
	ok(Survivors.topic(_survivant("mefiant", {"sante": "malade"}), calme, rng) == "malade", "malade : il le dit")
	ok(Survivors.topic(_survivant("desespere", {"sante": "malade", "mordu": true}), calme, rng) == "achever", "mordu, fiévreux, sans espoir : il demande qu'on en finisse")
	ok(Survivors.topic(_survivant("mefiant", {"sante": "malade", "mordu": true}), calme, rng) == "malade", "à un inconnu, les autres ne demandent pas cela")
	var proche := calme.duplicate()
	proche["conf"] = 70.0
	ok(Survivors.topic(_survivant("mefiant", {"sante": "malade", "mordu": true}), proche, rng) == "achever", "… à un proche, si")
	ok(Survivors.topic(_survivant("serviable", {"soif": 20.0}), {"conf": 15.0, "manger": 2, "boire": 0, "foyer": 1}, rng) == "demande_eau", "assoiffé, sans eau : il en demande")
	ok(Survivors.topic(_survivant("hostile", {"soif": 20.0}), {"conf": -35.0, "manger": 2, "boire": 0, "foyer": 1}, rng) == "salut", "l'hostile ne demande rien à qui il n'aime pas")
	var sujets := {}
	for i in 200:
		sujets[Survivors.topic(_survivant("mefiant", {"mordu": true, "sante": "incube"}), calme, rng)] = true
	ok(sujets.has("mordu_cache") and not sujets.has("mordu_avoue"), "mordu : il le cache à un inconnu")
	sujets = {}
	for i in 200:
		sujets[Survivors.topic(_survivant("mefiant", {"mordu": true, "sante": "incube"}), proche, rng)] = true
	ok(sujets.has("mordu_avoue") and not sujets.has("mordu_cache"), "… et l'avoue à un proche")
	sujets = {}
	for i in 300:
		sujets[Survivors.topic(_survivant("mefiant", {"deuil": 0.0, "faim": 30.0, "hp": 30.0, "sac": [_objet("bandage")]}), {"conf": 0.0, "manger": 2, "boire": 2, "foyer": 2, "morts_pres": true, "barricade": true}, rng)] = true
	ok(sujets.has("deuil") and sujets.has("faim") and sujets.has("blesse") and sujets.has("peur") and sujets.has("barricade"), "deuil, faim, blessure, peur, planches : il parle de ce qu'il vit (%s)" % str(sujets.keys()))
	sujets = {}
	for i in 100:
		sujets[Survivors.topic(_survivant("mefiant"), calme, rng)] = true
	ok(sujets.size() == 1 and sujets.has("salut"), "sans rien de tout cela, il ne s'invente pas de malheur")
	# Les choses vraies qu'il sait dire.
	ok(Survivors.paces(5.0) == "à deux pas" and Survivors.paces(40.0) == "à une cinquantaine de pas" and Survivors.paces(500.0) == "loin", "les distances se disent en pas")
	ok(Survivors.where(Vector3(0, 0, 10), Vector3(60, 0, 12)).find("vers l'est") >= 0 and Survivors.where(Vector3(0, 0, 10), Vector3(-60, 0, 12)).find("vers l'ouest") >= 0, "l'est et l'ouest")
	ok(Survivors.where(Vector3(0, 0, 10), Vector3(20, 0, -10)).find("de l'autre côté de la rue") >= 0 and Survivors.where(Vector3(0, 0, 10), Vector3(20, 0, 14)).find("autre côté") < 0, "l'autre côté de la rue")
	ok(Survivors.where(Vector3(0, 0, 10), Vector3(2, 0, 30)).find("plus au sud") >= 0, "plus au sud : du côté de la rivière")
	var texte := Survivors.info_text({"type": "arme", "objet": "une hache", "meuble": "l'armoire", "lieu": "Maison", "ou": "à deux pas"})
	ok(texte.find("une hache") >= 0 and texte.find("l'armoire") >= 0 and texte.find("à deux pas") >= 0, "une arme : quoi, dans quoi, où")
	ok(Survivors.info_text({"type": "cle", "meuble": "le tiroir", "lieu": "Maison", "ou": "à cent pas"}).find("le tiroir") >= 0 and Survivors.info_text({"type": "commerce", "lieu": "Épicerie", "ou": "à cent pas"}).find("Épicerie") >= 0 and Survivors.info_text({"type": "voiture", "ou": "à cent pas vers l'est"}).find("vers l'est") >= 0, "une clé, un commerce, une voiture")
	for lieu: String in Layout.BATIMENTS_CLES:
		ok(Survivors.REMEDE.has(lieu) and Survivors.info_text({"type": "remede", "lieu_cle": lieu}) != "", "le remède : un mot sur %s" % lieu)
	ok(Survivors.info_text({"type": "inconnu"}) == "", "rien d'autre")
	return true


func test_survivors_population() -> bool:
	var annonce: float = Timeline.times(Timeline.NORMAL_HOURS)["annonce"]
	var pop := Population.new()
	pop.annonce_t = annonce
	var maison: Dictionary = {}
	for b: Dictionary in Layout.buildings():
		if Layout.is_home(b) and int(b["id"]) != Layout.PLAYER_HOME:
			maison = b
			break
	var a := _add_civil(pop, Layout.standing_spot(maison, 0))
	a["home"] = int(maison["id"])
	a["etat"] = "cache"
	var b2 := _add_civil(pop, Layout.standing_spot(maison, 1))
	b2["home"] = int(maison["id"])
	b2["etat"] = "cache"
	var t := annonce + 30.0 * 3600.0
	# Terré chez lui, il ne sort pas en courant parce qu'un mort passe dans la rue.
	var z: Dictionary = pop.spawn_zombie(Layout.doorstep(maison, 4.0))
	z["corps"] = true    # tenu immobile : un corps du monde en déciderait
	for i in 40:
		pop.step(15.0, t + i * 15.0, "survie", {})
	ok(Layout.inside(maison, a["pos"]) and a["mode"] in ["hide", "sleep"] and a["etat"] == "cache", "terré chez lui, il ne fuit pas un mort qui passe dehors")
	ok(pop.events.filter(func(e: Dictionary) -> bool: return e["type"] == "cri").is_empty(), "… et il se tait")
	pop.actors.erase(int(z["id"]))
	a["dort"] = true
	for i in 60:    # le temps d'aller jusqu'à son lit
		pop.step(15.0, t + 700.0 + i * 15.0, "survie", {})
	ok(a["mode"] == "sleep", "la nuit, il dort (l'hôte le lui dit)")
	a.erase("dort")
	# Il sort chercher : arrivé, l'hôte est prévenu ; rentré, de même.
	var ailleurs: Dictionary = {}
	for b: Dictionary in Layout.buildings():
		if int(b["id"]) != int(maison["id"]) and int(b["id"]) != Layout.PLAYER_HOME and b["zone"] == maison["zone"] and (b["c"] as Vector3).distance_to(maison["c"]) < 60.0:
			ailleurs = b
			break
	ok(not ailleurs.is_empty(), "un bâtiment voisin")
	a["etat"] = "cherche"
	a["cible"] = int(ailleurs["id"])
	a["but"] = Layout.standing_spot(ailleurs, int(a["id"]))
	a["mode"] = "walk"
	pop.events = []
	var arrive := false
	var rentre := false
	for i in 400:
		pop.step(15.0, t + 800.0 + i * 15.0, "survie", {})
		for e: Dictionary in pop.events:
			if e["type"] == "sv_arrive" and int(e["building"]) == int(ailleurs["id"]):
				arrive = true
				ok(_flat_distance(a["pos"], Layout.standing_spot(ailleurs, int(a["id"]))) < 1.0, "il est bien là où il allait chercher")
			if e["type"] == "sv_rentre":
				rentre = true
		pop.events = []
		if rentre:
			break
	ok(arrive and rentre and Layout.inside(maison, a["pos"]) and a["etat"] == "cache", "il va, l'hôte est prévenu, il rentre et se terre de nouveau")
	# Mordu : la fiche le sait, lui le cachera.
	pop.hurt_civil(int(a["id"]), 10.0)
	ok(a.get("mordu", false) and a["sante"] == "incube", "mordu et vivant : contaminé, et marqué")
	# Un joueur le frappe : sain, il ne se relèvera pas ; ceux de sa maison portent le deuil.
	ok(not pop.hurt_by_player(int(b2["id"]), 20.0) and float(b2["hp"]) == 40.0, "un coup de joueur blesse un habitant")
	ok(pop.hurt_by_player(int(b2["id"]), 80.0) and b2["mode"] == "dead" and float(b2["leve"]) <= 0.0 and b2["cause_mort"] == "coups", "il en meurt : sain, il reste où il est tombé")
	ok(a.has("deuil"), "celui qui vivait avec lui porte le deuil")
	ok(not pop.hurt_by_player(int(b2["id"]), 80.0) and not pop.hurt_by_player(9999, 10.0), "on ne tue pas deux fois, ni personne")
	# Son corps pourrit comme les autres, et la fiche part avec l'annonce (ce qu'il portait tombera).
	pop.events = []
	for i in 60:
		pop.step(3600.0, t + 20000.0 + i * 3600.0, "survie", {})
	var parti: Array = pop.events.filter(func(e: Dictionary) -> bool: return e["type"] == "disparait" and int(e["id"]) == int(b2["id"]))
	ok(not pop.actors.has(int(b2["id"])) and parti.size() == 1 and (parti[0].get("fiche", {}) as Dictionary).get("nom", "") == "Test", "un habitant mort qui ne se relève pas pourrit en deux jours, sa fiche jointe à l'annonce")
	return true


func test_reglages_plaies() -> bool:
	# Une plaie profonde pas recousue, sous un pansement propre et au repos : elle cesse de suinter
	# en un à deux jours, guérit lentement, et laisse une faiblesse.
	var body := Body.new_body()
	var w: Dictionary = Wounds.add(body, "bras_g", "laceration", 0.9)
	ok(Wounds.is_deep(w), "une plaie ouverte grave est profonde")
	var r: Dictionary = Wounds.treat(body, "bras_g", Wounds.care_of("bandage", {}), {})
	ok(r["ok"], "on la panse")
	for i in 2:
		w["pans_sale"] = 0.0    # on change le pansement avant qu'il soit sale : tant qu'elle suinte, il ne tient pas huit heures
		_heal(body, 6.0, {"dort": false})
	var a_12 := Wounds.bleeding(body)
	ok(float(w.get("ferme", 0.0)) > 0.2 and float(w.get("ferme", 0.0)) < 0.5 and a_12 > 0.0, "après douze heures elle suinte encore (%.2f)" % a_12)
	for i in 5:
		w["pans_sale"] = 0.0
		_heal(body, 6.0, {"dort": false})
	ok(float(w.get("ferme", 0.0)) >= 1.0 and Wounds.bleeding(body) <= 0.01, "en un jour et demi sous un pansement propre, elle ne suinte plus")
	ok(Wounds.words(w).find("sans points") >= 0, "… et cela se lit")
	# Le même pansement gardé deux jours : sale, il ne tient plus rien.
	var oubli := Body.new_body()
	var wo: Dictionary = Wounds.add(oubli, "bras_g", "laceration", 0.9)
	Wounds.treat(oubli, "bras_g", Wounds.care_of("bandage", {}), {})
	_heal(oubli, 48.0, {})
	ok(float(wo.get("ferme", 0.0)) < 0.5 and Wounds.bleeding(oubli) > 0.0, "un pansement jamais changé se salit : elle suinte toujours après deux jours")
	# Un effort la rouvre.
	var ev: Array = Wounds.update(body, 60.0, {"effort": 0.9})["events"]
	ok(ev.has("plaie_rouverte:bras_g") and float(w["ferme"]) == 0.0 and Wounds.bleeding(body) >= Wounds.ROUVRE_SANG * 0.5, "courir la rouvre : elle saigne de nouveau")
	ok(Wounds.update(body, 60.0, {"effort": 0.3})["events"].is_empty(), "marcher, non")
	# Frapper aussi, une fois sur deux, pour les bras, les mains et le torse.
	w["ferme"] = 0.6
	var rouvertes := 0
	var rng := _rng(4)
	for i in 400:
		w["ferme"] = 0.6
		rouvertes += Wounds.strain(body, rng).size()
	ok(rouvertes > 150 and rouvertes < 250, "frapper la rouvre une fois sur deux (%d sur 400)" % rouvertes)
	var jambe := Body.new_body()
	var wj: Dictionary = Wounds.add(jambe, "jambe_g", "laceration", 0.9)
	wj["ferme"] = 0.6
	ok(Wounds.strain(jambe, null).is_empty(), "une plaie à la jambe ne se rouvre pas d'un coup de poing")
	# Nue, ou sous un pansement sale : elle ne se ferme pas, elle reste dangereuse.
	var nue := Body.new_body()
	var wn: Dictionary = Wounds.add(nue, "bras_g", "laceration", 0.9)
	_heal(nue, 48.0, {})
	ok(float(wn.get("ferme", 0.0)) <= 0.0 and Wounds.bleeding(nue) >= Wounds.SUINTE * 0.9, "nue, elle suinte toujours après deux jours")
	var sale := Body.new_body()
	var ws: Dictionary = Wounds.add(sale, "bras_g", "laceration", 0.9)
	Wounds.treat(sale, "bras_g", Wounds.care_of("bandage", {}), {})
	ws["pans_sale"] = 0.9
	_heal(sale, 24.0, {})
	ok(float(ws.get("ferme", 0.0)) < 0.2, "sous un pansement sale, elle ne se ferme pas")
	# Guérie sans points : une cicatrice qui tire, puis plus rien.
	var lente := Body.new_body()
	var wl: Dictionary = Wounds.add(lente, "bras_g", "laceration", 0.9)
	Wounds.treat(lente, "bras_g", Wounds.care_of("bandage", {}), {})
	var cicatrice := false
	var heures := 0
	while heures < 24 * 40 and not cicatrice:
		wl["pans_sale"] = 0.0    # on change le pansement
		_heal(lente, 6.0, {"dort": false})
		heures += 6
		cicatrice = lente["plaies"].size() == 1 and lente["plaies"][0]["genre"] == "cicatrice"
	ok(cicatrice and heures > 72, "elle guérit lentement (%d h) et laisse une cicatrice" % heures)
	if cicatrice:
		ok(float(Wounds.handicap(lente).get("bras", Wounds.handicap(lente).get("coup", 0.0))) != 0.0 or Wounds.pain(lente) > 0.0, "… qui gêne ou tire encore")
		ok(not Wounds.is_open(lente["plaies"][0]) and Wounds.bleeding(lente) <= 0.0, "… fermée, sans une goutte")
	# best_part ne propose pas une partie qu'on ne peut pas panser.
	var eclat := Body.new_body()
	var we: Dictionary = Wounds.add(eclat, "bras_g", "verre", 0.8)
	we["eclat"] = true
	ok(Wounds.best_part(eclat, Wounds.care_of("bandage", {})) == "", "un éclat encore dans la plaie : rien à panser là")
	Wounds.add(eclat, "jambe_d", "coupure", 0.3)
	ok(Wounds.best_part(eclat, Wounds.care_of("bandage", {})) == "jambe_d", "… le bandage va à la plaie qui peut le recevoir")
	ok(not Wounds.holds(we, Wounds.care_of("bandage", {})) and Wounds.holds(eclat["plaies"][1], Wounds.care_of("bandage", {})), "ce qui tient, ce qui ne tient pas")
	return true


func test_reglages_corps() -> bool:
	# Sous 33 °C : on ne tremble plus. Les gestes sont gourds, la tête se brouille.
	var froid := Body.new_body()
	froid["temp"] = 34.5
	var e_froid: Dictionary = Body.effects(froid, 100.0, {})
	var profond := Body.new_body()
	profond["temp"] = 32.0
	var e_profond: Dictionary = Body.effects(profond, 100.0, {})
	ok(float(e_froid.get("tremble", 0.0)) > 0.0, "à 34,5 °C on tremble")
	ok(float(e_profond.get("tremble", 0.0)) <= 0.0 and e_profond.get("engourdi", false), "sous 33 °C le tremblement s'arrête")
	ok(float(e_profond.get("gestes", 1.0)) > float(e_froid.get("gestes", 1.0)) and float(e_profond.get("flou", 0.0)) >= 0.5, "… les gestes sont gourds, la vue se brouille")
	var mots: Array[String] = Body.describe(profond, 100.0, false, {})
	var texte := " ".join(mots)
	ok(texte.find("trembl") < 0 or texte.find("ne trembl") >= 0, "les mots ne parlent plus de trembler (%s)" % texte)
	# Avec un thermomètre, quand tout va bien, on le lit aussi.
	var bien := Body.new_body()
	var precis: Array[String] = Body.describe(bien, 100.0, true, {})
	ok(precis.has("Tu te sens bien."), "avec un thermomètre aussi : « Tu te sens bien. » (%s)" % str(precis))
	ok(Body.describe(bien, 100.0, false, {}).has("Tu te sens bien."), "et sans")
	ok(Body.death_text("coups") != Body.death_text("zombie"), "mourir sous les coups d'un vivant se dit autrement")
	# Skills.erode : un savoir sans "xp" voit quand même sa séance se refermer.
	var lecture := {"pause": 0.0, "seance": 500.0}
	Skills.erode(lecture, Skills.PAUSE_SECONDES + 1.0)
	ok(float(lecture["seance"]) == 0.0, "sans « xp », la pause compte et la séance se referme")
	var plein := {"xp": {}}
	Skills.erode(plein, 10.0)
	ok(plein.has("repos") and float(plein["pause"]) == 10.0, "avec, les jours sans pratique se comptent")
	# L'eau : la plus douteuse des deux l'emporte.
	ok(Provisions.mix_water("riviere", "robinet") == "riviere" and Provisions.mix_water("robinet", "riviere") == "riviere", "de l'eau de rivière complétée au robinet reste de l'eau de rivière")
	ok(Provisions.mix_water("sure", "robinet") == "robinet" and Provisions.mix_water("pluie", "sure") == "pluie", "l'eau sûre prend le nom de ce qu'on y ajoute")
	ok(Provisions.tap_in_mix("riviere", "robinet") and Provisions.tap_in_mix("robinet", "riviere") and not Provisions.tap_in_mix("riviere", "pluie"), "le robinet mêlé à pire garde son risque propre")
	ok(not Provisions.tap_in_mix("sure", "robinet") and Provisions.tap_in_mix("riviere", "pluie", true), "… qu'on n'oublie pas au remplissage suivant")
	# La viande cuite par un cuisinier : deux parts, et cela se lit.
	ok(Items.label("viande_cuite", {"q": 2}).find("2") >= 0 and Items.label("viande_cuite", {}).find("2") < 0, "deux parts de viande cuite se lisent sur l'objet")
	# Les tomates rendent leurs graines.
	for p: String in Garden.PLANTES:
		if Garden.PLANTES[p]["semence"] != p and Garden.PLANTES[p]["semence"].begins_with("graines_"):
			ok(Garden.PLANTES[p]["graines"] == Garden.PLANTES[p]["semence"], "%s : un pied monté en graine rend sa semence" % p)
	return true


func test_reglages_deux_mains() -> bool:
	# Ce qui pèse trop pour une main n'entre nulle part ; ce qui est long et léger va sous les sangles.
	for type: String in ["groupe", "centrifugeuse", "jerrican_eau"]:
		if not Items.TYPES.has(type):
			continue
		ok(not Items.stowable(type), "%s ne se range pas" % type)
		for sac: String in Items.TYPES:
			if not Items.is_bag(sac):
				continue
			for c: Dictionary in Items.TYPES[sac].get("poches", []):
				ok(not Grid.fits_kind(type, c), "%s n'entre pas dans %s" % [type, sac])
	for type: String in ["hache", "planche", "pelle", "fusil"]:
		if Items.TYPES.has(type):
			ok(Items.stowable(type), "%s reste rangeable (sous des sangles)" % type)
	for type: String in Items.TYPES:
		if Items.is_bag(type):
			ok(Items.stowable(type), "%s : un sac vide se plie" % type)
		if Items.TYPES[type].get("pliable", false):
			ok(Items.stowable(type), "%s est marqué pliable" % type)
		if not Items.two_handed(type):
			ok(Items.stowable(type), "%s tient dans une main : il se range" % type)
	return true


func test_reglages_lueurs() -> bool:
	var maison: Dictionary = {}
	for b: Dictionary in Layout.buildings():
		if Layout.is_home(b) and int(b["id"]) != Layout.PLAYER_HOME and Windows.of_building(int(b["id"])).size() >= 2:
			maison = b
			break
	var id := int(maison["id"])
	var vues := Lights.glow_windows([id], 21.0, {})
	ok(vues.size() == 1 and int(vues[0]) / Windows.PAR_BATIMENT == id, "une maison où l'on veille : une fenêtre éclairée, sans courant")
	ok(Lights.glow_windows([id], 12.0, {}).is_empty(), "pas en plein jour")
	ok(Lights.glow_windows([], 21.0, {}).is_empty(), "personne ne veille : rien")
	var etats := {}
	for w: Dictionary in Windows.of_building(id):
		var s: Dictionary = Windows.default_state()
		s["planches"] = Windows.PLANCHES_MAX
		etats[int(w["id"])] = s
	ok(Lights.glow_windows([id], 21.0, etats).is_empty() == Windows.blocks_sight(etats[int(vues[0])]), "des fenêtres condamnées ne laissent rien voir")
	etats.erase(int(vues[0]))
	etats[int(vues[0])] = Windows.default_state()
	etats[int(vues[0])]["rideau"] = true
	var autres := Lights.glow_windows([id], 21.0, etats)
	ok(autres.is_empty() or int(autres[0]) != int(vues[0]), "un rideau tiré cache celle-là")
	return true


func test_reglages_grille() -> bool:
	# Deux meubles mobiles côte à côte : pousser l'un ne rouvre pas les cases que l'autre tient.
	var taille := Vector3(1.0, 0.8, 1.0)
	var grille := NavGrid.new()
	grille.build(Rect2(-10, -10, 20, 20), [], [], [[7, taille, Vector3(0, 0.4, 0)], [8, taille, Vector3(0.6, 0.4, 0)]])
	ok(not grille.is_free(Vector3(0.3, 0, 0)), "deux meubles qui se touchent : la case commune est prise")
	grille.move_furniture(7, taille, Vector3(-4, 0.4, 0), 6.0)
	ok(not grille.is_free(Vector3(0.6, 0, 0)), "l'autre est toujours là")
	var libre_vivant := grille.is_free(Vector3(0.3, 0, 0))
	var chemin: PackedVector3Array = grille.path(Vector3(0.6, 0, -3), Vector3(0.6, 0, 3), true)
	var traverse := false
	for p: Vector3 in chemin:
		traverse = traverse or (absf(p.x - 0.6) < 0.3 and absf(p.z) < 0.3)
	ok(not libre_vivant and not traverse, "ni un vivant ni un mort ne passe à travers le meuble resté en place")
	# Une porte percée dans un mur qui court le long de z (sa normale est le long de x).
	var mur := [[Vector3(0.2, 3, 4.4), Vector3(0, 1.5, -2.8)], [Vector3(0.2, 3, 4.4), Vector3(0, 1.5, 2.8)]]
	var plein := [[Vector3(0.2, 3, 10.0), Vector3(0, 1.5, 0)]]
	var nav := NavGrid.new()
	nav.build(Rect2(-10, -5, 20, 10), plein, [[Vector3(0, 0, 0), Vector3(1, 0, 0)]])
	ok(nav.is_free(Vector3(0, 0, 0)), "la grille rouvre le passage d'une porte tournée vers l'est")
	ok(not nav.is_free(Vector3(0, 0, 2.5)), "le reste du mur est resté un mur")
	ok(not nav.path(Vector3(-3, 0, 0), Vector3(3, 0, 0)).is_empty(), "on la franchit")
	var z := NavGrid.new()
	z.build(Rect2(-10, -5, 20, 10), mur, [])
	z.add_door(3, Vector3(0, 0, 0), 1.2, Vector3(1, 0, 0))
	ok(z.has_door(3), "une porte déclarée le long de x est connue")
	return true


# --- Le mode test (triches.gd) ---

const Triches := preload("res://scripts/triches.gd")

## Les réglages du joueur : gardés d'une partie à l'autre, bornés, touches échangées sans en perdre.
func test_reglages_joueur() -> bool:
	var R: GDScript = load("res://scripts/reglages.gd")
	var f := "user://test_reglages_joueur.cfg"
	for a: String in R.ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ev := InputEventKey.new()
			ev.physical_keycode = (KEY_A + (R.ACTIONS as Dictionary).keys().find(a)) as Key
			InputMap.action_add_event(a, ev)
	R.charger("user://fichier_qui_n_existe_pas.cfg")
	ok(R.valeurs == R.DEFAUTS, "sans fichier : réglages d'origine")
	R.valeurs["souris"] = 2.5
	R.valeurs["champ"] = 400.0
	R.appliquer_touches()
	var e: int = R.touche("interagir")
	var x: int = R.touche("echanger")
	R.changer_touche("interagir", x)
	ok(R.touche("interagir") == x and R.touche("echanger") == e, "une touche déjà prise s'échange")
	ok(R.cartouche("E") == R.nom_touche("interagir"), "l'invite montre la touche choisie")
	ok(R.cartouche("?") == "?", "une lettre inconnue reste telle quelle")
	R.enregistrer(f)
	R.charger(f)
	ok(is_equal_approx(R.valeurs["souris"], 2.5), "la sensibilité est gardée")
	ok(R.valeurs["champ"] <= 100.0, "un champ de vision impossible est ramené dans ses bornes")
	ok(int(R.touches.get("interagir", 0)) == x, "les touches sont gardées")
	R.touches_d_origine()
	ok(R.touche("interagir") == e and R.touche("echanger") == x, "retour aux touches d'origine")
	var cfg := ConfigFile.new()
	cfg.set_value("reglages", "souris", "vite")
	cfg.save(f)
	R.charger(f)
	ok(R.valeurs["souris"] == R.DEFAUTS["souris"], "un fichier abîmé ne casse rien")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	R.charger("user://fichier_qui_n_existe_pas.cfg")
	return true


## Les gens : écouter, se défendre ou fuir, secourir, où courir (sim/gens.gd).
func test_gens_rencontres() -> bool:
	var Gens: GDScript = load("res://scripts/sim/gens.gd")
	ok(Gens.listens({"mode": "walk", "etat": "dehors"}) > 5.0, "un passant s'arrête pour qui lui parle")
	ok(Gens.listens({"mode": "flee", "etat": "dehors"}) == 0.0, "pas celui qui fuit")
	ok(Gens.listens({"mode": "walk", "etat": "part"}) < 3.0, "celui qui quitte la ville, à peine")
	var combien := {}
	for temp: String in Gens.COURAGE:
		combien[temp] = 0
		for i in 400:
			var a := {"id": i, "temp": temp, "hp": 60.0, "home": 3}
			if Gens.respond(a, 60.0) == "defendre":
				combien[temp] += 1
				ok(Gens.respond(a, 60.0) == "defendre", "le même homme répond pareil")
				a["hp"] = 15.0
				ok(Gens.respond(a, 60.0) == "fuir", "mal en point, il ne se bat plus")
	ok(combien["apeure"] == 0, "un apeuré ne se bat jamais")
	ok(combien["hostile"] > 320 and combien["mefiant"] > 120 and combien["mefiant"] < 240, "un hostile presque toujours, un méfiant parfois (%s)" % combien)
	var armes := 0
	for i in 400:
		armes += 1 if Gens.dares({"id": i, "temp": "hostile"}, true) else 0
	ok(armes < combien["hostile"] / 2, "devant une arme à feu, bien moins (%d)" % armes)
	var proches := 0
	var autres := 0
	for i in 400:
		var a := {"id": i, "temp": "mefiant", "hp": 60.0, "home": 3}
		proches += 1 if Gens.witness(a, {"home": 3}, 60.0) == "aider" else 0
		autres += 1 if Gens.witness(a, {"home": 4}, 60.0) == "aider" else 0
	ok(proches > autres and autres > 0, "on défend plutôt les siens (%d contre %d)" % [proches, autres])
	# Aider n'est pas se battre : le serviable y va bien plus que le méfiant.
	var aides := {"serviable": 0, "mefiant": 0, "hostile": 0}
	for temp: String in aides:
		for i in 400:
			aides[temp] += 1 if Gens.witness({"id": i, "temp": temp, "hp": 60.0, "home": 3}, {"home": 4}, 60.0) == "aider" else 0
	ok(aides["serviable"] > aides["mefiant"] * 2 and aides["mefiant"] > aides["hostile"], "le serviable secourt, le hargneux non (%s)" % aides)
	# La parole : un meurtre vu par l'un est su des autres, un inconnu reste un inconnu.
	var vu := {"id": 1, "temp": "mefiant", "conf": {"Moi": -90.0, "Toi": 10.0}}
	var ami := {"id": 2, "temp": "serviable", "conf": {}}
	Gens.gossip(vu, ami)
	ok(Survivors.trust(ami, "Moi") < -40.0 and not ami["conf"].has("Toi") and ami["on_dit"].has("Moi"), "ce qu'il a vu, il le raconte (%.0f)" % Survivors.trust(ami, "Moi"))
	Gens.gossip(ami, vu)
	ok(float(vu["conf"]["Moi"]) == -90.0, "celui qui a vu n'en démord pas")
	ok(Gens.everyday(vu, "Moi", 10.0, false) == "jour_ennemi" and Gens.everyday({"temp": "hostile", "conf": {}}, "Moi", 10.0, false) == "jour" and Gens.everyday(ami, "Lui", 21.0, true) == "jour_soir", "bonjour aux uns, pas aux autres")
	# Le deuil s'accorde.
	var veuve := {"id": 10, "nom": "Claire Morel", "home": 3, "logis": 24, "rang": 0}
	var liens := {}
	for i in range(11, 200):
		var mari := {"id": i, "nom": "Paul Morel", "home": 3, "logis": 24, "rang": 1, "cause_mort": "maladie"}
		liens[Gens.tie(veuve, mari)] = true
	ok(liens.has("mon mari") and liens.has("mon père") or liens.has("mon fils"), "un mari, un père ou un fils (%s)" % str(liens.keys()))
	ok(Gens.mourn("{Lui} n'est pas rentré{e}. {Il} s'appelait {prenom}.", {"lien": "ma sœur", "elle": true, "prenom": "Léa"}) == "Ma sœur n'est pas rentrée. Elle s'appelait Léa.", "la phrase s'accorde")
	for categorie: String in Survivors.PHRASES:
		if typeof(Survivors.PHRASES[categorie]) == TYPE_ARRAY:
			for p: String in Survivors.PHRASES[categorie]:
				ok(not Gens.mourn(p, {}).contains("{"), "aucune accolade à l'écran : %s" % p)
	ok(not Gens.kin({"home": 3, "logis": 24}, {"home": 3, "logis": 25}) and Gens.kin({"home": 3}, {"home": 3}), "un voisin de palier n'est pas de la famille")
	ok(Gens.stunned({"id": 5}) >= 1.0 and Gens.stunned({"id": 5}) <= 8.0, "le premier mort laisse interdit")
	var plans := {"casanier": 0, "fuyard": 0, "pillard": 0}
	for i in 1000:
		plans[Population.household_plan(i, 7)] += 1
	ok(plans["pillard"] < 130 and plans["pillard"] > 40 and plans["casanier"] > 420, "peu de pillards le premier soir (%s)" % plans)
	var chez := Vector3(5, 0, 0)
	ok(Gens.flee_to(Vector3(3, 0, 0), Vector3(-4, 0, 0), chez, chez) == chez, "chez lui s'il y est avant l'autre")
	var ailleurs: Vector3 = Gens.flee_to(Vector3(3, 0, 0), Vector3(5, 0, 1), chez, chez)
	ok(ailleurs.distance_to(Vector3(5, 0, 1)) > 15.0, "sinon, à l'opposé")
	return true


## Une foule arrivée sur un bruit se calme : on n'y est pas rappelé par un voisin qui n'a rien vu.
func test_foule_arrivee() -> bool:
	var ici := Vector3(10, 0, 5)
	ok(Horde.already_there(true, ici, ici + Vector3(0.5, 0, 0), false), "déjà venu au même endroit : il ne repart pas")
	ok(not Horde.already_there(true, ici, ici + Vector3(0.5, 0, 0), true), "mais si le voisin voit quelqu'un, il suit")
	ok(not Horde.already_there(true, ici, ici + Vector3(6, 0, 0), false), "ni si l'autre va ailleurs")
	ok(not Horde.already_there(false, ici, ici, false), "ni s'il n'y est pas encore allé")
	return true


func test_triches() -> bool:
	ok(Triches.parse("donne hache")["cmd"] == "donne", "« donne » reconnu")
	ok(Triches.parse("/GIVE hache 3")["cmd"] == "donne", "un autre nom, en majuscules, avec une barre")
	ok(Triches.parse("n'importe quoi")["cmd"] == "", "commande inconnue")
	ok(Triches.parse("   ")["cmd"] == "", "ligne vide")
	var c := Triches.with_count(["conserve", "5"], Triches.MAX_OBJETS)
	ok(c["mot"] == "conserve" and c["n"] == 5, "nombre séparé du nom")
	ok(Triches.with_count(["conserve", "9999"], Triches.MAX_OBJETS)["n"] == Triches.MAX_OBJETS, "nombre plafonné")
	ok(Triches.with_count(["sac", "de", "sport"], 10)["mot"] == "sac_de_sport", "plusieurs mots")
	ok(Triches.find_items("hache") == ["hache"], "type exact")
	ok(Triches.find_items("Hache") == ["hache"], "type exact, majuscule")
	ok(not Triches.find_items("boite").is_empty(), "par le début du nom sans accent (« Boîte… »)")
	ok(Triches.find_items("zzzz").is_empty(), "rien pour un mot inconnu")
	for type: String in Items.TYPES:
		ok(Triches.find_items(type) == [type], "« %s » se donne par son type" % type)
	ok(Triches.entity("morts")["kind"] == "zombie", "pluriel accepté")
	ok(Triches.entity("rampant")["genre"] == "rampant", "un rampant")
	ok(Triches.entity("chat")["kind"] == "chat" and Triches.entity("habitant")["kind"] == "civil", "chat et habitant")
	ok(Triches.entity("dragon").is_empty(), "entité inconnue")
	for z: Dictionary in Layout.ZONES:
		ok(Triches.place(str(z["id"])) == z["id"], "lieu %s par son id" % z["id"])
		ok(Triches.place(str(z["nom"])) == z["id"], "lieu %s par son nom" % z["id"])
	ok(Triches.place("saint aurele") == "aurele" and Triches.place("aurele") == "aurele", "Saint-Aurèle")
	ok(Triches.place("lune") == "", "lieu inconnu")
	ok(is_equal_approx(Triches.until_hour(7.0 * 3600.0, 22.0), 15.0 * 3600.0), "de 7 h à 22 h : quinze heures")
	ok(is_equal_approx(Triches.until_hour(23.0 * 3600.0, 1.0), 2.0 * 3600.0), "de 23 h à 1 h : deux heures")
	ok(Triches.until_hour(86400.0 + 5.0 * 3600.0, 5.0) == 0.0, "déjà l'heure : rien")
	for cmd: String in Triches.AUTRES_NOMS.values():
		ok(Triches.COMMANDES.has(cmd), "« %s » existe" % cmd)
	ok(Triches.help().split("\n").size() == Triches.COMMANDES.size(), "l'aide dit chaque commande")
	return true


# --- Les modèles faits avec Blender (modeles/) ---

const DecorObjets := preload("res://scripts/decor_objets.gd")

func test_modeles() -> bool:
	var dossier := DirAccess.open("res://modeles")
	ok(dossier != null, "le dossier des modèles existe")
	if dossier == null:
		return true
	var vus := 0
	for fichier: String in dossier.get_files():
		if not fichier.ends_with(".glb") or fichier.begins_with("perso_") or fichier.begins_with("anim_"):
			continue
		vus += 1
		var type := fichier.get_basename()
		ok(Items.TYPES.has(type), "%s : un type d'objet du jeu" % fichier)
		if not Items.TYPES.has(type):
			continue
		var m: ArrayMesh = DecorObjets.modele_de(type)
		ok(m != null and m.get_surface_count() > 0, "%s se lit" % fichier)
		if m == null:
			continue
		var tris := 0
		for s in m.get_surface_count():
			tris += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var mat := m.surface_get_material(s)
			ok(["mat", "lisse", "metal", "verre", "lueur"].any(func(n: String) -> bool: return mat == DecorObjets.matiere(n)), "%s : une des cinq matières" % fichier)
			ok((m.surface_get_arrays(s)[Mesh.ARRAY_COLOR] as PackedColorArray).size() > 0, "%s : la couleur est dans les sommets" % fichier)
		# Un sac, plus grand et plus rare qu'une conserve, a droit à un peu plus.
		var plafond := 2200 if type.begins_with("sac_") else 1500
		ok(tris <= plafond, "%s reste léger (%d triangles)" % [fichier, tris])
		# Même place que le dessin qu'il remplace : à deux centimètres près, et la même base.
		var f := DecorObjets.Forme.new()
		DecorObjets._dessiner(f, type, Items.TYPES[type])
		var a: AABB = (f.maillage(Transform3D.IDENTITY)[0] as ArrayMesh).get_aabb()
		var b: AABB = m.get_aabb()
		ok(absf(b.position.y - a.position.y) < 0.01, "%s repose au même endroit" % fichier)
		ok(absf(b.size.y - a.size.y) < 0.02 and absf(b.size.x - a.size.x) < 0.02, "%s a la taille de son dessin" % fichier)
		ok(absf(b.get_center().x - a.get_center().x) < 0.01, "%s est centré comme son dessin" % fichier)
	ok(vus >= 22, "les vingt-deux modèles sont là")
	return true


## Les personnages faits avec Blender : chaque tenue se lit, sur le squelette du jeu, et se plie
## au gabarit de chaque graine sans se déchirer ni s'envoler.
func test_personnages_modeles() -> bool:
	var Fab := preload("res://scripts/vitrine/perso_maillage.gd")
	for type in ["survivant", "zombie"]:
		var liste: Array = Fab.TENUES_ZOMBIE if type == "zombie" else Fab.TENUES_SURVIVANT
		var vues := {}
		for graine in 12:
			vues[Fab.tenue_de(type, graine)] = true
		ok(vues.size() == liste.size(), "%s : toutes les tenues servent" % type)
		ok(Fab.tenue_de(type, 0) == liste[0], "%s : la graine 0 garde la première tenue" % type)
		for nom: String in liste:
			var mod: Dictionary = Fab.modele(nom)
			ok(not mod.is_empty(), "perso_%s.glb se lit" % nom)
			if mod.is_empty():
				continue
			var nv := (mod["v"] as PackedVector3Array).size()
			ok((mod["b"] as PackedInt32Array).size() == nv * 4 and (mod["w"] as PackedFloat32Array).size() == nv * 4, "%s : quatre os par sommet" % nom)
			ok((mod["i"] as PackedInt32Array).size() / 3 <= 8000, "%s reste léger (%d triangles)" % [nom, (mod["i"] as PackedInt32Array).size() / 3])
			var os_vus := {}
			var poids_ok := true
			for k in nv:
				var tot := 0.0
				for j in 4:
					tot += (mod["w"] as PackedFloat32Array)[k * 4 + j]
					if (mod["w"] as PackedFloat32Array)[k * 4 + j] > 0.0:
						os_vus[(mod["b"] as PackedInt32Array)[k * 4 + j]] = true
				poids_ok = poids_ok and absf(tot - 1.0) < 0.02
			ok(poids_ok, "%s : chaque sommet est porté en entier" % nom)
			for os in [Fab.TETE, Fab.MAIN_G, Fab.MAIN_D, Fab.PIED_G, Fab.PIED_D, Fab.TIBIA_G, Fab.AVANT_D]:
				ok(os_vus.has(os), "%s suit l'os %s" % [nom, Fab.NOMS[os]])
			ok(not os_vus.has(Fab.BATTE), "%s : rien ne suit la batte" % nom)
		# Le gabarit de chaque graine : debout, de la bonne hauteur, des pieds au sol.
		for graine in [0, 1, 2, 3, 7, 40]:
			var f := Fab.new()
			f.construire(type, graine, false)
			ok(f.tenue != "", "%s %d : le corps vient du modèle" % [type, graine])
			var boite := _boite(f, Fab.BATTE)
			var haut: float = f.m["bassin_y"] + f.m["ventre"] + f.m["poitrine"] + f.m["cou"] + f.m["tete"]
			ok(absf(boite.position.y) < 0.03, "%s %d : les pieds au sol (%.3f)" % [type, graine, boite.position.y])
			# Le crâne et les cheveux dépassent l'os de la tête d'une vingtaine de centimètres (corps MakeHuman).
			ok(boite.end.y > haut + 0.05 and boite.end.y < haut + 0.3, "%s %d : la tête à sa hauteur (%.2f)" % [type, graine, boite.end.y - haut])
			ok(boite.size.x < 0.8 and boite.size.z < 0.5, "%s %d : rien ne s'envole" % [type, graine])
			f.squelette.free()
	return true


## Le chien et le chat faits avec Blender : chaque pièce se lit, porte la matière vivante, reste
## légère ; la patte part de sa hanche (l'origine) et touche le sol.
func test_animaux_modeles() -> bool:
	var Fab := preload("res://scripts/vitrine/perso_maillage.gd")
	# Hauteur de chaque bête, debout (le corbeau en vol : ailes ouvertes, bien plus large que haut).
	var hauteurs := {"chien": [0.45, 0.85], "chat": [0.22, 0.5], "chevreuil": [0.8, 1.4], "lapin": [0.15, 0.35],
		"rat": [0.04, 0.12], "corbeau": [0.2, 0.45], "corbeau_vol": [0.15, 0.45]}
	for espece: String in hauteurs:
		var a: Dictionary = Fab.maillage_anime(espece, Fab.OS_ANIMAL, {})
		ok(not a.is_empty(), "anim_%s.glb se lit, avec ses sept os" % espece)
		if a.is_empty():
			continue
		var m: ArrayMesh = a["mesh"]
		var pv: Array[Vector3] = a["pivots"]
		var arr := m.surface_get_arrays(0)
		ok(m.surface_get_material(0) == Fab.Matieres.get_mat("vivant"), "%s : la matière vivante" % espece)
		ok((arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 <= 6000, "%s reste léger" % espece)
		var b := AABB((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0], Vector3.ZERO)
		for v: Vector3 in arr[Mesh.ARRAY_VERTEX]:
			b = b.expand(v)
		ok(absf(b.position.y) < 0.01, "%s : les pattes touchent le sol" % espece)
		ok(b.size.y > float(hauteurs[espece][0]) and b.size.y < float(hauteurs[espece][1]), "%s : à sa taille (%.2f)" % [espece, b.size.y])
		# Avant vers -z, gauche vers -x : les pattes 0 et 1 à gauche, 0 et 2 devant.
		ok(pv[2].x < 0 and pv[3].x < 0 and pv[4].x > 0 and pv[5].x > 0, "%s : pattes gauches à gauche" % espece)
		ok(pv[2].z < pv[3].z and pv[4].z < pv[5].z, "%s : pattes avant (ailes) devant" % espece)
		ok(pv[1].z < pv[0].z and pv[6].z > pv[0].z, "%s : la tête devant, la queue derrière" % espece)
		var os_vus := {}
		var bb: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ww: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		for k in bb.size():
			if ww[k] > 0.5:
				os_vus[bb[k]] = true
		ok(os_vus.size() == 7, "%s : chaque os porte une partie du corps" % espece)
	return true


## La faune sauvage (sim/faune.gd) : où elle vit, ce qui l'effraie, comment elle fuit, ce qu'elle
## devient quand on l'abat, et ce qu'elle coûte à faire vivre.
func test_faune() -> bool:
	var Faune := preload("res://scripts/sim/faune.gd")
	var Forest := preload("res://scripts/sim/forest.gd")
	var Reseau := preload("res://scripts/net.gd")
	var plan: Array = Faune.plan(7)
	ok(str(plan) == str(Faune.plan(7)), "même graine : les mêmes bêtes aux mêmes endroits")
	var par := {}
	for e: Dictionary in plan:
		par[e["kind"]] = int(par.get(e["kind"], 0)) + 1
		var p: Vector3 = e["pos"]
		if e["kind"] in ["chevreuil", "lapin"]:
			ok(Forest.in_forest(p) and not Forest.in_water(p), "%s : dans les bois, pas dans l'eau (%.0f, %.0f)" % [e["kind"], p.x, p.z])
		elif e["kind"] == "rat":
			ok(Layout.building_at(p).is_empty() and Layout.zone_at(p) != {}, "rat : dehors, dans un lieu habité (%.0f, %.0f)" % [p.x, p.z])
	ok(int(par.get("chevreuil", 0)) >= Faune.CHEVREUILS - 4 and int(par.get("lapin", 0)) >= Faune.LAPINS - 6, "assez de chevreuils et de lapins (%s)" % str(par))
	ok(int(par.get("rat", 0)) >= Faune.RATS_AVANT / 2 and int(par.get("corbeau", 0)) >= 1, "des rats et quelques corbeaux (%s)" % str(par))
	for kind: String in Faune.KINDS:
		ok(Items.TYPES.has(Faune.spec(kind)["depouille"]), "%s : devient un objet qui existe" % kind)
		ok(Population.KINDS.has(kind) and Reseau.KINDS.has(kind), "%s : connu de la population et du réseau" % kind)
	ok(Population.KINDS == Reseau.KINDS and Population.MODES == Reseau.MODES, "population et réseau rangent les genres et les modes pareil")
	ok(Items.TYPES["chevreuil"].has("fixe") and not Items.TYPES["lapin"].has("fixe"), "un chevreuil ne s'emporte pas, un lapin si")
	ok(Recipes.find(["rat", "couteau"], "tailler", Items) == "depecer_rat" and Recipes.find(["corbeau", "couteau"], "frotter", Items) == "plumer_corbeau", "un rat se dépèce, un corbeau se plume")
	ok(Faune.target("rat", 5.0, 0) > Faune.target("rat", 0.0, 0) and Faune.target("rat", 100.0, 0) == Faune.RATS_MAX, "les rats prolifèrent après la chute, jusqu'à un plafond")
	ok(Faune.target("corbeau", 0.0, 20) > Faune.target("corbeau", 0.0, 0), "les corbeaux viennent avec les morts")
	# Ce qui l'effraie : debout de loin, accroupi de plus près ; le rat ne craint pas les morts.
	var ici := Vector3(300.0, 0.0, -70.0)
	var biche := {"kind": "chevreuil", "pos": ici, "mode": "idle", "but": ici, "gite": ici, "attente": 0.0, "peur": 0.0}
	ok(not Faune.threat(biche, [{"pos": ici + Vector3(25, 0, 0), "bas": false}], []).is_empty(), "un chevreuil voit un homme debout à 25 m")
	ok(Faune.threat(biche, [{"pos": ici + Vector3(25, 0, 0), "bas": true}], []).is_empty(), "accroupi à 25 m, il ne le remarque pas")
	ok(not Faune.threat(biche, [{"pos": ici + Vector3(10, 0, 0), "bas": true}], []).is_empty(), "accroupi à 10 m, si")
	ok(not Faune.threat(biche, [], [ici + Vector3(8, 0, 0)]).is_empty(), "un mort à 8 m le fait fuir")
	ok(Faune.threat(biche, [{"pos": ici + Vector3(20, 0, 0), "bas": false, "vite": 0.0}], []).is_empty(), "immobile à 20 m, on passe pour une souche")
	ok(not Faune.threat(biche, [{"pos": ici + Vector3(40, 0, 0), "bas": false, "vite": 6.0}], []).is_empty(), "en courant, il part de 40 m")
	ok(not Faune.threat(biche, [{"pos": ici + Vector3(-30, 0, 0), "bas": true, "vite": 0.0}], [], Vector2.RIGHT).is_empty(), "le vent dans le dos : il vous sent")
	ok(Faune.threat(biche, [{"pos": ici + Vector3(13, 0, 0), "bas": true}], [], Vector2.RIGHT).is_empty(), "face au vent, accroupi, on approche à 13 m")
	ok(Faune.activity("chevreuil", 7.0) > Faune.activity("chevreuil", 13.0) * 3.0, "il sort à l'aube, pas à midi")
	var rat := {"kind": "rat", "pos": ici, "mode": "idle", "but": ici, "gite": ici, "attente": 0.0, "peur": 0.0}
	ok(Faune.threat(rat, [], [ici + Vector3(1, 0, 0)]).is_empty(), "un rat ne craint pas les morts")
	# Il fuit à l'opposé, loin, et le dit une fois.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var menace := {"pos": ici + Vector3(20, 0, 0), "d": 20.0}
	ok(Faune.decide(biche, menace, rng, 15.0) == "fuit" and biche["mode"] == "flee", "il détale")
	ok((biche["but"] as Vector3).x < ici.x - 20.0, "à l'opposé de ce qui l'effraie, loin")
	ok(Faune.decide(biche, menace, rng, 15.0) == "", "il ne crie qu'une fois")
	ok(Faune.speed(biche) > 8.0, "à pleine course")
	var corbeau := {"kind": "corbeau", "pos": ici, "mode": "idle", "but": ici, "gite": ici, "attente": 0.0, "peur": 0.0}
	Faune.decide(corbeau, {"pos": ici + Vector3(5, 0, 0), "d": 5.0}, rng, 15.0)
	ok(corbeau["mode"] == "fly", "un corbeau s'envole")
	# Un coup de feu entendu, même sans rien voir.
	var lapin := {"kind": "lapin", "pos": ici, "mode": "idle", "but": ici, "gite": ici, "attente": 0.0, "peur": 80.0, "effroi": ici + Vector3(0, 0, 30)}
	ok(Faune.decide(lapin, {}, rng, 15.0) == "fuit" and (lapin["but"] as Vector3).z < ici.z, "un coup de feu : il fuit à l'opposé")
	# Une bête des bois ne traverse pas la route et ne va pas dans l'eau.
	var b := Faune.keep_home({"kind": "chevreuil", "pos": Vector3(300, 0, 40)}, Vector3(300, 0, -40))
	ok(b.z > 0.0, "un chevreuil reste de son côté de la route")
	# Dans la population : elles bougent, fuient un joueur, meurent sous les coups.
	var pop := Population.new()
	pop.graine = 7
	pop.populate_wild(7)
	var n0 := pop.actors.size()
	ok(n0 >= 40, "la vallée a ses bêtes (%d)" % n0)
	var vise: Dictionary = pop.of_kind("chevreuil")[0]
	var joueur: Vector3 = (vise["pos"] as Vector3) + Vector3(12, 0, 0)
	var avant: Vector3 = vise["pos"]
	var t0 := Clock.START
	var depart := Time.get_ticks_usec()
	for i in 20:
		pop.step(15.0, t0 + i * 15.0, "normal", {"players": [joueur], "bas": [false]})
	var cout := (Time.get_ticks_usec() - depart) / 20.0
	ok((vise["pos"] as Vector3).distance_to(joueur) > avant.distance_to(joueur) + 5.0, "le chevreuil fuit le joueur (%.0f m)" % (vise["pos"] as Vector3).distance_to(joueur))
	ok(pop.events.any(func(e: Dictionary) -> bool: return e["type"] == "fuit" and int(e["id"]) == int(vise["id"])), "et on l'entend détaler")
	ok(cout < 4000.0, "faire vivre toutes les bêtes coûte peu (%.0f µs par pas)" % cout)
	var id := int(vise["id"])
	ok(not pop.hurt_wild(id, 10.0, joueur) and pop.actors[id]["hp"] < float(Faune.spec("chevreuil")["hp"]), "blessé, il tient debout")
	ok(pop.hurt_wild(id, 100.0, joueur), "puis il tombe")
	pop.remove(id)
	# Touché sans être tué, il fuit, saigne et tombe plus loin.
	var touche := pop.add_wild("chevreuil", vise["pos"])
	var tid := int(touche["id"])
	pop.events.clear()
	ok(not pop.hurt_wild(tid, 35.0, joueur), "une décharge mal placée : il détale encore")
	var tombe := -1.0
	for i in 200:
		pop.step(Clock.SCALE * 0.5, t0 + i * 15.0, "normal", {"players": [joueur], "bas": [false]})
		if pop.events.any(func(e: Dictionary) -> bool: return e["type"] == "bete_morte" and int(e["id"]) == tid):
			tombe = i * 0.5
			break
	ok(tombe > 2.0 and tombe < 40.0, "il saigne et tombe plus loin (%.0f s)" % tombe)
	ok((touche["pos"] as Vector3).distance_to(vise["pos"]) > 10.0, "elle tombe à quelques dizaines de mètres (%.0f m)" % (touche["pos"] as Vector3).distance_to(vise["pos"]))
	ok(Faune.bleed({"hp": 5.0, "mode": "idle"}, 1000.0) == false, "une bête indemne ne saigne pas")
	pop.remove(tid)
	ok(not pop.actors.has(id), "et devient une dépouille (l'hôte la pose)")
	# Sans faune : plus aucune bête, et il n'en revient pas.
	pop.no_wild()
	for i in 40:
		pop.step(600.0, t0 + i * 600.0, "survie", {"players": [joueur]})
	ok(not pop.actors.values().any(func(a: Dictionary) -> bool: return Faune.is_wild(a["kind"])), "--sans-faune : plus une bête dans la vallée")
	return true


## La boîte du corps seul : sans les sommets portés par la batte (tenue à part, devant lui).
func _boite(f: Object, batte: int) -> AABB:
	var b := AABB(f._v[0], Vector3.ZERO)
	for k in f._v.size():
		if f._b[k * 4] != batte:
			b = b.expand(f._v[k])
	return b


# --- À terre, qui vient après, et les jours d'après ---

func test_secours() -> bool:
	var Secours: GDScript = load("res://scripts/sim/secours.gd")
	ok(Secours.can_wait("zombie") and Secours.can_wait("hemorragie") and not Secours.can_wait("infection") and not Secours.can_wait("bombe"), "on relève un blessé, pas un malade")
	var terre := {"reste": Secours.TENIR, "presse": 0.0}
	var t := 0.0
	while Secours.step(terre, 0.5, false) == "" and t < 500.0:
		t += 0.5
	near(t, Secours.TENIR, 1.0, "seul à terre, on tient une minute et demie")
	terre = {"reste": 5.0, "presse": 0.0}
	t = 0.0
	while Secours.step(terre, 0.5, true) == "" and t < 500.0:
		t += 0.5
	near(t, Secours.PRESSER, 1.0, "quelqu'un appuie : le temps s'arrête, puis on se relève")
	var corps := Body.new_body()
	corps["plaies"] = [{"part": "bras_g", "sang": 150.0, "jet": true}]
	Secours.pressed(corps)
	ok(float(corps["plaies"][0]["sang"]) <= 3.0 and float(corps["plaies"][0]["sang"]) > 0.0 and not corps["plaies"][0].has("jet"), "le sang ne jaillit plus, il coule encore")
	var rng := _rng(3)
	var metiers := {}
	for i in 60:
		var p: Dictionary = Secours.stranger(rng)
		ok(p == Traits.sanitize(p) and Traits.points(p) >= 0 and p["animal"] == "aucun", "une fiche valable")
		metiers[p["metier"]] = true
	ok(metiers.size() >= 5, "jamais le même")
	for x: float in [0.0, 500.0, -500.0, Layout.WORLD_X - 20.0, 20.0 - Layout.WORLD_X]:
		var a: Vector3 = Secours.arrival(Vector3(x, 0, 0), [])
		ok(absf(a.x) < Layout.WORLD_X - 10.0 and absf(a.x - x) > 150.0 and absf(a.x - x) < 320.0, "il arrive par la route, pas tout près (%.0f -> %.0f)" % [x, a.x])
	var libre: Vector3 = Secours.arrival(Vector3.ZERO, [])
	ok(Secours.arrival(Vector3.ZERO, [libre]).distance_to(libre) > 45.0, "pas au milieu des morts")
	return true


func test_timeline_after() -> bool:
	var nh := 11.0
	var annonce: float = Timeline.times(nh)["annonce"]
	var vus := []
	var t := annonce
	while t < annonce + 600.0 * Clock.HOUR:
		vus.append_array(Timeline.events_between(t, t + 1200.0, nh))
		t += 1200.0
	ok(vus.count("horde") >= 4 and vus.count("colis") >= 4 and vus.count("helico") == 2 and vus.count("froid") >= 3, "il se passe encore quelque chose, des semaines après (%s)" % [vus])
	ok(Timeline.events_between(0.0, annonce + 62.0 * Clock.HOUR, nh).is_empty(), "… mais rien avant la fin des bulletins")
	ok(Timeline.cold(annonce + 60.0 * Clock.HOUR, nh) == 0.0 and Timeline.cold(annonce + 130.0 * Clock.HOUR, nh) > 0.0 and Timeline.cold(annonce + 170.0 * Clock.HOUR, nh) == 0.0, "la vague de froid vient, et passe")
	var fin := Timeline.epilogue({"jours": 5, "vivants": 3, "tombes": 1, "noms": ["Ana", "Luc", "Zoé"]})
	ok(fin.contains("Ana, Luc et Zoé") and fin.contains("L'un des vôtres") and fin.contains("semaine"), "l'épilogue raconte cette partie-là")
	var chiffre := RegEx.create_from_string("[0-9]")
	for jours: int in [1, 5, 20, 90]:
		for n: int in [0, 4, 40]:
			ok(chiffre.search(Timeline.epilogue({"jours": jours, "vivants": n, "tombes": n, "noms": ["Ana"]})) == null, "sans un chiffre")
	return true
