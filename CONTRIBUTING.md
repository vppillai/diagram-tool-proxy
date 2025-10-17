# Contributing to nginx-proxy

Thank you for your interest in contributing! This document outlines the development workflow and quality standards.

## Development Setup

### Prerequisites

- Docker and Docker Compose
- Bash shell
- Git

### Recommended Tools

Install these tools for the best development experience:

```bash
# Ubuntu/Debian
sudo apt-get install shellcheck
npm install -g markdownlint-cli
pip install pre-commit

# macOS
brew install shellcheck
npm install -g markdownlint-cli
pip install pre-commit
```

### Setting Up Development Environment

1. **Clone the repository:**

   ```bash
   git clone <repository-url>
   cd diagram-tool-proxy
   ```

2. **Install development dependencies:**

   ```bash
   make install-deps
   ```

3. **Set up pre-commit hooks:**

   ```bash
   make setup
   ```

## Quality Assurance

### Local Testing

Before committing, run the full test suite:

```bash
# Quick test run
./tests/test.sh

# Or use Make targets
make lint          # Run all linting
make test          # Run all tests
make validate-all  # Run complete validation

# Test CI pipeline locally (mimics GitHub Actions)
make test-ci       # Comprehensive CI simulation
./tests/test-ci-locally.sh  # Direct script execution
```

### Testing GitHub Actions Locally

**Option 1: Using `act` (Recommended)**

```bash
# Install act (GitHub Actions runner)
brew install act  # macOS
# or curl https://raw.githubusercontent.com/nektos/act/master/install.sh | sudo bash

# Run all workflows
act

# Run specific workflow
act -W .github/workflows/ci.yml

# Run specific job
act -j shell-lint

# List available jobs
act -l
```

**Option 2: Using our CI simulation script**

```bash
# Test CI pipeline without GitHub
make test-ci
./tests/test-ci-locally.sh
```

### Manual Testing

Test the nginx proxy functionality:

```bash
# Generate config and start service
./setup.sh start

# Check status
./setup.sh status

# Run health checks
./setup.sh health

# View logs
./setup.sh logs

# Stop service
./setup.sh stop
```

## Code Standards

### Shell Scripts

- Follow POSIX shell standards
- Use `set -e` for error handling
- Add meaningful comments
- Pass ShellCheck linting
- Include proper error messages

### Configuration Files

- Use clear, descriptive variable names
- Include comments explaining complex configurations
- Validate syntax before committing

### Documentation

- Keep README.md up to date
- Use clear, concise language
- Include practical examples
- Follow markdown linting rules

## Workflow

### Making Changes

1. **Create a feature branch:**

   ```bash
   git checkout -b feature/your-feature-name
   ```

2. **Make your changes**

3. **Test locally:**

   ```bash
   make validate-all
   ```

4. **Commit with descriptive messages:**

   ```bash
   git add .
   git commit -m "feat: add new configuration option for SSL settings"
   ```

5. **Push and create a pull request:**

   ```bash
   git push origin feature/your-feature-name
   ```

### Pre-commit Hooks

Pre-commit hooks will automatically run:

- ShellCheck on shell scripts
- markdownlint on documentation
- Configuration validation
- File format checks

If pre-commit fails, fix the issues and commit again.

### Continuous Integration

Our CI pipeline runs on every push and pull request:

- **Shell Script Linting**: ShellCheck validation
- **Markdown Linting**: Documentation quality
- **Docker Validation**: Compose file syntax
- **Configuration Testing**: nginx config generation
- **Integration Testing**: Full service startup
- **Security Scanning**: Vulnerability detection
- **File Integrity**: Required files check

## File Structure

```
diagram-tool-proxy/
├── .github/workflows/     # GitHub Actions CI
├── setup.sh              # Main service management script
├── generate-config.sh     # Configuration generator
├── docker-compose.yml     # Docker service definition
├── nginx.conf.template    # Nginx configuration template
├── .env                   # Environment variables
├── README.md              # Main documentation
├── CONTRIBUTING.md        # This file
├── Makefile              # Development tasks
├── tests/                 # Test scripts
│   ├── test.sh           # Test runner
│   └── test-ci-locally.sh # CI simulation script
├── .pre-commit-config.yaml # Pre-commit configuration
├── .markdownlint.json     # Markdown linting rules
└── .gitignore            # Git ignore rules
```

## Configuration Management

### Environment Variables

All configuration is managed through `.env`:

```bash
# Port Configuration
PROXY_EXTERNAL_PORT=443
PROXY_INTERNAL_PORT=443

# Backend Configuration
BACKEND_HOST=172.17.0.1
DOCCODE_BACKEND_PORT=8443
CANVAS_BACKEND_PORT=8080

# Hostnames
DOCCODE_HOSTNAME_1=doccode-prod.example.com
DOCCODE_HOSTNAME_2=doccode.local.example.com
CANVAS_HOSTNAME=canvas.local.example.com
```

### Template System

- `nginx.conf.template` contains placeholders like `__VARIABLE_NAME__`
- `generate-config.sh` replaces placeholders with `.env` values
- Generated `nginx.conf` is git-ignored

## Testing Strategy

### Unit Tests (tests/test.sh)

- File existence and permissions
- Environment variable validation
- Configuration generation
- Script functionality
- Documentation completeness

### Integration Tests (CI)

- Full Docker Compose startup
- Service health checks
- Port binding verification
- Configuration syntax validation

### Security Tests

- Vulnerability scanning with Trivy
- Secret detection
- Permission validation

## Troubleshooting

### Common Issues

**Pre-commit hook failures:**

```bash
# Fix and re-run
pre-commit run --all-files
```

**Docker permission issues:**

```bash
# Add user to docker group
sudo usermod -aG docker $USER
# Log out and back in
```

**Port conflicts:**

```bash
# Check what's using the port
sudo lsof -i :443
sudo lsof -i :8443
```

### Getting Help

- Check existing issues in the repository
- Run `./tests/test.sh` to identify specific problems
- Use `make help` to see available development commands

## Code Review Process

1. All changes require a pull request
2. CI must pass (all green checks)
3. Code review by maintainer
4. Squash and merge

## Release Process

1. Update version numbers
2. Update CHANGELOG.md
3. Test on clean environment
4. Tag release
5. Deploy to production

---

Happy contributing! 🚀
