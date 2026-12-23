# Audit de réalisme (décembre 2026)

Six relecteurs simulés par l'IA, chacun avec un métier : concepteur de jeux, survie et médecine, forêt et faune, comportement humain, épidémie et gestion de crise, combat, armes et voitures. Ils ont lu le code ; **personne n'a joué**, et les valeurs « réelles » viennent de leurs connaissances, sans source vérifiée. **Corrigé le 23 décembre 2026**, à la demande de l'utilisateur ; ce qui ne l'est qu'en partie est dit juste après. Les tableaux gardent les constats d'origine : ils décrivent le jeu d'avant.

## État des corrections

Les neuf sections ont été traitées, un envoi par section (voir l'historique). Reste en deçà de ce qui était proposé :

- **Forêt** : le couvert des arbres ne cache pas encore un joueur aux bêtes (l'heure, le vent, l'allure et l'immobilité comptent). On débite toujours des souches, une seule fois chacune, pas des troncs couchés.
- **Bombardement** : la maison de départ est visée comme les autres, ni plus ni moins.
- **Enfants** : seulement évoqués, aucun n'est visible.
- **Dosages** : tous réglés au jugé, aucun n'a été essayé en jouant.

Choix faits à la place de l'utilisateur, sur ma recommandation, faciles à changer : marche à 2,1 m/s avec un trot (`player.gd`), état « à terre » et retour différé avec un autre personnage (`sim/secours.gd`), enfants évoqués seulement.

- **✔** : comportement relu une seconde fois dans le code.
- **○** : constat d'un seul relecteur, à relire avant de corriger.
- Effort : petit, moyen ou gros. Les dosages proposés sont à essayer en jouant.

## 1. Ce qui casse la partie

| | Constat | Correction | Effort |
|---|---|---|---|
| ✔ | **On peut gagner avant l'épidémie.** Les quatre éléments du remède sont là dès 7 h, leurs bâtiments ne sont jamais fermés, et ni la fabrication ni la cuve ne regardent la phase (`layout.gd`, `locks.gd`, `server.gd`, `craft` et `_win`). | Éléments présents seulement après l'annonce, cuve refusée avant la survie | petit à moyen |
| ✔ | **Le remède peut disparaître.** Un pillard efface un objet au hasard, élément du remède compris (`_loot_building`) ; une bombe aussi, si on l'a entreposé dans une maison (`strike`). Il n'y en a qu'un de chaque. | Les exclure ; mieux, le pillard l'emporte et on le retrouve sur lui | petit |
| ✔ | **Mourir soigne.** On revient aussitôt, corps neuf, à 52 m du lotissement, et on reprend son sac sur son ancien corps (`respawn`). | Retour différé, depuis le bout de la vallée | moyen |
| ✔ | **On dort sans être fatigué**, et la sirène de l'annonce ne réveille pas (`sleep`, `_bulletin`). On peut sauter la première journée. | Refuser sans fatigue, réveil une fois reposé, réveil par l'alerte | petit |
| ✔ | **Des morts naissent sur la route à 58-70 m**, sans vérifier qu'on ne les voit pas (`population.gd`, `_arrivals`). | Vérifier la vue de tous les joueurs, ou naître plus loin | petit |

## 2. Combat, morts et armes

| | Constat | Correction | Effort |
|---|---|---|---|
| ✔ | Un coup touche **tous** les morts devant soi, à pleins dégâts, dans un cône de ±60° (`attack`, `_in_reach`). | Une cible ; batte, hache et bêche en effleurent une seconde | petit |
| ✔ | Une porte (60) cède à un mort seul (12 par coup, toutes les 1,3 s) en 5 à 6 s. | Porte environ 180, mort 6, effet de groupe réduit | petit, scénarios à rejouer |
| ✔ | Une balle dans la tête fait 108 à bout portant, pour des morts de 65 à 150 : près d'un sur deux y survit. Le livre dit l'inverse. | Tête plus étroite à viser, mais presque toujours mortelle | petit |
| ✔ | Aucune prise du mort, aucun moyen de le repousser. | Saisie avant morsure ; repousser à deux mains ; un équipier peut dégager | moyen à gros |
| ✔ | Le coup de crosse est prévu dans `items.gd` mais jamais donné : arme vide = « clic ». | Le brancher | petit |
| ✔ | Huit balles garnies en 2,6 s ; plombs trop dispersés (0,045 rad) ; arme neuve qui s'enraye à 1,2 %. | Balle par balle ; gerbe 0,012 ; 0,2 % | petit |

## 3. Bruits et sons

| | Constat | Correction | Effort |
|---|---|---|---|
| ✔ | Les murs n'étouffent rien pour les morts (`noise`). | Portée réduite de moitié depuis un bâtiment fermé | petit à moyen |
| ✔ | Un tir attire à 220-300 m, mais un joueur ne l'entend plus après 70 m (`sounds.gd`). | Distance propre à chaque son | petit |
| ✔ | Des sons sont fabriqués et jamais joués : avion, vent, nuit, battement de cœur. | Les brancher : vent et nuit dehors, avion avant les bombes, cœur quand on est à bout | petit |
| ✔ | Un coup dans le vide s'entend à 10 m, même au couteau. | 3 m dans le vide, puis selon l'arme | petit |
| ○ | Une voiture lancée (98 m) s'entend de plus loin qu'une alarme (70 à 90 m) ; marteau 16 m, hache 24 m. | Remettre dans l'ordre | petit |

## 4. Le corps et la médecine

| | Constat | Correction | Effort |
|---|---|---|---|
| ✔ | **Le froid ne tue presque pas** : nu et sec à 0 °C, le corps se stabilise à 34,8 °C, sans dégât, pour toujours (`body.gd`). Le livre dit que le froid tue plus que la faim. | Pente 0,14 → environ 0,30, paliers revus | petit |
| ✔ | **Un feu de camp dans une maison ne fait ni fumée ni gaz.** Un groupe à l'intérieur met 2 h 30 à tuer ; en vrai, bien moins. | Gaz pour le feu sans poêle ; dose du groupe plus rapide | moyen |
| ✔ | **Amanite phalloïde** : malade aussitôt, 20 h, puis guéri. En vrai : rien pendant 6 à 24 h, malaise, fausse guérison, puis le foie, souvent la mort. | Empoisonnement en quatre temps ; livre à réécrire | moyen |
| ✔ | **Bocaux de légumes** : le livre conseille l'eau bouillante seule. En vrai, risque de botulisme. | Vinaigre obligatoire, sinon pari ; **corriger le livre** | moyen |
| ✔ | Aucune hémorragie rapide : plusieurs heures au pire pour une seule plaie. Ni compression ni garrot. | Hémorragie rare et grave, arrêtée par ces deux gestes | moyen |
| ✔ | Rations trop nourrissantes : une conserve rend 35 points sur les 41 dépensés par jour. | Diviser par deux ou trois, à équilibrer | petit |
| ✔ | Fracture guérie en dix jours (réel : six semaines et plus). | Remarcher en boitant vers dix jours, guérir bien plus tard | petit |
| ✔ | Le filtre de fortune divise le risque de l'eau de rivière par trois. En vrai il éclaircit surtout. | Risque 0,1 → environ 0,22 ; livre à préciser | petit |
| ✔ | On ne dort que dans un lit ; ni le froid ni les habits trempés ne gênent le sommeil. | Canapé, voiture, sol : moins bon ; froid et humidité gênent | petit |
| ○ | Plaie ancienne ou sale recousue sans risque ; alcool présenté comme le meilleur nettoyage. | Risque d'abcès ; rincer à l'eau propre d'abord | petit |

## 5. Les gens

| | Constat | Correction | Effort |
|---|---|---|---|
| ✔ | Avant l'annonce, la réplique ne tient pas compte de ce qu'on a fait : après sa fuite (20 s réelles), un témoin de meurtre peut dire « Belle journée, non ? » (`talk`). | Répliques selon la confiance ; témoins enfermés des heures ; meurtre plus grave qu'un coup | petit |
| ✔ | Entrer et se servir chez quelqu'un avant l'annonce ne provoque rien (`theft_at`). | « Mais… vous êtes chez moi ! », et ils s'en souviennent | petit |
| ✔ | Un meurtre sans témoin est su aussitôt de toute la maisonnée ; à l'inverse un témoin ne raconte rien (`struck`). | La réputation passe par la parole | petit à moyen |
| ✔ | Les tués par une bombe ne laissent aucun deuil (`strike` ne passe pas par `died`). | Deuil et répliques propres aux bombes | petit |
| ✔ | À l'annonce, chacun a son propre caractère : une famille se disperse, un sur cinq pille, n'importe quel bâtiment (`_start_loot`). | Décision par foyer ; peu de pillards au début, sur les commerces | moyen |
| ○ | Personne ne secourt personne ; le serviable ose moins que le méfiant défendre un proche (25 contre 45). | Séparer agressivité et entraide ; état « secourt » | moyen |
| ○ | Aucune sidération devant le premier mort. | Un à quatre secondes d'arrêt, quelques figés, quelques-uns qui s'approchent | petit |
| ○ | Suicide trop fréquent en deuil (17 % par jour pour un désespéré). | Bien plus rare, lié à l'isolement, avec des signes avant | petit à moyen |
| ○ | Ni âge ni lien de famille ; répliques de deuil tirées au hasard. | Âge, genre, lien ; phrases accordées au défunt | moyen |

## 6. L'épidémie et l'État

| | Constat | Correction | Effort |
|---|---|---|---|
| ✔ | L'eau devient cinq fois plus dangereuse à l'instant de l'annonce (4 % puis 20 % par gorgée). | Montée progressive dans la journée | petit à moyen |
| ✔ | Radio : urgences débordées dès 9 h, alors que personne n'est malade avant 10 h. | Quelques malades visibles dès le matin | petit |
| ✔ | Rayons intacts après l'alerte : pas de ruée. | Eau, conserves et piles presque vidées dans les commerces | petit à moyen |
| ✔ | Eau et courant tombent à la seconde où finissent les bombes. | Le robinet crache, la lumière vacille, puis plus rien | petit à moyen |
| ○ | Aucune trace d'autorités : ni barrage, ni tente de tri, ni distribution d'eau. | Décor et butin à l'entrée des villes et devant l'hôpital | moyen |
| ○ | Le téléphone ne sert que de montre. | Alerte officielle, puis « Plus de réseau », puis batterie morte | petit |
| ○ | Bulletins peu administratifs ; « barricadez-vous » puis frappes sur les habitations. | Réécrire ; ordre d'évacuer avant les bombes | petit à moyen |
| ○ | Quelques millilitres de remède pour toute une vallée. | Le carnet parle d'un agent qui se multiplie dans l'eau | petit |

## 7. La forêt et les bêtes

| | Constat | Correction | Effort |
|---|---|---|---|
| ✔ | Les bêtes ignorent l'heure, le vent et l'allure : immobile ou en course, même distance de fuite (`faune.gd`, `threat`). | Aube et crépuscule, vent, immobilité, couvert | moyen |
| ✔ | Une souche donne trois bûches et « repousse » en trois jours. | Débiter les troncs couchés, sans recharge | moyen |
| ✔ | Mûres, noisettes et châtaignes repoussent en 3 ou 4 jours, fin octobre. | Ne pas renouveler les fruits ; cèpes après la pluie | petit à moyen |
| ✔ | Chevreuil dépecé en un appui, alors que le jeu dit « C'est long ». | Une vraie tâche, avec bruit | petit à moyen |
| ✔ | Collet à 65 % par jour ; pêche à 90 % par essai à l'aube. | 10 à 30 % ; pêche divisée par trois | petit |
| ✔ | Une bûche brûle trois heures. | Environ une heure à l'air libre | petit |
| ✔ | Météo tirée au dé toutes les 2 à 5 h. | Enchaînements selon l'heure, brouillard du matin | petit à moyen |
| ○ | Pas de bois humide ; la rivière ne mouille pas ; la lune n'a pas de phase ; une bête blessée ne laisse pas de sang. | À ajouter | petit à moyen chacun |

## 8. Jouer ensemble et rythme

| | Constat | Correction | Effort |
|---|---|---|---|
| ✔ | On ne peut rien faire à un coéquipier en le visant : ni tendre un objet, ni le relever. À zéro, on meurt aussitôt. | État « à terre » où un ami peut agir ; tendre un objet avec F | gros (tendre : petit) |
| ✔ | On marche à 3,5 m/s, l'allure d'un footing ; un traînard fait 1,9. | Marche plus lente et trot, à équilibrer avec les morts | petit à coder, moyen à régler |
| ✔ | Une barre de souffle s'affiche, contre la règle du projet ; « X est mort » s'annonce à tous, où qu'ils soient. | Souffle et cœur audibles ; nouvelles réservées à qui peut savoir | petit à moyen |
| ✔ | Le bombardement ne vise jamais la maison de départ : y rester est un bon choix, contre la consigne. | L'exposer, avec un avion en avertissement | petit à moyen |
| ○ | Après le dernier message (62 h), plus aucun événement daté ; fin en deux lignes. | Quelques événements, un épilogue en mots | moyen |

## 9. Voitures (○, sauf mention)

- ✔ La batterie ne se recharge jamais en roulant. Petit.
- Les fils marchent sur toute voiture, malgré l'antidémarrage. Petit.
- Un mur à 50 km/h laisse une voiture saine repartir ; plus de 70 morts fauchés avant la panne. Petit.

## Écarté ou corrigé à la relecture

- « Une gélule guérit une plaie infectée en 24 h » : faux, une dose agit 12 h, il en faut deux. Cela reste court.
- « Au pire 16 h pour se vider de son sang » : une plaie ouverte grave au cou saigne plus vite, environ 7 h. Le fond du constat tient.
- « L'épicerie ferme à sept heures » contre 19 h 30 : un habitant peut parler à peu près.
- Que l'armée française ne bombarderait pas ses villes : c'est l'histoire du jeu. On garde seulement l'idée d'un ordre d'évacuation.

## À ne pas casser

Le bruit comme règle commune ; le savoir qui vient des livres et des gestes ; la fouille matérielle ; le pansement qui se salit et la plaie qui se rouvre ; la morsure cachée puis avouée ; la confiance lue dans le ton ; les morts qui sont des gens d'ici ; le peuplement de la forêt et le corbeau sentinelle ; la visée qui se dégrade sous la panique.

## Décisions qui étaient à prendre (choix retenus en tête du document)

1. **L'allure de marche** : la ralentir change toute la sensation du jeu et l'équilibre des poursuites.
2. **La mort** : retour différé avec un autre personnage, et état « à terre » avant de mourir.
3. **Des enfants** parmi les habitants : visibles, seulement évoqués, ou pas du tout.
