# Eine neue Android-Version veröffentlichen

Ablauf wie bei Fogfront, aber ohne F-Droid: Dafür müssten Repository und Lizenz öffentlich sein.

## Einmalig: der Schlüssel

Im **eigenen Terminal**; `keytool` fragt nach dem neuen Kennwort:

```bash
keytool -genkeypair -keystore ~/keys/wrs-release.jks -alias wrs \
  -keyalg RSA -keysize 4096 -validity 20000 -dname 'CN=Christoph Bayer'
```

Datei und Kennwort **an zwei getrennten Orten sichern**. Ohne sie gibt es keine Updates mehr: Android nimmt ein Update nur mit demselben Schlüssel an. Beides gehört nie ins Git.

## Nur bauen

```bash
export WRS_KEYSTORE_PATH=~/keys/wrs-release.jks
export WRS_KEYSTORE_PASS="$(systemd-ask-password 'Kennwort:')"
./build_android.sh
```

Die APKs liegen danach in `build/deliver`, eine je Prozessorart; für heutige Handys ist es `arm64-v8a`. Ohne die beiden Variablen wird mit dem Debug-Schlüssel dieses Rechners signiert. Zwischen beiden Arten kann man nicht per Update wechseln, die App muss dazu vorher entfernt werden. Dabei gehen ihre Spielstände verloren.

## Jede Version

1. **Version** in `app/pubspec.yaml` und `app/lib/version.dart` anheben. Der Code hinter dem `+` ist `Major * 10000 + Minor * 100 + Patch`: `0.10.0+1000`. Ein Test prüft das.
2. **Prüfen**: `./check.sh`
3. **Committen, taggen, hochladen**. Der Text des Tags wird der Text des Releases:
   ```bash
   git tag -a v0.10.0 -m "Weltraumschlacht 0.10.0" -m "Was neu ist"
   git push origin flutter v0.10.0
   ```
   Danach bis zum Ende von Schritt 4 nichts mehr committen.
4. **Bauen und veröffentlichen**, im eigenen Terminal: Variablen wie oben setzen, dann `./build_android.sh --github`. Das Skript prüft vorher Schlüssel, Flutter-Fassung, Arbeitsbaum und Tag und ersetzt nie eine veröffentlichte Datei. Ist etwas schiefgegangen, eine neue Version machen.
5. **Server**: `server/build_docker.sh --push`, siehe [docs/server.md](docs/server.md). Nötig, wenn sich `protocolVersion` geändert hat oder die Web-Version mitziehen soll.

Solange das Repository privat ist, können nur Berechtigte das Release herunterladen.

## Flutter aktualisieren

`.flutter-version` auf die neue Fassung setzen, alles prüfen und einmal `./build_android.sh` laufen lassen, denn die Tests merken nicht, wenn Gradle zu alt ist.
