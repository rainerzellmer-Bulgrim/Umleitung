# Produkt- und Freigabeplan · UMLEITUNG

## Produkt
Eigenständige Android-Kampagne mit vier operativen Figuren, lesbarer taktischer Draufsicht und einer Stadt, deren Verkehrs- und Versorgungssysteme das Spielfeld verändern. Eine Portion Handlung soll neue Manöver motivieren, nicht Bildschirmzeit gegen Spielzeit tauschen. Querformat, Einzelspieler, offline spielbare Missionen.

- **Kostenloser Akt 1:** Drei Missionen mit einer abgeschlossenen ersten Geschichte. 01 „Letzte Verbindung“ führt Team und Stadtbefehle ein. 02 „Schichtwechsel“ testet einen anderen Zugang und gemeinsame Extraktion. 03 „Linienbruch“ verknüpft zwei Stadteingriffe mit einer Entscheidung, die den Start von Akt 2 verändert. Alle drei sind als spielbare Einsätze im selben Stadtviertel umgesetzt; Feinschliff, reale Gerätetests und weitere Akte fehlen.
- **Freischaltung:** Eine einmalige, nicht verbrauchbare Play-Freischaltung für alle restlichen Akte. Keine Werbung, keine verbrauchbaren Käufe, kein Abo und kein Kaufhinweis mitten im Einsatz. Kaufaufforderung nur am Ende von Akt 1 oder bewusst im Kampagnenmenü, mit sichtbarem Inhalt und Preis. Ein Preis steht noch nicht fest.
- **Bezahlte Akte:** Versprechen erst zeigen, wenn Inhalt vorhanden ist. Kein Vorverkauf einer unvollständigen Kampagne. Nach Prüfung des Lizenzmodells müssen Wiederherstellung auf einem neuen Gerät, ausstehende/abgebrochene Käufe, Rückerstattung und die Nutzung nach einem Offline-Start getestet werden. Akt 1 soll auch dann zugänglich bleiben, wenn Play Billing nicht erreichbar ist.

## Meilensteine, keine Kalender-Versprechen
| Meilenstein | Freigabekriterium |
|---|---|
| A · erster Gerätetest | Natives APK startet auf ARM64-Android; Touch-Trefferflächen und Lesbarkeit auf einem kleineren und auf einem großen Gerät prüfen. Aus Gesprächen mit Erstspielern prüfen, ob sie den Einsatz ohne Erklärung beginnen und aus eigenem Antrieb einen anderen Weg versuchen. |
| B · kostenloser Akt | Alle drei Missionen sind mit Start, Sieg, Niederlage, Rückkehr und Checkpoints vollständig; kein Verlust des abgeschlossenen Fortschritts bei App-Wechsel, Prozessabbruch oder Update. Deutsch und Englisch redigiert, Lesbarkeit und Kontraste überprüft. |
| C · verkaufsfähige Kampagne | Alle angebotenen Akte fertig, Prüfung der Store-Unterlagen, realer Testkauf und Wiederherstellung im Play-Test-Track. Keine bekannten Blocker, Abstürze, Datenverluste, Kauf- oder Fortschrittsfehler. Nicht jede theoretische Fehlerfreiheit ist beweisbar. |
| D · Markttest | Preis und Store-Text am tatsächlich gezeigten Produkt prüfen. Nach sinnvoller Testmenge freiwilliges Feedback zum Wunsch weiterzuspielen erfassen; Produktionsstart nicht mit einem Kaufumsatzversprechen verwechseln. |

## QA, die für ein Handyspiel zählt
- Geräte mit unterschiedlich großen Displays und Leistungsprofilen. Ziel: gleichmäßige 60 FPS auf passender Hardware, stabile 30 FPS als Alternative; unter realer Wärmebelastung messen, nicht aus Desktopwerten ableiten.
- Flugmodus, App-Wechsel, Audio-Unterbrechung, Offline-Nutzung, Unterbrechung direkt vor und nach Checkpoints, Neustart eines Einsatzes und Rückkehr in die Kampagne.
- Regelsimulationen, versehentliche Doppeltipps, gesperrte Pfade, geteilte Truppe, Verlust des letzten Agenten, alle Enden und Versionierung des Speicherformats.
- Android-Freigabe in einem Play-Entwicklerkonto unter Kontrolle des Eigentümers; Upload-/Signierschlüssel nie im Repo. Für neue persönliche Konten kann Google vor Produktionszugriff einen geschlossenen Test mit mindestens zwölf kontinuierlich angemeldeten Testern für 14 Tage verlangen; konkrete Kontovoraussetzungen in Play Console verifizieren.

## Quellen
- Google Play Billing: https://developer.android.com/google/play/billing/lifecycle/one-time
- Play-Ziel-API: https://developer.android.com/google/play/requirements/target-sdk
- Geschlossener Test: https://support.google.com/googleplay/android-developer/answer/14151465
- Android-Export: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html

## 0.1.2 · Missionscheckpoint
- Versionierter lokaler JSON-Checkpoint für Szene 01; speichert Team, laufende Befehle, Tavi, Patrouillen, Verkehrs- und Alarmzustand. Wiederaufnahme startet grundsätzlich pausiert.
- Alle fünf Sekunden und bei App-Pause wird ein vollständiger Snapshot geschrieben. Die bestehende Datei wird erst nach dem Schreiben ersetzt; ein unvollständiges temporäres File wird ignoriert. Unbekannte oder ungültige Formate fallen auf das Briefing zurück.
- Automatisiert geprüft: laufende Mission, Wiederaufnahme in einem neuen Godot-Prozess, alter Snapshot nach unterbrochenem Dateischreibvorgang, beschädigte Daten, Menü, Sieg und Niederlage. CPU-Tests ersetzen weder einen Android-Gerätetest noch eine Prüfung bei Stromverlust.


## 0.1.4 · Schichtwechsel
- Nach einem Erfolg in Szene 01 wird Szene 02 dauerhaft freigeschaltet (auch bei bestehenden Bestzeiten von 0.1.3). Mara und die gesamte überlebende Gruppe müssen den Abholpunkt erreichen.
- Schichtstart öffnet die Depotpassage, lässt 24 weitere Passanten aus dem Depot strömen und verändert den Weg der Depotwache. Ohne Schichtstart bleibt die direkte Route spielbar. Die letzte Abschlussentscheidung wird für spätere Szenen lokal gespeichert.
- Beide Einsätze und beide Schichtvarianten sind per Simulation geprüft, einschließlich des Wiederanlaufs in einem separaten Godot-Prozess. Reale Gerätevalidierung bleibt offen.


## 0.1.5 · Linienbruch
- Beginn: letzter erfolgreicher M02-Entscheid bestimmt Servicepassage, Arbeiterstrom und Depotwache. Beide Wege sind traversierbar. Der neue M03-Checkpoint friert die Ausgangslage ein.
- Ziel: Archiv drei Sekunden halten, Empfänger durch Anlaufen eines der beiden Terminals auswählen, alle Überlebenden zur Abholung bringen. Der Werksruf ändert den Stadtfluss und die Depotpatrouille, ohne die geerbte Torstellung zu ändern. Die Tram bleibt verfügbar.
- M03 wird erst nach M02-Sieg freigeschaltet. Der zuletzt erfolgreich gewählte Empfänger ist für die spätere Kampagne gespeichert. Verlust/Abbruch überschreiben weder M02- noch M03-Erfolg. Kein Kaufdialog.
- Offline-Hinweise für die verwendete Godot-Engine und eingebundene Komponenten über Lizenzen in der Missionsauswahl. Vor Produktion vollständige Inventur der tatsächlich ausgelieferten Android- und Asset-Hinweise; keine Lizenzentscheidung für den Spielcode impliziert.
- Automatisiert: beide Startvarianten, Sieg mit beiden Empfängern, kompatible alte Profile, Zustandswechsel und Neustart in separaten Prozessen. Hardwaretest bleibt offen.


## 0.1.6 · Agentenmodule
- Ein Modulplatz pro erstem Erfolg in Szene 01 und 02, maximal zwei in Akt 1. Keine grindbare Währung; Umbau zwischen Einsätzen ohne Kosten.
- Vier klar lesbare Identitäten und automatische Wirkungen: Scout Nika (Tempo), Netz Ivo (Tram-Takt), Sanität Tessa (eine konditionale Heilung), Schutz Rook (mehr LP). Bestehende Befehle und Stadtmechanik bleiben erhalten.
- Profil und aktiver Einsatz getrennt; Modulwahl, Zusatz-LP, verbrauchte Heilung und letzte Kampagnenentscheidungen kompatibel gespeichert. Kein Modulwechsel mitten im Einsatz.
- Automatisiert: vollständige Einsätze mit verschiedenen Modulwahlen, echte messbare Effekte, kein Farming, Abbruch und Wiederanlauf in separatem Godot-Prozess. Android-Gerätetest und in-hand UI-Validierung bleiben offen.
