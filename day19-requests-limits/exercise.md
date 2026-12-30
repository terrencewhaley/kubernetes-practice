# Day 19 – Requests, Limits & LimitRange

Course: Day 19 (scheduling on requests, CPU throttling, OOM kills, Metrics Server, LimitRange).
Put your YAML files in `day19-requests-limits/`, with the exact filenames given. The checker looks for the exact resource names in **bold**.
Use the default namespace except where a task says `limits-lab`. Leave all objects running until you have run `./check.sh`.

Provided for you: `app.py`, `probe_test.py`, `Dockerfile`.

## Tasks
1. **Metrics (look only, create nothing).** `kubectl top` gets its numbers from Metrics Server, an add-on that
   asks each node's kubelet for CPU and memory usage over HTTPS. It is already installed here, as a Deployment
   named `metrics-server` in the `kube-system` namespace (where cluster components live; your own objects don't go there).
   - Confirm `kubectl top nodes` works.
   - Describe that Deployment (the Deployment, not the namespace) and read the container's `Args`.
   - kind's kubelets use self-signed certificates, which Metrics Server rejects by default.
     Which argument works around that, and why would you avoid it in production?
2. **Within the memory limit.** Pod named **`memory-demo`** (`memory-demo.yaml`), image `polinux/stress`,
   memory request `100Mi`, limit `200Mi`, command `["stress"]`, args `["--vm","1","--vm-bytes","150M","--vm-hang","1"]`.
   It must stay Running with 0 restarts.
3. **Over the memory limit.** Pod named **`memory-hog`** (`memory-hog.yaml`), the same but with `250M`.
   Find the termination reason and exit code. Did the node run out of memory?
4. **CPU throttling.** Pod named **`cpu-demo`** (`cpu-demo.yaml`), image `vish/stress`, CPU request `400m`,
   limit `900m`, args `["-cpus","1"]`. After a minute, check `kubectl top pod cpu-demo`. Why isn't it killed like `memory-hog`?
5. **Unschedulable.** Pod named **`too-big`** (`too-big.yaml`), image `nginx:1.25`, CPU request `20`.
   Read the events. Then compare `Allocatable` and `Allocated resources` in `kubectl describe node cka-worker`.
   Does the scheduler look at actual usage or at requests?
6. **LimitRange.** Create namespace **`limits-lab`**. In it, a LimitRange named **`resource-limits`** (`limitrange.yaml`), type `Container`:

   | field | cpu | memory |
   | --- | --- | --- |
   | defaultRequest | `1` | `2Gi` |
   | default (limit) | `2` | `4Gi` |
   | min | `500m` | `512Mi` |
   | max | `4` | `8Gi` |

7. **See it act.** Both Pods go in `limits-lab`, image `nginx:1.25`. Put `namespace: limits-lab` in each file.
   - Pod named **`defaulted`** (`defaulted.yaml`) with no `resources` at all. Inspect what it got.
   - Pod named **`too-small`** (`too-small.yaml`) with CPU request `100m`. It must be **rejected**. Keep the file.
8. **Python app.** Build the image and load it into kind:
   ```
   docker build -t stress-api:1.0 .
   kind load docker-image stress-api:1.0 --name cka
   ```
   Pod named **`stress-api`** (`stress-api.yaml`), image `stress-api:1.0`, `imagePullPolicy: Never`, container port `8000`,
   requests `100m` / `64Mi`, limits `500m` / `128Mi`.
9. **Break it and watch it recover.** Once `stress-api` is Ready, run the probe from a throwaway Pod:
   ```
   IP=$(kubectl get pod stress-api -o jsonpath='{.status.podIP}')
   kubectl run probe --image=stress-api:1.0 --image-pull-policy=Never --restart=Never --rm -i -- python probe_test.py http://$IP:8000
   ```
   Read `probe_test.py` next to its output. What did the CPU burn do to `newly_throttled_periods`?
   Why did `/alloc` drop the connection, what brought the app back, and why do the retry waits double?

## When you're done
`./check.sh`, then clean up:
```
kubectl delete pod memory-demo memory-hog cpu-demo too-big stress-api
kubectl delete ns limits-lab
```

## Stretch
- Give a Pod only a memory **limit**, with no request. What request does it get?
- What QoS class do `memory-demo` and `defaulted` have (`.status.qosClass`)? How would you make one `Guaranteed`?
- Apply the LimitRange *after* a Pod already exists. Does the Pod change?
- In `probe_test.py`, what would you add to the backoff if 100 clients retried at once?
