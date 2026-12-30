# C64-MOCAP – Anleitung

C64-MOCAP erkennt die Bewegung von Personen in einem Video und macht daraus eine Animation für den Commodore 64. Du bekommst ein startfertiges PRG und auf Wunsch den kompletten ACME-Quelltext.

## Schnellstart

1. **Video öffnen** anklicken oder ein Video ins Fenster ziehen.
2. Bei **Personen** die Anzahl wählen (1 bis 3).
3. **Bewegung erkennen** anklicken und warten, bis der Balken durch ist.
4. Rechts läuft die Vorschau. Bei **Figur** zwischen Bones, Bones+, Low Poly, 39 und 31 Polygonen und dem Schatten wählen.
5. **PRG speichern** und die Datei in VICE, auf einem Ultimate 64 oder auf einem echten C64 starten.

## Das passende Video

- Am genauesten klappt es, wenn die Person ganz zu sehen ist, von Kopf bis Fuß.
- Es darf auch nur ein Teil sein: Zeigt das Video nur den Oberkörper oder den Körper bis zu den Knien, bekommt auch die Figur nur diesen Teil. Kopf und Schultern sollten zu sehen sein.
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
| **39 Polygone** (Knopf „39 Poly“) | kantiger Körper aus 39 Flächen, Mann oder Frau | etwas flüssiger als Low Poly |
| **31 Polygone** (Knopf „31 Poly“) | wie 39 Polygone, aber Arme und Beine einfarbig | flüssiger als 39 Polygone |
| **Schatten** | nur der Umriss des Körpers in einer Farbe | das flüssigste Körpermodell |

### Einstellungen

- **Punkte** (Bones): Kopf als großer Kreis oder alle Gelenke klein.
- **Mann/Frau** (alle Körperfiguren): bei mehreren Personen für jede einzeln einstellbar.
- **Körper**: legt fest, wie viel vom Körper die Figur zeigt. Daneben steht, was erkannt wurde.
  - **automatisch**: Was im Video nicht zu sehen ist, fehlt auch der Figur. Stehen die Beine hinter einem Tisch, endet sie an der Hüfte. Läuft der Körper unten aus dem Bild, schneidet der C64 ihn am unteren Rand genauso ab. Das gilt für jeden Abschnitt und jede Person einzeln. Hände, die nie zu sehen sind, fehlen ebenfalls.
  - **ganz**: zeigt immer die ganze Figur, Verdecktes wird geschätzt.
  - **bis zu den Knien**, **bis zur Hüfte**, **nur Oberkörper**: legt den Ausschnitt selbst fest, zum Beispiel wenn die Automatik danebenliegt.
- **Gleicher Level**: Die Füße stehen immer am unteren Bildschirmrand, nur bei Sprüngen hebt die Figur ab. Ohne Haken folgt die Figur der Höhe im Video.
- **Füße flach**: Stehende Füße liegen mit der ganzen Sohle auf. Ausschalten, wenn wirklich auf Zehenspitzen getanzt wird.
- **Kamerazoom ausgleichen** (Bones): hält die Figur gleich groß, wenn die Kamera zoomt.
- **spiegeln**: vertauscht links und rechts.
- **jede 2. Zeile frei**: Die Figur besteht nur noch aus jeder zweiten Bildzeile, wie bei Scanlines auf einem alten Monitor. Dazwischen sieht man den Hintergrund, vor Farbstreifen und Tunnel wirkt die Figur dadurch halb durchsichtig. Bei Low Poly, 39 und 31 Polygonen läuft sie so etwas schneller (etwa 5 bis 15 %, gespiegelt bis 25 %), bei Bones und Bones+ meist etwas langsamer (etwa 10 bis 15 %). In Join gilt die Einstellung für den ganzen Ablauf.
- **halbe Höhe** (alle Körperfiguren): Der C64 rechnet nur halb so viele Zeilen und zeigt jede doppelt. Die Figur bleibt gleich groß, wird aber grober und läuft etwa 15 % schneller. Zusammen mit **jede 2. Zeile frei** ist sie am schnellsten, etwa ein Drittel schneller als normal.
- **Figur verdoppeln**: zeigt dieselbe Figur zweimal nebeneinander, **zweimal gleich** oder **gespiegelt** wie bei einem Partnertanz. Die Figur wird dafür schmal genug gemacht, dass beide passen. Das kostet fast keine Rechenzeit und keinen Speicher, geht aber nur mit einer Person.
- **Größe**: Kleinere Figuren laufen flüssiger.
- **Höhe**: schiebt die Figur nach oben. Ganz links steht sie unten, ganz rechts am oberen Rand. Bei voller Größe ist kaum Platz zum Schieben.
- **Glättung**: mehr Glättung beruhigt zittrige Bewegungen, weniger lässt schnelle Bewegungen knackiger wirken.
- **Flächen** (Low Poly): fein, oder einfacher und dafür flüssiger.
- **Farben**: eine der C64-Farben für Bones und Schatten, sieben Farbstimmungen für die anderen Körperfiguren. **Nacht**, **Dunkelrot** und **Schwarz** sind dunkel und für helle Hintergründe in Join gedacht.

### Bilder je Sekunde

Ungefähre Werte auf einem normalen C64. Musik kostet etwas Tempo.

| Figur | 1 Person | 2 Personen | 3 Personen |
|---|---|---|---|
| Bones | 20 | 10 | 7 |
| Schatten | 10 | 5 | 3 |
| 31 Polygone | 9 | 5 | 3 |
| 39 Polygone | 8 | 4 | 3 |
| Low Poly | 7 | 3 | 2 |

Mit den schnelleren Einstellungen, für eine Person im Hauptfenster und in Join mit Texten und Musik:

| Figur | normal | halbe Höhe | dazu jede 2. Zeile frei |
|---|---|---|---|
| Schatten | 10, Join 8 | 11, Join 9 | 13, Join 10 |
| 31 Polygone | 9, Join 7 | 11, Join 8 | 13, Join 10 |
| 39 Polygone | 8, Join 6 | 9, Join 7 | 11, Join 8 |
| Low Poly | 7, Join 5 | 8, Join 6 | 9, Join 7 |

Fehlen Beine oder Unterkörper, wird die Figur dafür größer gezeigt. Trotz fehlender Teile läuft sie als Low Poly mit 4 bis 7 Bildern je Sekunde, eine kleinere **Größe** macht sie flüssiger.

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
- **ACME-Quelltext speichern**: der komplette Player mit allen Daten, ausführlich kommentiert in der Sprache der App: Aufbau, Speicherplan, Ablauf der Interrupts und Datenformate stehen am Anfang der Datei. Er ergibt genau dasselbe PRG:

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

Mit **Join** oben rechts machst du aus mehreren gespeicherten Bewegungen ein einziges Programm, mit gemeinsamer Musik, Sprite-Texten und Disco-Effekten.

1. Im Hauptfenster eine Bewegung erkennen und **Daten speichern** anklicken. Das für jede gewünschte Bewegung wiederholen, auch aus verschiedenen Videos.
2. **Join** öffnen und mit **Daten laden** die `.mocap`-Dateien holen, gern mehrere auf einmal.
3. Unter **Ablauf** die Reihenfolge festlegen, dann Texte, Figur, Hintergrund und Musik einstellen. Die Vorschau zeigt jede Änderung sofort.
4. Mit **Projekt speichern** den Stand sichern.
5. **PRG speichern** oder **ACME-Quelltext speichern**.

### Dateien laden

| Datei | Wozu | Laden mit |
|---|---|---|
| `.mocap` | eine Bewegung aus dem Hauptfenster | **Daten laden** |
| `.mocapjoin` | ein ganzes Join-Projekt | **Projekt öffnen** |
| `.sid` | die Musik | **SID laden** |
| `.png` | ein eigener Zeichensatz | **Zeichensatz (PNG)** |

Alle vier kannst du auch einfach ins Fenster ziehen.

### Projekt speichern und öffnen

- **Projekt speichern** oben rechts legt alles in eine Arbeitsdatei: die Bewegungen, den Ablauf, alle Einstellungen, die Effekte jedes Eintrags, das SID und den Zeichensatz.
- **Projekt öffnen** holt den ganzen Stand zurück, um weiterzuarbeiten oder Teile zu ändern. Ist der jetzige Ablauf nicht gespeichert, fragt die App vorher nach.
- Die ursprünglichen Daten, das SID und das Bild mit dem Zeichensatz werden dafür nicht mehr gebraucht.
- Aus einem fertigen PRG oder dem ACME-Quelltext lässt sich kein Projekt zurückholen. Speichere deshalb immer auch das Projekt.

### Ablauf

- Jede geladene Datei kommt einmal in den Ablauf. **+ Ablauf** hängt sie noch einmal an, zum Beispiel für einen Refrain. **✕** bei den geladenen Daten entfernt die Bewegung ganz, **✕** im Ablauf nur diesen Eintrag.
- Mit den Pfeilen oder durch Ziehen änderst du die Reihenfolge.
- Die Zahl vor dem **×** gibt an, wie oft die Bewegung hintereinander läuft, höchstens 255-mal.
- Ein Klick auf einen Eintrag springt in der Vorschau dorthin und wählt ihn für eigene Effekte aus. Der Stern **★** zeigt, dass er eigene Effekte hat.
- Am Ende beginnt der Ablauf von vorn. Die Musik läuft dabei durch.
- Wiederholungen kosten fast keinen Speicher, denn jede Bewegung liegt nur einmal auf dem C64.

### Übergänge und Takt

- **Übergang** stellt ein, wie lange die Figur von einer Bewegung in die nächste gleitet, bis 1,5 Sekunden. Das gilt auch für Wiederholungen und für den Sprung vom Ende zurück zum Anfang. Ganz links schaltet die Bewegung hart um. Übergänge kosten fast keinen Speicher.
- Liegen die Posen weit auseinander, wird der Übergang automatisch etwas länger.
- **Bewegung im Takt** sucht in jeder Bewegung die Schläge, meist die tiefsten Punkte beim Wippen, und legt sie auf die Schläge der Musik. Dafür läuft die Bewegung etwas schneller oder langsamer, und die Übergänge werden so lang, dass jede Bewegung passend zum Schlag einsetzt.
- **automatisch** bleibt so nah wie möglich am Tempo des Videos. **eher schneller** und **eher ruhiger** nehmen das nächste passende Tempo darüber oder darunter, **aus** lässt die Bewegung, wie sie ist.
- Die Zeile darunter zeigt das Tempo der Musik und wie schnell jede Bewegung jetzt läuft. „Kein klarer Takt“ heißt: Diese Bewegung behält ihr Tempo und beginnt nur auf dem Schlag.
- Ohne SID gilt der feste Takt aus **Hintergrund**, wenn dort **fest** gewählt ist.

### Texte

- **Oben** pendelt ein kurzer Text zwischen rechts und links und wird an den Seiten langsamer. Mit **breit** passen bis zu 15 Zeichen, sonst bis zu 20. Große Bones-Köpfe und laufende Farben brauchen auch Platz, dann sind es bei drei Personen nur 13 bis 15. Wie viele gerade passen, steht neben dem Feld.
- **Unten** läuft ein Text mit bis zu 3900 Zeichen endlos von rechts nach links.
- Beide Texte erscheinen in Großschrift, schon beim Tippen. Aus ä, ö, ü und ß wird AE, OE, UE und SS.
- Unter **Farbe** wählst du **fest**, **blinken**, **pulsieren** (der Text leuchtet durch einen Verlauf auf und ab) oder **Farben laufen** (der Verlauf wandert von rechts nach links durch die Buchstaben). **Tempo** regelt, wie schnell das geht, **Lauftempo** bewegt den Text selbst.
- Ein Klick auf den Farbbalken öffnet die Auswahl: 13 Farbreihen in 9 Mustern.
- Ein leeres Feld schaltet den Text aus. Beide Texte gelten für den ganzen Ablauf.
- Damit die Texte nichts verdecken, wird die Figur automatisch etwas kleiner.
- Die Texte kosten bei Bones etwa 1 bis 2 Bilder je Sekunde, bei Low Poly fast nichts.

### Eigener Zeichensatz

- **Zeichensatz (PNG)** lädt einen eigenen Zeichensatz für beide Texte, zum Beispiel aus C64 DPainter. Neben dem Knopf siehst du ihn in klein.
- Das Bild braucht 8 × 8 Pixel je Zeichen, ohne Abstand, ab der linken oberen Ecke, zum Beispiel 320 × 200 Pixel mit 40 Zeichen je Reihe.
- Die Reihenfolge ist die des C64: `@ A–Z [ £ ] ↑ ←`, dann Leerzeichen, `! " # …`, Ziffern bis `?`. Das sind 64 Zeichen, weitere werden nicht benutzt.
- Die häufigste Farbe im Bild gilt als Hintergrund, alles andere als Schrift. Mehrfarbige Zeichen werden also einfarbig.
- Fehlt ein Zeichen, springt der eingebaute Zeichensatz ein. **✕** nimmt den eigenen wieder heraus.

### Figur

Figur, Größe, Höhe, Farben und alle anderen Einstellungen wirken wie im Hauptfenster (siehe **Figur** weiter oben) und gelten für den ganzen Ablauf. Du kannst also dieselben Daten als Bones, Bones+, Low Poly, 39 oder 31 Polygone oder als Schatten ausgeben.

Wie viel vom Körper zu sehen ist, bringt jede gespeicherte Bewegung selbst mit: Es gilt, was beim **Daten speichern** unter **Körper** eingestellt war. Zum Ändern im Hauptfenster umstellen und neu speichern. Ganze und halbe Figuren lassen sich mischen. Alle haben dann denselben Maßstab, der Oberkörper ist also nicht größer als bei der ganzen Figur. Sind alle Bewegungen Ausschnitte, wird die Figur größer.

### Andere Figur je Eintrag

Jeder Eintrag im Ablauf kann eine eigene Figur haben, zum Beispiel erst 31 Polygone, dann zwei gespiegelte Strichmännchen, dann ein Schatten im Tunnel:

1. Im Ablauf auf den Eintrag klicken oder ihn im Kasten **Hintergrund** unter **Gilt für** wählen.
2. **Figur**: Bones, Bones+, Low Poly, 39 Poly, 31 Poly oder Schatten. **wie bei 2. Figur** nimmt die Figur des ganzen Ablaufs.
3. **Zeilen**: alle, **jede 2. Zeile frei**, **halbe Höhe** oder beides, nur für diesen Eintrag. Strichmännchen kennen keine halbe Höhe.
4. Farbe, Verdoppeln und Hintergrund gelten wie immer ebenfalls je Eintrag.

Im Ablauf steht die Figur neben dem Namen. Sie gleitet wie gewohnt in die nächste Bewegung und wechselt am Anfang des Übergangs ihr Aussehen.

Gut zu wissen:

- Mischst du Strichmännchen und Körper (oder Bones und Bones+), entstehen die Strichmännchen aus denselben Daten wie der Körper. Jede Bewegung liegt so nur einmal im Speicher, die Strichmännchen haben aber die Proportionen des Körpermodells. **Mann/Frau** wirkt dann auch auf sie.
- Ein gemischter Ablauf braucht etwa 3,5 KB mehr, weil beide Zeichenprogramme im PRG stecken. Es passen dann rund 25 Sekunden weniger Bewegung hinein.
- Strichmännchen laufen in einem gemischten Ablauf mit etwa 12 statt 15 Bildern je Sekunde.
- Der Regenbogen läuft bei Strichmännchen in einem gemischten Ablauf und beim Schatten nicht durch die Figur, sie wechselt im Takt ganz die Farbe.
- Im Farbtunnel nutzen Strichmännchen in einem gemischten Ablauf dieselben acht Farben wie die Körper.

### Hintergrund

Die Effekte lassen sich einzeln zuschalten und fast alle kombinieren. Was gerade nicht zusammenpasst, ist grau und lässt sich nicht anklicken, der Grund steht darunter. Ohne Auswahl bleibt der Hintergrund schwarz.

| Effekt | Was passiert | Tempo |
|---|---|---|
| **Lichtorgel** | drei Balken links, einer je SID-Stimme, rechts gespiegelt | kostet etwa 7 % |
| **Disco-Puls** | der Hintergrund leuchtet im Takt in dunklen Farben auf | etwa 2 % |
| **Fliegende Objekte** | Sterne, Herzen, Disketten oder Discokugel fliegen um die Figur | etwa 10 bis 25 % |
| **Regenbogen-Figur** | Farben laufen durch die Bones-Figur, bei Low Poly wechselt die Farbstimmung im Takt | etwa 7 % |
| **Farbstreifen** | breite Balken wandern hinter der Figur | etwa 12 % |
| **Farbtunnel** | Farben laufen durch einen runden Tunnel, die Figur tanzt davor | etwa 15 % |
| **Moiré-Ringe** | zwei wandernde Ringmuster überlagern sich, die Figur tanzt davor | mehr als die Hälfte |

- **Takt aus der Musik**: Der C64 hört auf die dritte Stimme des SIDs. Spielt sie zu selten oder zu dicht, nimmt die App das gemessene Tempo des Stücks. **fest** stellt das Tempo von Hand ein, von 60 bis 180 Schlägen je Minute. Der Takt gilt für den ganzen Ablauf.
- **Lichtorgel**: Außen steht Stimme 1, dann Stimme 2 und Stimme 3. Jeder Balken folgt der Lautstärke seiner Stimme. Bei wenigen SIDs lassen sich die Stimmen nicht mitlesen, dann hüpfen die Balken zufällig im Takt. Welcher Fall gilt, steht unter dem Takt.
- **Richtung** legt fest, wohin die Farbstreifen wandern: **Mitte → außen**, **außen → Mitte**, **nach oben** oder **nach unten**. Dazu gibt es vier halbe Richtungen, zum Beispiel **Mitte → unten**: Dann bleibt die andere Bildhälfte schwarz.
- Bei Low Poly hat die Regenbogen-Figur feste Farbstimmungen, einen Verlauf wählst du nur bei Bones.
- Vor Farbstreifen und Puls bekommt die Regenbogen-Figur nur helle Farben, damit sie sichtbar bleibt. Die Farbstreifen zeigen genau die Farben des gewählten Verlaufs. Hat ein Streifen dieselbe Farbe wie die Figur, verschwindet sie dort kurz: Dann hilft eine andere Figurfarbe oder ein dunklerer Verlauf.
- Zu sehen sind immer zehn Streifen auf einmal, bei **Mitte → außen** und **außen → Mitte** also fünf Farben. Längere Verläufe wandern nach und nach durch.
- Der Disco-Puls färbt nur den Bereich der Figur, hinter den Texten bleibt es schwarz.
- Alles zusammen kostet fast die Hälfte der Bilder je Sekunde. Zwei oder drei Effekte sehen meist am besten aus.

#### Was sich kombinieren lässt

| Effekt | geht zusammen mit | geht nicht zusammen mit |
|---|---|---|
| **Lichtorgel** | Puls, Regenbogen, Farbstreifen, Objekte | Tunnel und Moiré |
| **Disco-Puls** | Lichtorgel, Regenbogen, Objekte | Farbstreifen, Tunnel und Moiré |
| **Regenbogen-Figur** | Lichtorgel, Puls, Farbstreifen, Objekte | Tunnel und Moiré |
| **Farbstreifen** | Lichtorgel, Regenbogen, Objekte | Puls, Tunnel und Moiré |
| **Farbtunnel, Moiré-Ringe** | Objekte | alle anderen, auch nicht beide gleichzeitig |
| **Fliegende Objekte** | allem, aber immer nur eine Sorte | – |

Texte, Figurfarbe und Verdoppeln passen zu jedem Effekt. In verschiedenen Einträgen des Ablaufs darf alles vorkommen.

#### Fliegende Objekte

- **Was**: Discokugel, Pixelsterne (einzelne Punkte), gefüllte Sterne, Sterne als Umriss, Herzen oder Disketten. Es sind acht Objekte, bei großen Bones-Köpfen und breitem Text etwas weniger.
- **Richtung**: waagerecht, senkrecht, schräg, als **Wirbel** um die Mitte oder **in den Hyperraum** und wieder heraus. Beim Wirbel bestimmst du auch die **Drehung**. Die Discokugel hat ihre eigene feste Bewegung.
- **Tempo**: acht Stufen. Auf den höchsten Stufen springen Objekte in Wirbel und Hyperraum sichtbar.
- **Im Takt**: Herzen werden auf dem Schlag größer und rosa, Sterne und Disketten blitzen weiß auf.
- Die Objekte fliegen hinter der Figur, im Tunnel davor.

#### Farbtunnel und Moiré-Ringe

- Beide füllen den ganzen Bereich zwischen den Texten. **alle Verläufe nacheinander** lässt alle 13 Farbreihen durchlaufen, ohne Haken wählst du einen Verlauf.
- **Richtung** und **Tempo** gelten für die Farben. Die Ringe selbst wandern in ihrem eigenen Tempo.
- Beim Einschalten des Farbtunnels wird die Figur schwarz, damit sie sich abhebt. Du kannst danach jede andere Farbe wählen. Vor den Moiré-Ringen sieht man eine helle Figur meist besser.
- Beide brauchen Platz im Speicher. Kommen bei Low Poly Farbtunnel, Moiré-Ringe und alle Verläufe in einem Ablauf vor, passen je nach Bewegung und SID nur noch etwa 25 bis 55 Sekunden Bewegung hinein. Bei Bones ist es ungefähr doppelt so viel.

#### Farbe der Figur und Verdoppeln

- **Farbe der Figur** (Bones) und **Farben** (Low Poly) gelten für den ganzen Ablauf oder nur für einen Eintrag, je nachdem, was bei **Gilt für** steht. So kann die Figur vor hellen Farbstreifen dunkel sein und danach wieder hell.
- Schwarz sieht man nur vor einem hellen Hintergrund. Die App weist darauf hin.
- **Figur verdoppeln** wirkt wie im Hauptfenster, hier aber auch für einzelne Einträge. Kommt das Verdoppeln irgendwo im Ablauf vor, hat die Figur überall dieselbe, passende Größe.

### Eigene Effekte je Eintrag

Jeder Eintrag im Ablauf kann seinen eigenen Hintergrund haben, zum Beispiel erst nur die Discokugel, dann Farbstreifen, im Refrain den Farbtunnel mit verdoppelter Figur.

1. Einen Eintrag im Ablauf anklicken, oder ihn unter **Hintergrund** bei **Gilt für** auswählen.
2. Effekte, Verläufe, Tempo, Richtung, Figurfarbe und Verdoppeln einstellen. Ab der ersten Änderung hat der Eintrag eigene Effekte und bekommt den Stern **★**.
3. Mit **Gilt für: ganzer Ablauf** kommst du zurück zu den gemeinsamen Effekten.

- Die gemeinsamen Effekte gelten für alle Einträge ohne Stern.
- Umgeschaltet wird, sobald der Übergang zu diesem Eintrag beginnt.
- **zurücksetzen** löscht die eigenen Effekte eines Eintrags.
- Beim Verschieben im Ablauf wandern die Effekte mit.
- Jede weitere Zusammenstellung kostet nur wenige Bytes. Tunnel und Moiré-Ringe brauchen mehr, aber nur einmal.
- Takt, Texte, Art und Größe der Figur und Übergang gelten immer für den ganzen Ablauf.

### Musik und Vorschau

- **SID laden** holt die Musik, bei mehreren Stücken wählst du bei **Song** das richtige. **✕** entfernt sie. Welche SIDs gehen, steht unter **Musik**.
- Mit dem Haken bei **Musik** unter der Vorschau hörst du das SID mit. Es klingt dort vereinfacht und beginnt nach zwei Minuten von vorn, auf dem C64 läuft es ganz normal weiter.
- Der Balken unter der Vorschau springt an jede Stelle des Ablaufs, der Knopf daneben hält an.
- Rechts unten stehen die Dauer, die Bilder je Sekunde und wie viel Platz noch ist.

### Grenzen

| Was | Wie viel |
|---|---|
| geladene Bewegungen | höchstens 24 |
| Einträge im Ablauf | höchstens 64 |
| Wiederholungen je Eintrag | höchstens 255 |
| Personen | 1 bis 3, in allen Dateien gleich viele |
| Bewegung im Speicher | je nach Figur, SID und Effekten einige Minuten, steht unter **Speicher** |

Das kann Join nicht:

- Bewegungen kürzen oder schneiden. Lege im Hauptfenster einen kürzeren Abschnitt fest und speichere die Daten neu.
- Art und Größe der Figur, Texte oder Musik mitten im Ablauf wechseln. Pro Eintrag ändern sich nur die Effekte im Hintergrund, die Farbe der Figur und das Verdoppeln.
- Lichtorgel, Puls, Regenbogen oder Farbstreifen zusammen mit Tunnel oder Moiré-Ringen zeigen (Tabelle unter **Hintergrund**).
- Zwei Sorten fliegender Objekte gleichzeitig zeigen oder eigene Formen dafür laden.
- Zwei oder drei Personen verdoppeln.
- Verschiedene Übergänge je Eintrag einstellen.
- Dateien mit unterschiedlich vielen Personen mischen.
- Kleinbuchstaben und Umlaute in den Texten zeigen.
- Eigene Bilder als Hintergrund laden.
- In Version 1.0 die neuen Effekte zeigen, wenn dort ein Projekt aus dieser Version geöffnet wird. Ältere Projekte lassen sich hier ganz normal öffnen.
- Mehr als ein SID in ein Programm packen.
- Das Ergebnis als Video speichern. Dafür eignet sich die Aufnahme eines Emulators.

## Auf dem C64

- Laden und mit `RUN` starten.
- Feuer am Joystick in Port 2 hält die Figur an und lässt sie weiterlaufen. Die Musik spielt weiter. Tanzt die Figur im Takt, wartet sie nach dem zweiten Druck kurz auf den passenden Schlag und bleibt so auch nach der Pause im Takt.
- Läuft auf PAL und NTSC, auch mit Turbo, zum Beispiel auf dem Ultimate 64.
- Der Speicher von `$0200` bis `$FFFF` ist belegt. Beenden geht nur mit Reset.

## Hilfe bei Problemen

| Problem | Lösung |
|---|---|
| Keine Person erkannt | Rahmen enger um die Person ziehen, auf „genau“ stellen |
| Figur springt oder zappelt | Glättung erhöhen, Abschnitte ohne Schnitte wählen |
| Zwei Personen vermischen sich | Rahmen so setzen, dass sie sich möglichst nicht überlappen |
| Der Figur fehlen Beine, obwohl sie zu sehen sind | unter **Körper** „ganz“ oder „bis zu den Knien“ wählen |
| Figur hat Beine, die im Video fehlen | unter **Körper** „bis zur Hüfte“ oder „nur Oberkörper“ wählen |
| Figur steht auf Zehenspitzen | „Füße flach“ einschalten |
| Figur schwebt oder rutscht | „Gleicher Level“ einschalten |
| Ruckelt auf dem C64 | kleinere Größe, Schatten, 31 Polygone oder Bones, **halbe Höhe**, weniger Personen |
| Figur ist nicht zu sehen | andere Figurfarbe wählen, Schwarz braucht einen hellen Hintergrund |
| Ein Effekt lässt sich nicht anklicken | er passt nicht zu einem anderen, siehe **Was sich kombinieren lässt** |
| Bewegung wirkt im Emulator leicht unruhig | Der C64 zeigt 50 Bilder je Sekunde, viele Monitore 60. Auf einem Monitor mit 50 oder 100 Hz ist es ruhig |
| Video lässt sich unter Linux nicht öffnen | die GStreamer-Pakete für H.264 installieren, z. B. `gstreamer1.0-libav` |
| Kein Emulator gefunden | VICE installieren und PRG-Dateien damit verknüpfen |

Stürzt die App ab, findest du unter **Info** den Knopf **Protokoll zeigen**. Die Datei hilft beim Melden des Fehlers.

## Tag, Nacht und Sprache

Oben rechts stellst du mit **DE** und **EN** die Sprache um, daneben den Tag- oder Nacht-Modus. Beides merkt sich die App. `F1` öffnet diese Anleitung.

## Datenschutz und Rechte

Alles läuft auf deinem Rechner, nichts wird ins Internet geschickt. Verwende bitte nur Videos und SIDs, die du verwenden darfst, vor allem wenn du dein PRG weitergibst: Das SID steckt komplett darin.
