#!/bin/sh
# rootdiag APK版 ビルドスクリプト
#
# 依存ゼロの素の Android アプリのため、Android Gradle Plugin は使わず
# SDK のコマンドラインツール（aapt2 / javac / d8 / zipalign / apksigner）で
# 直接ビルドする。
#
# 前提（環境変数で上書き可能）:
#   JAVA_HOME       JDK 17（デフォルト: ~/workspace/tools/jdk17）
#   ANDROID_HOME    Android SDK（デフォルト: ~/workspace/tools/android-sdk）
#   KEYSTORE        署名用キーストア（デフォルト: ~/workspace/.secrets/rootdiag-release.keystore）
#   KEYSTORE_PASS_FILE  キーストアのパスワードファイル（apksigner の file: 形式で読む）
#
# 成果物: app/rootdiag.apk（署名済み release）
set -eu

cd "$(dirname "$0")"

JAVA_HOME="${JAVA_HOME:-$HOME/workspace/tools/jdk17}"
ANDROID_HOME="${ANDROID_HOME:-$HOME/workspace/tools/android-sdk}"
BUILD_TOOLS="$ANDROID_HOME/build-tools/34.0.0"
ANDROID_JAR="$ANDROID_HOME/platforms/android-34/android.jar"
KEYSTORE="${KEYSTORE:-$HOME/workspace/.secrets/rootdiag-release.keystore}"
KEYSTORE_PASS_FILE="${KEYSTORE_PASS_FILE:-$HOME/workspace/.secrets/rootdiag_keystore_password.txt}"
KEY_ALIAS="${KEY_ALIAS:-rootdiag}"

export PATH="$JAVA_HOME/bin:$PATH"

WORK=build
rm -rf "$WORK"
mkdir -p "$WORK/classes" "$WORK/dex"

echo "== 1. aapt2 link（マニフェストのみ） =="
"$BUILD_TOOLS/aapt2" link \
  -o "$WORK/unsigned.apk" \
  --manifest AndroidManifest.xml \
  -I "$ANDROID_JAR"

echo "== 2. javac =="
javac -encoding UTF-8 -source 8 -target 8 \
  -cp "$ANDROID_JAR" \
  -d "$WORK/classes" \
  $(find src -name '*.java')

echo "== 3. d8（dex 化） =="
"$BUILD_TOOLS/d8" --release --min-api 26 \
  --output "$WORK/dex" \
  $(find "$WORK/classes" -name '*.class')

echo "== 4. dex を APK に追加 =="
cp "$WORK/unsigned.apk" "$WORK/with-dex.apk"
(cd "$WORK/dex" && zip -q "../with-dex.apk" classes.dex)

echo "== 5. zipalign =="
"$BUILD_TOOLS/zipalign" -p -f 4 "$WORK/with-dex.apk" "$WORK/aligned.apk"

echo "== 6. apksigner 署名 =="
"$BUILD_TOOLS/apksigner" sign \
  --ks "$KEYSTORE" \
  --ks-key-alias "$KEY_ALIAS" \
  --ks-pass "file:$KEYSTORE_PASS_FILE" \
  --key-pass "file:$KEYSTORE_PASS_FILE" \
  --out rootdiag.apk \
  "$WORK/aligned.apk"

echo "== 7. 署名検証 =="
"$BUILD_TOOLS/apksigner" verify --verbose --print-certs rootdiag.apk

echo "完了: $(pwd)/rootdiag.apk"
