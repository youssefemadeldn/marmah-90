#!/usr/bin/env bash
# Empties the club's gallery through the club admin's own remove route, so the cover-and-gallery walk
# starts from a board it can count.
#
# Why: the upload key carries the hash of the picture's bytes, so the same three files uploaded again
# land on the same three objects and are reused instead of added (run 49897091154: the count said 3
# before the three adds and 3 after each of them). The walk now uploads three fresh pictures every run,
# which fixes the reuse but not the cap - a staging club collects three pictures per run and the
# thirteenth add is refused. Starting from zero every run is what makes "the count rises by exactly
# three" a property of the app rather than of how many times the walk has run before.
#
# It deletes nothing but gallery pictures, on the club whose admin it signs in as, and only against
# staging. The rows are marked Removed rather than deleted, which is the route's own behaviour and what
# the grace-period job later cleans up.
#
# Usage:
#   MARMAH_STAGING_ADMIN_EMAIL=... MARMAH_STAGING_ADMIN_PASSWORD=... scripts/reset-club-gallery.sh
#
# Needs curl and jq, both on the runner already.

set -euo pipefail

API="${STAGING_API_URL:-https://marmah-staging-api.169.58.64.110.sslip.io/api/v1}"
ADMIN_EMAIL="${MARMAH_STAGING_ADMIN_EMAIL:?admin email is not set}"
ADMIN_PASSWORD="${MARMAH_STAGING_ADMIN_PASSWORD:?admin password is not set}"

case "$API" in
  *marmah-staging-api*) ;;
  *)
    echo "REFUSING TO RESET: '$API' is not the staging API URL" >&2
    exit 1
    ;;
esac

say() { echo "== reset-gallery: $*"; }
die() { echo "== reset-gallery: FAILED: $*" >&2; exit 1; }

login() {
  local body
  body=$(curl -sS -X POST "$API/auth/login" -H 'Content-Type: application/json' \
    -d "$(jq -cn --arg e "$ADMIN_EMAIL" --arg p "$ADMIN_PASSWORD" '{email:$e,password:$p}')")
  printf '%s' "$body" | jq -er '.data.accessToken // empty' ||
    die "the API refused the sign-in ($(printf '%s' "$body" | jq -r '.message // "no message"'))"
}

gallery_ids() {
  curl -sS "$API/admin/club" -H "Authorization: Bearer $1" |
    jq -r '.data.galleryImages[]?.id // empty'
}

say "signing in the staging club admin"
TOKEN=$(login)

say "the gallery holds $(gallery_ids "$TOKEN" | grep -c . || true) picture(s) before the reset"

REMOVED=0
for id in $(gallery_ids "$TOKEN"); do
  out=$(curl -sS -X DELETE "$API/admin/club/gallery/$id" -H "Authorization: Bearer $TOKEN" -w '\n%{http_code}')
  status=$(printf '%s' "$out" | tail -n1)
  if [ "${status#2}" = "$status" ]; then
    die "DELETE /admin/club/gallery/$id answered $status: $(printf '%s' "$out" | sed '$d' | jq -r '.message // "no message"' 2>/dev/null || echo '')"
  fi
  REMOVED=$((REMOVED + 1))
  say "removed $id"
done

# The count is read back, not assumed: the walk is about to assert that the number on screen is the
# server's answer, so the reset has to leave the server saying zero.
LEFT=$(gallery_ids "$TOKEN" | grep -c . || true)
say "removed $REMOVED picture(s); the gallery now holds $LEFT"
if [ "$LEFT" -ne 0 ]; then
  die "the gallery still holds $LEFT picture(s) after removing $REMOVED - the walk would start from a count it did not set"
fi
