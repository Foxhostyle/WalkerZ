extends RefCounted
## Le temps qu'il fait : ce qui suit quoi, à quelle heure ; d'où vient le vent ; où en est la
## lune ; si le bois est sec. Règles pures : l'hôte tire, les autres reçoivent.

const Clock := preload("res://scripts/sim/clock.gd")

## Ce qui peut suivre chaque temps, et combien de fois sur cent. Il ne pleut pas d'un ciel clair.
const SUITES := {
	"clair": {"clair": 35, "couvert": 65},
	"couvert": {"clair": 35, "couvert": 25, "pluie": 40},
	"pluie": {"couvert": 75, "pluie": 25},
	"brouillard": {"clair": 45, "couvert": 55},
}
const DUREES := {"clair": [5.0, 12.0], "couvert": [3.0, 9.0], "pluie": [2.0, 7.0]}
const BROUILLARD_DE := 3.0     # le brouillard se lève avant l'aube…
const BROUILLARD_A := 7.5
const BROUILLARD_FIN := 10.5   # … et se dissipe en fin de matinée
const BROUILLARD_CHANCE := 0.45
const BOIS_SECHE := 6.0        # heures qu'il faut au bois tombé pour sécher après la pluie
const LUNE_JOURS := 29.5
const LUNE_DEPART := 0.36      # où en est la lune le premier jour (0 : nouvelle, 0.5 : pleine)


## Le temps suivant : {meteo, heures}.
static func following(meteo: String, heure: float, rng: RandomNumberGenerator) -> Dictionary:
	if meteo != "brouillard" and meteo != "pluie" and heure >= BROUILLARD_DE and heure < BROUILLARD_A and rng.randf() < BROUILLARD_CHANCE:
		return {"meteo": "brouillard", "heures": BROUILLARD_FIN - heure + rng.randf_range(-1.0, 1.0)}
	var suites: Dictionary = SUITES.get(meteo, SUITES["couvert"])
	var tire := rng.randi() % 100
	for m: String in suites:
		tire -= int(suites[m])
		if tire < 0:
			var h := rng.randf_range(DUREES[m][0], DUREES[m][1])
			# La nuit, on s'arrête avant l'aube : c'est l'heure du brouillard.
			var avant_aube := fposmod(BROUILLARD_DE + 1.0 - heure, 24.0)
			if m != "pluie" and avant_aube > 1.5 and avant_aube < h:
				h = avant_aube
			return {"meteo": m, "heures": h}
	return {"meteo": "couvert", "heures": 4.0}


## Vers où souffle le vent. Il vient presque toujours de l'ouest, le long de la vallée, et tourne un peu.
static func wind(t: float) -> Vector2:
	var h := t / Clock.HOUR
	return Vector2.RIGHT.rotated(0.7 * sin(h * 0.31) + 0.35 * sin(h * 0.83 + 1.7))


## Part éclairée de la lune, de 0 (nouvelle) à 1 (pleine).
static func moon(t: float) -> float:
	var p := fposmod(LUNE_DEPART + t / Clock.DAY / LUNE_JOURS, 1.0)
	return (1.0 - cos(p * TAU)) / 2.0


## Vrai si le bois ramassé dehors est encore mouillé. "pluie_t" : la dernière fois qu'il a plu.
static func wood_wet(t: float, pluie_t: float) -> bool:
	return t - pluie_t < BOIS_SECHE * Clock.HOUR
