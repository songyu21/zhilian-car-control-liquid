# Source with: source ./harmony/env.sh
export CHERY_STUDIO_ROOT="${CHERY_STUDIO_ROOT:-/Applications/DevEco-Studio.app/Contents}"
export DEVECO_SDK_HOME="$CHERY_STUDIO_ROOT/sdk"
export JAVA_HOME="$CHERY_STUDIO_ROOT/jbr/Contents/Home"
export PATH="$CHERY_STUDIO_ROOT/tools/node/bin:$CHERY_STUDIO_ROOT/tools/ohpm/bin:$CHERY_STUDIO_ROOT/tools/hvigor/bin:$CHERY_STUDIO_ROOT/sdk/default/openharmony/toolchains:$HOME/Library/CheryHarmony/tools/node_modules/.bin:$JAVA_HOME/bin:$PATH"
