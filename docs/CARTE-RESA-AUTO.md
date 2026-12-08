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
| Carte (Google Maps gardée) : les clubs du serveur, plus tous les clubs de padel d'OpenStreetMap (ODbL) et, en France, les clubs absents d'OSM repérés dans deux sources ouvertes (Licence Ouverte 2.0) : le Recensement des équipements sportifs (ministère des Sports, environ 280 installations) et le répertoire Sirene de l'INSEE (environ 80 centres de padel exploités par une société, à l'adresse de l'établissement ; jamais un siège en ville ni une adresse de logement). En France : 903 clubs au lieu de 545. Ils sont ajoutés au fichier embarqué à chaque build et la fiche du club cite sa source, en pastilles blanches, avec une fiche par club. 5 335 clubs de la zone sont embarqués (affichage immédiat, hors ligne), puis la zone affichée est relue en direct par l'API publique Overpass (3 serveurs, au plus toutes les 10 min par zone). Un club présent des deux côtés (moins de 200 m) ne s'affiche qu'une fois. La carte garde le nord en haut : ni rotation ni inclinaison au geste | `lib/features/zone/`, `assets/data/clubs-zone.json`, `explore_screen.dart`, `custom_map.dart` |
| Créneaux libres d'un club (Playtomic ou Anybuddy, lus depuis le téléphone) | `lib/features/booking/` |
| Réservation : la page de la plateforme est préparée jusqu'au paiement, et le joueur paie lui-même | `booking_flow_screen.dart`, `assistant_js.dart` |
| Réservation auto : règles (club, jours, moment, durée), surveillance, notifications. Carte sur l'accueil (fond noir, éclair vert citron animé : halo, reflet, lueur, point « en veille » ; immobile si le téléphone demande moins de mouvements), entrée dans le profil | `lib/features/autobook/` |
| Lecture app fermée (iPhone) : réveil iOS en arrière-plan, au mieux toutes les 15 min | `ios/Runner/AppDelegate.swift`, `autobook/background.dart` |
| Ouverture des réservations à heure fixe (J-x à hh:mm) : alarme 1 min avant, puis lecture à la seconde | `auto_engine.dart` (`_rescheduleAlarms`, `_startSnipe`) |
| Connexion Playtomic / Anybuddy gardée (cookies et stockage posés par le site, dans le trousseau) | `booking/session_keeper.dart` |
| Après le paiement : confirmation, rappels du match (la veille à 20 h et 2 h avant), partage des frais | `booking_flow_screen.dart` |
| App de test seulement : rappel « nouveau build sur TestFlight ». La vraie app garde son rappel (`AppUpdateService`) | `lib/features/update/update_checker.dart` |
| Créer un match dans un club OpenStreetMap : bouton « Créer un match ici » sur la fiche du club. Le club est d'abord ajouté au serveur (`POST /clubs/from-osm/`, qui relit le lieu chez OpenStreetMap et renvoie le club s'il existe déjà), puis l'écran de création de match s'ouvre avec ce club. Le bouton est masqué tant que le serveur n'a pas cette route | `lib/features/zone/zone_match.dart`, `zone_club_screen.dart`, `create_match_screen.dart` (`initialClub`) |
| Ambiance de saison (reprise de PadelUp Neo) : feuilles en automne, à Noël (tout décembre) une guirlande lumineuse qui scintille en haut de l'accueil, un bonnet de Noël sur la photo du joueur et une neige plus dense, neige en hiver, confettis au Nouvel An, pétales au printemps, éclats de soleil l'été, derrière le contenu de l'accueil. Réglage « Ambiance de saison » dans le profil : selon la date, une saison au choix, ou aucune. N'intercepte aucun geste, s'arrête hors de l'onglet Accueil, et se calme avec « Réduire les animations » | `lib/features/season/seasons.dart`, `dashboard_screen.dart`, `profile_screen.dart` |
| Vraies données des clubs : une note s'affiche seulement si le club a des avis de joueurs, un prix seulement d'après les terrains saisis dans PadelUp, un nombre de terrains d'après le serveur ou OpenStreetMap. Sinon rien n'est affiché (plus de « 4.0 », « 25 €/h » ni « 0 terrain » par défaut). L'onglet Clubs et le choix du club d'un match (création et modification) montrent aussi les clubs OpenStreetMap proches, triés par distance avec ceux du serveur, et relisent la zone en direct une fois par ouverture. Choisir un club OpenStreetMap pour un match l'ajoute d'abord au serveur (`POST /clubs/from-osm/`). La recherche d'un lieu (« Lille », « 59000 ») montre tous les clubs à moins de 20 km de ce lieu, même si leur adresse dit « Lomme » ou « Bondues » : le lieu est trouvé par le géocodeur du téléphone, et seulement s'il porte bien ce nom ou ce code postal | `lib/features/zone/nearby_clubs.dart`, `lib/shared/models/club_real_data.dart`, `club_card.dart`, `clubs_screen.dart`, `create_match_screen.dart`, `club_selection_bottom_sheet.dart`, `club_detail_screen.dart`, `explore_screen.dart`, `dashboard_screen.dart` |
| Onglets « Playtomic » et « Anybuddy » de la carte « Explorer les clubs » et de sa recherche : filtrent les clubs réservables sur chaque plateforme. Un club y figure d'après les liens déjà connus de l'app, l'adresse de son site ou de son lien de réservation (lien Playtomic ou Anybuddy), la liste publique des clubs Anybuddy embarquée (`assets/data/anybuddy-clubs.txt`), les liens partagés par les joueurs, et l'identifiant Playtomic ou le slug Anybuddy saisi par l'équipe sur le club (serveur : `playtomic_tenant_id`, `anybuddy_slug` ; en production, le « lien de réservation » du club suffit). Puis le site des clubs encore inconnus est lu depuis le téléphone (`ClubSiteScan`) : page d'accueil et au plus une page « réservation » du même site, à la recherche du bouton « Réserver » vers Playtomic ou Anybuddy ; 40 sites au plus par passage (25 dans la recherche), les plus proches d'abord ; un site sans lien n'est relu qu'après un mois. Onglet Playtomic de la carte : la page de recherche du site Playtomic (`playtomic.com/search?q=<ville>`) est ouverte dans un navigateur invisible du téléphone (`PlaytomicZone`, `PlaytomicSearchPage`), avec la session Playtomic du joueur, et lue une fois affichée : réponses reçues par la page, données de la page, liens vers les pages des clubs. Villes cherchées : celle du centre de la carte (géocodeur du téléphone) puis celles des clubs les plus proches, 3 au plus par zone, 2 s d'écart ; une ville n'est recherchée qu'une fois tous les 3 jours (résultat gardé sur le téléphone) ; une page sans résultat arrête le passage ; page de contrôle anti-robot, 403 ou 429 : plus aucune recherche pendant 24 h. Un club Playtomic qui correspond à un club de la carte (même nom à moins de 1,5 km, ou à moins de 80 m) relie ce club, s'il ne l'était pas déjà ; un club Playtomic situé dans la zone et absent de la carte y est ajouté (« Club trouvé sur Playtomic », pas de match possible tant qu'il n'est pas dans PadelUp), sa fiche lit ses créneaux par son identifiant. Lien Playtomic sans identifiant (`playtomic.com/clubs/<slug>`) : le club est dans l'onglet, sa fiche ouvre sa page Playtomic (pas de créneaux dans l'app ni de réservation auto sans le lien de partage) | `explore_screen.dart`, `lib/features/booking/club_platforms.dart`, `club_site_links.dart`, `club_links.dart`, `playtomic_zone.dart`, `anybuddy_api.dart` (`SlugIndex`) |
| « Comment réserver ici ? » (clubs ni sur Playtomic ni sur Anybuddy) : les joueurs indiquent comment on réserve (lien Playtomic ou Anybuddy, site de réservation du club, téléphone, adhérents seulement) et quand les réservations ouvrent. La réponse la plus confirmée s'affiche sur la fiche ; un lien Playtomic ou Anybuddy partagé rend la réservation auto possible pour tous. Serveur : `GET/POST/DELETE /clubs/booking-info/`, `GET /clubs/booking-info/bulk/`. Sans ces routes, l'app ne propose pas de partager | `lib/features/booking/booking_info.dart`, `booking_info_section.dart`, `zone_slots_section.dart`, `club_links.dart` |
| Réservation assistée (même clubs) : une règle comme la réservation auto, mais l'app ne réserve pas. À l'ouverture des réservations (J-x à hh:mm, d'après les joueurs, J-2 à 10:00 sinon), une notification « À toi de réserver » ouvre un écran avec le site du club, l'appel, ou un message déjà rédigé (SMS, WhatsApp, e-mail). « C'est réservé » note la partie et pose les rappels du match | `lib/features/autobook/assisted_booking_screen.dart`, `auto_rule.dart`, `auto_engine.dart`, `auto_screens.dart` |
| PadelUp+ (réservation auto payante, iPhone) : 3 réservations auto offertes par compte, puis abonnement App Store au mois (4,99 €) ou à l'année (prix réduit). Achat StoreKit 2, vérifié par le serveur (signature d'Apple) ; renouvellements et remboursements par les notifications serveur d'Apple. Sans abonnement ni réservation offerte : plus de surveillance des règles auto, l'écran PadelUp+ s'ouvre à la création d'une règle ou au toucher d'une alerte. Restent gratuits : créneaux libres, réservation manuelle, réservation assistée, « Comment réserver ici ? ». Rien n'est bloqué sur Android ni si le serveur n'a pas les routes `/store/autobook/` | `lib/features/plus/`, `auto_engine.dart`, `auto_screens.dart`, `profile_screen.dart` |
| Photos des clubs dans « Trouver des clubs » : celles ajoutées dans PadelUp (dashboard), sinon le visuel du club. Plus de photo Google dans la liste (payant à chaque affichage) ; Google reste sur la fiche d'un club ouvert. Mentions de Google réduites au minimum demandé par Google | `lib/shared/widgets/club_card.dart`, `clubs_screen.dart` |

## Règles à garder

- Ne jamais enregistrer de mot de passe, même chiffré. Seuls les cookies et le stockage que le site a posés lui-même sont
  gardés, et seulement sur le téléphone.
- Ne jamais contourner une protection anti-robot de Playtomic ou d'Anybuddy. Sur un refus (403 ou 429), la règle se met en
  pause (30 min) et rien n'est forcé. Le User-Agent n'est pas modifié.
- L'assistant ne touche jamais le bouton « Payer » : c'est toujours le joueur qui paie.
- Sur Anybuddy, l'assistant choisit « Payer ma part » quand le club le propose : chacun paie sa part sur Anybuddy et
  l'app ne calcule rien. Quand l'organisateur a tout payé, l'app calcule ce que chacun lui doit.

## iOS : points d'attention

- L'app est en iOS 15 minimum (la 1.0.7 était en iOS 13 ; Xcode 27 refuse moins de 15) et sur le cycle de vie UIScene. `AppDelegate` garde la clé Google Maps et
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
3. **Serveur de production :** la création de match dans un club OpenStreetMap (`POST /clubs/from-osm/`), Google Maps
   et « Comment réserver ici ? » sont sur le serveur de test. Pour la production, le changement est prêt sous forme de
   patchs pour le dépôt du backend, avec leurs tests et leurs migrations : dépôt plie, `padelup/production/` (mode
   d'emploi dans le README). Seul Google Maps demande un réglage (clé `GOOGLE_PLACES_API_KEY`). Le patch
   `0002-nettoyer-clubs.patch` ajoute la commande `nettoyer_clubs`, qui retire de la base les notes sans avis et le prix
   par défaut des clubs sans terrain (aperçu d'abord, `--apply` pour appliquer, rien n'est supprimé). La météo de jeu
   a été retirée de l'app (elle chargeait les fiches club) ; le patch `0006` la retire aussi du serveur.
   PadelUp+ : patch `0007`, plus les abonnements à créer dans App Store Connect (`padelup.plus.mensuel`,
   `padelup.plus.annuel` ; app de test : `padelup.test.plus.mensuel`, `padelup.test.plus.annuel`) et la variable
   `APPLE_APP_IDS` (mode d'emploi dans le README des patchs).
4. **iOS 15 minimum :** fait dans ce dépôt (projet Xcode et Podfile), car Xcode 27 refuse les cibles plus anciennes.
5. **Radar et remise à zéro des statistiques :** ils sont prévus pour une version suivante et ne font pas partie de cette
   branche.

## Tests

```
flutter test test/auto_home_card_test.dart test/club_site_links_test.dart test/padelup_plus_test.dart test/assisted_booking_test.dart test/google_places_test.dart test/nearby_clubs_test.dart test/club_real_data_test.dart test/zone_clubs_test.dart test/overpass_test.dart test/booking_test.dart test/auto_rule_test.dart test/release_and_split_test.dart test/season_test.dart
```

Les 64 tests de la branche passent. `test/widget_test.dart` (App smoke test) échoue déjà dans la 1.0.7 sans la branche : il
n'a pas été modifié.

### Recherche et rapidité (carte « Explorer les Clubs », onglet Clubs, choix du club d'un match)

- La recherche de la carte cherche aussi dans les clubs de la zone, et une ville ou un code postal (« Lille »,
  « 59000 ») donne tous les clubs à moins de 20 km de ce lieu. Un code postal est d'abord cherché dans les adresses
  des clubs connus (sans réseau), puis par le géocodeur du téléphone.
- La carte s'affiche dès que la position est connue, avec les clubs embarqués ; les clubs du serveur arrivent ensuite.
- Position : réutilisée pendant 3 minutes et partagée entre les écrans, dernière position du téléphone si elle a
  moins de 10 minutes, sinon mesure à environ 100 m près (8 s au plus) ; l'adresse ne fait plus attendre.

### Google Maps (service payant, par le serveur PadelUp)

- **Clubs manquants** : sur la carte, dans l'onglet Clubs et dans la recherche, les clubs de padel que seul Google
  Maps connaît (souvent les clubs privés réservables sur Playtomic ou Anybuddy) s'ajoutent aux autres, avec la mention
  « Trouvé sur Google Maps ». Ils restent en mémoire le temps de la session : les conditions de Google interdisent de
  garder ses données (seul l'identifiant du lieu est gardé sur le téléphone). On ne peut pas encore y créer de match.
  Google relie aussi au padel des clubs de tennis sans garantir qu'ils ont des pistes : quand le nom ne parle pas de
  padel, la carte affiche « Google Maps · padel à confirmer » (le serveur écarte déjà les lieux d'un autre sport :
  pickleball, squash, badminton…). Autour de Saint-Genis-Pouilly, par exemple, Google ajoute une quinzaine de vrais
  clubs de padel (Genève, Meyrin, Vernier, Annemasse…).
- **Fiche club** : « Sur Google Maps » avec les photos (et leurs auteurs), la note et le nombre d'avis Google, ouvert
  maintenant, les horaires, et les liens qui manquent (téléphone, site, Google Maps). Quand le site du club mène à sa
  page Playtomic ou Anybuddy, les créneaux s'en servent directement.
- **Serveur** : `GET /api/places/google/` (clubs autour d'un point), `/api/places/google/<id>/` et `/match/` (fiche),
  `/api/places/google/photo/` (photo). La clé `GOOGLE_PLACES_API_KEY` reste sur le serveur ; les appels facturés sont
  comptés par jour et refusés au-delà de `GOOGLE_PLACES_DAILY_LIMIT` (2000 par défaut). Sans clé, l'app masque tout.
- **Coût** (à vérifier sur la page des tarifs de Google) : une recherche de clubs est facturée au tarif Text Search
  Pro, une fiche au tarif Place Details Enterprise, chaque photo affichée au tarif Place Photos ; la recherche de
  l'identifiant d'un club est gratuite. Une même zone n'est redemandée qu'après 30 minutes, une fiche après 15.
