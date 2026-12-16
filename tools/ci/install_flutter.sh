#!/usr/bin/env bash
set -euo pipefail

# Framework source is pinned, including the engine/Dart artifact revisions.
sdk="${RUNNER_TEMP:?}/flutter"
git clone --quiet --depth 1 --branch 3.47.9 https://github.com/flutter/flutter.git "$sdk"
test "$(git -C "$sdk" rev-parse HEAD)" = c197ca5199e9ee5661e865596c9c07294dfab51c
echo "$sdk/bin" >> "${GITHUB_PATH:?}"
export PATH="$sdk/bin:$PATH"
flutter config --no-analytics
dart --disable-analytics
flutter --version
python tools/offline_models.py
flutter pub get --enforce-lockfile

# The included Flutter Gradle build resolves its classpath before app repositories
# apply. The plugin portal also redirects annotations requests to Maven Central.
if [[ "${GITHUB_ACTIONS:-}" == true && -n "${ANDROID_HOME:-}" ]]; then
  init="${GRADLE_USER_HOME:-$HOME/.gradle}/init.d"
  mkdir -p "$init"
  cat > "$init/flutter-kotlin.gradle" <<'GRADLE'
beforeSettings { settings ->
    def sdkBuild = new File(System.getenv('RUNNER_TEMP'), 'flutter/packages/flutter_tools/gradle')
    if (settings.settingsDir != sdkBuild) return
    def classpathCache = { repositories ->
        repositories.maven {
            url = 'https://maven-central.storage-download.googleapis.com/maven2/'
            content {
                includeGroup 'org.jetbrains.kotlin'
                includeGroup 'com.google.code.gson'
                includeGroup 'com.google.errorprone'
                includeModule 'org.jetbrains', 'annotations'
            }
        }
    }
    classpathCache(settings.pluginManagement.repositories)
    settings.pluginManagement.repositories.gradlePluginPortal()
    classpathCache(settings.dependencyResolutionManagement.repositories)
}
GRADLE
fi
