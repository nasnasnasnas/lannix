# Noctalia owns the standalone Umbriel session. Pollen starts its own desktop,
# so starting Noctalia there would launch two shells at once.
set -euo pipefail

if [[ ${XDG_SESSION_DESKTOP:-} == pollen ]]; then
  exit 0
fi

exec noctalia
