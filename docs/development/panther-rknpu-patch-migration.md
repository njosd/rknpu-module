# Panther RKNPU patch migration

Status: migration tracking started; no legacy Panther driver files have been deleted or moved.
Target branch: `work/migrate-panther-rknpu-patches-20261217`
Base: `1a5f5f096d0a4d5a5c5cdfed774c7f130126789f`

## Current validation target

The only compatibility target for this phase is Panther NB Linux `6.1.194`, using the exact headers, kernel configuration, and `Module.symvers` produced by the NB build.

Do not add compatibility branches for DietPi edge or other kernel versions in this phase. The existing edge workflow may be used as incidental information, but its result is not an acceptance gate and must not drive source changes. Reassess compatibility separately when the project moves to the next kernel baseline (including 6.18).

All source changes in this migration should be the smallest changes required to compile and run on NB `6.1.194`. No broad API abstraction or speculative cross-version support.

## Repository boundary

- `njosd/rknpu-module`: RKNPU out-of-tree driver source, driver-local fixes and kernel API compatibility, module build validation, and driver package work.
- `njosd/panther-x2-armbian`: Panther board DTS/platform definitions, kernel-source patches, Armbian build integration, and system-level CI.
- Board DTS and platform clock/IOMMU descriptions remain authoritative in the Panther repository. Do not migrate them merely because they mention RKNPU.
- Keep the two repositories coordinated; do not duplicate a fix that is already present in the driver source.
- Panther-side ownership and migration status are also recorded in [RKNPU driver repository boundary](https://github.com/njosd/panther-x2-armbian/blob/verify/rknpu-a3b-nb-6.1.194/docs/RKNPU-DRIVER-REPOSITORY-BOUNDARY.md).

## Legacy asset inventory

The following files were read from `njosd/panther-x2-armbian` main. Blob SHAs are recorded to identify the exact reviewed inputs.

| Legacy asset | Reviewed blob SHA | Driver-repository disposition |
|---|---|---|
| `patches/rknpu/0001-disable-devfreq-for-nb-6.1.patch` | `4d11152b2667fae070df427d0810718acbcbe9fd` | Not migrated. This disables devfreq in Kbuild and defines `RKNPU_NO_DEVFREQ`; evaluate only against NB 6.1.194 evidence. Do not make it a global driver default. |
| `patches/rknpu/0002-fix-linux-6.1-hrtimer-platform-remove.patch` | `257b01aa6cd4d6e630e12cf9795b33c2ba7dce5e` | Functionally absorbed by driver commit `7fc0a85` (hrtimer initialization and platform remove callback return type). Do not apply the old patch again. |
| `patches/rknpu/0003-fix-linux-6.1-module-import-ns-token.patch` | `d46cf80bfcedf0d9701dc7d4c95dba30b460207a` | Source change migrated in commit `5957aaf` (`MODULE_IMPORT_NS(DMA_BUF)`). NB 6.1.194 compile validation remains pending. |
| `patches/rknpu/0004-fix-shared-irq-validation-before-job-entry.patch` | `f1546d5a9e8985541f830caa500d07cafdb39cd4` | Source change migrated in commit `c8293d1`. It validates NPU interrupt status under `irq_lock`, returns `IRQ_NONE` for zero status, and only marks `irq_entry` for a matching active-job status. NB 6.1.194 compile validation remains pending. |
| `scripts/rknpu/apply-nb-6.1-gem-compat.py` | `6f0dd096d95461fc844bb7df0f15164c5305ddaf` | Core edits absorbed by driver commit `1a5f5f0` in `src/rknpu_gem.c` (VMA flags compatibility and `pfn_t` conversion). The old script remains in Panther until migration is fully verified and references are updated. |

## Migration order

1. Record provenance and repository ownership (this document).
2. Migrate items 0003 and 0004 as isolated source changes (commits `5957aaf` and `c8293d1`); validate them against NB 6.1.194.
3. Decide whether item 0001 is required by NB 6.1.194 evidence; if needed, implement it as an explicitly scoped build option rather than a global behavior change.
4. Verify the GEM compatibility source change against the exact NB 6.1.194 headers.
5. Only after all required driver assets are represented and validated, update Panther documentation/workflows and retire obsolete driver-local patch/script copies. Preserve history; do not delete platform DTS or kernel-side platform support.

## NB 6.1.194 CI status

The exact NB #44 headers artifact is reused; the kernel and Armbian image are not rebuilt by this validation workflow.

- Run `49973787014`: stopped during host-tool preparation because `scripts/mod/modpost` was invoked as a make target that does not exist. No driver source was compiled in this run.
- The preparation step was changed to the kernel-supported `make modules_prepare` target, which should generate the required host tools from the packaged headers.
- Runs `49973993035` and `49974090531` were started after that workflow change and are pending at the time of this ledger update. Inspect the run using the linked Panther CI PR before making any source change.
- The next meaningful result is the first compiler/linker output from the driver build step. Do not alter driver source based on host-tool preparation failures.

## Validation limits

- Commits `7fc0a85` and `1a5f5f0` contain the minimal hrtimer/remove and GEM compatibility source changes respectively; the GEM change still requires NB 6.1.194 header CI confirmation.
- Migration commits `5957aaf` and `c8293d1` contain the namespace-token and shared-IRQ source changes. Neither has yet been confirmed by the NB 6.1.194 module build.
- The A3b implementation is already in the driver repository and is not part of this legacy-patch migration; do not copy it again.
- This inventory is source review only. It does not establish module runtime correctness on Panther X2.
- Do not merge the migration branch or the A3b draft PR as part of this work.
