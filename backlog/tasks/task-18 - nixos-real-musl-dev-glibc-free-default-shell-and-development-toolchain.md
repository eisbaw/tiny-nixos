---
id: TASK-18
title: 'nixos-real-musl-dev: glibc-free default shell and development toolchain'
status: In Progress
assignee: []
created_date: '2026-12-11T19:14:00Z'
updated_date: '2026-12-12T07:32:00Z'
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
- [x] #1 Reviewed plan explicitly resolves x86-64 musl-native bootstrap and package-selection boundaries, with source-based feasibility evidence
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
- pkgsCross.musl64 alone leaves GNU build tools. Correction from the two-advisor panel: the ARM-only binary-bootstrap table does NOT determine x86-64 bootstrap support. pkgs/stdenv/linux/stage0.nix selects minimal-bootstrap for x86-64 and uses gcc-latest and musl-static for a musl localSystem; bootstrapFiles is unused on that branch.
- Native localSystem musl evaluates with build=host=target=x86_64-unknown-linux-musl and minimal-bootstrap enabled. The standard stdenv and its GCC are cached. Use this supported route; do not generate custom bootstrapFiles or rely on replaceBootstrapFiles. Native package builds and their closures still require execution/audit proof.

## Proposed stages (feasibility first)
1. Prove the standard x86-64 native musl package set outside the VM before copying a new variant: import pinned nixpkgs with localSystem.config=x86_64-unknown-linux-musl, without bootstrap overrides. Realize stdenv, hello, bashInteractive, a fresh runCommandCC C probe and minimal-bootstrap.test. Inspect compiler/binutils/tool ELF interpreters, registered references, native stdenv build/host/target and the probe's actual execution. Audit output/runtime closures and guest-executed build inputs separately. The native standard bootstrap avoids the unnecessary GNU-cross archive route. Reject compiler relabeling, binary mutation/grafting and libc substitution. Report a precise blocker before a large world rebuild if feasibility fails.
2. Establish one coherent musl-native package-set constructor, feeding both the guest default nix-shell import and local NixOS evaluation with buildPlatform=hostPlatform=musl. Reuse necessary fixes but remove the GNU srcOnly import: unsecvars.h is source data extracted by musl tools, not a GNU runtime dependency. A managed /etc package-set wrapper imports the root's channel with localSystem musl, forwards raw nixos/lib/pkgs subdirectories and remains intact across updates of the pinned channel. Put it first in login NIX_PATH after stock channel initialization and in client nix.conf nix-path for environment-less callers; preserve channels without allowing them to silently override the managed default. Fix legacy system/localSystem argument collisions. Do not embed the whole nixpkgs source silently in the base image. Select the same package set for bashInteractive, runCommandCC/stdenv, helpers and NixOS package builds. Test root/non-root login, env -i, competing user channel and channel update. Explicit user GNU imports/flakes are outside this default-workflow guarantee.
3. Add nixos-real-musl-dev/ with its own copied source files, pin, module, bootstrap/default-package-set helper, image/cache/check, README and commented/grouped justfile. No sibling imports or binary blobs in Git. Include whatever audited seed/SDK is needed to make package provisioning genuinely glibc-free; measure this explicitly. Prefer use the provided bootstrap hooks over a fork of nixpkgs or a synthetic replacement stdenv. Root owns small flake/justfile/README integration after the variant seam is ready.
4. Extend regression gates: initial closure AND initrd, ALL valid guest store paths after provisioning/source-build/rebuild, compiled executables and realized guest-executed build inputs all audited for glibc names/interpreters/GLIBC_ symbols and native shebang/store-reference leaks. Classify glibc source tarballs/unsecvars.h as non-ELF data, not executable GNU tools. Static ELF provenance must also be checked, with negative controls for GNU dynamic ELF, GNU static ELF and a GNU interpreter shebang. Force at least one fresh source derivation, not merely cached hello. Run ordinary and pure shells as root and a non-root caller; C binary loader must be musl. Test a later channel update/import to ensure it cannot silently revert defaults. Reuse positive/negative password tests, sandbox/store verification, three offline boots and five online boots (edited config rebuild, boot new generation, rollback). Existing GNU default is the negative audit control.
5. Report exact raw disk/NAR bytes, seeded SDK size, later downloads, peak scratch/inode/disk/RAM demand, cold/cache build behavior, limitations and all failures. Keep root uncompressed ext4; compressed initrd and ordinary bzImage remain disclosed. No tests disabled, no post-registration mutation, no hidden host sidecars, no broad GC. Pin/root outputs and clean only known session scratch.

## Review request
Assess whether the bootstrap seam is sound and the package-set boundary really removes GNU tools from guest development. Cite pinned source rather than assuming musl import or an overlay solves it. Identify concrete failure mechanisms, smallest corrections, test loopholes, and whether dev-tool seeding is necessary. Recommend the minimum complete implementation sequence; distinguish proven facts from experiments. Review only: no edits, builds, commits, nested agents, publication or peer reports. Read-only nix evaluation is permitted. Return a bounded cited report.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Plan review uses two model advisors (Opus and Sol), at most two passes; no implementation starts before parent disposition of feasibility and contract findings.

# Model-panel disposition — TASK-18

Question: how to implement a separate real NixOS musl-development VM whose default shells, compiler/build inputs and guest rebuild remain glibc-free?

Roster: oracle on Opus 5.5 (fork/context-aware), reviewer on Sol 6.1 (fresh). No council-* profiles were available. Pass 1 workflow 7856c086-8be6-447d-bf65-7de7f0420f34; Opus e31a0df0-b5b6-4ddc-929c-7f843d2cc114, Sol 1494b2a4-0053-46c7-9dc8-dc069e5fe212. Two reports completed. One pass used out of a two-pass cap: there is no material disagreement warranting cross-examination.

Agreements accepted:
1. The initial bootstrap premise was wrong. On x86-64, pkgs/stdenv/linux/stage0.nix selects minimal-bootstrap, using gcc-latest and musl-static for native musl. The ARM-only binary bootstrap table is not forced on that branch. Drop replaceBootstrapFiles/custom archive generation. Parent source inspection and native evaluation confirm build=host=target=x86_64-unknown-linux-musl and isMinimalBootstrap=true.
2. Use the SAME native-musl package set for host-built NixOS and guest shells/rebuild. pkgsCross.musl64 outputs alone cannot certify guest build tools.
3. Managed package selection must precede user channels after login initialization and have a client nix.conf fallback for env -i. Preserve raw nixos/lib/pkgs directory lookup for nixos-rebuild. Explicit source/platform overrides, flakes and nix-env channel attributes are outside the default-workflow contract; no fallback to GNU for unsupported musl packages.
4. Audit all valid guest store paths after each relevant operation, plus runtime, realized guest build inputs and static provenance. Do not mistake a cached runtime hello or an explicitly overridden NIX_BUILD_SHELL for proof of ordinary/pure shell behavior. Add GNU dynamic/static/shebang negative controls.
5. Native SDK and source/scratch costs are explicit development costs; cache availability is not a zero-byte cost.

Owner decisions made within the approved scope:
- Use the pinned channel URL; a channel update must leave managed musl defaults intact. No broader source-upgrade feature is added.
- Permit the required glibc source tarball/unsecvars.h as non-ELF source data extracted by musl tools, never GNU compiler/libc runtime inputs. Do not vendor or alter the security wrapper implementation.
- Seed only the SDK needed for reliable documented workflows, measuring every installed byte. Offline test cache disks are disposable validation fixtures, not unreported production storage. No broad GC.

Deferred/rejected: custom GNU-cross-built bootstrap archive, compiler relabeling, whole-package ABI substitution, blanket claims about every nixpkgs package, and weakening tests.

Recommendation: proceed with the corrected feasibility gate, then implement and test the self-contained variant. Confidence: high in source/evaluation route, not yet in full native VM runtime. A native source build requiring GNU executable inputs, protected import failing after channel update, or failed real rebuild/generation tests would block acceptance. Neither model claimed a tested native VM.

Native SDK feasibility passed: /tmp/nrmd-sdk (62 paths; 361814736 NAR bytes; 221 ELF objects; no glibc). Cached minimal-bootstrap test result realized. GNU dynamic/static/shebang controls passed at /tmp/nrmd-audit-check. Parent owns the new folder and root wiring; no delegated writers. Native system build bg #74, /tmp/nrmd-gen1-build.log, output /tmp/nrmd-gen1. Flake/folder gen1 drv w9vyn3gz matches (eval-config system=null). New VM is not yet accepted; README size row intentionally pending.

Additional checked foundation: generated development commands pass bash -n (21 assertions including non-root C/source builds), root/module nix.conf has protected nix-path, sandbox remains enabled with only root trusted. Source-rendered daemon unit/socket/tmpfiles templates compare byte-identical with stock after Nix output-prefix normalization. Offline gate is queued as parent bg #77 (/tmp/nrmd-check.log, output /tmp/nrmd-check) behind the native package build. Online SDK stays cold during its first three boots; a sixth boot explicitly verifies original generation after local rollback.

All-valid audit corrected before VM acceptance: nix-store --query has no --all; use nix --extra-experimental-features nix-command path-info --all --json-format 1 --json (StorePathsCommand/queryAllValidPaths). Audit unit now proves an unrooted valid path appears although GC-live omits it, and rejects dynamic/static/static-PIE GNU ELF plus a GNU shebang. Full control gate passed /tmp/nrmd-audit-check -> vz202fak. Native musl dynamic/static/static-PIE controls execute. Existing queued #77 may reference the earlier audit/cache input; preserve its result and rerun exact current input after shared native builds, without interrupting valid builds.

First full native builds failed before VM boot: syslinux EFI converter relied on private __uint*_t types; static musl stdenvNoLibc collect2 could not find unprefixed ld. Syslinux now uses stdint.h uint*_t and focused build passes (/tmp/nrmd-syslinux, extlinux musl interpreter). Static musl gets an unoverlaid native-musl binutils in depsBuildBuild; final.buildPackages.binutils caused an evaluation cycle and was replaced by explicit native import. Focused static-musl build passes (/tmp/nrmd-static-musl). No fallback to GNU tools, no package tests disabled. Reuse completed builds; full native system/offline acceptance remains pending.

Full retry #84 still reached original j69x2ba2 static musl: configuration.nix intentionally gives static Nix an UNOVERLAID tools set, so the NixOS musl overlay alone was insufficient. Apply the same native linker bootstrap fix inside nix-tiny-nix.nix static set. Read-only nix-store -qR of the actual new system derivation confirms j69 is no longer reachable. Full corrected system+offline pipeline running as parent bg #85, /tmp/nrmd-gen1-build3.log then /tmp/nrmd-check3.log, output roots /tmp/nrmd-gen1 and /tmp/nrmd-check. No source/runtime image accepted yet.

Full #85 failed on static attr configure, not a libc API/test regression. Retained /nix/var/nix/builds/nix-2621591-1056554261/build/attr-2.6.0/config.log proves collect2 cannot find ld for ordinary static packages too. Focused attr with native-musl binutils in depsBuildBuild passes (#87); a package-set-wide static-stdenv addAttrsToDerivation linker input also passes unmodified pkgsStatic.attr (#88, /tmp/nrmd-static-attr-adapter). Apply this to static Nix dependency set and NixOS static wrapper set; normal native SDK remains unchanged. Existing compiler is retained. No tests bypassed.

Static linker adapter now APPENDS to existing depsBuildBuild via overrideMkDerivationArgs instead of replacing them. Full #89 advanced past static attr, then failed rsync output-control-chars only because musl has no locale(1). Darwin upstream patch would return an empty locale set and skip UTF-8 assertions; rejected. Musl-specific source patch catches FileNotFoundError and advertises built-in C/C.UTF-8, preserving control/valid-multibyte assertions. Focused native rsync build/tests pass (#90, /tmp/nrmd-rsync); patch is shipped under /etc/nixos/source for local rebuilds. Full VM is not yet accepted.

Static Bash failed despite ld being present: native build-tool GCC exposes x86_64-unknown-linux-musl-gcc aliases before the target wrapper, so bare CC selected an UNWRAPPED native compiler (debug trace used q4mm native GCC and omitted static target flags). Fixed static-linker.nix hook resolves CC/CXX via NIX_CC absolute paths and sets COMPILER_PATH to native MUSL raw binutils. Wrapper recreation/salt approaches were investigated and rejected as unnecessary/recursive; final helper only adapts derivation hooks and preserves compiler/target libc. Unmodified pkgsStatic.bash now builds under the shared hook (#99, /tmp/nrmd-static-bash-target-path); toplevel evaluates without recursion. Helper is shipped in /etc/nixos and used in static Nix + wrapper package sets.

Full #100 found unpatched rsync wmv4 under native tools.nixos-rebuild-ng/Nix manual, outside the NixOS overlay. Move passing C.UTF-8 fix into package-overlays.nix and create native.nix as the common constructor for default guest imports, host native tools, static linker helper, SDK and audit controls. NixOS applies the same portability overlay before its package-specific fixes. Managed wrapper ships constructor/overlay/patch files and survives channels. Actual toplevel requisites no longer contain either old failing rsync drv (wmv4/s1ps); native SDK stdenv drv zbkgxms is unchanged. Root imports and package-set boundary are now coherent; no VM acceptance yet.
<!-- SECTION:NOTES:END -->
