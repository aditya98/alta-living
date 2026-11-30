"""Download additional Alta-owned property photography, not competitor images."""
from pathlib import Path
from urllib.request import urlopen
from PIL import Image, ImageOps
from io import BytesIO
import json

root=Path(__file__).resolve().parents[1]
paths={
 'harbour':['01-2bhk-shared-living-room.jpg','02-1bhk-bedroom.jpg'],
 'cedar':['02-bedroom-1.jpg'],
 'lantern':['01-living-room.jpg'],
 'linden':['02-2nd-floor-living-room.jpg'],
 'skyline':['02-bedroom.jpg','03-kitchen.jpg'],
}
manifest={}
for home,photos in paths.items():
    manifest[home]=[]
    for index,photo in enumerate(photos,1):
        source=f'https://www.altaliving.in/homes/{home}/{photo}'
        image=ImageOps.exif_transpose(Image.open(BytesIO(urlopen(source,timeout=30).read()))).convert('RGB')
        image.thumbnail((1400,1100))
        name=f'{home}-gallery-{index}.jpg'
        image.save(root/'assets/images'/name,quality=85,optimize=True)
        manifest[home].append({'asset':f'assets/images/{name}','source':source})
(root/'assets/data/gallery.json').write_text(json.dumps(manifest,indent=2)+'\n')
sql='-- Additional Alta-owned photo assets; no competitor photography.\n'
for home,photos in manifest.items():
    images=json.dumps([p['asset'] for p in photos])
    sql+=f"update public.homes set images='{images}'::jsonb where id='{home}' and images='[]'::jsonb;\n"
(root/'supabase/gallery_seed.sql').write_text(sql)
print('Added',sum(len(v)for v in manifest.values()),'verified-source Alta gallery images.')
