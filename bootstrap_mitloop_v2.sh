#!/usr/bin/env bash

# ==============================================================
# MIT-Loop V2 - Workspace Bootstrap Script
#
# Purpose:
#   Create a clean isolated development environment for MIT-Loop V2
#
# Scope:
#   Workspace only.
#   NO trading logic.
#   NO UI.
#
# Target:
#   Ubuntu Server
#   Python 3.11+
#
# Location:
#   /root/MITLoop_V2/
#
# Port:
#   8001
#
# ==============================================================

set -euo pipefail


PROJECT_ROOT="/root/MITLoop_V2"
APP_DIR="$PROJECT_ROOT/mit-loop-live"
VENV_DIR="$PROJECT_ROOT/venv"


echo "=============================================="
echo " MIT-Loop V2 Bootstrap"
echo "=============================================="


# --------------------------------------------------------------
# Check running user
# --------------------------------------------------------------

if [ "$EUID" -ne 0 ]; then
    echo "ERROR: Please run as root"
    echo "Example:"
    echo "sudo bash bootstrap_mitloop_v2.sh"
    exit 1
fi


# --------------------------------------------------------------
# Check Ubuntu
# --------------------------------------------------------------

if [ -f /etc/os-release ]; then
    source /etc/os-release

    echo "Detected OS: $PRETTY_NAME"

else
    echo "ERROR: Cannot detect OS"
    exit 1
fi


# --------------------------------------------------------------
# Install required system packages
# --------------------------------------------------------------

echo ""
echo "[1/10] Installing system dependencies..."

apt update

apt install -y \
    git \
    python3 \
    python3-venv \
    python3-pip \
    curl


# --------------------------------------------------------------
# Validate Python version
# --------------------------------------------------------------

PYTHON_VERSION=$(python3 --version | awk '{print $2}')

echo "Python detected: $PYTHON_VERSION"


PYTHON_MAJOR=$(echo "$PYTHON_VERSION" | cut -d. -f1)
PYTHON_MINOR=$(echo "$PYTHON_VERSION" | cut -d. -f2)


if [ "$PYTHON_MAJOR" -lt 3 ] || [ "$PYTHON_MINOR" -lt 11 ]; then

    echo "ERROR:"
    echo "Python 3.11+ required"
    exit 1

fi


# --------------------------------------------------------------
# Create directory structure
# --------------------------------------------------------------

echo ""
echo "[2/10] Creating MIT-Loop V2 directory structure..."


mkdir -p \
"$APP_DIR/core" \
"$APP_DIR/api" \
"$APP_DIR/strategies" \
"$PROJECT_ROOT/storage/market_data" \
"$PROJECT_ROOT/logs"


touch \
"$APP_DIR/core/__init__.py" \
"$APP_DIR/api/__init__.py" \
"$APP_DIR/strategies/__init__.py"


echo "Directory structure created."


# --------------------------------------------------------------
# Initialize Git
# --------------------------------------------------------------

echo ""
echo "[3/10] Initializing Git repository..."


cd "$PROJECT_ROOT"


if [ ! -d ".git" ]; then

    git init

else

    echo "Git already initialized."

fi



# --------------------------------------------------------------
# Create .gitignore
# --------------------------------------------------------------

echo ""
echo "[4/10] Creating .gitignore..."


cat > "$PROJECT_ROOT/.gitignore" <<'EOF'

# Python
__pycache__/
*.py[cod]

# Virtual environment
venv/
.env

# Logs
logs/
*.log

# IDE
.vscode/
.idea/

# OS
.DS_Store

# Data
storage/market_data/*
!storage/market_data/.gitkeep

EOF


touch "$PROJECT_ROOT/storage/market_data/.gitkeep"



# --------------------------------------------------------------
# Create Python virtual environment
# --------------------------------------------------------------

echo ""
echo "[5/10] Creating Python virtual environment..."


if [ ! -d "$VENV_DIR" ]; then

    python3 -m venv "$VENV_DIR"

else

    echo "Virtual environment already exists."

fi


source "$VENV_DIR/bin/activate"


python -m pip install --upgrade pip



# --------------------------------------------------------------
# Requirements
# --------------------------------------------------------------

echo ""
echo "[6/10] Creating requirements.txt..."


cat > "$PROJECT_ROOT/requirements.txt" <<'EOF'

fastapi
uvicorn[standard]
pydantic-settings
python-dotenv
pandas
numpy
alpaca-py
redis

EOF


pip install -r "$PROJECT_ROOT/requirements.txt"



# --------------------------------------------------------------
# Configuration module
# --------------------------------------------------------------

echo ""
echo "[7/10] Creating configuration module..."


cat > "$APP_DIR/config.py" <<'EOF'

"""
MIT-Loop V2 Central Configuration

Loads environment variables from:

/root/MITLoop_V2/mit-loop-live/.env

"""

from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict


BASE_DIR = Path(__file__).resolve().parent


class Settings(BaseSettings):

    PORT: int = 8001

    EXECUTION_MODE: str = "SHADOW"

    ALPACA_API_KEY: str | None = None

    ALPACA_SECRET_KEY: str | None = None

    REDIS_HOST: str = "localhost"

    REDIS_PORT: int = 6379


    model_config = SettingsConfigDict(
        env_file=BASE_DIR / ".env",
        env_file_encoding="utf-8",
        case_sensitive=True
    )


settings = Settings()

EOF



# --------------------------------------------------------------
# Main FastAPI application
# --------------------------------------------------------------

echo ""
echo "[8/10] Creating FastAPI entry point..."


cat > "$APP_DIR/main.py" <<'EOF'

import logging

from fastapi import FastAPI

from config import settings


logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)


logger = logging.getLogger("MIT-Loop-V2")


app = FastAPI(
    title="MIT-Loop V2",
    version="2.0"
)


@app.on_event("startup")
async def startup():

    logger.info(
        f"MIT-Loop V2 Initialized on Port {settings.PORT}"
    )

    logger.info(
        f"Execution Mode: {settings.EXECUTION_MODE}"
    )


@app.get("/health")
async def health():

    return {
        "status": "ok",
        "service": "MIT-Loop V2",
        "port": settings.PORT
    }

EOF



# --------------------------------------------------------------
# Environment template
# --------------------------------------------------------------

echo ""
echo "[9/10] Creating .env.example..."


cat > "$APP_DIR/.env.example" <<'EOF'

PORT=8001

EXECUTION_MODE=SHADOW

ALPACA_API_KEY=
ALPACA_SECRET_KEY=

REDIS_HOST=localhost
REDIS_PORT=6379

EOF



# --------------------------------------------------------------
# Finish
# --------------------------------------------------------------

echo ""
echo "[10/10] Bootstrap completed successfully"
echo ""

echo "=============================================="
echo " NEXT MANUAL STEPS"
echo "=============================================="

echo ""

echo "1) Create SSH key (if not existing):"
echo ""
echo "   ssh-keygen -t ed25519 -C 'mit-loop-v2'"
echo ""

echo "2) Display public key:"
echo ""
echo "   cat ~/.ssh/id_ed25519.pub"
echo ""

echo "3) Add the public key to your Git provider."
echo ""

echo "4) Create an empty remote repository:"
echo ""
echo "   Example:"
echo "   MITLoop_V2"
echo ""

echo "5) Add remote:"
echo ""
echo "   cd /root/MITLoop_V2"
echo "   git remote add origin <YOUR_REPO_URL>"
echo ""

echo "6) Create real environment file:"
echo ""
echo "   cp mit-loop-live/.env.example mit-loop-live/.env"
echo ""

echo "7) Edit secrets:"
echo ""
echo "   nano mit-loop-live/.env"
echo ""

echo "8) Start server:"
echo ""
echo "   source venv/bin/activate"
echo ""
echo "   cd mit-loop-live"
echo ""
echo "   uvicorn main:app --host 0.0.0.0 --port 8001"
echo ""

echo "=============================================="
echo "MIT-Loop V2 workspace ready"
echo "=============================================="
