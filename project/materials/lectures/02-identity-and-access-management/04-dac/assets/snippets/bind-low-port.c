@@ 46
	struct sockaddr_in addr = {
		.sin_family = AF_INET,
		.sin_port = htons(81),	/* below ip_unprivileged_port_start */
		.sin_addr.s_addr = htonl(INADDR_LOOPBACK),
	};
@@ 63
	fd = socket(AF_INET, SOCK_STREAM, 0);
@@ 68
	/* Binding a protected port requires CAP_NET_BIND_SERVICE in the
	   effective set of the calling thread; the UID is irrelevant. */
	if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
		fprintf(stderr, "bind 127.0.0.1:81: %s\n", strerror(errno));
