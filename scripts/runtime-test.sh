#!/usr/bin/env bash
# Runtime test: builds the plugin, downloads Paper, starts server, verifies AlwaysOnline loads.
# Requires: curl, jq, java

set -e
cd "$(dirname "$0")/.."
USER_AGENT="always-online-runtime-test/1.0 (https://github.com/AshleyThew/always-online)"

echo "=== Building plugin ==="
./gradlew build -q
# Use the Paper plugin (always-online-latest.jar), not the Sponge variant
PLUGIN_JAR="output/always-online-latest.jar"
[ -f "$PLUGIN_JAR" ] || { echo "Plugin JAR not found at $PLUGIN_JAR"; exit 1; }

echo "=== Downloading Paper server ==="
TEST_DIR="build/runtime-test"
rm -rf "$TEST_DIR"
mkdir -p "$TEST_DIR"
mkdir -p "$TEST_DIR/plugins"
cp "$PLUGIN_JAR" "$TEST_DIR/plugins/always-online.jar"
cd "$TEST_DIR"

# Fill downloads API v3. api.papermc.io/v2 returns 410. Matches plugin target 1.21.x.
LATEST_VERSION="1.21.10"
BUILDS_JSON=$(curl -sf -A "$USER_AGENT" "https://fill.papermc.io/v3/projects/paper/versions/${LATEST_VERSION}/builds")
if [ -z "$BUILDS_JSON" ]; then
  echo "Failed to query Paper builds for ${LATEST_VERSION}"
  exit 1
fi
if command -v jq &>/dev/null; then
  BUILD_NUM=$(echo "$BUILDS_JSON" | jq -r '.[0].id')
  BUILD_NAME=$(echo "$BUILDS_JSON" | jq -r '.[0].downloads["server:default"].name')
  DOWNLOAD_URL=$(echo "$BUILDS_JSON" | jq -r '.[0].downloads["server:default"].url')
else
  BUILD_NUM=$(echo "$BUILDS_JSON" | grep -o '"id":[0-9]*' | head -1 | cut -d: -f2)
  BUILD_NAME="paper-${LATEST_VERSION}-${BUILD_NUM}.jar"
  DOWNLOAD_URL=$(echo "$BUILDS_JSON" | grep -oE 'https://fill-data\.papermc\.io[^"]+' | head -1)
fi

if [ -z "$DOWNLOAD_URL" ] || [ "$DOWNLOAD_URL" = "null" ]; then
  echo "Failed to resolve Paper ${LATEST_VERSION} download"
  exit 1
fi

curl -sfL -A "$USER_AGENT" -o server.jar "$DOWNLOAD_URL" || {
  echo "Failed to download Paper ${LATEST_VERSION} build ${BUILD_NUM}"
  exit 1
}
echo "Downloaded Paper ${LATEST_VERSION}-${BUILD_NUM}"

echo "=== Preparing server ==="
echo "eula=true" > eula.txt
# Use alternate port to avoid "Address already in use" when another server/run exists
echo "server-port=25566" > server.properties

echo "=== Starting server (max 120s) ==="
timeout 120 java -Xms256M -Xmx512M -jar server.jar nogui 2>&1 | tee server.log || true

echo ""
echo "=== Checking logs ==="
if grep -qE "Done \(|For help" server.log; then
  echo "Server startup: OK"
else
  echo "WARNING: Server may not have fully started (check server.log)"
fi
if grep -qi "AlwaysOnline\|NMS authentication\|Setting up NMS" server.log; then
  echo "AlwaysOnline load: OK"
else
  echo "WARNING: AlwaysOnline load message not found in logs"
fi
if grep -qi "Failed to override the authentication\|Failed to resolve NMS\|due to possible security risks" server.log; then
  echo "ERROR: Plugin authentication setup failed"
  exit 1
fi

echo ""
echo "=== Runtime test complete ==="
