# A3b IOMMU fail-closed and soft-reset recovery review

Status: scoped implementation committed; first CI module build passed against the workflow's current DietPi edge headers; target-kernel compatibility and runtime validation remain pending.

Target branch: `work/a3b-iommu-fail-closed-20261217`
Base: `d54da0ea6c2e9fe86b1fef9472a3943dc65edd89`

## Scope

This change is limited to the RKNPU runtime paths needed to keep IOMMU domain switching and soft-reset recovery from continuing after an uncertain domain state, and to make each job release only a domain reference it actually acquired.

No broad cleanup, driver redesign, queue-lifecycle rewrite, or unrelated reset error handling is included.

## Files in scope

- `src/rknpu_iommu.c`
- `src/rknpu_reset.c`
- `src/rknpu_job.c`
- `src/include/rknpu_drv.h`
- `src/include/rknpu_job.h`

`src/rknpu_drv.c` was re-read for call-site and lock-order review only; no change is currently proposed there.

## Planned changes

### Device fault state

Add `bool iommu_faulted` to `struct rknpu_device`. It starts false through the existing zero-initialized device allocation. Set it when the driver can no longer prove that the device is attached to the domain recorded by the driver, or when reset cannot restore the current domain. Reject later domain acquisition/submission with `-EIO`.

### Domain switching

In `rknpu_iommu_switch_domain()`:

- Validate the recorded source domain ID before using it as an array index or taking the same-domain fast path.
- Verify that `iommu_get_domain_for_dev()` is non-NULL and equals the recorded source domain.
- If attaching the target domain fails after detaching the source, attempt to reattach the source. If that recovery also fails, set `iommu_faulted`. Return the original target-attach error.
- Apply the same source-domain recovery to both an existing target domain and a newly allocated target domain. Free a newly allocated target domain after the recovery attempt.

In `rknpu_iommu_domain_get_and_switch()`:

- Under `domain_lock`, reject a faulted device with `-EIO` and a reset-in-progress device with `-EBUSY`.
- When IOMMU is enabled, validate the recorded domain ID and compare the actual attached domain with the recorded domain before the same-domain fast path.
- Mark the device faulted if the actual and recorded domain states disagree.
- Do not add an unconditional incoming target-ID check at function entry: preserve the existing `iommu_en == false` same-domain behavior. Actual switches are range-checked by `rknpu_iommu_switch_domain()`.

Keep the existing timeout behavior and return value unchanged.

### Soft reset serialization

In `rknpu_soft_reset()`:

- Set `soft_reseting` and then acquire `domain_lock`, holding it across the reset window so an in-progress domain switch completes first and new domain acquisitions observe the reset flag.
- If GPIO reset fails, release both locks but preserve the existing `soft_reseting == true` failure behavior.
- With IOMMU enabled, treat a missing current domain as `-ENODEV` and mark the device faulted.
- Check the return from reattaching the current domain after detach. On failure, mark the device faulted and return that error without clearing `soft_reseting` or running state initialization.
- On success, clear `soft_reseting`, run the existing state initialization, then release `domain_lock` and `reset_lock`.
- Keep the existing bypass and reset-lock trylock behavior unchanged.

### Job domain-reference ownership

Add `atomic_t iommu_domain_ref_held` to `struct rknpu_job`, initialize it to zero immediately after successful allocation, and use a small helper based on `atomic_xchg()` to release the reference at most once.

- Set the marker only after `rknpu_iommu_domain_get_and_switch()` succeeds.
- Preserve the actual domain-acquisition error in `job->ret`.
- Replace the immediate puts in job-done and job-abort with the helper; job-done must still release at its current completion point, before waking waiters or scheduling the next job.
- Call the helper from `rknpu_job_free()` as a final safety net, before `kfree(job)`.
- Use `READ_ONCE/WRITE_ONCE` for the existing `soft_reseting` checks and writes.
- In synchronous PC-mode submission, do not call the wait routine if scheduling has already failed; preserve the original scheduling error.

Add fast rejection in `rknpu_submit()` for `iommu_faulted` (`-EIO`) and `soft_reseting` (`-EBUSY`). The locked check in domain acquisition remains the definitive race-safe gate.

## Deliberately excluded

- No forced domain teardown when `iommu_faulted` is set. The existing free-domain path may stop when it cannot safely switch to domain 0; freeing an uncertain active domain is less safe.
- No changes to non-job `rknpu_iommu_domain_put()` callers in GEM or ioctl paths.
- No generalized GPIO/reset failure cleanup; preserve the current GPIO error semantics.
- No job queue redesign, IRQ/job-object lifetime overhaul, or timeout cleanup redesign. A possible scheduling/reset interleaving and the broader IRQ/timeout object-lifetime race remain outside this narrowly scoped change.
- No changes to `iommu_get_dma_cookie()` handling or unrelated error paths.

## Review evidence and validation status

### Source review

- The six relevant source files on this branch were fetched and their blob SHAs matched the previously reviewed upstream base files. The five implementation files therefore start from the reviewed source versions.
- Linux IOMMU core behavior was reviewed against upstream Linux v6.1.194: after a failed attach, the core does not automatically restore the driver's previous custom domain. The driver's explicit source-domain reattach attempt is therefore intentional. The exact NB 6.1.194 tree has not yet been fully diffed against that upstream implementation.
- Lock-order review found no reverse `domain_lock` acquisition in the reviewed reset call paths. `rknpu_iommu_domain_put()` does not acquire `domain_lock`, so the reset lock hold does not prevent outstanding job references from being returned.

### CI build — passed, with a kernel-baseline limitation

- Workflow run: [Build rknpu.ko #2](https://github.com/njosd/rknpu-module/actions/runs/49967415976)
- Commit built: `7f5e4eab18a32965bdb7f0b03936fc7715e60104`
- Job: `Build (edge-rockchip64)`, completed successfully.
- The build compiled all module objects, linked `rknpu.ko`, and completed `modinfo`.
- Actual headers installed by the workflow: `7.3.8-edge-rockchip64` (DietPi package `27.02.0-trunk-dietpi1`).
- Artifact: `rknpu-7.3.8-edge-rockchip64`, 988,403 bytes; SHA-256 `ccc88d846dfdf525e8bc2a1d973d00ef84d9bb3c42e04506c275e908f616cae7`.
- Non-fatal log notices: compiler identity strings differ although both report GCC 13.3.0; BTF generation was skipped because `vmlinux` was unavailable.
- **Limitation:** this is not a build against Panther X2's current `6.1.194` kernel or the intended `6.18` line. The workflow currently installs a moving DietPi edge header package, so this run proves compilation against the retrieved 7.3.8 headers only.

### Still pending

- Build against the exact Panther X2 target kernel headers/source baseline (currently 6.1.194 for the installed system, with 6.18 compatibility to be evaluated separately).
- `git apply --check` against the exact intended source baseline, if the patch is to be transplanted to a separate kernel tree.
- Module load and runtime behavior on Panther X2, including repeated inference and the soft-reset recovery scenario.

Do not treat the successful CI run as target-kernel compatibility or runtime validation. Keep the PR in Draft until the target baseline and subsequent review are complete.
