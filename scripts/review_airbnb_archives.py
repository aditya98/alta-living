"""Safely unpack and review screenshot-only Airbnb archives into temp storage.

Strict root filenames, bounded entry sizes and Pillow validation prevent path
traversal and accidental extraction of arbitrary files. Inputs stay untouched.
"""
from pathlib import Path
from PIL import Image, ImageDraw
import hashlib, json, re, subprocess, sys, zipfile

source, target = map(Path, sys.argv[1:3])
target.mkdir(parents=True, exist_ok=True)
ledger = []
for archive in sorted(source.glob('Airbnb*Nov 2026.zip')):
    platform = 'ios' if 'iOS' in archive.name else 'web'
    folder = target / platform
    folder.mkdir(exist_ok=True)
    with zipfile.ZipFile(archive) as z:
        entries = sorted(
          [i for i in z.infolist() if re.fullmatch(r'Airbnb (?:iOS|Web) Nov 2026 \d{3}\.png', i.filename)],key=lambda i:i.filename)
        if sum(i.file_size for i in entries) > 800_000_000 or any(i.file_size > 20_000_000 for i in entries):
            raise ValueError('Archive exceeds the bounded screenshot limits')
        for info in entries:
            data = z.read(info)
            path = folder / info.filename
            if path.exists() and path.read_bytes() != data:
                raise ValueError('Refusing to overwrite a different existing file')
            path.write_bytes(data)
            with Image.open(path) as image:
                image.verify()
            ledger.append({'archive':archive.name,'file':info.filename,'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data)})
    # Every original appears in sequence on a numbered overview. Full-resolution
    # local OCR supplements the overview; critical flows can be opened directly.
    files=sorted(folder.glob('*.png'))
    w,h=(180,380) if platform=='ios' else (240,170)
    for start in range(0,len(files),64):
        group=files[start:start+64]
        sheet=Image.new('RGB',(8*w,((len(group)+7)//8)*(h+22)),'#e9e8e3');draw=ImageDraw.Draw(sheet)
        for index,file in enumerate(group):
            with Image.open(file) as image:
                thumb=image.convert('RGB');thumb.thumbnail((w-6,h-6))
                x,y=(index%8)*w,(index//8)*(h+22)
                draw.text((x+4,y+3),file.stem[-3:],fill='black');sheet.paste(thumb,(x+3,y+22))
        sheet.save(target/f'{platform}-{start+1:03}-{start+len(group):03}.jpg',quality=92)
    print(platform,len(files),'screenshots indexed',flush=True)
    subprocess.run(['swift',str(Path(__file__).with_name('review_reference_images.swift')),str(folder),str(target/f'{platform}-ocr.json')],check=True)
(target/'ledger.json').write_text(json.dumps(ledger,indent=2)+'\n')
print('Completed archive review preparation:',len(ledger),'screenshots',flush=True)
