# Dance Competition Music Player

Flutter-App zur Musiksteuerung bei Tanzwettbewerben.

## Aktueller Stand

**MVP-03 – Musik abspielen**

- Musikordner auswählen und unterstützte Dateien als Ordnerstruktur anzeigen
- Audiodateien wiedergeben, pausieren und stoppen
- Zum vorherigen oder nächsten Titel navigieren
- Wiedergabemodus wählen: nächster Titel, einzelner Titel oder Titel wiederholen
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

## Lerninhalte

- `StatelessWidget`, `StatefulWidget` und `setState`
- Responsive Layouts mit `LayoutBuilder`, `Row` und `Column`
- `Future` und `async`/`await` für Ordnerauswahl und Dateisuche
- Streams für Wiedergabestatus, Position und Dauer
- Ressourcen freigeben, wenn ein Widget entfernt wird
- Native Plattform-APIs: Android Storage Access Framework und Linux-Ordnerdialog
- Trennung von UI in `main.dart` und Dateisystemlogik in `music_library.dart`
