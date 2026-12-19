# RKNN Runtime license and device-side installation boundary

Status: LICENSE REVIEW COMPLETE; user-consented installer IMPLEMENTED but NOT EXECUTED; device validation NOT RUN (2026-12-19).

## 1. Runtime is distinct from the kernel driver

The official RKNN Toolkit2 documentation distinguishes:
- RKNN-Toolkit2: PC-side model conversion and evaluation.
- RKNN-Toolkit-Lite2: Python device-side API.
- RKNN Runtime: device-side C/C++ API.
- RKNPU kernel driver: kernel/hardware interface.

The official README lists RK3566/RK3568 as supported platforms and v2.5.0 as the current release at the pinned tag below.

## 2. Fixed upstream source identity

Repository: `airockchip/rknn-toolkit2`

Tag: `v2.5.0`

Tag commit: `2c723177a94fac65cbc036d722907ddbc91980cf`

Official license file: `LICENSE` at the same tag.

Relevant Linux ARM64 files from the v2.5.0 Git tree:

| File | Git blob SHA-1 | Size (bytes) | Use |
|---|---|---:|---|
| `rknpu2/runtime/Linux/librknn_api/aarch64/librknnrt.so` | `1893dd0025a39b4c466f1bdfe99d5ab88e33a5ce` | 8,189,368 | RK3566 device-side C/C++ runtime |
| `rknpu2/runtime/Linux/librknn_api/include/rknn_api.h` | `0cc4fce2ed7e688d9497859288ccc277469d58a5` | 36,524 | C API header |
| `rknpu2/runtime/Linux/rknn_server/aarch64/usr/bin/rknn_server` | `a0e58baf81567b3459b2a9ff4ed3877538d03ff9` | 457,584 | Optional Toolkit2 PC-to-device debug proxy |
| `rknpu2/runtime/Linux/librknn_api/aarch64/librknnmrt.so` | `ca08e584e934781d9a2cdcc13339bf977e3e0fe3` | 301,760 | Mini-runtime for RV1103/RV1106/RV1103B/RV1126B class platforms; not the RK3566 runtime |

Important: the values above are Git blob SHA-1 identities, **not SHA-256**. No SHA-256 pin is asserted yet.

## 3. License assessment

The v2.5.0 `LICENSE` is an RKNN SDK License Agreement. It explicitly requires the user to read and accept the agreement before downloading, installing, or using the Software.

Section 1.1 grants a limited, non-exclusive, royalty-free license to use, reproduce, modify, create derivative works, and redistribute modifications or derivative works made by the licensee solely for design, development, and testing of applications compatible with Rockchip products.

The license does **not clearly grant redistribution of the original, unmodified proprietary Runtime binary** in a third-party Debian package, public GitHub Artifact, or public TF image. Section 2.2 also says third-party components may require separate licenses. Documentation reproduction is limited to internal use under section 1.2.

Conservative project decision:
- Do not bundle `librknnrt.so`, `rknn_api.h`, `rknn_server`, or the Toolkit2 package into the public NPU DEB, public build Artifact, or public TF image.
- Do not infer redistribution permission from the public Git repository.
- If public redistribution is later required, obtain explicit written permission from Rockchip and any applicable third-party licensors first.
- A user may separately obtain the Runtime directly from the official upstream source after personally reviewing and accepting the upstream license. The project installer must not silently accept the license on the user's behalf.

## 4. Panther X2 runtime selection

For local RK3566 C/C++ inference:
- Required runtime library: `librknnrt.so`.
- Required API header for compiling a C/C++ application: `rknn_api.h`.
- `librknnmrt.so` is not the RK3566 runtime.
- `rknn_server` is used for Toolkit2 PC-to-board/USB connected debugging; it is not a default requirement for local inference on the device.

The project must keep the runtime separate from the kernel module package. Driver installation alone does not provide the RKNN C API.

## 5. User-consented installer contract

Implemented in `tools/rknn-runtime/install-rknn-runtime.sh`. It is deliberately opt-in and has not been executed. Its contract is:
1. Fetch and display the exact upstream `LICENSE` text for tag `v2.5.0`.
2. Require an explicit interactive confirmation from the user before downloading any Runtime binary or SDK header.
3. Download only from the pinned official tag URL.
4. Verify file size and the Git blob identity using the expected Git blob SHA-1; calculate and record local SHA-256 after the accepted download. A fixed SHA-256 pin must be added only after a user-authorized download has been performed and independently checked.
5. Verify ELF class/machine (64-bit AArch64), dynamic symbols, and expected RKNN API symbols before installation.
6. Install only the user-authorized `librknnrt.so` into the ARM64 multiarch library directory, run `ldconfig`, and record version, source tag/commit, Git blob SHA-1, local SHA-256, install path, and acceptance timestamp in local state.
7. Provide status and uninstall operations that remove only the exact file installed by this tool.
8. Never upload the proprietary Runtime binary to GitHub Actions artifacts or include it in the NPU DEB.

The tool must be run manually by the device owner and must never run from the ordinary NC image build or package postinst. Its static shell/identity/consent checks are part of the NPU repository CI; CI does not download the Runtime binary.

## 6. Validation still required

- Confirm Runtime 2.5.0 compatibility with the NC driver pin `30c0facabe8a7bd44dfa821bdc9b034c53b8483a`; current compatibility is UNVERIFIED.
- After the user personally accepts the license and runs the installer, capture the resulting local SHA-256 and inspect ELF metadata; a repository-wide fixed SHA-256 pin remains pending that authorized retrieval.
- Run the model-backed C API initialization/query/destroy smoke test on Panther X2 using a user-authorized RKNN model and the same driver/runtime pair.
- Run an actual model inference test using a user-authorized RKNN model; no model binary/hash is pinned yet.

## Official references

- RKNN Toolkit2 repository and README: https://github.com/airockchip/rknn-toolkit2
- v2.5.0 license: https://github.com/airockchip/rknn-toolkit2/blob/v2.5.0/LICENSE
- v2.5.0 Linux ARM64 runtime: https://github.com/airockchip/rknn-toolkit2/tree/v2.5.0/rknpu2/runtime/Linux/librknn_api/aarch64
- v2.5.0 C API demo: https://github.com/airockchip/rknn-toolkit2/tree/v2.5.0/rknpu2/examples/rknn_api_demo
- v2.5.0 connected-board server guide: https://github.com/airockchip/rknn-toolkit2/blob/v2.5.0/doc/CN/rknn_server_proxy.md
