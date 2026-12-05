@@ 77
	capng_clear(CAPNG_SELECT_CAPS);
	if (capng_apply(CAPNG_SELECT_CAPS) != 0) {
		fputs("Cannot drop capability sets\n", stderr);
		goto out;
	}
	show_sets("after drop");
	if (listen(listener, 1) < 0) {
		perror("listen");
		goto out;
	}
	puts("listen on bound socket: success");
