# Axiom Hive — Common Tasks

.PHONY: help dev-setup local-up local-down test test-unit test-integration test-contract test-chaos test-all lint format typecheck security-scan build deploy docs tutorials clean

# Default target
help:
	@echo "Axiom Hive — Common Tasks"
	@echo ""
	@echo "Development:"
	@echo "  make dev-setup      Install pre-commit, local stack, test fixtures"
	@echo "  make local-up       Start local stack (Kafka, Postgres, MinIO, Flink)"
	@echo "  make local-down     Stop local stack"
	@echo ""
	@echo "Testing:"
	@echo "  make test           Run unit tests (fast)"
	@echo "  make test-unit      Unit tests only"
	@echo "  make test-integration  Integration tests (Testcontainers)"
	@echo "  make test-contract  Contract tests (Pact)"
	@echo "  make test-chaos     Chaos experiments (Litmus)"
	@echo "  make test-all       All test layers (CI default)"
	@echo ""
	@echo "Code Quality:"
	@echo "  make lint           Ruff + MyPy (strict)"
	@echo "  make format         Black + isort"
	@echo "  make typecheck      MyPy --strict"
	@echo "  make security-scan  Trivy + pip-audit + cargo audit + npm audit + trufflehog"
	@echo ""
	@echo "Build & Deploy:"
	@echo "  make build          Build all artifacts (containers, wheels, SBOM)"
	@echo "  make deploy-staging Deploy to staging (blue/green)"
	@echo "  make deploy-prod    Deploy to prod (canary)"
	@echo ""
	@echo "Documentation:"
	@echo "  make docs           Build docs site (Sphinx/MkDocs)"
	@echo "  make docs-serve     Serve docs locally"
	@echo ""
	@echo "Tutorials:"
	@echo "  make tutorial-01    Hello Connector"
	@echo "  make tutorial-02    Pipeline Stage"
	@echo "  make tutorial-03    GraphQL Resolver"
	@echo "  make tutorial-04    Reconciliation Script"
	@echo "  make tutorial-05    Chaos Experiment"
	@echo ""
	@echo "Utilities:"
	@echo "  make clean          Remove build artifacts, caches, local stack volumes"

# Variables
PYTHON := python3.11
PIP := pip
DOCKER_COMPOSE := docker compose
KUBECTL := kubectl
HELM := helm
TERRAFORM := terraform

# Development Setup
dev-setup: .venv/bin/activate .pre-commit-installed .local-stack-ready

.venv/bin/activate: pyproject.toml
	$(PYTHON) -m venv .venv
	. .venv/bin/activate && $(PIP) install -e ".[dev,test,docs]"
	touch .venv/bin/activate

.pre-commit-installed: .venv/bin/activate
	. .venv/bin/activate && pre-commit install
	touch .pre-commit-installed

.local-stack-ready: infrastructure/local/docker-compose.yml
	$(DOCKER_COMPOSE) -f infrastructure/local/docker-compose.yml up -d
	@echo "Waiting for services..."
	@sleep 10
	@echo "Local stack ready"
	touch .local-stack-ready

# Local Stack
local-up: .local-stack-ready

local-down:
	$(DOCKER_COMPOSE) -f infrastructure/local/docker-compose.yml down -v
	rm -f .local-stack-ready

# Testing
test: test-unit

test-unit: .venv/bin/activate
	. .venv/bin/activate && pytest tests/unit -xvs --cov=src --cov-report=term-missing

test-integration: .venv/bin/activate .local-stack-ready
	. .venv/bin/activate && pytest tests/integration -xvs

test-contract: .venv/bin/activate
	. .venv/bin/activate && pytest tests/contract -xvs

test-chaos: .venv/bin/activate
	. .venv/bin/activate && pytest tests/chaos -xvs

test-all: test-unit test-integration test-contract test-chaos

# Code Quality
lint: .venv/bin/activate
	. .venv/bin/activate && ruff check src tests scripts
	. .venv/bin/activate && mypy --strict src

format: .venv/bin/activate
	. .venv/bin/activate && black src tests scripts
	. .venv/bin/activate && isort src tests scripts

typecheck: .venv/bin/activate
	. .venv/bin/activate && mypy --strict src

security-scan: .venv/bin/activate
	. .venv/bin/activate && pip-audit
	. .venv/bin/activate && trivy fs --severity CRITICAL,HIGH .
	. .venv/bin/activate && trufflehog filesystem . --fail

# Build
build: build-containers build-wheels build-sbom

build-containers:
	$(DOCKER_COMPOSE) -f infrastructure/local/docker-compose.yml build
	# Production builds use separate Dockerfiles per component

build-wheels: .venv/bin/activate
	. .venv/bin/activate && pip wheel --no-deps -w dist/ .

build-sbom:
	cyclonedx-py -o dist/sbom.json .

# Deploy (staging uses blue/green; prod uses canary)
deploy-staging:
	$(KUBECTL) apply -k infrastructure/kubernetes/overlays/staging
	$(HELM) upgrade --install axiom-hive infrastructure/kubernetes/charts/axiom-hive \
		-n axiom-hive-staging --create-namespace --wait

deploy-prod:
	$(HELM) upgrade --install axiom-hive infrastructure/kubernetes/charts/axiom-hive \
		-n axiom-hive-prod --create-namespace --wait \
		--set canary.enabled=true,canary.weight=5 \
		--set canary.analysis.interval=10m,canary.analysis.threshold=1

# Documentation
docs: .venv/bin/activate
	. .venv/bin/activate && mkdocs build -d site

docs-serve: .venv/bin/activate
	. .venv/bin/activate && mkdocs serve

# Tutorials
tutorial-01: .venv/bin/activate .local-stack-ready
	cd tutorials/01-hello-connector && make run

tutorial-02: .venv/bin/activate .local-stack-ready
	cd tutorials/02-pipeline-stage && make run

tutorial-03: .venv/bin/activate .local-stack-ready
	cd tutorials/03-graphql-resolver && make run

tutorial-04: .venv/bin/activate .local-stack-ready
	cd tutorials/04-reconciliation-script && make run

tutorial-05: .venv/bin/activate .local-stack-ready
	cd tutorials/05-chaos-experiment && make run

# Clean
clean:
	rm -rf .venv .local-stack-ready .pre-commit-installed
	rm -rf dist site .pytest_cache .mypy_cache .ruff_cache
	rm -rf __pycache__ src/__pycache__ tests/__pycache__ scripts/__pycache__
	$(DOCKER_COMPOSE) -f infrastructure/local/docker-compose.yml down -v --remove-orphans
	find . -type d -name "__pycache__" -exec rm -rf {} + 2>/dev/null || true