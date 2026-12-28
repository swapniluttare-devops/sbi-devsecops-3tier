# Zero-Trust DevSecOps 3-Tier Banking Portal on AWS EKS

![AWS](https://img.shields.io/badge/AWS-EKS%20%7C%20RDS%20%7C%20ECR%20%7C%20CloudWatch-232F3E?logo=amazonaws&logoColor=white)
![Terraform](https://img.shields.io/badge/IaC-Terraform-7B42BC?logo=terraform&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-1.31%20%7C%20Restricted%20PSS-326CE5?logo=kubernetes&logoColor=white)
![CI/CD](https://img.shields.io/badge/CI%2FCD-GitHub%20Actions%20(4--Gate)-2088FF?logo=githubactions&logoColor=white)
![Security](https://img.shields.io/badge/Security-Gitleaks%20%7C%20Semgrep%20%7C%20Trivy-00A86B)

An end-to-end **Zero-Trust DevSecOps 3-tier web platform** provisioned on AWS with Terraform, containerized with hardened Alpine images, scanned through a **4-gate fail-fast GitHub Actions CI/CD pipeline**, deployed to **Amazon EKS** under `restricted` Pod Security Standards, and monitored via **Amazon CloudWatch**.

> **Disclaimer:** This is a simulated banking portal built purely for DevSecOps learning and portfolio demonstration. It is not affiliated with State Bank of India (SBI) and contains no real customer or financial data.

---

## Architecture Overview

Every layer enforces least privilege and defense-in-depth from commit to runtime:

```text
Internet
  └── AWS Application Load Balancer (EKS Ingress)
        └── [Tier 1] sbi-frontend (Nginx Unprivileged, UID 101:101, Port 8080)
              └── [Tier 2] sbi-backend (Node.js 20 + Express, UID 1001:1001, Port 5000)
                    └── [Tier 3] Private Encrypted Amazon RDS PostgreSQL 16 (Port 5432, Forced TLS)

  * Direct Frontend → RDS traffic is blocked by Kubernetes VPC CNI NetworkPolicies.
  * EKS control plane audit logs, Container Insights, and pod logs stream to CloudWatch.
```

### Tech Stack

| Layer | Technologies |
| --- | --- |
| **Cloud & IaC** | AWS (VPC, EKS, ECR, RDS, ALB, IAM OIDC, CloudWatch), Terraform |
| **Application** | HTML/CSS/JS + Nginx Unprivileged (Frontend), Node.js 20 + Express (Backend) |
| **Database** | Amazon RDS PostgreSQL 16 (private subnets, encrypted storage, forced SSL/TLS) |
| **Security & CI/CD** | GitHub Actions, Gitleaks, Semgrep SAST, Trivy (IaC & Container), Self-Hosted Runner |
| **Observability** | CloudWatch Control Plane Audit Logs, Container Insights, Fluent Bit, ALB 5xx Alarm |

---

## Repository Structure

```text
sbi-devsecops-3tier/
├── .github/
│   └── workflows/
│       └── devsecops-cicd.yml     # 4-gate fail-fast CI/CD pipeline
├── backend/
│   ├── Dockerfile                 # Hardened node:20-alpine (UID 1001, npm stripped)
│   ├── package.json
│   └── server.js                  # Express API with Helmet, rate limiting & RDS TLS
├── database/
│   └── init.sql                   # Schema & seed data (executed via one-shot K8s Job)
├── frontend/
│   ├── Dockerfile                 # nginx-unprivileged:1.27-alpine (explicit USER 101:101)
│   ├── index.html                 # Banking portal UI
│   └── nginx.conf                 # Reverse proxy routing /api/ to backend service
├── k8s/
│   ├── 01-namespace.yaml          # restricted Pod Security Standard enforcement
│   ├── 02-db-init-job.yaml        # Hardened one-shot PostgreSQL schema initialization Job
│   ├── 03-backend.yaml            # Backend Deployment (read-only FS) & ClusterIP Service
│   ├── 04-frontend.yaml           # Frontend Deployment (emptyDir mounts) & ClusterIP Service
│   ├── 05-network-policy.yaml     # Default-deny + strict tier micro-segmentation
│   └── 06-ingress.yaml            # Internet-facing AWS ALB Ingress
└── terraform/
    ├── .trivyignore               # Scoped, justified IaC risk exceptions (terraform/ only)
    ├── ecr.tf                     # Immutable ECR repositories with scan-on-push
    ├── eks.tf                     # EKS 1.31 managed node group (AL2023) & CIDR-locked API
    ├── rds.tf                     # Private encrypted PostgreSQL 16 instance
    └── vpc.tf                     # Multi-AZ VPC with public/private subnets & Flow Logs
```

---

## 4-Gate Fail-Fast CI/CD Pipeline

Verified green on **Run `#4` (`5a32658`)** in **2m 6s** total duration. Any security failure halts downstream ECR pushes and production rollouts.

| Gate | Tooling / Runner | Verified Time | Security Purpose |
| --- | --- | --- | --- |
| **1. Secret Scan** | Gitleaks (`ubuntu-latest`) | `9s` | Scans full commit history (`fetch-depth: 0`); uploads `gitleaks-results.sarif` audit artifact |
| **2. SAST & IaC Scan** | Semgrep + Trivy (`ubuntu-latest`) | `27s` | Runs `p/owasp-top-ten` & `p/javascript`; scans `terraform/`, `k8s/`, `backend/`, and `frontend/` separately |
| **3. Build, Scan & Push** | Docker + Trivy + AWS OIDC (`ubuntu-latest`) | `44s` | Assumes IAM role via passwordless OIDC, blocks fixable `HIGH`/`CRITICAL` CVEs, pushes immutable `v-<run>-<sha>` tags to ECR |
| **4. Prod EKS Deploy** | Manual Approval + Self-Hosted Runner | `29s` | Pauses on GitHub `production` environment approval before rolling out images with `kubectl set image` |

### Key Pipeline Design Decisions

- **No Static AWS Keys:** Uses short-lived OIDC federation (`sts:AssumeRoleWithWebIdentity`) with least-privilege ECR-only permissions.
- **Immutable Artifacts:** ECR enforces tag immutability (`v-<run_number>-<short_sha>`), providing direct traceability from Git commit to running EKS pod.
- **Scoped Trivy Exceptions:** `terraform/.trivyignore` applies *only* to the `terraform/` scan — `k8s/`, `backend/`, and `frontend/` are enforced with zero ignores.

---

## Zero-Trust Security Hardening

### Infrastructure (Terraform)

- **VPC Flow Logs** enabled (`aws-0178` remediated in `vpc.tf`) for network traffic visibility and audit readiness.
- **Private Encrypted RDS PostgreSQL 16** placed inside private subnets with no public IP and forced SSL/TLS.
- **EKS API Access** restricted from `0.0.0.0/0` to the lab workstation's single `/32` CIDR with private endpoint access enabled.
- **Amazon ECR** configured with immutable tags and scan-on-push.

### Containers & Kubernetes (`sbi-bank` Namespace)

- **Pod Security Standards:** `enforce: restricted`, `audit: restricted`, `warn: restricted`.
- **Least-Privilege Runtime:** Non-root numeric UIDs (`1001:1001` backend, `101:101` frontend), `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`, `capabilities.drop: ["ALL"]`, `seccompProfile: RuntimeDefault`, and `automountServiceAccountToken: false`.
- **Secrets Hygiene:** Database credentials injected via Kubernetes Secrets; no hardcoded secrets in manifests or Git history.
- **Micro-Segmentation (VPC CNI NetworkPolicies):**
  - `default-deny-all` blocks all ingress and egress by default.
  - `allow-frontend` permits ingress from VPC CIDR (`10.0.0.0/16`) on `8080`, egress only to `sbi-backend:5000` and DNS (`53`).
  - `allow-backend` permits ingress only from `sbi-frontend` on `5000`, egress only to private DB subnets on `5432` and DNS (`53`).
  - `allow-db-init` permits egress only to private DB subnets on `5432` and DNS (`53`).

---

## Real Engineering & Debugging Wins

| Issue Encountered | Root Cause | Fix Applied (No Blind Bypass) |
| --- | --- | --- |
| **AWS OIDC `Not authorized` error** | CloudTrail revealed GitHub's `sub` claim appended immutable numeric IDs (`@<OWNER_ID>` / `@<REPO_ID>`). | Pinned the exact immutable `sub` claim in IAM `StringEquals` instead of using `*` wildcards (protects against repo-rename hijacking). |
| **Trivy blocked ECR push (`0` app CVEs)** | App `node_modules` had zero vulnerabilities; failures came from Alpine packages and unused bundled `npm` CLI deps (`node-tar`, `minimatch`, `brace-expansion`). | Added `apk upgrade --no-cache` and stripped `npm`, `corepack`, and `yarn` from the runtime image, cutting attack surface to zero fixable `HIGH`/`CRITICAL` CVEs. |
| **Trivy `DS-0002` on Nginx Dockerfile** | Static Dockerfile scan flagged missing `USER` instruction even though `nginx-unprivileged` defaults to UID `101`. | Explicitly pinned `USER 101:101` (matching `k8s/04-frontend.yaml`) and ran `apk upgrade --no-cache` before dropping privileges. |
| **EKS API locked to `/32` CIDR** | Ephemeral GitHub-hosted runners cannot reach a `/32`-restricted Kubernetes API. | Split CI/scan/ECR push onto `ubuntu-latest` (via OIDC) and routed approved EKS rollouts through a `/32`-whitelisted self-hosted runner. |
| **Terraform version & Trivy multi-target errors** | Deprecated RDS `16.3` / EKS `1.31` AL2 defaults; `.terraform/` sample manifests triggered `KSV-0014`; Trivy CLI rejects multiple target paths in one call. | Switched to PostgreSQL `16` and `AL2023_x86_64_STANDARD`, added `--skip-dirs .terraform`, and looped `trivy config` per directory. |

### Documented `.trivyignore` Exceptions (`terraform/` Only)

- **`AWS-0040` / `AWS-0041`:** EKS public endpoint is restricted from `0.0.0.0/0` to `<WORKSTATION_IP>/32` because the lab workstation sits in the default VPC. Production path: `public_access = false` with an internal bastion/VPN/runner.
- **`AWS-0104`:** Default `egress_all` on upstream EKS node security group required for ECR pulls and AWS APIs in this lab. Mitigated at the pod layer via NetworkPolicies; production path uses VPC Endpoints and strict port-level egress (`443`/`53`/`5432`).

---

## CloudWatch Observability

- **EKS Control Plane Logging:** Enabled all 5 audit log streams (`api`, `audit`, `authenticator`, `controllerManager`, `scheduler`) in `/aws/eks/sbi-devsecops-eks/cluster`.
- **Container Insights & Pod Logs:** Installed the `amazon-cloudwatch-observability` EKS add-on in its dedicated `amazon-cloudwatch` namespace (keeping `sbi-bank` strictly `restricted`), collecting Fluent Bit application, dataplane, and host logs.
- **ALB Error Alerting:** Configured CloudWatch metric alarm `sbi-alb-5xx-errors` monitoring `HTTPCode_ELB_5XX_Count` (`Sum > 5` over 5 minutes).

Sample **CloudWatch Logs Insights** query for `/aws/containerinsights/sbi-devsecops-eks/application`:

```sql
fields @timestamp, kubernetes.pod_name, log
| filter kubernetes.namespace_name = "sbi-bank"
| sort @timestamp desc
| limit 25
```

---

## Quick Reproduction & Safe Teardown

### Prerequisites

- AWS account & CLI configured (`ap-south-1`), `terraform`, `kubectl`, `helm`, `eksctl`, `docker`, `trivy`
- GitHub repo secret: `AWS_ROLE_ARN` = `arn:aws:iam::<AWS_ACCOUNT_ID>:role/sbi-github-actions-ecr-role`
- GitHub Environment: `production` with required reviewer enabled
- Self-hosted runner registered on the `/32`-whitelisted EC2 workstation

### High-Level Deployment Flow

```bash
# 1. Scan & provision AWS infrastructure
cd terraform
trivy config --skip-dirs .terraform --severity HIGH,CRITICAL .
export TF_VAR_db_password="<STRONG_DB_PASSWORD>"
terraform init && terraform apply -auto-approve

# 2. Configure kubeconfig, VPC CNI NetworkPolicy & AWS Load Balancer Controller
aws eks update-kubeconfig --region ap-south-1 --name sbi-devsecops-eks

# 3. Create Secret/ConfigMap & apply hardened K8s manifests (k8s/01..06)
trivy config --severity HIGH,CRITICAL k8s/
kubectl apply -f k8s/

# 4. Push to main to trigger the 4-gate pipeline & approve production rollout in GitHub Actions
```

### Safe Teardown Order (Zero Idle Cost)

1. Delete `k8s/06-ingress.yaml` and wait until the AWS ALB is fully deleted, then delete namespace `sbi-bank`.
2. Uninstall `aws-load-balancer-controller` (Helm + `eksctl` IAM ServiceAccount) and `amazon-cloudwatch-observability` add-on; detach `CloudWatchAgentServerPolicy`.
3. Empty `sbi-backend` and `sbi-frontend` ECR repositories.
4. Run `terraform destroy -auto-approve` in `terraform/`.
5. Delete the `sbi-alb-5xx-errors` CloudWatch alarm and `/aws/*sbi-devsecops-eks*` log groups; stop/uninstall the self-hosted runner service.
6. Verify zero leftover EKS clusters, RDS instances, ALBs, NAT gateways, unattached EIPs, or orphan EBS volumes, then terminate the EC2 workstation.

---

## Future Enhancements

- Attach a custom domain using **Route 53** + **AWS ACM TLS 1.3** certificate on the ALB with HTTP-to-HTTPS `301` redirect.
- Disable the EKS public endpoint entirely (`public_access = false`) and adopt **VPC Endpoints** (ECR, S3, CloudWatch, STS) with strict node egress rules.
- Pin the **AWS RDS CA certificate bundle** (`global-bundle.pem`) inside the backend image for strict TLS verification (`rejectUnauthorized: true`).
- Harden frontend DOM rendering by replacing `innerHTML` with `textContent` / `createElement` and wire **SNS notifications** to `sbi-alb-5xx-errors`.
- Sync `cluster_enabled_log_types` in `terraform/eks.tf` so IaC matches the live CloudWatch control plane logging configuration.
## Screenshots

<img width="1920" height="1020" alt="Screenshot (25)" src="https://github.com/user-attachments/assets/68992dd5-099d-433a-9532-1a45ca9a6e26" />
<img width="1920" height="971" alt="Screenshot (24)" src="https://github.com/user-attachments/assets/bd45bf94-d3c3-4910-a1d2-dbc51fd8d291" />
<img width="1920" height="1014" alt="Screenshot (26)" src="https://github.com/user-attachments/assets/280c1581-820f-44f9-9085-e3bf9bd4ca61" />


---

## Author

**Swapnil Uttare** — DevOps & Cloud Security Enthusiast  
GitHub: [@swapniluttare-devops](https://github.com/swapniluttare-devops)
