#!/bin/bash
set -e

echo "Loading environment variables from .env file..."

# Read .env file line by line and export variables
while IFS='=' read -r key value; do
    # Skip comments and empty lines
    [[ $key =~ ^[[:space:]]*# ]] && continue
    [[ -z $key ]] && continue
    
    # Remove any whitespace and export
    key=$(echo "$key" | xargs)
    value=$(echo "$value" | xargs)
    
    if [[ -n $key && -n $value ]]; then
        export "$key=$value"
    fi
done < .env

# Verify template exists
if [ ! -f nginx.conf.template ]; then
    echo "Error: nginx.conf.template not found"
    exit 1
fi

echo "Generating nginx.conf from template..."

# Use sed to substitute placeholders
sed "s/__DOCCODE_HOSTNAME_1__/$DOCCODE_HOSTNAME_1/g; \
     s/__DOCCODE_HOSTNAME_2__/$DOCCODE_HOSTNAME_2/g; \
     s/__CANVAS_HOSTNAME__/$CANVAS_HOSTNAME/g; \
     s/__BACKEND_HOST__/$BACKEND_HOST/g; \
     s/__DOCCODE_BACKEND_PORT__/$DOCCODE_BACKEND_PORT/g; \
     s/__CANVAS_BACKEND_PORT__/$CANVAS_BACKEND_PORT/g; \
     s/__PROXY_INTERNAL_PORT__/$PROXY_INTERNAL_PORT/g" nginx.conf.template > nginx.conf

echo "✓ nginx.conf generated successfully"
