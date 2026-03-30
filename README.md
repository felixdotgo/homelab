# 🔬 Homelab
## The story
After working with Kubernetes for a year, I think it's time to build a cluster at home. There are so many GitHub repositories or youtube tutorials out there that I could use and instantly start. But doing it myself from scratch is more valuable for me. So I created this repo.


## 🚨 Prerequisites
- make
- kubectl
- helm3
- helmfile
- ansible (for node provisioning)


## My homelab specs and cost
| # | Specs | Cost |
| - | -- | -- |
| Internet connection | 1Gbps bandwidth | $10/month |
| Router | Xiaomi CR6608 | $30 (I bought a used one on Shopee) |
| Switch | Unmanaged gigabit switch | |
| Cluster | Dell optiplex 3060 small form factor: <ul><li>Intel core i5 8400</li><li>16GB RAM</li><li>256GB SSD</li></ul> | $250 |
| Operating System | Ubuntu Server 22.04 | Free |

## Network topology
```
                    ┌──────────────┐
                    │   Internet   │
                    └──────┬───────┘
                           │
                    ┌──────┴───────┐
                    │    Router    │  Xiaomi CR6608
                    │  DHCP + NAT  │  192.168.1.1
                    └──────┬───────┘
                           │
                    ┌──────┴───────┐
                    │    Switch    │  Unmanaged gigabit
                    └──┬───┬───┬───┘
                       │   │   │
            ┌──────────┘   │   └──────────┐
            │              │              │
     ┌──────┴───────┐ ┌────┴─────┐ ┌──────┴───────┐
     │ Master Node  │ │ Worker 1 │ │  Worker N    │
     │ K3S Server   │ │ K3S Agent│ │  K3S Agent   │
     │ PXE Server   │ │          │ │              │
     │ 192.168.1.x  │ │192.168.1.│ │ 192.168.1.   │
     └──────────────┘ └──────────┘ └──────────────┘
      Dell Optiplex     New PCs via PXE boot
         3060
```
### How it works
- **Router** handles DHCP and internet access for all devices
- **Switch** connects all nodes on the same LAN segment
- **Master node** runs K3S server + PXE server (dnsmasq in proxy DHCP mode, does not conflict with router DHCP)
- **Worker nodes** PXE boot from master node, auto-install Ubuntu, then join the K3S cluster via Ansible
- **Cloudflare Tunnel** runs on the cluster to expose services to the internet without port forwarding

## Deploy cluster
### Master node
```bash
make run-master
```
After the master node started, you will see a `kube_config` file in the root, copy this file to `<home_path>/.kube/config` on your computer for managing the cluster later.
### Worker node
You can skip this part if you just want to run single node cluster. Before start your worker node, first create the `.env` file at the root directory with the following format
```bash
# The master node IP is the IP of the machine that you run master node on it
K3S_URL=https://<your_master_node_ip>:6443
# The token value could be found at /var/lib/rancher/k3s/server/token
K3S_TOKEN="<your_token_value>"
```
Then run your worker node
```bash
make run-worker
```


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

Go to `k8s/base/cloudflared/values.yaml` and update your tunnel informations.
#### Gitea (under testing)
Gitea will be exposed to the internet by using CloudFlare Tunnel. Unfortunately, default port 22 is not supported ([read more here](https://developers.cloudflare.com/fundamentals/get-started/reference/network-ports/)), then we need to work around with `~/.ssh/config` file.

First of all, update your config in `k8s/workloads/gitea/values.yaml`. For example, ssh domain is `git.yourdomain.com` and gitea domain is `gitea.yourdomain.com`, we will have `~/.ssh/config` like this
```
Host git.yourdomain.com
    ProxyCommand /usr/local/bin/cloudflared access ssh --hostname %h
```
Please note that your need to change `/usr/local/bin/cloudflared` path match the path on your machine.

Finally, update your tunnel public hostnames and you're good to go
![](docs/images/tunnel-config.jpg)
### 2. Deploy base workloads
After finishing the configuration part, use these commands to deploy base workloads for our cluster. These workloads will be the backbone for the entire cluster, they are including monitoring, cert manager, tunnel, ...
```bash
# Move to k8s/base directory
cd k8s/base
# Run deploy script
./deploy.sh
```
### 3. Deploy workloads
Finally after base workloads has been deployed, you can deploy your workloads. This `workloads` directory will be the place that you put all of your k8s applications.
```bash
# Move to k8s/workloads directory
cd k8s/workloads
# Run deploy script
./deploy.sh
```

## Added applications
| Logo | Name | Description |
| - | - | - |
| <img src="https://upload.wikimedia.org/wikipedia/commons/1/1b/Traefik.logo.png" width="48px" /> | Traefik | Kubernetes ingress. |
| <img src="https://raw.githubusercontent.com/cert-manager/cert-manager/d53c0b9270f8cd90d908460d69502694e1838f5f/logo/logo-small.png" width="48px" /> | Cert manager | Let's encrypt certificate manager. |
| <img src="https://gitlab.com/uploads/-/system/project/avatar/928825/grafana_icon.png" width="48px" /> | Grafana | Dashboard monitoring. |
| <img src="https://files.readme.io/e5e1b43-grafana-loki.png" width="48px" /> | Loki | Log aggregation for grafana. |
| <img src="https://cdn.iconscout.com/icon/free/png-128/free-prometheus-282488.png?f=webp" width="48px" /> | Prometheus | Monitoring system. |
| <img src="https://upload.wikimedia.org/wikipedia/commons/9/94/Cloudflare_Logo.png" width="48px" /> | Cloudflare Tunnel | To expose cluster to the internet, remote SSH access. |
| <img src="https://upload.wikimedia.org/wikipedia/commons/thumb/b/bb/Gitea_Logo.svg/2048px-Gitea_Logo.svg.png" width="48px" /> | Gitea | Replacement for Github, Gitlab. |
| <img src="https://static-00.iconduck.com/assets.00/adguard-home-icon-2023x2048-zxumr62h.png" width="48px" /> | Adguard Home | Adblocker, local DNS resolver. |
| <img src="https://store-images.s-microsoft.com/image/apps.47863.13708520482797562.a4cf2c03-c467-43da-8665-3f4f7f623ce8.b5a36b4e-d901-44b9-8a8f-44f323dd0fbe" width="48px" /> | Focalboard | Task management tool. Trello, Asana alternative. |

## Provision new node via LAN
You can automatically install Ubuntu Server and join a new physical PC to the cluster over the network.

### Prerequisites
- The new PC must support PXE boot (enable in BIOS)
- The new PC is connected to the same LAN as the master node

### 1. Setup PXE server (one-time on master node)
Before running, edit the following files with your settings:
- `provisioning/autoinstall/user-data` — set your SSH key, password, username
- `provisioning/pxe/dnsmasq.conf` — set the correct network interface
```bash
make setup-pxe

# Or use a local ISO instead of downloading
LOCAL_ISO=/path/to/ubuntu-22.04.5-live-server-amd64.iso make setup-pxe
```
### 2. Boot the new PC
Power on the new PC with PXE boot enabled. Ubuntu Server will be installed automatically.

### 3. Discover and provision the node
After the new PC finishes installation and reboots, find its IP:
```bash
# Scan the network for new nodes (DHCP leases, mDNS, ARP)
make discover
```
The node broadcasts itself as `k3s-worker.local` via mDNS (avahi). You can also find its IP in the dnsmasq DHCP lease table.

Once you have the IP, add it to `provisioning/ansible/inventory.ini`, then:
```bash
# Wait for node to be ready, then provision
make add-node IP=192.168.1.x

# Or use mDNS hostname
make add-node IP=k3s-worker.local

# Or provision all nodes in inventory
make provision
```

## Note
Currently, the script to deploy the k8s cluster still not convenient. I'm still working to make it more friendly and easy to use.
## License
This repository was published under MIT license. Take a look at `LICENSE` file for more detail.
