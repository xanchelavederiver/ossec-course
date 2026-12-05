#include <arpa/inet.h>
#include <cap-ng.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/fsuid.h>
#include <sys/socket.h>
#include <unistd.h>

/* Report what the calling thread actually has after each apply. */
static void show_sets(const char *phase)
{
	FILE *status = fopen("/proc/self/status", "r");
	char line[128];
	int fields = 0;

	if (!status) {
		perror("/proc/self/status");
		exit(EXIT_FAILURE);
	}
	puts(phase);
	printf("uid: ruid=%u euid=%u fsuid=%u\n",
	       (unsigned)getuid(), (unsigned)geteuid(), (unsigned)setfsuid(-1));
	while (fgets(line, sizeof(line), status)) {
		if (!strncmp(line, "CapPrm:", 7) || !strncmp(line, "CapEff:", 7)) {
			fputs(line, stdout);
			fields++;
		}
	}
	if (ferror(status) || fields != 2) {
		fputs("Incomplete capability report\n", stderr);
		exit(EXIT_FAILURE);
	}
	fclose(status);
}

int main(void)
{
	struct sockaddr_in addr = {
		.sin_family = AF_INET,
		.sin_port = htons(81),
		.sin_addr.s_addr = htonl(INADDR_LOOPBACK),
	};
	int listener, probe = -1;
	int result = EXIT_FAILURE;

	setvbuf(stdout, NULL, _IOLBF, 0);
	listener = socket(AF_INET, SOCK_STREAM, 0);
	if (listener < 0) {
		perror("socket");
		return result;
	}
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

	probe = socket(AF_INET, SOCK_STREAM, 0);
	if (probe < 0) {
		perror("second socket");
		goto out;
	}
	addr.sin_port = htons(82);
	if (bind(probe, (struct sockaddr *)&addr, sizeof(addr)) == 0) {
		fputs("Unexpected success binding port 82\n", stderr);
		goto out;
	}
	if (errno != EACCES) {
		perror("bind 127.0.0.1:82");
		goto out;
	}
	puts("bind 127.0.0.1:82 on fresh socket: EACCES");
	result = EXIT_SUCCESS;
out:
	if (probe >= 0)
		close(probe);
	close(listener);
	return result;
}
