SHELL := /bin/bash
export ANSIBLE_VAULT_PASSWORD_FILE := $(CURDIR)/.vault-pass
LAB_PROFILE ?= lite
export LAB_PROFILE

.DEFAULT_GOAL := help
.PHONY: help lab-up harden idempotency simulate evidence lab-down lint vault-init demo

help: ## Show the targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-12s %s\n", $$1, $$2}'

lab-up: ## Create the VMs (LAB_PROFILE=lite|full) and the Ansible inventory
	@scripts/lab-up.sh

harden: ## Lynis "before" scan, run site.yml, Lynis "after" scan
	@scripts/harden.sh

idempotency: ## Run site.yml twice; fail if the second run changes anything
	@scripts/check-idempotency.sh

simulate: ## Run the three attack simulations and save the alerts
	@scripts/simulate/run-all.sh

evidence: ## Collect dated SOC 2 evidence into evidence/<date>/
	@scripts/collect-evidence.sh

lab-down: ## Delete the VMs (keeps evidence/, the vault and the SSH key)
	@scripts/lab-down.sh

lint: ## yamllint, ansible-lint and shellcheck
	yamllint -s .
	ansible-lint
	shellcheck -x scripts/*.sh scripts/lib/*.sh scripts/simulate/*.sh

vault-init: ## Create .vault-pass and an encrypted vault with random secrets
	@scripts/vault-init.sh

demo: lab-up harden idempotency simulate evidence ## The whole flow, start to finish
