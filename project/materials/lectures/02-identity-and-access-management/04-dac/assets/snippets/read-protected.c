@@ 54
	show_credentials();
	/* The DAC check happens here: without CAP_DAC_READ_SEARCH in the
	   effective set the kernel refuses to open a root-only file. */
	fd = open(argv[1], O_RDONLY);
	if (fd < 0) {
		fprintf(stderr, "open %s: %s\n", argv[1], strerror(errno));
		return 1;
	}
	/* Reading uses the open descriptor; the path is not checked again. */
	while ((count = read(fd, buffer, sizeof(buffer))) > 0) {
