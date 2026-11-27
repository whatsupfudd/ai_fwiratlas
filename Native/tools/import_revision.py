#!/usr/bin/env python3
"""Generate transactional SQL for a trusted operator; never callable from a Wapp.
Usage: python import_revision.py workflow-key workflow-uuid revision-uuid 1 specimen.json --source SKILL.md [--share] | psql -X -v ON_ERROR_STOP=1 DATABASE
No database credentials are needed by this script. Review the generated SQL.
"""
import argparse, hashlib, json, uuid
from pathlib import Path
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('key'); p.add_argument('workflow',type=uuid.UUID); p.add_argument('revision',type=uuid.UUID)
p.add_argument('number',type=int); p.add_argument('document',type=Path); p.add_argument('--source',type=Path); p.add_argument('--share',action='store_true')
a=p.parse_args()
def pairs(entries):
    d={}
    for k,v in entries:
        if k in d: raise ValueError(f'duplicate JSON key: {k}')
        d[k]=v
    return d
def read(path):
    raw=path.read_bytes()
    if not 0 < len(raw) <= 2097152: raise ValueError('file exceeds Atlas size limits or is empty')
    raw.decode('utf-8')
    return raw
def literal(raw): return "decode('"+raw.hex()+"','hex')"
def fail_constant(x): raise ValueError('non-JSON number: '+x)
raw=read(a.document); doc=json.loads(raw.decode('utf-8'),object_pairs_hook=pairs,parse_constant=fail_constant)
states=doc['root']['states']; ids=[s['identity'] for s in states] if isinstance(states,list) else []
if not isinstance(states,list) or len(states)>6000 or any(not isinstance(x,str) or not x or len(x)>1000 for x in ids) or len(set(ids))!=len(ids): raise ValueError('invalid states or duplicate identities')
if not 0<a.number<2**63 or not 0<len(a.key)<=500 or '\x00' in a.key: raise ValueError('invalid revision or workflow key')
src=read(a.source) if a.source else None
expected=doc.get('source',{}).get('sha256','')
if src is not None and (not isinstance(expected,str) or expected.lower().removeprefix('sha256:').strip()!=hashlib.sha256(src).hexdigest()):
    raise ValueError('source SHA-256 missing or mismatched; do not attach unverified source in catalog')
key=f"convert_from({literal(a.key.encode())},'UTF8')"
print('begin;')
print(f"insert into atlas_catalog.workflowtb(public_id,workflow_key) values ('{a.workflow}',{key}) on conflict(public_id) do nothing;")
# Explicit assertion prevents silently associating a different key with the same UUID.
print(f"do $$ begin if not exists(select 1 from atlas_catalog.workflowtb where public_id='{a.workflow}' and workflow_key={key}) then raise exception 'workflow identity conflict'; end if; end $$;")
print(f"insert into atlas_catalog.revisiontb(public_id,workflow_fk,revision_no,document_bytes,document,source_bytes) select '{a.revision}',uid,{a.number},{literal(raw)},convert_from({literal(raw)},'UTF8')::jsonb,{literal(src) if src is not None else 'null'} from atlas_catalog.workflowtb where public_id='{a.workflow}';")
if a.share: print(f"insert into atlas_catalog.shared_revisiontb(revision_fk) select uid from atlas_catalog.revisiontb where public_id='{a.revision}';")
print('commit;')
