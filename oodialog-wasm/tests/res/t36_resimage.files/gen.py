# Makes the pictures of the ResourceImage test fixture.  Python because Pillow writes
# .bmp and .ico; the fixture is made once, the test itself is ooRexx.
import struct, io
from PIL import Image, ImageDraw
im = Image.new('RGB', (40, 20), (255, 0, 0)); ImageDraw.Draw(im).rectangle([20, 0, 39, 19], fill=(0, 0, 255)); im.save('pic.bmp')
p = Image.new('P', (32, 16)); p.putpalette([0, 0, 0, 0, 160, 0, 255, 255, 0] + [0] * 759)
d = ImageDraw.Draw(p); d.rectangle([0, 0, 15, 15], fill=1); d.rectangle([16, 0, 31, 15], fill=2); p.save('strip8.bmp')
ic = Image.new('RGBA', (32, 32), (0, 0, 0, 0)); ImageDraw.Draw(ic).ellipse([2, 2, 29, 29], fill=(0, 128, 255, 255))
ic.save('app.ico', sizes=[(16, 16), (32, 32)], bitmap_format='bmp')
cu = Image.new('RGBA', (32, 32), (0, 0, 0, 0)); ImageDraw.Draw(cu).polygon([(5, 7), (5, 27), (20, 20)], fill=(255, 0, 255, 255))
b = io.BytesIO(); cu.save(b, format='ICO', sizes=[(32, 32)], bitmap_format='bmp'); b = bytearray(b.getvalue())
struct.pack_into('<H', b, 2, 2); struct.pack_into('<HH', b, 10, 5, 7)      # a cursor; hot spot 5, 7
open('point.cur', 'wb').write(b)
