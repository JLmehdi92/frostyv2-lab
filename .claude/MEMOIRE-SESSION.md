# Mémoire de session ONSET (à lire en premier après un compact ou un nouveau conteneur)

Dernière mise à jour : 12 décembre 2026 (1.3.1 prête sur le lab).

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

## 1.3.1 (12 décembre)

- Flutter 3.38.4 réinstallé dans `/root/flutter`, et enregistré dans le script de démarrage de l'environnement « Default » (clone de Flutter si absent + `flutter pub get` du lab).
- Les 4 problèmes Crashlytics venaient tous de la 1.1.0 ; la 1.2.0 avait déjà corrigé l'essentiel. Renforcement 1.3.1 commité sur le lab (94fc83a8, non poussé) :
  - miniatures `/_404/` (VOD en traitement) ignorées via `thumbnailOrNull` (lib/utils/https_url.dart) + errorWidget sur les miniatures ;
  - erreurs réseau non rattrapées (SocketException, HttpException, HandshakeException, WebSocketException, WebSocketChannelException) gérées sans être envoyées à Crashlytics (aucune URL) ;
  - sockets IRC/7TV/BTTV du chat : `ready.ignore()` (vrai trou), Hermes `sink.close().ignore()` ;
  - Kotlin IVS : dispose idempotent, `setSurface(null)` avant libération, listener retiré.
  - Piste non faite : rattacher la surface après `onSurfaceCleanup`/`onSurfaceAvailable` (écran noir au retour, pas un plantage) : à vérifier avec un vrai build.
- Patch note v1.3.1 (12 décembre 2026) EN + FR, version 1.3.1+4. analyze propre, suite complète verte.
- Suite : go du propriétaire pour pousser le lab + lancer la mise à jour, il teste, puis publication ONSET avec son go.

## Autres pistes notées (pas commencées)

- Vidéos de démo pour le README via ADB (il faut Remote Control sur le PC du propriétaire + ADB + débogage sans fil sur la tablette Xiaomi ; le propriétaire n'a pas encore mis en place).
- Pour attirer du monde : modos de JLTomy, mention + commande `!onset` chez JLTomy, vidéo courte comparaison de latence, posts r/androidapps et r/fossdroid (textes à rédiger quand il veut). Discord seulement plus tard.
- Mots surveillés en rouge, vagues de spam regroupées : notés pour plus tard.
- 6 PR Dependabot ouvertes sur ONSET : le propriétaire peut les fermer (crypto et actions inclus, intl bloqué par Flutter).
