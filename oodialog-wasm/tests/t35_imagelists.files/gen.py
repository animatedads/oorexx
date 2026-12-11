# Makes the pictures of test t35.  Python because Pillow writes .bmp files; the pictures are
# made once, the test itself is ooRexx.  Magenta (255, 0, 255) is the mask colour.
# This file is licensed under the Common Public License v1.0 (file LICENSE).
# Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).
from PIL import Image, ImageDraw
M = (255, 0, 255)
def strip(name, size, colours):
    im = Image.new('RGB', (size * len(colours), size), M); d = ImageDraw.Draw(im)
    for i, c in enumerate(colours): d.ellipse([i * size + 2, 2, (i + 1) * size - 3, size - 3], fill=c)
    im.save(name)
strip('small.bmp', 16, [(200, 0, 0), (0, 140, 0), (0, 0, 200)])
strip('large.bmp', 32, [(200, 0, 0), (0, 140, 0), (0, 0, 200)])
st = Image.new('RGB', (48, 16), (255, 255, 255)); d = ImageDraw.Draw(st)
for i in range(3): d.rectangle([i * 16 + 2, 2, i * 16 + 13, 13], outline=(0, 0, 0))
d.rectangle([16 + 5, 5, 16 + 10, 10], fill=(0, 0, 0))            # picture 1: a filled box
d.line([32 + 3, 3, 32 + 12, 12], fill=(200, 0, 0)); d.line([32 + 12, 3, 32 + 3, 12], fill=(200, 0, 0))   # picture 2: a cross
st.save('state.bmp')
