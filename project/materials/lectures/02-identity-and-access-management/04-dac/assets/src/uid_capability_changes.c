#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/fsuid.h>
#include <sys/types.h>
#include <unistd.h>

static void show_state(const char *label)
{
	static const char *const fields[] = {
		"CapPrm:", "CapEff:", "CapAmb:",
	};
	char line[256];
	FILE *status;
	uid_t ruid;
	uid_t euid;
	uid_t suid;
	size_t i;

	if (getresuid(&ruid, &euid, &suid) < 0) {
		perror("getresuid");
		exit(1);
	}
	printf("%s\n", label);
	printf("uid: ruid=%u euid=%u suid=%u fsuid=%u\n",
	       (unsigned)ruid, (unsigned)euid, (unsigned)suid,
	       (unsigned)setfsuid(-1));
	status = fopen("/proc/self/status", "re");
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

int main(void)
{
	setvbuf(stdout, NULL, _IOLBF, 0);
	show_state("initial");
	if (seteuid(1001) < 0) {
		perror("seteuid(1001)");
		return 1;
	}
	show_state("after seteuid(1001)");
	if (seteuid(0) < 0) {
		perror("seteuid(0)");
		return 1;
	}
	show_state("after seteuid(0)");
	if (setuid(1001) < 0) {
		perror("setuid(1001)");
		return 1;
	}
	show_state("after setuid(1001)");
	return 0;
}
