# UMLEITUNG
Originales Cyberpunk-Echtzeit-Taktikspiel für Android. Natives Godot-Projekt, kein WebView, kein Server, kein Konto. Spielstand 0.1.3: interner Vertical Slice **Letzte Verbindung**. Nicht für den Verkauf oder öffentliche Store-Einreichung.

## Start
Öffne `game/project.godot` in Godot 4.8 und starte das Projekt. Auf Android startet der Build ab 0.1.3 als **UMLEITUNG Dev** mit der Paket-ID `at.umleitung.playtest.dev`. Der frühere Playtest bleibt dadurch separat installiert; die lokalen Spielstände werden nicht übertragen. Der Dev-Build ist keine Produktions-App. Getestetes Artefaktformat: ARM64, minSdk 24, targetSdk 36, Debug-Signatur. Kein angeschlossenes Android-Gerät war für eine Ausführung verfügbar.

- Tippe auf die Straße, um das Team zu bewegen. Tippe auf ein Porträt, um einzeln zu befehlen. **Sammeln** bringt die vier Agenten zusammen.
- Tavi steht an der Klinik. Komm mit einem Agenten nahe heran und führe sie nach Südwesten zur Abholung.
- Tippe auf das Symbol oder die Beschriftung der Stadtknoten. Die Marktpassage öffnet einen Weg und ändert den Fußgängerstrom. Die Tram blockiert kurz Sichtlinien und Durchgänge. Versuche einmal direkt und einmal mit einem Eingriff zurückzukommen.
- In der Pause kannst du weiter Befehle setzen. Hintergrundwechsel pausiert und speichert den Einsatz. Alle fünf Sekunden wird ein lokaler Missionscheckpoint aktualisiert; nach einem Prozessneustart wird er pausiert wiederhergestellt. Menü, Sieg und Niederlage verwerfen den laufenden Checkpoint. Bestzeit und Toneinstellung werden separat gespeichert.

## Entwickeln
`game/street.gd` hält die Simulation, `checkpoint.gd` die versionierte Speicherung, `board.gd` die Eingabe/Oberfläche, `backdrop.gd` die Stadtgrafik. Die Grafiken sind prozedural gezeichnet, kurze Soundeffekte wurden für dieses Projekt synthetisiert. Vor einer Veröffentlichung Godot-Lizenzhinweise und Drittanbieterhinweise anhand der Release-Distribution vervollständigen.

```sh
godot --headless --editor --path game --import --quit
godot --headless --path game --script res://tests/smoke.gd
godot --headless --path game --script res://tests/checkpoints.gd
godot --headless --path game --script res://tests/checkpoints.gd -- --write-restart
godot --headless --path game --script res://tests/checkpoints.gd -- --read-restart
```

Android-Export benötigt die zu Godot 4.8 passenden Android-Templates, die im Editor hinterlegten SDK/JDK-Pfade und einen lokalen Debugschlüssel. `godot --headless --path game --export-debug "Android Playtest" /absoluter/pfad/spieltest.apk`. Produktionssignierung und ein späteres Release-App-Bundle sind absichtlich nicht enthalten. Keine Schlüssel oder Play-Credentials in Git speichern.

## Stand und nächste Entscheidung
Siehe [Produkt- und Freigabeplan](docs/RELEASE-GATES.md). Der Prototyp enthält nur eine Mission, keine Kaufmaske und keine Abbuchung.
