/* SPDX-License-Identifier: GPL-2.0-only */
#ifndef __LINUX_SWITCH_H
#define __LINUX_SWITCH_H

#include <linux/device.h>

struct switch_dev {
	const char *name;
	int index;
	int state;
	struct device *dev;
};

static inline int switch_dev_register(struct switch_dev *sdev)
{
	return 0;
}

static inline void switch_dev_unregister(struct switch_dev *sdev)
{
}

static inline void switch_set_state(struct switch_dev *sdev, int state)
{
	if (sdev)
		sdev->state = state;
}

#endif /* __LINUX_SWITCH_H */
