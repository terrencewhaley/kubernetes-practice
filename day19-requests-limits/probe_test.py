"""Throttle, then OOM-kill stress-api, then wait for it with exponential backoff.

Usage: python probe_test.py http://<pod-ip>:8000
"""
import asyncio
import json
import sys

import httpx


def log(event: str, **data) -> None:
    print(json.dumps({"event": event, **data}))


async def get_with_backoff(client: httpx.AsyncClient, path: str, attempts: int = 8) -> dict:
    delay = 0.5
    for attempt in range(1, attempts + 1):
        try:
            response = await client.get(path)
            response.raise_for_status()
            return response.json()
        except httpx.HTTPError as exc:
            log("retry", attempt=attempt, wait_s=delay, error=type(exc).__name__)
            await asyncio.sleep(delay)
            delay = min(delay * 2, 10)
    raise SystemExit(f"gave up on {path} after {attempts} attempts")


async def main(base_url: str) -> None:
    async with httpx.AsyncClient(base_url=base_url, timeout=30) as client:
        log("before", **await get_with_backoff(client, "/stats"))
        log("burn", **(await client.post("/burn", params={"seconds": 5})).json())
        try:
            response = await client.post("/alloc", params={"mb": 200})
            log("alloc_survived", status=response.status_code)
        except httpx.HTTPError as exc:
            log("alloc_killed_server", error=type(exc).__name__)
        await asyncio.sleep(1)
        log("recovered", **await get_with_backoff(client, "/stats"))


if __name__ == "__main__":
    asyncio.run(main(sys.argv[1]))
