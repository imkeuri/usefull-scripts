#!/bin/bash

# SQL Server BACPAC Restore Script
# Usage: ./restore-bacpac.sh <bacpac-file> [database-name] [server] [port] [username] [password]

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored messages
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Function to show usage
show_usage() {
    echo "Usage: $0 <bacpac-file> [database-name] [server] [port] [username] [password]"
    echo ""
    echo "Arguments:"
    echo "  bacpac-file     Path to the .bacpac file (required)"
    echo "  database-name   Target database name (optional, defaults to filename without extension)"
    echo "  server          SQL Server host (optional, default: localhost)"
    echo "  port            SQL Server port (optional, default: 1433)"
    echo "  username        SQL Server username (optional, default: sa)"
    echo "  password        SQL Server password (optional, default: reallyStrongPwd123)"
    echo ""
    echo "Examples:"
    echo "  $0 mydb.bacpac"
    echo "  $0 mydb.bacpac my_database"
    echo "  $0 mydb.bacpac my_database localhost 1433 sa MyPassword123"
    exit 1
}

# Check if sqlpackage is installed
if ! command -v sqlpackage &> /dev/null; then
    print_error "sqlpackage is not installed or not in PATH"
    echo ""
    echo "To install sqlpackage on macOS:"
    echo "  dotnet tool install -g microsoft.sqlpackage"
    echo ""
    echo "If dotnet is not installed, visit: https://dotnet.microsoft.com/download"
    exit 1
fi

# Check for minimum required arguments
if [ $# -lt 1 ]; then
    print_error "Missing required argument: bacpac-file"
    echo ""
    show_usage
fi

# Parse arguments
BACPAC_FILE="$1"
DATABASE_NAME="${2:-}"
SERVER="${3:-localhost}"
PORT="${4:-1433}"
USERNAME="${5:-sa}"
PASSWORD="${6:-reallyStrongPwd123}"

# Validate bacpac file exists
if [ ! -f "$BACPAC_FILE" ]; then
    print_error "BACPAC file not found: $BACPAC_FILE"
    exit 1
fi

# Validate bacpac file extension
if [[ ! "$BACPAC_FILE" =~ \.bacpac$ ]]; then
    print_error "File must have .bacpac extension"
    exit 1
fi

# If database name not provided, extract from filename
if [ -z "$DATABASE_NAME" ]; then
    DATABASE_NAME=$(basename "$BACPAC_FILE" .bacpac)
    print_info "Using database name from filename: $DATABASE_NAME"
fi

# Get file size for display
FILE_SIZE=$(du -h "$BACPAC_FILE" | cut -f1)

# Display configuration
echo ""
echo "========================================="
echo "  SQL Server BACPAC Restore"
echo "========================================="
echo "BACPAC File:    $BACPAC_FILE"
echo "File Size:      $FILE_SIZE"
echo "Database Name:  $DATABASE_NAME"
echo "Server:         $SERVER"
echo "Port:           $PORT"
echo "Username:       $USERNAME"
echo "========================================="
echo ""

# Confirm before proceeding
read -p "Continue with restore? (y/n) " -n 1 -r
echo ""
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    print_warning "Restore cancelled by user"
    exit 0
fi

# Test connection first
print_info "Testing connection to SQL Server..."
if ! sqlpackage /Action:Script /SourceConnectionString:"Server=$SERVER,$PORT;User Id=$USERNAME;Password=$PASSWORD;TrustServerCertificate=True;Connection Timeout=5" /TargetFile:/dev/null 2>&1 | grep -q "Login failed\|Could not open a connection"; then
    print_info "Connection successful"
else
    print_error "Cannot connect to SQL Server at $SERVER:$PORT"
    print_error "Please verify:"
    echo "  1. Docker container is running: docker ps"
    echo "  2. Server address and port are correct"
    echo "  3. Username and password are correct"
    exit 1
fi

# Perform the restore
print_info "Starting restore operation..."
echo ""

START_TIME=$(date +%s)

if sqlpackage \
    /Action:Import \
    /SourceFile:"$BACPAC_FILE" \
    /TargetServerName:"$SERVER,$PORT" \
    /TargetDatabaseName:"$DATABASE_NAME" \
    /TargetUser:"$USERNAME" \
    /TargetPassword:"$PASSWORD" \
    /TargetTrustServerCertificate:True; then

    END_TIME=$(date +%s)
    DURATION=$((END_TIME - START_TIME))

    echo ""
    print_info "✓ Database restored successfully!"
    echo ""
    echo "========================================="
    echo "  Restore Summary"
    echo "========================================="
    echo "Database:       $DATABASE_NAME"
    echo "Duration:       ${DURATION}s"
    echo ""
    echo "Connection String:"
    echo "  Server=$SERVER,$PORT;Database=$DATABASE_NAME;User Id=$USERNAME;Password=****;TrustServerCertificate=True"
    echo "========================================="
else
    print_error "Restore failed!"
    exit 1
fi
