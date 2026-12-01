# Walker Z — plan de développement

*But final : une simulation de survie zombie aux mécaniques très réalistes, jouable à plusieurs, sur une carte avec quatre grandes villes et des villages de campagne.*

## Le principe du plan

**La profondeur d'abord, la taille ensuite.** On rend la survie complète et juste sur un seul village, puis on construit la technique du grand monde, puis on remplit la carte.

La raison : chaque mécanique ajoutée après coup sur une grande carte coûte beaucoup plus cher à régler, et une grande carte sans mécaniques n'apprend rien sur le jeu. À l'inverse, un village où manger, se soigner, se cacher et mourir fonctionnent vraiment dit tout de suite si le jeu est bon.

Ce plan change un point de l'étude de design : son cinquième pilier, « petit mais vrai », visait un seul quartier. Avec quatre villes, il devient « vrai d'abord, grand ensuite ». Les quatre autres piliers restent (ce qui est pris est perdu, le bruit se paie, l'ordinaire avant l'horreur, les vivants comptent plus que les morts).

## Les étapes, par priorité

Chaque étape se termine par une version jouable entre amis. La taille est relative : petit, moyen, gros, très gros.

### 1. Le corps du survivant — *moyen*

Ce qui fait qu'on joue un être humain et pas une caméra.

- Endurance, souffle, poids porté qui ralentit.
- Marche lente, accroupi, course qui s'épuise ; bruit de chaque allure.
- Faim, soif, fatigue, froid, sans jauges à l'écran : on le ressent par l'image, le son et les gestes.
- Blessures localisées : saignement, fracture, plaie qui s'infecte ; soins par étapes (nettoyer, bander, immobiliser).
- Infection zombie par symptômes, antibiotiques rares.

**Terminé quand** : on peut mourir de cinq façons différentes sans avoir croisé un zombie, et chacune se voit venir.

### 2. Le son — *moyen*

Le jeu n'a toujours aucun son, et le bruit est son système central.

- Pas selon le sol, respiration, coups, portes, vitres.
- Voix et sons des zombies, étouffés par les murs.
- Ambiances : vent, pluie, intérieur, nuit.
- Le bruit réel du joueur est celui que les zombies entendent.

**Terminé quand** : on peut localiser un zombie les yeux fermés, et se faire repérer par un bruit qu'on a soi-même entendu.

### 3. Les lieux qui se fouillent — *gros*

- Maisons à plusieurs pièces, portes qui s'ouvrent, se ferment, se bloquent et se forcent.
- Fenêtres qui se cassent, s'enjambent et se barricadent (elles deviennent de vraies ouvertures, pour le regard des zombies aussi).
- Meubles qui s'ouvrent : tiroirs, placards, frigos. Fouiller prend du temps et fait du bruit.
- Butin cohérent avec le lieu, qui ne revient jamais.
- Catalogue d'objets élargi : nourriture qui périme, eau à faire bouillir, outils, vêtements, médicaments.

**Terminé quand** : deux maisons du même modèle ne se fouillent pas de la même façon, et un village vidé reste vide.

### 4. Les zombies et le combat — *gros*

- Majorité de zombies lents, quelques rapides ; perception par la vue, l'ouïe, puis l'odeur du sang.
- Groupes qui se forment et dérivent vers le bruit.
- Combat qui engage : coup qui ne s'annule pas, coût en endurance, arme qui s'use.
- Zombies qui frappent aux portes, cassent les fenêtres, tombent, rampent.
- La mort qui pèse : le corps reste, se relève en zombie, le joueur revient en nouveau survivant les mains vides.
- Armes à feu : très rares, très bruyantes. À décider avant cette étape.

**Terminé quand** : trois zombies dans une maison sont un vrai problème, et dix dans une rue une raison de faire demi-tour.

### 5. Le temps qui passe — *moyen*

- Cycle jour-nuit, météo, saisons courtes ; froid et pluie qui comptent.
- Lampe et piles qui s'usent, feu, cuisine, eau de pluie.
- Sommeil : nécessaire, dangereux, à organiser à plusieurs (tours de garde).
- Sauvegarde complète du monde et des survivants.

**Terminé quand** : une partie de dix jours se joue d'une traite sur le village, à plusieurs, et se reprend le lendemain.

### 6. La technique du grand monde — *très gros*

C'est l'étape la plus risquée. Elle ne se voit pas à l'écran, mais sans elle il n'y a pas de quatre villes.

- Monde découpé en dalles, chargées et déchargées autour des joueurs.
- Générateur de routes, de parcelles et de bâtiments à partir d'un plan de carte.
- Zombies simulés en gros loin des joueurs (des populations par quartier), en détail seulement de près.
- Réseau qui n'envoie à chaque joueur que ce qui l'entoure.
- Sauvegarde par dalle : seul ce qui a changé est gardé.
- 60 images par seconde tenues en ville, mesurées sur ta machine.

**Terminé quand** : on traverse dix kilomètres à pied sans écran de chargement, à 60 images par seconde, et on retrouve la porte qu'on avait forcée au départ.

### 7. La première ville et sa campagne — *très gros*

- Une ville complète : pavillons, immeubles, commerces, pharmacie, école, hôpital, poste de police.
- Deux ou trois villages et des fermes autour, reliés par des routes.
- Véhicules : rares, bruyants, carburant fini, pannes. À décider avant cette étape.
- Densité de zombies réglée par quartier : le centre-ville est un pari.

**Terminé quand** : aller chercher des antibiotiques à l'hôpital est une expédition qui se prépare.

### 8. Les trois autres villes — *gros*

Avec le générateur de l'étape 6 et les bâtiments de l'étape 7, chaque ville suivante coûte moins. Chacune reçoit un caractère propre (port, ville industrielle, vieille ville, ville neuve) et quelques bâtiments uniques.

### 9. Vivre longtemps — *gros*

- Base : barricades, stockage, récupération d'eau, potager, groupe électrogène.
- Dégradation du monde : l'électricité puis l'eau s'arrêtent, la végétation reprend.
- Autres survivants menés par l'ordinateur, reconnaissables à leur comportement.
- Voix de proximité, qui porte et attire les zombies.

## Ce que je recommande de faire tout de suite

L'étape 1, puis l'étape 2. Elles s'appuient sur ce qui existe, ne demandent aucune ressource extérieure et changent le jeu dès la première partie.

En parallèle de ces deux étapes, un essai technique court pour l'étape 6 : faire tourner une ville factice de plusieurs centaines de bâtiments simples et de quelques centaines de zombies, et mesurer chez toi. Si la machine ou le moteur ne tiennent pas, mieux vaut le savoir avant d'avoir construit les étapes 3 à 5 par-dessus.

## Les risques

- **La taille.** Quatre villes fouillables pièce par pièce, c'est énormément de contenu. Sans générateur solide (étape 6), ce n'est pas faisable.
- **Les 60 images par seconde en ville.** Le rendu actuel est réglé pour six maisons. Une ville demandera des versions simplifiées des bâtiments au loin et moins d'effets.
- **Le réseau.** Aujourd'hui l'hôte envoie tout à tout le monde. Ça ne tiendra pas avec des milliers d'objets et de zombies.
- **Les personnages de près.** Ils restent des mannequins. Le réalisme des mécaniques (blessures visibles, vêtements) rendra ce défaut plus gênant.
- **Je ne vois jamais le jeu tourner en vrai.** Chaque étape a besoin de ton retour sur la fluidité et la sensation de jeu.

## Décisions qui te reviennent

| # | Décision | Ma recommandation |
|---|---|---|
| 1 | Taille de la carte | Environ 8 km de côté : traverser à pied prend une heure et demie, les villes sont à une vraie distance |
| 2 | Nombre de joueurs visé | Six, comme dans l'étude. Au-delà, le réseau devient un chantier à part |
| 3 | Armes à feu | Oui, très rares et très bruyantes, à l'étape 4 |
| 4 | Véhicules | Oui, à l'étape 7 seulement : inutiles sur un village, indispensables sur 8 km |
| 5 | Personnages de près | Comparer avec des modèles importés avant l'étape 4, là où on les verra le plus |
| 6 | Affichage épuré, sans jauges | Oui, avec une option pour réafficher les aides |
| 7 | Se blesser entre joueurs | Non au début, à rouvrir à l'étape 9 |
| 8 | Carte dessinée à la main ou tirée au sort | Une seule carte fixe, dessinée : on apprend à la connaître, et c'est plus simple à tester |
