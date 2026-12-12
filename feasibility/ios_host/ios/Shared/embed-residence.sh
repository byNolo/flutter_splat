#!/bin/sh
set -eu
if [ "${RESIDENCE_EMBED_SCENE:-0}" != 1 ]; then exit 0; fi
scene="$SRCROOT/../../../scenes/residence-1m.spz"
# Native SRCROOT is one directory deeper than Runner.
if [ ! -f "$scene" ]; then scene="$SRCROOT/../../scenes/residence-1m.spz"; fi
actual="$(shasum -a 256 "$scene" | awk '{print $1}')"
test "$actual" = 69b7ad4b8ba57ff3e3ee59593531958ac2bcf924235dc398d19cdff9e6f49a60
cp "$scene" "$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/residence-1m.spz"
