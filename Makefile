.DEFAULT_GOAL := help

LAB  := _foundation/tools/lab.sh

.PHONY: help tui list lab lab-shell lab-check lab-reset lab-verify lab-down lab-clean

help: ## Show available targets
	@awk 'BEGIN {FS = ":.*## "}; /^[a-z-]+:.*## / {printf "  %-12s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

tui: ## Browse, filter and play labs against a timer
	cd _foundation/tui && go run . -labs "$(CURDIR)"

list: ## List labs; filter with TAG=systemd
	@$(LAB) list $(TAG)

lab: ## Start a lab and open a shell: make lab NAME=log-hog
	@$(LAB) start $(NAME)

lab-shell: ## Open another shell in a running lab
	@$(LAB) shell $(NAME)

lab-check: ## Check whether the lab is solved
	@$(LAB) check $(NAME)

lab-reset: ## Destroy the lab and start it fresh
	@$(LAB) reset $(NAME)

lab-verify: ## (authors) prove check fails when broken and passes after solution
	@$(LAB) verify $(NAME)

lab-down: ## Remove all lab containers and lab images (only ours; keeps shared bases)
	@$(LAB) down

lab-clean: ## lab-down + shared base images; ALL=1 also the images labs pull
	@$(LAB) clean $(if $(ALL),--all)
