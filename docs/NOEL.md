# Effets de fêtes (Noël)

Ils ne s'affichent que du 1er décembre au 1er janvier, puis s'éteignent seuls.
Le réglage **Paramètres › Général › Effets de fêtes** les coupe, et rien ne
bouge si le téléphone réduit les animations.

## Ce qu'il y a

- **Lancement** : le flocon néon bleu devient le logo (`lib/widgets/launch/festive_intro.dart`), à chaque démarrage à froid depuis l'icône. Tant que l'accueil de la première installation n'est pas terminé, l'animation habituelle reste.
- **Neige qui tombe** sur tous les écrans (`lib/widgets/festive/festive_snow.dart`), coupée sur le live, les VOD, les clips, le multi-live, les pages web Twitch, la connexion, et quand une fenêtre, une feuille ou le clavier s'ouvre.
- **Neige posée sur les vignettes**, à balayer du doigt, et **guirlandes sur les vignettes LIVE** (`lib/widgets/festive/festive_thumb.dart`).

## L'animation d'origine est intacte

Le lancement habituel (`launch_intro.dart`, `_IntroFrame`) n'a pas changé :
un aiguillage `_festive` choisit seulement l'une ou l'autre. L'état d'avant
Noël est marqué par le tag git `onset-avant-noel`.

## Revenir à ONSET sans Noël

Rien à faire : hors saison, l'app est exactement l'ONSET habituel. Pour
retirer le code pour de bon : supprimer `lib/widgets/festive/`,
`lib/widgets/launch/festive_intro.dart` et `test/widgets/festive/`, puis
enlever les appels `Festive…`, `FestiveSnow` et `FestiveThumbDecor` (un
`git grep -n Festive` les liste tous).
