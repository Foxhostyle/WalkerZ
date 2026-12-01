# Walker Z — l'essai de ville

*Une mesure de vitesse, pas une partie du jeu. Elle répond à une seule question : ta machine et le moteur tiennent-ils une ville à 60 images par seconde ?*

![La ville factice de l'essai](essai/ville.jpg)

## À quoi ça sert

Le plan prévoit quatre grandes villes. Avant de construire quoi que ce soit par-dessus, il faut savoir si une ville tourne assez vite chez toi. Je ne peux pas le mesurer ici : je n'ai pas de carte graphique.

L'essai fabrique une ville factice de 640 m de côté, avec environ 900 bâtiments (800 pavillons du jeu, une centaine d'immeubles) et jusqu'à 600 zombies. Une caméra y marche toute seule et le programme chronomètre chaque image.

## Comment le lancer

1. Double-clique sur **`EssaiVille.bat`**, à côté de `Jouer.bat`.
2. Ne touche à rien pendant environ **3 minutes et demie** : douze passages de 15 secondes s'enchaînent (50, 150, 300 puis 600 zombies, en qualité basse, moyenne puis haute).
3. À la fin, un tableau s'affiche. Appuie sur **Échap** pour quitter.

Ferme les autres programmes gourmands avant de lancer, sinon les chiffres seront faussés.

## Ce que je te demande de me renvoyer

Le fichier **`essai-ville-resultat.txt`**, créé dans le dossier du jeu, à côté de `EssaiVille.bat`. Copie-colle son contenu dans la conversation.

Il contient le tableau, le nom de ta carte graphique et de ton processeur, et la taille de l'image.

## Ce que les résultats décideront

| Résultat | Conséquence |
|---|---|
| 60 tenu en qualité moyenne avec 300 zombies ou plus | L'approche est bonne : on peut viser des villes de cette densité |
| 60 tenu seulement en qualité basse | Les villes devront être moins denses, ou les effets de lumière réduits en ville |
| 60 jamais tenu, même à 50 zombies | Il faut revoir la technique d'affichage avant d'aller plus loin |
| La vitesse chute surtout quand les zombies augmentent | Le problème vient des zombies : moins de corps animés à la fois |

## Ce que l'essai ne mesure pas

- **Le réseau.** Tout tourne sur une seule machine, sans autres joueurs.
- **L'intelligence des zombies.** Ils se contentent de marcher le long des rues ; ils ne cherchent pas leur chemin et ne perçoivent rien.
- **Les intérieurs en ville.** Les immeubles sont des façades, on n'y entre pas.
- **Les collisions.** Il n'y en a aucune.

C'est donc une mesure plutôt optimiste pour le processeur, et réaliste pour l'affichage.

## Premier résultat (1er décembre 2026)

Machine : portable, carte RTX 4090, processeur i7-13700HX.

| Zombies | Basse | Moyenne | Haute |
|---|---|---|---|
| 50 | 416 images/s | 202 | 124 |
| 150 | 351 | 200 | 123 |
| 300 | 244 | 197 | 122 |
| 600 | 209 | 192 | 120 |

Pendant les pires images, la vitesse ne descend jamais sous 99 images par seconde.

**Ce que ça dit**

- L'approche tient : une ville de 900 bâtiments et 600 zombies tourne à deux fois la cadence visée, même en qualité haute.
- La qualité coûte bien plus que les zombies : le temps de carte graphique passe de 1,8 à 4,5 puis 7,8 ms, presque sans dépendre du nombre de zombies.
- En qualité basse, 600 zombies ajoutent environ 2,4 ms par image, côté programme. À ce rythme, quelques milliers de zombies simulés un par un ne tiendraient pas : il faudra bien les simuler en gros au loin.

**Ce que ça ne dit pas**

- La taille d'image notée (1280 x 720) était la taille logique, pas forcément celle de l'écran : l'essai tournait en plein écran. La mesure note maintenant la vraie taille de la fenêtre.
- C'est une machine très haut de gamme. Rien ne dit que les machines des autres joueurs tiennent la même chose.
- Pas de réseau, pas de collisions, pas d'intérieurs, pas d'intelligence des zombies : le vrai jeu coûtera plus cher.
