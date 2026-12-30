#!/usr/bin/env python3
"""Does a film repeat without a jump? join.py FILM     compares last and first frame with neighbouring frames. Needs ffmpeg and numpy."""
import subprocess
import sys

import numpy as np

raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", sys.argv[1], "-vf", "scale=960:540", "-f", "rawvideo", "-pix_fmt", "gray", "-"],
        capture_output=True, check=True).stdout
film = np.frombuffer(raw, np.uint8).reshape(-1, 540, 960).astype(np.int16)
steps = [abs(film[i + 1] - film[i]).mean() for i in range(len(film) - 1)]
print(f"{len(film)} frames, step between neighbours {np.mean(steps):.3f}, largest {max(steps):.3f} at {np.argmax(steps)}, "
      f"last to first {abs(film[0] - film[-1]).mean():.3f}")
