# Envoyer ONSET sur TestFlight

Le workflow [`testflight.yml`](../.github/workflows/testflight.yml) construit
l'app sur un Mac de GitHub, la signe et l'envoie à Apple. Pas besoin de Mac. Il
ne part que si on le lance à la main, dans **Actions › TestFlight › Run
workflow**.

## À faire une seule fois

1. **Le nom technique de l'app.** Sur
   [developer.apple.com](https://developer.apple.com/account/resources/identifiers/list),
   ouvrir **Identifiers**, puis **+ › App IDs › App**. Description : `ONSET`.
   Bundle ID, en **Explicit** : `app.onsetapp`. Aucune case à cocher en plus.
2. **La fiche de l'app.** Sur
   [appstoreconnect.apple.com](https://appstoreconnect.apple.com/apps), ouvrir
   **Apps**, puis **+ › Nouvelle app** : iOS, le nom `ONSET` (s'il est pris,
   `ONSET for Twitch` par exemple), la langue, le bundle ID `app.onsetapp`, et
   `onset` comme SKU.
3. **La clé.** Dans App Store Connect, **Utilisateurs et accès › Intégrations ›
   API App Store Connect › Clés d'équipe**, créer une clé avec l'accès
   **Admin**. Télécharger le fichier `.p8` (Apple ne le donne qu'une fois) et
   noter le **Key ID** et l'**Issuer ID**.
4. **Le numéro d'équipe.** Sur
   [developer.apple.com/account](https://developer.apple.com/account), rubrique
   **Membership details**, noter le **Team ID**.
5. **Les secrets GitHub.** Dans le dépôt, **Settings › Secrets and variables ›
   Actions › New repository secret**, en créer quatre :

   | Nom | Valeur |
   | --- | --- |
   | `APPLE_TEAM_ID` | le Team ID |
   | `ASC_ISSUER_ID` | l'Issuer ID |
   | `ASC_KEY_ID` | le Key ID |
   | `ASC_KEY_P8` | tout le texte du fichier `.p8`, lignes `BEGIN` et `END` comprises |

   Ces valeurs ne se partagent avec personne et ne vont jamais dans un fichier
   du dépôt.

`CLIENT_ID` et `TOKEN_PROXY_URL` servent déjà à la version Android : rien à
refaire.

## À chaque version

1. Lancer le workflow. Le numéro de build augmente tout seul ; le numéro de
   version vient de `pubspec.yaml`.
2. Apple traite le build pendant quelques minutes, puis il apparaît dans
   **App Store Connect › ONSET › TestFlight**.

## Qui peut tester

- **Testeurs internes** : jusqu'à 100 personnes ajoutées dans App Store Connect.
  Le build leur arrive sans contrôle d'Apple.
- **Lien public** : créer un groupe de testeurs externes et activer son lien. Le
  premier build de chaque version passe d'abord par la vérification bêta
  d'Apple, qui peut le refuser.

Un build TestFlight expire au bout de 90 jours.
