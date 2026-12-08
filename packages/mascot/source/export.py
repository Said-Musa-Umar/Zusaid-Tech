"""Turns the post-processed masters in final/ into the shipped WebP files."""
from pathlib import Path
from PIL import Image

here = Path(__file__).parent
for master in sorted((here / 'final').glob('*.png')):
    image = Image.open(master).convert('RGBA')
    for width in (256, 512, 960):
        image.resize((width, width), Image.LANCZOS).save(
            here.parent / 'assets' / f'zu-{master.stem}-{width}.webp', quality=84, method=6)
