#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char **argv)
{
	char buffer[4096];
	ssize_t count;
	int fd;

	if (argc != 2) {
		fprintf(stderr, "Usage: %s <file>\n", argv[0]);
		return 2;
	}
	fd = open(argv[1], O_RDONLY);
	if (fd < 0) {
		fprintf(stderr, "open %s: %s\n", argv[1], strerror(errno));
		return 1;
	}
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
