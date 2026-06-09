# 🔬 Homelab
## The story
After working with Kubernetes for a year, I think it's time to build a cluster at home. There are so many GitHub repositories or youtube tutorials out there that I could use and instantly start. But doing it myself from scratch is more valuable for me. So I created this repo.


## 🚨 Prerequisites
- cmake (aka make)
- kubectl
- helm3
- helmfile


## My homelab specs and cost
| # | Specs | Cost |
| - | - | - |
| Internet connection | 1Gbps bandwidth | $10/month |
| Router              | Xiaomi CR6608 | $30 (I bought a used one on Shopee) |
| Cluster             | Dell optiplex 3060 small form factor: <ul><li>Intel core i5 8400</li><li>16GB RAM</li><li>256GB SSD</li></ul> | $250 |
| Operating System    | Ubuntu Server 22.04 | Free |

## Deployment paths

Choose the path that matches the hardware you currently have.

### Case 1: One laptop and one PC server, manual OS install

Use this path when the PC already has Ubuntu Server installed, or when you are okay installing Ubuntu Server manually from a USB drive.

In this setup:
- The laptop is your control machine.
- The PC is the single-node K3s server.
- PXE is not required.

On the PC server, install the basic tools and clone this repo:
```bash
sudo apt update
sudo apt install -y git make curl
git clone <repo-url> homelab
cd homelab
```

Bootstrap the PC as the K3s master node:
```bash
make bootstrap:master
```

After the master node starts, the script creates `kube_config` in the repo root. Copy it from the PC to your laptop:
```bash
mkdir -p ~/.kube
scp <server-user>@<server-ip>:~/homelab/kube_config ~/.kube/config
```

Verify from the laptop:
```bash
kubectl get nodes
```

For a one-PC homelab, this is enough to deploy base services and workloads.

### Case 2: One laptop and one PC server, PXE install the master OS

Use this path when you want the laptop to install Ubuntu Server onto the PC through the network. This is the most automated flow available with one laptop and one PC.

In this setup:
- The laptop temporarily acts as the PXE/TFTP/HTTP server.
- The PC boots from the network and installs Ubuntu Server using autoinstall.
- After the PC reboots into Ubuntu, you SSH into it and run `make bootstrap:master`.

Important constraints:
- The laptop and PC must be on the same LAN, preferably wired Ethernet.
- The PC BIOS/UEFI must have network boot/PXE enabled.
- The autoinstall config uses the whole target disk. Back up anything important on the PC first.
- Review `provisioning/pxe/dnsmasq.conf` before running PXE. Set `interface` and `dhcp-range` for your LAN.
- Review `provisioning/autoinstall/user-data`. Set hostname, username, password hash, and SSH public key before booting the PC.

On the laptop, install the required client tools and clone this repo:
```bash
sudo apt update
sudo apt install -y git make curl kubectl helm
git clone <repo-url> homelab
cd homelab
```

Prepare the PXE server:
```bash
make provision:pxe
```

Optional overrides:
```bash
# Reuse a local ISO instead of downloading one
LOCAL_ISO=/path/to/ubuntu-22.04.5-live-server-amd64.iso make provision:pxe

# Change the Ubuntu ISO version
UBUNTU_VERSION=22.04.5 make provision:pxe
```

Boot the PC from network/PXE. After Ubuntu installation finishes and the PC reboots, discover its IP from the laptop:
```bash
make provision:discover
```

SSH into the PC, clone the repo, and bootstrap it as the K3s master:
```bash
ssh <server-user>@<server-ip>
sudo apt update
sudo apt install -y git make curl
git clone <repo-url> homelab
cd homelab
make bootstrap:master
```

Copy kubeconfig back to the laptop:
```bash
mkdir -p ~/.kube
scp <server-user>@<server-ip>:~/homelab/kube_config ~/.kube/config
kubectl get nodes
```

At this point the PC is your master node. You can deploy base services and workloads from the laptop or from the PC.

### Case 3: Add worker nodes after the master exists

Use this path only when you have extra machines beyond the first PC server.

If the worker already has Ubuntu Server installed, create `.env` on the worker from `sample.env`:
```bash
# The master node IP is the IP of the machine that you run master node on it
K3S_URL=https://<your_master_node_ip>:6443
# The token value could be found at /var/lib/rancher/k3s/server/token
K3S_TOKEN="<your_token_value>"
```

Then join it to the cluster:
```bash
make bootstrap:worker
```

If you want to install worker OS images by PXE, run the PXE server from the existing master node or another machine on the LAN:
```bash
make provision:pxe
make provision:discover
```

Copy the example Ansible inventory and fill in worker IPs, K3s URL, token, and K3s version:
```bash
cp provisioning/ansible/inventory.example.ini provisioning/ansible/inventory.ini
vim provisioning/ansible/inventory.ini
```

Provision all workers in the inventory:
```bash
make provision:nodes
```

Or wait for and provision a single worker:
```bash
make provision:node IP=<node-ip-or-hostname>
```

The old `make run-master`, `make run-worker`, `setup-pxe`, `discover`, `provision`, and `add-node` targets are still available as aliases.


## Deploy workloads
<span style="color:red">Please note that in this section you must do step by step to make sure your cluster can publish to the internet.</span>
### 1. Update configurations
#### Cloudflare
I don't have a static IP address at home, so the best choice until now is CloudFlare Tunnel - it's fast and free. In my experience with CloudFlare Tunnel, the speed is pretty quick if you want to publish a blog, or in my friend's use case, the media server can stream with a buffer time around seconds. You can learn how to create your tunnel [here](https://developers.cloudflare.com/cloudflare-one/connections/connect-apps/install-and-setup/tunnel-guide/remote/). After you created your tunnel, get the token value like the image below and decode it with base64.
![](docs/images/connector-a2c43c46.png)
You will have structure like this when decode the token value
```json
{
    "a":"...", // this is account tag
    "t":"...", // this is tunnel ID
    "s":"..." // this is tunnel secret
}
```

Keep local-only overrides in `values.local.yaml` next to any chart values file. Files matching `*.local.yaml` are ignored by git and are loaded by Helmfile when present. For Cloudflare Tunnel, put your real tunnel values in `k8s/base/cloudflared/values.local.yaml` and keep `values.yaml` as the tracked example/default.
#### Gitea (under testing)
Gitea will be exposed to the internet by using CloudFlare Tunnel. Unfortunately, default port 22 is not supported ([read more here](https://developers.cloudflare.com/fundamentals/get-started/reference/network-ports/)), then we need to work around with `~/.ssh/config` file.

First of all, update your config in `k8s/workloads/gitea/values.local.yaml`. For example, ssh domain is `git.yourdomain.com` and gitea domain is `gitea.yourdomain.com`, we will have `~/.ssh/config` like this
```
Host git.yourdomain.com
    ProxyCommand /usr/local/bin/cloudflared access ssh --hostname %h
```
Please note that your need to change `/usr/local/bin/cloudflared` path match the path on your machine.

Gitea expects these Kubernetes Secrets by default:
```bash
kubectl create namespace gitea
kubectl -n gitea create secret generic gitea-admin-auth \
  --from-literal=username=gitea_admin \
  --from-literal=password='<admin-password>' \
  --from-literal=email=gitea@local.domain
kubectl -n gitea create secret generic gitea-postgresql-auth \
  --from-literal=postgres-password='<postgres-password>'
```

Finally, update your tunnel public hostnames and you're good to go
![](docs/images/tunnel-config.jpg)
### 2. Deploy base workloads
After finishing the configuration part, use these commands to deploy base workloads for our cluster. These workloads will be the backbone for the entire cluster, they are including monitoring, cert manager, tunnel, ...
```bash
make deploy:base
```
### 3. Deploy workloads
Finally after base workloads has been deployed, you can deploy your workloads. This `workloads` directory will be the place that you put all of your k8s applications.
```bash
make deploy:workloads
```

Run local checks before deploying:
```bash
make validate
```

## PXE provisioning notes

The `provisioning` directory contains the optional PXE/autoinstall flow. It prepares:
- TFTP boot files under `/srv/tftp`.
- Autoinstall HTTP files under `/srv/autoinstall`.
- A proxy-DHCP `dnsmasq` config for PXE boot.
- Ansible tasks for installing the K3s agent on worker nodes.

Use it in two different ways:
- From the laptop, to install Ubuntu Server onto the first PC before that PC becomes the master.
- From an existing master, to install and join additional worker nodes later.

Do not expect the first PC to PXE provision itself before it has an OS. A PXE server must already be running somewhere else on the LAN. With one laptop and one PC, that "somewhere else" is the laptop.

## Added applications
| Logo | Name | Description |
| - | - | - |
| <img src="https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/images/NGINX-Ingress-Controller-product-icon.svg" width="48px" /> | ingress-nginx | Kubernetes ingress. |
| <img src="https://raw.githubusercontent.com/cert-manager/cert-manager/d53c0b9270f8cd90d908460d69502694e1838f5f/logo/logo-small.png" width="48px" /> | Cert manager | Let's encrypt certificate manager. |
| <img src="https://gitlab.com/uploads/-/system/project/avatar/928825/grafana_icon.png" width="48px" /> | Grafana | Dashboard monitoring. |
| <img src="https://files.readme.io/e5e1b43-grafana-loki.png" width="48px" /> | Loki | Log aggregation for grafana. |
| <img src="https://cdn.iconscout.com/icon/free/png-128/free-prometheus-282488.png?f=webp" width="48px" /> | Prometheus | Monitoring system. |
| <img src="https://upload.wikimedia.org/wikipedia/commons/9/94/Cloudflare_Logo.png" width="48px" /> | Cloudflare Tunnel | To expose cluster to the internet, remote SSH access. |
| <img src="https://upload.wikimedia.org/wikipedia/commons/thumb/b/bb/Gitea_Logo.svg/2048px-Gitea_Logo.svg.png" width="48px" /> | Gitea | Replacement for Github, Gitlab. |
| <img src="https://static-00.iconduck.com/assets.00/adguard-home-icon-2023x2048-zxumr62h.png" width="48px" /> | Adguard Home | Adblocker, local DNS resolver. |
| <img src="https://store-images.s-microsoft.com/image/apps.47863.13708520482797562.a4cf2c03-c467-43da-8665-3f4f7f623ce8.b5a36b4e-d901-44b9-8a8f-44f323dd0fbe" width="48px" /> | Focalboard | Task management tool. Trello, Asana alternative. |

## Note
Currently, the script to deploy the k8s cluster still not convenient. I'm still working to make it more friendly and easy to use.
## License
This repository was published under MIT license. Take a look at `LICENSE` file for more detail.
