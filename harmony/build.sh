#!/bin/zsh
set -euo pipefail
CHERY_SOURCE_DIR="${0:A:h}"
CHERY_STUDIO_ROOT="${CHERY_STUDIO_ROOT:-/Applications/DevEco-Studio.app/Contents}"
CHERY_STAGE_ROOT="${CHERY_STAGE_ROOT:-$HOME/Library/CheryHarmony/build/CheryControl}"
if [[ ! -d "$CHERY_STUDIO_ROOT" ]]; then
  print -u2 '未找到 DevEco Studio。请先安装，或通过 CHERY_STUDIO_ROOT 指定 Contents 目录。'
  exit 1
fi
export DEVECO_SDK_HOME="$CHERY_STUDIO_ROOT/sdk"
export JAVA_HOME="$CHERY_STUDIO_ROOT/jbr/Contents/Home"
export PATH="$CHERY_STUDIO_ROOT/tools/node/bin:$CHERY_STUDIO_ROOT/tools/ohpm/bin:$CHERY_STUDIO_ROOT/tools/hvigor/bin:$JAVA_HOME/bin:$PATH"
# Hvigor rejects Chinese project paths. Build a generated ASCII-path copy; retain source in place.
mkdir -p "$CHERY_STAGE_ROOT/harmony" "$CHERY_STAGE_ROOT/sdk/chery-vehicle-sdk/harmony/chery"
rsync -a --delete --exclude node_modules --exclude oh_modules --exclude .hvigor --exclude build --exclude .idea --exclude local.properties "$CHERY_SOURCE_DIR/" "$CHERY_STAGE_ROOT/harmony/"
rsync -a --delete --exclude oh_modules --exclude build --exclude .hvigor "$CHERY_SOURCE_DIR/../sdk/chery-vehicle-sdk/harmony/chery/" "$CHERY_STAGE_ROOT/sdk/chery-vehicle-sdk/harmony/chery/"
cd "$CHERY_STAGE_ROOT/harmony"
ohpm install
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=release assembleHap --no-daemon "$@"
CHERY_HAP_FILES=("$CHERY_STAGE_ROOT"/harmony/entry/build/default/outputs/default/*.hap(N))
if (( ${#CHERY_HAP_FILES} == 0 )); then
  print -u2 '构建未产出 HAP。'
  exit 1
fi
mkdir -p "$CHERY_SOURCE_DIR/../dist"
CHERY_VERSION="$(node -e 'process.stdout.write(JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")).app.versionName)' "$CHERY_SOURCE_DIR/AppScope/app.json5")"
for CHERY_HAP_FILE in "${CHERY_HAP_FILES[@]}"; do
  CHERY_HAP_KIND=signed
  if [[ "$CHERY_HAP_FILE" == *-unsigned.hap ]]; then CHERY_HAP_KIND=unsigned; fi
  cp "$CHERY_HAP_FILE" "$CHERY_SOURCE_DIR/../dist/CheryControl-${CHERY_VERSION}-harmony-${CHERY_HAP_KIND}.hap"
done
print "HAP 已复制到 $CHERY_SOURCE_DIR/../dist/"
