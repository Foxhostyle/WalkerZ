# Les têtes des personnages et des zombies

## Le problème

Les têtes étaient sculptées à partir d'un œuf (une boule étirée) sur lequel on ajoutait un nez,
des orbites et une bouche. De face ça passait ; de profil et de trois quarts, on voyait l'œuf :
pas de tempes, pas de mâchoire, un crâne trop court, un nez en bec.

## La référence : un modèle public

La forme vient maintenant d'un vrai modèle de corps humain : le **maillage de base de MakeHuman**
(makehumancommunity.org). Ses auteurs (Data Collection AB, Joel Palmius, Jonas Hauquier) l'ont
publié en **CC0** en 2020 : usage libre, y compris dans un dépôt public. Le fichier d'origine n'est
pas copié dans le dépôt ; seule la forme de la tête en a été mesurée.

![La tête du modèle de référence](tetes/reference.jpg)

## Comment c'est fait

- `outils/tete_reference.py` lit le modèle, garde la tête, l'aligne sur l'emplacement des yeux,
  du nez, de la bouche et du menton que le jeu dessine, efface les oreilles (le jeu pose les
  siennes), referme la bouche, et mesure la distance de la peau à l'axe de la tête : 129 hauteurs,
  256 angles. Le résultat est écrit dans `scripts/vitrine/tete_ref.gd` (90 Ko).
- `scripts/vitrine/perso_maillage.gd` part de cette forme au lieu de l'œuf. Par-dessus, il garde
  ce qui distingue les visages (mâchoire, menton, nez, arcades, joues, lèvres, largeur du crâne)
  et ce qui distingue un mort d'un vivant (orbites creusées, joues creuses, bouche entrouverte).
- Rien d'autre ne change : les cheveux, le bonnet, la capuche, le casque, les excroissances du
  claqueur et les plaies du crâne suivent la nouvelle forme. La tête est 2 cm plus haute qu'avant
  (23 cm du menton au sommet, comme une vraie).

## Avant / après

![Avant et après, zombie puis survivant](tetes/avant-apres.jpg)

![Cinq survivants](tetes/survivants.jpg)

![Cinq zombies](tetes/zombies.jpg)

## Comment regarder

Le banc d'essai des personnages a une vue « tête » :

```
godot --path . res://scenes/vitrine_perso.tscn -- --perso=zombie --graine=0 --rang=1 --tour=45 --scenario=repos --vue=tete
```

`--tour` tourne le personnage (0 = de face, 90 = de profil), `--rang=5` en aligne cinq,
`--casque`, `--champignon` et `--crane=1..3` montrent les variantes, `--photo=fichier.png`
enregistre l'image.

## Limites connues

- Le modèle de référence est un visage neutre, plutôt jeune et lisse. Les personnages se
  ressemblent davantage qu'avant de près ; les traits tirés au hasard jouent sur la mâchoire, le
  nez, les joues, mais pas encore sur l'âge ou le sexe.
- Les lèvres dessinées sont un peu plus étroites que la bouche sculptée.
- Les oreilles sont toujours les anciennes (un disque ourlé) : petites et peu détaillées.
- Vérifié à l'image dans le banc d'essai, avec le rendu logiciel de cet environnement ; pas vu en
  jeu sur une vraie carte graphique.
