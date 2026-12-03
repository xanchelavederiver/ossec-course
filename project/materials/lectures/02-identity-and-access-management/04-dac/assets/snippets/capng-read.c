@@ 2
#include <cap-ng.h>
@@ 51
	show_sets("entry");
	if (capng_get_caps_process() != 0) {
		fputs("Cannot read capability sets\n", stderr);
		goto out;
	}
	if (!capng_have_capability(CAPNG_PERMITTED, CAP_NET_BIND_SERVICE)) {
		fputs("CAP_NET_BIND_SERVICE absent from permitted\n", stderr);
		result = 2;
		goto out;
	}
