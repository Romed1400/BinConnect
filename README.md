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
par exemple `v1.0.1`. Toutes les releases sont disponibles gratuitement
sur [GitHub Releases](https://github.com/Romed1400/BinConnect/releases).

> Petit rappel : ce projet est créé avec l'aide d'une intelligence
> artificielle, sans prétention d'expertise ni prétention à être un « génie
> du mal ». Tout le monde peut apprendre,
> modifier et reconstruire BinConnect gratuitement avec les outils open source
> indiqués dans ce README.

## Structure du projet

- `lib/main.dart` : interface, données ESP32 et Bluetooth BLE.
- `test/widget_test.dart` : tests desktop et mobile.
- `android/`, `ios/`, `macos/`, `windows/`, `linux/` : plateformes natives.
- `web/` : ressources Web.
- `windows/python/esp32_bridge.py` : pont HTTP Python facultatif.
- `.github/workflows/flutter.yml` : analyse, tests et compilation Web.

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
  "lidOpen": false,
  "battery": 82
}
```

- `fill`, `fillLevel` ou `percentage` : remplissage de 0 à 100.
- `liters` ou `volumeLiters` : volume occupé en litres.
- `capacityLiters`, `capacity` ou `litersTotal` : capacité totale.
- `lidOpen` : état du couvercle.
- `battery` : niveau de batterie facultatif.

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
    "\"capacityLiters\":60,\"lidOpen\":false,\"battery\":82}"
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

Le lanceur est disponible dans `windows/python/start_bridge.bat`.

### Web

```powershell
flutter run -d chrome
flutter build web --release
```

La sortie est disponible dans `build/web/`. Configurez CORS sur l'ESP32
pour permettre les appels depuis un navigateur.

### Linux

Sur Linux :

```bash
sudo apt update
sudo apt install clang cmake ninja-build pkg-config
sudo apt install libgtk-3-dev libayatana-appindicator3-dev
flutter pub get
flutter build linux --release
```

### macOS

Sur macOS avec Xcode :

```bash
flutter pub get
flutter run -d macos
flutter build macos --release
```

### iOS

Sur macOS avec Xcode :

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
