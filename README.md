# Wisecow on Kubernetes – Accuknox DevOps Trainee Assessment

Original app: https://github.com/nyrahul/wisecow (`wisecow.sh`, unchanged).

## Problem 1 – Containerise & deploy Wisecow

| Artifact | Path |
|---|---|
| Dockerfile (non-root, Debian slim) | `Dockerfile` |
| Deployment (2 replicas, probes, resource limits) | `k8s/deployment.yaml` |
| Service (ClusterIP :80 -> 4499) | `k8s/service.yaml` |
| Ingress with TLS | `k8s/ingress.yaml` |
| Self-signed TLS secret helper | `scripts/create-tls-secret.sh` |
| CI/CD pipeline | `.github/workflows/ci-cd.yaml` |

### Run locally
```bash
docker build -t wisecow .
docker run -p 4499:4499 wisecow        # open http://localhost:4499
```

### Deploy to Kubernetes (minikube / kind / any cluster)
```bash
# 1. Install the NGINX ingress controller (minikube: `minikube addons enable ingress`)
# 2. Set your GitHub username in k8s/deployment.yaml (image: ghcr.io/OWNER/wisecow)
./scripts/create-tls-secret.sh           # creates secret "wisecow-tls"
kubectl apply -f k8s/
echo "$(minikube ip) wisecow.local" | sudo tee -a /etc/hosts
curl -k https://wisecow.local            # HTTPS; HTTP redirects to HTTPS
```

### CI/CD (GitHub Actions)
On every push to `main`:
1. **build-and-push** builds the image and pushes `ghcr.io/<owner>/wisecow:latest` and `:<commit-sha>` using the built-in `GITHUB_TOKEN`.
2. **deploy** pins the new SHA tag in the manifest, runs `kubectl apply -f k8s/` and waits for the rollout.

Required repository secret: `KUBE_CONFIG` = `base64 -w0 ~/.kube/config` for a cluster the GitHub runners can reach
(a cloud-managed or public cluster; a local minikube is not reachable from GitHub-hosted runners).
Make the GHCR package public, or add an `imagePullSecrets` entry (see the comment in `deployment.yaml`).

### TLS
TLS is terminated at the NGINX Ingress using the `wisecow-tls` secret (self-signed by default).
For a real domain, install cert-manager and enable the `cert-manager.io/cluster-issuer` annotation in `k8s/ingress.yaml`.

## Problem 2 – Scripts (objectives 1 and 4)

* `scripts/problem2/system_health_monitor.sh` (Bash): checks CPU, memory, disk and process count against thresholds
  (`-c -m -d -p`, defaults 80/80/80/300), prints alerts and appends them to a log; exits 1 if any alert fires.
  `./system_health_monitor.sh -c 80 -m 80 -d 90 -l health.log`
* `scripts/problem2/app_health_checker.py` (Python, stdlib only): reports UP/DOWN from the HTTP status code
  (200-399 = UP; 4xx/5xx, timeout, refused, DNS/TLS errors = DOWN). Supports multiple URLs, `--count/--interval`, `--insecure`, `--log`.
  `./app_health_checker.py https://wisecow.local --insecure`

## Submission checklist
- [ ] Create the GitHub repo and push this folder. The assessment PDF says both "private" and "public"; confirm with the recruiter. If private, add `nyrahul` as a collaborator (per the original Wisecow README).
- [ ] Replace `OWNER` in `k8s/deployment.yaml`
- [ ] Add the `KUBE_CONFIG` secret
