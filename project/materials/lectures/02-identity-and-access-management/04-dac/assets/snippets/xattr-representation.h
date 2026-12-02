@@ 109
struct simple_xattr_cache {
	struct rhashtable *ht;
};

struct simple_xattr {
	struct rhash_head hash_node;
	struct list_head *parent;
	struct list_head node;
	struct rcu_head rcu;
	char *name;
	size_t size;
	char value[] __counted_by(size);
};
