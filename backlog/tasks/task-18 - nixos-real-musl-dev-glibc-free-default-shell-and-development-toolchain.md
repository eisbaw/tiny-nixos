---
id: TASK-18
title: 'nixos-real-musl-dev: glibc-free default shell and development toolchain'
status: In Progress
assignee: []
created_date: '2026-12-11T19:14:00Z'
updated_date: '2026-12-11T19:16:00Z'
labels: []
dependencies: []
ordinal: 36000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Create a separate self-contained variant with musl-default package selection for ordinary nix-shell -p, a glibc-free application AND build-tool closure, and preserved real NixOS rebuild/generation semantics. Obtain a model-panel review of the bootstrap and validation plan before implementation. Do not change existing variants or publish automatically.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Reviewed plan explicitly resolves x86-64 musl-native bootstrap and package-selection boundaries, with source-based feasibility evidence
- [ ] #2 Self-contained nixos-real-musl-dev folder and root flake/justfile/README integration preserve existing variants
- [ ] #3 Ordinary and pure nix-shell -p, C compilation and a source build work using musl-default packages without glibc in provisioned package/tool closures
- [ ] #4 Store verification, authentication, sandboxed non-root builds, local nixos-rebuild, generation boot and rollback pass
- [ ] #5 Raw writable ext4 bytes, uncompressed NAR closure, and later source/tool/scratch growth measured separately; no registered-store mutation, hidden storage or disabled tests
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
# TASK-18: nixos-real-musl-dev — plan for model-panel review

## Decision and scope
Create a separate self-contained folder/flake package/check, leaving all eleven existing variants unchanged. Base it on the tested nixos-real musl configuration at 1d50228 (353 MiB raw ext4; 185,742,760 B NAR). Normal `nix-shell -p hello`, its `--pure` form, C compilation, a source-built package, and local NixOS rebuild must use a default musl package set with no glibc runtime OR build-tool store paths. Preserve sandboxed multi-user Nix, HTTPS, authentication, immutable store hashes, persistent generations, switch/boot/rollback. This is a development variant; required SDK/seed bytes are real costs, not concealed savings.

The guarantee covers default imports and transitive closures exercised by the documented supported workflows, not arbitrary user expressions explicitly importing stock GNU nixpkgs or proprietary binaries. Unsupported packages must fail honestly, not fall back to GNU. Do not claim every nixpkgs package supports musl. Global selection is a package-set/platform boundary, not `glibc = musl` ABI substitution.

## Source-grounded starting facts
- nixos-real/default.nix uses eval-config for a musl host with a GNU build platform. This correctly produces a musl OS but permits GNU native build tools.
- nix-shell's src/nix/nix-build/nix-build.cc creates a runCommandCC environment from `import <nixpkgs> args` and independently picks `(import <nixpkgs> {}).bashInteractive`. Both must select the musl package set.
- NixOS nixpkgs.overlays do not globally alter arbitrary independent nix-shell imports. Guest package selection needs an explicit managed default entry, with the raw source still available separately.
- pkgsCross.musl64 alone leaves GNU build tools. Native musl import on x86-64 has no shipped bootstrap entry: pkgs/stdenv/linux/default.nix table.musl lists ARM only.
- That same file accepts `config.replaceBootstrapFiles`; the absent-platform `files` expression may remain lazy if the override ignores its argument. pkgs/stdenv/linux/make-bootstrap-tools.nix supports supplied pkgs and emits bootstrapFiles, bootstrapTools and a test. This is a promising bootstrap seam, NOT yet verified.

## Proposed stages (feasibility first)
1. Prove the x86-64 native musl toolchain seed outside the VM before copying a new variant. Prefer generate genuine musl bootstrapFiles using the existing make-bootstrap-tools on a GNU-build/musl-host package set, then import native musl nixpkgs with localSystem musl and an explicit replaceBootstrapFiles override. Inspect emitted GCC/binutils/tool ELF interpreters, dynamic dependencies, registered references, test-bootstrap-tools, and native stdenv's build/host/target platforms. Verify the compiler actually runs on musl and emits musl executables. Host GNU bootstrap dependencies are allowed on the build machine only; none may enter the guest/store closures. Reject cross-compiler relabeling, binary mutation/grafting, and swapping libc without rebuilding. If this seam cannot work, report the exact blocker and an evidence-backed alternative before committing to a large world rebuild.
2. Establish one coherent musl-native package-set constructor, feeding both the guest default nix-shell import and local NixOS evaluation. Reuse necessary target fixes from nixos-real/musl.nix but adjust native versus cross assumptions explicitly. Keep raw pinned nixpkgs accessible under a separate name/path so `nixos-rebuild` source/module lookup still works; audit `<nixpkgs/nixos>` lookup and channel update semantics rather than masking breakage. Select the same package set for bashInteractive, runCommandCC/stdenv, helpers and NixOS package builds. System-wide managed defaults should work for root and an unprivileged user, not just an exported variable in a test shell. Explain the boundary for flakes/pure explicit imports.
3. Add nixos-real-musl-dev/ with its own copied source files, pin, module, bootstrap/default-package-set helper, image/cache/check, README and commented/grouped justfile. No sibling imports or binary blobs in Git. Include whatever audited seed/SDK is needed to make package provisioning genuinely glibc-free; measure this explicitly. Prefer use the provided bootstrap hooks over a fork of nixpkgs or a synthetic replacement stdenv. Root owns small flake/justfile/README integration after the variant seam is ready.
4. Extend regression gates: initial closure AND initrd, provisioned shell closures, compiled executables, source-build inputs/outputs and rebuilt generation all audited for glibc names/interpreters/GLIBC_ symbols and native shebang/store-reference leaks. Static ELF provenance must also be checked. Force at least one fresh source derivation, not merely cached hello. Run ordinary and pure shells as root and a non-root caller; C binary loader must be musl. Test a later channel update/import to ensure it cannot silently revert defaults. Reuse positive/negative password tests, sandbox/store verification, three offline boots and five online boots (edited config rebuild, boot new generation, rollback). Existing GNU default is the negative audit control.
5. Report exact raw disk/NAR bytes, seeded SDK size, later downloads, peak scratch/inode/disk/RAM demand, cold/cache build behavior, limitations and all failures. Keep root uncompressed ext4; compressed initrd and ordinary bzImage remain disclosed. No tests disabled, no post-registration mutation, no hidden host sidecars, no broad GC. Pin/root outputs and clean only known session scratch.

## Review request
Assess whether the bootstrap seam is sound and the package-set boundary really removes GNU tools from guest development. Cite pinned source rather than assuming musl import or an overlay solves it. Identify concrete failure mechanisms, smallest corrections, test loopholes, and whether dev-tool seeding is necessary. Recommend the minimum complete implementation sequence; distinguish proven facts from experiments. Review only: no edits, builds, commits, nested agents, publication or peer reports. Read-only nix evaluation is permitted. Return a bounded cited report.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Plan review uses two model advisors (Opus and Sol), at most two passes; no implementation starts before parent disposition of feasibility and contract findings.
<!-- SECTION:NOTES:END -->
