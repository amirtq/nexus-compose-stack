#!/bin/sh
set -e

CERT_DIR="/etc/nginx/certs"
CERT_FILE="$CERT_DIR/server.crt"
KEY_FILE="$CERT_DIR/server.key"
VALIDITY_DAYS=10000

# Check if certificates exist
if [ -f "$CERT_FILE" ] && [ -f "$KEY_FILE" ]; then
    echo "SSL certificates found, using existing certificates."
else
    echo "SSL certificates not found, generating self-signed certificates..."
    
    # Install openssl (required for certificate generation)
    apk add --no-cache openssl
    
    # Ensure the certs directory exists
    mkdir -p "$CERT_DIR"
    
    # Generate self-signed certificate
    openssl req -x509 -nodes -days "$VALIDITY_DAYS" \
        -newkey rsa:2048 \
        -keyout "$KEY_FILE" \
        -out "$CERT_FILE" \
        -subj "/C=US/ST=State/L=City/O=Organization/OU=Unit/CN=localhost" \
        -addext "subjectAltName=DNS:localhost,DNS:*.localhost,IP:127.0.0.1"
    
    # Set appropriate permissions
    chmod 644 "$CERT_FILE"
    chmod 600 "$KEY_FILE"
    
    echo "Self-signed certificates generated successfully (valid for $VALIDITY_DAYS days)."
fi

# Start nginx with the original entrypoint (from nginx image)
exec /docker-entrypoint.sh "$@"
