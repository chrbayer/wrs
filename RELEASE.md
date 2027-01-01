# Eine neue Version veröffentlichen

Ablauf und Gründe wie bei Fogfront. Ziel ist F-Droid: Es baut die App selbst, vergleicht sie Byte für Byte mit dem GitHub-Release und übernimmt unsere Signatur nur, wenn beides gleich ist. Fast jede Regel hier dient diesem Vergleich.

## Einmalig: der Schlüssel

Im **eigenen Terminal**; `keytool` fragt nach dem neuen Kennwort:

```bash
keytool -genkeypair -keystore ~/keys/wrs-release.jks -alias wrs \
  -keyalg RSA -keysize 4096 -validity 20000 -dname 'CN=Christoph Bayer'
```

Datei und Kennwort **an zwei getrennten Orten sichern**. Ohne sie gibt es keine Updates mehr, weder bei F-Droid noch bei den eigenen APKs: Android nimmt ein Update nur mit demselben Schlüssel an. Beides gehört nie ins Git.

## Nur bauen

```bash
export WRS_KEYSTORE_PATH=~/keys/wrs-release.jks
export WRS_KEYSTORE_PASS="$(systemd-ask-password 'Kennwort:')"
./build_android.sh
```

Die APKs liegen danach in `build/deliver`, eine je Prozessorart; für heutige Handys ist es `arm64-v8a`. Ohne die beiden Variablen wird mit dem Debug-Schlüssel dieses Rechners signiert. Zwischen beiden Arten kann man nicht per Update wechseln, die App muss dazu vorher entfernt werden. Dabei gehen ihre Spielstände verloren.

## Jede Version

1. **Version** in `app/pubspec.yaml` und `app/lib/version.dart` anheben. Der Code hinter dem `+` ist `Major * 10000 + Minor * 100 + Patch`: `0.10.0+1000`. Ein Test prüft das.
2. **Änderungstexte** in `fastlane/metadata/android/<Sprache>/changelogs/`: je Sprache drei Dateien mit gleichem Inhalt, `<Code>1.txt`, `<Code>2.txt` und `<Code>3.txt`, höchstens 500 Zeichen. Der englische Text steht auch am GitHub-Release.
3. **Prüfen**: `./check.sh`. Nach neuen Android-Bibliotheken auch deren Lizenzen, siehe „Lizenzen“ in [frame/README.md](frame/README.md).
4. **Committen, taggen, hochladen**:
   ```bash
   git tag -a v0.10.0 -m "Weltraumschlacht 0.10.0"
   git push origin flutter v0.10.0
   ```
   Danach bis zum Ende von Schritt 5 nichts mehr committen.
5. **Bauen und veröffentlichen**, im eigenen Terminal: Variablen wie oben setzen, dann `./build_android.sh --github`. Das Skript prüft vorher Schlüssel, Flutter-Fassung, Ordner, Arbeitsbaum und Tag und ersetzt nie eine veröffentlichte Datei. Ist etwas schiefgegangen, eine neue Version machen.
6. **Linux und Windows** baut GitHub danach von selbst und hängt beide an das Release (`.github/workflows/desktop.yml`). Nachsehen mit `gh run list`. Zur Probe ohne Release: `gh workflow run desktop.yml`; die Dateien und je ein Bild des gestarteten Spiels liegen dann beim Lauf.
7. **Server**: `server/build_docker.sh --push`, siehe [docs/server.md](docs/server.md). Nötig, wenn sich `protocolVersion` geändert hat oder die Web-Version mitziehen soll.

## Linux und Windows

Für Linux gibt es ein AppImage (eine Datei, ausführbar machen und starten; gepackt von `app/linux/appimage/build.sh`) und dasselbe als `.tar.gz` für Systeme ohne FUSE, für Windows eine `.zip` mit `weltraumschlacht.exe`. Alle sind nicht signiert, deshalb warnt Windows beim ersten Start vor einem unbekannten Herausgeber. Linux braucht GTK 3 und für den Ton GStreamer und ist auf Ubuntu 22.04 gebaut, damit es auch auf älteren Systemen läuft.

## Noch offen bis F-Droid

1. Bilder vom Handy nach `fastlane/metadata/android/<Sprache>/images/phoneScreenshots/`, `1.jpg` und folgende.
2. Ein GitHub-Release mit dem echten Schlüssel.
3. In der Bauanleitung `submodules: true` setzen, das Gerüst in `frame` ist ein Submodul. Bauanleitung und Antrag nach dem Vorbild von `fdroid/` in Fogfront. Sie brauchen den Hash des Tags und den Fingerabdruck des Schlüssels; gebaut wird in `/home/chrbayer/wrs`. F-Droid verlangt sechs Monate öffentliche Entwicklung (das Repository ist es seit dem 1. Januar 2027), mit einer Ausnahme für Autoren, die dort schon eine App pflegen.

## Flutter aktualisieren

`.flutter-version` auf die neue Fassung setzen, alles prüfen und einmal `./build_android.sh` laufen lassen, denn die Tests merken nicht, wenn Gradle zu alt ist.
