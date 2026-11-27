"""Static compatibility checks; not an Elm compilation or EW integration test."""
from pathlib import Path
import re, subprocess, json
root = Path(__file__).resolve().parents[1]
wapp = root / 'Wapp/wapp'
js = root / 'Wapp/resources/js/atlas-browser.js'
all_elm = '\n'.join(p.read_text() for p in wapp.rglob('*.elm'))
# Static JS IDs, except generated IDs from JS templates.
ids = set(re.findall(r'\$\([\'\"]([^\'\"]+)[\'\"]\)', js.read_text()))
missing = {x for x in ids if f'"{x}"' not in all_elm and f'id="{x}"' not in js.read_text()}
assert not missing, missing
routes = set(re.findall(r'\( "(atlas\w+)", Review\.', (wapp/'DynRoutes.elm').read_text()))
yaml_ids = set(re.findall(r'^  - id: (atlas\w+)$', (root/'wappDef.yaml').read_text(),re.M))
invoke = set(re.findall(r'Mx\.invokeWithSwap "#[^"]+" "(atlas\w+)"', all_elm))
native_domain = (wapp/'FwirAtlas/Domain/Catalog.elm').read_text()
native_routes = set(re.findall(r'-> "(atlas\w+)"', native_domain))
assert routes == invoke, (routes, invoke)
assert routes | native_routes == yaml_ids, (routes, native_routes, yaml_ids)
assert '++ Catalog.registrations' in (wapp/'DynRoutes.elm').read_text()
assert 'C.actionName op, invoke op, [ ( "loaded", loaded op ) ]' in (wapp/'FwirAtlas/Actions/Catalog.elm').read_text()
assert 'Mx.invokeWithSwap "#atlas-catalog-result" (C.actionName op)' in (wapp/'FwirAtlas/Components/Catalog.elm').read_text()
assert 'package = "skills.atlas"' in (wapp/'FwirAtlas/Actions/Catalog.elm').read_text()
native_names = set(re.findall(r'-> "([a-z]+)"', native_domain))
registry = (root/'Natives/src/Wapp/Apps/FwirAtlas/ModulesDef.hs').read_text()
assert native_names == set(re.findall(r'\("([a-z]+)", operation', registry)), native_names
assert '"skills.atlas"' in registry
routes |= native_routes
assert re.search(r'uid: ([\w-]+)', (root/'wappDef.yaml').read_text()).group(1) in (wapp/'FwirAtlas/Config.elm').read_text()
for p in wapp.rglob('*.elm'):
    name = re.search(r'^module ([\w.]+)',p.read_text()).group(1)
    assert name == '.'.join(p.relative_to(wapp).with_suffix('').parts), (p,name)
subprocess.run(['node','--check',str(js)],check=True)
print(f'PASS: {len(ids)} literal DOM IDs, {len(routes)} action registrations, module paths, UID and JS syntax')
