# BinConnect

![Logo BinConnect](logo.png)

BinConnect est une application Flutter professionnelle pour suivre une
poubelle intelligente reliée à un ESP32. Elle affiche le remplissage,
le volume, la capacité, le couvercle, la batterie et les alertes.

## Plateformes

| Plateforme | Wi-Fi | Bluetooth BLE | Notifications |
|---|---|---|---|
| Android | Oui | Oui | Oui |
| iOS | Oui | Oui | Oui |
| Windows | Oui | Oui | Oui |
| macOS | Oui | Oui | Oui |
| Linux | Oui | Oui | Selon le bureau |
| Web | Oui | Selon le navigateur | Oui |

## Releases publiées

La dernière release GitHub contient les fichiers suivants :

- `BinConnect-Android.apk` : installation Android directe.
- `BinConnect-Windows.zip` : application Windows à extraire.
- `BinConnect-Linux.zip` : bundle Linux à extraire.
- `BinConnect-macOS.zip` : application macOS à déplacer dans Applications.
- `BinConnect-iOS-Unsigned.zip` : application iOS non signée, destinée
  à un projet Xcode ou à une installation via certificat Apple valide.
- `BinConnect-Web.zip` : site Web statique à héberger.

Les releases sont créées automatiquement pour les tags commençant par `v`,
par exemple `v1.0.5`. Toutes les releases sont disponibles gratuitement
sur [GitHub Releases](https://github.com/Romed1400/BinConnect/releases).

> Petit rappel : ce projet est créé avec l'aide d'une intelligence
> artificielle, sans prétention d'expertise ni prétention à être un « génie
> du mal ». Tout le monde peut apprendre,
> modifier et reconstruire BinConnect gratuitement avec les outils open source
> indiqués dans ce README.

## Fonctionnalités principales

- Suivi du remplissage en pourcentage et en litres.
- Détection du couvercle ouvert ou fermé.
- Aucun bouton d'ouverture ou de fermeture : l'état du couvercle est affiché uniquement.
- Aucun niveau de batterie affiché.
- Aucun mode démonstration au démarrage.
- Connexion Wi-Fi à l'ESP32.
- Connexion Bluetooth BLE à l'ESP32.
- Historique des ouvertures et temps pour atteindre 80 %.
- Alertes à 80 % et 90 %.
- Historique local des notifications.
- Thème clair, sombre ou automatique.
- Interface disponible en Français et English.
- Lien direct vers le dépôt GitHub depuis Paramètres.
- Alertes locales activables ou désactivables depuis Paramètres.

## Historique et alertes

- `Historique` affiche le nombre total d'ouvertures du couvercle.
- Chaque ouverture réelle détectée ou commandée est enregistrée localement.
- `Temps jusqu’à 80 %` mesure le temps écoulé entre un faible remplissage
  et la première détection du seuil de 80 % pour le cycle actuel.
- `Alertes` conserve les notifications locales de seuil atteintes.
- Une notification de type bannière est affichée à 80 %.
- Une nouvelle alerte à 80 % apparaît une seule fois par cycle ;
  elle se réarme lorsque le remplissage redescend sous 75 %.
- Les alertes peuvent être activées ou désactivées depuis Paramètres.
- Les notifications affichées sont des bannières locales dans l'application.
- Depuis `Historique`, le bouton `Supprimer` efface les ouvertures et les mesures.
- Depuis `Alertes`, le bouton `Supprimer` efface les notifications enregistrées.
- Les suppressions demandent une confirmation.

## Mode d'affichage

Dans `Paramètres`, choisissez :

- `Clair` : thème blanc.
- `Sombre` : thème sombre.
- `Auto` : thème automatique selon le système.

Le thème et les historiques sont enregistrés sur l'appareil.

## Notifications et langue

Dans `Paramètres`, vous pouvez :

- activer ou désactiver les notifications d'alerte ;
- choisir Français ou English ;
- ouvrir directement le dépôt GitHub du projet.

Les choix de notifications et de langue sont enregistrés localement.

## Arrière-plan

L'option `Arrière-plan` est enregistrée dans les paramètres. Son effet réel
dépend des règles du système d'exploitation : Android/iOS peuvent suspendre
l'application, Windows/macOS/Linux peuvent conserver un processus actif selon
les règles du bureau, et le Web dépend du navigateur.

Les notifications système sont prises en charge hors application sur
Android, iOS, Windows, macOS et Linux selon les permissions du bureau.
Sur Android 13+ et iOS, BinConnect demande l'autorisation au démarrage
et depuis Paramètres.

## Exécution en arrière-plan

La préférence `Arrière-plan` est enregistrée dans les paramètres.
La continuité réelle dépend des politiques du système :

- Android peut demander l'autorisation des applications actives ou
  utiliser une tâche périodique selon la version.
- iOS limite fortement l'exécution continue en arrière-plan.
- Windows, macOS et Linux peuvent conserver un processus actif selon
  les règles du bureau et les autorisations de démarrage automatique.
- Le Web reste limité par le navigateur et les onglets suspendus.

Fermer complètement l'application peut arrêter la surveillance sur
certaines plateformes.

## Prérequis selon la plateforme

### Pour utiliser les fichiers publiés

| Plateforme | Prérequis |
|---|---|
| Windows | Windows 10 ou 11, version 64 bits. |
| Android | Android 8 ou plus récent. Autorisez Bluetooth pour la connexion BLE. |
| Linux | Linux avec GTK 3 et les bibliothèques graphiques du bureau. |
| macOS | macOS compatible avec l'application. Xcode est nécessaire seulement pour reconstruire le projet. |
| iOS | iPhone compatible avec iOS. Une signature Apple est nécessaire pour une installation hors App Store. |
| Web | Chrome, Edge, Firefox ou Safari récent. |

### Pour construire le projet

- Git.
- Flutter SDK stable.
- Android Studio avec Android SDK pour Android.
- Visual Studio 2022 avec **Desktop development with C++** pour Windows.
- Python 3 uniquement pour le pont Windows facultatif.
- Xcode pour macOS et iOS.
- Clang, CMake, Ninja, GTK 3 et les outils de développement pour Linux.

Vérifiez les outils disponibles :

```text
git --version
flutter doctor
flutter pub get
```

## Télécharger puis lancer depuis Windows

Téléchargez `BinConnect-Windows.zip` depuis
[GitHub Releases](https://github.com/Romed1400/BinConnect/releases),
placez-le dans votre dossier Téléchargements, puis utilisez :

```powershell
$zip = "$env:USERPROFILE\Downloads\BinConnect-Windows.zip"
$folder = "$env:USERPROFILE\Downloads\BinConnect-Windows"

Expand-Archive -Path $zip -DestinationPath $folder -Force
Start-Process "$folder\BinConnect.exe"
```

Ou extrayez manuellement l'archive, puis ouvrez :

```text
Téléchargements\BinConnect-Windows\BinConnect.exe
```

## Structure du projet

- `lib/main.dart` : interface, données ESP32 et Bluetooth BLE.
- `test/widget_test.dart` : tests desktop et mobile.
- `android/`, `ios/`, `macos/`, `windows/`, `linux/` : plateformes natives.
- `web/` : ressources Web.
- `windows/python/esp32_bridge.py` : pont HTTP Python facultatif.
- `.github/workflows/flutter.yml` : analyse, tests et compilation Web.

## Lancer BinConnect sur chaque système

### Android

Depuis une installation publiée :

1. Téléchargez `BinConnect-Android.apk`.
2. Placez-le dans Téléchargements.
3. Ouvrez-le avec l'application Fichiers.
4. Autorisez l'installation inconnue pour cette application.
5. Appuyez sur `Installer`, puis ouvrez BinConnect.

Depuis les sources :

```powershell
cd /chemin/vers/BinConnect
flutter pub get
flutter run -d android
```

### Windows

Depuis une release :

1. Téléchargez `BinConnect-Windows.zip`.
2. Extrayez l'archive dans Téléchargements.
3. Ouvrez le dossier `BinConnect-Windows`.
4. Double-cliquez sur `BinConnect.exe`.

Depuis les sources :

```powershell
cd /chemin/vers/BinConnect
flutter pub get
flutter run -d windows
```

### Web

Depuis une release :

```powershell
cd "$env:USERPROFILE\Downloads\BinConnect-Web"
py -3 -m http.server 8090
```

Depuis les sources :

```powershell
cd /chemin/vers/BinConnect
flutter pub get
flutter run -d chrome
```

### Linux

Depuis une release :

```bash
cd ~/Downloads
unzip BinConnect-Linux.zip -d BinConnect-Linux
cd BinConnect-Linux/bundle
chmod +x binconnect
./binconnect
```

Depuis les sources :

```bash
cd /chemin/vers/BinConnect
flutter pub get
flutter run -d linux
```

### macOS

Depuis une release :

```bash
cd ~/Downloads
unzip BinConnect-macOS.zip
open BinConnect.app
```

Depuis les sources :

```bash
cd /chemin/vers/BinConnect
flutter pub get
flutter run -d macos
```

### iOS

iOS ne peut pas être construit ni lancé depuis Windows.
Il faut un Mac avec Xcode :

```bash
cd /chemin/vers/BinConnect
flutter pub get
open ios/Runner.xcworkspace
flutter run -d ios
```

> **Sécurité du réseau** : la communication Wi-Fi proposée dans
> l'exemple utilise HTTP en clair. Pour une utilisation professionnelle,
> ajoutez une authentification sur l'ESP32 et utilisez HTTPS/TLS.

## Première utilisation

1. Placez l'appareil et l'ESP32 sur le même réseau Wi-Fi.
2. Ouvrez BinConnect.
3. Appuyez sur l'icône de réglages.
4. Entrez l'adresse IP de l'ESP32 ou du pont Python Windows.
5. Appuyez sur **Se connecter**.

Exemple : `<adresse-ip-affichée-sur-votre-ESP32>`.

## Connexion Wi-Fi

L'ESP32 doit répondre à `GET /status` avec :

```json
{
  "fill": 68,
  "liters": 40.8,
  "capacityLiters": 60,
  "lidOpen": false
}
```

- `fill`, `fillLevel` ou `percentage` : remplissage de 0 à 100.
- `liters` ou `volumeLiters` : volume occupé en litres.
- `capacityLiters`, `capacity` ou `litersTotal` : capacité totale.
- `lidOpen` : état du couvercle.
L'état est actualisé toutes les cinq secondes.

## Connexion Bluetooth BLE

Activez le Bluetooth de l'appareil, puis appuyez sur
**Rechercher une poubelle Bluetooth** dans la fenêtre de connexion.

UUID recommandés pour l'ESP32 :

```text
Service :      0000ffe0-0000-1000-8000-00805f9b34fb
Données JSON : 0000ffe1-0000-1000-8000-00805f9b34fb
Couvercle :    0000ffe2-0000-1000-8000-00805f9b34fb
```

La caractéristique JSON doit contenir les données du même format que
`GET /status`. La caractéristique du couvercle reçoit `OPEN` ou `CLOSE`.

## Commandes du couvercle

La route Wi-Fi attend :

```text
POST /lid/open
POST /lid/close
```

Exemple Arduino minimal :

```cpp
server.on("/status", HTTP_GET, [](AsyncWebServerRequest *request) {
  request->send(
    200,
    "application/json",
    "{\"fill\":68,\"liters\":40.8,"
    "\"capacityLiters\":60,\"lidOpen\":false}"
  );
});

server.on("/lid/open", HTTP_POST, [](AsyncWebServerRequest *request) {
  // Ajouter la commande du moteur ou du servo.
  request->send(200, "text/plain", "ok");
});

server.on("/lid/close", HTTP_POST, [](AsyncWebServerRequest *request) {
  // Ajouter la commande du moteur ou du servo.
  request->send(200, "text/plain", "ok");
});
```

## Installation pour le développement

### Prérequis

- Flutter SDK stable.
- Android Studio pour Android.
- Visual Studio 2022 avec `Desktop development with C++` pour Windows.
- Xcode pour iOS et macOS.
- Python 3 pour le pont Windows facultatif.

```powershell
flutter doctor
flutter pub get
flutter analyze
flutter test
```

### Android

Téléchargez `BinConnect-Android.apk` depuis les GitHub Releases.
Placez-le dans le dossier Téléchargements du téléphone, ouvrez-le avec
l'application Fichiers, puis appuyez sur **Installer**.

Autorisez les permissions demandées : Bluetooth pour la connexion BLE,
localisation uniquement si Android le demande pour le scan, et
notifications pour les alertes.

Pour construire depuis les sources :

```powershell
flutter run -d android
flutter build apk --release
```

L'APK est générée dans `build/app/outputs/flutter-apk/app-release.apk`.
Une APK prête à installer est publiée gratuitement dans les
[GitHub Releases](https://github.com/Romed1400/BinConnect/releases).

### Windows

Activez le Mode développeur dans les paramètres Windows, puis :

```powershell
flutter run -d windows
flutter build windows --release
```

Pour utiliser le pont Python :

```powershell
py -3 windows/python/esp32_bridge.py --esp32 <adresse-ip-affichée-sur-votre-ESP32> --port 8088
```

Le lanceur se trouve dans `windows/python/start_bridge.bat`.

### Web

Téléchargez `BinConnect-Web.zip`, extrayez-le dans votre dossier
Téléchargements, puis démarrez un serveur local :

```powershell
cd "$env:USERPROFILE\Downloads\BinConnect-Web"
py -3 -m http.server 8090
```

Ouvrez ensuite `http://127.0.0.1:8090`.

Pour compiler depuis les sources :

```powershell
flutter run -d chrome
flutter build web --release
```

La sortie est disponible dans `build/web/`. Configurez CORS sur l'ESP32
pour permettre les appels depuis un navigateur.

### Linux

Téléchargez `BinConnect-Linux.zip`, ouvrez un terminal dans votre dossier
Téléchargements, puis lancez :

```bash
cd ~/Downloads
unzip BinConnect-Linux.zip -d BinConnect-Linux
cd BinConnect-Linux/bundle
chmod +x binconnect
./binconnect
```

Installez les dépendances puis construisez depuis les sources :

```bash
sudo apt update
sudo apt install clang cmake ninja-build pkg-config
sudo apt install libgtk-3-dev libayatana-appindicator3-dev
flutter pub get
flutter build linux --release
```

### macOS

Téléchargez `BinConnect-macOS.zip`, déplacez `BinConnect.app` vers le
dossier Applications, puis lancez-le depuis Applications.

Depuis le dossier Téléchargements :

```bash
cd ~/Downloads
unzip BinConnect-macOS.zip
open BinConnect.app
```

Pour construire depuis les sources sur macOS avec Xcode :

```bash
flutter pub get
flutter run -d macos
flutter build macos --release
```

### iOS

Téléchargez `BinConnect-iOS-Unsigned.zip` comme artefact de construction.
Une application iOS installable hors App Store nécessite un Mac, Xcode,
un certificat Apple valide et un provisioning profile.

Pour ouvrir le projet depuis les sources sur macOS avec Xcode :

```bash
flutter pub get
flutter run -d ios
flutter build ios --release
```

## Langages

- Dart et Flutter : application principale.
- Kotlin : intégration Android.
- Swift : intégrations iOS et macOS.
- C++ : intégration Windows native.
- CMake : compilation Windows et Linux.
- Python : pont Windows facultatif.
- HTML, JavaScript et WebAssembly : version Web.
- C++ Arduino : firmware ESP32.
- JSON : format des données.

## Téléchargement des sources

```bash
git clone https://github.com/Romed1400/BinConnect.git
cd BinConnect
flutter pub get
```

## Licence

Le projet est distribué sous licence MIT. Consultez [LICENSE](LICENSE).
