@@ 20
struct posix_acl_entry {
	short			e_tag;
	unsigned short		e_perm;
	union {
		kuid_t		e_uid;
		kgid_t		e_gid;
	};
};

struct posix_acl {
	/* New members MUST be added within the struct_group() macro below. */
	struct_group_tagged(posix_acl_hdr, hdr,
		refcount_t		a_refcount;
		unsigned int		a_count;
		struct rcu_head		a_rcu;
	);
	struct posix_acl_entry	a_entries[] __counted_by(a_count);
};
@@ 41
#define FOREACH_ACL_ENTRY(pa, acl, pe) \
	for(pa=(acl)->a_entries, pe=pa+(acl)->a_count; pa<pe; pa++)
