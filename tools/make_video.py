#!/usr/bin/env python3
"""Record one loop of the animation to an MP4, with sound.

    make_video.py santa.xex out.mp4

Needs ffmpeg and atari800-rec: atari800 7.2.1 built with
tools/atari800-rec.patch, which makes the emulator record a set number
of frames to an AVI by itself and then exit (ATARI800_REC=<file>,
ATARI800_REC_FRAMES=<n>).

The emulator is recorded for long enough to hold two loops. The closing
card is the only long stretch with a black top line, so the frames where
a card ends are where a loop ends; the first whole loop is cut out,
enlarged four times with hard pixel edges, and encoded as H.264 + AAC.
The emulator's sound goes to the recording only, not to the speakers.
"""
import os
import subprocess
import sys
import tempfile

FRAMES = 4300            # recorded: must hold two loops plus start-up
FPS = 7490343 / 125000   # NTSC Atari frames a second (59.92)
SCALE = 4                # 336x224 -> 1344x896
EMU = ["atari800-rec", "-xl", "-xl-rev", "altirra", "-basic-rev", "altirra",
       "-nobasic", "-ntsc", "-sound"]


def card_ends(avi):
    """Frame numbers at which a closing card (black top line) ends."""
    # One pixel's worth of the text line's left end, for every frame.
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", avi, "-vf",
         "crop=8:4:12:28,scale=1:1:flags=area", "-pix_fmt", "rgb24",
         "-f", "rawvideo", "-"], check=True, capture_output=True).stdout
    black = [max(raw[i:i + 3]) < 12 for i in range(0, len(raw), 3)]
    ends, run = [], 0
    for i, b in enumerate(black):
        if b:
            run += 1
        else:
            if run >= 100:       # start-up is black too, but briefly
                ends.append(i)
            run = 0
    return ends


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    xex, out = sys.argv[1:]
    with tempfile.TemporaryDirectory() as tmp:
        avi = os.path.join(tmp, "raw.avi")
        env = dict(os.environ, ATARI800_REC=avi, ATARI800_REC_FRAMES=str(FRAMES),
                   SDL_AUDIODRIVER="dummy")
        subprocess.run(EMU + ["-run", xex], env=env, check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        ends = card_ends(avi)
        if len(ends) < 2:
            sys.exit(f"found {len(ends)} loop ends in the recording, need 2")
        loop = ends[1] - ends[0]
        first = ends[0] - loop
        if first < 0:
            sys.exit("the first loop is not whole")
        start, length = first / FPS, loop / FPS
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-i", avi,
             "-vf", f"trim=start_frame={first}:end_frame={ends[0]},"
                    f"setpts=PTS-STARTPTS,scale=iw*{SCALE}:ih*{SCALE}:flags=neighbor",
             "-af", f"atrim=start={start:.5f}:duration={length:.5f},"
                    "asetpts=PTS-STARTPTS",
             "-c:v", "libx264", "-crf", "16", "-preset", "slow",
             "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k",
             "-movflags", "+faststart", out], check=True)
    print(f"wrote {out}: one loop, {loop} frames, {length:.1f} s")


if __name__ == "__main__":
    main()
