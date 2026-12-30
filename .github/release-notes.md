C64-MOCAP – Bewegung aus Videos auf dem C64 / motion from videos on the C64.

**Neu in 1.5 / New in 1.5**
- Erkennt, wenn nur ein Teil des Körpers zu sehen ist (Oberkörper, bis zur Hüfte, bis zu den Knien). Die Figur bekommt dann keine erfundenen Beine, Füße oder Hände mehr / detects when only part of the body is visible (upper body, down to the hips, down to the knees). The figure no longer gets made-up legs, feet or hands
- Läuft der Körper unten aus dem Bild, schneidet ihn der C64 genauso ab, und die Figur wird größer gezeigt / if the body leaves the picture at the bottom, the C64 cuts it off in the same way, and the figure is shown larger
- Neue Auswahl „Körper“: automatisch, ganz, bis zu den Knien, bis zur Hüfte oder nur Oberkörper. Gilt auch für Bewegungen in Join / new setting "Body": automatic, whole, down to the knees, down to the hips or upper body only. Also applies to motions in Join

**Downloads**
- Windows: `…_Windows_x64_Setup.exe` (Installer) oder/or `…_Windows_x64_Portable.exe` (ohne Installation / no install)
- macOS Apple Silicon (M1 und neuer / and newer): `…_macOS_Apple-Silicon.dmg`
- macOS Intel: `…_macOS_Intel.dmg`
- Linux: `…_Linux_x64.AppImage` (ohne Installation / no install), `…_Linux_x64_App.tar.gz` (entpacken und starten / unpack and run), `…_Linux_x64.deb` (Debian/Ubuntu/Mint) oder/or `…_Linux_x64.rpm` (Fedora)

macOS: Die App hat kein Entwicklerzertifikat. Nach dem Kopieren nach „Programme“ einmal im Terminal / The app has no developer certificate. After copying it to Applications run once:
`xattr -cr /Applications/C64-MOCAP.app`

Windows: Bei SmartScreen „Weitere Informationen“ → „Trotzdem ausführen“ / If SmartScreen appears: “More info” → “Run anyway”. Version 1.0 bitte vorher deinstallieren / please uninstall version 1.0 first.

Linux: braucht WebKitGTK 4.1 / needs WebKitGTK 4.1 (Ubuntu 22.04+, Mint 21+, Debian 12+, Fedora). 

Done by IT-DUMMKOPFEN · MIT License
