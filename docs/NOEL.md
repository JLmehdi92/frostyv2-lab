# Effets de fêtes (Noël)

Ils ne s'affichent que du 1er décembre au 1er janvier, puis s'éteignent seuls.
Le réglage **Paramètres › Général › Effets de fêtes** les coupe, et rien ne
bouge si le téléphone réduit les animations.

## Ce qu'il y a

- **Lancement** : la boule à neige, un film de 2,5 s calculé en 3D (`assets/festive/globe_phone.mp4` et `globe_tablet.mp4`, choisi selon la forme de l'écran), à chaque démarrage à froid depuis l'icône. Il finit sur le même ciel et le même village que l'accueil, qui prend le relais sans coupure. « Joyeuses fêtes » est écrit par l'app, dans sa langue : le film ne contient aucun texte. Si le film n'est pas prêt en 1,2 s ou ne s'ouvre pas, l'animation habituelle joue. Tant que l'accueil de la première installation n'est pas terminé, l'animation habituelle reste (`lib/widgets/launch/festive_intro.dart`).
- **Décor derrière l'accueil** (`lib/widgets/festive/festive_scene.dart`) : aurore, étoiles, neige, village, passage du traîneau. Il est peint derrière les pages, jamais par-dessus le texte. En thème clair, seules la neige et le traîneau restent.
- **Neige posée sur les vignettes**, à balayer du doigt, et **guirlandes sur les vignettes LIVE** (`festive_thumb.dart`).
- **Tirer pour actualiser** secoue une boule à neige, et **le village s'allume en bas de Suivis** (`festive_list.dart`).

## Ce qui l'arrête

Tout bouge sur une seule horloge à 30 images par seconde
(`festive_world.dart`). Elle s'arrête dès qu'un live, une VOD, un clip, une
autre page, une fenêtre ou le mini-lecteur passe devant, sur les onglets En
direct et Clips, et quand l'app passe en arrière-plan. Sur un appareil trop
lent, le décor reste affiché mais ne bouge plus.

## L'animation d'origine est intacte

Le lancement habituel (`launch_intro.dart`, `_IntroFrame`) n'a pas changé :
`_playFilm` lance le film, `_playBase` lance l'animation habituelle. L'état
d'avant Noël est marqué par le tag git `onset-avant-noel`.

## Revenir à ONSET sans Noël

Rien à faire : hors saison, l'app est exactement l'ONSET habituel. Pour
retirer le code pour de bon : supprimer `lib/widgets/festive/`,
`assets/festive/`, `lib/widgets/launch/festive_intro.dart` et leurs tests,
puis enlever les appels `Festive…`, la ligne de `pubspec.yaml` (un
`git grep -in festive` les liste tous) et `backdrop` dans `onset_shell.dart`.
