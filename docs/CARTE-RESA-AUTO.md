# Branche `feature/carte-resa-auto` : carte des clubs, créneaux et réservation auto

Note pour la mise en production. Rien n'est fusionné dans `main` sans revue. Le design de l'app est gardé : seuls les
composants et couleurs existants (AppColors, AppTextStyles, CustomButton, CustomMap) sont utilisés.

## Base de la branche : l'app 1.0.7

Le commit « Base : code de l'app 1.0.7 » est une copie telle quelle du dépôt du développeur (padelup-mobile-forked,
version 1.0.7+15, celle de l'App Store). **Pour relire uniquement nos ajouts, comparer ce commit avec le dernier de la
branche.**

Ce dépôt est public : ces fichiers n'y sont pas copiés et restent dans le dépôt du développeur.

- La clé de signature Android et son mot de passe : `android/key.properties`, `android/app/upload-keystore.jks`.
- Les fichiers Firebase : `google-services.json`, `GoogleService-Info.plist`, `lib/firebase_options.dart`.
- fastlane (identifiant Apple) et les workflows de déploiement.

Ils sont listés dans `.gitignore`. Pour compiler en local, remettre les fichiers Firebase (ou lancer `flutterfire
configure`). L'app de test reçoit les fichiers Firebase chiffrés depuis le dépôt plie, au moment de la compilation.

## Ce que la branche ajoute

| Fonction | Où |
|---|---|
| Adresse du serveur choisie à la compilation (`--dart-define=PADELUP_API=…`, production par défaut) | `lib/core/config/api_config.dart` |
| Carte (Google Maps gardée) : les clubs du serveur, plus tous les clubs de padel d'OpenStreetMap (ODbL), en pastilles blanches, avec une fiche par club. 5 335 clubs de la zone sont embarqués (affichage immédiat, hors ligne), puis la zone affichée est relue en direct par l'API publique Overpass (3 serveurs, au plus toutes les 10 min par zone). Un club présent des deux côtés (moins de 200 m) ne s'affiche qu'une fois | `lib/features/zone/`, `assets/data/clubs-zone.json`, `explore_screen.dart`, `custom_map.dart` |
| Créneaux libres d'un club (Playtomic ou Anybuddy, lus depuis le téléphone) | `lib/features/booking/` |
| Réservation : la page de la plateforme est préparée jusqu'au paiement, et le joueur paie lui-même | `booking_flow_screen.dart`, `assistant_js.dart` |
| Réservation auto : règles (club, jours, moment, durée), surveillance, notifications. Carte sur l'accueil, entrée dans le profil | `lib/features/autobook/` |
| Lecture app fermée (iPhone) : réveil iOS en arrière-plan, au mieux toutes les 15 min | `ios/Runner/AppDelegate.swift`, `autobook/background.dart` |
| Ouverture des réservations à heure fixe (J-x à hh:mm) : alarme 1 min avant, puis lecture à la seconde | `auto_engine.dart` (`_rescheduleAlarms`, `_startSnipe`) |
| Connexion Playtomic / Anybuddy gardée (cookies et stockage posés par le site, dans le trousseau) | `booking/session_keeper.dart` |
| Après le paiement : confirmation, rappels du match (la veille à 20 h et 2 h avant), partage des frais | `booking_flow_screen.dart` |
| App de test seulement : rappel « nouveau build sur TestFlight ». La vraie app garde son rappel (`AppUpdateService`) | `lib/features/update/update_checker.dart` |

## Règles à garder

- Ne jamais enregistrer de mot de passe, même chiffré. Seuls les cookies et le stockage que le site a posés lui-même sont
  gardés, et seulement sur le téléphone.
- Ne jamais contourner une protection anti-robot de Playtomic ou d'Anybuddy. Sur un refus (403 ou 429), la règle se met en
  pause (30 min) et rien n'est forcé. Le User-Agent n'est pas modifié.
- L'assistant ne touche jamais le bouton « Payer » : c'est toujours le joueur qui paie.
- Sur Anybuddy, l'assistant choisit « Payer ma part » quand le club le propose : chacun paie sa part sur Anybuddy et
  l'app ne calcule rien. Quand l'organisateur a tout payé, l'app calcule ce que chacun lui doit.

## iOS : points d'attention

- La 1.0.7 est déjà en iOS 13 minimum et sur le cycle de vie UIScene. `AppDelegate` garde la clé Google Maps et
  l'enregistrement des extensions dans `didInitializeImplicitFlutterEngine`.
- **Info.plist** ajoute `UIBackgroundModes = [fetch]` et `BGTaskSchedulerPermittedIdentifiers =
  [com.padelup.autobook.refresh]`.
- **App lancée en arrière-plan par iOS** : aucune scène n'est créée, donc il n'y a pas de moteur Flutter d'écran.
  `AppDelegate` démarre alors un moteur sans écran, sur le point d'entrée Dart `autobookBackgroundMain` (`lib/main.dart`),
  avec deux extensions seulement : réglages enregistrés et notifications. Firebase n'y est pas lancé. Il lit les règles,
  prévient, puis s'arrête. Si l'app est déjà ouverte en mémoire, c'est son moteur qui fait la lecture.
- Notifications : Firebase Messaging et les notifications locales partagent le délégué de notifications (chaque
  extension transmet aux autres).
- Limites d'iOS, qui valent aussi pour toute autre app :
  - le réveil en arrière-plan a lieu au mieux toutes les 15 min, moins souvent si le téléphone est peu utilisé ;
  - il n'a jamais lieu si l'utilisateur ferme l'app en la balayant ;
  - pour l'heure d'ouverture d'un club, c'est l'alarme locale qui garantit la précision, pas le réveil en arrière-plan.
- Android : la surveillance tourne quand l'app est ouverte. Le réveil en arrière-plan n'est pas encore branché
  (WorkManager à prévoir si besoin).

## App de test « PadelUp Test »

La compilation (dépôt plie, `padelup-main-ios.yml`) part de cette branche et change, sans toucher au dépôt :

- l'identifiant (`com.padelup.padelup-test`), le nom et le serveur (serveur de test) ;
- les fichiers Firebase, remis depuis plie ;
- les statistiques et rapports de plantage Firebase, coupés pour ne pas se mêler aux chiffres de la vraie app ;
- « Se connecter avec Apple » et les liens universels, retirés : ils sont liés à l'identifiant de la vraie app.

Ce qui ne marche pas dans l'app de test, et c'est normal :

- les notifications push, la connexion Google et Apple, et les liens de partage, qui sont liés à la vraie app ;
- la carte Google, si la clé Maps est limitée à l'identifiant de la vraie app.

## Avant la production

1. **Notifications :** l'autorisation est demandée à la création de la première règle. Le niveau « urgent »
   (time-sensitive) des alarmes d'ouverture demande la capacité « Time Sensitive Notifications ». Sans elle, iOS les
   affiche comme des notifications normales.
2. **Conformité export :** l'app n'utilise que le chiffrement standard (HTTPS). `ITSAppUsesNonExemptEncryption = false`
   dans Info.plist évite la question à chaque envoi (l'app de test l'a déjà).
3. **Radar et remise à zéro des statistiques :** ils sont prévus pour une version suivante et ne font pas partie de cette
   branche.

## Tests

```
flutter test test/zone_clubs_test.dart test/overpass_test.dart test/booking_test.dart test/auto_rule_test.dart test/release_and_split_test.dart
```

Les 23 tests de la branche passent. `test/widget_test.dart` (App smoke test) échoue déjà dans la 1.0.7 sans la branche : il
n'a pas été modifié.
