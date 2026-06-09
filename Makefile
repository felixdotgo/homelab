.PHONY: help bootstrap\:master bootstrap\:worker deploy\:base deploy\:workloads validate validate\:shell validate\:yaml validate\:helmfile run-master run-worker

SHELL_SCRIPTS := $(shell find setup k8s -name '*.sh' -type f)
YAML_FILES := $(shell find k8s -name '*.yaml' -o -name '*.yml')

help:
	@printf "Homelab targets:\n"
	@printf "  bootstrap:master    Install and configure the K3s server node\n"
	@printf "  bootstrap:worker    Join a worker node to the K3s cluster\n"
	@printf "  deploy:base         Deploy base cluster services\n"
	@printf "  deploy:workloads    Deploy application workloads\n"
	@printf "  validate            Run all local validation checks\n"
	@printf "  validate:shell      Check shell script syntax\n"
	@printf "  validate:yaml       Check Kubernetes YAML syntax\n"
	@printf "  validate:helmfile   Lint Helmfile states\n"

bootstrap\:master:
	@bash ./setup/master-node.sh

bootstrap\:worker:
	@bash ./setup/worker-node.sh

deploy\:base:
	@bash ./k8s/base/deploy.sh

deploy\:workloads:
	@bash ./k8s/workloads/deploy.sh

validate: validate\:shell validate\:yaml validate\:helmfile

validate\:shell:
	@bash -n $(SHELL_SCRIPTS)

validate\:yaml:
	@python3 -c 'import pathlib, sys, yaml; [yaml.safe_load_all(p.read_text()) for p in map(pathlib.Path, sys.argv[1:])]' $(YAML_FILES)

validate\:helmfile:
	@command -v helmfile >/dev/null 2>&1 || { echo "helmfile is required but was not found."; exit 127; }
	@cd k8s/base && helmfile lint
	@cd k8s/workloads && helmfile lint

run-master:
	@$(MAKE) bootstrap\:master

run-worker:
	@$(MAKE) bootstrap\:worker
