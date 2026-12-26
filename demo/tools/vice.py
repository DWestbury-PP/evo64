#!/usr/bin/env python3
"""Run VICE unattended, sample screenshots, and always close it.

VICE runs in its own process group, so killing the group also ends the real
emulator behind the launcher scripts.

usage: vice.py OUTDIR WALL_SECONDS SHOTS [--no-warp] -- <x64sc args...>
"""
import atexit, os, re, shutil, signal, socket, subprocess, sys, time

VICE = os.environ.get("VICE_BIN") or shutil.which("x64sc")

# Default: no window at all. VICE_WINDOW=1 shows a normal window.
WINDOW = [] if os.environ.get("VICE_WINDOW") else ["-console"]


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class Vice:
    def __init__(self, args, log):
        if not VICE:
            sys.exit("Set VICE_BIN to your x64sc binary (VICE 3.10 or later)")
        self.port = free_port()
        self.sock = None
        cmd = [VICE, "-default", *WINDOW, "+confirmonexit", "-jamaction", "5",
               # the "dummy" device leaves the SIDs out, and the demo would not detect them
               "-sounddev", "wav", "-soundarg", os.devnull, "-soundwarpmode", "1", "-remotemonitor",
               "-remotemonitoraddress", f"ip4://127.0.0.1:{self.port}", *args]
        self.p = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT,
                                  start_new_session=True)
        atexit.register(self.close)
        for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
            signal.signal(s, lambda *_: sys.exit(1))

    def cmd(self, *lines):
        """Send monitor commands over one kept-open connection, then resume."""
        if self.sock is None:
            self.sock = socket.create_connection(("127.0.0.1", self.port), 3)
            self.sock.settimeout(4)
        out = ""
        for line in lines:
            self.sock.sendall(line.encode() + b"\n")
            buf = b""
            # "r" must include the register line: a bare prompt can arrive first
            want = rb"\.;.*\(C:\$[0-9a-f]{4}\) $" if line == "r" else rb"\(C:\$[0-9a-f]{4}\) $"
            while not re.search(want, buf, re.S):
                got = self.sock.recv(4096)
                if not got:
                    raise OSError("monitor closed")
                buf += got
            out += buf.decode("latin1") + "\n"
        self.sock.sendall(b"x\n")
        return out

    def close(self):
        for sig in (signal.SIGTERM, signal.SIGKILL):
            try:
                os.killpg(self.p.pid, sig)
            except (ProcessLookupError, PermissionError):
                return
            for _ in range(20):
                self.p.poll()
                time.sleep(0.05)
                try:
                    os.killpg(self.p.pid, 0)
                except (ProcessLookupError, PermissionError):
                    return


def main():
    i = sys.argv.index("--")
    opts, args = sys.argv[1:i], sys.argv[i + 1:]
    out, wall, shots = opts[0], float(opts[1]), int(opts[2])
    os.makedirs(out, exist_ok=True)
    if "--no-warp" not in opts:
        args = ["-warp", *args]
    t0 = time.time()
    with open(os.path.join(out, "vice.log"), "w") as log:
        v = Vice(args, log)
        n = fails = 0
        for k in range(shots):
            time.sleep(max(0, t0 + wall * (k + 1) / shots - time.time()))
            if v.p.poll() is not None:
                print("VICE exited early", v.p.returncode)
                break
            try:
                r = v.cmd(f'screenshot "{out}/{k:03d}.png" 2', "r")
                n += 1
                m = re.findall(r"\.;.*?(\d+)\s*$", r, re.M)
                clock = m[-1] if m else "?"
            except OSError as e:
                fails += 1
                err = e
                if fails >= 3:
                    break
        time.sleep(0.3)  # let the last screenshot reach disk
        v.close()
    print(f"{out}: {n} shots, {fails} failed, last clock {clock if n else err}")


if __name__ == "__main__":
    main()
