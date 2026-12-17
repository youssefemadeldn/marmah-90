#!/usr/bin/env bash
# Prints the walks one role runs, in the order they run, one per line:
#
#   <app-dir> <test target> <run name> <android package id>
#
# One list, two readers: scripts/build-walk-apks.sh builds every one of them
# before the emulator boots, and scripts/run-walks.sh walks them once it is up.
# The list used to live only in the workflow's script block, where the build step
# could not see it, and every hand edit to it was a chance for the two to drift.
#
# Order matters. A walk that signs out goes last, because a failed walk stops the
# ones after it.
#
# The media-takedown groups are a pair per app, ordered by the takedown rather than by
# the run: `*-media-before` walks the app with the cover set, the cover is taken down in
# the portal, and `*-media-after` walks the same screen afterwards. They are not part of
# the player or admin list, because no job can put the portal step between two walks.
#
# Usage:
#   scripts/walk-list.sh player
#   scripts/walk-list.sh player-push
#   scripts/walk-list.sh admin
#   scripts/walk-list.sh player-media-before | player-media-after
#   scripts/walk-list.sh admin-media-before  | admin-media-after

set -euo pipefail

ROLE="${1:?role: player, player-push or admin}"

PLAYER_PKG=com.marmah90.player.staging
ADMIN_PKG=com.marmah90.admin.staging

case "$ROLE" in
  player)
    printf '%s\n' \
      "player_app integration_test/harness_smoke_test.dart player-smoke $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_01_test.dart player-G-PLAYER-01 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_31_test.dart player-G-PLAYER-31 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_03_test.dart player-G-PLAYER-03 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_32_test.dart player-G-PLAYER-32 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_21_test.dart player-G-PLAYER-21 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_06_test.dart player-G-PLAYER-06 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_07_test.dart player-G-PLAYER-07 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_08_test.dart player-G-PLAYER-08 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_15_test.dart player-G-PLAYER-15 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_12_test.dart player-G-PLAYER-12 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_18_test.dart player-G-PLAYER-18 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_19_test.dart player-G-PLAYER-19 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_24_test.dart player-G-PLAYER-24 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_14_test.dart player-G-PLAYER-14 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_33_test.dart player-G-PLAYER-33 $PLAYER_PKG" \
      "player_app integration_test/goals/g_player_34_test.dart player-G-PLAYER-34 $PLAYER_PKG" \
      "player_app integration_test/goals/g_media_03_test.dart player-G-MEDIA-03 $PLAYER_PKG" \
      "player_app integration_test/goals/g_media_04_test.dart player-G-MEDIA-04 $PLAYER_PKG" \
      "player_app integration_test/goals/g_media_10_test.dart player-G-MEDIA-10 $PLAYER_PKG"
    ;;
  player-media-before)
    printf '%s\n' \
      "player_app integration_test/goals/g_media_09_present_test.dart player-G-MEDIA-09-present $PLAYER_PKG"
    ;;
  player-media-after)
    printf '%s\n' \
      "player_app integration_test/goals/g_media_09_absent_test.dart player-G-MEDIA-09-absent $PLAYER_PKG"
    ;;
  admin-media-before)
    printf '%s\n' \
      "admin_app integration_test/goals/g_media_09_present_test.dart admin-G-MEDIA-09-present $ADMIN_PKG"
    ;;
  admin-media-after)
    printf '%s\n' \
      "admin_app integration_test/goals/g_media_09_absent_test.dart admin-G-MEDIA-09-absent $ADMIN_PKG"
    ;;
  # One walk on its own, for reproducing a single failure on a quiet board (the dispatch input walk_only).
  player-g-media-11)
    printf '%s\n' \
      "player_app integration_test/goals/g_media_11_test.dart player-G-MEDIA-11 $PLAYER_PKG"
    ;;
  player-g-player-08)
    printf '%s\n' \
      "player_app integration_test/goals/g_player_08_test.dart player-G-PLAYER-08 $PLAYER_PKG"
    ;;
  admin-g-admin-07)
    printf '%s\n' \
      "admin_app integration_test/goals/g_admin_07_test.dart admin-G-ADMIN-07 $ADMIN_PKG"
    ;;
  player-push)
    # Its own job: the notification needs an image that can deliver a push.
    printf '%s\n' \
      "player_app integration_test/goals/g_player_20_test.dart player-G-PLAYER-20 $PLAYER_PKG"
    ;;
  admin)
    printf '%s\n' \
      "admin_app integration_test/harness_smoke_test.dart admin-smoke $ADMIN_PKG" \
      "admin_app integration_test/goals/g_admin_01_test.dart admin-G-ADMIN-01 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_admin_02_test.dart admin-G-ADMIN-02 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_admin_05_test.dart admin-G-ADMIN-05 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_admin_06_test.dart admin-G-ADMIN-06 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_admin_07_test.dart admin-G-ADMIN-07 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_admin_09_test.dart admin-G-ADMIN-09 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_admin_10_test.dart admin-G-ADMIN-10 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_admin_28_test.dart admin-G-ADMIN-28 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_admin_30_test.dart admin-G-ADMIN-30 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_media_01_test.dart admin-G-MEDIA-01 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_media_02_test.dart admin-G-MEDIA-02 $ADMIN_PKG" \
      "admin_app integration_test/goals/g_media_04_test.dart admin-G-MEDIA-04 $ADMIN_PKG"
    ;;
  *)
    echo "unknown role '$ROLE': expected player, player-push or admin" >&2
    exit 1
    ;;
esac
