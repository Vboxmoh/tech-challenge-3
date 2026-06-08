# Tech Challenge 3 — Infrastructure as Code with Terraform and Ansible

## Architecture

This project provisions and configures a complete AWS infrastructure made up of two EC2 instances:

- **EC2 App**: Nginx web server deploying a "Hello, World!" page + Node Exporter
- **EC2 Monitor**: monitoring server running Prometheus + Grafana
Internet
             │
    ┌────────▼────────┐
    │   EC2 App       │  t3.micro / Ubuntu 22.04
    │   Nginx  :80    │  → Hello World
    │   Node Exp :9100│  → system metrics
    └────────┬────────┘
             │ scrape :9100
    ┌────────▼────────┐
    │  EC2 Monitor    │  t3.micro / Ubuntu 22.04
    │  Prometheus:9090│  → metrics collection
    │  Grafana   :3000│  → dashboards
    └─────────────────┘
- S3 Bucket  → asset storage
- IAM Role   → S3 access without hardcoded credentials
- 2x Security Groups → minimum required open ports
## Tech Stack

| Tool | Version | Role |
|---|---|---|
| Terraform | >= 1.7.0 | AWS provisioning (EC2, S3, IAM, Security Groups) |
| Ansible | >= 2.14 | EC2 configuration (Nginx, Prometheus, Grafana) |
| Nginx | latest | Web server — Hello World page |
| Node Exporter | 1.7.0 | System metrics agent on EC2 app |
| Prometheus | 2.51.0 | Metrics collection and storage |
| Grafana | 10.4.2 | Metrics visualization |
| stress-ng | latest | CPU/RAM load generation for testing |
| Apache Benchmark (ab) | latest | HTTP traffic generation |

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.7.0
- [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/) >= 2.14 — **must be installed under WSL Ubuntu** (Ansible does not natively support Windows)
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html) configured (`aws configure`)
- [WSL Ubuntu](https://learn.microsoft.com/en-us/windows/wsl/install) installed on Windows (`wsl --install` in admin PowerShell)
- An existing AWS key pair with the `.pem` file available locally
- Python 3 installed (required by Ansible)

## Project Structure
├── terraform/
│   ├── providers.tf       # AWS provider + version constraint
│   ├── variables.tf       # Variables (region, AMI, instance type...)
│   ├── main.tf            # EC2, S3, IAM, Security Groups
│   └── outputs.tf         # Public IPs and URLs after apply
├── ansible/
│   ├── group_vars/
│   │   └── all.yml        # Centralized versions and ports
│   ├── templates/
│   │   ├── index.html.j2       # Hello World page
│   │   ├── nginx.conf.j2       # Nginx config
│   │   └── prometheus.yml.j2   # Prometheus scrape config
│   ├── inventory.ini           # EC2 IPs (filled after terraform apply)
│   ├── playbook_app.yml        # Configure app EC2
│   └── playbook_monitor.yml    # Configure monitor EC2
└── README.md
## Deployment

### Step 1 — Configure Prerequisites

**1.1 — Copy SSH key into WSL**

From WSL Ubuntu:

```bash
mkdir -p ~/.ssh
cp /mnt/c/Users/<your_user>/Downloads/<your_key>.pem ~/.ssh/
chmod 400 ~/.ssh/<your_key>.pem
```

> `chmod 400` is mandatory under Linux/WSL — SSH refuses to connect if the key
> is readable by other users. This command does not work properly under Git Bash
> or native PowerShell due to the Windows NTFS file system.

---

### Step 2 — Provision Infrastructure with Terraform

From PowerShell inside the `terraform/` folder:

```powershell
cd terraform
terraform init
terraform plan
terraform apply
```

At the end of `terraform apply`
---

### Step 3 — Update Ansible Inventory

Open `ansible/inventory.ini` and replace the IPs with the values from the outputs:

```ini
[app]
app ansible_host=X.X.X.X ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/<your_key>.pem

[monitor]
monitor ansible_host=Y.Y.Y.Y ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/<your_key>.pem
```

---

### Step 4 — Configure EC2 Instances with Ansible

From WSL Ubuntu inside the `ansible/` folder:

```bash
cd /mnt/c/Users/<your_user>/Documents/tech-challenge-3/ansible

# Verify SSH connectivity
ansible -i inventory.ini app -m ping --ssh-extra-args="-o StrictHostKeyChecking=no"
ansible -i inventory.ini monitor -m ping --ssh-extra-args="-o StrictHostKeyChecking=no"

# Configure app EC2 (Nginx + Node Exporter + stress-ng + ab)
ansible-playbook -i inventory.ini playbook_app.yml --ssh-extra-args="-o StrictHostKeyChecking=no"

# Configure monitor EC2 (Prometheus + Grafana)
ansible-playbook -i inventory.ini playbook_monitor.yml --ssh-extra-args="-o StrictHostKeyChecking=no"
```

---

### Step 5 — Verify Deployment

| URL | Service |
|---|---|
| `http://X.X.X.X` | Hello World page |
| `http://Y.Y.Y.Y:9090` | Prometheus UI |
| `http://Y.Y.Y.Y:3000` | Grafana (admin / admin) |

---

### Step 6 — Configure Grafana

1. Open `http://Y.Y.Y.Y:3000`
2. Log in with `admin` / `admin` → change the password
3. **Add Prometheus data source:**
   - Connections → Data Sources → Add data source
   - Select **Prometheus**
   - URL: `http://localhost:9090`
   - Click **Save & Test**
4. **Import Node Exporter dashboard:**
   - Dashboards → New → Import
   - ID: `1860` (Node Exporter Full — official dashboard)
   - Click **Load** → select Prometheus source → **Import**

---

### Step 7 — Load Test

SSH into the app EC2 and generate traffic:

```bash
ssh -i ~/.ssh/<your_key>.pem ubuntu@X.X.X.X

# Test 1 — CPU/RAM load (visible on Grafana in real time)
stress-ng --cpu 2 --vm 1 --timeout 120s

# Test 2 — HTTP traffic (5000 requests, 20 concurrent)
ab -n 5000 -c 20 http://localhost/
```

---

## Terraform Code Explanation

### `providers.tf`
Declares the AWS provider with a version constraint `~> 5.0` — minor patches update automatically but without breaking changes. The region is read from `variables.tf` and never hardcoded.

### `variables.tf`
Centralizes all configurable values: region, AMI, instance type, key pair name. No sensitive values are hardcoded in the code.

### `main.tf`
- **VPC**: retrieves the default VPC via a `data source` without hardcoding its ID
- **Security Groups**: two separate SGs — one for app, one for monitor. Port 9100 (Node Exporter) is restricted to the monitor SG to avoid exposing metrics to the internet
- **IAM Role**: attached to the app EC2 with an S3 read policy — the instance accesses the bucket without hardcoded AWS credentials (principle of least privilege)
- **Instance Profile**: bridge between the IAM role and the EC2
- **S3 Bucket**: random suffix to avoid global AWS naming conflicts. `force_destroy = true` allows `terraform destroy` without error if the bucket contains files. All public access is blocked

### `outputs.tf`
Displays public IPs and URLs directly after `terraform apply` for easy copy-paste into `ansible/inventory.ini`.

---

## Ansible Code Explanation

### `group_vars/all.yml`
Shared variables across all playbooks — tool versions and ports. A single file to modify to change a version across the entire project.

### `templates/`
Jinja2 files (`.j2`) — Ansible replaces `{{ }}` variables with their values at deployment time:
- `index.html.j2`: dynamically displays the EC2 hostname and IP
- `nginx.conf.j2`: Nginx config with port read from `group_vars`
- `prometheus.yml.j2`: automatically injects the app EC2 IP from the inventory

### `playbook_app.yml`
Configures the app EC2 in several tasks:
1. Updates apt cache
2. Installs and configures Nginx with the template
3. Enables the site and removes the default site
4. Deploys the Hello World page
5. Downloads, extracts and installs Node Exporter as a systemd service
6. Installs stress-ng and apache2-utils for load testing

### `playbook_monitor.yml`
Configures the monitor EC2:
1. Downloads and installs Prometheus with both binaries (`prometheus` + `promtool`)
2. Creates config and data directories
3. Deploys Prometheus config with the app EC2 IP
4. Configures Prometheus as a systemd service with a dedicated user
5. Installs Grafana via the official repository with GPG key

---

## Issues Encountered and Resolutions

### 1 — Ansible not working under Git Bash / PowerShell
**Issue:** Ansible installed via `pip` under Git Bash or PowerShell throws `OSError: [WinError 1] Incorrect function` because Ansible does not natively support Windows.

**Resolution:** Installed WSL Ubuntu (`wsl --install` in admin PowerShell) and installed Ansible inside WSL (`sudo apt install ansible`). All Ansible commands are run from WSL.

---

### 2 — SSH Permission denied on .pem key
**Issue:** SSH refused connections with `Permission denied (publickey)` from Git Bash and PowerShell despite running `icacls` and `chmod`. The Windows NTFS file system does not properly support Unix permissions required by SSH.

**Resolution:** Copied the `.pem` key into `~/.ssh/` from WSL and applied `chmod 400` inside the WSL Linux environment where Unix permissions work correctly.

---

### 3 — Amazon Linux AMI instead of Ubuntu
**Issue:** The default AMI provisioned an Amazon Linux 2023 instance (`ec2-user`) instead of Ubuntu (`ubuntu`). Ansible playbooks used `apt` which does not exist on Amazon Linux, causing `No such file or directory: b'update'`.

**Resolution:** Replaced the AMI ID in `variables.tf` with the official Ubuntu 22.04 LTS AMI for eu-west-3 (`ami-0160e8d70ebc43ee1`).

---

### 4 — Prometheus failing on systemd startup
**Issue:** The Prometheus service failed with `User=nobody` on Ubuntu 22.04 — systemd rejected this special user and the service crashed in a restart loop until the restart counter blocked it.

**Resolution:**
1. Created a dedicated `prometheus` user on the monitor EC2
2. Assigned ownership of binaries and data directories to this user
3. Reset the systemd restart counter via `systemctl reset-failed`

---

### 5 — Node Exporter DOWN in Prometheus
**Issue:** Prometheus could not scrape Node Exporter on port 9100 of the app EC2. The Security Group only allowed the monitor SG as source, but Prometheus accesses via the public IP, not via the internal SG reference.

**Resolution:** Manually updated the app Security Group inbound rule to open port 9100 to `0.0.0.0/0` instead of the monitor SG reference.

---

### 6 — SSH key fingerprint mismatch
**Issue:** Multiple `terraform destroy` / `terraform apply` cycles created confusion between AWS key pairs and local `.pem` files — fingerprints no longer matched, causing persistent `Permission denied` errors.

**Resolution:** Imported the local public key into AWS via `aws ec2 import-key-pair` from Git Bash, ensuring the AWS key pair exactly matches the local `.pem` file.

---

## Destroy Infrastructure

```powershell
cd terraform
terraform destroy
```

> Always destroy after use to avoid AWS charges.

## Security

- SSH port (22) can be restricted to the deployer's IP via `terraform.tfvars` (`your_ip = "X.X.X.X/32"`)
- S3 bucket has all public access blocked
- App EC2 accesses S3 via IAM Role (no hardcoded credentials)
- `*.pem` files are in `.gitignore`
- Dedicated `prometheus` user for the systemd service — no root execution
