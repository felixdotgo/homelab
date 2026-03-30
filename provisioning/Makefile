PROVISION_DIR := $(shell dirname $(realpath $(lastword $(MAKEFILE_LIST))))
ANSIBLE_DIR := $(PROVISION_DIR)/ansible

.PHONY: setup-pxe discover provision add-node

# Install and configure PXE boot server on master node
# Use LOCAL_ISO=/path/to/file.iso to skip downloading
setup-pxe:
	@bash $(PROVISION_DIR)/pxe/setup-pxe.sh

# Discover new nodes on the network (DHCP leases, mDNS, ARP)
discover:
	@bash $(PROVISION_DIR)/discover-nodes.sh

# Run Ansible to provision all worker nodes in inventory
provision:
	cd $(ANSIBLE_DIR) && ansible-playbook -i inventory.ini playbook.yml

# Wait for a new node then provision it
# Usage: make add-node IP=192.168.1.x
#    or: make add-node IP=k3s-worker.local
add-node:
ifndef IP
	$(error Usage: make add-node IP=192.168.1.x  or  make add-node IP=k3s-worker.local)
endif
	@bash $(PROVISION_DIR)/wait-for-node.sh $(IP)
	cd $(ANSIBLE_DIR) && ansible-playbook -i inventory.ini playbook.yml --limit $(IP)
