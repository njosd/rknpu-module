> **历史迁移记录（状态更新 2026-12-19）**：本文下方的 PR #3 Draft / candidate branch 描述已过时。PR #3 已合并，当前系统集成 driver pin 为 `30c0facabe8a7bd44dfa821bdc9b034c53b8483a`。本文记录的 NB #44 / Linux 6.1.194 构建和 overlay 验证仅为历史证据，不代表 Panther X2 NC Linux 6.1.195 已通过。当前仓库边界以 `docs/architecture/PANTHER-X2-RKNPU-REPOSITORY-BOUNDARY.md` 为准。

---

# Panther RKNPU patch migration

## Current closeout addendum — 2026-12-17

This addendum is authoritative for the current candidate and supersedes older status notes below where they differ.

### Frozen candidate and branch integration

- Draft PR: [#3](https://github.com/njosd/rknpu-module/pull/3), still Open / Draft; do not merge the PR as part of source-only validation.
- Candidate branch: `work/rknpu-a2b-a3-minimal-recovery-20261217`.
- Integrated platform baseline: `3419553ca18188461dee9f4253729324d978d6e8`.
- Current code candidate commit: `8be8d4ad3885b0480a5aae4619392fff89230698` (the tested Makefile update is included).
- Candidate is up to date with the target branch (72 commits ahead, 0 behind).
- The integration preserves the existing OPP/IOMMU work and the devfreq initial-frequency correction. It does not reopen A2b multi-core cleanup, A3a generic state-machine work, or A4 broad synchronization changes.

### NB 6.1.194 module build evidence

- Validation run: [panther-x2-armbian Actions #50075500590](https://github.com/njosd/panther-x2-armbian/actions/runs/50075500590), job `154381964080`.
- Exact NB headers artifact: run `49060568694`, artifact `16656840085`; no kernel Image rebuild was performed.
- Kernel source commit: `617de09a01778f2dd32faab2a3dc2630bded7eeb`.
- Driver source actually checked out by CI: `8be8d4ad3885b0480a5aae4619392fff89230698`.
- Module: `rknpu.ko`, driver version `0.9.8`, vermagic `6.1.194-legacy-rockchip64 SMP preempt mod_unload aarch64`, ELF64 AArch64.
- Module SHA256: `5789af2376b969564259b423c72510fa3206f98052df31860ea14a94d735aaf0`.
- NB #44 per-task stack-canary flags used for the external module: `-mstack-protector-guard=sysreg -mstack-protector-guard-reg=sp_el0 -mstack-protector-guard-offset=1168`.

### Final three-layer Panther X2 device-tree source

The final default composition is **Base Resource -> IOMMU -> OPP/Devfreq**. Layering is only source/build separation; IOMMU and OPP remain included in the default combined result.

1. `dts/rk3566-rknpu-overlay.dts`: NPU MMIO/IRQ, SCMI and local clocks, resets, NPU power-domain, `pm_qos`, and `vdd_npu` with `regulator-always-on`.
2. `dts/rk3566-rknpu-iommu-overlay.dts`: `rockchip,rk3568-iommu` at `0xfde4b000`, enabled and attached to the NPU with `iommus = <&rknpu_mmu>`.
3. `dts/rk3566-rknpu-opp-overlay.dts`: OPP v2 and the 600 MHz initial local-clock assignment.

The RKNPU repository `Makefile` `dtbo` target now builds all three DTBOs independently; `install-dtbo` preserves the same 00/Base, 10/IOMMU, 20/OPP ordering. NB #44 CI #500755 exercised this Makefile target (not a parallel hand-written compiler loop). Evidence artifact: `17126901977`, ZIP SHA256 `364e69897b3a45974929ec4c49a297a76f9d4656c09413ec3496268aba8e3a57`.

The enabled OPP frequencies are 200, 297, 400, 600, 700, 800, and 900 MHz. The 1000 MHz point remains present but disabled. The voltage values are candidate settings, not electrically validated Panther X2 limits. PVTPLL SCMI config bytes remain BL31/SCMI-side behavior; they are not DTS OPP properties and are not changed by these overlays.

The NB #44 DTB composition test passed with the following artifacts:

| Artifact | SHA256 |
|---|---|
| Base Resource DTBO | `35468833d8f78a77763c04e376155c815f720faac5fc7d59f24e41a0c8285a68` |
| IOMMU DTBO | `40b2b600c2020e9d432709bb122ccfed882d7095c8a07095eb368cced1f1c880` |
| OPP/Devfreq DTBO | `0e4a1304951b008050c9c2f880cfb5f7bf070c89a36ce16f6fc5aa31c3ddd3f1` |
| Combined Panther X2 DTB | `6e20d58186ced386d2aedc4b90d11f251e13f605c9806ed3e3c6ca7b111fd075` |

The CI assertions verified exported symbols, NPU/IOMMU phandle equality, NPU and IOMMU status, all seven enabled OPP frequencies, disabled 1 GHz OPP, 600 MHz assigned clock, `regulator-always-on`, and `pm_qos`. DTC emits overlay-context warnings about inherited address/size cells and interrupt-parent; these are recorded, not silently suppressed. The final `fdtoverlay` composition and structural assertions passed.

### Validation boundary and remaining work

- Verified: source integration, NB #44 module compile/link/modpost, module metadata/ELF architecture, three DTBO builds, ordered overlay composition, and static merged-DTB assertions.
- Not verified: module load, NPU probe, IOMMU attach/DMA mapping, runtime Devfreq transitions, PVTPLL behavior on the board, RKNN model inference, or Immich backend integration.
- RKNN Runtime is a separate userspace deliverable, not part of `rknpu.ko`. Runtime 2.5.0 is only a candidate; SDK binary redistribution terms remain unresolved. Do not add the proprietary Runtime binary to this repository or public CI artifacts.
- NC/NB multi-layer manifest/builder integration, package construction, cache validation, and separate/bundle output remain pending.
- No device installation, module loading, overlay application, SCMI RATE_SET, firmware write, or eMMC operation is authorized by this source-only checkpoint.

---


Status: driver-source migration and repository closeout complete for the NB 6.1.194 compile-validation phase. Retired legacy Panther files are retained for provenance; no historical reports or platform assets were deleted.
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
| `patches/rknpu/0001-disable-devfreq-for-nb-6.1.patch` | `4d11152b2667fae070df427d0810718acbcbe9fd` | **NOT MIGRATED — NOT REQUIRED FOR COMPILE.** NB 6.1.194 compiled `src/rknpu_devfreq.o` and linked without it. Runtime devfreq behavior is unverified. Keep as historical provenance only; do not apply by default. |
| `patches/rknpu/0002-fix-linux-6.1-hrtimer-platform-remove.patch` | `257b01aa6cd4d6e630e12cf9795b33c2ba7dce5e` | **RETIRED DUPLICATE — PROVENANCE ONLY.** Functionally absorbed by driver commit `7fc0a85`; exact NB 6.1.194 module build passed. Keep file for history; do not apply. |
| `patches/rknpu/0003-fix-linux-6.1-module-import-ns-token.patch` | `d46cf80bfcedf0d9701dc7d4c95dba30b460207a` | **RETIRED DUPLICATE — PROVENANCE ONLY.** Source change migrated in commit `5957aaf`; exact NB 6.1.194 module build passed. Keep file for history; do not apply. |
| `patches/rknpu/0004-fix-shared-irq-validation-before-job-entry.patch` | `f1546d5a9e8985541f830caa500d07cafdb39cd4` | **RETIRED DUPLICATE — PROVENANCE ONLY.** Source change migrated in commit `c8293d1`; exact NB 6.1.194 module build passed. Runtime IRQ behavior remains unverified. Keep file for history; do not apply. |
| `scripts/rknpu/apply-nb-6.1-gem-compat.py` | `6f0dd096d95461fc844bb7df0f15164c5305ddaf` | **RETIRED DUPLICATE — PROVENANCE ONLY.** Core edits absorbed by driver commit `1a5f5f0` in `src/rknpu_gem.c`; exact NB 6.1.194 module build passed. Keep script for history; do not execute. |

## Migration order

1. Record provenance and repository ownership (this document).
2. Migrate items 0003 and 0004 as isolated source changes (commits `5957aaf` and `c8293d1`); **completed and validated** against NB 6.1.194.
3. Decide whether item 0001 is required by NB 6.1.194 evidence; **compile gate closed: it is not required to build** because `rknpu_devfreq.o` compiled and linked without it. Runtime devfreq validation is separate and not part of this migration.
4. Verify the GEM compatibility source change against the exact NB 6.1.194 headers; **completed**.
5. Update Panther documentation/workflows and classify obsolete driver-local patch/script copies; **completed**. The old workflow is retired and duplicate patch/script files are marked provenance-only. Preserve history; do not delete platform DTS, kernel-side platform support, or historical reports.

## NB 6.1.194 CI status

The exact NB #44 headers artifact is reused; the kernel and Armbian image are not rebuilt by this validation workflow.

- **Successful target run:** [Panther X2 RKNPU migration build run 49985799206](https://github.com/njosd/panther-x2-armbian/actions/runs/49985799206), job `154077455047`, completed successfully.
- The run checked out this migration branch, used NB #44 artifact `panther-x2-nb-6.1.194-kernel_default-jp_tvbox-debs`, and matched `6.1.194-legacy-rockchip64`.
- Native top-level Kbuild `prepare` completed using the exact NB kernel source commit `617de09a01778f2dd32faab2a3dc2630bded7eeb`, the packaged headers as `O=`, and the AArch64 cross compiler.
- The module build compiled all driver objects, including `src/rknpu_devfreq.o`, linked `rknpu.ko`, and completed module metadata and ELF architecture checks.
- Module version: `0.9.8`; vermagic: `6.1.194-legacy-rockchip64 SMP preempt mod_unload aarch64`; ELF machine: `AArch64`.
- Module SHA-256: `fe1c8df252b78139b290872e744374a9f1d4bb79ea7185ae55b92bdad2a6a617`.
- Artifact: [rknpu-migration-panther-nb-6.1.194-build-evidence](https://github.com/njosd/panther-x2-armbian/actions/runs/49985799206/artifacts/17084044343).
- This closes the NB 6.1.194 compile/link acceptance gate for the migration branch. It does not prove module load, NPU probe, devfreq runtime, inference, timeout recovery, or soft-reset behavior.

Earlier host-tool preparation failures are retained as CI history only; they are not driver-source failures and do not require further source changes.

## Validation limits

- Commits `7fc0a85` and `1a5f5f0` contain the minimal hrtimer/remove and GEM compatibility source changes respectively; both are included in the successful NB 6.1.194 build.
- Migration commits `5957aaf` and `c8293d1` contain the namespace-token and shared-IRQ source changes; both are included in the successful NB 6.1.194 module build.
- The A3b implementation is already in the driver repository and is not part of this legacy-patch migration; do not copy it again.
- This inventory is source review only. It does not establish module runtime correctness on Panther X2.
- Do not merge the migration branch or the A3b draft PR as part of this work.

## Lifecycle workstream ownership audit (2026-12-17)

This section separates lifecycle work from the legacy Linux 6.1 compatibility patch inventory above. It records repository ownership and migration disposition; it does not claim that every lifecycle design item is implemented or runtime-validated.

| Workstream | Driver-side source evidence | Panther-side source/design evidence | Disposition |
|---|---|---|---|
| A1 — shared IRQ validation | `src/rknpu_job.c:rknpu_irq_handler()`; migration commit `c8293d1e3cea`. | `patches/rknpu/0004-fix-shared-irq-validation-before-job-entry.patch`; A1 design report identifies the same handler and patch. | Driver-owned; source change migrated. The historical A1 strict build passed in run `49513911309`; no device/runtime validation. Do not duplicate the Panther patch. |
| A2a — job parameter / IOMMU reference ownership | `src/rknpu_job.c`, `src/include/rknpu_job.h`; commits `b01aa16836f6` and `31dbee2d308a` add `iommu_domain_ref_held` and one-time release. Current `rknpu_job_alloc()` still borrows caller args for synchronous jobs (`need_copy` is true only for NONBLOCK), so synchronous argument privatization is not established by this evidence. | Panther A2/A2-A3 design reports describe caller-argument lifetime and domain-ref ownership risks. | Driver-owned; IOMMU-ref ownership code is already present. Synchronous-argument privatization remains unverified/not demonstrated; do not mark A2a fully complete or copy a design-only requirement as implemented. |
| A2b — timeout/job lifecycle cleanup | Historical driver commit `3392a074be48` updates `rknpu_job_timeout_clean()` to detach active and queued multi-core job references before cleanup. | Panther A2 audit identifies further issues around single terminal ownership, task accounting, IRQ quiescence and abort/completion races. | Driver-owned; historical timeout-clean fix already exists in driver history. It does not by itself prove the later A2 lifecycle invariants are implemented. No duplicate migration is needed; remaining gap belongs to a separate driver fix, not the Panther platform repository. |
| A3a — recovery/freeze primitives | Current driver source has `soft_reseting`, `reset_lock`, `domain_lock`, and `iommu_faulted`; the audited headers/source do not show the designed `dispatch_inflight`, explicit recovery-state enum, or saved IRQ-number registry. | Panther A2/A3 design explicitly describes READY/FREEZING/RESETTING/RESTORING_IOMMU/RECOVERY_REQUIRED, dispatch-inflight and IRQ gating. | Driver-owned design; implementation is not demonstrated in current source. Keep design/history in Panther; if implemented, code belongs in driver. Not a completed migration item. |
| A3b — reset/IOMMU fail-closed | Existing driver branch commits `971237492a3a`, `dc8b002ff7eb`, `7d0b2f63b120`, `b01aa16836f6`, `31dbee2d308a` cover domain validation/fail-closed, fault state, reset/domain serialization and reference ownership. | Panther platform DTS/resource descriptions remain platform-owned; lifecycle audit reports are design/provenance. | Existing driver implementation; do not copy it again. Detailed A3b correctness review is deferred from this migration closeout. |

### Current NB 6.1.194 validation status

- NB #44 exact headers artifact is reused; the kernel/Armbian image is not rebuilt.
- Run `49975382273` reached `modules_prepare` but failed because the target compile step used host GCC and rejected `-mlittle-endian`. No RKNPU source compile result was produced.
- A workflow change was committed to pass the installed AArch64 compiler to `modules_prepare`; the first edit had a shell line-continuation typo and was corrected in commit `04f4c7da21d4f6997e1ad1bbbf85bb940463b9b2`. A new successful run is not yet recorded.
- Treat the current migration branch as source-present / NB 6.1.194 validation pending. Do not alter driver source based on this toolchain-preparation failure.

### Migration closeout rule

Only legacy Panther driver-source copies that are fully represented and validated in the driver repository may later be retired. Keep Panther board DTS, platform clock/power/IOMMU descriptions, kernel-side patches, build integration and source/design reports as platform/history assets. Keep A3b review itself deferred until the migration inventory and NB build validation are closed.


### RK3566 single-core scope decision (2026-12-17)

The Panther X2 target is RK3566 with one NPU core and one NPU IRQ (num_irqs=1, core_mask=0x1), as recorded in the Panther NPU project README and target configuration. This is the acceptance scope for Panther-specific fixes. The generic driver may retain support for other SoCs; multi-core branches are not to be removed globally merely because Panther does not use them.

| Item | Decision for Panther RK3566 | Reason / boundary |
|---|---|---|
| A1 shared-IRQ validity check | Keep | A real IRQ entry-path correctness fix; applies to the single shared IRQ too. |
| A2a IOMMU domain reference ownership | Keep existing one-time ownership/release protection | Resource lifetime is relevant to the single-core path. Do not add unrelated generic reference machinery. |
| Synchronous submit-argument privatization | Conditional; not a standalone migration task | The normal synchronous ioctl waits before returning, so a copy is not justified solely by the current borrowed-pointer observation. A durable snapshot is required only if a job can outlive the ioctl (for example, a reset-failure quarantine path); otherwise avoid copying the whole argument structure. |
| A2b multi-core peer-slot / peer-queue cleanup | Exclude from Panther-specific repair | num_irqs=1 and core_mask=0x1; peer-core traversal is not a Panther runtime path. Keep generic code only where needed for other supported SoCs. |
| A2b single-core timeout/abort ownership | Keep as a required correctness task | The core0 job slot, todo list, task accounting, IRQ completion race and domain reference still need one safe terminal cleanup path. Do not equate removal of multi-core loops with completion of A2. |
| A3a full recovery state machine, saved IRQ registry, generic dispatch-inflight framework | Defer / remove from current minimum patch scope unless a concrete single-core race requires a piece | Do not implement the entire design by default. The minimum required gate must close the observed abort/slot-clear to reset/freeze window and prevent a queued job from starting during recovery. |
| A3 reset result and fail-closed behavior | Keep the minimum necessary part | A reset that was bypassed, skipped due to lock contention, or failed must not be reported as successful; failed reset/IOMMU restore must not reopen scheduling or free resources still potentially used by DMA. |
| A3b existing reset/IOMMU code | Keep as current driver baseline; review only when required by migration evidence | Do not duplicate or broaden it during this migration. |
| A4 broad sync/NONBLOCK unification | Defer | No broad refactor. Fix only a demonstrated path needed by the selected single-core lifecycle. |

The controlling minimal sequence is: close the valid single-core IRQ entry; prevent new dispatch while abort/recovery owns the device; detach the affected core0 job and account for its queue/slot/task state exactly once; wait for an already-running IRQ handler where required; perform and check reset/IOMMU restoration; release job/domain/task resources only when hardware access is known to be stopped. If recovery cannot be proven safe, remain fail-closed and retain any resources that may still be DMA-referenced.

This decision retires design scope, not generic driver support or historical evidence. Do not delete old reports, commits, or patch files as part of this decision. Any legacy active patch/script retirement remains gated on the exact NB 6.1.194 module build and reference search.


## Scope freeze / deferred items — do not re-audit during this migration (2026-12-17)

The following decisions are closed for the current Panther RK3566 migration. They are intentionally **not deleted** from history or generic driver support. Treat them as deferred/out of scope unless new, concrete NB 6.1.194 build evidence or a demonstrated single-core runtime-path defect directly requires reconsideration.

| Item | Explicit status | Handling in this migration |
|---|---|---|
| A2b multi-core peer-slot / peer-queue cleanup | **OUT OF SCOPE — DO NOT REOPEN** | Panther has one NPU core/IRQ. Do not add Panther-specific peer-core work or remove generic multi-SoC support. |
| A3a full recovery state machine, saved IRQ registry, generic dispatch-inflight framework | **DEFERRED — DO NOT IMPLEMENT / RE-AUDIT** | No broad framework. Retain only the smallest gate proven necessary to close the single-core abort/reset dispatch window. |
| A4 broad synchronous/NONBLOCK unification | **DEFERRED — DO NOT REOPEN** | No broad parameter/lifecycle refactor. A narrow fix requires a demonstrated single-core lifetime defect. |
| Synchronous submit-argument deep copy | **REQUIRED BY FAIL-CLOSED RETENTION CANDIDATE** | A reset failure intentionally retains the job after ioctl return; the job must not retain a pointer into the caller's expired argument storage. Candidate copies the submit structure into the job allocation. |
| Detailed A3b correctness review | **DEFERRED TO A SEPARATE RUNTIME/REVIEW PHASE** | Existing driver implementation is the baseline. Do not repeat its audit as part of the completed source migration. |
| Panther 0001 devfreq-disable patch | **NOT MIGRATED — NOT REQUIRED FOR NB COMPILE** | Exact NB build compiled `rknpu_devfreq.o` without it. Retain as provenance only; devfreq runtime remains unverified. |
| Legacy copies of 0002/0003/0004 and GEM compatibility script | **RETIRED DUPLICATES — PROVENANCE ONLY** | Driver-side equivalents are present and NB build passed. Keep the old files as history; do not apply/execute them. |

### Latest CI checkpoint

The latest recovery candidate compile gate passed in Run [49992263462](https://github.com/njosd/panther-x2-armbian/actions/runs/49992263462), using driver commit `1d87cf3c8783cd00e41f67f685aa065282541ebc` and exact NB #44 / Linux 6.1.194 inputs. Artifact [17086654263](https://github.com/njosd/panther-x2-armbian/actions/runs/49992263462/artifacts/17086654263) contains the module and build evidence. Do not repeat the same build or reopen the earlier host-tool failures.

## A2b/A3 minimum recovery patch candidate (2026-12-17)

- Candidate branch: `work/rknpu-a2b-a3-minimal-recovery-20261217`; Draft PR [#3](https://github.com/njosd/rknpu-module/pull/3).
- Changes under review: reset gate serialized with queue insertion/job claiming/IRQ completion; registered IRQ numbers retained for `synchronize_irq()`; a common reset-and-cancel path detaches stale jobs and drops domain references before reopening dispatch; timeout recovery may cancel active/queued jobs, while user-requested reset is accepted only when all cores are idle; overlapping reset attempts rejected; reset bypass/lock contention and reset/IOMMU errors remain fail-closed.
- Job lifecycle changes: initialize every per-core list node; detach active/queued references before free; fix queued task accounting; use private submit-argument storage for jobs that may be retained; propagate timeout results to synchronous waiters and output fences; handle IRQ completion at the timeout boundary.
- Scope remains RK3566 single-core runtime path. No A4-wide refactor, generic recovery framework, or new multi-core Panther-specific repair.
- **Candidate build v1 passed:** Run [49990194218](https://github.com/njosd/panther-x2-armbian/actions/runs/49990194218), attempt 2, checked out driver commit `8b58dffe09273bdf6f02997277124650cb257039`, built against exact NB #44 / Linux 6.1.194, and uploaded artifact [17087056137](https://github.com/njosd/panther-x2-armbian/actions/runs/49990194218/artifacts/17087056137). The module SHA-256 was `76ef8bb1e6295283198c277bd13fbe427198baa6ae27a351706dd40ef583e2ed`.
- **Candidate build passed through commit `1d87cf3c8783cd00e41f67f685aa065282541ebc`:** Run [49992263462](https://github.com/njosd/panther-x2-armbian/actions/runs/49992263462) reused exact NB #44 / Linux 6.1.194 inputs, completed all module-build and verification steps, and uploaded artifact [17086654263](https://github.com/njosd/panther-x2-armbian/actions/runs/49992263462/artifacts/17086654263). Module SHA-256: `debd7599e3d1fa4f2811409e2c16e0361ca33b34675372069b71e11145157c6f`; vermagic: `6.1.194-legacy-rockchip64 SMP preempt mod_unload aarch64`; ELF: AArch64. This validates compilation only, not device runtime behavior.
- **Async submit/cleanup handoff build passed:** [Run 49993600516](https://github.com/njosd/panther-x2-armbian/actions/runs/49993600516) checked out driver branch `work/rknpu-a2b-a3-minimal-recovery-20261217` at exact head `886349fd6baa594f0d23661e3c5aa7b6558b1049`, including the follow-up completion handoff. Exact NB #44 / Linux `6.1.194-legacy-rockchip64` prepare, module build, modpost, AArch64 ELF, vermagic and artifact upload all passed. Artifact [17086814744](https://github.com/njosd/panther-x2-armbian/actions/runs/49993600516/artifacts/17086814744); module SHA-256 `db66dab5adee3f631d4ed9eac366c45d85be92a5e734ca0b2a3ec321606dc98a`; artifact ZIP SHA-256 `b68c54d91511fb578c1b680aae0abc0a29caa80372684c94930846d6842ee972`. This validates compilation only, not device runtime behavior.
- **Small debugger-path follow-up pending build:** commit `63d74ae6b18ded8d50ded914b5ec92fbed39c40b` makes the debugfs manual-reset write return the reset helper's actual error (`-EBUSY`, reset/IOMMU failure, etc.) instead of reporting a successful write when reset failed. This keeps the debugger control path consistent with the ioctl path. It requires one final exact NB #44 module build; the previous successful run does not include this commit.
- No module load, NPU probe, devfreq runtime, inference, timeout recovery, or soft-reset behavior has been device-validated.


These labels are scope controls to prevent repeated review. They do not claim runtime validation and do not authorize deletion, merge, packaging, or device changes.


## Panther reference search and retirement disposition (2026-12-17)

Reference search was completed for the four legacy patch names, the GEM compatibility script, and the old NB module-build workflow.

- `.github/workflows/test-rknpu-nb-6.1.194.yml` was replaced in the Panther migration PR with a manual-only retirement notice. It no longer runs on pushes to legacy patch/report paths and no longer applies the duplicated patch stack.
- `.github/workflows/verify-rknpu-a3b-nb.yml` is the current target acceptance workflow. It checks out the driver migration branch and consumes the exact NB #44 headers artifact; it does not apply Panther driver-local patches.
- Remaining mentions in `docs/RKNPU-BSP-AUDIT.md`, `docs/reports/2026-12/*`, and `docs/06-npu-rknn/README.md` are historical provenance/design records, not active build inputs. The current README and this ledger identify the present status.
- Legacy 0002/0003/0004 patch files and the GEM script are **retired duplicates**. They are intentionally retained in the repository for provenance; do not apply or execute them.
- Legacy 0001 remains **not migrated and not required for NB 6.1.194 compilation**. Keep it as historical evidence only. Devfreq runtime behavior is not certified by a successful object build.
- Panther DTS, platform clock/power/IOMMU descriptions, kernel-side patches and Armbian system integration remain active platform-owned assets and are not part of this retirement.

Repository closeout is therefore documentation/workflow synchronized. No source patch or historical report was deleted.

## Final source-build checkpoint and scope freeze (2026-12-17)

- Latest candidate head: `e092d9baf8d01828e42e6a1729c83dce78362c7d`.
- Exact NB #44 / Linux `6.1.194-legacy-rockchip64` module build passed in [Run 49999922032](https://github.com/njosd/panther-x2-armbian/actions/runs/49999922032), job `154123461124`. The job log confirms it checked out the exact head above. Kbuild prepare, module build, modpost, AArch64 ELF and vermagic checks, and artifact upload completed successfully.
- Module SHA-256: `da5fdbcbb98d1625bcbe3816f4c544c46200199ec2dedaf5a8a63502a996e36e`. Artifact: [17090473998](https://github.com/njosd/panther-x2-armbian/actions/runs/49999922032/artifacts/17090473998).
- This closes the **source compile acceptance gate** for the current candidate.
- Follow-up DRM metadata fix: commit `b20a7ff534524e6c6e9d209e42cd72b397395ca9` adds `.date = DRIVER_DATE` to `rknpu_drm_driver`; exact NB #44 compile verification is pending. This replaces the userspace `LD_PRELOAD` NULL-string workaround as the intended driver-side fix, but the ioctl result is not yet runtime-verified.
 It does not validate module loading, probe, inference, timeout recovery, IRQ/reset concurrency, or hardware reset behavior.
- **Recovery-patch scope frozen:** no further speculative reset/IRQ race-hardening, generalized recovery framework, multicore Panther-specific work, or broad sync/NONBLOCK redesign. This does not freeze the NPU feature work. Active priorities are (1) DRM version `.date` metadata correction, (2) INT8 model/input metadata and preprocessing validation, and (3) RK3566 NPU devfreq/OPP/SCMI/local-CCF integration. Keep each change isolated and evidence-driven.
- Preserve the candidate as a Draft PR. Do not merge, install, load, or deploy it under this source-only validation phase. Device validation remains a separately authorized phase.
