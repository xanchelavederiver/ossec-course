#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

/* Print the identities (real/effective/saved/fs UID) and the capability
   sets of the calling thread from /proc/self/status. */
static void show_credentials(void)
{
	static const char *const fields[] = {
		"Uid:", "CapInh:", "CapPrm:", "CapEff:", "CapBnd:", "CapAmb:",
		"NoNewPrivs:",
	};
	char line[256];
	FILE *status = fopen("/proc/self/status", "re");
	size_t i;

	if (!status) {
		perror("fopen /proc/self/status");
		exit(1);
	}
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
	char buffer[4096];
	ssize_t count;
	int fd;

	setvbuf(stdout, NULL, _IOLBF, 0);
	if (argc != 2) {
		fprintf(stderr, "Usage: %s <file>\n", argv[0]);
		return 2;
	}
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
		char *position = buffer;
		while (count > 0) {
			ssize_t written = write(STDOUT_FILENO, position, (size_t)count);
			if (written < 0) {
				perror("write");
				close(fd);
				return 1;
			}
			position += written;
			count -= written;
		}
	}
	if (count < 0) {
		perror("read");
		close(fd);
		return 1;
	}
	close(fd);
	return 0;
}
