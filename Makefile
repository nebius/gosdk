help: ## show this message
	@echo "All commands can be run on local machine as well as inside dev container."
	@echo ""
	@sed -nE 's/^ *([^[:blank:]]+)[[:blank:]]*:[^#]*##[[:blank:]]*(.+)/\1\n\2/p' $(MAKEFILE_LIST) | tr '\n' '\0' | xargs -0 -n 2 printf '%-25s%s\n'
.PHONY: help

.DEFAULT_GOAL := help

test: ## run all tests
	@echo "+ $@"
	go test -race -p 8 -parallel 8 -timeout 1m ./...
.PHONY: test

test-cover: ## run all tests with code coverage
	@echo "+ $@"
	go test -race -p 8 -parallel 8 -timeout 1m -coverpkg ./... -coverprofile coverage.out ./...
.PHONY: test-cover

test-latest-deps: ## run all tests with latest dependencies
	@echo "+ $@"
	go test -modfile .latest-deps/go.mod -race -p 8 -parallel 8 -timeout 1m ./...
.PHONY: test

lint: build-docker-dev ## run linter
	@echo "+ $@"
	$(RUN_IN_DOCKER) golangci-lint config verify
	$(RUN_IN_DOCKER) golangci-lint run
.PHONY: lint

lint-latest: build-docker-dev ## run linter with latest dependencies
	@echo "+ $@"
	$(RUN_IN_DOCKER) make _lint-latest
.PHONY: lint-latest

_lint-latest:
	@echo "+ $@"
	TMP="$$(mktemp -d)" && \
	  cp -r . "$$TMP" && \
	  cd "$$TMP" && \
	  $(MAKE) apply-latest-deps lint
.PHONY: _lint-latest

apply-latest-deps:
	@echo "+ $@"
	cp .latest-deps/go.mod go.mod
	cp .latest-deps/go.sum go.sum
	tail -n +6 .latest-deps/.golangci.yml >> .golangci.yml
.PHONY: apply-latest-deps

bash: build-docker-dev ## run bash inside container for development
 ifndef INSIDE_DEV_CONTAINER
	@echo "+ $@"
	$(RUN_IN_DOCKER) bash
 endif
.PHONY: bash

IMPORTS = find . -name '*.go' -not -path './.latest-deps/*' -exec sed -e '/^import (/,/^)/!d' {} + | sed -e '/\./!d' | grep -v "`head -n 1 go.mod | sed -e 's/module //'`" | sed -E -e 's/\t(.+ )?"/\t_ "/' | LC_ALL=C sort -u | xargs -0 printf 'package imports\n\nimport (\n%s)\n'

tidy: ## keep go.mod and .latest-deps tidy
	@echo "+ $@"
	go mod tidy
	$(IMPORTS) > .latest-deps/imports.go
	go -C .latest-deps mod tidy
	go -C .latest-deps fmt imports.go
.PHONY: check

check-tidy: ## ensure go.mod is tidy
	@echo "+ $@"
	go mod tidy -diff

	$(IMPORTS) > .latest-deps/imports.check.go
	diff -u .latest-deps/imports.go .latest-deps/imports.check.go
	rm .latest-deps/imports.check.go

	go -C .latest-deps mod tidy -diff
.PHONY: check-tidy

build-docker-dev: ## build development image from dev.dockerfile
 ifndef INSIDE_DEV_CONTAINER
	@echo "+ $@"
	docker build --tag gosdk:dev - < dev.dockerfile
 endif
.PHONY: build-docker-dev

ifndef INSIDE_DEV_CONTAINER
  RUN_IN_DOCKER = docker run --rm                                                                \
                             -it                                                                 \
                             -w /app                                                             \
                             --mount type=bind,consistency=delegated,source="`pwd`",target=/app  \
                             gosdk:dev
endif
