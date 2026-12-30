# C64-MOCAP – Manual

C64-MOCAP detects the motion of people in a video and turns it into an animation for the Commodore 64. You get a ready-to-run PRG and, if you like, the complete ACME source code.

## Quick start

1. Click **Open video** or drop a video into the window.
2. Choose the number of **People** (1 to 3).
3. Click **Detect motion** and wait until the bar is full.
4. The preview plays on the right. Under **Figure** choose between Bones, Bones+, Low Poly, 39 and 31 polygons and the shadow.
5. Click **Save PRG** and start the file in VICE, on an Ultimate 64 or on a real C64.

## Choosing a video

- It is most accurate when the whole person is visible, from head to toe.
- A part is fine too: if the video only shows the upper body, or the body down to the knees, the figure gets only that part as well. Head and shoulders should be visible.
- A steady camera, good light and clothes that stand out from the background help a lot.
- Hard cuts get in the way. It is better to choose several sections between the cuts.
- Hidden arms and legs are estimated and may jump for a moment.
- MP4, MOV, WebM and MKV with H.264, VP8, VP9 or AV1 can be read. If a video does not open, save it as MP4 with H.264.

## Choosing sections

The timeline is below the two pictures. The coloured bar is the section that goes to the C64.

- Drag the ends of the bar to set start and end, or drag the middle to move it.
- **Start** and **End** can be typed in as numbers. **here** uses the current position in the video.
- **+ Section** adds another section. All sections are shown one after the other on the C64.
- **Delete section** removes the selected section.

## Frames and several people

A frame tells the app where in the picture to look. Drag it with the mouse right in the video.

- With **one person** the frame is optional. It helps when other people are in the picture.
- With **two or three people** each one needs a frame. **Find people** sets the frames automatically, please check them.
- **Frame for** selects the person you are working on. The same colour is used in the video.
- The frame must contain the whole area the person moves in, including stretched arms and jumps.
- **Frame for all** uses the frames in all sections, **Remove frame** deletes the frame of the selected person.
- If people swap places or cover each other, it is better to split the scene into sections.

## Detecting motion

- **accurate** gives the best results, **fast** is good for a first try.
- Detection is slower than the video. **Cancel** stops it at any time.
- After changing sections or frames, **Detect the rest** only processes what is still missing.
- Everything under “2. Figure” can be changed afterwards without detecting again.

## Figure

| Figure | Look | Speed |
|---|---|---|
| **Bones** | bones and joints, as in motion capture | the smoothest |
| **Bones+** | like Bones, but without the spine: shoulders connected directly to the hips | like Bones |
| **Low Poly** | shaded body, man or woman | calm, few frames per second |
| **39 polygons** (button “39 poly”) | blocky body with 39 faces, man or woman | a little smoother than Low Poly |
| **31 polygons** (button “31 poly”) | like 39 polygons, but arms and legs in one colour | smoother than 39 polygons |
| **Shadow** | only the outline of the body in one colour | the smoothest body model |

### Settings

- **Joints** (Bones): the head as a large circle, or all joints small.
- **Man/Woman** (all body figures): can be set for each person.
- **Body**: sets how much of the body the figure shows. What was detected is shown next to it.
  - **automatic**: whatever the video does not show is missing from the figure too. If the legs are behind a desk, the figure ends at the hips. If the body leaves the picture at the bottom, the C64 cuts it off at the lower edge in the same way. This applies to each section and each person separately. Hands that are never visible are left out as well.
  - **whole**: always shows the whole figure, hidden parts are estimated.
  - **down to the knees**, **down to the hips**, **upper body only**: set the part yourself, for example when the automatic choice is wrong.
- **Keep on floor**: the feet always stand at the bottom of the screen, and the figure only leaves the floor when it jumps. Without the tick the figure follows the height in the video.
- **Flat feet**: standing feet rest on the whole sole. Switch it off if the dancer really is on tiptoe.
- **Even out camera zoom** (Bones): keeps the figure the same size when the camera zooms.
- **mirror**: swaps left and right.
- **every 2nd line blank**: the figure only uses every other screen line, like scanlines on an old monitor. The background shows in between, so in front of colour stripes and the tunnel the figure looks half transparent. Low Poly, 39 and 31 polygons run a little faster this way (about 5 to 15 %, mirrored up to 25 %), Bones and Bones+ usually a little slower (about 10 to 15 %). In Join the setting applies to the whole sequence.
- **half height** (all body figures): the C64 calculates only half as many rows and shows each one twice. The figure keeps its size but gets coarser and runs about 15 % faster. Together with **every 2nd line blank** it is fastest, about a third faster than normal.
- **Double the figure**: shows the same figure twice side by side, **twice the same** or **mirrored** as in a partner dance. The figure is made narrow enough for both to fit. This costs almost no computing time and no memory, but only works with one person.
- **Size**: smaller figures run more smoothly.
- **Height**: moves the figure up. At the far left it stands at the bottom, at the far right it touches the top. At full size there is hardly any room to move.
- **Smoothing**: more smoothing calms jittery motion, less makes fast moves look crisper.
- **Faces** (Low Poly): fine, or simpler and therefore smoother.
- **Colours**: one of the C64 colours for Bones and the shadow, seven colour schemes for the other body figures. **Night**, **Dark red** and **Black** are dark and meant for bright backgrounds in Join.

### Frames per second

Approximate values on a standard C64. Music costs a little speed.

| Figure | 1 person | 2 people | 3 people |
|---|---|---|---|
| Bones | 20 | 10 | 7 |
| Shadow | 10 | 5 | 3 |
| 31 polygons | 9 | 5 | 3 |
| 39 polygons | 8 | 4 | 3 |
| Low Poly | 7 | 3 | 2 |

With the faster settings, for one person in the main window and in Join with texts and music:

| Figure | normal | half height | plus every 2nd line blank |
|---|---|---|---|
| Shadow | 10, Join 8 | 11, Join 9 | 13, Join 10 |
| 31 polygons | 9, Join 7 | 11, Join 8 | 13, Join 10 |
| 39 polygons | 8, Join 6 | 9, Join 7 | 11, Join 8 |
| Low Poly | 7, Join 5 | 8, Join 6 | 9, Join 7 |

If legs or the lower body are missing, the figure is shown larger instead. As Low Poly it then runs at 4 to 7 frames per second, a smaller **size** makes it smoother.

The tempo of the motion is always right, even when fewer frames are shown. A C64 with turbo shows more frames accordingly.

## Music

- Click **Load SID** or drop a SID file into the window.
- If the file contains several tunes, choose the right one under **Song**.
- **Listen** plays a simplified preview. It sounds more accurate on the C64.
- The app moves the SID to a free address by itself and checks that the same notes come out afterwards.
- The music keeps playing while the animation starts over.

SIDs with their own interrupts (RSID), tunes for two or three SID chips, digi sounds and tunes spread far across the memory are not possible. The app then tells you the reason.

## Saving

- **Save PRG**: the finished program for the C64.
- **Save ACME source**: the complete player with all data, commented in detail in the language of the app: structure, memory map, order of the interrupts and data formats are explained at the beginning of the file. It produces exactly the same PRG:

```
acme -f cbm -o dance.prg dance.asm
```

- **Save data**: only the detected motion as a `.mocap` file for **Join**. It does not contain the video, and figure and size stay open.
- **Start in emulator** appears after saving and opens the PRG with the program your computer uses for PRG files.

### How long can the scene be?

The motion is packed. **Memory** shows roughly how many minutes fit with these settings. If the scene is too long, the app first uses fewer poses per second. If that is not enough, it tells you how many seconds fit.

- Bones with one person: several minutes
- Several people, Low Poly and large SIDs: less accordingly

## Join: combining motions

**Join** at the top right turns several saved motions into one single program, with shared music, sprite texts and disco effects.

1. Detect a motion in the main window and click **Save data**. Repeat this for every motion you want, from different videos if you like.
2. Open **Join** and fetch the `.mocap` files with **Load data**, several at once if you like.
3. Set the order under **Sequence**, then set texts, figure, background and music. The preview shows every change at once.
4. Keep your work with **Save project**.
5. **Save PRG** or **Save ACME source**.

### Loading files

| File | What for | Load it with |
|---|---|---|
| `.mocap` | one motion from the main window | **Load data** |
| `.mocapjoin` | a whole Join project | **Open project** |
| `.sid` | the music | **Load SID** |
| `.png` | your own character set | **Character set (PNG)** |

You can also simply drag any of the four into the window.

### Saving and opening a project

- **Save project** at the top right puts everything into one work file: the motions, the sequence, all settings, the effects of every entry, the SID and the character set.
- **Open project** brings everything back so that you can carry on or change parts. If the current sequence is not saved, the app asks first.
- The original data, the SID and the picture with the character set are no longer needed for this.
- A project cannot be recovered from a finished PRG or from the ACME source. So always save the project as well.

### Sequence

- Every loaded file enters the sequence once. **+ Sequence** appends it again, for a chorus for example. **✕** in the loaded data removes the motion completely, **✕** in the sequence only removes that entry.
- Change the order with the arrows or by dragging.
- The number before the **×** says how many times in a row the motion runs, up to 255 times.
- Clicking an entry jumps there in the preview and selects it for its own effects. The star **★** shows that it has its own effects.
- At the end the sequence starts again. The music keeps playing.
- Repeats take almost no memory, because every motion is stored only once on the C64.

### Transitions and beat

- **Transition** sets how long the figure glides from one motion into the next, up to 1.5 seconds. This also applies to repeats and to the step from the end back to the start. On the far left the motion switches with a hard cut. Transitions take almost no memory.
- If the poses are far apart, the transition automatically becomes a little longer.
- **Motion to the beat** finds the beats in each motion, usually the lowest points while bouncing, and puts them on the beats of the music. For this the motion runs a little faster or slower, and the transitions are timed so that every motion starts in time with the beat.
- **automatic** stays as close as possible to the speed of the video. **rather faster** and **rather calmer** take the next matching speed above or below it, **off** leaves the motion as it is.
- The line below shows the tempo of the music and how fast each motion now runs. “No clear beat” means that this motion keeps its speed and only starts on the beat.
- Without a SID the fixed beat from **Background** is used if **fixed** is chosen there.

### Texts

- At the **top** a short text swings between right and left and slows down at the sides. With **wide** up to 15 characters fit, otherwise up to 20. Large Bones heads and running colours need room too, so with three people only 13 to 15 fit. The number that fits right now is shown next to the field.
- At the **bottom** a text of up to 3900 characters runs endlessly from right to left.
- Both texts appear in capitals, already while typing. The German ä, ö, ü and ß become AE, OE, UE and SS.
- Under **Colour** choose **solid**, **blink**, **pulse** (the text glows up and down through a gradient) or **running colours** (the gradient moves through the letters from right to left). **Speed** sets how fast this happens, **Movement** moves the text itself.
- Clicking the colour bar opens the selection: 13 sets of colours in 9 patterns.
- An empty field switches the text off. Both texts apply to the whole sequence.
- The figure automatically becomes a little smaller so that the texts cover nothing.
- The texts cost about 1 to 2 frames per second with Bones, and almost nothing with Low Poly.

### Your own character set

- **Character set (PNG)** loads your own character set for both texts, for example from C64 DPainter. A small view of it appears next to the button.
- The picture needs 8 × 8 pixels per character, without gaps, from the top left corner, for example 320 × 200 pixels with 40 characters per row.
- The order is that of the C64: `@ A–Z [ £ ] ↑ ←`, then space, `! " # …`, digits up to `?`. That makes 64 characters, any others are not used.
- The most common colour in the picture counts as background, everything else as lettering. Multicolour characters therefore become single-coloured.
- If a character is missing, the built-in set steps in. **✕** removes your own set again.

### Figure

Figure, size, height, colours and all other settings work as in the main window (see **Figure** above) and apply to the whole sequence. So you can output the same data as Bones, Bones+, Low Poly, 39 or 31 polygons or as a shadow.

How much of the body is visible comes with each saved motion: what counts is the **Body** setting at the time of **Save data**. To change it, switch it in the main window and save again. Whole figures and parts can be mixed. They then share the same scale, so an upper body is no larger than that of the whole figure. If all motions show only parts, the figure gets larger.

### A different figure for each entry

Every entry in the sequence can have its own figure, for example first 31 polygons, then two mirrored stick figures, then a shadow in the tunnel:

1. Click the entry in the sequence, or choose it in the **Background** box under **Applies to**.
2. **Figure**: Bones, Bones+, Low Poly, 39 poly, 31 poly or Shadow. **as in 2. Figure** uses the figure of the whole sequence.
3. **Lines**: all, **every 2nd line blank**, **half height** or both, for this entry only. Stick figures have no half height.
4. Colour, doubling and background can also be set for each entry, as before.

The sequence shows the figure next to the name. As usual it glides into the next motion, and it changes its look at the start of the transition.

Good to know:

- If you mix stick figures and bodies (or Bones and Bones+), the stick figures are made from the same data as the body. So each motion is stored only once, but the stick figures have the proportions of the body model. **Man/Woman** then affects them too.
- A mixed sequence needs about 3.5 KB more because both drawing programs are in the PRG. About 25 seconds less motion fits in.
- In a mixed sequence stick figures run at about 12 instead of 15 frames per second.
- With stick figures in a mixed sequence and with the shadow, the rainbow does not run through the figure, the whole figure changes its colour to the beat.
- In the colour tunnel, stick figures in a mixed sequence use the same eight colours as the bodies.

### Background

The effects can be switched on one by one, and almost all of them can be combined. Whatever does not go together at the moment is greyed out and cannot be clicked, and the reason is shown below. With nothing selected the background stays black.

| Effect | What happens | Speed |
|---|---|---|
| **Light organ** | three bars on the left, one per SID voice, mirrored on the right | costs about 7 % |
| **Disco pulse** | the background lights up in dark colours to the beat | about 2 % |
| **Flying objects** | stars, hearts, floppy disks or a mirror ball fly around the figure | about 10 to 25 % |
| **Rainbow figure** | colours run through the bones figure; low poly changes its colour mood to the beat | about 7 % |
| **Colour stripes** | wide bars move behind the figure | about 12 % |
| **Colour tunnel** | colours run through a round tunnel, the figure dances in front of it | about 15 % |
| **Moiré rings** | two moving ring patterns overlap, the figure dances in front of them | more than half |

- **Beat from the music**: the C64 listens to the third voice of the SID. If it plays too rarely or too densely, the app uses the measured tempo of the tune. **fixed** sets the tempo by hand, from 60 to 180 beats per minute. The beat applies to the whole sequence.
- **Light organ**: voice 1 is on the outside, followed by voice 2 and voice 3. Each bar follows the volume of its voice. With a few SIDs the voices cannot be read, and then the bars jump at random to the beat. The line below the beat tells you which case applies.
- **Direction** sets where the colour stripes move: **middle → outside**, **outside → middle**, **upwards** or **downwards**. There are also four half directions, for example **middle → bottom**: the other half of the picture then stays black.
- With Low Poly the rainbow figure has fixed colour moods. You choose a gradient only with Bones.
- In front of colour stripes and pulse the rainbow figure only gets bright colours so that it stays visible. The colour stripes show exactly the colours of the chosen gradient. If a stripe has the same colour as the figure, the figure briefly disappears there: choose another figure colour or a darker gradient.
- Ten stripes are visible at a time, so with **middle → outside** and **outside → middle** that makes five colours. Longer gradients move through bit by bit.
- The disco pulse only colours the area of the figure, it stays black behind the texts.
- Everything together costs almost half of the frames per second. Two or three effects usually look best.

#### What can be combined

| Effect | goes with | does not go with |
|---|---|---|
| **Light organ** | pulse, rainbow, colour stripes, objects | tunnel and moiré |
| **Disco pulse** | light organ, rainbow, objects | colour stripes, tunnel and moiré |
| **Rainbow figure** | light organ, pulse, colour stripes, objects | tunnel and moiré |
| **Colour stripes** | light organ, rainbow, objects | pulse, tunnel and moiré |
| **Colour tunnel, moiré rings** | objects | all others, and not both at once |
| **Flying objects** | everything, but only one kind at a time | – |

Texts, figure colour and doubling go with every effect. Different entries of the sequence may use anything.

#### Flying objects

- **What**: mirror ball, pixel stars (single dots), filled stars, outlined stars, hearts or floppy disks. There are eight objects, a few less with large Bones heads and wide text.
- **Direction**: horizontal, vertical, diagonal, as a **whirl** around the middle or **into hyperspace** and back out. For the whirl you also set the **Rotation**. The mirror ball has its own fixed movement.
- **Speed**: eight steps. On the highest steps objects in whirl and hyperspace visibly jump.
- **To the beat**: hearts grow and turn pink on the beat, stars and floppy disks flash white.
- The objects fly behind the figure, in the tunnel in front of it.

#### Colour tunnel and moiré rings

- Both fill the whole area between the texts. **all gradients in turn** runs through all 13 sets of colours, without the tick you choose one gradient.
- **Direction** and **Speed** apply to the colours. The rings themselves move at their own speed.
- When you switch on the colour tunnel the figure turns black so that it stands out. You can choose any other colour afterwards. In front of the moiré rings a bright figure is usually easier to see.
- Both need room in memory. If a Low Poly sequence uses the colour tunnel, the moiré rings and all gradients, only about 25 to 55 seconds of motion still fit, depending on the motion and the SID. With Bones it is about twice as much.

#### Figure colour and doubling

- **Figure colour** (Bones) and **Colours** (Low Poly) apply to the whole sequence or to one entry only, depending on what is set at **Applies to**. So the figure can be dark in front of bright colour stripes and bright again afterwards.
- Black is only visible in front of a bright background. The app points this out.
- **Double the figure** works as in the main window, but here for single entries too. If doubling appears anywhere in the sequence, the figure has the same, fitting size everywhere.

### Own effects for each entry

Every entry in the sequence can have its own background, for example only the mirror ball first, then colour stripes, and the colour tunnel with a doubled figure in the chorus.

1. Click an entry in the sequence, or choose it under **Background** at **Applies to**.
2. Set effects, gradients, speed, direction, figure colour and doubling. From the first change on the entry has its own effects and gets the star **★**.
3. **Applies to: whole sequence** takes you back to the shared effects.

- The shared effects apply to all entries without a star.
- The effects switch as soon as the transition to that entry begins.
- **reset** deletes the effects of an entry.
- When you move an entry in the sequence, its effects move with it.
- Every further combination takes only a few bytes. Tunnel and moiré rings need more, but only once.
- Beat, texts, kind and size of the figure and transition always apply to the whole sequence.

### Music and preview

- **Load SID** fetches the music. If the file holds several tunes, choose the right one at **Song**. **✕** removes it. See **Music** for which SIDs work.
- Tick **Music** below the preview to hear the SID along with it. It sounds simplified there and starts again after two minutes, while on the C64 it simply plays on.
- The bar below the preview jumps to any point of the sequence, the button next to it pauses.
- At the bottom right you see the length, the frames per second and how much room is left.

### Limits

| What | How much |
|---|---|
| loaded motions | up to 24 |
| entries in the sequence | up to 64 |
| repeats per entry | up to 255 |
| people | 1 to 3, the same number in all files |
| motion in memory | a few minutes depending on figure, SID and effects, shown under **Memory** |

What Join cannot do:

- Shorten or cut motions. Set a shorter section in the main window and save the data again.
- Change the kind and size of the figure, texts or music in the middle of the sequence. Only the background effects, the figure colour and the doubling can be set per entry.
- Show light organ, pulse, rainbow or colour stripes together with tunnel or moiré rings (table under **Background**).
- Show two kinds of flying objects at once or load your own shapes for them.
- Double two or three people.
- Set different transitions for each entry.
- Mix files with different numbers of people.
- Show lower-case letters and umlauts in the texts.
- Load your own pictures as background.
- Show the new effects in version 1.0 when a project from this version is opened there. Older projects open here as usual.
- Put more than one SID into a program.
- Save the result as a video. Use the recording function of an emulator for that.

## On the C64

- Load it and start it with `RUN`.
- Fire on the joystick in port 2 pauses the figure and lets it continue. The music keeps playing. If the figure dances to the beat, it waits a moment for the right beat after the second press, so it is still in time after the pause.
- It runs on PAL and NTSC, and with turbo, for example on the Ultimate 64.
- The memory from `$0200` to `$FFFF` is in use. The only way out is a reset.

## Troubleshooting

| Problem | Solution |
|---|---|
| No person detected | draw the frame closer around the person, choose “accurate” |
| Figure jumps or fidgets | increase the smoothing, choose sections without cuts |
| Two people get mixed up | set the frames so that they overlap as little as possible |
| The figure has no legs although they are visible | choose “whole” or “down to the knees” under **Body** |
| The figure has legs the video does not show | choose “down to the hips” or “upper body only” under **Body** |
| Figure stands on tiptoe | switch on “Flat feet” |
| Figure floats or slides | switch on “Keep on floor” |
| Jerky on the C64 | smaller size, shadow, 31 polygons or Bones, **half height**, fewer people |
| Figure cannot be seen | choose another figure colour, black needs a bright background |
| An effect cannot be clicked | it does not go with another one, see **What can be combined** |
| Movement looks slightly uneven in the emulator | The C64 shows 50 frames per second, many monitors 60. On a monitor with 50 or 100 Hz it is steady |
| Video does not open on Linux | install the GStreamer packages for H.264, e.g. `gstreamer1.0-libav` |
| No emulator found | install VICE and link PRG files to it |

If the app crashes, you will find the button **Show log file** under **About**. The file helps when you report the bug.

## Day, night and language

At the top right you change the language with **DE** and **EN**, and next to it switch between day and night mode. The app remembers both. `F1` opens this manual.

## Privacy and rights

Everything runs on your computer, and nothing is sent to the internet. Please only use videos and SIDs you are allowed to use, especially if you pass your PRG on: the complete SID is inside.
