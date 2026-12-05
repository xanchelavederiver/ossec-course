#include <arpa/inet.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/fsuid.h>
#include <sys/prctl.h>
#include <sys/socket.h>
#include <unistd.h>

static void show_credentials(void)
{
	static const char *const fields[] = {
		"CapInh:", "CapPrm:", "CapEff:", "CapBnd:", "CapAmb:",
		"NoNewPrivs:",
	};
	char line[256];
	FILE *status = fopen("/proc/self/status", "re");
	size_t i;

	if (!status) {
		perror("fopen /proc/self/status");
		exit(1);
	}
	printf("uid: ruid=%u euid=%u fsuid=%u\n",
	       (unsigned)getuid(), (unsigned)geteuid(), (unsigned)setfsuid(-1));
	while (fgets(line, sizeof(line), status)) {
		for (i = 0; i < sizeof(fields) / sizeof(fields[0]); i++) {
			if (strncmp(line, fields[i], strlen(fields[i])) == 0) {
				fputs(line, stdout);
				break;
			}
		}
	}
	if (ferror(status)) {
		perror("read /proc/self/status");
		fclose(status);
		exit(1);
	}
	fclose(status);
}

int main(int argc, char **argv)
{
	int fd;
	struct sockaddr_in addr = {
		.sin_family = AF_INET,
		.sin_port = htons(81),	/* below ip_unprivileged_port_start */
		.sin_addr.s_addr = htonl(INADDR_LOOPBACK),
	};

	setvbuf(stdout, NULL, _IOLBF, 0);
	if (argc > 2 || (argc == 2 && strcmp(argv[1], "--no-new-privs") != 0)) {
		fprintf(stderr, "Usage: %s [--no-new-privs]\n", argv[0]);
		return 2;
	}
	if (argc == 2 && prctl(PR_SET_NO_NEW_PRIVS, 1L, 0L, 0L, 0L) < 0) {
		fprintf(stderr, "prctl(PR_SET_NO_NEW_PRIVS): %s\n", strerror(errno));
		return 1;
	}
	show_credentials();

	fd = socket(AF_INET, SOCK_STREAM, 0);
	if (fd < 0) {
		fprintf(stderr, "socket: %s\n", strerror(errno));
		return 1;
	}
	/* Binding a protected port requires CAP_NET_BIND_SERVICE in the
	   effective set of the calling thread; the UID is irrelevant. */
	if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
		fprintf(stderr, "bind 127.0.0.1:81: %s\n", strerror(errno));
		close(fd);
		return 1;
	}
	printf("bind 127.0.0.1:81: success\n");
	close(fd);
	return 0;
}
