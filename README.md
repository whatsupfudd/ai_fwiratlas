# FWIR Atlas

**See the structure, understand the semantics, and inspect the evidence behind a workflow.**

FWIR Atlas is a visual exploration and assurance workbench for the **FUDD Workflow Intermediate Representation (FWIR)**. Developed as part of the Skills Factory project, it helps software engineers, AI agent developers, workflow designers and reviewers understand complex workflow specifications without having to navigate large JSON documents manually.

Atlas brings together interactive workflow graphs, semantic inspection, source provenance, recorded validation findings and revision comparison in a single web application.

It is also a practical example of a **server-side, functional web application built with EasyWordy and Fuddle**, combining typed rendering, HTMX over WebSockets, Native Haskell operations and specialized browser graphics.

## Why FWIR Atlas?

AI-assisted workflows can involve dozens or hundreds of states, conditional reactions, capabilities, data contracts, policies, approval gates and external dependencies. A diagram alone is not sufficient to understand what such a workflow declares, how its elements relate, or whether its specification is ready for implementation.

Atlas makes these relationships visible and inspectable. It helps answer questions such as:

- How is the workflow organized, and which transitions connect its states?
- Which events, cases, handoffs and control targets are declared?
- Which capabilities, policies, predicates and data schemas are involved?
- Where did a declaration originate in the source specification?
- Which implementation gaps or validation findings have been recorded?
- What changed between two revisions of the same workflow?

The objective is to improve the transparency, reviewability and engineering quality of AI-assisted workflows throughout their development lifecycle.

## Main capabilities

| Area | What Atlas provides |
| --- | --- |
| **Workflow exploration** | Interactive state and transition graphs, stage-based and network layouts, search, selection, zoom, pan and a minimap. |
| **Structural route tracing** | Walk declared branches and highlight their paths without executing guards, capabilities or workflow operations. |
| **Semantic inspection** | Explore capabilities, policies, predicates, invariants, knowledge, dependencies, schemas, signals, pure operations, data providers, parallel batches and extensions. |
| **Assurance** | Examine recorded issues, blockers, warnings, dependencies and declared release eligibility. |
| **Source provenance** | Navigate source references and Markdown line ranges; inspect source coverage and verify the attached source digest when available. |
| **Workflow catalog** | Search shared workflow definitions, browse immutable revisions and inspect revision-scoped data using server-rendered views. |
| **Revision comparison** | Identify added, removed and modified states and changes to top-level FWIR properties. |

### Three ways to explore

- **Catalog exploration:** Browse stored workflow revisions and retrieve inspection views through the Fuddle and Native layers. A stored revision can also be loaded into the interactive graph explorer.
- **Local exploration:** Open an FWIR JSON file directly in the browser and optionally attach its original Markdown source. This mode does not upload the selected files to EasyWordy.
- **Stateless server review:** Explicitly submit a bounded FWIR JSON document for server-side inspection without adding it to the persistent catalog. This mode sends the submitted JSON to the server.

The local explorer is particularly useful for inspecting newly generated specimens before adding them to a shared development catalog. Its client-side semantic rendering is an intentional exception to the server-side Wapp model, preserving local document handling.

## Atlas within Skills Factory

Skills Factory develops the foundations for representing, engineering and operationalizing AI-assisted skills and workflows. Atlas is its visual inspection and review instrument.

The related concepts have distinct responsibilities:

| Concept | Responsibility |
| --- | --- |
| **Source knowledge** | Human-authored skill definitions, instructions and supporting material. |
| **FWL — FUDD Workflow Language** | Human-oriented, structured workflow authoring. |
| **FWIR — FUDD Workflow Intermediate Representation** | Machine-readable workflow structure, semantics, declarations and provenance. |
| **FWIR Atlas** | Exploration, inspection, review and comparison of FWIR artifacts. |
| **Compiler and validation tooling** | Formal checking, capability binding and executable lowering. |
| **WfOrch — Workflow Orchestration Engine** | Workflow execution infrastructure, including hierarchical finite-state-machine concepts. |

```mermaid
flowchart LR
    S[Source knowledge] --> I[FWIR artifacts]
    L[FWL authoring] --> I
    I --> A[FWIR Atlas]
    I --> C[Validation and compilation]
    C --> W[WfOrch execution]
```

This is a conceptual view of the ecosystem, not a claim that every integration is already operational. Atlas does not compile FWL, execute workflows or certify their correctness. A structural route walk is not a simulation of runtime behavior, and recorded release eligibility is not an independent Atlas verdict.

## Application architecture

Atlas is a **Wapp**, a web application developed for the [EasyWordy](https://github.com/whatsupfudd/easywordy) execution environment using the [Fuddle](https://github.com/whatsupfudd/fuddle-lang) application model.

The central principle is to **execute application logic and construct HTML on the server, while keeping browser-side code focused on the interactions and graphical operations that benefit from local execution.**

Unlike a conventional client-rendered SPA, the browser does not need a parallel implementation of the server's catalog logic, database models or rendering rules. Initial page construction and subsequent dynamic rendering use the same functional HTML component model.

### Initial page construction

`BuildPage.elm` registers the initial page builder. Reusable Fuddle components compose the Atlas application within the standard `RootLayout` and `MainFrame` scaffolding. The resulting HTML and page resources are published using the EasyWordy deployment infrastructure.

### Dynamic interactions: HTMX over WebSockets

For server-backed operations, Fuddle components declare their interactions through `Html.Htmx`. EasyWordy's shared browser integration carries invocations over an established WebSocket connection. `DynRoutes` dispatches the corresponding server-side Fuddle function.

A dynamic function can return HTML immediately (`Forward`) or invoke a Native Haskell operation (`ExecNative`). In the latter case, a registered Fuddle continuation decodes the Native result and constructs the appropriate HTML fragment. EasyWordy delivers it to the browser, where the HTMX integration applies the targeted DOM update.

```mermaid
sequenceDiagram
    participant B as Browser / HTMX
    participant E as EasyWordy
    participant F as Fuddle / DynRoutes
    participant N as Native Haskell
    participant D as PostgreSQL
    B->>E: Dynamic invocation over WebSocket
    E->>F: Dispatch registered action
    opt Data-dependent operation
        F->>N: ExecNative (typed JSON parameters)
        N->>D: Parameterized query via Hasql
        D-->>N: Revision-scoped data
        N-->>F: Native result via continuation
    end
    F-->>E: Rendered HTML fragment (Forward)
    E-->>B: HTML update over WebSocket
    Note over B: HTMX applies targeted DOM swap
```

The dynamic function associations are declared in [`fwirAtlas.yaml`](fwirAtlas.yaml). The Wapp does not need to implement its own WebSocket protocol or a separate application REST API for these interactions. JSON is used at the Fuddle–Native boundary for data exchange; HTML is the normal response to the browser for server-driven views.

### Division of responsibilities

| Layer | Technology | Role |
| --- | --- | --- |
| Application composition and rendering | Fuddle, currently using Elm 0.19.1 | Typed domain structures, reusable HTML components, static pages, dynamic actions and continuations. |
| Web application runtime | EasyWordy | Application hosting, session infrastructure, function dispatch and Native integration. |
| Browser interaction | HTMX over WebSockets | Declarative invocations and targeted HTML fragment updates. |
| Data access and projections | Native Haskell, Aeson, Hasql, Hasql-TH | Request validation, revision-scoped reads and workflow inspection projections. |
| Persistence | PostgreSQL | Immutable FWIR revisions, source artifacts, digests and shared catalog access. |
| Specialized browser functionality | JavaScript, SVG, Canvas, CSS | Graph layout and rendering, camera and pointer interaction, local files, clipboard, theme and responsive panels. |

Fuddle is currently implemented through ordinary Elm syntax and the transitional [Fuddle support libraries](https://github.com/whatsupfudd/fd_earlysup), including `Html.String`, `Html.StaticRender`, `FunctionRouter` and `Html.Htmx`. This is not the conventional browser-side Elm Architecture: Elm is used here to implement the Fuddle server-side rendering and execution model.

## Repository organization

```text
ai_fwiratlas/
├── Wapp/
│   ├── elm.json
│   ├── resources/
│   │   ├── css/atlas.css
│   │   └── js/atlas-browser.js
│   └── wapp/
│       ├── BuildPage.elm
│       ├── DynRoutes.elm
│       ├── RootLayout.elm
│       ├── Intl/
│       └── FwirAtlas/
│           ├── Config.elm
│           ├── MainFrame.elm
│           ├── Pages/
│           ├── Components/
│           ├── Domain/
│           └── Actions/
├── Native/
│   ├── package.yaml
│   ├── stack.yaml
│   ├── src/Wapp/Apps/FwirAtlas/
│   ├── sql/
│   ├── tools/
│   └── test/
├── scripts/
├── tests/
├── fwirAtlas.yaml
└── project.sh
```

Suggested starting points for developers:

| To understand... | Start here |
| --- | --- |
| Page construction | [`BuildPage.elm`](Wapp/wapp/BuildPage.elm), [`Pages/Atlas.elm`](Wapp/wapp/FwirAtlas/Pages/Atlas.elm) |
| Dynamic routing and continuation handling | [`DynRoutes.elm`](Wapp/wapp/DynRoutes.elm), [`Actions/Catalog.elm`](Wapp/wapp/FwirAtlas/Actions/Catalog.elm) |
| HTMX-connected HTML components | [`Components/Catalog.elm`](Wapp/wapp/FwirAtlas/Components/Catalog.elm) |
| Interactive graph and local explorer | [`atlas-browser.js`](Wapp/resources/js/atlas-browser.js) |
| Native operation and database boundaries | [`Ops.hs`](Native/src/Wapp/Apps/FwirAtlas/Ops.hs), [`Statements.hs`](Native/src/Wapp/Apps/FwirAtlas/Statements.hs) |
| FWIR inspection and comparison logic | [`Projection.hs`](Native/src/Wapp/Apps/FwirAtlas/Projection.hs) |

## Getting started

Atlas is intended to be built and hosted within an EasyWordy/FUDD development workspace. It is not a standalone Node.js application.

### Development requirements

- EasyWordy and its shared Wapp runtime, with a compatible Native loader and `ew-general` library.
- Elm 0.19.1 and the local Fuddle/HTML rendering libraries referenced by [`Wapp/elm.json`](Wapp/elm.json).
- GHC and Stack using the same package universe and shared-library build configuration as the EasyWordy host.
- PostgreSQL 14 or later, `psql` and Python 3 for the development catalog and fixture tooling.

### Build and deploy

```sh
git clone https://github.com/whatsupfudd/ai_fwiratlas.git
cd ai_fwiratlas
```

1. Resolve the FUDD workspace paths in `Wapp/elm.json` and `Native/stack.yaml`.
2. Initialize a disposable PostgreSQL database using [`Native/sql/001_catalog.sql`](Native/sql/001_catalog.sql) as a migration administrator. Provision a separate restricted Wapp login with the `atlas_shared_reader` role; do not use the schema owner as the Wapp login.
3. Build and test `fwir-atlas-native` within the host-compatible Stack environment. Verify the Native registration adapter against the installed loader before publishing the shared library under the `fwiratlas` identifier.
4. Compile `BuildPage` and `DynRoutes` using the existing FUDD Wapp build process. Render the `atlas` static entry point to `app/index.html`, publish `js/dynRouter.js` and the page resources.
5. Configure the application UUID, resource/API locations, deployment root and database connection in the Wapp configuration. Supply real credentials through the approved deployment mechanism. Register `fwirAtlas.yaml` with EasyWordy, keeping `DynRoutes` as the first library.

The Native library's compiler, package IDs, RTS and ABI must be compatible with the host. The checked-in workspace paths and deployment configuration are not portable defaults.

### Explore the example workflow

The repository provides two example FWIR revisions: [`tests/specimen.json`](tests/specimen.json) and [`tests/specimen-rev2.json`](tests/specimen-rev2.json), together with [`tests/SKILL.md`](tests/SKILL.md).

Open the first JSON file in the Wapp, attach the Markdown source, select a state and walk the declared routes. The Semantics, Assurance and Source views provide complementary perspectives on the same specification.

To exercise the persistent catalog, import the fixtures using the trusted administrative utility. For example, from the project root using Bash and an administrator's configured database connection:

```sh
set -o pipefail
python3 Native/tools/import_revision.py atlas-smoke \
  11111111-1111-4111-8111-111111111111 \
  22222222-2222-4222-8222-222222222222 1 tests/specimen.json \
  --source tests/SKILL.md --share | psql -X -v ON_ERROR_STOP=1 atlas_catalog

python3 Native/tools/import_revision.py atlas-smoke \
  11111111-1111-4111-8111-111111111111 \
  33333333-3333-4333-8333-333333333333 2 tests/specimen-rev2.json \
  --source tests/SKILL.md --share | psql -X -v ON_ERROR_STOP=1 atlas_catalog
```

In Atlas, open **Catalog & server review**, browse the shared catalog, inspect the example workflow and compare its revisions. Use only non-confidential test specimens with `--share`.

## Current development status

Atlas is under active development. The repository contains the interactive explorer and server-side Wapp implementation, with a read-only Native catalog and initial revision comparison functionality. It targets the FWIR v0.1 specimen structure; it is not a complete normative FWIR validator.

The persistent catalog currently uses an isolated integration schema rather than the authoritative Skills Factory catalog. Its shared-revision access model is intended for non-confidential development data. Private or multi-tenant deployment requires trusted principal propagation from EasyWordy, revision-level authorization and review of server logging. Local inspection does not submit selected files; explicit server review does.

Structural comparisons can include changes to metadata and provenance and do not establish executable or semantic equivalence. The supplied contract checks, browser smoke tests, Haskell projection tests and SQL assertions are intended to support integration verification. A compatible build, Native ABI loading, database permissions and live WebSocket fragment updates must be verified in the target environment before production deployment.

Further development focuses on authoritative Skills Factory revision integration, richer source and validation evidence, finer-grained server-rendered inspection views, semantic workflow comparison and links to compiled and executable workflow artifacts.

## Related projects

- [EasyWordy](https://github.com/whatsupfudd/easywordy) — Wapp hosting and execution infrastructure.
- [Fuddle language](https://github.com/whatsupfudd/fuddle-lang) — functional application language development.
- [Fuddle compiler](https://github.com/whatsupfudd/fuddle-compiler) — dedicated Fuddle compilation tooling under development.
- [Fuddle early support libraries](https://github.com/whatsupfudd/fd_earlysup) — transitional Elm-based Wapp development support.
- [AI HFSM](https://github.com/whatsupfudd/ai_hfsm) — workflow orchestration and hierarchical state-machine demonstration work.
- [HBDoc](https://github.com/whatsupfudd/01_HBDoc) — structured knowledge and document management.

---

FWIR Atlas is part of the FUDD ecosystem's effort to make AI-assisted systems more structured, understandable and amenable to rigorous software engineering.
