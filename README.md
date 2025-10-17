# Nginx Reverse Proxy

Nginx reverse proxy for routing traffic to DocCode and Canvas services based on hostname.

## Architecture Overview

```mermaid
flowchart TD
    Client[🌐 Client<br/>HTTPS Request] --> Proxy[🔄 Nginx Proxy<br/>Port 443<br/>🔐 SSL Passthrough]

    Proxy --> |SNI: canvas.local.example.com<br/>🔐 TLS Tunnel| Canvas[🎨 Canvas Service<br/>172.17.0.1:8080<br/>🛡️ Own SSL Cert]
    Proxy --> |SNI: doccode.local.example.com<br/>🔐 TLS Tunnel| DocCode[📝 DocCode Service<br/>172.17.0.1:8443<br/>🛡️ Own SSL Cert]
    Proxy --> |SNI: doccode-prod.example.com<br/>🔐 TLS Tunnel| DocCode

    subgraph "🔍 SNI-Based Routing"
        direction TB
        SNI[🔍 SSL/TLS Handshake<br/>Server Name Indication<br/>📋 Extract Hostname]
        Map{{"📍 Hostname Mapping<br/>🔀 Route Decision"}}
        SNI --> Map
    end

    subgraph "🖥️ Backend Services"
        direction TB
        Canvas
        DocCode
        Note[💡 Each service manages<br/>its own SSL certificate]
    end

    Proxy -.-> SNI
    Map -.-> Proxy

    style Proxy fill:#1a202c,stroke:#2d3748,stroke-width:3px,color:#ffffff
    style Canvas fill:#44337a,stroke:#553c9a,stroke-width:3px,color:#ffffff
    style DocCode fill:#064e3b,stroke:#065f46,stroke-width:3px,color:#ffffff
    style SNI fill:#7c2d12,stroke:#b91c1c,stroke-width:3px,color:#ffffff
    style Map fill:#7c2d12,stroke:#b91c1c,stroke-width:3px,color:#ffffff
    style Note fill:#1f2937,stroke:#374151,stroke-width:2px,color:#ffffff
```

## Quick Start

```bash
# Check status
sudo ./setup.sh status

# Start service  
sudo ./setup.sh start

# View logs
sudo ./setup.sh logs
```

Access your services:
- Canvas: https://canvas.local.example.com/
- DocCode: https://doccode.local.example.com/
- DocCode Prod: https://doccode-prod.example.com/

## Configuration

All settings are in `.env`:

```bash
# Ports
PROXY_EXTERNAL_PORT=443
PROXY_INTERNAL_PORT=443
DOCCODE_BACKEND_PORT=8443
CANVAS_BACKEND_PORT=8080

# Hostnames
DOCCODE_HOSTNAME_1=doccode-prod.example.com
DOCCODE_HOSTNAME_2=doccode.local.example.com
CANVAS_HOSTNAME=canvas.local.example.com
```

To change settings:
1. Edit `.env`
2. Run `sudo ./setup.sh restart`

## Commands

| Command | Description |
|---------|-------------|
| `./setup.sh start` | Start proxy service |
| `./setup.sh stop` | Stop proxy service |
| `./setup.sh restart` | Restart (applies config changes) |
| `./setup.sh status` | Show service status |
| `./setup.sh logs` | View service logs |
| `./setup.sh config` | Regenerate nginx.conf |

## How It Works

The proxy routes requests based on hostname:
- `canvas.local.example.com` → `172.17.0.1:8080` (canvas backend)
- `doccode*.example.com` → `172.17.0.1:8443` (kroki server)

Configuration is automatically generated:
1. `generate-config.sh` reads `.env` 
2. Applies values to `nginx.conf.template`
3. Creates `nginx.conf`
4. Docker container uses the generated config

## File Structure

```
/opt/nginx-proxy/
├── .env                    # Main configuration
├── nginx.conf.template     # Config template  
├── nginx.conf              # Generated config (gitignored)
├── docker-compose.yml      # Container setup
├── setup.sh               # Service management
├── generate-config.sh     # Config generator
└── .gitignore             # Git exclusions
```

## Troubleshooting

**Port conflicts:**
```bash
sudo lsof -i :443    # Check what's using port 443
sudo lsof -i :8443   # Check what's using port 8443
```

**Config not applied:**
```bash
sudo ./setup.sh config   # Regenerate config manually
cat nginx.conf           # Check generated config
```

**Service won't start:**
```bash
sudo ./setup.sh logs     # Check error logs
sudo ./setup.sh status   # Check service status
```

**Backend not responding:**
```bash
sudo docker ps                          # Check backend containers
curl -k https://localhost:8443/         # Test kroki directly
curl -k https://localhost:8080/         # Test canvas directly
```

## Version Control

The `nginx.conf` file is auto-generated and should not be committed to git. Only commit source files:

```bash
git add .env nginx.conf.template docker-compose.yml setup.sh generate-config.sh
```

The `.gitignore` file excludes generated files automatically.
