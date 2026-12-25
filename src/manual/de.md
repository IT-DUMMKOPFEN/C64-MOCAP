# C64-MOCAP – Anleitung

C64-MOCAP erkennt die Bewegung von Personen in einem Video und macht daraus eine Animation für den Commodore 64. Du bekommst ein startfertiges PRG und auf Wunsch den kompletten ACME-Quelltext.

## Schnellstart

1. **Video öffnen** anklicken oder ein Video ins Fenster ziehen.
2. Bei **Personen** die Anzahl wählen (1 bis 3).
3. **Bewegung erkennen** anklicken und warten, bis der Balken durch ist.
4. Rechts läuft die Vorschau. Bei **Figur** zwischen Bones, Bones+, Low Poly und 39 Polygonen wählen.
5. **PRG speichern** und die Datei in VICE, auf einem Ultimate 64 oder auf einem echten C64 starten.

## Das passende Video

- Am besten klappt es, wenn die Person ganz zu sehen ist, von Kopf bis Fuß.
- Ruhige Kamera, gutes Licht und Kleidung, die sich vom Hintergrund abhebt, helfen sehr.
- Harte Schnitte stören. Wähle lieber mehrere Abschnitte zwischen den Schnitten.
- Verdeckte Arme und Beine werden geschätzt und können kurz springen.
- Gelesen werden MP4, MOV, WebM und MKV mit H.264, VP8, VP9 oder AV1. Lässt sich ein Video nicht öffnen, speichere es als MP4 mit H.264.

## Abschnitte wählen

Unter den beiden Bildern liegt die Zeitleiste. Der farbige Balken ist der Abschnitt, der auf den C64 kommt.

- Den Balken an den Rändern ziehen, um Anfang und Ende zu setzen, oder in der Mitte ziehen, um ihn zu verschieben.
- **Start** und **Ende** lassen sich als Zahl eingeben. **hier** übernimmt die aktuelle Stelle im Video.
- **+ Abschnitt** fügt einen weiteren Abschnitt hinzu. Alle Abschnitte werden auf dem C64 hintereinander gezeigt.
- **Abschnitt löschen** entfernt den gewählten Abschnitt.

## Rahmen und mehrere Personen

Mit einem Rahmen legst du fest, wo im Bild gesucht wird. Ziehe ihn mit der Maus direkt im Video auf.

- Bei **einer Person** ist der Rahmen freiwillig. Er hilft, wenn noch andere Leute im Bild sind.
- Bei **zwei oder drei Personen** braucht jede ihren eigenen Rahmen. **Personen suchen** setzt die Rahmen automatisch, bitte kurz prüfen.
- Unter **Rahmen für** wählst du, welche Person du gerade bearbeitest. Ihre Farbe siehst du auch im Video.
- Der Rahmen muss den ganzen Bereich enthalten, in dem sich die Person bewegt, auch gestreckte Arme und Sprünge.
- **Rahmen für alle** übernimmt die Rahmen in alle Abschnitte, **Rahmen entfernen** löscht den Rahmen der gewählten Person.
- Tauschen Personen die Plätze oder verdecken sie sich, teile die Szene besser in Abschnitte.

## Bewegung erkennen

- **genau** liefert die besten Ergebnisse, **schnell** ist für einen ersten Versuch gut.
- Die Erkennung läuft langsamer als das Video. **Abbrechen** stoppt sie jederzeit.
- Nach einer Änderung an Abschnitten oder Rahmen erkennt **Rest erkennen** nur das, was noch fehlt.
- Alles unter „2. Figur“ kannst du danach frei ändern, ohne neu zu erkennen.

## Figur

| Figur | Aussehen | Tempo |
|---|---|---|
| **Bones** | Knochen und Gelenke, wie bei Motion Capture | am flüssigsten |
| **Bones+** | wie Bones, aber ohne Wirbelsäule: Schultern direkt mit der Hüfte verbunden | wie Bones |
| **Low Poly** | schattierter Körper, Mann oder Frau | ruhig, wenige Bilder je Sekunde |
| **39 Polygone** | kantiger Körper aus 39 Flächen, Mann oder Frau | etwas flüssiger als Low Poly |

### Einstellungen

- **Punkte** (Bones): Kopf als großer Kreis oder alle Gelenke klein.
- **Mann/Frau** (Low Poly): bei mehreren Personen für jede einzeln einstellbar.
- **Gleicher Level**: Die Füße stehen immer am unteren Bildschirmrand, nur bei Sprüngen hebt die Figur ab. Ohne Haken folgt die Figur der Höhe im Video.
- **Füße flach**: Stehende Füße liegen mit der ganzen Sohle auf. Ausschalten, wenn wirklich auf Zehenspitzen getanzt wird.
- **Kamerazoom ausgleichen** (Bones): hält die Figur gleich groß, wenn die Kamera zoomt.
- **spiegeln**: vertauscht links und rechts.
- **Größe**: Kleinere Figuren laufen flüssiger.
- **Höhe**: schiebt die Figur nach oben. Ganz links steht sie unten, ganz rechts am oberen Rand. Bei voller Größe ist kaum Platz zum Schieben.
- **Glättung**: mehr Glättung beruhigt zittrige Bewegungen, weniger lässt schnelle Bewegungen knackiger wirken.
- **Flächen** (Low Poly): fein, oder einfacher und dafür flüssiger.
- **Farben**: eine der C64-Farben für Bones, vier Farbstimmungen für Low Poly.

### Bilder je Sekunde

Ungefähre Werte auf einem normalen C64. Musik kostet etwas Tempo.

| Figur | 1 Person | 2 Personen | 3 Personen |
|---|---|---|---|
| Bones | 20 | 10 | 7 |
| 39 Polygone | 8 | 4 | 3 |
| Low Poly | 6 | 3 | 2 |

Das Tempo der Bewegung stimmt immer, auch wenn weniger Bilder gezeigt werden. Ein C64 mit Turbo zeigt entsprechend mehr Bilder.

## Musik

- **SID laden** anklicken oder eine SID-Datei ins Fenster ziehen.
- Enthält die Datei mehrere Stücke, wählst du bei **Song** das richtige.
- **Anhören** spielt eine vereinfachte Hörprobe. Auf dem C64 klingt es genauer.
- Die App verschiebt das SID selbst an eine freie Adresse und prüft, ob danach dieselben Töne herauskommen.
- Die Musik läuft durch, während die Animation von vorn beginnt.

Nicht möglich sind SIDs mit eigener Interrupt-Steuerung (RSID), Stücke für zwei oder drei SID-Chips, Digi-Sounds und Stücke, die sich weit über den Speicher verteilen. Die App nennt dann den Grund.

## Speichern

- **PRG speichern**: das fertige Programm für den C64.
- **ACME-Quelltext speichern**: der komplette Player mit allen Daten, kommentiert in der Sprache der App. Er ergibt genau dasselbe PRG:

```
acme -f cbm -o tanz.prg tanz.asm
```

- **Daten speichern**: nur die erkannte Bewegung als `.mocap`-Datei für **Join**. Das Video steckt nicht darin, Figur und Größe bleiben offen.
- **Im Emulator starten** erscheint nach dem Speichern und öffnet das PRG mit dem Programm, das auf deinem Rechner für PRG-Dateien eingestellt ist.

### Wie lang darf die Szene sein?

Die Bewegung wird gepackt. Unter **Speicher** steht, für wie viele Minuten der Platz bei diesen Einstellungen etwa reicht. Ist die Szene zu lang, nimmt die App zuerst weniger Posen je Sekunde. Reicht auch das nicht, meldet sie, wie viele Sekunden passen.

- Bones mit einer Person: mehrere Minuten
- Mehrere Personen, Low Poly und große SIDs: entsprechend weniger

## Join: Bewegungen verbinden

Mit **Join** oben rechts machst du aus mehreren gespeicherten Bewegungen ein einziges Programm, mit gemeinsamer Musik und Sprite-Texten.

1. Im Hauptfenster eine Bewegung erkennen und **Daten speichern** anklicken. Das für jede gewünschte Bewegung wiederholen, auch aus verschiedenen Videos.
2. **Join** öffnen und mit **Daten laden** die `.mocap`-Dateien holen, gern mehrere auf einmal.
3. Unter **Ablauf** die Reihenfolge festlegen und die Texte eintragen.
4. **PRG speichern** oder **ACME-Quelltext speichern**.

### Ablauf

- Jede geladene Datei kommt einmal in den Ablauf. **+ Ablauf** hängt sie noch einmal an, zum Beispiel für einen Refrain.
- Mit den Pfeilen oder durch Ziehen änderst du die Reihenfolge.
- Die Zahl vor dem **×** gibt an, wie oft die Bewegung hintereinander läuft.
- Ein Klick auf einen Eintrag springt in der Vorschau dorthin.
- Wiederholungen kosten fast keinen Speicher, denn jede Bewegung liegt nur einmal auf dem C64.
- Alle Dateien müssen gleich viele Personen haben. Figur, Größe und Farben gelten für den ganzen Ablauf.

### Texte

- **Oben** pendelt ein kurzer Text zwischen rechts und links und wird an den Seiten langsamer. Mit **breit** passen bis zu 15 Zeichen, sonst bis zu 20. Bei drei Personen mit großen Bones-Köpfen sind es höchstens 15.
- **Unten** läuft ein beliebig langer Text endlos von rechts nach links.
- Tempo und Farbe lassen sich einzeln einstellen. Ein leeres Feld schaltet den Text aus.
- Damit die Texte nichts verdecken, wird die Figur automatisch etwas kleiner.
- Die Texte kosten bei Bones etwa 1 bis 2 Bilder je Sekunde, bei Low Poly fast nichts.

Mit dem Haken bei **Musik** hörst du das SID in der Vorschau mit.

## Auf dem C64

- Laden und mit `RUN` starten.
- Feuer am Joystick in Port 2 hält die Figur an und lässt sie weiterlaufen. Die Musik spielt weiter.
- Läuft auf PAL und NTSC, auch mit Turbo, zum Beispiel auf dem Ultimate 64.
- Der Speicher von `$0200` bis `$FFFF` ist belegt. Beenden geht nur mit Reset.

## Hilfe bei Problemen

| Problem | Lösung |
|---|---|
| Keine Person erkannt | Rahmen enger um die Person ziehen, auf „genau“ stellen |
| Figur springt oder zappelt | Glättung erhöhen, Abschnitte ohne Schnitte wählen |
| Zwei Personen vermischen sich | Rahmen so setzen, dass sie sich möglichst nicht überlappen |
| Figur steht auf Zehenspitzen | „Füße flach“ einschalten |
| Figur schwebt oder rutscht | „Gleicher Level“ einschalten |
| Ruckelt auf dem C64 | kleinere Größe, 39 Polygone oder Bones, weniger Personen |
| Kein Emulator gefunden | VICE installieren und PRG-Dateien damit verknüpfen |

Stürzt die App ab, findest du unter **Info** den Knopf **Protokoll zeigen**. Die Datei hilft beim Melden des Fehlers.

## Tag, Nacht und Sprache

Oben rechts stellst du mit **DE** und **EN** die Sprache um, daneben den Tag- oder Nacht-Modus. Beides merkt sich die App. `F1` öffnet diese Anleitung.

## Datenschutz und Rechte

Alles läuft auf deinem Rechner, nichts wird ins Internet geschickt. Verwende bitte nur Videos und SIDs, die du verwenden darfst, vor allem wenn du dein PRG weitergibst: Das SID steckt komplett darin.
