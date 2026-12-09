// SPDX-License-Identifier: GPL-2.0
/*
 * ksu419: 4.19 still has the pre-5.5 SELinux layout -- flex_array avtab, no
 * struct selinux_policy indirection, no filename_trans_key, no status_page.
 * The upstream sepolicy patcher (selinux/sepolicy.c), its rule loader
 * (selinux/rules.c) and the status-page hider (feature/selinux_hide.c)
 * therefore cannot be built for this kernel.
 *
 * Root is unaffected: ksu escalates by installing init's creds, so no custom
 * policy has to be injected to run su. Policy commands coming from ksud are
 * answered with -EOPNOTSUPP instead of pretending to succeed.
 */
#include <linux/errno.h>
#include <linux/types.h>
#include <linux/version.h>

struct selinux_policy;

#include "selinux/sepolicy.h"
#include "selinux/selinux.h"
#include "feature/selinux_hide.h"

/* --- selinux/sepolicy.c --- */
struct selinux_policy *ksu_dup_sepolicy(struct selinux_policy *old_pol)
{
	return NULL;
}

void ksu_destroy_sepolicy(struct selinux_policy *orig)
{
}

bool ksu_type(struct policydb *db, const char *name, const char *attr)
{
	return false;
}

bool ksu_attribute(struct policydb *db, const char *name)
{
	return false;
}

bool ksu_permissive(struct policydb *db, const char *type)
{
	return false;
}

bool ksu_enforce(struct policydb *db, const char *type)
{
	return false;
}

bool ksu_typeattribute(struct policydb *db, const char *type, const char *attr)
{
	return false;
}

bool ksu_exists(struct policydb *db, const char *type)
{
	return false;
}

int ksu_type_is_original(struct policydb *db, u32 policy_generation, u32 type_value)
{
	return -1;
}

bool ksu_set_original_types(struct policydb *db, struct policydb *orig_db, u32 policy_generation)
{
	return false;
}

bool ksu_advance_original_types(struct policydb *db, struct policydb *old_db, u32 old_policy_generation,
				u32 policy_generation)
{
	return false;
}

bool ksu_allow(struct policydb *db, const char *src, const char *tgt, const char *cls, const char *perm)
{
	return false;
}

bool ksu_deny(struct policydb *db, const char *src, const char *tgt, const char *cls, const char *perm)
{
	return false;
}

bool ksu_auditallow(struct policydb *db, const char *src, const char *tgt, const char *cls, const char *perm)
{
	return false;
}

bool ksu_dontaudit(struct policydb *db, const char *src, const char *tgt, const char *cls, const char *perm)
{
	return false;
}

bool ksu_allowxperm(struct policydb *db, const char *src, const char *tgt, const char *cls, const char *range)
{
	return false;
}

bool ksu_auditallowxperm(struct policydb *db, const char *src, const char *tgt, const char *cls, const char *range)
{
	return false;
}

bool ksu_dontauditxperm(struct policydb *db, const char *src, const char *tgt, const char *cls, const char *range)
{
	return false;
}

bool ksu_type_transition(struct policydb *db, const char *src, const char *tgt, const char *cls, const char *def,
			 const char *obj)
{
	return false;
}

bool ksu_type_change(struct policydb *db, const char *src, const char *tgt, const char *cls, const char *def)
{
	return false;
}

bool ksu_type_member(struct policydb *db, const char *src, const char *tgt, const char *cls, const char *def)
{
	return false;
}

bool ksu_genfscon(struct policydb *db, const char *fs_name, const char *path, const char *ctx)
{
	return false;
}

/* --- selinux/rules.c --- */
void apply_kernelsu_rules(void)
{
}

int handle_sepolicy(void __user *user_data, u64 data_len)
{
	return -EOPNOTSUPP;
}

/* --- feature/selinux_hide.c --- */
void ksu_selinux_hide_init(void)
{
}

void ksu_selinux_hide_exit(void)
{
}

void ksu_selinux_hide_drop_backup_if_unused(void)
{
}

void ksu_selinux_hide_handle_second_stage(void)
{
}

void ksu_selinux_hide_handle_post_fs_data(void)
{
}
