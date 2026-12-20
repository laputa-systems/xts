# Compatibility inventory progress

`../compatibility.json` inventories the pinned tsrs crate manifests, not test cases or implemented XTS features. `test_count: null` and `applicability: unreviewed` mean unknown. Reproduce its source count and crate paths with:

```sh
gh api 'repos/oxc-project/tsrs/git/trees/6afe14935b68a2d61e71cbeb7307605a4590d003?recursive=1' | jaq '{truncated, entries:(.tree|length), crates:[.tree[] | select(.path | test("^crates/[^/]+/Cargo.toml$")) | .path]}'
```

The tree returned `truncated: false`, 4,773 entries and 38 crate manifests. Bun and Microsoft TypeScript recursive GitHub trees returned `truncated: true`; their returned counts are not complete inventories. Walk subtrees or acquire complete pinned sources before assigning their counts. Bun commands, options, APIs, test families, baseline variants, licensing of individual inputs, and XSH gaps remain unreviewed. Repository-level SPDX metadata alone does not establish rights for all included fixtures, declarations, assets or dependencies. Bun's GitHub repository license metadata returned `NOASSERTION`; review its actual license files before reuse.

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
