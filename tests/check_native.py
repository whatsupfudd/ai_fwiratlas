"""Executed source/fixture checks; no claim of compiling Haskell or running PostgreSQL."""
from pathlib import Path
import json, subprocess, sys, tempfile, re
root=Path(__file__).resolve().parents[1]; native=root/'Natives'; src=native/'src/Wapp/Apps/FwirAtlas'
for p in src.glob('*.hs'):
    assert f'module Wapp.Apps.FwirAtlas.{p.stem}' in p.read_text()
stmt=(src/'Statements.hs').read_text()
assert 'atlas_catalog.revisiontb' not in stmt and 'atlas_catalog.workflowtb' not in stmt
assert stmt.count('atlas_catalog.shared_revisions') == 6
assert all(x not in stmt.lower() for x in ['insert into','update atlas_catalog','delete from'])
args=[sys.executable,str(native/'tools/import_revision.py'),'atlas-smoke','11111111-1111-4111-8111-111111111111','22222222-2222-4222-8222-222222222222','1']
fixture=root/'tests/specimen.json'; md=root/'tests/SKILL.md'
def run(*tail): return subprocess.run(args+list(map(str,tail)),capture_output=True,text=True)
shared=run(fixture,'--source',md,'--share');assert shared.returncode==0,shared.stderr
assert 'insert into atlas_catalog.shared_revisiontb' in shared.stdout
assert fixture.read_bytes().hex() in shared.stdout
assert md.read_bytes().hex() in shared.stdout
private=run(fixture);assert private.returncode==0 and 'insert into atlas_catalog.shared_revisiontb' not in private.stdout
with tempfile.TemporaryDirectory() as tmp:
    p=Path(tmp)/'bad.json'; d=json.loads(fixture.read_text());d['root']['states'].append(d['root']['states'][0]);p.write_text(json.dumps(d));assert run(p).returncode!=0
    p.write_text('{"root":{"states":[]},"root":{"states":[]}}');assert run(p).returncode!=0
    p.write_text('not json');assert run(p).returncode!=0
    badmd=Path(tmp)/'wrong.md';badmd.write_text('not the original');assert run(fixture,'--source',badmd).returncode!=0
print('PASS: 6 Native module paths, shared-only SQL statements, exact-byte import, private default, duplicate states/keys, malformed JSON and mismatched source rejected')
