# Builds the site logo and favicons from docs/brand/chapter-logo-source.png.
# Usage: python scripts/make-icons.py docs/brand/chapter-logo-source.png web/img
import sys
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert('RGBA')
W, H = im.size
px = im.load()
# Clean background-removal noise: near-transparent specks become fully clear.
for y in range(H):
    for x in range(W):
        r, g, b, a = px[x, y]
        if a < 24:
            px[x, y] = (0, 0, 0, 0)
# The mark sits above the wordmark. Find the gap row between them.
rows = [any(px[x, y][3] for x in range(W)) for y in range(H)]
y = H // 2
while y < H and rows[y]: y += 1          # end of the mark
mark = im.crop((0, 0, W, y))
mark = mark.crop(mark.getchannel('A').getbbox())
print('mark size', mark.size)

def light(p): return p[0] > 200 and p[1] > 190 and p[2] > 170 and min(p[0]-p[2], 80) < 60
# Light-background version: cream paper becomes the site ink #161616.
ink = mark.copy(); ip = ink.load()
for yy in range(ink.size[1]):
    for xx in range(ink.size[0]):
        p = ip[xx, yy]
        if p[3] and light(p): ip[xx, yy] = (22, 22, 22, p[3])

def square(img, pad):
    s = max(img.size); s2 = int(s * (1 + 2 * pad))
    c = Image.new('RGBA', (s2, s2), (0, 0, 0, 0))
    c.paste(img, ((s2 - img.size[0]) // 2, (s2 - img.size[1]) // 2), img)
    return c

def save(img, path, h=None, size=None):
    if h: img = img.resize((round(img.size[0] * h / img.size[1]), h), Image.LANCZOS)
    if size: img = img.resize((size, size), Image.LANCZOS)
    img.save(path, optimize=True)

save(ink, out + '/logo-mark.png', h=96)              # shown at 32px tall, 3x for sharp screens

# Favicon: original colours on a dark rounded tile.
from PIL import ImageDraw
def tile(size, pad=0.14, radius=0.22):
    t = Image.new('RGBA', (size * 4, size * 4), (0, 0, 0, 0))
    ImageDraw.Draw(t).rounded_rectangle((0, 0, size * 4 - 1, size * 4 - 1), radius=int(size * 4 * radius), fill=(22, 22, 22, 255))
    m = square(mark, 0)
    inner = int(size * 4 * (1 - 2 * pad))
    m = m.resize((inner, inner), Image.LANCZOS)
    t.paste(m, ((size * 4 - inner) // 2, (size * 4 - inner) // 2), m)
    return t.resize((size, size), Image.LANCZOS)

tile(180, pad=0.12, radius=0).save(out + '/apple-touch-icon.png', optimize=True)   # iOS rounds it itself
tile(192).save(out + '/icon-192.png', optimize=True)
tile(32, pad=0.07).save(out + '/favicon-32.png', optimize=True)
big = tile(256, pad=0.07)
big.save(out + '/../favicon.ico', sizes=[(16, 16), (32, 32), (48, 48)])
# Shrink: 8-bit palette with alpha keeps edges smooth at these sizes.
for name in ('logo-mark.png', 'apple-touch-icon.png', 'icon-192.png', 'favicon-32.png'):
    p = out + '/' + name
    Image.open(p).quantize(colors=128, method=Image.Quantize.FASTOCTREE).save(p, optimize=True)
