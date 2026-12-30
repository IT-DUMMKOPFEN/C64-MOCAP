<p align="center"><img src="logo.png" width="128" alt="C64-MOCAP"></p>

# C64-MOCAP

**Deutsch** · [English](#english)

C64-MOCAP erkennt die Bewegung von Personen in einem Video und macht daraus eine Animation für den Commodore 64, als Bones-Figur oder als Low-Poly-Figur, auf Wunsch mit SID-Musik. Die App läuft unter Windows, Linux und macOS (Apple Silicon und Intel), auf Deutsch und Englisch.

Version 1.5 · Done by IT-DUMMKOPFEN · MIT-Lizenz

![Die App](docs/app-de.png)

![Join](docs/join-de.png)

![Auf dem C64](docs/c64.png)

Weitere Bilder: [docs/screenshots](docs/screenshots)

## Funktionen
- **Bewegung erkennen** für eine bis drei Personen, mit Abschnitten und Rahmen im Video
- **Figuren:** Bones mit 17 Gelenken, Bones+ ohne Wirbelsäule, schattierter Low-Poly-Körper (Mann/Frau) oder kantiges Modell aus 39 oder 31 Polygonen, dazu ein einfarbiger Schatten
- **Nur was zu sehen ist:** Zeigt das Video nur den Oberkörper oder den Körper bis zu den Knien, bekommt auch die Figur keine erfundenen Beine
- **Gleicher Level:** Die Füße bleiben am Boden, nur Sprünge heben ab
- **SID-Musik:** wird automatisch an eine freie Adresse verschoben und läuft durch, während sich die Animation wiederholt
- **Join:** mehrere gespeicherte Bewegungen mit Reihenfolge und Wiederholungen zu einem Programm verbinden, dazu ein pendelnder Text oben und ein Lauftext unten, die blinken oder Farbverläufe durchlaufen lassen
- **Eigene Figur je Eintrag:** Strichmännchen, Körper und Schatten im selben Programm mischen
- **Weiche Übergänge im Takt:** Die Figur gleitet von einer Bewegung in die nächste, und ihre Schläge fallen auf die Schläge der Musik
- **Eigener Zeichensatz** als PNG, zum Beispiel aus C64 DPainter, und **Arbeitsdatei** zum Weitermachen
- **Hintergrund:** Farbtunnel, Moiré-Ringe, fliegende Sterne, Herzen und Disketten, Lichtorgel mit allen drei SID-Stimmen, Puls, Discokugel, Regenbogen-Figur und Farbstreifen, im Takt des SIDs und für jeden Eintrag im Ablauf eigene Effekte und Figurfarben
- **Scanlines:** auf Wunsch bleibt jede zweite Zeile der Figur frei
- **Halbe Höhe:** gröbere Figur, dafür mehr Bilder je Sekunde
- **Verdoppeln:** eine Person tanzt zweimal nebeneinander, gleich oder gespiegelt
- **Gepackte Bewegung:** auch mehrere Minuten passen in ein PRG
- **Ausgabe:** startfertiges `.prg` und kompletter ACME-Quelltext, ausführlich dokumentiert auf Deutsch oder Englisch
- **Oberfläche:** Deutsch/Englisch, Tag- und Nacht-Modus, Vorschau, Anleitung in der App (`F1`)
- **Offline:** Videos und Musik bleiben auf deinem Rechner

## Anleitung
[Komplette Anleitung](src/manual/de.md), auch in der App unter **Anleitung**.

## Auf dem C64
Normaler C64, PAL oder NTSC, auch mit Turbo. Feuer am Joystick in Port 2 hält die Figur an, die Musik läuft weiter. Danach tanzt die Figur wieder im Takt.

| Bilder je Sekunde (etwa) | 1 Person | 2 Personen | 3 Personen |
|---|---|---|---|
| Bones | 20 | 10 | 7 |
| Schatten | 10 | 5 | 3 |
| 31 Polygone | 9 | 5 | 3 |
| 39 Polygone | 8 | 4 | 3 |
| Low Poly | 7 | 3 | 2 |

Mit „halbe Höhe“ und „jede 2. Zeile frei“ etwa ein Drittel mehr.

## Grenzen
- Nur PSID-Musik für einen SID-Chip, keine Digi-Sounds und keine SIDs mit eigener Interrupt-Steuerung (RSID)
- Verdeckte Arme und Beine werden geschätzt, harte Schnitte stören die Erkennung

## Download
Fertige Versionen gibt es unter **Releases**. Die Apps haben kein Entwicklerzertifikat:
- **macOS:** nach dem Kopieren nach „Programme“ einmal `xattr -cr /Applications/C64-MOCAP.app` im Terminal ausführen
- **Windows:** bei der SmartScreen-Meldung auf „Weitere Informationen“ und „Trotzdem ausführen“ klicken. Version 1.0 bitte vorher deinstallieren
- **Linux:** Die App nutzt WebKitGTK 4.1 (Ubuntu ab 22.04, Mint ab 21, Debian ab 12, aktuelles Fedora)

## Selbst bauen
Voraussetzung: Node.js 22, Rust und die [Pakete für Tauri](https://v2.tauri.app/start/prerequisites/). Für die C64-Player zusätzlich Python 3 und ACME.

```sh
npm install
npm start               # App starten
npm test                # Kern testen (mit ACME auch den Quelltext)
npm run dist            # Pakete für das eigene System bauen
sh c64/build.sh         # C64-Player neu erzeugen
```

## Aufbau
- `src/`: die Oberfläche (`core.js` Umrechnung, `poly.js` Low-Poly-Modelle, `sid.js` SID-Verschieber, `ui.js` Oberfläche, `join.js` Join-Fenster, `data.js` Bewegungsdaten, `font.js` Schrift der Texte, `gradients.js` Farbverläufe, `objects.js` fliegende Objekte und Tunnel, `i18n.js` Texte, `manual/` Anleitung)
- `src-tauri/`: das Programm drumherum mit Tauri (Fenster, Speichern, Pakete)
- `c64/`: die C64-Player in ACME-Assembler. Quelle ist `bones.asm`, die Skripte erzeugen daraus alle Fassungen in `src/c64/`
- `examples/`: Demo-Video und Demo-SID
- `test/`: Tests für Kern und App
- `tools/`: Icons und Zusammenstellen der Oberfläche

---

<a name="english"></a>
# C64-MOCAP (English)

C64-MOCAP detects the motion of people in a video and turns it into an animation for the Commodore 64, as a bones figure or a low-poly figure, with SID music if you like. It runs on Windows, Linux and macOS (Apple Silicon and Intel), in German and English.

Version 1.5 · Done by IT-DUMMKOPFEN · MIT License

![The app](docs/app-en.png)

![Join](docs/join-en.png)

More pictures: [docs/screenshots](docs/screenshots). Short description as a text file: [C64-MOCAP.txt](C64-MOCAP.txt)

## Features
- **Motion detection** for one to three people, with sections and frames in the video
- **Figures:** bones with 17 joints, Bones+ without the spine, a shaded low-poly body (man/woman) or a blocky model with 39 or 31 polygons, plus a one-colour shadow
- **Only what is visible:** if the video shows just the upper body, or the body down to the knees, the figure gets no made-up legs
- **Keep on floor:** the feet stay on the ground, only jumps leave it
- **SID music:** moved to a free address automatically, and it keeps playing while the animation repeats
- **Join:** combine several saved motions with order and repeats into one program, plus a swinging text at the top and a scroller at the bottom that can blink or let colour gradients run through
- **A figure for every entry:** mix stick figures, bodies and shadows in one program
- **Smooth transitions to the beat:** the figure glides from one motion into the next, and its beats fall on the beats of the music
- **Your own character set** as PNG, for example from C64 DPainter, and a **work file** to carry on later
- **Background:** colour tunnel, moiré rings, flying stars, hearts and floppy disks, light organ with all three SID voices, pulse, mirror ball, rainbow figure and colour stripes, to the beat of the SID and with own effects and figure colours for every entry
- **Scanlines:** every second line of the figure can stay blank
- **Half height:** a coarser figure, but more frames per second
- **Doubling:** one person dances twice side by side, the same or mirrored
- **Packed motion:** even several minutes fit into one PRG
- **Output:** ready-to-run `.prg` and complete ACME source code, documented in detail in German or English
- **Interface:** German/English, day and night mode, preview, built-in manual (`F1`)
- **Offline:** videos and music stay on your computer

## Manual
[Complete manual](src/manual/en.md), also in the app under **Manual**.

## On the C64
Standard C64, PAL or NTSC, turbo works too. Fire on the joystick in port 2 pauses the figure, the music keeps playing, and afterwards the figure is back in time. See the table above for the approximate frames per second.

## Limits
- Only PSID music for one SID chip, no digi sounds and no SIDs with their own interrupts (RSID)
- Hidden arms and legs are estimated, and hard cuts disturb the detection

## Download
See **Releases**. The apps have no developer certificate:
- **macOS:** after copying the app to Applications, run `xattr -cr /Applications/C64-MOCAP.app` once in the Terminal
- **Windows:** if SmartScreen appears, click “More info” and “Run anyway”. Please uninstall version 1.0 first
- **Linux:** the app uses WebKitGTK 4.1 (Ubuntu from 22.04, Mint from 21, Debian from 12, current Fedora)

## Build
Requires Node.js 22, Rust and the [packages for Tauri](https://v2.tauri.app/start/prerequisites/). The C64 players also need Python 3 and ACME.

```sh
npm install
npm start
npm test
npm run dist
sh c64/build.sh
```
