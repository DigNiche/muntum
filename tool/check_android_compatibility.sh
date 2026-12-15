#!/bin/bash
# Checks without changing global Java/Flutter configuration or release artifacts.
set -euo pipefail

gradle_arguments=(-I ../tool/android_compatibility.gradle checkAndroidCompatibility --console=plain --max-workers=2)
for argument in "$@"; do
  case "$argument" in
    --strict) gradle_arguments+=(-PstrictKotlinCompatibility=true) ;;
    --check-release-signing) gradle_arguments+=(:app:validateReleaseSigning) ;;
    *) echo 'Usage: bash tool/check_android_compatibility.sh [--strict] [--check-release-signing]' >&2; exit 2 ;;
  esac
done

# Match Flutter's default Android Studio JBR on macOS, rather than an unrelated
# system JDK. An explicit override always wins; CI supplies JAVA_HOME on Linux.
if [[ -n "${MUNTUM_JAVA_HOME:-}" ]]; then
  compatibility_java_home="$MUNTUM_JAVA_HOME"
elif [[ "$(uname -s)" == Darwin && -x '/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/java' ]]; then
  compatibility_java_home='/Applications/Android Studio.app/Contents/jbr/Contents/Home'
else
  compatibility_java_home="${JAVA_HOME:-}"
fi

if [[ -z "$compatibility_java_home" || ! -x "$compatibility_java_home/bin/java" ]]; then
  echo 'Set MUNTUM_JAVA_HOME to a valid JDK (or set JAVA_HOME on CI).' >&2
  exit 2
fi
java_version_output=$("$compatibility_java_home/bin/java" -version 2>&1)
java_major=$(printf '%s\n' "$java_version_output" | sed -n 's/.*version "\([0-9][0-9]*\).*/\1/p' | head -n 1)
if [[ -z "$java_major" || "$java_major" -lt 17 || "$java_major" -gt 25 ]]; then
  echo 'This Gradle 9.1 / AGP 9 baseline requires Java 17–25. Use Android Studio JBR or a compatible JDK via MUNTUM_JAVA_HOME; Java 26 is not supported here.' >&2
  exit 2
fi

cd "$(dirname "${BASH_SOURCE[0]}")/../android"
if [[ ! -x ./gradlew ]]; then
  echo 'Run flutter build apk --debug once to prepare the ignored Gradle wrapper, then retry.' >&2
  exit 2
fi
printf 'Checking Android compatibility with Java %s\n' "$java_major"
exec env JAVA_HOME="$compatibility_java_home" ./gradlew "${gradle_arguments[@]}"
