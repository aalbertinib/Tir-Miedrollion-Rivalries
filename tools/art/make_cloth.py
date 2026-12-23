"""Banner cloth: gray weave and folds, multiplied by the house colour in game.
python3 -I tools/art/make_cloth.py assets/ui/drap.png   (needs numpy and Pillow)"""
import sys

import numpy as np
from PIL import Image

SIZE = 512
rng = np.random.default_rng(4)


def noise(step_y: int, step_x: int) -> np.ndarray:
    small = rng.random((max(2, SIZE // step_y + 2), max(2, SIZE // step_x + 2)))
    img = Image.fromarray((small * 255).astype("uint8")).resize((SIZE, SIZE), Image.Resampling.BICUBIC)
    return np.asarray(img).astype("f4") / 255


yy, xx = np.mgrid[0:SIZE, 0:SIZE]
weave = ((xx // 2 + yy // 2) % 2) * 0.10 + noise(1, 24) * 0.12 + noise(24, 1) * 0.12
turn = xx / SIZE * 2 * np.pi
folds = 0.10 * np.sin(turn * 3) + 0.05 * np.sin(turn * 5 + 1)
Image.fromarray(np.clip((0.74 + weave + folds) * 255, 0, 255).astype("uint8")).resize((256, 256)).save(sys.argv[1])
