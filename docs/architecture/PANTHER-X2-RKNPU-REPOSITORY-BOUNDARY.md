# Panther X2 RKNPU Repository Boundary

Status: ACTIVE — repository contract and migration record  
Date: 2026-12-19  
Repository: `njosd/rknpu-module`  
Current candidate driver pin used by the system repository: `30c0facabe8a7bd44dfa821bdc9b034c53b8483a`

## 1. Repository purpose

This repository is the technical source workspace for the out-of-tree Rockchip RKNPU kernel driver and driver-side tooling. It is not the Panther X2 operating-system build repository and is not the authoritative owner of the complete Panther X2 system image.

The system repository `njosd/panther-x2-armbian` owns the NB/NC Armbian workflows, kernel source/configuration, Panther X2 board integration, RootFS, Debian package registration, image assembly, provenance, and system-level acceptance.

The NPU repository owns the driver implementation, kernel API compatibility, module build and verification, and reusable NPU tooling. Cross-repository source pins and release coordination are governed by the system repository's repository-coordination document.

## 2. Ownership

### Owned here

- RKNPU driver sources under `src/`.
- Kbuild and out-of-tree module build interface (`Kbuild`, `Makefile`, `dkms.conf`).
- Driver-side compatibility headers under `src/include/compat/`.
- Driver kernel API adaptation: DRM GEM, DMA, IOMMU, IRQ, job, reset, runtime PM, devfreq/OPP, and module lifecycle.
- Driver-only build checks, module metadata checks, compatibility matrix, and release provenance.
- Generic overlay compilation / merge / structural validation tooling. The Makefile refactor branch declares `DTS_DIR ?= $(CURDIR)/dts`, preserving the local default while supporting the system-owned DTS directory. The system repository NC consumer has been updated to stage and pass its own DTS directory. This interface is implemented on the coordinated refactor branches; the cross-repository PRs still require review before merge.
- RKNN Runtime license display/interactive acceptance, pinned ARM64 artifact acquisition, integrity verification, install/uninstall/status tooling. The user-consented installer is implemented; the model-backed C API initialization/query/destroy smoke-test tool is implemented but not executed; driver/Runtime compatibility validation remains pending.

### Not owned here

- Armbian Framework lifecycle or Panther X2 image workflows.
- Kernel source pin, kernel config policy such as `CONFIG_ZONE_DMA32=y`, kernel Debian packaging, RootFS, final TF image, or eMMC deployment.
- Panther X2 boot configuration, default DTB selection, and system image acceptance.
- Runtime binaries copied into public Git history or public CI artifacts without verified redistribution permission.

## 3. Panther X2 board data: transitional state

The current tree contains three Panther X2-specific overlay sources under `dts/`:

- `dts/rk3566-rknpu-overlay.dts`
- `dts/rk3566-rknpu-iommu-overlay.dts`
- `dts/rk3566-rknpu-opp-overlay.dts`

These are **board/platform data**, not generic RKNPU driver code. They contain Panther X2-specific MMIO, IRQ, SCMI clocks, reset, power-domain, regulator, IOMMU, and OPP assumptions.

For the final repository boundary, the authoritative Panther X2 DTS source belongs in `njosd/panther-x2-armbian` (for example, a board-owned `config/armbian/dts/panther-x2/` namespace). This repository may provide generic DT overlay build/merge/validation helpers that consume board DTS as explicit input.

Do not remove or relocate the three current overlay files until the system repository NC package builder consumes the system-owned copies and its exact hash checks, tests, and provenance are validated by the full NC build. The system repository now owns the active copies under `config/armbian/dts/panther-x2/`, records their SHA256, stages them into Armbian userpatches, and passes that directory as `DTS_DIR` to this repository's Makefile. The current NC driver source pin remains `30c0fac...`. The old `dts/` files here are transitional compatibility copies, not the authoritative Panther X2 DTS source; keep them until the full NC build and provenance pass, then archive them in a coordinated change.

## 4. Driver vs RKNN Runtime

The kernel driver does not include the RKNN userspace Runtime.

- The kernel driver provides the kernel device interface and module.
- RKNN Runtime provides the device-side C/C++ userspace API (for example `librknnrt.so` and its headers).
- Toolkit2 and Lite2 are separate SDK layers and are not substitutes for the device C/C++ Runtime.
- A valid NPU stack acceptance requires both a compatible loaded kernel driver and a matching ARM64 Runtime, plus a C API smoke test.

Current repository status: `tools/rknn-runtime/install-rknn-runtime.sh` implements a user-consented, pinned-source acquisition and local install/uninstall/status workflow. It has not been executed, and no Runtime binary is present in this repository or public CI Artifacts. The model-backed C API initialization/query/destroy smoke-test tool is implemented but has not been executed; exact driver/Runtime compatibility validation remains unverified. Do not claim that the current driver package provides the complete userspace NPU stack.

Remaining Runtime work:
1. After the device owner explicitly authorizes it, run the installer directly on the target device; this is not part of CI or the image build.
2. Capture and independently verify the resulting local SHA256 and ELF metadata; do not invent a SHA256 from the Git blob SHA1.
3. Execute the implemented model-backed C API initialization/query/destroy smoke test on Panther X2 with the locally installed Runtime and a user-authorized model.
4. Validate the exact driver/Runtime pair on Panther X2, then run a separate user-authorized model inference test.
5. Keep restricted binaries out of public repository history, public CI artifacts, NPU DEBs, and public images unless redistribution is explicitly permitted.

## 5. License status

The repository tree currently has no root-level `LICENSE` file. Individual driver source files contain SPDX identifiers (for example `GPL-2.0`), and DTS files contain their own SPDX expressions. This is not sufficient to infer a single repository-wide license for every file or for any future Runtime binary.

Do not add a guessed repository-wide license. Before release, audit the origin and license of each source group, retain per-file SPDX notices, add an accurate root license only when supported by provenance, and document any separately licensed assets.

## 6. Build and validation scope

The `.github/workflows/build.yml` runs Runtime-tool and Makefile static validation on push/PR. Its optional generic OrangePi 3B/DietPi module smoke build is manual `workflow_dispatch` only; it does **not** prove compatibility with Panther X2 Armbian Linux 6.1.195.

The NC target currently pins:
- Kernel source: `13199b9faf2472900137cfd7384a8ad4c26c1293` (Linux 6.1.195).
- Driver source: `30c0facabe8a7bd44dfa821bdc9b034c53b8483a`.
- Armbian Framework: `3f3849bf50bfadff94d0d488eb968bdaf970dc72`.

The system repository owns the end-to-end NC build. This repository must provide reproducible driver inputs and a compatibility record, while the system repository verifies the exact built module against its same-build Kernel headers, `Module.symvers`, vermagic, package metadata, and final image.

A module build against 6.1.194 or an OrangePi 3B edge kernel is not evidence of a 6.1.195 Panther X2 system-level pass.

## 7. Current file classification

| Path | Classification | Required action |
|---|---|---|
| `src/` | Driver implementation | Keep here; maintain API compatibility |
| `src/include/compat/` | Driver compatibility layer | Keep here; document kernel-version scope |
| `Kbuild`, `Makefile`, `dkms.conf` | Driver build interface | Keep here; test reproducibly |
| `dts/*.dts` | Transitional compatibility copies of Panther X2 board-specific data | Keep until full NC build/provenance passes; then archive in coordinated change |
| `docs/development/` | Driver engineering history | Preserve; mark superseded notes clearly |
| `PLAN.md` | Historical broad porting plan | Preserve, but do not treat as current NC execution authority |
| `.github/workflows/build.yml` | Generic OrangePi 3B/DietPi module smoke build | Keep distinct from Panther X2 NC validation |
| RKNN Runtime support | User-consented installer and model-backed C API smoke-test tool implemented; neither executed | Keep binary local; run with user-authorized model and validate device compatibility |

## 8. Migration safety

- No source file or overlay is deleted merely to make the tree look cleaner.
- No driver commit is changed without updating the system repository's exact source pin and regression tests.
- System repository is now the authoritative board DTS source; legacy copies remain here only for backward compatibility until full NC build/provenance acceptance.
- No full NC image build is used as a substitute for driver unit/static checks.
- No hardware is modified by this repository workflow.
