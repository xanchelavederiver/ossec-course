@@ 1336
	struct sx_key key = { .parent = xattrs, .name = name };
	struct rhashtable *ht = READ_ONCE(cache->ht);
@@ 1343
	guard(rcu)();
	xattr = rhashtable_lookup(ht, &key, simple_xattr_params);
	if (xattr) {
		ret = xattr->size;
@@ 1354
	return ret;
}
