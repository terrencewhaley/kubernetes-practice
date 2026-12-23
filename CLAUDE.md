# CLAUDE.md — CKA & Python Practice Rules

## Curriculum Alignment

- All `dayNN-*` folders MUST follow the exact syllabus order of `CloudWithVarJosh/CKA-Certification-Course-2025` (for example: Day 17 = Node Selector & Node Affinity, Day 18 = Resource Requests & Limits, Day 20 = Autoscaling HPA/VPA).
- Match the exact conventions of `lib.sh`, `kind-config.yaml`, `exercise.md` (tasks only, no solutions), `check.sh`, and `solution/`.

## Dynamic Python Integration Rule

Whenever I ask you to create a new `dayNN-*` lab, automatically check whether the topic involves workload runtime, networking, metrics, autoscaling, jobs, probes, or troubleshooting. If it does:

1. Include a small, practical Python component (`app.py` or `probe_test.py` using FastAPI, `asyncio`, or `httpx`) alongside the Kubernetes manifests—never bloat pure YAML theory days with unnecessary code.
2. Add a verification check in `check.sh` that tests the live behavior (e.g., querying the Python endpoint or checking `kubectl top`).
3. Keep the Python code focused on real-world interview skills: structured JSON, async HTTP calls, retry/backoff handling, or resource stress-testing.
