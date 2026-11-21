#!/usr/bin/env python3
import sys

import pexpect


def main() -> int:
    qemu, log_path, *args = sys.argv[1:]
    with open(log_path, "w", encoding="utf-8") as log:
        child = pexpect.spawn(
            qemu,
            args,
            encoding="utf-8",
            codec_errors="replace",
            timeout=180,
        )
        child.logfile = log
        try:
            prompt = child.expect([r"# ", r"archiso login:"])
            if prompt == 1:
                child.sendline("root")
                child.expect(r"# ")
            child.sendline(
                "mkdir -p /run/ossec && mount -o ro /dev/sr1 /run/ossec && "
                "bash /run/ossec/arch-bootstrap.sh; "
                "rc=$?; echo OSSEC_ARCH_BOOTSTRAP_RC=$rc"
            )
            result = child.expect(
                [
                    r"OSSEC_ARCH_INSTALL_OK",
                    r"OSSEC_ARCH_BOOTSTRAP_RC=[1-9][0-9]*",
                    pexpect.EOF,
                ],
                timeout=3600,
            )
            if result != 0:
                raise RuntimeError("Arch bootstrap failed; see the installation log")
            child.expect(pexpect.EOF, timeout=120)
        except (pexpect.TIMEOUT, pexpect.EOF, RuntimeError) as exc:
            print(f"Arch installation failed: {exc}", file=sys.stderr)
            return 1
        finally:
            child.close(force=True)
    if child.exitstatus not in (None, 0):
        print(f"QEMU exited with status {child.exitstatus}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
