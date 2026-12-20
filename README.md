# XTS

A TypeScript 7.1 compiler and modern JavaScript/TypeScript toolchain written in XSH.

XTS is a Tier 2 flagship dogfooding project for XSH. Its target is the current Bun generation, with tsrs and Microsoft's TypeScript 7.1 as compiler references. The long-term performance objective is at least 80% of the relevant Bun and tsrs throughput on equivalent work. Native Linux amd64 and arm64 are primary.

**Status:** planning; no implementation or performance claims yet.

Start at [the roadmap](docs/roadmap.md). It specifies frozen donor revisions, architecture, feasibility-first milestones, dependency-driven parallel lanes, conformance, benchmarking, and the XSH producer feedback loop. Substantial runtime/compiler R&D follows measured feasibility rather than blocking conventional ports.

Development follows the [Fleet Creed](https://github.com/laputa-systems/stuff/blob/main/docs/charter.md) and [XSH charter](https://github.com/laputa-systems/xsh/blob/master/docs/charter.md). See [AGENTS.md](AGENTS.md) for dispatch and integration rules.
