#!/usr/bin/env bash
# Deletes the slots the admin walks created, whether or not each walk reached its
# own cleanup step.
#
# A walk deletes the slot it added as its last step, so a walk that fails earlier
# leaves that slot on staging. Nothing removed those: a failed G-ADMIN-07 on run
# 48105995677 left 7aeb953c-aee9-4ae2-86d5-6e5491f8f61f behind, and every orphan
# narrows the days openEmptyDay can pick from until the walks have nowhere left to
# add a slot.
#
# The ids come from the walks themselves. createSlot prints
# "== harness: created slot <id>" into the walk log, and this deletes exactly
# those ids and nothing else: a row the harness did not create is never touched.
#
# It runs always and it never fails the run. By the time it runs the walks have
# been judged, and a staging row that outlives one run is not worth a red build.
# A slot that still has a booking cannot be deleted; it says so and leaves it.

set -uo pipefail

API="${STAGING_API_URL:?}"
EVIDENCE="${WALK_EVIDENCE_GLOB:-*_app/build/emulator-evidence/*/walk.log}"
ADMIN_EMAIL="${MARMAH_STAGING_ADMIN_EMAIL:-}"
ADMIN_PASSWORD="${MARMAH_STAGING_ADMIN_PASSWORD:-}"

say() { echo "== walk-slot cleanup: $*"; }

# shellcheck disable=SC2086  # the glob is meant to expand to several logs
ids=$(cat $EVIDENCE 2>/dev/null \
  | grep -o 'harness: created slot [0-9a-f]\{8\}-[0-9a-f]\{4\}-[0-9a-f]\{4\}-[0-9a-f]\{4\}-[0-9a-f]\{12\}' \
  | awk '{print $NF}' | sort -u)

if [ -z "$ids" ]; then
  say "no walk reported a slot it created, so there is nothing to delete"
  exit 0
fi

say "the walks reported $(printf '%s\n' "$ids" | wc -l | tr -d ' ') slot(s)"

if [ -z "$ADMIN_EMAIL" ] || [ -z "$ADMIN_PASSWORD" ]; then
  say "no admin account in the environment, so the reported slots stay behind"
  exit 0
fi

token=$(curl -sS -X POST "$API/auth/login" -H 'Content-Type: application/json' \
  -d "$(jq -cn --arg e "$ADMIN_EMAIL" --arg p "$ADMIN_PASSWORD" '{email:$e,password:$p}')" \
  | jq -er '.data.accessToken // empty') || {
  say "the API refused the admin sign-in, so the reported slots stay behind"
  exit 0
}
if [ -z "$token" ]; then
  say "the admin sign-in returned no token, so the reported slots stay behind"
  exit 0
fi

removed=0
already_gone=0
kept=0
while read -r slot; do
  [ -n "$slot" ] || continue
  status=$(curl -sS -o /dev/null -w '%{http_code}' -X DELETE "$API/admin/slots/$slot" \
    -H "Authorization: Bearer $token" 2>/dev/null || echo "000")
  say "slot $slot: $status"
  case "$status" in
    2*) removed=$((removed + 1)) ;;
    # A walk deletes its own slot as its last step, so 404 is the usual answer for a walk that got that
    # far. It is not the same as this script having deleted it.
    404) already_gone=$((already_gone + 1)) ;;
    *) kept=$((kept + 1)) ;;
  esac
done <<<"$ids"

say "deleted $removed slot(s) the walks created; $already_gone were already gone; $kept left behind (the API's answer is above)"
exit 0
