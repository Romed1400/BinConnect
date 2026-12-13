# BinConnect

![Logo BinConnect](logo.png)

BinConnect suit une poubelle intelligente reliée à un ESP32.
Elle affiche le remplissage, le volume, le couvercle, la batterie
et une alerte à partir de 90 %.

## Plateformes prises en charge

| Plateforme | Wi-Fi | Bluetooth BLE | Notifications |
|---|---|---|---|
| Android | Oui | Oui | Oui |
| iOS | Oui | Oui | Oui |
| Windows | Oui | Oui | Oui |
| macOS | Oui | Oui | Oui |
| Linux | Oui | Oui | Selon bureau |
| Web | Oui | Selon navigateur | Oui |

## Structure du dépôt

- `lib/main.dart` : application Flutter.
- `test/widget_test.dart` : tests responsive.
- `android/`, `ios/`, `macos/`, `windows/`, `linux/` : fichiers natifs.
- `web/` : ressources de la version Web.
- `windows/python/` : pont HTTP Python pour Windows.

## Fonctionnement rapide

Le mode Wi-Fi interroge `GET /status` toutes les cinq secondes.
Le mode Bluetooth BLE reçoit les données JSON sur la caractéristique
et envoie les commandes du couvercle sur la caractéristique dédiée.

## Pour commencer

1. Mettez l'ordinateur ou le téléphone sur le même Wi-Fi que l'ESP32.
2. Ouvrez BinConnect.
3. Appuyez sur l'icône de réglages.
4. Écrivez l'adresse IP de l'ESP32.
5. Appuyez sur `Se connecter`.

Adresse exemple : `192.168.1.42`.

## Connexion Bluetooth

La connexion Bluetooth BLE est disponible sur Android, iOS, macOS,
Windows et Linux depuis l'icône de réglages de l'application.

1. Activez le Bluetooth sur le téléphone ou l'ordinateur.
2. Activez l'ESP32.
3. Appuyez sur `Rechercher une poubelle Bluetooth`.
4. Choisissez la poubelle dans la liste.

Le firmware ESP32 doit publier le service BLE :

```text
Service :      0000ffe0-0000-1000-8000-00805f9b34fb
Données JSON : 0000ffe1-0000-1000-8000-00805f9b34fb
Couvercle :    0000ffe2-0000-1000-8000-00805f9b34fb
```

La caractéristique `Données JSON` doit envoyer les mêmes données que
`GET /status` sous forme UTF-8. Elle peut utiliser notifications ou lecture.

La caractéristique `Couvercle` reçoit :

```text
OPEN
CLOSE
```

Sur Android, autorisez la localisation uniquement si Android demande
l'autorisation pour le scan Bluetooth. Sur iOS, macOS et Windows,
autorisez l'accès Bluetooth lorsque l'écran système le demande.

## Données envoyées par l'ESP32

L'ESP32 doit répondre à `GET /status` :

```json
{
  "fill": 68,
  "liters": 40.8,
  "capacityLiters": 60,
  "lidOpen": false,
  "battery": 82
}
```

- `fill` : remplissage de zéro à cent pour cent.
- `liters` : volume actuellement occupé.
- `capacityLiters` : capacité totale de la poubelle.
- `lidOpen` : `true` si ouvert, `false` si fermé.
- `battery` : batterie facultative.

Les champs `percentage`, `fillLevel` et `volumeLiters` sont aussi
acceptés.

## Commandes du couvercle

Le serveur ESP32 doit accepter :

```text
POST /lid/open
POST /lid/close
```

Exemple Arduino :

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

## Android

L'APK prête se trouve ici :

- [distribute/Android/app-release.apk](distribute/Android/app-release.apk)

Sur Android :

1. Copiez l'APK sur le téléphone.
2. Ouvrez le fichier avec l'application Fichiers.
3. Autorisez l'installation depuis cette source.
4. Appuyez sur `Installer`.

Pour reconstruire l'APK :

```powershell
flutter pub get
flutter build apk --release
```

## Windows

Installez Flutter, Python 3 et Visual Studio 2022 avec
`Desktop development with C++`.

Activez le Mode développeur dans les paramètres Windows :

```text
Paramètres > Confidentialité et sécurité > Pour les développeurs
```

Construisez puis lancez l'application :

```powershell
flutter pub get
flutter run -d windows
flutter build windows --release
```

### Pont Python pour Windows

Le pont permet à BinConnect Windows de joindre l'ESP32 :

1. Lancez `windows/python/start_bridge.bat`.
2. Écrivez l'adresse IP de l'ESP32.
3. Laissez la fenêtre ouverte.
4. Dans BinConnect, connectez-vous à `127.0.0.1:8088`.

Lancement direct :

```powershell
py -3 windows/python/esp32_bridge.py --esp32 192.168.1.42 --port 8088
```

Le pont utilise uniquement la bibliothèque standard Python.
Aucune commande `pip install` n'est nécessaire.

## Web

La version Web est responsive pour téléphone, tablette,
ordinateur portable et grand écran.

Sur Windows, lancez :

- [distribute/Web/Lancer-Web.bat](distribute/Web/Lancer-Web.bat)

Elle ouvre `http://127.0.0.1:8090`.

Pour construire une nouvelle version Web :

```powershell
flutter build web --release
```

Les fichiers sont écrits dans `build/web/`.
L'ESP32 doit autoriser CORS pour recevoir les requêtes du navigateur.

## Linux

Linux ne peut pas être construit depuis Windows.
Sur une machine Linux, installez les dépendances puis lancez :

```bash
sudo apt update
sudo apt install clang cmake ninja-build pkg-config
sudo apt install libgtk-3-dev libayatana-appindicator3-dev

flutter pub get
flutter build linux --release
chmod +x distribute/Linux/lancer-binconnect.sh
```

## macOS

Une construction macOS nécessite un Mac avec Xcode :

```bash
flutter pub get
flutter run -d macos
flutter build macos --release
chmod +x distribute/macOS/lancer-binconnect.command
```

Le lanceur se trouve ici :

- [distribute/macOS/lancer-binconnect.command](distribute/macOS/lancer-binconnect.command)

## iOS

Une construction iOS nécessite un Mac avec Xcode :

1. Installez Xcode.
2. Ouvrez `ios/Runner.xcworkspace`.
3. Choisissez votre équipe Apple dans les réglages Signing.
4. Lancez sur un simulateur ou un iPhone :

```bash
flutter pub get
flutter run -d ios
flutter build ios --release
```

Le lanceur Xcode se trouve ici :

- [distribute/iOS/ouvrir-binsight.command](distribute/iOS/ouvrir-binsight.command)

## Langages utilisés

- Dart : logique principale.
- Flutter : interface commune à toutes les plateformes.
- Material 3 : composants graphiques.
- HTTP et JSON : échanges avec l'ESP32.
- Kotlin : application Android.
- Swift : applications iOS et macOS.
- C++ : couche Windows native.
- CMake : génération Windows et Linux.
- Python : pont Windows facultatif.
- C++ Arduino : firmware ESP32.
- HTML, JavaScript et WebAssembly : version Web.

## Fichiers importants

- `lib/main.dart` : application et interface.
- `test/widget_test.dart` : tests desktop et mobile.
- `windows/python/esp32_bridge.py` : pont Python Windows.
- `android/app/src/main/AndroidManifest.xml` : autorisations Android.
- `ios/Runner/Info.plist` : autorisations iOS.
- `macos/Runner/*.entitlements` : autorisations réseau macOS.
- `web/index.html` : page Web.
- `build/web/` : version Web compilée.
- `build/app/outputs/flutter-apk/app-release.apk` : APK Android.

## Vérifications

```powershell
flutter analyze
flutter test
flutter build web --release
flutter build apk --release
```
