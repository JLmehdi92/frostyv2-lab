<!-- Notes de version d’ONSET en français : la traduction de release-notes.md, version pour version (mêmes versions, sections, points et étiquettes [Android]/[iOS]). -->

## v1.3.6

19 décembre 2026

Le chat d’une rediffusion peut se placer à côté de la vidéo en paysage, comme le lecteur en direct.

### Améliorations

- Sur une rediffusion en paysage, touchez deux fois la vidéo pour déplacer le chat entre par-dessus la vidéo, à côté d’elle (la vidéo remplit sa colonne, sans être recouverte), et masqué – le même ordre et la même disposition que le lecteur en direct.

## v1.3.5

19 décembre 2026

Les VOD réservées aux abonnés et le rembobinage du live fonctionnent pour de bon.

### Corrections

- Les VOD réservées aux abonnés qui affichaient encore « vous devez vous abonner » se lisent maintenant, par un lien direct quand Twitch les verrouille.
- Le rembobinage du live est à nouveau disponible sur les chaînes dont les VOD sont réservées aux abonnés. Il ne se désactive plus définitivement après un premier échec.

## v1.3.3

18 décembre 2026

Vous pouvez rembobiner un live, les VOD réservées aux abonnés se lisent pour tout le monde, et les séries de visionnage ne se cassent plus avec le lecteur natif.

### Nouveautés

- **Rembobinage du live** : touchez le bouton rembobiner sur un live pour revenir jusqu’à deux minutes en arrière. La barre de lecture indique le décalage avec le direct, et vous pouvez glisser vers n’importe quel moment de l’enregistrement. Touchez le bouton « direct » pour revenir. Le chat rejoue les messages du moment rembobiné, avec une bannière pour basculer entre la rediffusion et le chat en direct. Le lecteur rembobiné continue hors de l’appli avec sa propre notification, et l’audio en arrière-plan suit le réglage « écouteurs uniquement ».
- **Les VOD réservées aux abonnés s’ouvrent pour tout le monde** : les VOD qui étaient verrouillées derrière un abonnement se lisent maintenant sans.

### Améliorations

- Les séries de visionnage et les points de chaîne comptent quand vous regardez avec le lecteur natif. ONSET envoie le même signal de minute regardée que l’appli officielle, donc vos séries restent actives et les points de chaîne continuent de s’accumuler.
- Les commandes du rembobinage ont leur propre feuille de réglages, des boutons d’avance, un indicateur de chargement pendant que l’enregistrement charge, et une bulle de lecture qui montre le temps derrière le direct.
- La bannière de rembobinage s’adapte à chaque largeur de chat latéral : boutons empilés quand c’est étroit, en ligne sinon.
- Un enregistrement qui échoue disparaît sans bloquer le live.
- Les streams sans faible latence gardent deux segments et arrêtent le drainage après un blocage.

### Corrections

- Un blocage juste après un rechargement ne fait plus tomber le drainage.
- Le live reste silencieux derrière un autre écran pendant le retour d’un rembobinage.
- Un framerate IVS aberrant est traité comme inconnu au lieu de faire planter la superposition de stats.
- La feuille de réglages de l’enregistrement se ferme après le frame qui l’a relâchée.

## v1.3.2

17 décembre 2026

Les récompenses de points de chaîne qui ont une description fonctionnent à nouveau, les objectifs de la chaîne s’affichent dès l’ouverture du live, et vous pouvez partager votre réabonnement directement depuis le chat.

### Nouveautés

- **Partager votre réabonnement depuis le chat** : quand Twitch vous permet de partager votre réabonnement, une carte s’affiche juste au-dessus du champ de message. Touchez « Partager » pour l’envoyer, avec des emotes Twitch dans votre message si vous voulez. Fermez-la avec la croix et elle ne revient plus pour ce réabonnement.

### Améliorations

- Les objectifs de la chaîne s’affichent dès l’ouverture du live, sur une seule ligne compacte au-dessus du chat, avec leur barre de progression.
- Quand un objectif est atteint, une courte notification l’annonce au lieu d’une fenêtre par-dessus le live. Touchez « Détails » dessus, ou touchez l’objectif, pour en savoir plus.
- Les objectifs suivent le réglage des temps forts de la communauté : s’il est désactivé, ils sont masqués aussi.
- Les objectifs de Bits s’appellent maintenant « Objectif de Bits ».
- La liste des points de chaîne indique pourquoi une récompense n’est pas disponible : en pause, pas assez de points (avec le nombre qu’il vous manque), en recharge avec un compte à rebours, ou épuisée pour ce live.
- Après un échange, le résultat s’affiche au-dessus de la liste des points de chaîne et non plus derrière, et la récompense affiche un indicateur de chargement le temps que Twitch réponde.
- Quand Twitch refuse une récompense ou le déblocage d’une emote, ONSET explique pourquoi avec des mots simples au lieu d’afficher le code d’erreur de Twitch. Si le streamer vient de modifier la récompense, la liste se recharge toute seule.
- Quand vous échangez une récompense, les consignes du streamer s’affichent au-dessus du champ de message.
- Quand Twitch refuse une action de points de chaîne malgré votre session Twitch connectée, ONSET le dit et vous propose de réessayer dans quelques minutes, au lieu de vous demander de connecter une session que vous avez déjà. Si votre session a expiré, un bouton permet de la reconnecter, y compris après un pari.
- Si votre compte est connecté mais que votre solde de points ne s’affiche pas, ONSET vous indique de vous déconnecter puis de vous reconnecter, au lieu de vous demander de vous connecter.
- Taper @ dans le chat propose le streamer en premier, même avant qu’il ait écrit quoi que ce soit.
- Dans le thème clair, le texte des boutons et des interrupteurs de la couleur d’accent est maintenant foncé, donc plus lisible.
- La croix des objectifs et de la carte de réabonnement, les suggestions @ et le bouton des points de chaîne sont plus faciles à toucher.

### Corrections

- Les récompenses qui ont une description n’échouent plus avec l’erreur « properties_mismatch », avec ou sans message à saisir.
- La connexion qui apporte les sondages, les prédictions, les objectifs et les points de chaîne n’est plus coupée sans arrêt par Twitch.
- Une récompense en recharge n’est plus affichée comme épuisée.
- La notification « Objectif atteint » ne s’affiche plus pour des objectifs atteints bien avant votre arrivée sur la chaîne.
- Un objectif de la chaîne qui se termine quitte l’écran, même quand Twitch n’envoie pas ses chiffres finaux.
- Un long message de réabonnement avec des emojis n’est plus coupé au milieu d’un emoji.
- Avec un retard du chat déjà activé à l’ouverture d’un live, le chat ne reste plus vide.
- Les couleurs de pseudo, badges et emotes perso 7TV s’affichent à nouveau dans les chats très actifs.
- Quand les badges Twitch de la chaîne ne se chargent pas, le bouton pour recharger les emotes fonctionne et les nouvelles emotes 7TV et BTTV arrivent toujours en direct.
- Les suggestions d’emotes n’ont plus une touche de retard après une mention.
- Un objectif atteint avant votre arrivée ne réapparaît plus à sa mise à jour suivante, et un objectif relevé par le streamer s’affiche à nouveau.
- Une récompense en recharge ne s’affiche plus comme épuisée quand l’horloge du téléphone avance un peu.

## v1.3.1

15 décembre 2026

Le chat peut maintenant masquer ses lignes système, et la couleur d’accent que vous choisissez s’applique dans toute l’application. La vidéo reste aussi fluide sous les boutons du lecteur.

### Nouveautés

- **Masquer les messages système** dans `Paramètres › Chat › Alertes` : masque les lignes de connexion au chat, de reconnexion et de bienvenue, et les annonces de Drops. Les erreurs restent affichées.

### Améliorations

- La vidéo reste fluide quand les boutons du lecteur sont affichés.
- Quand le chat se reconnecte, il ne recharge plus toutes les emotes et tous les badges, donc il revient plus vite et n’affiche pas de deuxième ligne de bienvenue.

### Corrections

- La couleur d’accent que vous choisissez s’applique maintenant à tous les boutons, interrupteurs, indicateurs de chargement et éléments mis en avant, dans les deux thèmes.
- En thème clair, les textes et les badges sur une couleur d’accent personnalisée restent lisibles.
- Le chat ne perd plus un message arrivé au même moment que la vérification de connexion de Twitch.
- Les vidéos que Twitch est encore en train de traiter affichent l’image d’attente d’ONSET au lieu d’une miniature cassée.
- [Android] Quand vous quittez un live ou fermez l’application, le lecteur lâche proprement la vidéo, ce qui évite un plantage rare en arrière-plan.
- Avec les rapports de plantage activés, une coupure de connexion Internet n’est plus envoyée comme un plantage.

## v1.3.0

11 décembre 2026

Modérer depuis le chat va plus vite : glissez un message pour agir, voyez quel modérateur a fait quoi, et parcourez l’historique d’un utilisateur sur la chaîne.

### Nouveautés

- **Glisser pour modérer :** en tant que modérateur, glissez un message vers la gauche pour le supprimer, ou vers la droite pour TO son auteur.
  - Choisissez la durée du TO dans les outils de modération, ou désactivez le glissement au même endroit.
  - Après un TO, appuyez sur « Annuler » pour le lever.
  - Le chat reste immobile pendant que vous glissez, et le message ne bouge pas sous votre doigt.
  - Une astuce dans le menu d’un message (appui long) présente les deux gestes jusqu’à votre premier glissement.
- Le menu d’un message (appui long) permet désormais aux modérateurs de bannir son auteur, avec un motif facultatif, ou de l’exclure temporairement pour la durée de leur choix.
- **Noms des modérateurs :** au-dessus d’un message modéré, les modérateurs voient qui a agi, par exemple « Supprimé par Mira », « TO 10 min par Mira » ou « Ban par Mira », avec le motif quand il y en a un.
- **Historique d’un utilisateur :** sur son profil, les modérateurs peuvent remonter les messages qu’il a envoyés sur cette chaîne, et voir son nombre de messages, de bans et de TO.
  - Il utilise la session Twitch de `Paramètres › Compte`.
- **Heures sur le profil** dans `Paramètres › Chat` : les messages du profil d’un utilisateur indiquent leur heure d’envoi, avec la date entre deux jours.

### Améliorations

- Quand un modérateur exclut temporairement ou bannit quelqu’un dont un message est encore dans le chat, le nom du modérateur, au-dessus de ce message, remplace la ligne à part de Twitch.
- Effacer le chat n’affiche plus qu’une ligne, qui nomme le modérateur.

### Corrections

- Une action de modération que vous faites ne s’affiche plus deux ou trois fois dans le chat.

## v1.2.0

28 novembre 2026

La vidéo reste plus proche du direct, le chat s’aligne plus précisément sur le live, et l’application est plus fluide.

### Nouveautés

- **Marge du chat** dans `Paramètres › Chat` : retenez le chat un peu plus longtemps que le retard de la vidéo, pour que les messages n’arrivent jamais avant le moment qu’ils commentent.
- [Android] Les statistiques vidéo comptent désormais les images lentes.

### Améliorations

- [Android] Après un blocage de la vidéo, le retard revient désormais de lui-même à sa cible.
- [Android] Le son ne se coupe plus pendant que la vidéo rattrape le direct.
- Le chat est désormais synchronisé sur le live au dixième de seconde près.
- Les boutons du lecteur répondent instantanément en mode paysage.
- Le panneau des réglages du lecteur s’ouvre sans à-coups.
- L’effet de verre flouté se met en pause quand un panneau ou une page le recouvre, et l’application travaille moins.
- Les images occupent moins de mémoire et se chargent plus vite, surtout sur les téléphones qui en ont peu.
- Un défilement plus fluide dans le chat, les messages privés et les profils.

### Corrections

- Les listes ne s’arrêtent plus de charger et ne répètent plus de chaînes quand Twitch renvoie des pages en double.
- Un profil reste affiché quand son rechargement échoue.
- Les mises à jour en direct des chaînes continuent de se reconnecter après une longue coupure.
- Les lignes, pastilles et bannières tiennent sur les petits téléphones avec un grand texte.

## v1.1.0

1er novembre 2026

ONSET parle désormais français, et le clavier du chat s’ouvre en douceur.

### Nouveautés

- **Français :** toute l’application est disponible en français. Choisissez l’anglais ou le français au premier lancement, ou à tout moment dans `Paramètres › Général`.

### Améliorations

- Le clavier monte désormais en douceur quand vous appuyez sur le champ du chat, et l’application travaille moins à chaque image.
- Un anglais plus clair et plus homogène dans toute l’application.

### Corrections

- Appuyer sur un pseudo dans certains anciens messages du chat ne ferme plus l’application.

## v1.0.0

29 octobre 2026

Le tout premier ONSET : un nouveau design sur téléphone et tablette, et une vidéo bien plus proche du direct.

### Nouveautés

- [Android] **Lecteur à faible latence :** les lives sont lus avec le lecteur Amazon IVS, qui repose sur la même technologie vidéo que Twitch, et la latence s’affiche dans le lecteur.
  - Désactivez-le dans `Paramètres › Vidéo` pour utiliser le lecteur web de Twitch.
- **Noir & Signal :** chaque écran a été redessiné, avec une disposition dédiée sur tablette.
- Accueil, Parcourir, Activité et Profil réunis dans une seule barre de navigation, avec Suivis, En direct et Clips dans Accueil.
- Une configuration au premier lancement : connectez-vous avec Twitch, puis choisissez un thème et une couleur d’accent.
- Raids : un raid entrant est épinglé au-dessus du chat, et un raid sortant indique vers quelle chaîne il se dirige.

### Améliorations

- **Célébrations sur la vidéo** dans `Paramètres › Chat` : affichez-les par-dessus la vidéo, ou gardez celle-ci dégagée et annoncez-les par une ligne dans le chat.
- Les paramètres ont été réorganisés : les notifications ont leur propre page, et À propos se trouve désormais à la fin de la page Autres.

### Corrections

- Sur tablette, la vidéo occupe de nouveau toute la colonne quand la zone d’informations située dessous n’a pas de place.
