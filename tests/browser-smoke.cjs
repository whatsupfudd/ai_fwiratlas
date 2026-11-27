// Isolated tests of pure browser functions extracted from the actual shipped module.
// No EasyWordy transport or browser DOM is required for these checks.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const path = require('node:path');
const root = path.resolve(__dirname,'..');
const js = fs.readFileSync(path.join(root,'Wapp/resources/js/atlas-browser.js'),'utf8');
const head = js.slice(js.indexOf('  const $ ='),js.indexOf('  function fileType('));
const hash = js.slice(js.indexOf('  function sha256Fallback('),js.indexOf('  async function sourceHashCheck('));
const ctx = {root:{querySelector(){return null;}},AbortController, CSS:{escape:s=>s}};
vm.createContext(ctx);
vm.runInContext(head+hash+'\nthis.api={normalize,phaseRank,sha256Fallback};',ctx);
const f=JSON.parse(fs.readFileSync(path.join(__dirname,'specimen.json'),'utf8'));
const n=ctx.api.normalize(f);
assert.equal(n.nodes.length,3);assert.equal(n.edges.length,2);assert.equal(n.initial,'prepare');
assert.equal(n.byId.get('approve').inputs[0],'prepare');
assert.equal(n.library.policies.length,1);assert.equal(n.issues.length,1);
assert.throws(()=>ctx.api.normalize({}),/root.states/);
assert.throws(()=>ctx.api.normalize({...f,root:{states:[f.root.states[0],f.root.states[0]]}}),/Duplicate/);
const bytes=fs.readFileSync(path.join(__dirname,'SKILL.md'));
assert.equal(ctx.api.sha256Fallback(bytes),f.source.sha256);
console.log('PASS: normalization, route indexing, missing root rejection, duplicate ID rejection, SHA-256 fixture');
