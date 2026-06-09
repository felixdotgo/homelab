PROVISION_DIR := $(shell dirname $(realpath $(lastword $(MAKEFILE_LIST))))
ANSIBLE_DIR := $(PROVISION_DIR)/ansible
INVENTORY := $(ANSIBLE_DIR)/inventory.ini

.PHONY: provision\:pxe provision\:discover provision\:nodes provision\:node setup-pxe discover provision add-node

# Install and configure PXE boot server on master node
# Use LOCAL_ISO=/path/to/file.iso to skip downloading
provision\:pxe:
	@bash $(PROVISION_DIR)/pxe/setup-pxe.sh

# Discover new nodes on the network (DHCP leases, mDNS, ARP)
provision\:discover:
	@bash $(PROVISION_DIR)/discover-nodes.sh

# Run Ansible to provision all worker nodes in inventory
provision\:nodes:
	@test -f $(INVENTORY) || { echo "Missing $(INVENTORY). Copy inventory.example.ini to inventory.ini and fill in node values."; exit 1; }
	cd $(ANSIBLE_DIR) && ansible-playbook -i inventory.ini playbook.yml

# Wait for a new node then provision it
# Usage: make add-node IP=192.168.1.x
#    or: make add-node IP=k3s-worker.local
provision\:node:
ifndef IP
	$(error Usage: make provision:node IP=192.168.1.x  or  make provision:node IP=k3s-worker.local)
endif
	@bash $(PROVISION_DIR)/wait-for-node.sh $(IP)
	@test -f $(INVENTORY) || { echo "Missing $(INVENTORY). Copy inventory.example.ini to inventory.ini and fill in node values."; exit 1; }
	cd $(ANSIBLE_DIR) && ansible-playbook -i inventory.ini playbook.yml --limit $(IP)

setup-pxe:
	@$(MAKE) provision\:pxe

discover:
	@$(MAKE) provision\:discover

provision:
	@$(MAKE) provision\:nodes

add-node:
	@$(MAKE) provision\:node IP="$(IP)"
