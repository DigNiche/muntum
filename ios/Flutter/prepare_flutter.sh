#!/bin/sh
set -eu

# Xcode also runs scheme pre-actions for Clean, after generated settings may
# already have been removed. Flutter's prepare backend skips this action too.
if [ "${ACTION:-}" = "clean" ]; then
  exit 0
fi

# Scheme pre-actions can run before Xcode has refreshed Generated.xcconfig.
# Recover the same SDK/application settings without hard-coding a local SDK.
if [ -z "${FLUTTER_ROOT:-}" ]; then
  flutter_config_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
  flutter_environment="$flutter_config_dir/flutter_export_environment.sh"
  if [ ! -f "$flutter_environment" ]; then
    echo "error: Flutter build settings are missing. Run flutter pub get before building in Xcode. Do not run flutter clean during an Xcode build." >&2
    exit 1
  fi
  . "$flutter_environment"
fi

flutter_backend="${FLUTTER_ROOT:-}/packages/flutter_tools/bin/xcode_backend.sh"
if [ ! -f "$flutter_backend" ]; then
  echo "error: Flutter SDK is missing or invalid. Check the Flutter SDK path and run flutter pub get before building in Xcode." >&2
  exit 1
fi

exec /bin/sh "$flutter_backend" prepare
