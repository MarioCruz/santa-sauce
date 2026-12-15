# Santa's Hot Sauce Run

A Christmas animation for the Atari 8-bit computers (400/800/XL/XE),
written in 6502 assembly. It plays by itself, like a video, and loops.

Made by Mario Cruz (Mario the Maker) for [Bárbaro Mojo](https://barbaromojo.com)
Cuban hot sauce.

**[Watch the video](video/santa.mp4)** (27 seconds, with sound)

## The story

1. **Christmas Eve.** Santa's sleigh crosses the night sky, bells ringing,
   and he drops onto a snowy roof.
2. **Down the chimney.** He comes out of the fireplace, feet first.
3. **Hot sauce delivery.** He walks past the Christmas tree and sets three
   bottles of Bárbaro Mojo on the table, reaching out for each one. The
   dog by the table hops and barks every time.
4. **To all a good night.** Back up the chimney, and the sleigh climbs away.
5. **Happy Holidays.** Big letters under a string of twinkling lights, the
   Bárbaro Mojo logo changing colour, barbaromojo.com, and Santa, the dog
   and three bottles out in the snow.

The music is the chorus of "Jingle Bells" (James Lord Pierpont, 1857;
public domain).

## How it was made

I built this on [Omarchy](https://omarchy.org/) Linux, in an IDE that
pushes each build straight to the Atari 800 emulator, so I could test
every change in real time.

Once I was happy with it, I asked Claude what I was missing and what I
could add. The sleigh in the air was Claude's idea, and so were Santa's
reaching arm and the web address on the closing card, from the same
list. Those are the second commit in this repository.

## Build and run

You need [cc65](https://cc65.github.io/) (for `ca65`/`ld65`), Python 3,
[uv](https://docs.astral.sh/uv/) (it fetches Pillow for the logo
converter) and the [atari800](https://atari800.github.io/) emulator.

```
make        # build/santa.xex and build/santa.atr (a bootable disk)
make run    # play it in the emulator
make boot   # boot the disk in the emulator, as a real Atari would
```

## Making the video

```
make video  # video/santa.mp4: one loop, with sound
```

This needs `ffmpeg` and `atari800-rec`: atari800 7.2.1 built with
`tools/atari800-rec.patch`, a small change that lets the emulator record
a set number of frames by itself. `tools/make_video.py` records two
loops, cuts out exactly one, enlarges it four times and encodes it as
H.264 with AAC sound.

## How it works

- **Two pictures.** The roof and the room are each 22 rows of four-colour
  character graphics (ANTIC mode 4) drawn with custom characters. Each
  has its own display list; changing scene is pointing the video chip at
  the other one. A line of big text sits above both.
- **Row colours.** A display list interrupt on every row sets the
  background colour of the next: the sky's gradient outside, wall and
  floor inside.
- **Snow.** Every snowflake is the same two characters. Moving one dot
  inside them moves every flake on screen, including the ones in the
  room's window.
- **Santa** is three sprites on top of each other: red, white and skin.
  On the roof the scenery is drawn in front of sprites, so the chimney
  hides the part of him inside it; in the room, the part of him still up
  the chimney is simply not drawn.
- **The dog** is the fourth sprite, with two pictures for its wagging tail.
- **The sleigh** is Santa's three sprites showing a different shape, and
  the reindeer is the dog's sprite doing the same.
- **Santa's arm** is two "missiles", the small extra sprites: a red
  sleeve and a white glove.
- **The closing card** shows the logo as a strip of ANTIC mode E graphics
  in three brightnesses of one colour, which smooth its edges; that
  colour changes six times a second. Interrupts swap the colours on the
  way down the screen, so the lights, the logo and the snowy scene each
  have their own.
- **Sound.** Four POKEY channels: effects and sleigh bells, melody, bass,
  and the dog.

## How the logo gets onto the Atari

The Bárbaro Mojo logo on the closing card is not a sprite. An Atari
sprite is only 8 pixels wide; the logo needs about 150. It is a strip of
bitmap graphics instead, made in four steps.

1. **From vector to pixels.** The logo starts as `src/barbaro-mojo.svg`.
   It was rendered once to a large PNG with a transparent background
   (`rsvg-convert -w 1600`), and the "CUBAN HOT SAUCE" line under the
   wordmark was cut off, because lettering that small cannot be read at
   Atari resolution. The result is `src/barbaro-mojo.png`. On the card,
   that line is typed in the Atari's own font instead.
2. **Shrink to Atari size.** `tools/logo2gr15.py` takes the PNG's
   transparency as the logo's shape, trims the empty border and shrinks
   it to 152 pixels wide. Atari pixels in this mode are 1.7 times wider
   than they are tall, so the height is stretched to match: 28 rows. The
   logo is then centred in a strip of 160 × 48 pixels.
3. **Four values a pixel.** Each pixel becomes a number from 0 to 3
   according to how much of it the logo covers: 0 for none, 3 for all,
   1 and 2 for the partly covered pixels along the edges. Four pixels
   are packed into each byte, which gives 40 bytes a row and 1,920 bytes
   in all: the file `build/barbaro.gr15`.
4. **Show it.** `src/santa.s` includes that file and copies it into
   screen memory. The closing card's display list shows it as 48 rows of
   ANTIC mode E, the Atari's 160-pixel, four-colour bitmap mode. Value 0
   is black, and values 1, 2 and 3 are set to a dim, a medium and a
   bright shade of one colour, so the edge pixels blend the logo into
   the background. Changing that one colour every ten frames gives the
   colour cycling.

To try another logo, replace `src/barbaro-mojo.png` with a wide PNG on a
transparent background and run `make`.

## Files

| File | What it is |
|---|---|
| `src/santa.s` | The whole animation |
| `src/atari.cfg` | Linker layout |
| `src/xexboot.s` | Boot loader for the disk image |
| `src/barbaro-mojo.svg`, `.png` | The logo, and the wordmark cut from it |
| `tools/logo2gr15.py` | Converts the wordmark to Atari graphics |
| `tools/xex2atr.py` | Builds the bootable disk image |
| `tools/make_video.py`, `tools/atari800-rec.patch` | Video export |
| `video/santa.mp4` | The finished video |

## The name and logo

Bárbaro Mojo and its logo belong to Bárbaro Mojo. They are included here
so the animation builds; they are not offered for reuse.
