# Dance Competition Music Player

Flutter-App zur Musiksteuerung bei Tanzwettbewerben.

## Aktueller Stand

**MVP-03 – Musik abspielen**

- Musikordner auswählen und unterstützte Dateien als Ordnerstruktur anzeigen
- Audiodateien wiedergeben, pausieren und stoppen
- Zum vorherigen oder nächsten Titel navigieren
- Wiedergabemodus wählen: nächster Titel, einzelner Titel oder Titel wiederholen
- Optionalen Lautstärkeausgleich bei der Wiedergabe aktivieren
- Automatisches und manuelles Weiterschalten bleibt im Ordner-Unterbaum des Titels
- Aktuelle Position und Titeldauer anzeigen
- Android-Dateien bei Bedarf vor der Wiedergabe lokal bereitstellen

Timer und automatischer Ablauf gehören zu späteren MVPs.

## Starten

```sh
flutter run
```

### Linux-Audio

Für die Wiedergabe benötigt Linux GStreamer und dessen Audio-Plugins. Auf
CachyOS/Arch installierst du sie mit:

```sh
sudo pacman -S --needed gstreamer gst-libav gst-plugins-base gst-plugins-good
```

## In einem Dev Container entwickeln

Öffne das Projekt in VS Code und führe anschließend den Befehl
**Dev Containers: Reopen in Container** aus. Das Container-Image enthält die
Flutter-SDK sowie die Abhängigkeiten für Linux-Desktop-Builds und Web.
Für Linux-Audio in WSL2 wird der WSLg-PulseAudio-Socket in den Container
eingebunden. Nach Änderungen an der Audio-Konfiguration den Container neu
erstellen (**Dev Containers: Rebuild Container**).

Nach dem Start werden Abhängigkeiten automatisch installiert:

```sh
flutter pub get
flutter run -d linux       # Linux-Desktop
flutter run -d chrome --web-hostname 0.0.0.0 --web-port 8080
```

Android-Builds benötigen zusätzlich eine Android-SDK- und Geräte-/Emulator-Verbindung.

## Releases installieren

Veröffentlichte Builds findest du unter
[GitHub Releases](https://github.com/StefanParli/dance_competition_music_player/releases/latest).

- **Linux x64:** Das `.tar.gz`-Archiv entpacken und
  `dance_competition_music_player/dance_competition_music_player` starten.
  GTK 3 und GStreamer müssen auf dem System installiert sein.
- **Android:** Lade die APK passend zur Gerätearchitektur herunter. Für die
  meisten aktuellen Geräte ist `android-arm64-v8a` die richtige Variante;
  ältere 32-Bit-Geräte benötigen `android-armeabi-v7a`.

Nach dem Hinterlegen eines dauerhaften Release-Schlüssels werden Android-
Release-APKs damit signiert. Damit Android sie als Updates akzeptiert, muss
derselbe Schlüssel für alle zukünftigen Releases verwendet werden. Bereits
installierte, mit dem bisherigen Debug-Schlüssel signierte APKs müssen einmalig
deinstalliert werden.

### Android-Updates vorbereiten

1. Erzeuge auf einem vertrauenswürdigen Rechner einen dauerhaften Keystore.
   Sichere ihn an einem privaten Ort und bewahre Passwort und Alias getrennt
   auf. Verliere den Keystore nicht: Ohne ihn können zukünftige APKs nicht als
   Update installiert werden.

   ```sh
   keytool -genkeypair -v \
     -keystore "$HOME/dance_competition_music_player-release.jks" \
     -storetype JKS \
     -keyalg RSA \
     -keysize 2048 \
     -validity 10000 \
     -alias dance-music-player
   ```

   `keytool` fragt die Passwörter interaktiv ab. Keystore und Passwörter
   niemals ins Repository einchecken.
2. Lege unter **GitHub → Settings → Secrets and variables → Actions** diese
   Repository-Secrets an:
   - `ANDROID_KEYSTORE_BASE64`: Base64-kodierter Inhalt der JKS-Datei
   - `ANDROID_KEYSTORE_PASSWORD`: Keystore-Passwort
   - `ANDROID_KEY_ALIAS`: `dance-music-player`
   - `ANDROID_KEY_PASSWORD`: Passwort des Schlüssels

   Unter Linux kannst du den Base64-Wert ohne Zeilenumbrüche erzeugen mit:

   ```sh
   base64 -w 0 "$HOME/dance_competition_music_player-release.jks"
   ```
3. Erstelle danach ein neues GitHub-Release. Der Workflow signiert die Android-
   APKs mit diesem Keystore und bricht ab, wenn die Secrets fehlen. Künftige
   Releases mit demselben Keystore können über die installierte Version
   installiert werden.

### Ein Release erstellen

Erstelle in GitHub unter **Releases** ein Release mit einem Tag im Format
`vX.Y.Z` (zum Beispiel `v1.2.3`) und veröffentliche es. Dadurch startet die
GitHub-Actions-Pipeline. Sie führt Analyse und Tests aus und erstellt danach
das Linux-Bundle sowie Android-APKs für `armeabi-v7a`, `arm64-v8a` und `x86_64`.
Nach erfolgreichem Build werden die Dateien automatisch an das Release
angehängt.

## Lerninhalte

- `StatelessWidget`, `StatefulWidget` und `setState`
- Responsive Layouts mit `LayoutBuilder`, `Row` und `Column`
- `Future` und `async`/`await` für Ordnerauswahl und Dateisuche
- Streams für Wiedergabestatus, Position und Dauer
- Ressourcen freigeben, wenn ein Widget entfernt wird
- Native Plattform-APIs: Android Storage Access Framework und Linux-Ordnerdialog
- Trennung von UI in `main.dart` und Dateisystemlogik in `music_library.dart`



## TODOS

* Installation: Universalpaket
* Android-Keystore als GitHub Actions Secrets hinterlegen


