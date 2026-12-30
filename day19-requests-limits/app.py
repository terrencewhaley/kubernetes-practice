"""Tiny resource-stress API for Day 19. Provided for you: read it, don't edit it."""
import time
from pathlib import Path

from fastapi import FastAPI

app = FastAPI()
CGROUP = Path("/sys/fs/cgroup")  # cgroup v2: where the kernel enforces your limits
hoard: list[bytes] = []          # keeps allocations alive


def read(name: str) -> str:
    return (CGROUP / name).read_text().strip()


@app.get("/stats")
def stats() -> dict:
    cpu = dict(line.split() for line in read("cpu.stat").splitlines())
    return {
        "memory_current_bytes": int(read("memory.current")),
        "memory_limit": read("memory.max"),   # "max" means no limit
        "cpu_quota": read("cpu.max"),         # "<quota_us> <period_us>"
        "cpu_periods": int(cpu.get("nr_periods", 0)),
        "cpu_throttled_periods": int(cpu.get("nr_throttled", 0)),
    }


@app.post("/alloc")
def alloc(mb: int) -> dict:
    hoard.append(b"x" * (mb * 1024 * 1024))  # writes every page, so it really counts
    return {"allocated_mb": mb, **stats()}


@app.post("/burn")
def burn(seconds: int = 5) -> dict:
    before = stats()["cpu_throttled_periods"]
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        pass
    after = stats()["cpu_throttled_periods"]
    return {"burned_seconds": seconds, "newly_throttled_periods": after - before}
