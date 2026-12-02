import os
import sys

path = sys.argv[1] if len(sys.argv) > 1 else "descriptor-demo.txt"
renamed = path + ".renamed"


def read_all(fd):
    os.lseek(fd, 0, os.SEEK_SET)
    return os.read(fd, 4096).decode("ascii")


fd = os.open(path, os.O_RDWR | os.O_CREAT | os.O_TRUNC, 0o644)
os.write(fd, b"alpha")
print(f"initial read via fd: {read_all(fd)}")

os.chmod(path, 0)
print("chmod 000: done")
try:
    new_fd = os.open(path, os.O_RDONLY)
except OSError as error:
    print(f"new open: {error.strerror}")
else:
    os.close(new_fd)
    raise SystemExit("new open unexpectedly succeeded")
print(f"read via existing fd after chmod: {read_all(fd)}")

os.rename(path, renamed)
print("rename: done")
os.lseek(fd, 0, os.SEEK_END)
os.write(fd, b"-beta")
print("write via existing fd after rename: done")

os.unlink(renamed)
print("unlink: done")
print(f"fstat via fd: nlink={os.fstat(fd).st_nlink}")
print(f"final read via fd: {read_all(fd)}")
os.close(fd)
