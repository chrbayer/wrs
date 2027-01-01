# Aufnahme bei F-Droid

`de.criby.weltraumschlacht.yml` ist die Bauanleitung für den Merge Request. Nach der Aufnahme pflegt F-Droid sie selbst. Wie eine Version entsteht, steht in [RELEASE.md](../RELEASE.md). Namen, Texte, Bilder und Änderungen liest F-Droid aus `fastlane/`.

## Einreichen

1. Das GitHub-Release muss es geben, gebaut mit `build_android.sh --github`.
2. In der Anleitung prüfen: Version, die drei Codes, `commit` (voller Hash des Tags) und `AllowedAPKSigningKeys` (Fingerabdruck des Schlüssels, klein geschrieben, ohne Doppelpunkte).
3. In der Abspaltung von [fdroiddata](https://gitlab.com/fdroid/fdroiddata) einen Zweig `de.criby.weltraumschlacht` anlegen, die Datei nach `metadata/` kopieren und den Merge Request „New app: Weltraumschlacht“ öffnen.

Verlangt werden sechs Monate öffentliche Entwicklung. Die Richtlinie nennt eine Ausnahme für Autoren, die schon eine App bei F-Droid pflegen; sie muss im Antrag ausdrücklich stehen, und die Prüfer entscheiden darüber. Der Text muss F-Droids Vorlage folgen.

Das gemeinsame Gerüst in `frame` ist ein Submodul, deshalb steht in jedem Eintrag `submodules: true`. `rm: docs/sim-runs` lässt Protokolle des alten Godot-Spiels weg: Darin liegen gepackte Archive, die F-Droids Prüfer ablehnt.

Vor dem Einreichen `fdroid rewritemeta` mit `ruamel.yaml` 0.18.10 laufen lassen, wie in F-Droids Pipeline. Andere Versionen brechen lange Zeilen anders um, und die Pipeline schlägt fehl.

Der Text dafür steht in [MERGE_REQUEST.md](MERGE_REQUEST.md). Offen angesprochen werden dort:

- Die Titelmusik ist mit Stable Audio 3 Medium erzeugt.
- Das Programm ist mit Hilfe einer KI entstanden.
- Der Server für Online-Partien ist frei (AGPL-3.0) und in der App austauschbar. Benachrichtigungen laufen über UnifiedPush, ohne Google.

## Warum die Anleitung den Ordner verschiebt

Absolute Pfade landen im kompilierten Programm. Unser Release entsteht in `/home/chrbayer/wrs`, also baut F-Droid dort auch. **Deshalb `fdroid build -l` nie direkt auf dem eigenen Rechner aufrufen**, es würde in den echten Projektordner schreiben, sondern nur in einem Container.
