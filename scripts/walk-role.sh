#!/usr/bin/env bash
# Prints the walk-list role one app's job runs, from the dispatch inputs.
#
# The emulator action runs each line of its `script` block in its own shell, so a role set on one line is
# gone by the next (run 50050179025 called run-walks.sh with an empty role). Keeping the choice in this
# script means the build step and the walk step call one line each and cannot drift apart, and the rule can
# be read in one place instead of being repeated in four.
#
# Usage: scripts/walk-role.sh player|admin
#
# Inputs, both optional and both from workflow_dispatch:
#   WALK_ONLY     a walk-list role to run instead of the app's ordinary list, such as player-g-player-08.
#                 It must name the app's own role: a player job cannot run an admin role.
#   MEDIA_PHASE   before or after, for the takedown pair (see walk-list.sh).

set -euo pipefail

APP="${1:?app: player or admin}"
ONLY="${WALK_ONLY:-}"
PHASE="${MEDIA_PHASE:-}"

if [ -n "$ONLY" ]; then
  case "$ONLY" in
    "$APP"|"$APP"-*) printf '%s\n' "$ONLY" ;;
    *) echo "walk-role: $ONLY is not a $APP role" >&2; exit 1 ;;
  esac
  exit 0
fi

case "$PHASE" in
  '') printf '%s\n' "$APP" ;;
  before|after) printf '%s\n' "$APP-media-$PHASE" ;;
  *) echo "walk-role: media phase '$PHASE' is neither before nor after" >&2; exit 1 ;;
esac
