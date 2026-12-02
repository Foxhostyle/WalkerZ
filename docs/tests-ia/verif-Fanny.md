# Vérification Walker Z — Fanny (≈ 75 ordres, 14 h 00 → 01 h 36, 1 mort)

Échelle mesurée : 1 s d'ordre = 24 s de jeu (`attendre 300` = 2 h de jeu).

| # | Point | Verdict | Ordre → réponse |
|---|---|---|---|
| 1 | Porte verrouillée tient plus longtemps | **Pas pu mesurer** | Maison 19, `verrouiller 190` + `casser 191` : 2 zombies donnent « coups dans une porte » (×1 puis ×2) et repartent en < 1 min de jeu ; porte intacte. Jamais d'assaut soutenu, donc pas de durée. |
| 2 | Barricader une porte | **OK** | Sans marteau : `barricader 11` → « Il te faut un marteau pour la clouer. » Avec : `barricader 150` → « Fait. », regarder : « porte fermée, 1 planche(s) clouée(s) ». `ouvrir 150`, `ouvrir 150 fort`, `forcer 150` → « Elle est barricadée. » `arracher 150` puis `ouvrir 150` → « Fait. » |
| 3 | Fouiller / prendre à travers une cloison | **PAS OK (partiel)** | Refus corrects : mairie `fouiller 322`, maison 15 `fouiller 302` → « Tu n'arrives pas jusque-là. Tu es bloqué par la porte 154, fermée. » ; `prendre 32` → « Tu n'arrives pas jusque-là. » MAIS le buffet des maisons 18 et 19 se fouille depuis la pièce du fond, porte intérieure fermée : `fouiller 381` depuis (76.8,-39.2) → « Tu trouves : cartouches (objet 36) », objet ensuite invisible et imprenable de cette pièce, visible seulement de la pièce de devant. Idem `fouiller 361` (maison 18). Reproduit 2 fois. |
| 4 | Coupure en enjambant | **PAS OK (très probable)** | `enjamber 191` × 11 → toujours « Fait. », « Tu te sens bien. », aucune entaille (chance d'un tel tirage à 1/3 : ~1 %). |
| 5 | `dormir ID` | **OK** (réserve) | `dormir 365` pas fatiguée : marche de (93.3,-25.7) à (88.7,-25.8) puis « Tu n'as pas sommeil. » (aussi `dormir` au jour 1). À 23 h 09 : dort, « Tu te réveilles reposé. » à 23 h 59. Réserve : elle s'arrête à 2 m du lit (87.7,-27.5), pas dessus. |
| 6 | Lampe de jour | **Pas pu tester** | `lampe on` → « Tu n'as pas de lampe qui marche. » (aucune lampe trouvée ; Gael avait la seule). |
| 7 | Zombies non superposés / cri | **OK** pour la superposition ; cri **pas pu tester** | Groupe de 5 en poursuite : (114.0,-3.1) (114.8,-3.1) (115.5,-3.1) (116.8,-1.1) (119.3,-0.2) ; à 3 au contact : (128.7,-17.5) (128.7,-16.5) (128.2,-17.0). Écart mini ≈ 0,7 m. |
| 8 | Mort d'un joueur | **OK**, lenteur **douteuse** | « Gael n'a pas survécu. » vers 15 h 22 ; « Le corps de Gael se relève. » à 16 h 24 (≈ 1 h). Idem pour moi (morte 16 h 36, relevée avant 19 h 10). Le relevé (zombie 19) est arrivé sur moi en même temps que les autres (15.2 m → 4.1 m pendant que le casqué faisait 13.1 → 3.4 m) : pas visiblement lent. |
| 9 | Faim / soif | **OK soif (tardif)**, faim **non vue** | Réapparue 16 h 37, immobile à l'abri : « Tu as la bouche sèche. » vers 01 h (≈ 8 h 20 de jeu). Aucun « petit creux » en 9 h. D'après `corps.gd` (lu, pas observé) : ~8 h pour la soif, ~20 h pour la faim au repos — plus que « quelques heures ». |
| 10 | Interface | **OK** sauf remarques ci-dessous | `accroupir` → « Tu es accroupi : tu le restes jusqu'à "debout" », tenu pendant 3 `prendre` et 4 `attendre`. Refus bien rendus (« Les planches gênent… », « Elle est barricadée. »). `frapper` annonce « Le zombie 10 est mort (4 coup(s) ont porté). » Arrêt de `frapper` quand on encaisse trop : pas observé (jamais touchée en frappant). |
| 11 | Combat | **OK** pour batte/couteau ; casqué et claqueur **pas pu tester** | `frapper jambes 10` → mort en 4 coups ; `frapper jambes 6` → 9 coups ; `equiper couteau` + `frapper tete 11` (de dos) → mort en 2 coups. Casqué 15 vu, mais il m'a tuée avec 2 autres avant tout test. Aucun claqueur croisé. |

## Nouveaux bugs / incohérences

**Jeu**
- Buffet fouillable à travers la cloison (maisons 18 et 19, voir point 3) ; le butin tombe de l'autre côté.
- Coupure à la fenêtre jamais déclenchée en 11 passages (le code serveur `franchir` existe, mais rien en jeu).
- Mort en ~2 min de jeu (≈ 5 s réelles) face à 3 zombies, 5-6 entailles, sans pouvoir bouger : `aller 132.3 -17.5 courir` n'a avancé que de 1,4 m puis je suis restée figée en (129.7,-17.1). Aucun message de saisie.
- Robinet : `robinet 364` → « Le robinet crache un peu d'air. Plus une goutte. » dès le jour 3/4 (voulu ?).
- `revenir` : « Tu reviens, les mains vides » — ni batte ni couteau, contrairement au départ de partie.

**Interface robot**
- La réponse d'un ordre est parfois remplacée par un message d'un autre joueur : `fouiller 362` → « Gael a pris : Désinfectant » ; `fouiller 322` → « Gael a pris : Deux cartouches » ; `fermer 182` → « Gael a pris : … ». On ne sait pas ce que la fouille a donné. Variante : « Elle est barricadée. Gael a tué un zombie. », « Elle est barricadée. Elle est barricadée. »
- « INTERROMPU : le zombie N fonce par ici, à 12 m » alors que je suis enfermée et que `regarder` dit « Aucun zombie en vue » : 5 interruptions de suite d'un `attendre 5`, sans position du zombie. Dehors aussi : zombie annoncé à 12 m, puis 7 m, invisible à `regarder` jusqu'à 0,8 m (il arrivait dans mon dos ?).
- Blessée, chaque ordre est coupé aussitôt (« INTERROMPU : tu viens d'être blessé. » sur `aller courir`, `fermer`, `verrouiller`, `attendre`) : fuir une mêlée devient impossible.
- `fouiller 321` (armoire mairie, côté pièce de devant) → « Tu es bloqué par la porte 164, fermée. » alors que Gael l'a fouillée depuis cette même pièce.
- Le verrou n'est affiché que de près : porte 192 « fermée, verrouillée » à 1,7 m, « fermée » à 4,3 m.
- `frapper jambes` continue aux jambes une fois le zombie au sol (9 coups) : pas de passage à la tête. La mort est annoncée dans ma réponse même quand le message dit « Gael a tué un zombie ».
- `aller 88 -27.5` → « Tu es arrivé. » en (88.5,-26.6), à 1 m du but.
- Le corps d'un joueur mort n'apparaît pas dans `regarder` (seulement ses objets).

## Observé / supposé
Observé : tout ce qui est cité avec ordre et réponse. Supposé : la cloison des maisons 18/19 passe entre le buffet et la pièce du fond (déduit de la visibilité des objets) ; les durées faim/soif viennent de la lecture de `corps.gd` ; la « lenteur » du relevé est jugée sur une seule approche.
