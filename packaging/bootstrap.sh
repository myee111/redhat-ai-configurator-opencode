#!/bin/bash
# Bootstrap: install redhat-ai-configurator-opencode from the v0.2.0
# release and configure OpenCode for EnMaaS as the `rhel` user.
#
# Run as root. Required in the environment:
#   ENMAAS_BASE_URL   Anthropic-compatible EnMaaS root, without /v1
#   ENMAAS_API_KEY    EnMaaS API key
# Optional (forwarded if set):
#   RHAI_MAAS_BASE_URL / RHAI_MAAS_API_KEY
#
# Any extra arguments are appended to the configurator invocation, e.g.
#   ENMAAS_BASE_URL=... ENMAAS_API_KEY=... ./bootstrap.sh --agent plan
#   ENMAAS_BASE_URL=... ENMAAS_API_KEY=... RHAI_MAAS_API_KEY=... \
#     ./bootstrap.sh --provider rhai-maas,enmaas
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "bootstrap.sh must run as root" >&2
  exit 1
fi
if [[ $(uname -m) != x86_64 ]]; then
  echo "The redhat-ai-configurator-opencode RPM is x86_64-only" >&2
  exit 1
fi
if ! id rhel &>/dev/null; then
  echo "The rhel user does not exist" >&2
  exit 2
fi
: "${ENMAAS_BASE_URL:?Set ENMAAS_BASE_URL in the environment (no /v1 suffix)}"
: "${ENMAAS_API_KEY:?Set ENMAAS_API_KEY in the environment}"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

BASE=https://github.com/myee111/redhat-ai-configurator-opencode/releases/download/v0.2.0

curl -fLO --output-dir "$WORK" "$BASE/redhat-ai-configurator-opencode-0.2.0-1.el10.x86_64.rpm"
curl -fLO --output-dir "$WORK" "$BASE/SHA256SUMS"
( cd "$WORK" && sha256sum --ignore-missing -c SHA256SUMS )

dnf install -y "$WORK/redhat-ai-configurator-opencode-0.2.0-1.el10.x86_64.rpm"

ENVS=(
  HOME=/home/rhel
  USER=rhel
  PATH=/usr/local/bin:/bin:/usr/bin
  ENMAAS_BASE_URL="$ENMAAS_BASE_URL"
  ENMAAS_API_KEY="$ENMAAS_API_KEY"
)
[[ -n "${RHAI_MAAS_BASE_URL:-}" ]] && ENVS+=(RHAI_MAAS_BASE_URL="$RHAI_MAAS_BASE_URL")
[[ -n "${RHAI_MAAS_API_KEY:-}" ]] && ENVS+=(RHAI_MAAS_API_KEY="$RHAI_MAAS_API_KEY")

runuser -u rhel -- env "${ENVS[@]}" \
  redhat-ai-configurator-opencode --non-interactive --provider enmaas --format json "$@"
