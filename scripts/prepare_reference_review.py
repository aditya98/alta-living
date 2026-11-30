"""Create numbered local review sheets and an exact-source hash ledger.

Usage: python scripts/prepare_reference_review.py SOURCE_FOLDER TEMP_OUTPUT
Requires Pillow. Reference screenshots never become Flutter assets.
"""
from pathlib import Path
from PIL import Image, ImageDraw
import hashlib, json, re, sys

source, target = map(Path, sys.argv[1:3])
target.mkdir(parents=True, exist_ok=True)
files = sorted(p for p in source.iterdir() if re.match(r'^Mindtrip Web Nov 2026 \d{3}\.png$', p.name))
ledger = []
for start in range(0, len(files), 25):
    subset = files[start:start+25]
    sheet = Image.new('RGB', (1920, 270 * ((len(subset)+4)//5)), '#e9e8e3')
    draw = ImageDraw.Draw(sheet)
    for i, file in enumerate(subset):
        with Image.open(file) as im:
            ledger.append({'file': file.name, 'sha256': hashlib.sha256(file.read_bytes()).hexdigest(), 'width': im.width, 'height': im.height})
            # Only exclude the Mobbin export footer from the overview. The
            # full originals and all their text are retained by the OCR audit.
            thumb = im.crop((0, 0, im.width, round(im.height * .91))).convert('RGB')
            thumb.thumbnail((376, 240))
            x, y = (i%5)*384, (i//5)*270
            draw.text((x+6,y+4), file.stem[-3:], fill='black')
            sheet.paste(thumb, (x+4,y+24))
    sheet.save(target / f'{start+1:03}-{start+len(subset):03}.jpg', quality=92)
(target/'ledger.json').write_text(json.dumps(ledger,indent=2)+'\n')
print(f'{len(files)} originals indexed; {(len(files)+24)//25} complete review sheets prepared.')
