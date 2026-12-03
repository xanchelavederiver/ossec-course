@@ 62
	if (capng_update(CAPNG_ADD, CAPNG_EFFECTIVE, CAP_NET_BIND_SERVICE) != 0 ||
	    capng_apply(CAPNG_SELECT_CAPS) != 0) {
		fputs("Cannot activate CAP_NET_BIND_SERVICE\n", stderr);
		goto out;
	}
	show_sets("before bind");
	if (bind(listener, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
		perror("bind 127.0.0.1:81");
		goto out;
	}
	puts("bind 127.0.0.1:81: success");
