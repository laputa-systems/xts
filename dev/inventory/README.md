# Source inventory

The compatibility manifest distinguishes discovered files from executable cases. Counts refer to Bun test files and Microsoft baseline files. Test cardinality remains null until a harness expands variants. The Bun lists are source discovery aids. Command filenames include internal helpers, flag mentions include documentation, and declaration names include interfaces. They do not prove CLI or API support.

The tsrs tree at the manifest commit has 4,773 entries and 38 crate manifests. Recheck with `gh api 'repos/oxc-project/tsrs/git/trees/6afe14935b68a2d61e71cbeb7307605a4590d003?recursive=1'` and verify `truncated` is false. The Bun and Microsoft root trees truncate. Use their full codeload archives, verified against the manifest digests. From the repository root with those archives in .work/tmp as bun.tgz and ts.tgz, reproduce the census with the following commands.

```sh
b=bun-bf1961009cf0044c2ddaa485fd3fc911d8d720bf
d=.work/tmp
export LC_ALL=C
tar -tzf "$d/bun.tgz" > "$d/bun.list"
tar -tzf "$d/ts.tgz" > "$d/ts.list"
tar -xOf "$d/bun.tgz" "$b/src/runtime/cli/Arguments.rs" "$b/src/runtime/cli/mod.rs" > "$d/args.rs"
tar -xOf "$d/bun.tgz" "$b/packages/bun-types/bun.d.ts" > "$d/bun.d.ts"
rg '^[^/]+/src/runtime/cli/[^/]*_command.rs$' "$d/bun.list" | awk -F/ '{sub(/_command.rs$/,"",$5);print $5}' | sort -u > "$d/commands"
rg -o -- '--[a-z][a-z0-9-]+' "$d/args.rs" | sort -u > "$d/flags"
rg -o '^  (function|class|const|interface|type) [a-zA-Z0-9_$]+' "$d/bun.d.ts" | awk '{print $2}' | sort -u > "$d/api"
rg '^[^/]+/test/[^/]+/.*\.test\.[jt]sx?$' "$d/bun.list" | cut -d/ -f3 > "$d/families"
rg '^[^/]+/tsc/testdata/baselines/reference/[^/]+/.+[^/]$' "$d/ts.list" | cut -d/ -f6 > "$d/baselines"
jaq --rawfile commands "$d/commands" --rawfile flags "$d/flags" --rawfile api "$d/api" --rawfile tests "$d/families" --rawfile baselines "$d/baselines" -f dev/inventory/census.jaq dev/compatibility.json > "$d/rebuilt.json"
cmp dev/compatibility.json "$d/rebuilt.json"
```

Bun LICENSE.md identifies the core as MIT and separately covers WebKit and JavaScriptCore. No upstream implementations, fixtures or binary assets are distributed here. Review individual notices before importing any such inputs. XTS's original fixture uses the byte ranges and program identities described in tsrs docs/PORTING.md and crates/tsrs_core/src/text.rs. The narrow relation and binding checks follow the responsibilities of tsrs_checker/src/relater_1.rs and tsrs_binder/src/binder.rs. The independent Go control models the fixture and is not an extracted donor.

Candidate project pins below are selection inputs, not qualified benchmark fixtures. Development and held-out assignments are provisional until dependency snapshots, configs, licenses and independence are reviewed; no sources, outputs, benchmark baselines or artifact hashes have been acquired. The Microsoft TypeScript pinned corpus is separately specified by the roadmap.

| Project | Commit | Candidate split | GitHub repository license metadata |
| --- | --- | --- | --- |
| colinhacks/zod | a68a1aee7b3b4c189bac19680dd6f0a1ac9e9e9f | development | MIT |
| trpc/trpc | cc244082da130563811707d8d3bd0bbfef1c99dd | development | MIT |
| microsoft/vscode | 7c72ad73f2ddda8ff3036e6e7ec7d6e1e5e7295e | held-out candidate | MIT |
| facebook/react | b8346a23d1f3d2d9343c87efcae3bd9421cd3047 | held-out candidate | MIT |

## Existing code leads

This is a discovery pass, not an exhaustive library audit or an assertion that these are usable at the admitted XSH pin. Verify contracts, tests, licensing and runtime compatibility before reuse.

- Big Pile checkout `878aa0d9256f4997c14e1a9da5ebc00f355c51b4`: inspect `projects/` for XSH components.
- xmcp checkout `16e8ce662edde00d8f45220e3a7e473571b67676`: `mcp/http.xsh`, `mcp/url.xsh` and `mcp/headers.xsh` are possible networking and URL leads.
- Buildlib checkout `5cfb3699846eb86397a7552388be7456ff20d3c1`: `scripts/tasks.xsh` is a build-task lead. This source head is not an attestation of the roadmap's admitted Buildlib artifact.
- Stuff checkout `c3ff6e71365920866953f4ce9116f9422f2e8c9a`: `crates/mynpm` is Rust, reference-only under the XTS implementation rules; `tests/fixtures/mynpm` contains potentially useful protocol and lockfile fixture leads, subject to separate license review.
