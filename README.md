# rknpu-module

Out-of-tree Rockchip RKNPU kernel driver and driver-side build tooling.

## Project role

This repository owns the RKNPU kernel driver, kernel API compatibility, module build, and driver-level validation. It is the driver source workspace for the Panther X2 NPU workstream.

The system repository `njosd/panther-x2-armbian` owns Panther X2's Armbian NB/NC workflows, kernel source/configuration, board DTS integration, Debian package registration, RootFS, TF image, provenance, and system-level acceptance.

See [Panther X2 RKNPU repository boundary](docs/architecture/PANTHER-X2-RKNPU-REPOSITORY-BOUNDARY.md) for the ownership contract and transitional DTS/Runtime status. Cross-repository pins are coordinated by the [system repository](https://github.com/njosd/panther-x2-armbian).

## Current driver candidate

- Driver source candidate: `30c0facabe8a7bd44dfa821bdc9b034c53b8483a`.
- Historical validation exists against Armbian Linux 6.1.194.
- That historical result does **not** establish compatibility with the Panther X2 NC target Linux 6.1.195.
- The generic OrangePi 3B/DietPi module smoke build is now manual `workflow_dispatch` only; ordinary push/PR CI validates Runtime tooling and Makefile contracts without launching an unrelated kernel build. It is not Panther X2 NC end-to-end validation.

## Driver and Runtime are separate

This repository provides the kernel driver and a user-consented RKNN Runtime acquisition/install tool. The installer is implemented but has not been executed; no Runtime binary is vendored or packaged. A model-backed C API initialization/query/destroy smoke-test tool is implemented but has not been executed; it requires a user-authorized RKNN model. Driver/Runtime compatibility validation remains pending. Installing `rknpu.ko` alone does not provide the complete userspace NPU stack.

## Build

For the existing generic module smoke build:

```sh
make KDIR=/path/to/kernel/build
```

For Panther X2 NC acceptance, use the pinned system workflow and same-build Kernel headers / `Module.symvers`; do not treat a different board or kernel build as equivalent.


## RKNN Runtime

The RKNN Runtime is a separate device-side C/C++ component; it is not the kernel driver and is not included in the NPU kernel module package. The v2.5.0 upstream license does not clearly authorize redistribution of the original unmodified Runtime binary, so this repository does not vendor or package it. See [the Runtime license and installation boundary](docs/runtime/RKNN-RUNTIME-LICENSE-AND-INSTALL.md) before any user-consented direct download or device installation.

After the device owner has accepted the license, installed the Runtime locally, and supplied an authorized RKNN model, the model-backed C API smoke test can be run with:

```sh
tools/rknn-runtime/smoke-test-rknn-runtime.sh /path/to/authorized-model.rknn
```

The smoke test initializes the model, queries SDK/driver versions, and destroys the context; it does not run inference.
