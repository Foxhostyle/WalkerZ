# Vérification en jeu — Gael (jour 3, ~80 ordres, 2 morts, 12 zombies tués)

## Les 9 points

| # | Point | Verdict | Observé (ordre → réponse) |
|---|---|---|---|
| 1 | Règle du cerveau | OK (comptage flou) | Couteau tête, debout : `frapper tete 18` → mort en 1 coup ; idem zombie 8 (alors qu'il était « FRAPPE » juste avant). Couteau tête, à terre : zombie 5 mort en 1 coup. Batte tête debout : ≈3-4 coups (zombies 12 et 0 tués à deux en 7 coups au total ; casqué décoiffé : 3 coups). `frapper jambes` (zombie 9, 4 coups) et `frapper corps 7` (4 coups) finissent par « est mort » : le code confirme que ce n'est pas le corps qui tue (une fois à terre, tout coup compte « tête », server.gd:1015). Je n'ai pas pu isoler « N coups aux jambes avant chute » : l'ordre enchaîne tout seul chute + achèvement. |
| 2 | Casqué | OK | Batte : `frapper tete 17` → 3 bruits « casque » (le casque saute au 3e, batte usée) puis 3 coups portés → mort. Couteau de face : `frapper tete 15` → 3 bruits « casque », 0 coup porté, zombie intact. Couteau à terre sur casqué : pas pu tester (mort avant). |
| 3 | Claqueur | Pas pu tester | Aucun claqueur vu sur les 20 zombies croisés (ID 0 à 19, 2 casqués : 15 et 17). |
| 4 | Fusil | OK (recharge) / partiel (bruit) | Fusil à 1 coup + `utiliser cartouches` → « fusil (2 coup(s)) », sac : « cartouches (il n'en reste qu'une) ». Tir tête à 11,8 m et à 5,7 m : mort en 1 coup. Deux tirs sur le zombie 8 à 12-13 m : aucun effet. Ameutement de loin : non vérifiable (tout le groupe me poursuivait déjà) ; le bruit « tir » est bien émis. |
| 5 | Groupe | OK superposition / porte pas testée | Écarts mesurés entre zombies d'un même groupe : 0,6 à 1,0 m (ex. 4/18/8 en file à x=136,8 / 137,8 / 138,4 ; 1 et 6 à 0,64 m). Jamais deux au même point. Embrasure : j'ai attendu dans la mairie mais le groupe est reparti sur Fanny. |
| 6 | Dégâts reçus | OK | 1re vie : mort au 7e coup (5 entailles + 1 morsure, puis 1 entaille), sur 1 h 07 de jeu, avec 3 plaies qui saignaient non bandées. 2e vie : mort au 6e ou 7e coup. Rompre et se soigner : possible face à 2 zombies (j'ai fui, pris désinfectant/antibiotiques, bandage donné par Fanny) ; impossible face à 3+ (2 coups pris par ordre de 12 s). Aucun bandage dans les pavillons 4 et 5 ; un désinfectant = une seule plaie. |
| 7 | Mort | OK sauf 2 détails | « Tu es mort. Ordre possible : revenir… », « Gael n'a pas survécu. ». `revenir` → (-52, 0), « Tu te sens bien », sac vide. Affaires au sol au point de mort (batte, couteau, fusil, attelle, conserve) — mais eau et antibiotiques absents 30 min après (pris par Fanny ? non vérifié). Un zombie 19 est apparu à ~3 m du lieu de ma mort ≈1 h de jeu après : je suppose que c'est mon corps (code : rise_delay 150 s, « rodeur »). Je n'ai PAS vu le message « Le corps de Gael se relève ». |
| 8 | Interface | Mitigé | Recul quand il arme : efficace en 1 contre 1 (zombies 1, 6, 17 tués sans prendre un coup). « Tu encaisses trop » se déclenche après 2 coups : bien. `accroupir` tient pendant `aller`, mais `frapper` relève. Interruptions : trop fréquentes, voir bugs. |
| 9 | Perception | OK, ralliement brutal | Accroupi en mouvement : repéré de face à ≈10 m (mairie), et à ≈6 m par un zombie errant qui me tournait le dos à la lecture précédente (il a dû se retourner — supposé). Debout : repéré à ≈12-20 m. Code : 20 m debout, 12 m accroupi, 2,5 m de dos. Ralliement : dans le même ordre, tout le groupe passe en poursuite (3 zombies à 26 m ; 7 zombies à la pharmacie) — instantané, pas de délai perceptible. |

## Bugs / incohérences — JEU
- **Tir à 12-13 m sans effet** : `frapper tete 8` avec 2 coups → « Ton arme est vide (0 coup(s) ont porté) », zombie 8 intact, alors qu'un tir à 11,8 m tue. Attendu : touche, ou portée annoncée. (Le robot tire dès 12 m : robot.gd `portee = 12.0`.)
- **Morsures répétées fusionnées** : « Il t'a mordu : torse » reçu 4 fois dans la 2e vie, l'état n'affiche qu'une « Morsure, torse ». La santé baisse bien, mais on ne peut pas compter ses blessures.
- **Réapparition les mains vides** (`revenir` → « Tu reviens, les mains vides »), alors que la partie donne batte + couteau au départ. À confirmer si voulu.
- **Message de relève du corps** non reçu (ou non affiché par `regarder`).

## Bugs / incohérences — INTERFACE ROBOT
- **Compteur de coups faux** : il compte tout « coup_porte » entendu à < 3,5 m (robot.gd:688), donc aussi les coups de Fanny et ceux sur un autre zombie ; il ignore les tirs (> 3,5 m : « est mort (0 coup(s) ont porté) ») et les coups sur casque. Ex. « Le zombie 11 est mort (5 coups) » alors que c'est Fanny qui l'a tué.
- **`frapper tete ID` frappe un autre zombie** s'il est plus près (voulu dans le code, mais non annoncé) : `frapper tete 1` au fusil a jeté à terre le zombie 5 ; `frapper tete 12` a entamé le crâne du 0.
- **Interruptions en rafale** : une par zombie du groupe (« le zombie 5 / 6 / 7 fonce par ici, à 12 m » sur 3 ordres consécutifs `ouvrir`, `aller`, `fermer`, aucun n'aboutit) ; répétée alors que je fuis déjà ; et fausses alertes : « le zombie 4 fonce par ici, à 12 m » alors qu'il me tourne le dos et poursuit Fanny, pendant que le casqué 17 arrivait à 1,7 m sans être cité.
- **« TE POURSUIT ou poursuit quelqu'un … te tourne le dos »** : ambigu, impossible de savoir si c'est moi la cible.
- **`aller` vers un point derrière un bâtiment verrouillé** : `aller 141 1.5` (dehors, derrière la pharmacie) → « Tu es bloqué par la porte 131, fermée » au lieu de contourner. Contournable par étapes.
- **`frapper` sans ID fait quitter sa position** (je suis sorti de l'embrasure pour aller au zombie à 10 m) : impossible de tenir une porte.
- **`prendre 25`** depuis l'extérieur → « Tu n'arrives pas jusque-là » (objet derrière le mur, 2 m) : le message n'indique pas qu'il faut entrer.
- `dire` : mon propre message me revient comme « message » au `regarder` suivant (bruit inutile).

## Non testé
Claqueur (point 3), couteau sur casqué à terre, embrasure de porte, ameutement par le tir, corps relevé « lent » (zombie 19 vu en poursuite, vitesse non mesurée).

État laissé : Gael réapparu en (-52, 0), sans ordre en cours (le monde est figé pour Fanny tant qu'il n'en reçoit pas). Fusil vide, couteau et batte au sol vers (112, -7).
