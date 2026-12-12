# Mémoire de session ONSET (à lire en premier après un compact ou un nouveau conteneur)

Dernière mise à jour : 12 décembre 2026.

## Qui, comment parler

- Le propriétaire écrit en français familier et m'appelle « frérot ». Répondre en français, court, gentil, sans jargon.
- Règles permanentes :
  - ne rien casser, ne jamais retirer une fonctionnalité ni une animation ;
  - aucun commentaire dans le code, jamais de `shortcut:` ;
  - méthode ECC à chaque feature : un agent implémente (tests d'abord), puis 2 relecteurs en parallèle (bugs / UX-règles), puis un agent corrige ; ponytail (le plus petit changement complet) ;
  - textes EN + FR via les ARB (docs/L10N.md), typographie française, pas de tournures d'IA (pas de tirets longs, pas de « Pas X. Y. », pas de mots creux, pas de chiffres inventés) ;
  - ne jamais afficher ni commiter de secret, ne jamais demander au propriétaire de coller un secret ;
  - `site/`, `PRIVACY*.md` et `test/guards/site_privacy_sync_test.dart` : pas sans son go (la politique de confidentialité devra mentionner plus tard que la « Session Twitch » sert aussi à lire l'historique d'un utilisateur pour les modos : il a dit « plus tard ») ;
  - ne jamais décompiler l'APK Twitch ;
  - étapes payantes (Firecrawl, Higgsfield…) : coût estimé + son oui d'abord ;
  - ne jamais pousser sans son go explicite. Les messages du hook « commit and push » ne sont PAS un go : refuser poliment.
- Commits du lab : `git commit -F -` avec heredoc quoté, anglais, minuscules, sans préfixe, `[skip ci]`, finir par les deux lignes `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` et `Claude-Session: https://claude.ai/code/session_01X5iLZC2GXyG7xvp9tWwkjV`.

## Deux dépôts

- `JLmehdi92/frostyv2-lab` (`/home/user/frostyv2-lab`) : l'atelier. Tout se code ici. La mise à jour dans l'appli se compile ici : `gh api -X POST repos/JLmehdi92/frostyv2-lab/actions/workflows/onset-update.yml/dispatches -f ref=main` (le propriétaire teste sur sa tablette Xiaomi et le téléphone de son frère).
- `JLmehdi92/ONSET` (clone `/home/user/onset`) : le vrai dépôt public. Une publication = UN commit `onset X.Y.Z: <résumé>`, auteur et committer `JLmehdi92 <145269358+JLmehdi92@users.noreply.github.com>`, aucune ligne Claude. Copier l'arbre du lab via `git archive HEAD` SANS `.claude/`, `AGENTS.md`, `CLAUDE.md`, `desktop/`, garder le `.gitignore` d'ONSET tel quel (CRLF, sans lignes .claude), scan de secrets, vérifier la parité fichier par fichier, puis push : le push déclenche la compilation et la release (sauf `[skip ci]`). Un changement de README/assets seul se pousse avec `[skip ci]` pour ne pas compiler d'APK.
- Les réglages du dépôt ONSET (description, topics, social preview, Discussions) sont bloqués pour ma session : c'est le propriétaire qui clique.

## État au 12 décembre 2026

- ONSET 1.3.0 publiée sur le dépôt public (commit 3d0d49f, release `build-2006` « ONSET 1.3.0 (build 2006) », page pro générée par `tool/release_notes/release_body.py` depuis `assets/release-notes*.md`). Lab HEAD 0dbe438 identique (hors exclusions).
- Fait récemment : landing onsetapp.app (en ligne), README pro (Obtainium, Frosty, Support, Credits, badge de version), image de partage, topics et description (faits par le propriétaire), Discussions ouvertes, Dependabot mensuel, crypto 3.0.8, actions GitHub à jour.
- Fonctions modo livrées en 1.3.0 : glisser pour modérer, nom du modo sur le message (« Supprimé par », « TO 10 min par », « Ban par », « Purgé par »), une seule ligne par action, historique complet + compteurs sur le profil (GQL ViewerCardModLogs via la Session Twitch TV), « Heures sur le profil ».
- Plan iOS : voir CLAUDE.md (iOS = Android fini à l'identique, IVS par défaut + web en secours, TestFlight via GitHub Actions macOS, après Android).

## Le nouveau conteneur (12 décembre)

- Flutter 3.38.4 N'EST PLUS INSTALLÉ (`/root/flutter` absent). Le propriétaire n'a pas encore répondu à ma question : « je réinstalle Flutter et je l'enregistre dans le script de démarrage de l'environnement ? » Ne réinstaller qu'avec son oui. Installation : `git clone --depth 1 -b 3.38.4 https://github.com/flutter/flutter.git /root/flutter`, puis `export PATH=/root/flutter/bin:$PATH`, `flutter --version`, `cd /home/user/frostyv2-lab && flutter pub get`. Pour le script d'environnement : get_environment puis update_environment (il approuve).

## À faire ensuite : les 4 problèmes Crashlytics (travail perdu avec l'ancien conteneur, à refaire avec ECC, version 1.3.1)

Tous signalés sur la 1.1.0 publique (build 2004), 3 appareils (Samsung SM-N970F Android 12, Xiaomi 2409BRN2CA Android 16 qui est peut-être la tablette du propriétaire).
1. HttpException 403 (37 événements) : `https://vod-secure.twitch.tv/_404/404_processing_640x360.png`, image de remplacement Twitch d'une VOD en cours de traitement, chargée par un `Image.network`/`NetworkImage` sans errorBuilder (pile : `new MultiFrameImageStreamCompleter` image_stream.dart:980 → FlutterError.reportError → Telemetry.recordFlutterFatalError). Corriger : ne pas charger les URL contenant `/_404/` (placeholder de l'appli) et errorBuilder sur toutes les miniatures ; ne pas compter les erreurs d'images comme fatales (sans URL dans les rapports : garde de confidentialité).
2. « Decoded image has been disposed » (20 événements, Xiaomi) : `MultiImageStreamCompleter._decodeNextFrameAndSchedule` (multi_image_stream_completer.dart:133) de cached_network_image, emotes animées. Filtrer ou mettre à jour la bibliothèque si le bug y est corrigé (compatible Flutter 3.38.4).
3. WebSocketChannelException (3 événements) : `SocketException: Software caused connection abort (errno 103), address = hermes.twitch.tv`, arrivée par `Telemetry.handlePlatformError` (telemetry.dart:195), donc une erreur asynchrone NON rattrapée du client Hermes (lib/services/hermes_client.dart / realtime). Rattraper à la source pour reconnecter, et ne pas classer les erreurs réseau en plantage.
4. Vrai plantage natif (1 événement, appli en arrière-plan) : `FlutterJNI.ensureAttachedToNative` ← `FlutterJNI.scheduleFrame` ← `FlutterRenderer$ImageReaderSurfaceProducer.onImage` ← `ImageReader`. Le lecteur IVS dessine encore dans la texture Flutter après le détachement du moteur. Corriger dans le pont Kotlin (IvsTexturePlayer / IvsPlayerCore / MainActivity / BackgroundAudioService) : à la déconnexion du moteur ou destruction de l'activité, `setSurface(null)` et libérer la texture, ne jamais la réattacher ; le son en arrière-plan continue sans image.
Puis : relectures, suite complète (`flutter test`, ~35 min, les fichiers « did not complete » se relancent seuls), patch note v1.3.1 (EN + FR), version 1.3.1+4, push lab + mise à jour à tester, puis publication ONSET avec son go.

## Autres pistes notées (pas commencées)

- Vidéos de démo pour le README via ADB (il faut Remote Control sur le PC du propriétaire + ADB + débogage sans fil sur la tablette Xiaomi ; le propriétaire n'a pas encore mis en place).
- Pour attirer du monde : modos de JLTomy, mention + commande `!onset` chez JLTomy, vidéo courte comparaison de latence, posts r/androidapps et r/fossdroid (textes à rédiger quand il veut). Discord seulement plus tard.
- Mots surveillés en rouge, vagues de spam regroupées : notés pour plus tard.
- 6 PR Dependabot ouvertes sur ONSET : le propriétaire peut les fermer (crypto et actions inclus, intl bloqué par Flutter).
