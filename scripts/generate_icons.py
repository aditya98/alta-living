"""Generate a provisional Alta roof-mark icon (requires Pillow).

Replace with approved brand artwork before publishing to app stores.
"""
from pathlib import Path
import json
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
image = Image.new('RGB', (1024, 1024), '#244D3F')
draw = ImageDraw.Draw(image)
draw.line([(260, 525), (512, 285), (764, 525)], fill='#F3D77B', width=70, joint='curve')
draw.rounded_rectangle((332, 508, 692, 746), radius=30, fill='#F3D77B')
draw.rectangle((462, 585, 562, 746), fill='#244D3F')
def save(path, size):
    image.resize((size, size), Image.Resampling.LANCZOS).save(path)

save(root / 'web/favicon.png', 48)
for size in [192, 512]:
    save(root / f'web/icons/Icon-{size}.png', size)
    save(root / f'web/icons/Icon-maskable-{size}.png', size)
for density, size in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
    save(root / f'android/app/src/main/res/mipmap-{density}/ic_launcher.png', size)
folder = root / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for icon in json.loads((folder / 'Contents.json').read_text())['images']:
    if 'filename' in icon:
        size = round(float(icon['size'].split('x')[0]) * float(icon['scale'].rstrip('x')))
        save(folder / icon['filename'], size)
print('Generated provisional Android, iOS and web icons.')
