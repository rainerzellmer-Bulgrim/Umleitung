# UMLEITUNG
Originales Cyberpunk-Echtzeit-Taktikspiel für Android. Natives Godot-Projekt, kein WebView, kein Server, kein Konto. Spielstand 0.1.6: drei zusammenhängende Spieltestmissionen des ersten Akts **Letzte Verbindung**, **Schichtwechsel** und **Linienbruch**. Nicht für den Verkauf oder öffentliche Store-Einreichung.

## Start
Öffne `game/project.godot` in Godot 4.8 und starte das Projekt. Auf Android startet der Build ab 0.1.3 als **UMLEITUNG Dev** mit der Paket-ID `at.umleitung.playtest.dev`. Der frühere Playtest bleibt dadurch separat installiert; die lokalen Spielstände werden nicht übertragen. Der Dev-Build ist keine Produktions-App. Getestetes Artefaktformat: ARM64, minSdk 24, targetSdk 36, Debug-Signatur. Kein angeschlossenes Android-Gerät war für eine Ausführung verfügbar.

- Tippe auf die Straße, um das Team zu bewegen. Tippe auf ein Porträt, um einzeln zu befehlen. **Sammeln** bringt die vier Agenten zusammen.
- Tavi steht an der Klinik. Komm mit einem Agenten nahe heran und führe sie nach Südwesten zur Abholung.
- Tippe auf das Symbol oder die Beschriftung der Stadtknoten. Die Marktpassage öffnet einen Weg und ändert den Fußgängerstrom. Die Tram blockiert kurz Sichtlinien und Durchgänge. Versuche einmal direkt und einmal mit einem Eingriff zurückzukommen.
- Nach dem ersten Erfolg öffnet sich Mission 02. Im Depot wartet Mara mit der Schichtliste. Die Schichtfreigabe öffnet das Tor, bringt 24 zusätzliche Arbeiter auf die Straße und verlegt die Depotwache. Eine direkte Route ohne Freigabe ist ebenfalls spielbar. Zur Abholung müssen Mara und alle überlebenden Agenten gelangen. Die zuletzt erfolgreich gewählte Schichtentscheidung wird gespeichert.
- Nach Mission 02 ist Linienbruch verfügbar. Je nach letztem Erfolg beginnt der Serviceweg offen oder geschlossen. Halte das Archiv drei Sekunden besetzt, entscheide den Empfänger (öffentlich senden oder an den Rat) und bring alle Überlebenden zur Abholung. Werksruf und Tram verändern das Geschehen; die gewählte Variante und der Empfänger bleiben gespeichert. Die Karten- und Spieltestfassung ist noch kein Verkaufsrelease.
- Nach dem ersten Erfolg in Szene 01 und 02 gibt es je einen Modulplatz. In der Missionsauswahl unter **Module** frei bis zu zwei Implantate ausrüsten: Nika Sprintlink (+20 % Tempo), Ivo Stadtlink (Tram-Abstand 7,5 statt 10 s, solange Ivo lebt), Tessa Rettungsmodul (einmal pro Einsatz automatisch +35 LP für einen nahen lebenden Agenten mit höchstens 55 % LP), Rook Schutzschicht (+35 Start- und Maximal-LP). Wiederholte Siege geben keine weiteren Plätze. Keine Hotbar und keine zusätzlichen Befehle im Einsatz.
- In der Pause kannst du weiter Befehle setzen. Hintergrundwechsel pausiert und speichert den Einsatz. Alle fünf Sekunden wird ein lokaler Missionscheckpoint aktualisiert; nach einem Prozessneustart wird er pausiert wiederhergestellt. Menü, Sieg und Niederlage verwerfen den laufenden Checkpoint. Bestzeiten je Mission, Kampagnenfreischaltung, letzte Schicht- und Finaleentscheidung und Toneinstellung werden separat lokal gespeichert. Alte 0.1.3/0.1.4-Spielstände bleiben kompatibel. Jeder laufende Checkpoint bewahrt die ausgerüsteten Module und die verbrauchte Rettungsladung; das Finale zusätzlich den Startzustand. Profiländerungen gelten erst für einen neuen Einsatz.

## Entwickeln
`game/street.gd` hält die Simulation, `checkpoint.gd` die versionierte Speicherung, `board.gd` die Eingabe/Oberfläche, `backdrop.gd` die Stadtgrafik. Die Grafiken sind prozedural gezeichnet, kurze Soundeffekte wurden für dieses Projekt synthetisiert. Der Lizenzen-Bildschirm liest die Engine- und Drittanbieterhinweise aus dem verwendeten Godot-Build offline. Vor einer Veröffentlichung die vollständige Asset- und Android-Distributionsinventur prüfen.

```sh
godot --headless --editor --path game --import --quit
godot --headless --path game --script res://tests/smoke.gd
godot --headless --path game --script res://tests/checkpoints.gd
godot --headless --path game --script res://tests/checkpoints.gd -- --write-restart
godot --headless --path game --script res://tests/checkpoints.gd -- --read-restart
godot --headless --path game --script res://tests/campaign.gd
godot --headless --path game --script res://tests/campaign.gd -- --write-shift
godot --headless --path game --script res://tests/campaign.gd -- --read-shift
godot --headless --path game --script res://tests/finale.gd
godot --headless --path game --script res://tests/finale.gd -- --write-open
godot --headless --path game --script res://tests/finale.gd -- --read-open
godot --headless --path game --script res://tests/finale.gd -- --write-closed
godot --headless --path game --script res://tests/finale.gd -- --read-closed
godot --headless --path game --script res://tests/modules.gd
godot --headless --path game --script res://tests/modules.gd -- --write-loadout
godot --headless --path game --script res://tests/modules.gd -- --read-loadout
```

Android-Export benötigt die zu Godot 4.8 passenden Android-Templates, die im Editor hinterlegten SDK/JDK-Pfade und einen lokalen Debugschlüssel. `godot --headless --path game --export-debug "Android Playtest" /absoluter/pfad/spieltest.apk`. Produktionssignierung und ein späteres Release-App-Bundle sind absichtlich nicht enthalten. Keine Schlüssel oder Play-Credentials in Git speichern.

## Stand und nächste Entscheidung
Siehe [Produkt- und Freigabeplan](docs/RELEASE-GATES.md). Der Spieltest enthält alle drei geplanten Missionen des ersten Akts, aber noch keine marktreife Kampagnenpräsentation oder weiteren Akte. Keine Kaufmaske und keine Abbuchung.
