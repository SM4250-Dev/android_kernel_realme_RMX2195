#ifndef __KSU_H_KERNEL_COMPAT
#define __KSU_H_KERNEL_COMPAT

#include <linux/fs.h>
#include <linux/string.h>
#include <linux/types.h>
#include <linux/uaccess.h>
#include <linux/version.h>

/*
 * ksu419: 4.19 compatibility helpers.
 * copy_from_user_nofault(), copy_to_user_nofault() and
 * strncpy_from_user_nofault() were added in 5.8, strscpy_pad() in 4.20 and
 * the fallthrough pseudo-keyword in 5.4. All call sites of the nofault copies
 * run in syscall/workqueue context, so the plain (faulting) user copies are
 * safe on 4.19.
 */
#if LINUX_VERSION_CODE < KERNEL_VERSION(5, 8, 0)
static inline long ksu419_copy_from_user_nofault(void *dst,
						 const void __user *src,
						 size_t size)
{
	return copy_from_user(dst, src, size) ? -EFAULT : 0;
}

static inline long ksu419_copy_to_user_nofault(void __user *dst,
					       const void *src, size_t size)
{
	return copy_to_user(dst, src, size) ? -EFAULT : 0;
}

static inline long ksu419_strncpy_from_user_nofault(char *dst,
						    const void __user *src,
						    long count)
{
	return strncpy_from_user(dst, src, count);
}

#define copy_from_user_nofault ksu419_copy_from_user_nofault
#define copy_to_user_nofault ksu419_copy_to_user_nofault
#define strncpy_from_user_nofault ksu419_strncpy_from_user_nofault
#endif

#if LINUX_VERSION_CODE < KERNEL_VERSION(4, 20, 0)
static inline ssize_t ksu419_strscpy_pad(char *dest, const char *src,
					 size_t count)
{
	ssize_t ret = strscpy(dest, src, count);

	if (ret < 0)
		return ret;
	if (ret < count)
		memset(dest + ret, 0, count - ret);
	return ret;
}

#define strscpy_pad ksu419_strscpy_pad
#endif

#ifndef fallthrough
#define fallthrough do { } while (0)
#endif

/*
 * ksu_copy_from_user_retry
 * try nofault copy first, if it fails, try with plain
 * paramters are the same with copy_from_user
 * 0 = success
 */
static long ksu_copy_from_user_retry(void *to, const void __user *from,
                                     unsigned long count)
{
    long ret = copy_from_user_nofault(to, from, count);
    if (likely(!ret))
        return ret;

    // we faulted! fallback to slow path
    return copy_from_user(to, from, count);
}

#endif
