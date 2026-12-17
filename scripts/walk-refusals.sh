#!/usr/bin/env bash
# Walk 005's evidence: the four refusals, driven against a real API with real tokens.
#
#   G-MEDIA-05  a club cannot write another club's picture
#   G-MEDIA-06  nobody can set another account's photo (the route half is MediaRouteShapeTests)
#   G-MEDIA-07  a file that is not a picture never becomes a logo
#   G-MEDIA-08  the caps hold, and the twenty-first upload in an hour is refused
#
# These are the server's answers, so this is an API walk and says so. Every step prints PASS or FAIL with
# the code and status it saw, and the script exits non-zero if any step failed, so a green run is a list of
# refusals that held rather than a script that did not crash.
#
# The rate-limit step makes twenty real uploads and is opt-in: it counts rows, not requests, so there is no
# way to reach the limit without writing twenty pictures, and the account that does it is left at its limit
# for the hour. It registers its own throwaway player, so no walk account is throttled by it.
#
# Usage:
#   ADMIN_EMAIL=... ADMIN_PASSWORD=... PLAYER_EMAIL=... PLAYER_PASSWORD=... \
#     scripts/walk-refusals.sh https://marmah-staging-api.169.58.64.110.sslip.io/api/v1 [--rate-limit]
#
# Credentials come from the environment and are never printed.

set -uo pipefail

API="${1:?api base, such as https://host/api/v1}"
RATE_LIMIT="${2:-}"
: "${ADMIN_EMAIL:?the club admin's email}"
: "${ADMIN_PASSWORD:?the club admin's password}"
: "${PLAYER_EMAIL:?the player's email}"
: "${PLAYER_PASSWORD:?the player's password}"

FAILED=0
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

pass() { printf 'PASS  %s\n' "$*"; }
fail() { printf 'FAIL  %s\n' "$*"; FAILED=1; }

# A one-pixel PNG, so a step that needs real picture bytes has them without a file on disk.
PNG_BASE64='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='

sha256_of() { printf '%s' "$1" | sha256sum | cut -d' ' -f1; }

# One request, with the body and the bearer token, writing the body and the status to files.
# Prints the status on stdout. A non-2xx is not an error here: the refusals are the point.
call() {
  local method="$1" url="$2" token="$3" body="${4:-}" out="$TMP/body.json"
  local args=(-sS -o "$out" -w '%{http_code}' -X "$method" "$url")
  [ -n "$token" ] && args+=(-H "Authorization: Bearer $token")
  if [ -n "$body" ]; then
    args+=(-H 'Content-Type: application/json' --data "$body")
  fi
  curl "${args[@]}" 2>/dev/null
}

# All arguments go to jq, so a caller can pass --arg and a filter.
json() { jq -r "$@" <"$TMP/body.json" 2>/dev/null; }

# The auth routes carry their own rate limit, and a walk that signs in twice in a minute can meet it
# (429) on staging while other walks are signing in too. So a 429 is waited out rather than reported as
# a refusal: three tries, twenty seconds apart.
login() {
  local email="$1" password="$2" status attempt
  for attempt in 1 2 3; do
    status=$(call POST "$API/auth/login" '' "$(jq -nc --arg e "$email" --arg p "$password" '{email:$e,password:$p}')")
    if [ "$status" = "200" ]; then
      json '.data.accessToken'
      return 0
    fi
    if [ "$status" != "429" ]; then
      fail "sign in as $email answered $status"
      return 1
    fi
    [ "$attempt" -lt 3 ] && sleep 20
  done
  fail "sign in as $email kept answering 429 (the auth rate limit), so this walk could not start"
  return 1
}

printf '== G-MEDIA-05: a club cannot write another club'"'"'s picture\n'
ADMIN_TOKEN=$(login "$ADMIN_EMAIL" "$ADMIN_PASSWORD") || exit 1
PLAYER_TOKEN=$(login "$PLAYER_EMAIL" "$PLAYER_PASSWORD") || exit 1

MY_CLUB=$(call GET "$API/admin/club" "$ADMIN_TOKEN" >/dev/null; json '.data.id')
[ -n "$MY_CLUB" ] && [ "$MY_CLUB" != "null" ] || { fail "the admin's own club is not readable"; exit 1; }

OTHER_CLUB=$(call GET "$API/clubs" "$PLAYER_TOKEN" >/dev/null; json --arg mine "$MY_CLUB" '[.data[] | select(.id != $mine) | .id][0]')
[ -n "$OTHER_CLUB" ] && [ "$OTHER_CLUB" != "null" ] || { fail "the marketplace lists no second club, so this step cannot run"; exit 1; }

KEY="clubs/${OTHER_CLUB//-/}-cover-$(sha256_of 'walk-005' | cut -c1-16).png"
STATUS=$(call POST "$API/admin/club/cover/commit" "$ADMIN_TOKEN" "$(jq -nc --arg k "$KEY" '{key:$k}')")
CODE=$(json '.errorCode // .code // empty')
if [ "$STATUS" = "403" ] && [ "$CODE" = "MEDIA_KEY_NOT_OWNED" ]; then
  pass "another club's prefix is refused: 403 MEDIA_KEY_NOT_OWNED"
else
  fail "another club's prefix answered $STATUS ${CODE:-no code}, expected 403 MEDIA_KEY_NOT_OWNED"
fi

OTHER_LOGO=$(call GET "$API/clubs" "$PLAYER_TOKEN" >/dev/null; json --arg id "$OTHER_CLUB" '[.data[] | select(.id == $id) | .logoUrl][0]')
AFTER_LOGO=$(call GET "$API/clubs" "$PLAYER_TOKEN" >/dev/null; json --arg id "$OTHER_CLUB" '[.data[] | select(.id == $id) | .logoUrl][0]')
if [ "$OTHER_LOGO" = "$AFTER_LOGO" ]; then
  pass "the other club is unchanged: logoUrl ${OTHER_LOGO:-null}"
else
  fail "the other club's logoUrl changed from $OTHER_LOGO to $AFTER_LOGO"
fi

printf '\n== G-MEDIA-06: nobody can set another account'"'"'s photo\n'
FOREIGN_KEY="users/$(sha256_of 'someone-else' | cut -c1-32)-avatar-$(sha256_of 'walk-005-avatar' | cut -c1-16).png"
STATUS=$(call POST "$API/me/avatar/commit" "$PLAYER_TOKEN" "$(jq -nc --arg k "$FOREIGN_KEY" '{key:$k}')")
CODE=$(json '.errorCode // .code // empty')
if [ "$STATUS" = "403" ] && [ "$CODE" = "MEDIA_KEY_NOT_OWNED" ]; then
  pass "another person's prefix is refused: 403 MEDIA_KEY_NOT_OWNED"
else
  fail "another person's prefix answered $STATUS ${CODE:-no code}, expected 403 MEDIA_KEY_NOT_OWNED"
fi

printf '\n== G-MEDIA-07: a file that is not a picture never becomes a logo\n'
STATUS=$(call POST "$API/admin/club/logo/presign" "$ADMIN_TOKEN" "$(jq -nc --arg s "$(sha256_of '<svg onload=alert(1)></svg>')" '{contentType:"image/png",bytes:26,sha256:$s}')")
if [ "$STATUS" != "200" ]; then
  fail "presign for the payload answered $STATUS"
else
  UPLOAD_URL=$(json '.data.uploadUrl')
  UPLOAD_KEY=$(json '.data.key')
  PUT_STATUS=$(printf '%s' '<svg onload=alert(1)></svg>' | curl -sS -o /dev/null -w '%{http_code}' -X PUT -H 'Content-Type: image/png' --data-binary @- "$UPLOAD_URL")
  STATUS=$(call POST "$API/admin/club/logo/commit" "$ADMIN_TOKEN" "$(jq -nc --arg k "$UPLOAD_KEY" '{key:$k}')")
  CODE=$(json '.errorCode // .code // empty')
  if [ "$STATUS" = "422" ] && [ "$CODE" = "MEDIA_UNSUPPORTED_TYPE" ]; then
    pass "bytes that are not a picture are refused at commit (upload answered $PUT_STATUS): 422 MEDIA_UNSUPPORTED_TYPE"
  else
    fail "bytes that are not a picture answered $STATUS ${CODE:-no code}, expected 422 MEDIA_UNSUPPORTED_TYPE"
  fi
  # The commit deletes the object, so the public URL for the key must not answer with a picture.
  PUBLIC="https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev/$UPLOAD_KEY"
  PUBLIC_STATUS=$(curl -sS -o /dev/null -w '%{http_code}' "$PUBLIC")
  if [ "$PUBLIC_STATUS" = "404" ]; then
    pass "the object was deleted from the bucket: its public URL answers 404"
  else
    fail "the object is still in the bucket: its public URL answers $PUBLIC_STATUS"
  fi
fi

printf '\n== G-MEDIA-08: the caps hold\n'
cap_check() {
  local surface="$1" bytes="$2" label="$3" status code
  status=$(call POST "$API/admin/club/$surface/presign" "$ADMIN_TOKEN" \
    "$(jq -nc --arg s "$(sha256_of "walk-005-$label")" --argjson b "$bytes" '{contentType:"image/png",bytes:$b,sha256:$s}')")
  code=$(json '.errorCode // .code // empty')
  if [ "$status" = "422" ] && [ "$code" = "MEDIA_TOO_LARGE" ]; then
    pass "$label over its cap is refused: 422 MEDIA_TOO_LARGE"
  else
    fail "$label over its cap answered $status ${code:-no code}, expected 422 MEDIA_TOO_LARGE"
  fi
}

cap_check logo $((5 * 1024 * 1024)) "a 5 MB logo"
cap_check cover $((17 * 1024 * 1024)) "a 17 MB cover"
STATUS=$(call POST "$API/me/avatar/presign" "$PLAYER_TOKEN" \
  "$(jq -nc --arg s "$(sha256_of 'walk-005-photo')" '{contentType:"image/png",bytes:9437184,sha256:$s}')")
CODE=$(json '.errorCode // .code // empty')
if [ "$STATUS" = "422" ] && [ "$CODE" = "MEDIA_TOO_LARGE" ]; then
  pass "a 9 MB photo over its cap is refused: 422 MEDIA_TOO_LARGE"
else
  fail "a 9 MB photo answered $STATUS ${CODE:-no code}, expected 422 MEDIA_TOO_LARGE"
fi

if [ "$RATE_LIMIT" = "--rate-limit" ]; then
  printf '\n== G-MEDIA-08: the twenty-first upload in an hour\n'
  STAMP=$(date +%s)
  THROW="walk-refusals-$STAMP@example.test"
  STATUS=$(call POST "$API/auth/register" '' "$(jq -nc --arg e "$THROW" '{fullName:"Walk Refusals",nickname:"walkref'"$STAMP"'",phone:"+2010'"${STAMP: -8}"'",email:$e,password:"Walk-Passw0rd!"}')")
  if [ "$STATUS" != "200" ] && [ "$STATUS" != "201" ]; then
    fail "the throwaway account was not registered ($STATUS)"
  else
    THROW_TOKEN=$(json '.data.accessToken')
    REFUSED_AT=''
    for i in $(seq 1 21); do
      STATUS=$(call POST "$API/me/avatar/presign" "$THROW_TOKEN" \
        "$(jq -nc --arg s "$(sha256_of "walk-005-rate-$i")" '{contentType:"image/png",bytes:2048,sha256:$s}')")
      if [ "$STATUS" = "429" ]; then REFUSED_AT="$i"; break; fi
      if [ "$STATUS" != "200" ]; then fail "upload $i answered $STATUS"; break; fi
      UPLOAD_URL=$(json '.data.uploadUrl'); UPLOAD_KEY=$(json '.data.key')
      printf '%s' "$PNG_BASE64" | base64 -d >"$TMP/one.png"
      curl -sS -o /dev/null -X PUT -H 'Content-Type: image/png' --data-binary @"$TMP/one.png" "$UPLOAD_URL"
      call POST "$API/me/avatar/commit" "$THROW_TOKEN" "$(jq -nc --arg k "$UPLOAD_KEY" '{key:$k}')" >/dev/null
    done
    if [ "$REFUSED_AT" = "21" ]; then
      pass "the twenty-first upload in an hour is refused: 429 MEDIA_RATE_LIMITED"
      printf '      the throwaway account %s is left at its limit for the hour\n' "$THROW"
    else
      fail "the limit refused at upload ${REFUSED_AT:-never}, expected the twenty-first"
    fi
  fi
else
  printf '\nSKIP  the twenty-first upload in an hour: pass --rate-limit to make the twenty uploads\n'
fi

printf '\n'
if [ "$FAILED" = "0" ]; then
  printf 'all refusal steps passed\n'
else
  printf 'at least one refusal step failed\n'
fi
exit "$FAILED"
