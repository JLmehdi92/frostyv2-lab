# Mémoire de session ONSET (à lire en premier après un compact ou un nouveau conteneur)

Dernière mise à jour : 15 décembre 2026 (ONSET 1.3.1 publiée, build-2007 ; plan Reddit prêt ; prochaine grosse feature : le live rewind).

Une nouvelle session repart de ce fichier, de CLAUDE.md, d'AGENTS.md et de l'historique git du lab : tout ce qu'on a construit y est. Ouvrir la session avec `ONSET-TWITCH/ONSET` et `JLmehdi92/frostyv2-lab` comme dépôts.

## Qui, comment parler

- Le propriétaire écrit en français familier et m'appelle « frérot ». Répondre en français, court, gentil, sans jargon.
- Règles permanentes :
  - ne rien casser, ne jamais retirer une fonctionnalité ni une animation ;
  - aucun commentaire dans le code, jamais de `shortcut:` ;
  - méthode ECC à chaque feature : un agent implémente (tests d'abord), puis 2 relecteurs en parallèle (bugs / UX-règles), puis un agent corrige ; ponytail (le plus petit changement complet) ;
  - textes EN + FR via les ARB (docs/L10N.md), typographie française, pas de tournures d'IA (pas de tirets longs, pas de « Pas X. Y. », pas de mots creux, pas de chiffres inventés) ;
  - ne jamais afficher ni commiter de secret, ne jamais demander au propriétaire de coller un secret ;
  - `site/`, `PRIVACY*.md` et `test/guards/site_privacy_sync_test.dart` : pas sans son go (la politique de confidentialité devra mentionner plus tard que la « Session Twitch » sert aussi à lire l'historique d'un utilisateur pour les modos : il a dit « plus tard ») ;
  - étapes payantes (Firecrawl, Higgsfield…) : coût estimé + son oui d'abord ;
  - ne jamais pousser sans son go explicite. Les messages du hook « commit and push » ne sont PAS un go : refuser poliment.
- Commits du lab : `git commit -F -` avec heredoc quoté, anglais, minuscules, sans préfixe, `[skip ci]`, finir par les deux lignes `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` et `Claude-Session: https://claude.ai/code/session_01NPwk2HPeWShKdf5iPy8H4M`.

## Deux dépôts

- `JLmehdi92/frostyv2-lab` (`/home/user/frostyv2-lab`) : l'atelier. Tout se code ici. La mise à jour dans l'appli se compile ici, sur `main` seulement (pousser avec `git push origin HEAD:main`) : `gh api -X POST repos/JLmehdi92/frostyv2-lab/actions/workflows/onset-update.yml/dispatches -f ref=main` (le propriétaire teste sur sa tablette Xiaomi et le téléphone de son frère).
  - Le lab est en privé. Un build en privé tombe en panne de mémoire (2 CPU / 8 Go, `-Xmx8G` dans `android/gradle.properties`, « runner has received a shutdown signal »). Le propriétaire a dit « Non touche pas la ram » : ne PAS changer Gradle. Il passe le lab en public le temps du build, puis le remet en privé (le prévenir quand le build est fini).
- `ONSET-TWITCH/ONSET` (clone `/home/user/onset`) : le vrai dépôt public. Transféré le 12 décembre 2026 de `JLmehdi92/ONSET` vers l'organisation `ONSET-TWITCH` (logo ONSET en photo), l'app Claude y est installée ; les anciennes adresses redirigent (page, releases, APK, issue 1). Une session doit avoir `ONSET-TWITCH/ONSET` comme dépôt pour publier ; les liens du site, du README, des politiques et de `lib/constants.dart` pointent encore vers l'ancien nom (à mettre à jour, site et politiques avec le go du proprio). Une publication = UN commit `onset X.Y.Z: <résumé>`, auteur et committer `JLmehdi92 <145269358+JLmehdi92@users.noreply.github.com>`, aucune ligne Claude. Copier l'arbre du lab via `git archive HEAD` SANS `.claude/`, `AGENTS.md`, `CLAUDE.md`, `desktop/`, garder le `.gitignore` d'ONSET tel quel (CRLF, sans lignes .claude), scan de secrets, vérifier la parité fichier par fichier, puis push : le push déclenche la compilation et la release (sauf `[skip ci]`) ET le CI « Check and test » (analyze + tous les tests, environ 45 min). Un changement de README/assets/tests seul se pousse avec `[skip ci]` pour ne pas compiler d'APK (sinon fausse mise à jour proposée à tout le monde). Les tests restent sur ONSET (le propriétaire est d'accord), tout ce qui touche à l'IA en est exclu.
- AVANT de publier : lancer TOUTE la suite de tests du lab, pas seulement les tests des fichiers touchés. Le 15 décembre, le CI de la 1.3.1 a échoué parce que `test/l10n/fr_settings_test.dart` et `test/screens/settings/release_notes_fr_test.dart` attendaient la date et le résumé de la patch note en dur (corrigé, poussé en `[skip ci]`). Quand on change la date ou les sections de la patch note, chercher « décembre 2026 » et les résumés (« 1 nouveauté · … ») dans `test/`.
- Patch notes : écrites à la main dans les fichiers (le propriétaire ne veut pas de script), passées au skill humanizer, puis validées par lui avant « go onset ». La page de release les reprend toute seule.
- Les réglages du dépôt ONSET (description, topics, social preview, Discussions) sont bloqués pour ma session : c'est le propriétaire qui clique.

## État au 12 décembre 2026

- ONSET 1.3.0 publiée sur le dépôt public (commit 3d0d49f, release `build-2006` « ONSET 1.3.0 (build 2006) », page pro générée par `tool/release_notes/release_body.py` depuis `assets/release-notes*.md`). Lab HEAD 0dbe438 identique (hors exclusions).
- Fait récemment : landing onsetapp.app (en ligne), README pro (Obtainium, Frosty, Support, Credits, badge de version), image de partage, topics et description (faits par le propriétaire), Discussions ouvertes, Dependabot mensuel, crypto 3.0.8, actions GitHub à jour.
- Fonctions modo livrées en 1.3.0 : glisser pour modérer, nom du modo sur le message (« Supprimé par », « TO 10 min par », « Ban par », « Purgé par »), une seule ligne par action, historique complet + compteurs sur le profil (GQL ViewerCardModLogs via la Session Twitch TV), « Heures sur le profil ».
- Plan iOS : voir CLAUDE.md (iOS = Android fini à l'identique, IVS par défaut + web en secours, TestFlight via GitHub Actions macOS, après Android).

## 1.3.1 (12 décembre)

- Flutter 3.38.4 réinstallé dans `/root/flutter`, et enregistré dans le script de démarrage de l'environnement « Default » (clone de Flutter si absent + `flutter pub get` du lab).
- Les 4 problèmes Crashlytics venaient tous de la 1.1.0 ; la 1.2.0 avait déjà corrigé l'essentiel. Renforcement 1.3.1 (94fc83a8) :
  - miniatures `/_404/` (VOD en traitement) ignorées via `thumbnailOrNull` (lib/utils/https_url.dart) + errorWidget sur les miniatures ;
  - erreurs réseau non rattrapées (SocketException, HttpException, HandshakeException, WebSocketException, WebSocketChannelException) gérées sans être envoyées à Crashlytics (aucune URL) ;
  - sockets IRC/7TV/BTTV du chat : `ready.ignore()` (vrai trou), Hermes `sink.close().ignore()` ;
  - Kotlin IVS : dispose idempotent, `setSurface(null)` avant libération, listener retiré.
  - Piste non faite : rattacher la surface après `onSurfaceCleanup`/`onSurfaceAvailable` (écran noir au retour, pas un plantage) : à vérifier avec un vrai build.
- FPS du lecteur (3822f054) : afficher les boutons faisait chuter les FPS du live, parce que les ombres floues des icônes (`MaskFilter.blur`) étaient recalculées à chaque image vidéo. Désormais `paintGlyphShadow` (lib/screens/channel/video/overlay_common.dart) dessine chaque ombre une fois en image (`toImageSync`, à la densité de l'écran) et la réutilise ; même rendu (écart max 1/255), 0 flou par image. Utilisé par `player_glyph.dart` et `video_glyph.dart` (VOD). Tests : `player_glyph_test.dart`, `video_glyph_test.dart`, `test/helpers/no_mask_blur.dart`, et `video_overlay_test.dart` couvre tablette plein écran, tablette à côté du chat, téléphone portrait, paysage plein écran et paysage avec chat.
- Patch note v1.3.1 (12 décembre 2026) EN + FR : 1 amélioration (vidéo fluide sous les boutons) + 3 corrections. Version 1.3.1+4. analyze propre, 9 465 tests verts.
- Lab poussé, mise à jour compilée : `build-2047` « ONSET 1.3.1 (build 2047) ». Le propriétaire teste (FPS en tablette et téléphone, miniatures, fermeture de l'app). Puis publication sur ONSET seulement à son « go onset ».

## 15 décembre 2026 : ONSET 1.3.1 publiée

- Release `build-2007` « ONSET 1.3.1 (build 2007) » sur ONSET-TWITCH/ONSET (commit 2b3af23 « onset 1.3.1: hide chat system messages, accent colour everywhere and smoother video », puis 2f0e255 tests en `[skip ci]`). Lab HEAD f9bdaec identique hors exclusions. Lab : build-2052 compilé avant.
- Contenu de la 1.3.1 en plus du 12 décembre :
  - couleur d'accent partout (925f2b2), et lisible en thème clair avec une couleur perso (9bed309 ; avant-plan sur `live` via `SettingsColors.onAccentOf`) ;
  - option « Masquer les messages système » dans Paramètres › Chat › Alertes (`hideChatSystemMessages`, 6b2fe49) : cache Connexion, Bienvenue, reconnexions et annonces de Drops, les erreurs restent ;
  - reconnexion du chat légère : ne recharge plus emotes et badges (`_assetsIncomplete`), pas de 2e ligne de bienvenue ;
  - message perdu quand un PING arrivait dans la même trame (49d02dc, `continue` au lieu de `return`).
- Tests en direct sur Twitch (chat réel) : reconnexion en moins d'une seconde, chien de garde PING 90 s puis fermeture à 100 s, 2 h sur 8 chaînes sans coupure. Les coupures vues venaient du proxy du conteneur, pas d'ONSET.
- GitHub Discussion n° 11 (Solaeyris) : elle a testé la 1.3.1, tout marche ; elle retestera la chaîne de wouksnouks (« Low latency disabled », reconnexions fréquentes, cause pas trouvée). Elle veut le live rewind (15-30 min ou depuis le début du live). VOD réservées aux abonnés SANS abonnement : refusé (peur que Twitch s'en prenne à ONSET), elle a compris. Les Discussions se lisent en REST : `gh api repos/ONSET-TWITCH/ONSET/discussions/11/comments`.
- Je refuse toujours de décompiler l'APK Twitch.

## Reddit (15 décembre)

- Déjà posté par le propriétaire : r/FlutterDev le 13 décembre (« I replaced the Twitch web player with Amazon's IVS player… », environ 800 vues, 0 commentaire au début), republié sur r/sideprojects, r/mobiledev, r/FlutterBeginner, r/flutterhelp ; r/droidappshowcase début novembre.
- Reddit est bloqué depuis le conteneur (WebSearch et curl refusés). Passer par Firecrawl : le fournisseur Alexandria `scrapecreators` (`reddit/search-posts`, `reddit/post-comments`, 1 crédit par appel). `firecrawl_scrape` ne lit pas reddit.com. Environ 45 crédits dépensés le 15.
- Trouvé : r/Twitch (2,9 M) accepte une app seulement en « moderator permitted ad » (demander aux modos d'abord, posts texte seulement, flair obligatoire) ; le post de Twick y a fini à 0 point (texte qui sentait l'IA, copié de Frosty). r/fossdroid (111 k) : apps libres seulement, dire franchement que le lecteur IVS et Firebase sont fermés. r/coolgithubprojects (147 k), r/BestGitHubRepos (172 k) : OK. À éviter : r/androidapps (interdit l'autopromo), r/Adblock, r/Piracy. ONSET ne bloque PAS les pubs : ne jamais le dire.
- Plan et textes dans le scratchpad (`reddit-onset-plan.txt`, `reddit-messages.txt`) : modmail r/Twitch, post r/Twitch, réponse au fil r/fossdroid « App for Twitch better than Xtra? » (1w4ayq7), 7 réponses, planning sur 5 jours, 2 ou 3 messages par jour maximum.

## Autres pistes notées (pas commencées)

- 1.3.2 en cours (15 décembre, ECC, 3 agents en worktree) d'après le 2e message de Solaeyris : récompense refusée « properties_mismatch » (ONSET envoyait le texte du viewer comme `prompt` au lieu de la description de la récompense, et pas de `textInput`), décompte des récompenses en attente/en pause/épuisées, @ du streamer absent des suggestions, bandeau d'objectif atteint qui ne part jamais (+ bouton fermer), partage du réabonnement en bandeau au-dessus du chat (il n'était que dans le panneau des points, le propriétaire ne l'avait jamais vu) avec les emotes. Pas fait : boutons pour participer au Hype Train.
- Pubs : ONSET demande le jeton en `playerType: embed`. Test du 15 décembre, anonyme, 24 lives : 0 pub à l'arrivée avec embed, 12 sur 24 avec `site` (le site twitch.tv). ONSET ne bloque rien, Twitch peut changer ça.
- Drops : Twitch compte la progression depuis son propre lecteur, regarder dans ONSET peut ne rien ajouter (la carte des Drops le dit). Idée pour plus tard.
- Idées des viewers Reddit : masquer des sections de l'accueil, couleur de fond (noir pur OLED).
- VISION du propriétaire (15 décembre, ne rien coder sans son go) : laisser une liberté totale aux utilisateurs sur le design. Par étapes : couleur de fond, image de fond, éditeur de thèmes partageables (fichier à importer/exporter, création possible hors de l'app), puis designs complètement custom (formes, polices, cartes, bulles, icônes, fonds animés, voire écrans décrits en fichier texte avec le paquet officiel Flutter `rfw`). Garde-fous : lecteur et chat toujours fonctionnels, bouton « revenir au design d'origine », versions des designs, vérifier les règles Apple avant iOS.
- Live rewind (demandé par Solaeyris), DÉCISION DU PROPRIÉTAIRE (17 décembre) : on l'implémente si c'est faisable, et on travaille surtout à l'optimiser au maximum, avec les meilleures performances pour tout le monde. Règles :
  - IVS reste le lecteur du direct, on n'y touche pas : c'est ce qui fait la différence avec les concurrents. Pas de Media3 ni de lecteur maison pour ça. Si aucune solution ne garde IVS intact, on ne met pas la feature.
  - Solution retenue : basée sur la VOD du live en cours, comme le Stream Rewind de Twitch (sorti en septembre 2025 sur le web, réservé aux abonnés et aux membres Turbo au départ). Au direct : IVS comme aujourd'hui, coût zéro. Quand on recule : on met le live en pause et on ouvre la VOD en cours avec IVS en mode VOD (déjà dans ONSET), une seule vidéo à la fois, rien n'est stocké (streaming en RAM). « Revenir au direct » relance IVS live (petit chargement). On peut revenir jusqu'au début du stream, même en arrivant 2 h après.
  - Limites : seulement si la VOD est publique (VOD désactivée ou réservée aux abonnés : pas de bouton, jamais de contournement). Retard de la fin de la VOD sur le direct À MESURER sur de vrais lives avant de promettre un chiffre. Une relance du stream crée une nouvelle VOD. Le chat doit suivre le moment regardé (replay de chat VOD déjà dans ONSET).
  - Pistes écartées : enregistrer le live sur le téléphone (relais ou double téléchargement : stockage, données, risque de latence), remplacer IVS par Media3/lecteur maison (perte de latence possible, double travail pour iOS).
  - EXIGENCE DU PROPRIÉTAIRE : tout se passe dans le même écran et le même lecteur que le direct, jamais une ouverture ou une redirection vers l'écran VOD. Le lecteur charge la VOD à la place du live sur place, la barre de recul et le bouton « Direct » s'affichent sur la vidéo, le chat reste au même endroit. Bascule la plus fluide possible : garder la dernière image affichée pendant le chargement, préparer la VOD à l'avance.
  - Quand : après iOS, sauf si le propriétaire décide avant. Prévenir Solaeyris le moment venu.
- Liens vers l'ancien nom `JLmehdi92/ONSET` dans le README (dont Obtainium), le site, les politiques et `lib/constants.dart` : à corriger (site et politiques avec son go).

- Vidéos de démo pour le README via ADB (il faut Remote Control sur le PC du propriétaire + ADB + débogage sans fil sur la tablette Xiaomi ; le propriétaire n'a pas encore mis en place).
- Pour attirer du monde : PAS de pub chez JLTomy (interdit). Seul un pote du propriétaire, modo chez JLTomy, a vu ONSET (le glisser pour modérer) ; les autres modos ne connaissent pas l’appli. Pistes : post Reddit façon Frosty (r/FlutterDev etc.), vidéo courte comparaison de latence, r/androidapps et r/fossdroid. Pas de pub payante pour l’instant. Discord seulement plus tard.
- Mots surveillés en rouge, vagues de spam regroupées : notés pour plus tard.
- ONSET PC (idée) : Flutter Desktop, environ 250 à 500 Mo de RAM sur un live avec chat. Le lecteur IVS n'existe que pour le Web, iOS et Android ; sur PC il marche seulement dans un navigateur (non pris en charge dans une WebView) : tester IVS Web dans WebView2 ou un lecteur HLS natif (media_kit).
- 6 PR Dependabot ouvertes sur ONSET : le propriétaire peut les fermer (crypto et actions inclus, intl bloqué par Flutter).

## Maquettes du site (12 décembre 2026, soir)

- Pages privées (artifacts claude.ai), rien dans `site/`, rien poussé :
  - championne v2, LA PRÉFÉRÉE du propriétaire (mur 3D, match 3D, planète d’emotes ; le 13 décembre : barre flottante façon twickapp.com avec GitHub, carrousel sans retour en arrière, animation du logo de onsetapp.app en bas, textes relus) : https://claude.ai/artifact/6q6NhF6PwMix8ePfamP6TD ; puis expérience mobile : boutons selon l’appareil (APK sur Android, liste d’attente sur iPhone), guide d’installation en 3 étapes après le clic sur Android, fonctions en accordéon sur téléphone, plus de débordement à 360 px, paysage compacté, 3D allégée) (sources dans le scratchpad, onset-v2c/)
  - « Le film du direct » (téléphone 3D qui raconte l’histoire, le préféré du propriétaire ; textes réécrits à la main, glisser corrigé) : https://claude.ai/artifact/FP8sbsbDf8PR9jVtEXYH1b
  - « Signal » (écran LED en points, course au direct) : https://claude.ai/artifact/CBAZ3xsDvB3ySVadf5F26X
  - « Le chat vivant » (chat jouable, autocomplétion, mode modo ; glisser corrigé, textes humains) : https://claude.ai/artifact/Gy115PAsu3UgC7NUzRXoaD
  - version finale (meilleur des trois sur la base du Film : téléphone 3D + mur LED de Signal + course au direct + chat avec autocomplétion et emotes qui tombent + glisser juste) : https://claude.ai/artifact/8JCSkjNDmZCFsx6MzRiA7m
- Glisser pour modérer dans l’appli : gauche = Supprimer (poubelle), droite = TO 10 min (chronomètre), les deux en rouge pour le propriétaire (le code a #B45309 ambre pour le TO), libellé « Supprimé par … » / « TO 10 min par … » au-dessus du message. Rien d’autre (pas de ban au glisser).
- Le propriétaire déteste les textes qui sonnent IA (« En direct. Vraiment. ») : voix du créateur, simple et concrète, règles dans `.claude/skills/site-award-studio/references/writing.md`.
- Nouveau skill `.claude/skills/site-award-studio/` (méthode complète : étudier les lauréats Awwwards en les filmant, compétition de versions, textes humains, vérification Playwright, publication). Pas encore commité ni poussé : attendre le go.
- Firecrawl : environ 11 crédits dépensés le 12 au soir.
