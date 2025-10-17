.PHONY: help lint test clean install-deps security-check validate-all test-ci

# Default target
help:
	@echo "Available targets:"
	@echo "  lint           - Run all linting checks"
	@echo "  test           - Run all tests"
	@echo "  validate-all   - Run complete validation suite"
	@echo "  install-deps   - Install development dependencies"
	@echo "  security-check - Run security scanning"
	@echo "  clean          - Clean generated files"
	@echo "  setup          - Install pre-commit hooks"
	@echo "  test-ci        - Test CI pipeline locally (mimics GitHub Actions)"

# Install development dependencies
install-deps:
	@echo "Installing development dependencies..."
	@command -v shellcheck >/dev/null 2>&1 || (echo "Installing shellcheck..." && sudo apt-get update && sudo apt-get install -y shellcheck)
	@command -v markdownlint >/dev/null 2>&1 || (echo "Installing markdownlint..." && npm install -g markdownlint-cli)
	@command -v pre-commit >/dev/null 2>&1 || (echo "Installing pre-commit..." && pip install pre-commit)

# Setup pre-commit hooks
setup: install-deps
	@echo "Setting up pre-commit hooks..."
	pre-commit install

# Run shell script linting
lint-shell:
	@echo "Running ShellCheck on shell scripts..."
	shellcheck -x setup.sh generate-config.sh

# Run markdown linting
lint-markdown:
	@echo "Running markdownlint on documentation..."
	markdownlint README.md

# Run all linting
lint: lint-shell lint-markdown

# Test nginx config generation
test-config:
	@echo "Testing nginx configuration generation..."
	./generate-config.sh
	@[ -f nginx.conf ] || (echo "nginx.conf not generated" && exit 1)
	@if grep -q "__.*__" nginx.conf; then \
		echo "Template variables not replaced:"; \
		grep "__.*__" nginx.conf; \
		exit 1; \
	fi
	@echo "✓ Config generation test passed"

# Test nginx config syntax
test-nginx-syntax: test-config
	@echo "Testing nginx configuration syntax..."
	docker run --rm -v $(PWD)/nginx.conf:/etc/nginx/nginx.conf:ro nginx:1.27 nginx -t
	@echo "✓ Nginx syntax test passed"

# Test docker-compose validation
test-docker:
	@echo "Validating docker-compose.yml..."
	docker-compose config -q
	@echo "✓ Docker Compose validation passed"

# Test environment configuration
test-env:
	@echo "Validating .env configuration..."
	@grep -q "PROXY_EXTERNAL_PORT=" .env || (echo "PROXY_EXTERNAL_PORT not found" && exit 1)
	@grep -q "DOCCODE_HOSTNAME_1=" .env || (echo "DOCCODE_HOSTNAME_1 not found" && exit 1)
	@grep -q "CANVAS_HOSTNAME=" .env || (echo "CANVAS_HOSTNAME not found" && exit 1)
	@echo "✓ Environment validation passed"

# Test setup.sh functionality
test-setup:
	@echo "Testing setup.sh help command..."
	@./setup.sh help > /dev/null 2>&1 || ./setup.sh > /dev/null 2>&1
	@echo "✓ Setup script test passed"

# Integration test (requires Docker)
test-integration:
	@echo "Running integration test..."
	@./generate-config.sh
	@docker-compose up -d
	@echo "Waiting for service to start..."
	@sleep 10
	@docker-compose ps | grep -q "nginx-proxy.*Up" || (echo "Service not running" && exit 1)
	@echo "✓ Integration test passed"
	@echo "Cleaning up..."
	@docker-compose down -v

# Run all tests
test: test-config test-nginx-syntax test-docker test-env test-setup

# Security scanning with Trivy
security-check:
	@echo "Running security scan..."
	@command -v trivy >/dev/null 2>&1 || (echo "Trivy not found. Install from https://github.com/aquasecurity/trivy" && exit 1)
	trivy fs . --security-checks vuln,config --exit-code 0

# File integrity checks
validate-files:
	@echo "Checking file integrity..."
	@for file in setup.sh generate-config.sh docker-compose.yml nginx.conf.template .env README.md .gitignore; do \
		[ -f "$$file" ] || (echo "Required file missing: $$file" && exit 1); \
	done
	@echo "✓ All required files present"

# Documentation checks
validate-docs:
	@echo "Validating documentation..."
	@for section in "Quick Start" "Configuration" "Commands" "How It Works" "Troubleshooting"; do \
		grep -q "$$section" README.md || (echo "README missing section: $$section" && exit 1); \
	done
	@echo "✓ Documentation validation passed"

# Complete validation suite
validate-all: lint test validate-files validate-docs
	@echo "✅ All validation checks passed!"

# Clean generated files
clean:
	@echo "Cleaning generated files..."
	@rm -f nginx.conf
	@docker-compose down -v 2>/dev/null || true
	@docker system prune -f 2>/dev/null || true
	@echo "✓ Cleanup complete"

# Test CI pipeline locally
test-ci:
	@echo "Testing CI pipeline locally..."
	./tests/test-ci-locally.sh

# Development workflow
dev: clean validate-all
	@echo "🚀 Ready for development!"