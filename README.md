# Nexus Repository Manager with PostgreSQL and SSL

A production-ready Docker Compose setup for [Sonatype Nexus Repository Manager](https://www.sonatype.com/products/nexus-repository) with PostgreSQL database backend and Nginx reverse proxy with SSL/HTTPS support.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        Docker Network                           │
│                                                                 │
│  ┌─────────────┐    ┌─────────────────┐    ┌────────────────┐  │
│  │   Nginx     │    │     Nexus       │    │   PostgreSQL   │  │
│  │  (Reverse   │───▶│   Repository    │───▶│   Database     │  │
│  │   Proxy)    │    │    Manager      │    │                │  │
│  └─────────────┘    └─────────────────┘    └────────────────┘  │
│    :80, :443          (internal only)        (internal only)   │
└─────────────────────────────────────────────────────────────────┘
```

> **Note**: By default, only Nginx ports (80/443) are exposed externally. Nexus (8081, 5000) and PostgreSQL (5432) ports are disabled for security. See [Enabling Direct Port Access](#enabling-direct-port-access) if needed.

## Features

- **PostgreSQL Database**: Uses PostgreSQL 16 instead of the default embedded database for better performance and reliability
- **SSL/HTTPS**: Nginx reverse proxy with TLS termination
- **Docker Registry**: Built-in support for hosting Docker images with port 5000 connector
- **Persistent Storage**: All data is persisted in local directories
- **Health Checks**: Automatic health monitoring for all services

## Prerequisites

- **Docker** (version 20.10 or higher)
- **Docker Compose** (version 2.0 or higher)
- **System Requirements**:
  - Minimum 4GB RAM (Nexus JVM is configured for 2GB-4GB)
  - At least 10GB free disk space (more for actual repository storage)

## Quick Start

### 1. Clone the Repository

```bash
git clone https://github.com/YOUR_USERNAME/NexusWithPosgresAndSSL.git
cd NexusWithPosgresAndSSL
```

### 2. Configure Environment Variables

Edit the `.env` file to set your own credentials:

```bash
# PostgreSQL/Database Configuration
POSTGRES_DB=nexus
POSTGRES_USER=nexus
POSTGRES_PASSWORD=your_secure_password_here

# Nexus JVM Configuration
NEXUS_JVM_PARAMS=-Xms2g -Xmx4g
```

> ⚠️ **Important**: Change the default `POSTGRES_PASSWORD` before deploying to production!

### 3. SSL Certificates

The nginx container supports **automatic self-signed certificate generation**. You have two options:

#### Option A: Use Auto-Generated Self-Signed Certificates (Default)

Simply do nothing! On first startup, if no certificates are found, nginx will automatically:
- Generate a self-signed certificate valid for **10,000 days (~27 years)**
- Save them to `nginx-configs/certs/server.crt` and `nginx-configs/certs/server.key`
- Use them on all subsequent startups

This is perfect for development, testing, or internal use.

#### Option B: Use Your Own Certificates (Production)

For production environments with valid SSL certificates, place your certificate files in the `nginx-configs/certs/` directory **before starting the containers**:

- `nginx-configs/certs/server.crt` - Your SSL certificate (or certificate chain)
- `nginx-configs/certs/server.key` - Your SSL private key

The nginx container will detect these files and use them instead of generating self-signed certificates.

> 💡 **Tip**: If you want to replace auto-generated certificates with real ones later, simply stop the containers, replace the files in `nginx-configs/certs/`, and restart.

### 4. Start the Services

```bash
docker-compose up -d
```

Wait for all services to become healthy (this may take 2-5 minutes on first run):

```bash
docker-compose ps
```

## First Login & Admin Password

On the **first run**, Nexus generates a random admin password and stores it in a file.

### Retrieving the Initial Admin Password

```bash
docker exec nexus-repository cat /nexus-data/admin.password
```

Or if you have the `nexus-data` directory mounted locally:

```bash
cat nexus-data/admin.password
```

### First Login Steps

1. Access Nexus at `https://localhost`
2. Click **"Sign In"** in the top-right corner
3. Enter username: `admin`
4. Enter the password from `/nexus-data/admin.password`
5. Follow the setup wizard to:
   - Set a new admin password
   - Configure anonymous access (recommended: disable for production)

> 📝 **Note**: The `admin.password` file is automatically deleted after you successfully change the password.

## Accessing Nexus

| Access Point | URL | Description |
|-------------|-----|-------------|
| Nexus UI (HTTPS) | `https://localhost` | Main web interface via Nginx |
| Docker Registry | `https://localhost/v2/` | Docker V2 API endpoint via Nginx |

> **Note**: Direct access to Nexus (port 8081) and Docker registry (port 5000) are disabled by default. All traffic goes through Nginx with SSL. See [Enabling Direct Port Access](#enabling-direct-port-access) to expose these ports.

## Port 5000 - Docker Repository HTTP Connector

Port **5000** is used internally by Nexus for the Docker V2 API, which is required for hosting Docker images. By default, this port is **not exposed externally** - Docker registry access is provided through Nginx at `https://localhost/v2/`.

### Why Port 5000?

Docker clients communicate with registries using the Docker V2 API. Nexus needs a dedicated HTTP connector for this purpose because the Docker protocol requires a specific endpoint path (`/v2/`). The Nginx reverse proxy routes `/v2/` requests to Nexus port 5000 internally.

### Setting Up a Docker Hosted Repository

1. Log in to Nexus as admin
2. Go to **⚙️ Server Administration** → **Repositories** → **Create Repository**
3. Select **docker (hosted)**
4. Configure the repository:
   - **Name**: `docker-hosted` (or your preferred name)
   - **HTTP**: Check the box and enter port `5000`
   - **Enable Docker V1 API**: Leave unchecked (deprecated)
5. Click **Create Repository**

### Using the Docker Registry

#### Via Nginx Proxy (Recommended - uses HTTPS)

This is the default and recommended method. All Docker registry traffic goes through Nginx with SSL:

```bash
# Login
docker login localhost

# Tag and push an image
docker tag myimage:latest localhost/myimage:latest
docker push localhost/myimage:latest

# Pull an image
docker pull localhost/myimage:latest
```

#### Direct Connection (HTTP on port 5000)

> ⚠️ **Note**: Direct access to port 5000 is disabled by default. See [Enabling Direct Port Access](#enabling-direct-port-access) to enable it.

If you enable and connect directly to port 5000, you'll need to configure Docker to allow insecure registries:

```json
// /etc/docker/daemon.json (Linux) or Docker Desktop settings
{
  "insecure-registries": ["your-nexus-host:5000"]
}
```

Then restart Docker and use:

```bash
docker login your-nexus-host:5000
```

## Enabling Direct Port Access

By default, only Nginx ports (80/443) are exposed for security. If you need direct access to Nexus or PostgreSQL, you can enable the ports by editing `docker-compose.yml`.

### Enable Nexus Direct Access (ports 8081 and 5000)

Uncomment the `ports` section in the `nexus` service:

```yaml
nexus:
  # ... other configuration ...
  ports:
    - "8081:8081"  # Nexus UI direct access
    - "5000:5000"  # Docker registry direct access
```

### Enable PostgreSQL Direct Access (port 5432)

Uncomment the `ports` section in the `postgres` service:

```yaml
postgres:
  # ... other configuration ...
  ports:
    - "5432:5432"
```

After making changes, restart the services:

```bash
docker-compose down
docker-compose up -d
```

> ⚠️ **Security Warning**: Exposing these ports directly bypasses SSL encryption. Only enable them in trusted network environments or for debugging purposes.

## Directory Structure

```
.
├── .env                      # Environment variables
├── .gitignore                # Git ignore rules
├── docker-compose.yml        # Main Docker Compose file
├── LICENSE                   # MIT License
├── README.md                 # This file
├── nexus-blob/               # Blob storage for repositories
├── nexus-configs/            # Nexus configuration files
│   ├── keystore.jks          # SSL keystore
│   ├── nexus.properties      # Nexus server properties
│   ├── nexus.secrets.json    # Secrets encryption config
│   └── nexus-jetty/          # Jetty server configuration
├── nexus-data/               # Nexus runtime data (git-ignored)
├── nginx-configs/            # Nginx configuration
│   ├── certs/                # SSL certificates
│   ├── conf.d/               # Nginx config files
│   └── sites/                # Site configurations
├── postgres-configs/         # PostgreSQL configuration
│   └── postgresql.conf       # PostgreSQL settings
└── postgres-data/            # PostgreSQL data (git-ignored)
```

## Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `POSTGRES_DB` | PostgreSQL database name | `nexus` |
| `POSTGRES_USER` | PostgreSQL username | `nexus` |
| `POSTGRES_PASSWORD` | PostgreSQL password | (change this!) |
| `NEXUS_JVM_PARAMS` | JVM memory settings | `-Xms2g -Xmx4g` |

## Useful Commands

```bash
# Start all services
docker-compose up -d

# View logs
docker-compose logs -f

# View specific service logs
docker-compose logs -f nexus

# Stop all services
docker-compose down

# Stop and remove volumes (⚠️ This will delete all data!)
docker-compose down -v

# Restart a specific service
docker-compose restart nexus

# Check service health
docker-compose ps
```

## Troubleshooting

### Nexus is slow to start

The first startup can take 2-5 minutes. Check the logs:

```bash
docker-compose logs -f nexus
```

### Cannot connect to Docker registry

1. Ensure you've created a Docker hosted repository with port 5000 enabled
2. Check if using HTTPS (via Nginx) or HTTP (direct)
3. For self-signed certificates, you may need to trust them or use `--insecure-registry`

### Database connection issues

Check if PostgreSQL is healthy:

```bash
docker-compose exec postgres pg_isready -U nexus
```

### Permission denied errors

Ensure the `nexus-data` directory has correct permissions:

```bash
sudo chown -R 200:200 nexus-data/
```

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.
