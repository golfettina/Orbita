"""Build the English UI resources. No translation is performed at runtime."""
from pathlib import Path
import json
import re
import sys

web=Path(sys.argv[1])
catalog=Path(__file__).with_name('en.tsv')
phrases={}
for line in catalog.read_text().splitlines():
    if not line or line.startswith('#'):
        continue
    it,en=line.split('\t',1)
    if not it or not en:
        raise ValueError(f'Empty string in localization: {line}')
    if it != en:
        phrases[it]=en
# A single pass avoids interpreting a translated word as a new Italian key.
keys=sorted(phrases,key=len,reverse=True)
pattern=re.compile(r'(?<![\w])(?:'+'|'.join(map(re.escape,keys))+r')(?![\w])')
files=['status','sections','app','reports','activity','health-criteria','help']
translations=web/'en'
translations.mkdir(exist_ok=True)
for name in files:
    text=web.joinpath(name+'.js').read_text()
    out=pattern.sub(lambda m:phrases[m[0]],text)
    out=out.replace("'it-IT'","'en-US'").replace("RelativeTimeFormat('it'","RelativeTimeFormat('en'")
    if name in ('reports','activity'):
        out=out.replace('$1,$2','$1.$2')
    translations.joinpath(name+'.js').write_text(out)
web.parent.joinpath('LocaleEN.json').write_text(json.dumps(phrases,ensure_ascii=False))
