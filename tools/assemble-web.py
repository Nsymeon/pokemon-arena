"""Assemble the static site using the single-thread Godot 4.3 release template."""
import hashlib
import io
import json
from pathlib import Path
import shutil
import zipfile

root = Path(__file__).resolve().parents[1]
output = root / 'dist/web'
pack = output / 'arena.pck'
with zipfile.ZipFile(root / 'dist/web-tools/templates.tpz') as templates:
    template = templates.read('templates/web_nothreads_release.zip')
with zipfile.ZipFile(io.BytesIO(template)) as archive:
    for suffix in ('js', 'wasm', 'audio.worklet.js'):
        (output / ('arena.' + suffix)).write_bytes(archive.read('godot.' + suffix))

# Never pair a cached pack with an updated game client.
with pack.open('rb') as stream:
    digest = hashlib.sha256()
    for chunk in iter(lambda: stream.read(1024 * 1024), b''):
        digest.update(chunk)
name = 'arena-' + digest.hexdigest()[:16] + '.pck'
pack.replace(output / name)
sizes = {key: (output / key).stat().st_size for key in (name, 'arena.wasm')}
html = (root / 'web/index.html').read_text(encoding='utf-8')
html = html.replace('@@PACK@@', name).replace('@@SIZES@@', json.dumps(sizes))
html = html.replace('@@MB@@', str(round(sum(sizes.values()) / 1_000_000)))
(output / 'index.html').write_text(html, encoding='utf-8')
for file in (root / 'licenses').glob('*.txt'):
    shutil.copyfile(file, output / file.name)
for file, dest in [('CREDITS.md', 'sources.txt'), ('assets/animated/CREDITS.md', 'artists.txt')]:
    shutil.copyfile(root / file, output / dest)
(output / '.nojekyll').touch()
print('Browser payload', sizes)
