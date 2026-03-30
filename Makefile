%:
	@echo ""

run-master:
	@bash ./setup/master-node.sh

run-worker:
	@bash ./setup/worker-node.sh

# --- Provisioning ---
setup-pxe:
	@$(MAKE) -C provisioning setup-pxe

discover:
	@$(MAKE) -C provisioning discover

provision:
	@$(MAKE) -C provisioning provision

# Usage: make add-node IP=192.168.1.x
add-node:
	@$(MAKE) -C provisioning add-node IP=$(IP)
