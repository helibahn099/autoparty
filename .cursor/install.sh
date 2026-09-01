#!/usr/bin/env bash
# Idempotent Cloud Agent install: system packages, PostgreSQL role/db, backend + frontend deps.
# Safe to run repeatedly and against cached/partially-prepared state.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> Installing system packages"
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  postgresql postgresql-contrib \
  python3-venv python3-dev

echo "==> Ensuring PostgreSQL cluster is running"
sudo pg_ctlcluster 16 main start 2>/dev/null || true
for _ in $(seq 1 30); do
  if sudo -u postgres pg_isready -q; then break; fi
  sleep 1
done

echo "==> Ensuring autoparty role and database exist"
sudo -u postgres psql -v ON_ERROR_STOP=1 -c \
  "DO \$\$ BEGIN IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='autoparty') THEN CREATE ROLE autoparty WITH LOGIN PASSWORD 'autoparty'; END IF; END \$\$;"
if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='autoparty'" | grep -q 1; then
  sudo -u postgres createdb -O autoparty autoparty
fi

echo "==> Installing backend Python dependencies"
cd "$REPO_ROOT/backend"
python3 -m venv .venv
.venv/bin/pip install --upgrade pip
.venv/bin/pip install -r requirements.txt

echo "==> Installing frontend Node dependencies"
cd "$REPO_ROOT/frontend"
npm install

echo "==> Install complete"
