// SPDX-License-Identifier: GPL-2.0
/*
 * Copyright (C) Rockchip Electronics Co., Ltd.
 * Author: Felix Zeng <felix.zeng@rock-chips.com>
 */

#include <linux/delay.h>
#include <linux/iommu.h>
#include <linux/spinlock.h>
#include <linux/interrupt.h>

#include "rknpu_reset.h"

#ifndef FPGA_PLATFORM
static inline struct reset_control *rknpu_reset_control_get(struct device *dev,
							    const char *name)
{
	struct reset_control *rst = NULL;

	rst = devm_reset_control_get(dev, name);
	if (IS_ERR(rst))
		LOG_DEV_ERROR(dev,
			      "failed to get rknpu reset control: %s, %ld\n",
			      name, PTR_ERR(rst));

	return rst;
}
#endif

int rknpu_reset_get(struct rknpu_device *rknpu_dev)
{
#ifndef FPGA_PLATFORM
	int i = 0;
	int num_srsts = 0;

	num_srsts = of_count_phandle_with_args(rknpu_dev->dev->of_node,
					       "resets", "#reset-cells");
	if (num_srsts <= 0) {
		LOG_DEV_ERROR(rknpu_dev->dev,
			      "failed to get rknpu resets from dtb\n");
		return num_srsts;
	}

	rknpu_dev->srsts = devm_kcalloc(rknpu_dev->dev, num_srsts,
					sizeof(*rknpu_dev->srsts), GFP_KERNEL);
	if (!rknpu_dev->srsts)
		return -ENOMEM;

	for (i = 0; i < num_srsts; ++i) {
		rknpu_dev->srsts[i] = devm_reset_control_get_exclusive_by_index(
			rknpu_dev->dev, i);
		if (IS_ERR(rknpu_dev->srsts[i])) {
			rknpu_dev->num_srsts = 0;
			return PTR_ERR(rknpu_dev->srsts[i]);
		}
	}

	rknpu_dev->num_srsts = num_srsts;

	return num_srsts;
#endif

	return 0;
}

#ifndef FPGA_PLATFORM
static int rknpu_reset_assert(struct reset_control *rst)
{
	int ret = -EINVAL;

	if (!rst)
		return -EINVAL;

	ret = reset_control_assert(rst);
	if (ret < 0) {
		LOG_ERROR("failed to assert rknpu reset: %d\n", ret);
		return ret;
	}

	return 0;
}

static int rknpu_reset_deassert(struct reset_control *rst)
{
	int ret = -EINVAL;

	if (!rst)
		return -EINVAL;

	ret = reset_control_deassert(rst);
	if (ret < 0) {
		LOG_ERROR("failed to deassert rknpu reset: %d\n", ret);
		return ret;
	}

	return 0;
}
#endif

int rknpu_soft_reset(struct rknpu_device *rknpu_dev, bool require_idle)
{
#ifndef FPGA_PLATFORM
	struct iommu_domain *domain = NULL;
	unsigned long flags;
	bool already_resetting;
	bool busy = false;
	int ret = 0, i = 0;

	/*
	 * Freeze dispatch before attempting reset ownership. Even lock
	 * contention or an explicit reset bypass must not reopen scheduling
	 * while the caller is handling a timed-out job.
	 */
	spin_lock_irqsave(&rknpu_dev->irq_lock, flags);
	already_resetting = rknpu_dev->soft_reseting;
	if (!already_resetting) {
		if (require_idle) {
			for (i = 0; i < rknpu_dev->config->num_irqs; ++i) {
				struct rknpu_subcore_data *sd =
					&rknpu_dev->subcore_datas[i];

				if (sd->job || !list_empty(&sd->todo_list)) {
					busy = true;
					break;
				}
			}
		}
		if (!busy)
			WRITE_ONCE(rknpu_dev->soft_reseting, true);
	}
	spin_unlock_irqrestore(&rknpu_dev->irq_lock, flags);

	if (already_resetting)
		return -EBUSY;
	if (busy)
		return -EBUSY;

	/*
	 * A dispatcher may have claimed a job immediately before the gate
	 * closed. Wait for its hardware commit to finish before resetting.
	 */
	spin_lock_irqsave(&rknpu_dev->dispatch_lock, flags);
	spin_unlock_irqrestore(&rknpu_dev->dispatch_lock, flags);

	if (!rknpu_dev->srsts || rknpu_dev->num_srsts <= 0) {
		LOG_DEV_ERROR(rknpu_dev->dev,
			      "cannot soft reset without complete reset controls\n");
		if (require_idle) {
			spin_lock_irqsave(&rknpu_dev->irq_lock, flags);
			WRITE_ONCE(rknpu_dev->soft_reseting, false);
			spin_unlock_irqrestore(&rknpu_dev->irq_lock, flags);
		}
		return -ENODEV;
	}

	if (!mutex_trylock(&rknpu_dev->reset_lock)) {
		if (require_idle) {
			spin_lock_irqsave(&rknpu_dev->irq_lock, flags);
			WRITE_ONCE(rknpu_dev->soft_reseting, false);
			spin_unlock_irqrestore(&rknpu_dev->irq_lock, flags);
		}
		return -EBUSY;
	}

	if (rknpu_dev->bypass_soft_reset) {
		LOG_WARN("bypass soft reset\n");
		if (require_idle) {
			spin_lock_irqsave(&rknpu_dev->irq_lock, flags);
			WRITE_ONCE(rknpu_dev->soft_reseting, false);
			spin_unlock_irqrestore(&rknpu_dev->irq_lock, flags);
		}
		mutex_unlock(&rknpu_dev->reset_lock);
		return -EOPNOTSUPP;
	}

	mutex_lock(&rknpu_dev->domain_lock);

	msleep(100);

	LOG_INFO("soft reset, num: %d\n", rknpu_dev->num_srsts);

	for (i = 0; i < rknpu_dev->num_srsts; ++i) {
		int err = rknpu_reset_assert(rknpu_dev->srsts[i]);

		if (!ret && err)
			ret = err;
	}

	udelay(10);

	for (i = 0; i < rknpu_dev->num_srsts; ++i) {
		int err = rknpu_reset_deassert(rknpu_dev->srsts[i]);

		if (!ret && err)
			ret = err;
	}

	udelay(10);

	/* Drain handlers after the hardware reset before touching job state. */
	for (i = 0; i < rknpu_dev->config->num_irqs; ++i) {
		if (rknpu_dev->irq_requested[i])
			synchronize_irq(rknpu_dev->irqs[i]);
	}

	if (ret) {
		LOG_DEV_ERROR(rknpu_dev->dev,
			      "failed to soft reset for rknpu: %d\n", ret);
		mutex_unlock(&rknpu_dev->domain_lock);
		mutex_unlock(&rknpu_dev->reset_lock);
		return ret;
	}

	if (rknpu_dev->iommu_en) {
		domain = iommu_get_domain_for_dev(rknpu_dev->dev);
		if (!domain) {
			LOG_DEV_ERROR(rknpu_dev->dev,
				      "failed to get iommu domain during reset\n");
			WRITE_ONCE(rknpu_dev->iommu_faulted, true);
			mutex_unlock(&rknpu_dev->domain_lock);
			mutex_unlock(&rknpu_dev->reset_lock);
			return -ENODEV;
		}

		iommu_detach_device(domain, rknpu_dev->dev);
		ret = iommu_attach_device(domain, rknpu_dev->dev);
		if (ret) {
			LOG_DEV_ERROR(rknpu_dev->dev,
				      "failed to reattach iommu domain during reset: %d\n",
				      ret);
			WRITE_ONCE(rknpu_dev->iommu_faulted, true);
			mutex_unlock(&rknpu_dev->domain_lock);
			mutex_unlock(&rknpu_dev->reset_lock);
			return ret;
		}
	}

	if (rknpu_dev->config->state_init != NULL)
		rknpu_dev->config->state_init(rknpu_dev);

	/* Keep dispatch frozen until the caller has detached stale jobs. */

	mutex_unlock(&rknpu_dev->domain_lock);
	mutex_unlock(&rknpu_dev->reset_lock);
#endif

	return 0;
}

/*
 * Release the dispatch gate only after the caller has removed all job
 * references invalidated by the reset.
 */
void rknpu_soft_reset_done(struct rknpu_device *rknpu_dev)
{
	unsigned long flags;

	spin_lock_irqsave(&rknpu_dev->irq_lock, flags);
	WRITE_ONCE(rknpu_dev->soft_reseting, false);
	spin_unlock_irqrestore(&rknpu_dev->irq_lock, flags);
}
