---
name: "lazy-tree-layout"
description: "Apply lazy-tree layout to source trees: one node per design element, holding its own design code, design doc, test code and test doc as siblings; a directory appears only when that node needs a second file, and a directory holding a single file (including one holding only mod.rs / __init__.py / index.ts) is illegal. Use when auditing file organization or deciding where a new source file, test or doc belongs, when asked \"should this be a folder\", when docs or tests sit in a parallel tree beside the code, when a folder contains only mod.rs / __init__.py / index.ts, when asked why the rule is called \"lazy tree\", or when creating, splitting, or flattening a module in Rust, Python, TypeScript/JS, Scala, Lua, Go, Java/Kotlin, or C/C++. Depth that names a concept is preferred over flatness: a directory holding only tens of lines is still correct when its name is a concept a person says aloud, while a level named `misc`, `helpers` or `part2` is not."
version: 11
created: "2026-10-22"
updated: "2026-11-09"
---
## The Rule
**A node is one design element. Its facets are siblings in that node: design code, design doc, test code, test doc.** No facet of an element is stored anywhere else -- no parallel `tests/` tree, no parallel `docs/` tree. Design, test and doc change in the same commit or they drift apart.

A directory appears only when the node needs a second file -- another facet, a second design element, or a submodule. It never exists to hold a single file, and never exists to separate code from its doc or test.

**Size never decides.** What makes a node "need a second file" is the concept it names, not the length of the file it holds. A level whose name is a concept a person would say out loud (`interface/id`, "the interface id") is legitimate even when its `mod.rs` holds tens of lines; a level whose name is `misc`, `helpers` or `part2` is not, however much text it relieves. Depth follows the concept tree -- `id`, `interface`, `pair`, `runner` -- and every level is a noun someone says aloud. A small file at a truthful path beats a large file whose path hides two concepts; neither problem is fixed by a directory that only makes a file shorter.

Everything below is derived from that one rule, not extra rules:

- **The root node is the whole project**, so its test facet is the integration-test set: `tests/` at the project root. Anything called an IT is by definition the root's tests.
- **FS/AS describe a level**, so they sit at that level: `index.typ` in the node, `docs/arch.typ` at the root.
- **DS/TS describe one artifact**, so they share its stem: `aaa.scala` + `aaa.typ` + `aaa.lua`. A doc that is inline in the code (`///`, `/** */`, docstring) is the same facet, just virtual.
- **`tests/` inside a module is not a second rule either**: when one element's cases decompose into several files, they are that facet growing, still inside its node.

## Why it is called "lazy"
"Lazy" is lazy evaluation: the directory is created **on demand**, never in anticipation. A new module is a leaf (`config.rs`); the branch (`config/`) comes into existence only when a second file actually needs it, and collapses back to a leaf when that file goes away. "On demand" means a second file a concept asks for, not a file that has grown long -- a split that names a concept is not anticipation. "Tree" is just the leaf/branch vocabulary.

The name is a mnemonic, not a technical term, and "lazy" already means deferred *loading* in this domain (`lazy-load`, `lazyInitialization`), so the phrase can be misread as a runtime property. Lead with the rule; treat the name as a label. "Growing-tree layout" was the rejected alternative -- same mechanic, seen from the other direction.

## Worked Example (Rust)
A new module is one file, and **no folder**:

```
src/
├── main.rs
└── config.rs          # mod config;
```

That is the *first* step, not the goal. As soon as the element needs a second file -- its own tests, a submodule, a second concept -- the folder appears, even when the resulting `mod.rs` is only a few tens of lines.

The eager habit the name rejects -- structure allocated for a file that does not exist yet:

```
src/
└── config/
    └── mod.rs         # illegal unary branch
```

A second file genuinely arrives, so the node is forced to branch:

```bash
git mv src/config.rs src/config/mod.rs    # content unchanged
```
```
src/
├── main.rs
└── config/
    ├── mod.rs         # mod schema;
    └── schema.rs
```

The parent still says `mod config;` -- Rust resolves it to either spelling, so growing the branch is **content-free at the parent**. Only the filesystem moved, and `git mv` keeps it a rename (R) instead of delete+add.

It shrinks the same way -- collapse innermost first, then re-check the parent:

```bash
git mv src/config/mod.rs src/config.rs && rmdir src/config
```

## Read-only file-organization audit

Use this mode for 'audit file organization', 'audit lazy-tree layout', or a repo layout review. It reports paths and ownership, not correctness, performance, over-engineering or module coupling; use `ponytail-modularity-audit` when a dependency or change scenario is needed to establish the real boundary. The procedure and verification sections below apply to authorized layout changes, not this read-only audit.

1. Scope the named design element or subtree. If asked for a whole repo, map its conceptual nodes and facets, then split any node too large to check reliably into its children. Divide by concepts, not file count or directory depth; inspect the parent's ownership before its children.
2. At each leaf, check naming, colocated code/docs/tests, branch versus leaf, and actual language/build-tool constraints using the rule and language mapping here. Confirm apparent unary branches are real module nodes, not intent directories, generated trees, Rust's legal `foo.rs` + `foo/` mirror, or tool-imposed layouts. A long file or deep path alone is not a finding.
3. After each leaf, write a Markdown summary in a unique notes directory outside the audited repo (or a user-specified report path): node and paths checked, concrete path:line evidence and smallest layout fix for each violation, checked/partial/unread status, accepted exceptions, and unanswered ownership questions. Record 'no findings in checked scope' when appropriate; do not rely on conversation context for summaries.
4. Revisit each parent after its children: check where facets and children belong across boundaries, write a parent summary, then combine the written summaries upward. Deduplicate shared root causes, state unexamined nodes and unresolved questions, and present a final read-only report. Do not rename files, edit docs, or add CI checks unless separately requested.

## Procedure
1. Identify what counts as one design element in this language and what its facets are: design code, design doc, test code, test doc. A conventional directory entry file (Rust `mod.rs`, Python `__init__.py`, TypeScript `index.ts`, Nix `default.nix`) is just one facet spelling, not a reason to create a directory on its own.
2. Start with the element's first file at the parent level. Never pre-create a directory for later. Flat-first describes the one-file stage, not permission to leave a module and its new external test as a flat pair.
3. Grow in one step when the second file genuinely arrives: `git mv foo.rs foo/main.rs` (or `foo/mod.rs`, `foo/index.ts`) and add the sibling facet. **Nix counterexample:** `usr/proxy-port.nix` beside `usr/proxy-port.test.nix` is wrong; use `usr/proxy-port/default.nix` and `usr/proxy-port/test.nix`. The test is the second facet that creates the directory, even for a tiny module. Update callers to import the directory; the colocated test imports `./.`. The element's outward name does not change.
4. Put every facet in that node. Never move a test into a parallel `tests/` tree or a doc into a parallel `docs/` tree to keep the source directory clean.
5. Place level docs where the level is: one `index.typ` (or `index.md`) per node that needs a FS/AS, `docs/arch.typ` at the root.
6. When cleaning up an existing tree, collapse innermost-first: a directory holding a single file, or holding only the branch marker, becomes `<dir>.<ext>` (or a stem group) at the parent. After each collapse, re-check the parent, which may now be unary too.
7. Fix what the rename changes: Rust needs nothing (`mod foo;` resolves to either spelling); Python changes import semantics from module to package; TypeScript changes `./foo` to `./foo/index`; Chisel/Scala package declarations must match the new directory; build files that list sources may need updating.
8. Record the rule once in the project's contributor/agent doc and add the unary check to CI if CI exists. A rule with no check drifts.
## Naming
Two schemes, both valid, chosen per node -- do not mix them inside one node:

- **Stem naming** -- several design elements in one node, each element's facets carry the element's stem: `aaa.scala`, `aaa.typ`, `aaa.lua` beside `bbb.scala`, `bbb.typ`, `bbb.lua`.
- **Role naming** -- the node has one primary element, so facets are named by role: `main.scala` (or `mod.rs`), `index.typ`, `test.lua`, `test.rs`.

Converting between them is a mechanical rename with no content change, and both directions show up in diffs, so keep such renames in their own commit.

For declaration and module names, apply `naming-audit`'s fully qualified naming rule: avoid repeating meaning already supplied by the enclosing namespace (`json.Value`, not `json.JsonValue`). Count file/directory names as namespace context only where the language makes them part of qualification; filesystem nesting alone does not establish a namespace.
## Pitfalls
- Creating `foo/mod.rs` or `foo/main.scala` first and adding the sibling facet later -- this is the rule's whole point, and the most common violation.
- **Refusing a split because the new file would be small.** Tens of lines is a normal size for a node that names one concept. The question is whether the level's name is a concept, never whether the file is long enough to deserve it.
- **Measuring the rule in lines.** "This file is 300 lines, split it" produces `misc/`, `helpers/` and `part2` levels that name nothing, and the 200-line file that stays whole is not a violation. Split when a second concept appears; flatten when one disappears -- never to hit a line target.
- Sending a test or a doc to a parallel `tests/` or `docs/` tree "to keep src/ tidy" -- the exact opposite of colocating.
- Reading "IT at root" as the rule and then mirroring it into a new parallel tree for every module.
- Using `mv` instead of `git mv`, so history shows delete+add instead of a rename.
- Rust: `foo.rs` and `foo/mod.rs` for the same module cannot coexist; a half-finished rename does not build.
- Rust: the 2018+ mirror form `config.rs` **+** `config/schema.rs` is legal and **not** a unary-branch violation -- `config/` holds the leaf `schema`, and `config.rs` is the node's own facet. But mixing it with the `mod.rs` form in one crate destroys the "grown or not" signal, so pick one spelling per crate. The `mod.rs` form is what makes growth a single `git mv`.
- Python: `foo.py` and `foo/` both existing makes imports ambiguous; pick one before adding files.
- Collapsing a directory that holds one file but no branch marker (e.g. `docs/design.md`, `.github/workflows/`) -- the check is about module nodes, and intent dirs are legitimate.
- Applying the rule to generated or vendored trees, or to a build tool's forced test mirror (Maven/Gradle), where the layout is not yours to decide.
- Believing the spelling is stable: adding or deleting a sibling renames the module file. Both directions are mechanical, no content change, but they appear in diffs, so keep them in their own commit.
- Mixing stem and role naming in one node, so a reader cannot tell which files belong to the same element.

## Verification
1. Run the unary check over source dirs; expect no output (add `-path` prunes for intent dirs): `find src -mindepth 1 -type d | while read -r d; do [ "$(find "$d" -maxdepth 1 -type f | wc -l)" -eq 1 ] && [ -z "$(find "$d" -mindepth 1 -maxdepth 1 -type d)" ] && echo "unary: $d"; done`
2. Check every node holding design code has a doc facet: a same-stem sibling (`.typ` / `.md`), an `index.typ` in the node, or an inline doc comment. Missing doc is a finding, not a build error.
3. Check no test file sits outside the node of the code it tests, except the root `tests/` integration set.
4. Build and test the project; a half-applied rename shows up here immediately.
5. Check that git reports renames (R) rather than add+delete for the moved files.
6. Re-read the affected modules' imports/uses to confirm they still resolve (Python, TypeScript and Chisel package declarations are the ones that usually break).
7. Before proposing JavaScript/TypeScript test moves across a package root, check test discovery, TypeScript inclusion and dependency resolution from the proposed file location. Changing the runner's testDir or working directory does not by itself make the old package's node_modules available. Use a createRequire resolution probe where applicable; report the constraint during read-only audits, and verify the chosen arrangement before claiming an authorized move is complete.
## Language mapping
The rule is "one element = one filesystem node; its facets are siblings; a directory exists only when the node needs a second file". Only the facet spelling changes per language.

| Language | One element, one facet | One element with its facets | Branch marker |
| --- | --- | --- | --- |
| Rust | `foo.rs` | `foo.rs` + inline `///` doc + inline `#[cfg(test)]`; external: `foo.md`, `foo/tests.rs`. 2018+ alternative: `foo.rs` keeps the node and submodules go in `foo/` | `mod.rs`, or a `foo/` beside `foo.rs` |
| Python | `foo.py` | `foo.py` (docstring) + `foo.md` + `test_foo.py` sibling | `__init__.py` |
| TypeScript | `foo.ts` | `foo.ts` + TSDoc or `foo.md` + `foo.test.ts` sibling | `index.ts` |
| Scala / Chisel | `Aaa.scala` | `Aaa.scala` + `aaa.typ` doc sibling + `aaa.lua` test sibling | none (a package is a directory) |
| Lua | `aaa.lua` | `aaa.lua` + `aaa.typ` | none |
| Go | not applicable -- a package is a directory | `foo/` with `a.go`, `a_test.go` (the tool forces the test into the package dir) | none |
| Java / Kotlin | not applicable -- a package is a directory | `foo/A.java`; tests forced into the mirror tree unless the build tool allows otherwise | none |
| C / C++ | `foo.h` + `foo.cc` are two peers, not a group | `foo/` only when a third file appears | none |

Consequences of the last rows:

- **Go, Java, Kotlin** never produce a unary branch by accident, because the language forbids a file to be a package. Apply the rule as its inverse: do not create a new package/directory for a single file -- put the file in the parent package.
- **C/C++** a header/source pair is not a "module with tests"; it is two peers at the parent level. Do not create `foo/` for `foo.h` + `foo.cc`.
- **Rust and Python put unit tests inline**, so the test facet is often virtual and no file appears -- that is the facet being satisfied, not missing.

Out of scope: extraction toolchains that lift a doc out of code comments into a `.typ` file. The facet may be inline; how it is materialized is the project's business.

Names for review comments:

- **node** -- one design element and its facets (`aaa.scala` + `aaa.typ` + `aaa.lua`).
- **facet** -- design code, design doc, test code, test doc.
- **leaf** -- a node spelled as sibling files at the parent level (`foo.rs`, or the `aaa.*` group).
- **branch** -- a node that needed a directory (`foo/`).
- **conventional directory entry file** -- a file whose conventional name makes a tool select it when resolving a directory as a module, expression, or document (`mod.rs`, `default.nix`, `index.html`). It holds real content; the name alone does not justify a directory. This is our umbrella term, not a standard cross-tool name.
- **branch marker** -- the spelling or filesystem feature that distinguishes a branch from its leaf form (`foo/mod.rs` versus `foo.rs`, or `foo/` beside `foo.rs`). An entry file may serve this role, but not every entry file does.
- **unary branch** -- the illegal case: a directory holding one file, or only its `mod.rs` / `__init__.py` / `index.ts`.
- **growth rule** -- a directory appears only when the node needs a second file.
- **named level** -- a directory whose name is a concept a person says aloud (`interface/id`); the only kind worth creating, at any depth.
- **size rule** -- none. Depth follows the concept tree, never line count.
- **flat first** -- start as a leaf; converting to a branch is a later, mechanical refactor.
- **colocation violation** -- any facet living outside its node.

## Nix pin colocation
For migrating a parallel npins hierarchy into application-owned Nix module trees:

1. Move the existing sources.json unchanged beside its owning application's default.nix. Keep shared bootstrap pins and the generic generated npins loader at the repository root. Use npins --lock-file path/to/sources.json; directory-mode init/upgrade can overwrite the application's default.nix.
2. Provide the generic loader from a shared module imported by every host. Load application pins once at the application root, then use lib.modules.importApply to pass explicit local source arguments to children while retaining normal module arguments in a second function. Forward only the sources actually consumed; a dispatcher may receive a selected source set.
3. Search outside the application for consumers, especially packageOverrides, independently pinned package sets, native-extension Node ABI dependencies, and standalone tests. Localize an application-only package set without dropping its overlays or patches, and pass it explicitly where native builds require it.
4. Update every direct test import for curried modules. Avoid shadowing an injected src with a recursive let binding also called src; name a transformed result patchedSrc or slimSrc. Preserve existing feature selection and do not introduce per-leaf mkIf guards merely to relocate pins.
5. Compare both host profiles before and after: core/package derivations, extension file sources, generated settings and services. importApply wrappers may change merge order, so investigate differences rather than assuming identical configuration. Colocated test edits can change a package hash when its source is the whole local directory even if runtime files are unchanged. Check both module evaluations and affected package tests without activating the configuration.