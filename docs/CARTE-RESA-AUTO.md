# Branche `feature/carte-resa-auto` : carte des clubs, créneaux et réservation auto

Note pour la mise en production. Rien n'est fusionné dans `main` sans revue. Le design de l'app est gardé : seuls les
composants et couleurs existants (AppColors, AppTextStyles, CustomButton) sont utilisés.

## Ce que la branche ajoute

| Fonction | Où |
|---|---|
| Adresse du serveur choisie à la compilation (`--dart-define=PADELUP_API=…`, production par défaut) | `lib/core/config/api_config.dart` |
| Carte : 5 335 clubs de padel de la zone (OpenStreetMap, ODbL) sur Explorer, avec une fiche par club | `lib/features/zone/`, `assets/data/clubs-zone.json` |
| Créneaux libres d'un club (Playtomic ou Anybuddy, lus depuis le téléphone) | `lib/features/booking/` |
| Réservation : la page de la plateforme est préparée jusqu'au paiement, et le joueur paie lui-même | `booking_flow_screen.dart`, `assistant_js.dart` |
| Réservation auto : règles (club, jours, moment, durée), surveillance, notifications | `lib/features/autobook/` |
| Lecture app fermée (iPhone) : réveil iOS en arrière-plan, au mieux toutes les 15 min | `ios/Runner/AppDelegate.swift`, `autobook/background.dart` |
| Ouverture des réservations à heure fixe (J-x à hh:mm) : alarme 1 min avant, puis lecture à la seconde | `auto_engine.dart` (`_rescheduleAlarms`, `_startSnipe`) |
| Connexion Playtomic / Anybuddy gardée (cookies et stockage posés par le site, dans le trousseau) | `booking/session_keeper.dart` |
| Après le paiement : confirmation, rappels du match (la veille à 20 h et 2 h avant), partage des frais | `booking_flow_screen.dart` |
| Rappel « nouvelle version disponible » (App Store, ou TestFlight pour l'app de test) | `lib/features/update/update_checker.dart` |

## Règles à garder

- Ne jamais enregistrer de mot de passe, même chiffré. Seuls les cookies et le stockage que le site a posés lui-même sont
  gardés, et seulement sur le téléphone.
- Ne jamais contourner une protection anti-robot de Playtomic ou d'Anybuddy. Sur un refus (403 ou 429), la règle se met en
  pause (30 min) et rien n'est forcé. Le User-Agent n'est pas modifié.
- L'assistant ne touche jamais le bouton « Payer » : c'est toujours le joueur qui paie.
- Sur Anybuddy, l'assistant choisit « Payer ma part » quand le club le propose : chacun paie sa part sur Anybuddy et
  l'app ne calcule rien. Quand l'organisateur a tout payé, l'app calcule ce que chacun lui doit.

## iOS : points d'attention

- **Version minimale : iOS 13.** Elle est demandée par la tâche d'arrière-plan et par les nouvelles extensions
  (pbxproj, Podfile, AppFrameworkInfo.plist).
- **Info.plist** contient `UIBackgroundModes = [fetch]` et `BGTaskSchedulerPermittedIdentifiers =
  [com.padelup.autobook.refresh]`.
- **Cycle de vie UIScene** (obligatoire avec le SDK iOS 27 : sans lui, l'app ne démarre pas) : `Info.plist` déclare
  `FlutterSceneDelegate`. `AppDelegate` enregistre les extensions dans `didInitializeImplicitFlutterEngine`.
- **App lancée en arrière-plan par iOS** : aucune scène n'est créée, donc il n'y a pas de moteur Flutter d'écran.
  `AppDelegate` démarre alors un moteur sans écran, sur le point d'entrée Dart `autobookBackgroundMain` (`lib/main.dart`),
  avec deux extensions seulement : réglages enregistrés et notifications. Il lit les règles, prévient, puis s'arrête.
  Si l'app est déjà ouverte en mémoire, c'est son moteur qui fait la lecture.
- Limites d'iOS, qui valent aussi pour toute autre app :
  - le réveil en arrière-plan a lieu au mieux toutes les 15 min, moins souvent si le téléphone est peu utilisé ;
  - il n'a jamais lieu si l'utilisateur ferme l'app en la balayant ;
  - pour l'heure d'ouverture d'un club, c'est l'alarme locale qui garantit la précision, pas le réveil en arrière-plan.
- Android : la surveillance tourne quand l'app est ouverte. Le réveil en arrière-plan n'est pas encore branché
  (WorkManager à prévoir si besoin).

## Avant la production

1. **Identifiant de l'app :** le projet utilise `com.padelup.padelUp`. L'app de test (`com.padelup.padelup-test`,
   « PadelUp Test ») est construite par la CI, qui change l'identifiant et le nom à la compilation, sans toucher au dépôt.
2. **Tuiles de carte :** `tile.openstreetmap.org` n'est pas fait pour un usage d'app en production (politique d'usage
   d'OSM). Il faut prévoir un fournisseur de tuiles (MapTiler, Stadia, Mapbox…) avec sa clé, à mettre dans
   `custom_map.dart`.
3. **Serveur :** sans `--dart-define`, l'app vise `https://api.padel-up.io/`. L'app de test vise le serveur de test.
4. **Notifications :** l'autorisation est demandée à la création de la première règle. Le niveau « urgent »
   (time-sensitive) des alarmes d'ouverture demande la capacité « Time Sensitive Notifications ». Sans elle, iOS les
   affiche comme des notifications normales.
5. **Radar et remise à zéro des statistiques :** ils sont prévus pour une version suivante et ne font pas partie de cette
   branche.

## Tests

```
flutter test test/zone_clubs_test.dart test/booking_test.dart test/auto_rule_test.dart test/release_and_split_test.dart
```

Le test existant `test/widget_test.dart` (MyApp) était déjà cassé avant la branche. Il n'a pas été modifié.
