#!/bin/bash
set -e  # Exit on error

# Set container names and paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOCKER_COMPOSE_FILE="${SCRIPT_DIR}/docker-compose.yml"
NGINX_CONF="${SCRIPT_DIR}/nginx.conf"
SERVICE_NAME="nginx-proxy"
SYSTEMD_SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

# Default configuration
DEFAULT_PORT="8443"

# Function to load environment variables from .env file
load_env() {
    if [ -f "${SCRIPT_DIR}/.env" ]; then
        # Export variables from .env file
        set -a  # Automatically export all variables
        source "${SCRIPT_DIR}/.env"
        set +a  # Turn off automatic export

        # Override DEFAULT_PORT if PROXY_EXTERNAL_PORT is set
        if [ -n "$PROXY_EXTERNAL_PORT" ]; then
            DEFAULT_PORT="$PROXY_EXTERNAL_PORT"
        fi
    else
        echo "Warning: .env file not found. Using default configuration."
    fi
}

# Check if docker is installed
check_dependencies() {
    echo "Checking dependencies..."
    if ! command -v docker &> /dev/null; then
        echo "Error: Docker is not installed. Please install Docker first."
        exit 1
    fi

    # Check for docker-compose or docker compose
    if ! command -v docker-compose &> /dev/null; then
        if command -v docker &> /dev/null && docker compose version &> /dev/null; then
            DOCKER_COMPOSE="sudo docker compose"
            echo "Using: docker compose"
        else
            echo "Error: Neither docker-compose nor docker compose plugin found. Please install Docker Compose."
            exit 1
        fi
    else
        DOCKER_COMPOSE="sudo docker-compose"
        echo "Using: docker-compose"
    fi
}

# Function to check if services are running
check_services() {
    local max_attempts=30
    local attempt=1
    local sleep_time=2

    echo "Checking if nginx-proxy service is up and running..."
    while [ $attempt -le $max_attempts ]; do
        if $DOCKER_COMPOSE ps | grep -q "nginx-proxy.*Up"; then
            echo "nginx-proxy service is up and running!"
            return 0
        fi
        echo "Waiting for service to start - attempt $attempt of $max_attempts..."
        sleep $sleep_time
        attempt=$((attempt + 1))
    done

    echo "Error: Service did not start properly. Check logs with '$0 logs'"
    return 1
}

# Function to perform health check on proxy endpoints
health_check() {
    echo "Performing health check on nginx-proxy service..."
    local total_tests=0
    local successful_tests=0

    # Test endpoints using values from .env file
    local endpoints=()
    [ -n "$CANVAS_HOSTNAME" ] && endpoints+=("https://${CANVAS_HOSTNAME}:${DEFAULT_PORT}/")
    [ -n "$DOCCODE_HOSTNAME_1" ] && endpoints+=("https://${DOCCODE_HOSTNAME_1}:${DEFAULT_PORT}/")
    [ -n "$DOCCODE_HOSTNAME_2" ] && endpoints+=("https://${DOCCODE_HOSTNAME_2}:${DEFAULT_PORT}/")

    for endpoint in "${endpoints[@]}"; do
        total_tests=$((total_tests + 1))
        echo -n "Testing $endpoint... "

        if curl -k -s -o /dev/null -w "%{http_code}" --connect-timeout 5 --max-time 10 "$endpoint" | grep -q "200"; then
            echo "✓ OK"
            successful_tests=$((successful_tests + 1))
        else
            echo "✗ FAILED or backend not available"
        fi
    done

    echo ""
    echo "Health Check Summary:"
    echo "  Total endpoints tested: ${total_tests}"
    echo "  Successful: ${successful_tests}"
    echo "  Failed: $((total_tests - successful_tests))"

    if [ $successful_tests -gt 0 ]; then
        echo "  Status: Proxy is working ✓"
        return 0
    else
        echo "  Status: All endpoints failed ✗"
        return 1
    fi
}

# Function to show status of containers
show_status() {
    echo "Current status of nginx-proxy service:"
    $DOCKER_COMPOSE ps
    echo ""
    echo "Port status:"
    if command -v ss &> /dev/null; then
        ss -tlnp | grep :${DEFAULT_PORT} || echo "Port ${DEFAULT_PORT} not listening"
    else
        netstat -tlnp | grep :${DEFAULT_PORT} || echo "Port ${DEFAULT_PORT} not listening"
    fi
}

# Function to install systemd service
install_service() {
    echo "Installing systemd service for nginx-proxy..."

    if [ "$EUID" -ne 0 ]; then
        echo "Error: Service installation requires root privileges. Please run with sudo."
        exit 1
    fi

    cat > "$SYSTEMD_SERVICE_FILE" << SERVICE_EOF
[Unit]
Description=Nginx Reverse Proxy for DocCode and Canvas Services
Requires=docker.service
After=docker.service
StartLimitIntervalSec=0

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=${SCRIPT_DIR}
ExecStart=${SCRIPT_DIR}/setup.sh start
ExecStop=${SCRIPT_DIR}/setup.sh stop
ExecReload=${SCRIPT_DIR}/setup.sh restart
TimeoutStartSec=300
TimeoutStopSec=30
RestartSec=5
Restart=on-failure
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
SERVICE_EOF

    # Reload systemd and enable service
    systemctl daemon-reload
    systemctl enable $SERVICE_NAME
    echo "Systemd service installed and enabled."
    echo "You can now use:"
    echo "  sudo systemctl start $SERVICE_NAME"
    echo "  sudo systemctl stop $SERVICE_NAME"
    echo "  sudo systemctl restart $SERVICE_NAME"
    echo "  sudo systemctl status $SERVICE_NAME"
}

# Function to uninstall systemd service
uninstall_service() {
    echo "Uninstalling systemd service for nginx-proxy..."

    if [ "$EUID" -ne 0 ]; then
        echo "Error: Service uninstallation requires root privileges. Please run with sudo."
        exit 1
    fi

    if [ -f "$SYSTEMD_SERVICE_FILE" ]; then
        systemctl stop $SERVICE_NAME || true
        systemctl disable $SERVICE_NAME || true
        rm -f "$SYSTEMD_SERVICE_FILE"
        systemctl daemon-reload
        echo "Systemd service uninstalled."
    else
        echo "Service file not found. Nothing to uninstall."
    fi
}

# Function to display help message
show_help() {
    echo "═══════════════════════════════════════════════════════════════════"
    echo "                 Nginx Proxy Service Management                   "
    echo "═══════════════════════════════════════════════════════════════════"
    echo "Usage: $0 {start|stop|restart|status|logs|health|install-service|uninstall-service}"
    echo ""
    echo "Commands:"
    echo "  start             - Start the nginx-proxy service"
    echo "  stop              - Stop the nginx-proxy service"
    echo "  restart           - Restart the nginx-proxy service"
    echo "  status            - Show status of service and port"
    echo "  logs              - Show logs from nginx-proxy container"
    echo "  health            - Run health checks on proxy endpoints"
    echo "  install-service   - Install systemd service for auto-start (requires sudo)"
    echo "  uninstall-service - Remove systemd service (requires sudo)"
    echo ""
    echo "Service Configuration:"
    echo "  Port: $DEFAULT_PORT"
    echo "  Routes:"
    [ -n "$CANVAS_HOSTNAME" ] && echo "    ${CANVAS_HOSTNAME} → ${BACKEND_HOST:-172.17.0.1}:${CANVAS_BACKEND_PORT:-8080} (canvas backend)"
    [ -n "$DOCCODE_HOSTNAME_1" ] && echo "    ${DOCCODE_HOSTNAME_1} → ${BACKEND_HOST:-172.17.0.1}:${DOCCODE_BACKEND_PORT:-8443} (doccode backend)"
    [ -n "$DOCCODE_HOSTNAME_2" ] && echo "    ${DOCCODE_HOSTNAME_2} → ${BACKEND_HOST:-172.17.0.1}:${DOCCODE_BACKEND_PORT:-8443} (doccode backend)"
    echo ""
}

# Main logic
check_dependencies
load_env

# Parse command
COMMAND="$1"

case "$COMMAND" in
    start)
        echo "Starting nginx-proxy service..."


        # Generate nginx.conf from .env variables
        if [ -f "./generate-config.sh" ]; then
            echo "Generating nginx configuration from .env variables..."
            ./generate-config.sh > /dev/null 2>&1 && echo "✓ nginx.conf updated"
        fi

        if [ ! -f "$DOCKER_COMPOSE_FILE" ]; then
            echo "Error: docker-compose.yml file not found at $DOCKER_COMPOSE_FILE"
            exit 1
        fi

        if [ ! -f "$NGINX_CONF" ]; then
            echo "Error: nginx.conf file not found at $NGINX_CONF"
            exit 1
        fi

        $DOCKER_COMPOSE up -d
        echo "Waiting for service to start..."
        sleep 3
        check_services
        echo "nginx-proxy is available on port $DEFAULT_PORT"
        show_status
        ;;
    stop)
        echo "Stopping nginx-proxy service..."
        $DOCKER_COMPOSE down
        echo "Service stopped."
        ;;
    restart)
        echo "Restarting nginx-proxy service..."

        # Generate nginx.conf from .env variables
        if [ -f "./generate-config.sh" ]; then
            echo "Generating nginx configuration from .env variables..."
            ./generate-config.sh > /dev/null 2>&1 && echo "✓ nginx.conf updated"
        fi

        $DOCKER_COMPOSE down
        sleep 2
        $DOCKER_COMPOSE up -d
        sleep 3
        check_services
        echo "nginx-proxy restarted and available on port $DEFAULT_PORT"
        show_status
        ;;
    logs)
        echo "Displaying logs for nginx-proxy service..."
        $DOCKER_COMPOSE logs -f
        ;;
    status)
        show_status
        ;;
    health)
        echo "Running health checks..."
        health_check
        ;;
    install-service)
        install_service
        ;;
    uninstall-service)
        uninstall_service
        ;;
    config)
        echo "Generating nginx configuration from .env variables..."
        if [ -f "./generate-config.sh" ]; then
            ./generate-config.sh
        else
            echo "Error: generate-config.sh not found"
            exit 1
        fi
        ;;
    *)
        show_help
        exit 1
        ;;
esac
