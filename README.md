# FWIR-ATLAS-NATIVE-01

Native layer and coordinated Wapp delta for FWIR-ATLAS-WAPP-01. This directory is
an overlay-compatible complete source tree, not a compiled or deployed application.
Existing local JSON/Markdown exploration and stateless Fuddle review remain.
RootLayout and MainFrame are byte-identical to WAPP-01.

## Scope and design

* `skills.atlas` is the proposed Native package namespace; `fwiratlas` is the
  deployment library identifier in `wappDef.yaml`. They serve different purposes.
* The 12 Native reads are catalog, revisions, open, topology, states, state,
  semantics, definition, assurance, source, compare, document. No execution,
  publishing, writes from the Wapp, or validation verdict generation.
* The catalog schema is an isolated integration projection, **not** a replacement
  for the Skills Factory source of truth. No verified DB-04 storage schema was
  available. Feed immutable revisions through a trusted ingestion adapter; replace
  Statements/Read with authoritative catalog queries when its contract is agreed.
* Each revision preserves original UTF-8 JSON bytes, JSONB for DB querying,
  artifact SHA-256 and optionally source Markdown bytes. Hash of artifact bytes
  is not a canonical semantic digest. No inferred release eligibility.
* `workflowtb.uid` / `revisiontb.uid` are bigint; API identifiers are UUID strings.
  A revision number is serialized as text (no JavaScript integer precision loss).
* The SQL projection and parser cover the FWIR 0.1 specimen's `root.states` shape.
  Hierarchical region lowering, full normative conformance, typed capability
  binding and semantic equivalence are not implemented. `compare` is structural
  Aeson equality (including metadata/provenance; ignores object key order), not
  semantic equivalence. Definitions use server-specific zero-based indices and
  stable alphabetical keys for maps, scoped to immutable revisions.
* Route totals include all declared routes; goto counts are separately reported.
  Recorded issues and missing goto observations are not compiler findings.
* Lists are limited to 30 by default / 100 max. Catalog and revision lists have
  lookahead pagination; offsets may shift if new shares are added/removed.
  The first implementation reads and decodes one bounded document per operation;
  it does not materialize a normalized topology index. Document storage is limited
  to 2 MiB; serialized Native response to 4 MiB. The transport may be stricter.
  Large topology results may be rejected rather than silently truncated.

## Security and access — mandatory

The inspected EasyWordy main `src/Wapp/JSSupport.hs` currently calls
`fct dbPool (execParams.params, Nothing)` for dynamic and static Native functions.
There is no verified user identity at this ABI boundary. The Native library
therefore only reads `atlas_catalog.shared_revisions`, a security-barrier view
whose rows require an explicit share record. Private data stays inaccessible to
this pool. The dedicated pool login must not own the schema, be a superuser, have
base table privileges, or inherit the ingestion role. Do not grant shared access
for confidential data. All Wapp users able to invoke this Native package with
that pool may see all shared rows. Sharing is revocable for future reads, not for
copies already delivered. An arbitrary browser user ID is never a principal.

Before private/multi-tenant deployment, change the host to propagate trusted
principal and Wapp/tenant context, and add authoritative revision-level checks
inside every Native read, including both operands of compare. Do not use browser
parameters to authorize access. Review host debug logging: current JSSupport
logs request/native parameters, including the optional stateless review input.
Keep confidential material out of this integration deployment. Restrict DB
connection, pool, access and host exposure by the normal deployment mechanism.

## Integration

1. Run `Natives/sql/001_catalog.sql` once in a disposable PostgreSQL 14+ database
   as an administrative migration role (schema privileges and CREATEROLE needed).
   `atlas_shared_reader` is a cluster-level NOLOGIN role; if already provisioned,
   remove only its CREATE ROLE statement after checking it is appropriately
   restricted. Use a new restricted login `atlas_wapp` (password via your normal
   secure admin process) and grant `atlas_shared_reader` to it. Do not run the
   migration as the Wapp login. Verify no other roles grant base table access.
2. Add `Natives` to the same Stack package universe as EasyWordy. The public host
   uses `lts-24.65`, `ew-general`, Hasql/Hasql-TH and `--enable-shared`; the supplied
   `Natives/stack.yaml.example` is a template, not a lockfile. The actual workspace
   dependency versions, RTS, compiler, package IDs and flags must match. Build
   `stack build fwir-atlas-native` and `stack test fwir-atlas-native` from the host
   workspace. Run the included test suite with its package directory as cwd.
3. Verify `Natives/src/Wapp/Apps/FwirAtlas/ModulesDef.hs` against the local
   `ew-general` registry and loader. Its nested export table and `ew_plugin_init`
   follow the earlier ReView/CheckActai conventions; the companion registry
   source was not available for direct verification. If the installed API uses
   flat qualified exports or returns an ABI verdict, adapt this isolated module
   to match the working plugin, and ensure registration failure is detected by
   the existing loader. Do not load an unverified library into the live host.
4. Use the existing FUDD plugin build/deployment procedure to install the library
   for the `fwiratlas` identifier under configured `nativesRoot` (historical name
   `libew-wapp-fwiratlas.so` / `.dylib`; confirm installed loader conventions).
   Do not simply rename an arbitrary GHC shared object or bundle a different RTS.
   Verify exported `ew_plugin_init`, dependency closure and package ABI.
5. Configure `wappDef.yaml` DB host/name/login and password through the existing
   deployment process. Keep DynRoutes first. Compile BuildPage and DynRoutes,
   publish CSS/JS and register the new YAML. Do not add `.loaded` continuation
   names to YAML. RootLayout and MainFrame remain unchanged.
6. Browse Catalog in the Wapp. Use fixture IDs below to test all reads. The
   catalog results are rendered by Fuddle; graph construction still runs in the
   browser, after a separate explicit Load into explorer click. No local input is
   transmitted by the catalog controls. Stored Markdown is visible in the server
   Source view; graph source attachment remains the existing local-file mechanism.

## Fixture ingestion (trusted administrative operation)

From project root, using a disposable database and migration-owner connection
through your usual psql environment (not the Wapp login):

```bash
psql -X -v ON_ERROR_STOP=1 atlas_catalog -f Natives/sql/001_catalog.sql
# Create the restricted login using normal administration, then:
# GRANT atlas_shared_reader TO atlas_wapp;
set -o pipefail
python3 Natives/tools/import_revision.py atlas-smoke \
  11111111-1111-4111-8111-111111111111 \
  22222222-2222-4222-8222-222222222222 1 tests/specimen.json \
  --source tests/SKILL.md --share | psql -X -v ON_ERROR_STOP=1 atlas_catalog
python3 Natives/tools/import_revision.py atlas-smoke \
  11111111-1111-4111-8111-111111111111 \
  33333333-3333-4333-8333-333333333333 2 tests/specimen-rev2.json \
  --source tests/SKILL.md --share | psql -X -v ON_ERROR_STOP=1 atlas_catalog
python3 Natives/tools/import_revision.py atlas-smoke \
  11111111-1111-4111-8111-111111111111 \
  44444444-4444-4444-8444-444444444444 3 tests/specimen.json \
  | psql -X -v ON_ERROR_STOP=1 atlas_catalog
psql -X -v ON_ERROR_STOP=1 atlas_catalog -f Natives/sql/002_dev_assertions.sql
```

The assertion script requires a role with SET ROLE privileges for
`atlas_shared_reader`, plus migration-owner privileges. The generator validates
basic specimen shape, unique identities, duplicate JSON keys, size and source
hash. It emits an atomic transaction; duplicate revision UUID/number fails
rather than replacing history. By default import is private. The fixture third
revision should not appear in history or resolve by ID. SQL assertions test
immutability, private exclusion, and lack of direct table access. `--share`
is explicitly intended for non-confidential fixtures. Do not use it indiscriminately.

Revoke a share as a trusted owner (copies already returned cannot be recalled):

```sql
delete from atlas_catalog.shared_revisiontb
where revision_fk = (select uid from atlas_catalog.revisiontb
                      where public_id = '22222222-2222-4222-8222-222222222222');
```

## Wire contract

`ExecNative { package = "skills.atlas", action = "states", rcpt = "loaded", params = ... }`

```json
{"workflow":"","revision":"22222222-2222-4222-8222-222222222222","otherRevision":"","query":"","category":"capabilities","selector":"","page":1,"limit":30}
```

All fields are accepted with defaults in Haskell; the Fuddle form emits all
fields. `revision` is required for revision-specific actions, `workflow` for
revisions, both `revision` and `otherRevision` for compare. Native result:
`{"ok":true,"request":{...},"data":{...}}` or
`{"ok":false,"code":"not_found","message":"Revision not found or not shared."}`.
For `catalog`/`revisions`, data has items/page/limit/hasMore. Revision views
return workflow/revision/sha256/result. Compare returns revision/otherRevision/
result. Source has separate paged sections and lines; source hash status is
not_attached, unverified, match, or mismatch. Document result contains UTF-8 JSON
text, not a browser-executed script. Server results do not claim that the
browser's text transfer preserves the artifact's byte-level digest.

| Action | Inputs beyond common page/limit | Result |
|---|---|---|
| catalog | query | latest shared revision per workflow |
| revisions | workflow | shared revision history |
| open | revision | summary, recorded validation and catalog counts |
| topology | revision | nodes and all declared routes |
| states | revision, query | bounded state cards |
| state | revision, selector (identity) | declaration, paged inbound/outbound |
| semantics | revision, category, query | bounded definition index |
| definition | revision, category, selector (zero-based) | exact declaration |
| assurance | revision, query | recorded issues and eligibility |
| source | revision | declared coverage, source attachment/hash/lines |
| compare | revision, otherRevision | added/removed/changed states and top-level changes |
| document | revision | stored FWIR JSON for graph import |

## Tests and status

Executed in this environment:

```bash
python3 tests/check_contract.py
python3 tests/check_native.py
node tests/browser-smoke.cjs
python3 tests/local-ui-smoke.py /path/to/prototype_1.html
```

All four checks passed.
The Chromium harness uses the original prototype DOM and a mock Native-returned
HTML fragment, not compiled Fuddle output or live EW. GHC, Stack, Cabal, Elm and
PostgreSQL executables are unavailable in this environment. Haskell compile,
Hasql-TH parsing/type checking, SQL execution, dynamic ABI loading, actual HTMX
form envelope/continuation/swap integration, and real payload limits remain
unverified. Run these before integration signoff. The catalog controls are an
initial server-side view in the existing overlay, not a full redesigned
server-driven workspace. No source-of-truth integration with DB-04 is claimed.
