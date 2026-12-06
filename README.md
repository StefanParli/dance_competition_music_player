# Dance Competition Music Player

Flutter-App zur Musiksteuerung bei Tanzwettbewerben.

## Aktueller Stand

Die App unterstützt die Musikwiedergabe bei Tanztrainings und -wettbewerben.

### Musikbibliothek und Player

- Musikordner auswählen und unterstützte Audiodateien samt Unterordnern
  durchsuchen; die Ordnerstruktur bleibt in der Liste sichtbar.
- Den zuletzt ausgewählten Ordner beim nächsten Start erneut einlesen.
- Titel suchen, auswählen, abspielen, pausieren und stoppen sowie zum vorherigen
  oder nächsten Titel wechseln und innerhalb eines Titels springen.
- Wiedergabeoptionen: nächstes Lied, einzelnes Lied oder aktuelles Lied
  wiederholen; Lautstärke und optionaler Lautstärkeausgleich.
- BPM aus Dateiinformationen lesen oder, wenn möglich, aus dem Audiosignal
  analysieren.

### Ansichten und Einstellungen

- **Player:** Musikbibliothek und Wiedergabesteuerung.
- **Wettkampf:** Timer mit festen oder frei eingegebenen Laufzeiten, einstellbarem
  Lautstärke-Boost und Fade-out. Freie Zeiten lassen sich als `MMSS` oder
  `MM:SS` eingeben.
- **Training:** Wiedergabetempo anpassen und auf Normaltempo zurücksetzen.
- Helles oder dunkles Design, kompakte oder normale Darstellung sowie
  Schriftart und Schriftgröße einstellen.
- TSO-Tempo-Richtwerte für Standard- und Lateintänze anzeigen.

Einstellungen wie Schrift, Design und Lautstärkeausgleich werden gespeichert.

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
- **Android:** Lade die universelle APK herunter. Sie unterstützt alle
  enthaltenen Gerätearchitekturen (`armeabi-v7a`, `arm64-v8a` und `x86_64`),
  ist aber größer als eine architekturspezifische APK.

Android-Release-APKs werden mit einem dauerhaften Release-Schlüssel signiert.
Verwende für alle zukünftigen Releases denselben Schlüssel. Eine bisherige
architekturspezifische Release-APK kann direkt durch die universelle APK
aktualisiert werden, sofern beide mit diesem Schlüssel signiert sind. Bereits
installierte, mit dem Debug-Schlüssel signierte APKs müssen einmalig
deinstalliert werden.

### Android-Signierung einrichten

Die folgenden Schritte sind für die erstmalige Einrichtung der Release-
Signierung gedacht. Wenn die Secrets für dieses Repository bereits eingerichtet
sind, erstelle keinen neuen Keystore: Ein Wechsel des Schlüssels verhindert
Updates über bereits installierte, damit signierte APKs.

1. Erzeuge auf einem vertrauenswürdigen Rechner einen dauerhaften Keystore.
   Sichere ihn an einem privaten Ort und bewahre die Passwörter sicher auf.
   Ohne den Keystore können zukünftige APKs nicht als Update installiert werden.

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
3. Erstelle danach ein neues GitHub-Release. Der Workflow signiert die
   universelle Android-APK mit diesem Keystore und bricht ab, wenn die Secrets
   fehlen. Künftige Releases mit demselben Keystore können über die installierte
   Version installiert werden.

### Ein Release erstellen

Erstelle in GitHub unter **Releases** ein Release mit einem Tag im Format
`vX.Y.Z` (zum Beispiel `v1.2.3`) und veröffentliche es. Dadurch startet die
GitHub-Actions-Pipeline. Sie führt Analyse und Tests aus und erstellt danach
das Linux-Bundle sowie eine universelle Android-APK für `armeabi-v7a`,
`arm64-v8a` und `x86_64`. Nach erfolgreichem Build werden die Dateien
automatisch an das Release angehängt.


