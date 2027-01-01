# Dispatch shell UI commands to Pollen or Noctalia for the current Umbriel session.
# Umbriel clears UMBRIEL_DESKTOP_ID and publishes XDG_SESSION_DESKTOP instead.
set -euo pipefail

if [[ ${XDG_SESSION_DESKTOP:-} == pollen ]]; then
  case ${1:-} in
    screenshot-fullscreen)
      shift
      exec pollen-msg screenshot-all "$@"
      ;;
    volume-mute)
      shift
      exec pollen-msg volume-mute-toggle "$@"
      ;;
    media)
      shift
      exec pollen-msg "media-${1:-toggle}" "${@:2}"
      ;;
    *)
      exec pollen-msg "$@"
      ;;
  esac
fi

exec noctalia msg "$@"
