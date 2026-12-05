#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/prctl.h>

static int get_no_new_privs(void)
{
	int value = prctl(PR_GET_NO_NEW_PRIVS, 0L, 0L, 0L, 0L);

	if (value < 0) {
		fprintf(stderr, "prctl(PR_GET_NO_NEW_PRIVS): %s\n", strerror(errno));
		return -1;
	}
	return value;
}

int main(void)
{
	int before = get_no_new_privs();
	int clear_error = 0;
	int after;

	if (before < 0)
		return 1;
	printf("NoNewPrivs before clear: %d\n", before);
	if (prctl(PR_SET_NO_NEW_PRIVS, 0L, 0L, 0L, 0L) < 0) {
		clear_error = errno;
		printf("prctl(PR_SET_NO_NEW_PRIVS, 0): %s\n", strerror(errno));
	}
	else {
		puts("prctl(PR_SET_NO_NEW_PRIVS, 0): success");
	}
	after = get_no_new_privs();
	if (after < 0)
		return 1;
	printf("NoNewPrivs after clear: %d\n", after);
	return before == 1 && clear_error == EINVAL && after == 1 ? 0 : 1;
}
