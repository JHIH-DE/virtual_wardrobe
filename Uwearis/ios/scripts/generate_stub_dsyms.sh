#!/bin/sh
# Xcode embeds a code-less stub for each static binary Swift package (Firebase
# Analytics, ML Kit); the real code is linked into Runner. App Store Connect
# still expects a dSYM per stub, so archives get one with the matching UUID.
# A framework that has code but no dSYM is reported, never papered over.
set -eu

[ "${ACTION}" = "install" ] || exit 0

frameworks="${TARGET_BUILD_DIR}/${FRAMEWORKS_FOLDER_PATH}"
for framework in "${frameworks}"/*.framework; do
  [ -d "${framework}" ] || continue
  name=$(basename "${framework}" .framework)
  binary="${framework}/${name}"
  dsym="${DWARF_DSYM_FOLDER_PATH}/${name}.framework.dSYM"
  [ -f "${binary}" ] || continue
  [ ! -d "${dsym}" ] || continue

  text_size=$(xcrun size -m "${binary}" | awk '/Section __text:/ { total += $3 } END { print total + 0 }')
  if [ "${text_size}" -eq 0 ]; then
    xcrun dsymutil "${binary}" -o "${dsym}" 2>/dev/null
    echo "Generated ${name}.framework.dSYM"
  else
    echo "note: ${name}.framework contains code but has no dSYM yet"
  fi
done
