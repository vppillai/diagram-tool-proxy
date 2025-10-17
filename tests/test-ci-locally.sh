#!/bin/bash
set -e

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${BLUE}🚀 Testing CI pipeline locally...${NC}"
echo

# Function to run CI job equivalent
run_ci_job() {
    local job_name="$1"
    local commands="$2"

    echo -e "${BLUE}Running CI Job: ${job_name}${NC}"
    echo "================================"

    if eval "$commands"; then
        echo -e "${GREEN}✅ $job_name - PASSED${NC}"
    else
        echo -e "${YELLOW}❌ $job_name - FAILED${NC}"
        return 1
    fi
    echo
}

# Job 1: Shell Linting
run_ci_job "Shell Script Linting" '
    if command -v shellcheck >/dev/null 2>&1; then
        echo "Running ShellCheck..."
        shellcheck -x setup.sh generate-config.sh
        [ -x setup.sh ] && [ -x generate-config.sh ]
    else
        echo "⚠️  ShellCheck not available, install with: brew install shellcheck"
        return 1
    fi
'

# Job 2: Markdown Linting
run_ci_job "Markdown Linting" '
    if command -v markdownlint >/dev/null 2>&1; then
        echo "Running markdownlint..."
        markdownlint README.md
    else
        echo "⚠️  markdownlint not available, install with: npm install -g markdownlint-cli"
        return 1
    fi
'

# Job 3: Docker Validation
run_ci_job "Docker Compose Validation" '
    echo "Validating docker-compose.yml..."
    docker-compose config -q
    [ -f docker-compose.yml ] && [ -f nginx.conf.template ] && [ -f .env ]
'

# Job 4: Config Generation Test
run_ci_job "Configuration Generation Test" '
    echo "Testing nginx config generation..."
    ./generate-config.sh
    [ -f nginx.conf ] || exit 1
    if grep -q "__.*__" nginx.conf; then
        echo "Template variables not replaced!"
        exit 1
    fi
    echo "Testing nginx config syntax..."
    docker run --rm -v $(pwd)/nginx.conf:/etc/nginx/nginx.conf:ro nginx:1.27 nginx -t
'

# Job 5: Environment Validation
run_ci_job "Environment Configuration Validation" '
    echo "Validating .env file..."
    grep -q "PROXY_EXTERNAL_PORT=" .env || exit 1
    grep -q "DOCCODE_HOSTNAME_1=" .env || exit 1
    grep -q "CANVAS_HOSTNAME=" .env || exit 1
    echo "Testing setup.sh help..."
    ./setup.sh help >/dev/null 2>&1 || ./setup.sh >/dev/null 2>&1
'

# Job 6: Integration Test (optional - requires Docker)
if command -v docker-compose >/dev/null 2>&1; then
    run_ci_job "Integration Test" '
        echo "Starting integration test..."
        ./generate-config.sh
        docker-compose up -d
        sleep 10
        docker-compose ps | grep -q "nginx-proxy.*Up" || exit 1
        echo "Cleaning up..."
        docker-compose down -v
    '
else
    echo -e "${YELLOW}⚠️  Skipping integration test (docker-compose not available)${NC}"
fi

# Job 7: Security Scan (optional)
if command -v trivy >/dev/null 2>&1; then
    run_ci_job "Security Scanning" '
        echo "Running security scan..."
        trivy fs . --security-checks vuln,config --exit-code 0
    '
else
    echo -e "${YELLOW}⚠️  Skipping security scan (trivy not available)${NC}"
    echo "   Install trivy: https://github.com/aquasecurity/trivy"
fi

# Job 8: File Integrity
run_ci_job "File Integrity Checks" '
    echo "Checking file integrity..."
    required_files=("setup.sh" "generate-config.sh" "docker-compose.yml" "nginx.conf.template" ".env" "README.md" ".gitignore")
    for file in "${required_files[@]}"; do
        [ -f "$file" ] || (echo "Missing: $file" && exit 1)
    done
    grep -q "nginx.conf" .gitignore || exit 1

    echo "Checking documentation..."
    sections=("Quick Start" "Configuration" "Commands" "How It Works" "Troubleshooting")
    for section in "${sections[@]}"; do
        grep -q "$section" README.md || (echo "README missing: $section" && exit 1)
    done
'

echo -e "${GREEN}🎉 All CI jobs completed successfully!${NC}"
echo -e "${BLUE}Your changes are ready for commit and push.${NC}"