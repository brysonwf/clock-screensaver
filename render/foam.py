#!/usr/bin/env python3
"""Small helper pictures for the moving coast, computed: foam.py OUT_FOLDER     needs numpy, scipy, pillow
foam.png repeats in both directions: red = cells of foam, green = slow wandering, blue = single specks of plankton. spark.png = one soft point of light."""
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

SIZE = 512


def cells(rng, count):
    """Distance to the border between two cells: thin lines like the lace that foam leaves."""
    points = rng.random((count, 2)) * SIZE
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    near = cKDTree(points, boxsize=SIZE).query(np.dstack([y, x]).reshape(-1, 2), k=2)[0]
    return (near[:, 1] - near[:, 0]).reshape(SIZE, SIZE)


def even(picture):
    """Spread over 0 to 1 so that every value is equally common."""
    return picture.ravel().argsort().argsort().reshape(picture.shape) / picture.size


def main():
    rng = np.random.default_rng(4)
    lace = np.exp(-cells(rng, 420) / 2.8) * 0.65 + np.exp(-cells(rng, 90) / 4.6) * 0.6
    lace *= 0.35 + 0.65 * even(gaussian_filter(rng.random((SIZE, SIZE)), 18, mode="wrap"))
    slow = even(gaussian_filter(rng.random((SIZE, SIZE)), 40, mode="wrap"))
    specks = np.zeros((SIZE, SIZE))
    for y, x in rng.integers(0, SIZE, (150, 2)):
        specks[y, x] = rng.uniform(0.35, 1)
    specks = gaussian_filter(specks, 1.5, mode="wrap") * 14 + gaussian_filter(specks, 5.0, mode="wrap") * 25
    packed = np.dstack([np.clip(v, 0, 1) for v in (lace, slow, specks)])
    Image.fromarray((packed * 255).astype(np.uint8)).save(os.path.join(sys.argv[1], "foam.png"), optimize=True)
    y, x = (np.mgrid[0:64, 0:64] - 31.5) / 32
    far = np.hypot(x, y)
    light = np.clip(np.exp(-(far / 0.10) ** 2) + 0.35 * np.exp(-(far / 0.34) ** 2), 0, 1) * np.clip((1 - far) * 4, 0, 1)
    color = np.dstack([90 + 120 * light, 175 + 65 * light, np.full_like(light, 255), light * 255])
    Image.fromarray(np.clip(color, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(sys.argv[1], "spark.png"), optimize=True)


main()
