#!/bin/bash
set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test result tracking
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

# Function to run a test
run_test() {
    local test_name="$1"
    local test_command="$2"

    echo -e "${BLUE}Running test: ${test_name}${NC}"
    TESTS_RUN=$((TESTS_RUN + 1))

    if eval "$test_command" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ PASS: ${test_name}${NC}"
        TESTS_PASSED=$((TESTS_PASSED + 1))
    else
        echo -e "${RED}✗ FAIL: ${test_name}${NC}"
        TESTS_FAILED=$((TESTS_FAILED + 1))
        # Run command again to show error
        echo -e "${YELLOW}Error details:${NC}"
        eval "$test_command" 2>&1 | sed 's/^/  /'
    fi
    echo
}

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

echo -e "${BLUE}Starting nginx-proxy quality tests...${NC}"
echo

# Test 1: File existence
run_test "Required files exist" '
    [ -f setup.sh ] && [ -f generate-config.sh ] && [ -f docker-compose.yml ] &&
    [ -f nginx.conf.template ] && [ -f .env ] && [ -f README.md ] && [ -f .gitignore ]
'

# Test 2: Script permissions
run_test "Scripts are executable" '
    [ -x setup.sh ] && [ -x generate-config.sh ]
'

# Test 3: Environment file validation
run_test "Environment file has required variables" '
    grep -q "PROXY_EXTERNAL_PORT=" .env &&
    grep -q "DOCCODE_HOSTNAME_1=" .env &&
    grep -q "CANVAS_HOSTNAME=" .env &&
    grep -q "BACKEND_HOST=" .env
'

# Test 4: Docker Compose validation
if command_exists docker-compose || (command_exists docker && docker compose version >/dev/null 2>&1); then
    run_test "Docker Compose configuration is valid" 'docker-compose config -q'
else
    echo -e "${YELLOW}Skipping Docker Compose test (docker-compose not available)${NC}"
fi

# Test 5: Nginx config generation
run_test "Nginx configuration generates successfully" '
    ./generate-config.sh && [ -f nginx.conf ]
'

# Test 6: Template variables replaced
run_test "Template variables are replaced in nginx.conf" '
    [ -f nginx.conf ] && ! grep -q "__.*__" nginx.conf
'

# Test 7: Nginx config syntax (if Docker available)
if command_exists docker; then
    run_test "Nginx configuration syntax is valid" '
        docker run --rm -v $(pwd)/nginx.conf:/etc/nginx/nginx.conf:ro nginx:1.27 nginx -t
    '
else
    echo -e "${YELLOW}Skipping Nginx syntax test (Docker not available)${NC}"
fi

# Test 8: Setup script help command
run_test "Setup script help command works" './setup.sh help 2>&1 | grep -q "Service Configuration" || ./setup.sh 2>&1 | grep -q "Service Configuration"'

# Test 9: ShellCheck (if available)
if command_exists shellcheck; then
    run_test "Shell scripts pass ShellCheck" 'shellcheck -x setup.sh generate-config.sh'
else
    echo -e "${YELLOW}Skipping ShellCheck test (shellcheck not available)${NC}"
fi

# Test 10: Markdown lint (if available)
if command_exists markdownlint; then
    run_test "README passes markdown linting" 'markdownlint README.md'
else
    echo -e "${YELLOW}Skipping markdownlint test (markdownlint not available)${NC}"
fi

# Test 11: README documentation completeness
run_test "README contains required sections" '
    grep -q "Quick Start" README.md &&
    grep -q "Configuration" README.md &&
    grep -q "Commands" README.md &&
    grep -q "How It Works" README.md &&
    grep -q "Troubleshooting" README.md
'

# Test 12: No placeholder content in README
run_test "README has no placeholder content" '
    ! grep -q "TODO\|FIXME\|XXX" README.md
'

# Test 13: .gitignore excludes generated files
run_test ".gitignore excludes generated files" '
    grep -q "nginx.conf" .gitignore
'

# Summary
echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}Test Summary${NC}"
echo -e "${BLUE}================================${NC}"
echo -e "Tests run: ${TESTS_RUN}"
echo -e "${GREEN}Passed: ${TESTS_PASSED}${NC}"
if [ $TESTS_FAILED -gt 0 ]; then
    echo -e "${RED}Failed: ${TESTS_FAILED}${NC}"
    echo
    echo -e "${RED}Some tests failed. Please address the issues above.${NC}"
    exit 1
else
    echo -e "${RED}Failed: ${TESTS_FAILED}${NC}"
    echo
    echo -e "${GREEN}🎉 All tests passed! Your nginx-proxy setup looks great!${NC}"
    exit 0
fi