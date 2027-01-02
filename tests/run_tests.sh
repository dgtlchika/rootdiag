#!/bin/sh
# rootdiag 簡易テスト
# モックコマンドで「検出あり / なし / コマンド不在」の分岐が壊れないかを確認する。
# 実機検証ではない（開発環境でのモックテスト）。
#
# 使い方: sh tests/run_tests.sh

set -u

cd "$(dirname "$0")/.."
ROOT=$(pwd)
SCRIPT="$ROOT/rootdiag.sh"
SHBIN=$(command -v sh)
TMPD=$(mktemp -d)
trap 'rm -rf "$TMPD"' EXIT

PASS=0
FAIL=0

ok() {
  PASS=$((PASS + 1))
  echo "PASS: $1"
}

ng() {
  FAIL=$((FAIL + 1))
  echo "FAIL: $1"
}

expect_contains() {
  # $1=説明 $2=出力 $3=含まれているべき文字列
  case "$2" in
    *"$3"*) ok "$1" ;;
    *) ng "$1 (missing: $3)" ;;
  esac
}

expect_not_contains() {
  # $1=説明 $2=出力 $3=含まれていてはいけない文字列
  case "$2" in
    *"$3"*) ng "$1 (unexpected: $3)" ;;
    *) ok "$1" ;;
  esac
}

expect_rc0() {
  # $1=説明 $2=終了コード
  if [ "$2" = "0" ]; then
    ok "$1"
  else
    ng "$1 (rc=$2)"
  fi
}

# 最小 PATH 用の bin（ls / cat / date へのシンボリックリンクだけを置く）
mkdir -p "$TMPD/minbin"
for _c in ls cat date; do
  ln -s "$(command -v "$_c")" "$TMPD/minbin/$_c"
done
mkdir -p "$TMPD/clean_modules" "$TMPD/tricky_store"
ROOTDIAG_FRIDA_PATHS="$TMPD/frida-server $TMPD/frida-agent"
ROOTDIAG_TCP_FILE="$TMPD/tcp"
export ROOTDIAG_FRIDA_PATHS ROOTDIAG_TCP_FILE
printf 'sl local_address rem_address st\n' > "$ROOTDIAG_TCP_FILE"

echo "== 構文チェック =="
if sh -n "$SCRIPT"; then
  ok "sh -n rootdiag.sh"
else
  ng "sh -n rootdiag.sh"
fi

echo ""
echo "== シナリオA: 純正寄り環境（モック clean） =="
OUT_A=$(MOCK_SCENARIO=clean ROOTDIAG_MOUNTS="$ROOT/tests/mounts_clean.txt" ROOTDIAG_MODULES_DIR="$TMPD/clean_modules" ROOTDIAG_TRICKY_STORE_DIR="$TMPD/no_tricky_store" PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
RC_A=$?
expect_rc0 "A: 終了コード 0" "$RC_A"
expect_contains "A: 検出あり 0件" "$OUT_A" "集計: 検出あり 0件"
expect_contains "A: su 系は【なし】" "$OUT_A" "- suバイナリ系: 【なし】"
expect_not_contains "A: KernelSU コマンド痕跡なし" "$OUT_A" "ksudコマンド("
expect_not_contains "A: APatch コマンド痕跡なし" "$OUT_A" "apdコマンド("
expect_contains "A: SELinux Enforcing" "$OUT_A" "SELinux: Enforcing"
expect_contains "A: Play Integrity は【未確認】" "$OUT_A" "- Play Integrity / SafetyNet系: 【未確認】"
expect_contains "A: veritymode = enforcing" "$OUT_A" "ro.boot.veritymode = enforcing"
expect_contains "A: vbmeta.digest が表示される" "$OUT_A" "ro.boot.vbmeta.digest = aaaa1111"
expect_contains "A: カスタムROMの痕跡なし" "$OUT_A" "カスタムROMの痕跡: 既知のプロパティ・パッケージは見つかりませんでした"
expect_contains "A: カスタムROM系サマリ【なし】" "$OUT_A" "- カスタムROM系: 【なし】"
expect_not_contains "A: integrity spoofing note は出ない" "$OUT_A" "note: integrity spoofing module present"
expect_not_contains "A: Tricky Store ディレクトリ行は出ない" "$OUT_A" "Tricky Store data directory:"

echo ""
echo "== シナリオB: root化環境（モック rooted） =="
CREATED_SYS=0
CREATED_DATA=0
if [ "$(id -u)" = "0" ]; then
  # 絶対パスの分岐を試すため、実ファイルがある状態を一時的に作る
  if [ ! -e /system/xbin/su ]; then
    mkdir -p /system/xbin
    : > /system/xbin/su
    chmod +x /system/xbin/su
    CREATED_SYS=1
  fi
  if [ ! -e /data/adb/magisk ]; then
    mkdir -p /data/adb/magisk
    CREATED_DATA=1
  fi
fi

OUT_B=$(MOCK_SCENARIO=rooted ROOTDIAG_MOUNTS="$ROOT/tests/mounts_rooted.txt" ROOTDIAG_MODULES_DIR="$ROOT/tests/mockbin-rooted/modules" ROOTDIAG_TRICKY_STORE_DIR="$TMPD/tricky_store" PATH="$ROOT/tests/mockbin-rooted:$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
RC_B=$?
expect_rc0 "B: 終了コード 0" "$RC_B"
expect_contains "B: su バイナリ検出" "$OUT_B" "[検出あり] su バイナリ:"
expect_contains "B: Magisk パッケージ検出" "$OUT_B" "Magisk(com.topjohnwu.magisk)"
expect_contains "B: 大小文字を区別せず Play Integrity Fix を検出" "$OUT_B" "integrity spoofing module(PlayIntegrityFix)"
expect_contains "B: Tricky Store を検出" "$OUT_B" "integrity spoofing module(tricky_store)"
expect_contains "B: SafetyNet Fix を検出" "$OUT_B" "integrity spoofing module(safetynet-fix)"
expect_contains "B: MagiskHide Props Config を検出" "$OUT_B" "integrity spoofing module(magiskhidepropsconf)"
expect_contains "B: integrity spoofing note" "$OUT_B" "note: integrity spoofing module present — verdicts in later sections may be masked"
expect_contains "B: Tricky Store ディレクトリを独立表示" "$OUT_B" "Tricky Store data directory: $TMPD/tricky_store"
expect_contains "B: KernelSU コマンド検出" "$OUT_B" "ksudコマンド("
expect_contains "B: APatch コマンド検出" "$OUT_B" "apdコマンド("
expect_contains "B: verifiedbootstate=orange 検出" "$OUT_B" "ro.boot.verifiedbootstate = orange"
expect_contains "B: veritymode = disabled 検出" "$OUT_B" "ro.boot.veritymode = disabled"
expect_contains "B: SELinux Permissive 検出" "$OUT_B" "SELinux: Permissive"
expect_contains "B: マウント検出" "$OUT_B" "[検出あり] マウント状態:"
expect_contains "B: ブート系サマリ【検出あり】" "$OUT_B" "- ブート状態（Verified Boot）系: 【検出あり】"
if [ "$CREATED_SYS" = "1" ]; then
  expect_contains "B: 絶対パス /system/xbin/su 検出" "$OUT_B" "/system/xbin/su"
fi
if [ "$CREATED_DATA" = "1" ]; then
  expect_contains "B: /data/adb/magisk 検出" "$OUT_B" "/data/adb/magisk"
fi

# 後片付け（作った場合のみ）
if [ "$CREATED_SYS" = "1" ]; then
  rm -f /system/xbin/su
  rmdir /system/xbin /system 2>/dev/null
fi
if [ "$CREATED_DATA" = "1" ]; then
  rmdir /data/adb/magisk /data/adb /data 2>/dev/null
fi

echo ""
echo "== シナリオC: コマンド不在環境（getprop / pm / settings / getenforce なし） =="
OUT_C=$(ROOTDIAG_MOUNTS="$ROOT/tests/mounts_clean.txt" PATH="$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
RC_C=$?
expect_rc0 "C: 終了コード 0" "$RC_C"
expect_contains "C: サマリまで到達する" "$OUT_C" "切り分けサマリ"
expect_contains "C: pm 不在は未確認" "$OUT_C" "pm コマンドが使えないため確認できませんでした"
expect_contains "C: getprop 不在でも su は判定できる" "$OUT_C" "su バイナリ: 主要な配置場所には見つかりませんでした"
expect_contains "C: カスタムROMは未確認" "$OUT_C" "カスタムROMの痕跡: getprop または pm が使えず確認できませんでした"
N_UNK_C=$(printf '%s\n' "$OUT_C" | grep -c "未確認")
if [ "$N_UNK_C" -ge 5 ]; then
  ok "C: 未確認が複数出る (${N_UNK_C}行)"
else
  ng "C: 未確認の行が少なすぎる (${N_UNK_C}行)"
fi

echo ""
echo "== シナリオD: --save =="
OUT_D=$(MOCK_SCENARIO=clean ROOTDIAG_MOUNTS="$ROOT/tests/mounts_clean.txt" PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" --save "$TMPD/saved.txt" 2>&1)
RC_D=$?
expect_rc0 "D: 終了コード 0" "$RC_D"
if [ -s "$TMPD/saved.txt" ]; then
  ok "D: 保存ファイルが作られる"
else
  ng "D: 保存ファイルが作られる"
fi
SAVED=$(cat "$TMPD/saved.txt" 2>/dev/null)
expect_contains "D: 保存内容にサマリが含まれる" "$SAVED" "切り分けサマリ"
expect_contains "D: 画面に保存先が通知される" "$OUT_D" "結果を保存しました"

echo ""
echo "== シナリオE: --json =="
OUT_E=$(MOCK_SCENARIO=clean ROOTDIAG_MOUNTS="$ROOT/tests/mounts_clean.txt" PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" --json "$TMPD/out_clean.json" 2>&1)
RC_E=$?
expect_rc0 "E: 終了コード 0" "$RC_E"
if [ -s "$TMPD/out_clean.json" ]; then
  ok "E: JSONファイルが作られる"
else
  ng "E: JSONファイルが作られる"
fi
expect_contains "E: 画面にJSON保存先が通知される" "$OUT_E" "JSONを保存しました"
OUT_E2=$(MOCK_SCENARIO=rooted ROOTDIAG_MOUNTS="$ROOT/tests/mounts_rooted.txt" PATH="$ROOT/tests/mockbin-rooted:$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" --json "$TMPD/out_rooted.json" 2>&1)
OUT_E3=$(MOCK_SCENARIO=customrom ROOTDIAG_MOUNTS="$ROOT/tests/mounts_clean.txt" PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" --json "$TMPD/out_customrom.json" 2>&1)
OUT_E4=$(MOCK_SCENARIO=romprop ROOTDIAG_MOUNTS="$ROOT/tests/mounts_clean.txt" PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" --json "$TMPD/out_romprop.json" 2>&1)
OUT_E5=$(MOCK_SCENARIO=rompackage ROOTDIAG_MOUNTS="$ROOT/tests/mounts_clean.txt" PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" --json "$TMPD/out_rompackage.json" 2>&1)
expect_contains "E: カスタムROMのプロパティとパッケージが検出される" "$OUT_E3" "カスタムROMの痕跡: ro.lineage.version=22.2 org.lineageos.updater com.cyanogenmod.settings"
if command -v python3 >/dev/null 2>&1; then
  if python3 - "$TMPD/out_clean.json" "$TMPD/out_rooted.json" "$TMPD/out_customrom.json" "$TMPD/out_romprop.json" "$TMPD/out_rompackage.json" <<'PYEOF'
import json, sys
clean = json.load(open(sys.argv[1], encoding="utf-8"))
rooted = json.load(open(sys.argv[2], encoding="utf-8"))
customrom = json.load(open(sys.argv[3], encoding="utf-8"))
romprop = json.load(open(sys.argv[4], encoding="utf-8"))
rompackage = json.load(open(sys.argv[5], encoding="utf-8"))
assert clean["tool"] == "rootdiag", clean.get("tool")
assert clean["counts"]["hit"] == 0, clean["counts"]
assert clean["categories"]["su"] == "clear", clean["categories"]
assert clean["categories"]["custom_rom"] == "clear", clean["categories"]
assert clean["categories"]["play_integrity"] == "unknown", clean["categories"]
assert isinstance(clean["checks"], list) and len(clean["checks"]) > 0
assert all(c["message"] for c in clean["checks"]), "empty message in JSON checks"
assert any("su バイナリ" in c["message"] for c in clean["checks"]), clean["checks"][:2]
assert rooted["categories"]["boot"] == "hit", rooted["categories"]
assert rooted["counts"]["hit"] >= 1, rooted["counts"]
assert customrom["categories"]["custom_rom"] == "hit", customrom["categories"]
rom_checks = [c for c in customrom["checks"] if "カスタムROMの痕跡" in c["message"]]
assert len(rom_checks) == 1 and rom_checks[0]["status"] == "hit", rom_checks
assert "ro.lineage.version=22.2" in rom_checks[0]["message"], rom_checks
assert "org.lineageos.updater" in rom_checks[0]["message"], rom_checks
assert "com.cyanogenmod.settings" in rom_checks[0]["message"], rom_checks
assert "org.lineageosomething.app" not in rom_checks[0]["message"], rom_checks
prop_checks = [c for c in romprop["checks"] if "カスタムROMの痕跡" in c["message"]]
assert romprop["categories"]["custom_rom"] == "hit", romprop["categories"]
assert len(prop_checks) == 1 and prop_checks[0]["status"] == "hit", prop_checks
assert "ro.lineage.version=22.2" in prop_checks[0]["message"], prop_checks
assert "org.lineageos." not in prop_checks[0]["message"], prop_checks
package_checks = [c for c in rompackage["checks"] if "カスタムROMの痕跡" in c["message"]]
assert rompackage["categories"]["custom_rom"] == "hit", rompackage["categories"]
assert len(package_checks) == 1 and package_checks[0]["status"] == "hit", package_checks
assert "org.lineageos.updater" in package_checks[0]["message"], package_checks
assert "ro.lineage.version=" not in package_checks[0]["message"], package_checks
PYEOF
  then
    ok "E: JSONの内容（clean/rooted/custom ROM/property/package のカテゴリと集計）"
  else
    ng "E: JSONの内容（clean/rooted/custom ROM/property/package のカテゴリと集計）"
  fi
else
  echo "SKIP: python3 がないため JSON の中身の検証を省略"
fi

echo ""
echo "== シナリオF: --diff =="
# シナリオEで作った clean / rooted の JSON を再利用する
OUT_F1=$("$SHBIN" "$SCRIPT" --diff "$TMPD/out_clean.json" "$TMPD/out_clean.json" 2>&1)
RC_F1=$?
expect_rc0 "F: 同一ファイル同士は終了コード 0" "$RC_F1"
expect_contains "F: 同一ファイル同士は変化なし" "$OUT_F1" "変化はありませんでした"
OUT_F2=$("$SHBIN" "$SCRIPT" --diff "$TMPD/out_clean.json" "$TMPD/out_rooted.json" 2>&1)
RC_F2=$?
if [ "$RC_F2" = "1" ]; then
  ok "F: 変化ありは終了コード 1"
else
  ng "F: 変化ありは終了コード 1 (rc=$RC_F2)"
fi
expect_contains "F: カテゴリの変化が出る" "$OUT_F2" "カテゴリの変化"
expect_contains "F: ブート系の変化が出る" "$OUT_F2" "ブート状態（Verified Boot）系: 【なし】→【検出あり】"
expect_contains "F: まとめ行が出る" "$OUT_F2" "まとめ: 変化"
OUT_F3=$("$SHBIN" "$SCRIPT" --diff "$TMPD/no-such.json" "$TMPD/out_clean.json" 2>&1)
RC_F3=$?
if [ "$RC_F3" = "2" ]; then
  ok "F: 読めないファイルは終了コード 2"
else
  ng "F: 読めないファイルは終了コード 2 (rc=$RC_F3)"
fi

echo ""
echo "== シナリオG: Google サービス / Widevine / Zygisk系モジュール名（Issue #3） =="
# OUT_A はシナリオA（clean、GMS あり）の全出力
expect_contains "G: GMS ありが見える" "$OUT_A" "Google サービス: あります"
expect_contains "G: Widevine は未確認（シェルでは判定不可）" "$OUT_A" "Widevine セキュリティレベル (L1/L3): シェルからは判定できません"
OUT_G2=$(MOCK_SCENARIO=nogms ROOTDIAG_MOUNTS="$ROOT/tests/mounts_clean.txt" PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
expect_contains "G: GMS なしが見える" "$OUT_G2" "Google サービス: 見つかりません"
mkdir -p "$TMPD/modules/zygisk_lsposed" "$TMPD/modules/ordinary_module"
OUT_G3=$(MOCK_SCENARIO=clean ROOTDIAG_MOUNTS="$ROOT/tests/mounts_clean.txt" ROOTDIAG_MODULES_DIR="$TMPD/modules" PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
expect_contains "G: Zygisk/LSPosed系モジュール名を検出" "$OUT_G3" "Zygisk/LSPosed系モジュール(zygisk_lsposed)"
case "$OUT_G3" in
  *ordinary_module*) ng "G: 無関係なモジュール名は出ない" ;;
  *) ok "G: 無関係なモジュール名は出ない" ;;
esac

echo ""
echo "== シナリオH: Frida / 動的インストルメンテーション =="
OUT_H=$(MOCK_SCENARIO=clean PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" --json "$TMPD/instr_clean.json" 2>&1)
expect_contains "H: ファイルなし" "$OUT_H" "[なし]     Frida ファイル:"
expect_contains "H: コマンドなし" "$OUT_H" "[なし]     動的インストルメンテーションコマンド:"
expect_contains "H: プロセスなし" "$OUT_H" "[なし]     動的インストルメンテーションプロセス:"
expect_contains "H: ポートなし" "$OUT_H" "[なし]     Frida 既定 TCP ポート 27042:"
expect_contains "H: サマリなし" "$OUT_H" "- 動的インストルメンテーション系: 【なし】"

: > "$TMPD/frida-agent"
OUT_H_FILE=$(PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
expect_contains "H: ファイル検出" "$OUT_H_FILE" "[検出あり] Frida ファイル: $TMPD/frida-agent"
rm "$TMPD/frida-agent"

mkdir "$TMPD/instrbin"
ln -s "$SHBIN" "$TMPD/instrbin/objection"
OUT_H_CMD=$(PATH="$TMPD/instrbin:$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
expect_contains "H: コマンド検出" "$OUT_H_CMD" "[検出あり] 動的インストルメンテーションコマンド: objection("

OUT_H_PS=$(MOCK_PS=hit PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
expect_contains "H: プロセス検出" "$OUT_H_PS" "[検出あり] 動的インストルメンテーションプロセス: frida-server"

cat > "$ROOTDIAG_TCP_FILE" <<'EOF'
sl local_address rem_address st
0: 0100007F:69A2 00000000:0000 01
1: 0100007F:1234 0100007F:69A2 0A
EOF
OUT_H_OTHER=$(PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
expect_contains "H: 接続中・リモートポートはリスナーではない" "$OUT_H_OTHER" "[なし]     Frida 既定 TCP ポート 27042:"
printf '2: 00000000:69A2 00000000:0000 0A\n' >> "$ROOTDIAG_TCP_FILE"
OUT_H_TCP=$(MOCK_SCENARIO=clean MOCK_PS=error PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" --json "$TMPD/instr_hit.json" 2>&1)
expect_contains "H: ポート検出" "$OUT_H_TCP" "[検出あり] Frida 既定 TCP ポート 27042:"
expect_contains "H: 未確認より検出を優先" "$OUT_H_TCP" "- 動的インストルメンテーション系: 【検出あり】"
expect_contains "H: ps 失敗は未確認" "$OUT_H_TCP" "[未確認]   動的インストルメンテーションプロセス:"

OUT_H_UNKNOWN=$(MOCK_SCENARIO=clean MOCK_PS=empty ROOTDIAG_TCP_FILE="$TMPD/missing" PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" --json "$TMPD/instr_unknown.json" 2>&1)
expect_contains "H: 空のプロセス一覧は未確認" "$OUT_H_UNKNOWN" "[未確認]   動的インストルメンテーションプロセス:"
expect_contains "H: 読めない TCP は未確認" "$OUT_H_UNKNOWN" "[未確認]   Frida 既定 TCP ポート 27042:"
expect_contains "H: 未確認をサマリに反映" "$OUT_H_UNKNOWN" "- 動的インストルメンテーション系: 【未確認】"
cat > "$TMPD/instrbin/ls" <<'EOF'
#!/bin/sh
case "$2" in
  */frida-server) echo "Permission denied" >&2; exit 1 ;;
esac
exec /bin/ls "$@"
EOF
chmod +x "$TMPD/instrbin/ls"
rm "$TMPD/instrbin/objection"
printf 'sl local_address rem_address st\n' > "$ROOTDIAG_TCP_FILE"
OUT_H_DENIED=$(PATH="$TMPD/instrbin:$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
expect_contains "H: ファイル権限不足は未確認" "$OUT_H_DENIED" "[未確認]   Frida ファイル:"
expect_contains "H: ファイル権限不足をサマリに反映" "$OUT_H_DENIED" "- 動的インストルメンテーション系: 【未確認】"
printf 'invalid\n' > "$ROOTDIAG_TCP_FILE"
OUT_H_BAD=$(PATH="$ROOT/tests/mockbin:$TMPD/minbin" "$SHBIN" "$SCRIPT" 2>&1)
expect_contains "H: 不正な TCP 情報は未確認" "$OUT_H_BAD" "[未確認]   Frida 既定 TCP ポート 27042:"

if command -v python3 >/dev/null 2>&1; then
  if python3 - "$TMPD/instr_clean.json" "$TMPD/instr_hit.json" "$TMPD/instr_unknown.json" <<'PYEOF'
import json, sys
for path, expected in zip(sys.argv[1:], ("clear", "hit", "unknown")):
    with open(path, encoding="utf-8") as f:
        report = json.load(f)
    assert report["categories"]["instrumentation"] == expected
    checks = report["checks"]
    assert any(c["status"] == expected and "27042" in c["message"] for c in checks)
PYEOF
  then
    ok "H: JSON のカテゴリとチェック"
  else
    ng "H: JSON のカテゴリとチェック"
  fi
fi
OUT_H_DIFF=$("$SHBIN" "$SCRIPT" --diff "$TMPD/instr_clean.json" "$TMPD/instr_hit.json" 2>&1)
expect_contains "H: diff のカテゴリ変化" "$OUT_H_DIFF" "動的インストルメンテーション系: 【なし】→【検出あり】"

echo ""
echo "== シナリオI: 無線デバッグ / OEMロック解除（開発者向け設定の追加分） =="
expect_contains "I: clean は無線デバッグ無効" "$OUT_A" "無線デバッグ (adb_wifi_enabled) = 0"
expect_contains "I: clean は OEMロック解除が不許可" "$OUT_A" "OEMロック解除 (sys.oem_unlock_allowed) = 0"
expect_contains "I: rooted は無線デバッグ有効を検出" "$OUT_B" "無線デバッグ (adb_wifi_enabled) = 1"
expect_contains "I: rooted は OEMロック解除の許可を検出" "$OUT_B" "OEMロック解除 (sys.oem_unlock_allowed) = 1"
expect_contains "I: コマンド不在では OEMロック解除は未確認" "$OUT_C" "OEMロック解除 (sys.oem_unlock_allowed): getprop が使えないため確認できませんでした"
echo ""
echo "== シナリオJ: 充電中画面常時オン / ウィンドウアニメーションスケール =="
expect_contains "J: clean は画面常時オン無効" "$OUT_A" "充電中画面常時オン (stay_on_while_plugged_in) = 0"
expect_contains "J: clean はアニメーションスケール既定値" "$OUT_A" "ウィンドウアニメーションスケール (window_animation_scale) = 1.0"
expect_contains "J: rooted は画面常時オン有効を検出" "$OUT_B" "充電中画面常時オン (stay_on_while_plugged_in) = 7"
expect_contains "J: rooted はアニメーションスケール変更を検出" "$OUT_B" "ウィンドウアニメーションスケール (window_animation_scale) = 0.5"
echo ""
echo "== シナリオK: 画面遷移 / アニメーター再生時間スケール =="
expect_contains "K: clean は画面遷移スケール既定値" "$OUT_A" "画面遷移アニメーションスケール (transition_animation_scale) = 1.0"
expect_contains "K: clean はアニメーター再生時間スケール既定値" "$OUT_A" "アニメーター再生時間スケール (animator_duration_scale) = 1.0"
expect_contains "K: rooted は画面遷移スケール変更を検出" "$OUT_B" "画面遷移アニメーションスケール (transition_animation_scale) = 0.5"
expect_contains "K: rooted はアニメーター再生時間スケール変更を検出" "$OUT_B" "アニメーター再生時間スケール (animator_duration_scale) = 0.5"
echo ""
echo "== シナリオL: USB経由のインストール確認 / デバッガ待機 =="
expect_contains "L: clean はインストール確認が有効" "$OUT_A" "USB経由のインストール確認 (verifier_verify_adb_installs) = 1"
expect_contains "L: clean はデバッガ待機が無効" "$OUT_A" "デバッガ待機 (wait_for_debugger) = 0"
expect_contains "L: rooted はインストール確認の無効を検出" "$OUT_B" "USB経由のインストール確認 (verifier_verify_adb_installs) = 0"
expect_contains "L: rooted はデバッガ待機の有効を検出" "$OUT_B" "デバッガ待機 (wait_for_debugger) = 1"

echo ""
echo "== シナリオM: アクティビティを保持しない / デバッグアプリ =="
expect_contains "M: clean はアクティビティ保持しないが無効" "$OUT_A" "アクティビティを保持しない (always_finish_activities) = 0"
expect_contains "M: clean はデバッグアプリ未設定" "$OUT_A" "デバッグアプリ (debug_app) は設定されていません"
expect_contains "M: rooted はアクティビティ保持しないの有効を検出" "$OUT_B" "アクティビティを保持しない (always_finish_activities) = 1"
expect_contains "M: rooted はデバッグアプリの指定を検出" "$OUT_B" "デバッグアプリ (debug_app) = com.example.debugapp"

echo ""
echo "== シナリオN: タップを表示 / ポインタの位置 =="
expect_contains "N: clean はタップを表示が無効" "$OUT_A" "タップを表示 (show_touches) = 0"
expect_contains "N: clean はポインタの位置が無効" "$OUT_A" "ポインタの位置 (pointer_location) = 0"
expect_contains "N: rooted はタップを表示の有効を検出" "$OUT_B" "タップを表示 (show_touches) = 1"
expect_contains "N: rooted はポインタの位置の有効を検出" "$OUT_B" "ポインタの位置 (pointer_location) = 1"

echo ""
echo "== シナリオO: GPUデバッグレイヤー / GPUデバッグアプリ =="
expect_contains "O: clean はGPUデバッグレイヤーが無効" "$OUT_A" "GPUデバッグレイヤー (enable_gpu_debug_layers) = 0"
expect_contains "O: clean はGPUデバッグアプリ未設定" "$OUT_A" "GPUデバッグアプリ (gpu_debug_app) は設定されていません"
expect_contains "O: rooted はGPUデバッグレイヤーの有効を検出" "$OUT_B" "GPUデバッグレイヤー (enable_gpu_debug_layers) = 1"
expect_contains "O: rooted はGPUデバッグアプリの指定を検出" "$OUT_B" "GPUデバッグアプリ (gpu_debug_app) = com.example.gpuapp"

echo ""
echo "== シナリオP: ビュー属性の検査 / テザリングハードウェアアクセラレーション =="
expect_contains "P: clean はビュー属性の検査が無効" "$OUT_A" "ビュー属性の検査 (debug_view_attributes) = 0"
expect_contains "P: clean はテザリングハードウェアアクセラレーションが有効" "$OUT_A" "テザリングハードウェアアクセラレーション (tether_offload_disabled) = 0"
expect_contains "P: rooted はビュー属性の検査の有効を検出" "$OUT_B" "ビュー属性の検査 (debug_view_attributes) = 1"
expect_contains "P: rooted はテザリングハードウェアアクセラレーションの無効化を検出" "$OUT_B" "テザリングハードウェアアクセラレーション (tether_offload_disabled) = 1"

echo ""
echo "== シナリオQ: セカンダリディスプレイのシミュレーション / ANGLEデバッグパッケージ =="
expect_contains "Q: clean はセカンダリディスプレイのシミュレーション未設定" "$OUT_A" "セカンダリディスプレイのシミュレーション (overlay_display_devices) は設定されていません"
expect_contains "Q: clean はANGLEデバッグパッケージ未設定" "$OUT_A" "ANGLEデバッグパッケージ (angle_debug_package) は設定されていません"
expect_contains "Q: rooted はセカンダリディスプレイのシミュレーション指定を検出" "$OUT_B" "セカンダリディスプレイのシミュレーション (overlay_display_devices) = 1280x720/320"
expect_contains "Q: rooted はANGLEデバッグパッケージの指定を検出" "$OUT_B" "ANGLEデバッグパッケージ (angle_debug_package) = com.example.angle"

echo ""
echo "== シナリオR: ANGLEを全アプリに使用 / ANGLE使用中ダイアログ =="
expect_contains "R: clean はANGLEを全アプリに使用が無効" "$OUT_A" "ANGLEを全アプリに使用 (angle_gl_driver_all_angle) = 0"
expect_contains "R: clean はANGLE使用中ダイアログが無効" "$OUT_A" "ANGLE使用中ダイアログ (show_angle_in_use_dialog_box) = 0"
expect_contains "R: rooted はANGLEを全アプリに使用の有効を検出" "$OUT_B" "ANGLEを全アプリに使用 (angle_gl_driver_all_angle) = 1"
expect_contains "R: rooted はANGLE使用中ダイアログの有効を検出" "$OUT_B" "ANGLE使用中ダイアログ (show_angle_in_use_dialog_box) = 1"

echo ""
echo "== シナリオS: アクティビティのサイズ変更を強制 / フリーフォームウィンドウサポート =="
expect_contains "S: clean はアクティビティのサイズ変更を強制が無効" "$OUT_A" "アクティビティのサイズ変更を強制 (force_resizable_activities) = 0"
expect_contains "S: clean はフリーフォームウィンドウサポートが無効" "$OUT_A" "フリーフォームウィンドウサポート (enable_freeform_support) = 0"
expect_contains "S: rooted はアクティビティのサイズ変更を強制の有効を検出" "$OUT_B" "アクティビティのサイズ変更を強制 (force_resizable_activities) = 1"
expect_contains "S: rooted はフリーフォームウィンドウサポートの有効を検出" "$OUT_B" "フリーフォームウィンドウサポート (enable_freeform_support) = 1"

echo ""
echo "== シナリオT: モバイルデータを常にオン / Wi-Fiの詳細ログ =="
expect_contains "T: clean はモバイルデータを常にオンが無効" "$OUT_A" "モバイルデータを常にオン (mobile_data_always_on) = 0"
expect_contains "T: clean はWi-Fiの詳細ログが無効" "$OUT_A" "Wi-Fiの詳細ログ (wifi_verbose_logging_enabled) = 0"
expect_contains "T: rooted はモバイルデータを常にオンの有効を検出" "$OUT_B" "モバイルデータを常にオン (mobile_data_always_on) = 1"
expect_contains "T: rooted はWi-Fiの詳細ログの有効を検出" "$OUT_B" "Wi-Fiの詳細ログ (wifi_verbose_logging_enabled) = 1"

echo ""
echo "== シナリオU: 外部ストレージへの書き込みを強制許可 / GPUデバッグレイヤーアプリ =="
expect_contains "U: clean は外部ストレージへの書き込みを強制許可が無効" "$OUT_A" "外部ストレージへの書き込みを強制許可 (force_allow_on_external) = 0"
expect_contains "U: clean はGPUデバッグレイヤーアプリ未設定" "$OUT_A" "GPUデバッグレイヤーアプリ (gpu_debug_layer_app) は設定されていません"
expect_contains "U: rooted は外部ストレージへの書き込みを強制許可の有効を検出" "$OUT_B" "外部ストレージへの書き込みを強制許可 (force_allow_on_external) = 1"
expect_contains "U: rooted はGPUデバッグレイヤーアプリの指定を検出" "$OUT_B" "GPUデバッグレイヤーアプリ (gpu_debug_layer_app) = com.example.gpulayer"

echo ""
echo "== シナリオV: 電源メニューのバグレポート / GPUデバッグレイヤー =="
expect_contains "V: clean は電源メニューのバグレポートが無効" "$OUT_A" "電源メニューのバグレポート (bugreport_in_power_menu) = 0"
expect_contains "V: clean はGPUデバッグレイヤー未設定" "$OUT_A" "GPUデバッグレイヤー (gpu_debug_layers) は設定されていません"
expect_contains "V: rooted は電源メニューのバグレポートの有効を検出" "$OUT_B" "電源メニューのバグレポート (bugreport_in_power_menu) = 1"
expect_contains "V: rooted はGPUデバッグレイヤーの指定を検出" "$OUT_B" "GPUデバッグレイヤー (gpu_debug_layers) = com.example.layer"

echo ""
echo "== シナリオW: GLES用GPUデバッグレイヤー / 更新可能グラフィックスドライバーの全アプリ設定 =="
expect_contains "W: clean はGLES用GPUデバッグレイヤー未設定" "$OUT_A" "GLES用GPUデバッグレイヤー (gpu_debug_layers_gles) は設定されていません"
expect_contains "W: clean は更新可能ドライバー設定が既定" "$OUT_A" "更新可能グラフィックスドライバーの全アプリ設定 (updatable_driver_all_apps) = 0"
expect_contains "W: rooted はGLES用GPUデバッグレイヤーの指定を検出" "$OUT_B" "GLES用GPUデバッグレイヤー (gpu_debug_layers_gles) = com.example.gleslayer"
expect_contains "W: rooted は更新可能ドライバーの非既定設定を検出" "$OUT_B" "更新可能グラフィックスドライバーの全アプリ設定 (updatable_driver_all_apps) = 1"

echo ""
echo "== シナリオX: 更新可能ドライバーの本番オプトインアプリ / グラフィックスドライバー選択対象アプリ =="
expect_contains "X: clean は本番オプトインアプリ未設定" "$OUT_A" "更新可能ドライバーの本番オプトインアプリ (updatable_driver_production_opt_in_apps) は設定されていません"
expect_contains "X: clean はドライバー選択対象アプリ未設定" "$OUT_A" "グラフィックスドライバー選択対象アプリ (angle_gl_driver_selection_pkgs) は設定されていません"
expect_contains "X: rooted は本番オプトインアプリの指定を検出" "$OUT_B" "更新可能ドライバーの本番オプトインアプリ (updatable_driver_production_opt_in_apps) = com.example.prodapp"
expect_contains "X: rooted はドライバー選択対象アプリの指定を検出" "$OUT_B" "グラフィックスドライバー選択対象アプリ (angle_gl_driver_selection_pkgs) = com.example.prodapp"

echo ""
echo "== シナリオY: 更新可能ドライバーの本番オプトアウトアプリ / グラフィックスドライバー選択値 =="
expect_contains "Y: clean は本番オプトアウトアプリ未設定" "$OUT_A" "更新可能ドライバーの本番オプトアウトアプリ (updatable_driver_production_opt_out_apps) は設定されていません"
expect_contains "Y: clean はドライバー選択値未設定" "$OUT_A" "グラフィックスドライバー選択値 (angle_gl_driver_selection_values) は設定されていません"
expect_contains "Y: rooted は本番オプトアウトアプリの指定を検出" "$OUT_B" "更新可能ドライバーの本番オプトアウトアプリ (updatable_driver_production_opt_out_apps) = com.example.prodapp"
expect_contains "Y: rooted はドライバー選択値の指定を検出" "$OUT_B" "グラフィックスドライバー選択値 (angle_gl_driver_selection_values) = angle"

echo ""
echo "== シナリオZ: 更新可能ドライバーのプレリリースオプトインアプリ / 本番拒否リスト =="
expect_contains "Z: clean はプレリリースオプトインアプリ未設定" "$OUT_A" "更新可能ドライバーのプレリリースオプトインアプリ (updatable_driver_prerelease_opt_in_apps) は設定されていません"
expect_contains "Z: clean は本番拒否リスト未設定" "$OUT_A" "更新可能ドライバーの本番拒否リスト (updatable_driver_production_denylist) は設定されていません"
expect_contains "Z: rooted はプレリリースオプトインアプリの指定を検出" "$OUT_B" "更新可能ドライバーのプレリリースオプトインアプリ (updatable_driver_prerelease_opt_in_apps) = com.example.preapp"
expect_contains "Z: rooted は本番拒否リストの指定を検出" "$OUT_B" "更新可能ドライバーの本番拒否リスト (updatable_driver_production_denylist) = com.example.denyapp"

echo ""
echo "== シナリオAA: 更新可能ドライバーの本番許可リスト / SPHALライブラリ =="
expect_contains "AA: clean は本番許可リスト未設定" "$OUT_A" "更新可能ドライバーの本番許可リスト (updatable_driver_production_allowlist) は設定されていません"
expect_contains "AA: clean はSPHALライブラリ未設定" "$OUT_A" "更新可能ドライバーのSPHALライブラリ (updatable_driver_sphal_libraries) は設定されていません"
expect_contains "AA: rooted は本番許可リストの指定を検出" "$OUT_B" "更新可能ドライバーの本番許可リスト (updatable_driver_production_allowlist) = com.example.allowapp"
expect_contains "AA: rooted はSPHALライブラリの指定を検出" "$OUT_B" "更新可能ドライバーのSPHALライブラリ (updatable_driver_sphal_libraries) = libexample.so"

echo ""
echo "== シナリオAB: ANGLE EGL機能リスト / バージョン別本番拒否リスト =="
expect_contains "AB: clean はANGLE EGL機能リスト未設定" "$OUT_A" "ANGLE EGL機能リスト (angle_egl_features) は設定されていません"
expect_contains "AB: clean はバージョン別本番拒否リスト未設定" "$OUT_A" "更新可能ドライバーのバージョン別本番拒否リスト (updatable_driver_production_denylists) は設定されていません"
expect_contains "AB: rooted はANGLE EGL機能リストの指定を検出" "$OUT_B" "ANGLE EGL機能リスト (angle_egl_features) = feature1:feature2"
expect_contains "AB: rooted はバージョン別本番拒否リストの指定を検出" "$OUT_B" "更新可能ドライバーのバージョン別本番拒否リスト (updatable_driver_production_denylists) = com.example.denyapp"

echo ""
echo "== シナリオAC: 外部ディスプレイでのデスクトップモード強制 / サイズ変更不可アプリのマルチウィンドウ表示 =="
expect_contains "AC: clean はデスクトップモード強制が無効" "$OUT_A" "外部ディスプレイでのデスクトップモード強制 (force_desktop_mode_on_external_displays) = 0"
expect_contains "AC: clean はサイズ変更不可アプリのマルチウィンドウ表示が無効" "$OUT_A" "サイズ変更不可アプリのマルチウィンドウ表示 (enable_non_resizable_multi_window) = 0"
expect_contains "AC: rooted はデスクトップモード強制の有効を検出" "$OUT_B" "外部ディスプレイでのデスクトップモード強制 (force_desktop_mode_on_external_displays) = 1"
expect_contains "AC: rooted はサイズ変更不可アプリのマルチウィンドウ表示の有効を検出" "$OUT_B" "サイズ変更不可アプリのマルチウィンドウ表示 (enable_non_resizable_multi_window) = 1"

echo ""
echo "== シナリオAD: バックグラウンドプロセスのANRダイアログ表示 =="
expect_contains "AD: clean はANRダイアログ表示が無効" "$OUT_A" "バックグラウンドプロセスのANRダイアログ表示 (anr_show_background) = 0"
expect_contains "AD: rooted はANRダイアログ表示の有効を検出" "$OUT_B" "バックグラウンドプロセスのANRダイアログ表示 (anr_show_background) = 1"

echo ""
echo "== シナリオAE: ディスプレイカットアウト／通知チャンネル警告 =="
expect_contains "AE: clean はカットアウトエミュレーションが無効" "$OUT_A" "ディスプレイカットアウトのエミュレーション (emulate_display_cutout) = 0"
expect_contains "AE: rooted はカットアウトエミュレーションの有効を検出" "$OUT_B" "ディスプレイカットアウトのエミュレーション (emulate_display_cutout) = 1"
expect_contains "AE: clean は通知チャンネル警告が無効" "$OUT_A" "通知チャンネル警告の表示 (show_notification_channel_warnings) = 0"
expect_contains "AE: rooted は通知チャンネル警告の有効を検出" "$OUT_B" "通知チャンネル警告の表示 (show_notification_channel_warnings) = 1"

echo ""
echo "== シナリオAF: 強制ディスプレイサイズ／ディスプレイ拡大縮小の強制 =="
expect_contains "AF: clean は強制ディスプレイサイズが未設定" "$OUT_A" "強制ディスプレイサイズ (display_size_forced) は設定されていません"
expect_contains "AF: rooted は強制ディスプレイサイズを検出" "$OUT_B" "強制ディスプレイサイズ (display_size_forced) = 1080,1920"
expect_contains "AF: clean はディスプレイ拡大縮小の強制が無効" "$OUT_A" "ディスプレイ拡大縮小の強制 (display_scaling_force) = 0"
expect_contains "AF: rooted はディスプレイ拡大縮小の強制を検出" "$OUT_B" "ディスプレイ拡大縮小の強制 (display_scaling_force) = 1"

echo ""
echo "== シナリオAG: Wi-Fiスキャン／BLEスキャンを常に許可 =="
expect_contains "AG: clean はWi-Fiスキャンを常に許可が無効" "$OUT_A" "Wi-Fiスキャンを常に許可 (wifi_scan_always_enabled) = 0"
expect_contains "AG: rooted はWi-Fiスキャンを常に許可を検出" "$OUT_B" "Wi-Fiスキャンを常に許可 (wifi_scan_always_enabled) = 1"
expect_contains "AG: clean はBLEスキャンを常に許可が無効" "$OUT_A" "BLEスキャンを常に許可 (ble_scan_always_enabled) = 0"
expect_contains "AG: rooted はBLEスキャンを常に許可を検出" "$OUT_B" "BLEスキャンを常に許可 (ble_scan_always_enabled) = 1"

echo ""
echo "== シナリオAH: シアターモード／Wi-Fiディスプレイ =="
expect_contains "AH: clean はシアターモードが無効" "$OUT_A" "シアターモード (theater_mode_on) = 0"
expect_contains "AH: rooted はシアターモードを検出" "$OUT_B" "シアターモード (theater_mode_on) = 1"
expect_contains "AH: clean はWi-Fiディスプレイが無効" "$OUT_A" "Wi-Fiディスプレイ (wifi_display_on) = 0"
expect_contains "AH: rooted はWi-Fiディスプレイを検出" "$OUT_B" "Wi-Fiディスプレイ (wifi_display_on) = 1"

echo ""
echo "== シナリオAI: ウィンドウ影のコンポジター描画／RTLレイアウトの強制 =="
expect_contains "AI: clean はウィンドウ影のコンポジター描画が無効" "$OUT_A" "ウィンドウ影のコンポジター描画 (render_shadows_in_compositor) = 0"
expect_contains "AI: rooted はウィンドウ影のコンポジター描画を検出" "$OUT_B" "ウィンドウ影のコンポジター描画 (render_shadows_in_compositor) = 1"
expect_contains "AI: clean はRTLレイアウトの強制が無効" "$OUT_A" "RTLレイアウトの強制 (debug.force_rtl) = 0"
expect_contains "AI: rooted はRTLレイアウトの強制を検出" "$OUT_B" "RTLレイアウトの強制 (debug.force_rtl) = 1"

echo ""
echo "== シナリオAJ: サイレントモード／バッテリーセーバー =="
expect_contains "AJ: clean はサイレントモードが無効" "$OUT_A" "サイレントモード (zen_mode) = 0"
expect_contains "AJ: rooted はサイレントモードを検出" "$OUT_B" "サイレントモード (zen_mode) = 1"
expect_contains "AJ: clean はバッテリーセーバーが無効" "$OUT_A" "バッテリーセーバー (low_power) = 0"
expect_contains "AJ: rooted はバッテリーセーバーを検出" "$OUT_B" "バッテリーセーバー (low_power) = 1"

echo ""
echo "== シナリオAK: 機内モード／データローミング =="
expect_contains "AK: clean は機内モードが無効" "$OUT_A" "機内モード (airplane_mode_on) = 0"
expect_contains "AK: rooted は機内モードを検出" "$OUT_B" "機内モード (airplane_mode_on) = 1"
expect_contains "AK: clean はデータローミングが無効" "$OUT_A" "データローミング (data_roaming) = 0"
expect_contains "AK: rooted はデータローミングを検出" "$OUT_B" "データローミング (data_roaming) = 1"

echo ""
echo "== シナリオAL: 日時の自動設定／タイムゾーンの自動設定 =="
expect_contains "AL: clean は日時の自動設定が有効" "$OUT_A" "日時の自動設定 (auto_time) = 1"
expect_contains "AL: rooted は日時の自動設定が手動" "$OUT_B" "日時の自動設定 (auto_time) = 0"
expect_contains "AL: clean はタイムゾーンの自動設定が有効" "$OUT_A" "タイムゾーンの自動設定 (auto_time_zone) = 1"
expect_contains "AL: rooted はタイムゾーンの自動設定が手動" "$OUT_B" "タイムゾーンの自動設定 (auto_time_zone) = 0"

echo ""
echo "== シナリオAM: Bluetooth／Wi-Fi =="
expect_contains "AM: clean はBluetoothが無効" "$OUT_A" "Bluetooth (bluetooth_on) = 0"
expect_contains "AM: rooted はBluetoothが有効" "$OUT_B" "Bluetooth (bluetooth_on) = 1"
expect_contains "AM: clean はWi-Fiが無効" "$OUT_A" "Wi-Fi (wifi_on) = 0"
expect_contains "AM: rooted はWi-Fiが有効" "$OUT_B" "Wi-Fi (wifi_on) = 1"

echo ""
echo "== シナリオAN: グローバルHTTPプロキシ／キャプティブポータル検出 =="
expect_contains "AN: clean はプロキシ未設定" "$OUT_A" "グローバルHTTPプロキシ (http_proxy) は設定されていません"
expect_contains "AN: rooted はプロキシを検出" "$OUT_B" "グローバルHTTPプロキシ (http_proxy) = 192.0.2.10:8080"
expect_contains "AN: clean はキャプティブポータル検出が標準" "$OUT_A" "キャプティブポータル検出 (captive_portal_mode) = 1"
expect_contains "AN: rooted はキャプティブポータル検出の変更を検出" "$OUT_B" "キャプティブポータル検出 (captive_portal_mode) = 0"

echo ""
echo "== シナリオAO: モバイルデータ／ヘッドアップ通知 =="
expect_contains "AO: clean はモバイルデータ許可" "$OUT_A" "モバイルデータ (mobile_data) = 1"
expect_contains "AO: rooted はモバイルデータ無効化を検出" "$OUT_B" "モバイルデータ (mobile_data) = 0"
expect_contains "AO: clean はヘッドアップ通知が有効" "$OUT_A" "ヘッドアップ通知 (heads_up_notifications_enabled) = 1"
expect_contains "AO: rooted はヘッドアップ通知の無効化を検出" "$OUT_B" "ヘッドアップ通知 (heads_up_notifications_enabled) = 0"

echo ""
echo "== シナリオAP: インストール場所の選択／デフォルトのインストール場所 =="
expect_contains "AP: clean はインストール場所の選択が無効" "$OUT_A" "インストール場所の選択 (set_install_location) = 0"
expect_contains "AP: rooted はインストール場所の選択を検出" "$OUT_B" "インストール場所の選択 (set_install_location) = 1"
expect_contains "AP: clean はデフォルトのインストール場所が自動" "$OUT_A" "デフォルトのインストール場所 (default_install_location) = 0"
expect_contains "AP: rooted はデフォルトのインストール場所の固定を検出" "$OUT_B" "デフォルトのインストール場所 (default_install_location) = 2"

echo ""
echo "== シナリオAQ: Wi-Fiディスプレイ認証モード／Wi-Fi接続時のMACランダム化 =="
expect_contains "AQ: clean はWi-Fiディスプレイ認証モードが無効" "$OUT_A" "Wi-Fiディスプレイ認証モード (wifi_display_certification_on) = 0"
expect_contains "AQ: rooted はWi-Fiディスプレイ認証モードを検出" "$OUT_B" "Wi-Fiディスプレイ認証モード (wifi_display_certification_on) = 1"
expect_contains "AQ: clean はWi-Fi接続時のMACランダム化が無効" "$OUT_A" "Wi-Fi接続時のMACランダム化 (wifi_connected_mac_randomization_enabled) = 0"
expect_contains "AQ: rooted はWi-Fi接続時のMACランダム化を検出" "$OUT_B" "Wi-Fi接続時のMACランダム化 (wifi_connected_mac_randomization_enabled) = 1"

echo ""
echo "== シナリオAR: ARTデバッグ可能アプリの検証／初回クラッシュダイアログ =="
expect_contains "AR: clean はARTデバッグ可能アプリの検証が無効" "$OUT_A" "ARTデバッグ可能アプリの検証 (art_verifier_verify_debuggable) = 0"
expect_contains "AR: rooted はARTデバッグ可能アプリの検証を検出" "$OUT_B" "ARTデバッグ可能アプリの検証 (art_verifier_verify_debuggable) = 1"
expect_contains "AR: clean は初回クラッシュダイアログが無効" "$OUT_A" "初回クラッシュダイアログ (show_first_crash_dialog) = 0"
expect_contains "AR: rooted は初回クラッシュダイアログを検出" "$OUT_B" "初回クラッシュダイアログ (show_first_crash_dialog) = 1"

echo ""
echo "== シナリオAS: ウィンドウブラーの無効化／アプリエラーの報告送信 =="
expect_contains "AS: clean はウィンドウブラーの無効化が無効" "$OUT_A" "ウィンドウブラーの無効化 (disable_window_blurs) = 0"
expect_contains "AS: rooted はウィンドウブラーの無効化を検出" "$OUT_B" "ウィンドウブラーの無効化 (disable_window_blurs) = 1"
expect_contains "AS: clean はアプリエラーの報告送信が無効" "$OUT_A" "アプリエラーの報告送信 (send_action_app_error) = 0"
expect_contains "AS: rooted はアプリエラーの報告送信を検出" "$OUT_B" "アプリエラーの報告送信 (send_action_app_error) = 1"

echo ""
echo "== シナリオAT: エラーダイアログの非表示／バック操作のプレビューアニメーション =="
expect_contains "AT: clean はエラーダイアログの非表示が無効" "$OUT_A" "エラーダイアログの非表示 (hide_error_dialogs) = 0"
expect_contains "AT: rooted はエラーダイアログの非表示を検出" "$OUT_B" "エラーダイアログの非表示 (hide_error_dialogs) = 1"
expect_contains "AT: clean はバック操作のプレビューアニメーションが無効" "$OUT_A" "バック操作のプレビューアニメーション (enable_back_animation) = 0"
expect_contains "AT: rooted はバック操作のプレビューアニメーションを検出" "$OUT_B" "バック操作のプレビューアニメーション (enable_back_animation) = 1"

echo ""
echo "== シナリオAU: Wi-Fiスキャンのスロットリング／クラッシュダイアログの再起動オプション =="
expect_contains "AU: clean はWi-Fiスキャンのスロットリングが無効" "$OUT_A" "Wi-Fiスキャンのスロットリング (wifi_scan_throttle_enabled) = 0"
expect_contains "AU: rooted はWi-Fiスキャンのスロットリングを検出" "$OUT_B" "Wi-Fiスキャンのスロットリング (wifi_scan_throttle_enabled) = 1"
expect_contains "AU: clean はクラッシュダイアログの再起動オプションが無効" "$OUT_A" "クラッシュダイアログの再起動オプション (show_restart_in_crash_dialog) = 0"
expect_contains "AU: rooted はクラッシュダイアログの再起動オプションを検出" "$OUT_B" "クラッシュダイアログの再起動オプション (show_restart_in_crash_dialog) = 1"

echo ""
echo "== シナリオAV: アダプティブ接続／アシストGPS =="
expect_contains "AV: clean はアダプティブ接続が無効" "$OUT_A" "アダプティブ接続 (adaptive_connectivity_enabled) = 0"
expect_contains "AV: rooted はアダプティブ接続を検出" "$OUT_B" "アダプティブ接続 (adaptive_connectivity_enabled) = 1"
expect_contains "AV: clean はアシストGPSが無効" "$OUT_A" "アシストGPS (assisted_gps_enabled) = 0"
expect_contains "AV: rooted はアシストGPSを検出" "$OUT_B" "アシストGPS (assisted_gps_enabled) = 1"

echo ""
echo "== シナリオAW: 衛星モード／ロック画面からのユーザー追加 =="
expect_contains "AW: clean は衛星モードが無効" "$OUT_A" "衛星モード (satellite_mode_enabled) = 0"
expect_contains "AW: rooted は衛星モードを検出" "$OUT_B" "衛星モード (satellite_mode_enabled) = 1"
expect_contains "AW: clean はロック画面からのユーザー追加が不許可" "$OUT_A" "ロック画面からのユーザー追加 (add_users_when_locked) = 0"
expect_contains "AW: rooted はロック画面からのユーザー追加を検出" "$OUT_B" "ロック画面からのユーザー追加 (add_users_when_locked) = 1"

echo ""
echo "== シナリオAX: ADBセッションの失効時切断／ビュー属性の保存を許可されたアプリ =="
expect_contains "AX: clean はADBセッションの失効時切断が無効" "$OUT_A" "ADBセッションの失効時切断 (adb_disconnect_sessions_on_revoke) = 0"
expect_contains "AX: rooted はADBセッションの失効時切断を検出" "$OUT_B" "ADBセッションの失効時切断 (adb_disconnect_sessions_on_revoke) = 1"
expect_contains "AX: clean はビュー属性の保存を許可されたアプリが未設定" "$OUT_A" "ビュー属性の保存を許可されたアプリ (debug_view_attributes_application_package) は設定されていません"
expect_contains "AX: rooted はビュー属性の保存を許可されたアプリを検出" "$OUT_B" "ビュー属性の保存を許可されたアプリ (debug_view_attributes_application_package) = com.example.viewattr"

echo ""
echo "== シナリオAY: USBマスストレージ／テザリングのDUN APN必須 =="
expect_contains "AY: clean はUSBマスストレージが無効" "$OUT_A" "USBマスストレージ (usb_mass_storage_enabled) = 0"
expect_contains "AY: rooted はUSBマスストレージを検出" "$OUT_B" "USBマスストレージ (usb_mass_storage_enabled) = 1"
expect_contains "AY: clean はテザリングのDUN APN必須が無効" "$OUT_A" "テザリングのDUN APN必須 (tether_dun_required) = 0"
expect_contains "AY: rooted はテザリングのDUN APN必須を検出" "$OUT_B" "テザリングのDUN APN必須 (tether_dun_required) = 1"

echo ""
echo "== シナリオAZ: Wi-Fiウェイクアップ／不良Wi-Fiの回避 =="
expect_contains "AZ: clean はWi-Fiウェイクアップが無効" "$OUT_A" "Wi-Fiウェイクアップ (wifi_wakeup_enabled) = 0"
expect_contains "AZ: rooted はWi-Fiウェイクアップを検出" "$OUT_B" "Wi-Fiウェイクアップ (wifi_wakeup_enabled) = 1"
expect_contains "AZ: clean は不良Wi-Fiの回避が無効" "$OUT_A" "不良Wi-Fiの回避 (network_avoid_bad_wifi) = 0"
expect_contains "AZ: rooted は不良Wi-Fiの回避を検出" "$OUT_B" "不良Wi-Fiの回避 (network_avoid_bad_wifi) = 1"

echo ""
echo "== シナリオBA: オープンネットワークの通知／キャプティブポータルのHTTPS検証 =="
expect_contains "BA: clean はオープンネットワークの通知が無効" "$OUT_A" "オープンネットワークの通知 (wifi_networks_available_notification_on) = 0"
expect_contains "BA: rooted はオープンネットワークの通知を検出" "$OUT_B" "オープンネットワークの通知 (wifi_networks_available_notification_on) = 1"
expect_contains "BA: clean はキャプティブポータルのHTTPS検証が有効" "$OUT_A" "キャプティブポータルのHTTPS検証 (captive_portal_use_https) = 1"
expect_contains "BA: rooted はキャプティブポータルのHTTPS検証の無効化を検出" "$OUT_B" "キャプティブポータルのHTTPS検証 (captive_portal_use_https) = 0"

echo ""
echo "== シナリオBB: キャプティブポータルのHTTP検証URL／Wi-Fiスリープポリシー =="
expect_contains "BB: clean はキャプティブポータルのHTTP検証URLが未設定" "$OUT_A" "キャプティブポータルのHTTP検証URL (captive_portal_http_url) は設定されていません"
expect_contains "BB: rooted はキャプティブポータルのHTTP検証URLの指定を検出" "$OUT_B" "キャプティブポータルのHTTP検証URL (captive_portal_http_url) = http://connectivitycheck.example.com/generate_204"
expect_contains "BB: clean はWi-Fiスリープポリシーが標準" "$OUT_A" "Wi-Fiスリープポリシー (wifi_sleep_policy) = 0"
expect_contains "BB: rooted はWi-Fiスリープポリシーのスリープなしを検出" "$OUT_B" "Wi-Fiスリープポリシー (wifi_sleep_policy) = 2"

echo ""
echo "== シナリオBC: キャプティブポータルのHTTPS検証URL／ネットワークの推奨 =="
expect_contains "BC: clean はキャプティブポータルのHTTPS検証URLが未設定" "$OUT_A" "キャプティブポータルのHTTPS検証URL (captive_portal_https_url) は設定されていません"
expect_contains "BC: rooted はキャプティブポータルのHTTPS検証URLの指定を検出" "$OUT_B" "キャプティブポータルのHTTPS検証URL (captive_portal_https_url) = https://connectivitycheck.example.com/generate_204"
expect_contains "BC: clean はネットワークの推奨が無効" "$OUT_A" "ネットワークの推奨 (network_recommendations_enabled) = 0"
expect_contains "BC: rooted はネットワークの推奨の有効を検出" "$OUT_B" "ネットワークの推奨 (network_recommendations_enabled) = 1"

echo ""
echo "== シナリオBD: キャプティブポータルのフォールバックURL／Wi-FiのDHCPリトライ上限 =="
expect_contains "BD: clean はキャプティブポータルのフォールバックURLが未設定" "$OUT_A" "キャプティブポータルのフォールバックURL (captive_portal_fallback_url) は設定されていません"
expect_contains "BD: rooted はキャプティブポータルのフォールバックURLの指定を検出" "$OUT_B" "キャプティブポータルのフォールバックURL (captive_portal_fallback_url) = http://fallback.example.com/generate_204"
expect_contains "BD: clean はWi-FiのDHCPリトライ上限が未取得" "$OUT_A" "Wi-FiのDHCPリトライ上限 (wifi_max_dhcp_retry_count): 値が取得できませんでした"
expect_contains "BD: rooted はWi-FiのDHCPリトライ上限の明示設定を検出" "$OUT_B" "Wi-FiのDHCPリトライ上限 (wifi_max_dhcp_retry_count) = 9"

echo ""
echo "== シナリオBE: Wi-Fiの国コード／Wi-Fiの周波数帯 =="
expect_contains "BE: clean はWi-Fiの国コードが未設定" "$OUT_A" "Wi-Fiの国コード (wifi_country_code) は設定されていません"
expect_contains "BE: rooted はWi-Fiの国コードの指定を検出" "$OUT_B" "Wi-Fiの国コード (wifi_country_code) = JP"
expect_contains "BE: clean はWi-Fiの周波数帯が未取得" "$OUT_A" "Wi-Fiの周波数帯 (wifi_frequency_band): 値が取得できませんでした"
expect_contains "BE: rooted はWi-Fiの周波数帯の明示設定を検出" "$OUT_B" "Wi-Fiの周波数帯 (wifi_frequency_band) = 1"

echo ""
echo "== シナリオBF: Wi-Fiウォッチドッグ／Wi-Fi不良ネットワークテスト =="
expect_contains "BF: clean はWi-Fiウォッチドッグが無効" "$OUT_A" "Wi-Fiウォッチドッグ (wifi_watchdog_on) = 0"
expect_contains "BF: rooted はWi-Fiウォッチドッグの有効を検出" "$OUT_B" "Wi-Fiウォッチドッグ (wifi_watchdog_on) = 1"
expect_contains "BF: clean はWi-Fi不良ネットワークテストが有効" "$OUT_A" "Wi-Fi不良ネットワークテスト (wifi_watchdog_poor_network_test_enabled) = 1"
expect_contains "BF: rooted はWi-Fi不良ネットワークテストの無効化を検出" "$OUT_B" "Wi-Fi不良ネットワークテスト (wifi_watchdog_poor_network_test_enabled) = 0"

echo ""
echo "== シナリオBG: ネットワークスコアUI／テザリング旧DHCPサーバー =="
expect_contains "BG: clean はネットワークスコアUIが無効" "$OUT_A" "ネットワークスコアのUI表示 (network_scoring_ui_enabled) = 0"
expect_contains "BG: rooted はネットワークスコアUIの有効を検出" "$OUT_B" "ネットワークスコアのUI表示 (network_scoring_ui_enabled) = 1"
expect_contains "BG: clean はテザリング旧DHCPサーバーが無効" "$OUT_A" "テザリングの旧DHCPサーバー (tether_enable_legacy_dhcp_server) = 0"
expect_contains "BG: rooted はテザリング旧DHCPサーバーの有効を検出" "$OUT_B" "テザリングの旧DHCPサーバー (tether_enable_legacy_dhcp_server) = 1"

echo ""
echo "== シナリオBH: MHL入力切替／MHL接続時充電 =="
expect_contains "BH: clean はMHL入力切替が無効" "$OUT_A" "MHL入力の自動切替 (mhl_input_switching_enabled) = 0"
expect_contains "BH: rooted はMHL入力切替の有効を検出" "$OUT_B" "MHL入力の自動切替 (mhl_input_switching_enabled) = 1"
expect_contains "BH: clean はMHL接続時充電が無効" "$OUT_A" "MHL接続時の充電 (mhl_power_charge_enabled) = 0"
expect_contains "BH: rooted はMHL接続時充電の有効を検出" "$OUT_B" "MHL接続時の充電 (mhl_power_charge_enabled) = 1"

echo ""
echo "== シナリオBI: 通話の自動リトライ／緊急アフォーダンス =="
expect_contains "BI: clean は通話の自動リトライが無効" "$OUT_A" "通話の自動リトライ (call_auto_retry) = 0"
expect_contains "BI: rooted は通話の自動リトライの有効を検出" "$OUT_B" "通話の自動リトライ (call_auto_retry) = 1"
expect_contains "BI: clean は緊急アフォーダンスが不要" "$OUT_A" "緊急アフォーダンスの必要状態 (emergency_affordance_needed) = 0"
expect_contains "BI: rooted は緊急アフォーダンスの必要状態を検出" "$OUT_B" "緊急アフォーダンスの必要状態 (emergency_affordance_needed) = 1"

echo ""
echo "== シナリオBJ: 機内モードで無効化する無線／再有効化できる無線 =="
expect_contains "BJ: clean は機内モードで無効化する無線が未設定" "$OUT_A" "機内モードで無効化する無線 (airplane_mode_radios) は設定されていません"
expect_contains "BJ: rooted は機内モードで無効化する無線を検出" "$OUT_B" "機内モードで無効化する無線 (airplane_mode_radios) = cell,bluetooth,wifi"
expect_contains "BJ: clean は機内モードで再有効化できる無線が未設定" "$OUT_A" "機内モードで再有効化できる無線 (airplane_mode_toggleable_radios) は設定されていません"
expect_contains "BJ: rooted は機内モードで再有効化できる無線を検出" "$OUT_B" "機内モードで再有効化できる無線 (airplane_mode_toggleable_radios) = wifi,bluetooth"

echo ""
echo "== シナリオBK: 衛星モードで無効化する無線／Bluetooth相互運用回避リスト =="
expect_contains "BK: clean は衛星モードで無効化する無線が未設定" "$OUT_A" "衛星モードで無効化する無線 (satellite_mode_radios) は設定されていません"
expect_contains "BK: rooted は衛星モードで無効化する無線を検出" "$OUT_B" "衛星モードで無効化する無線 (satellite_mode_radios) = bluetooth,wifi,cell,nfc"
expect_contains "BK: clean はBluetooth相互運用回避リストが未設定" "$OUT_A" "Bluetooth相互運用回避リスト (bluetooth_interoperability_list) は設定されていません"
expect_contains "BK: rooted はBluetooth相互運用回避リストを検出" "$OUT_B" "Bluetooth相互運用回避リスト (bluetooth_interoperability_list) = 00:11:22,0"

echo ""
echo "== シナリオBL: 着信音のランピング／ネットワークウォッチリスト =="
expect_contains "BL: clean は着信音のランピングが無効" "$OUT_A" "着信音のランピング (apply_ramping_ringer) = 0"
expect_contains "BL: rooted は着信音のランピングを検出" "$OUT_B" "着信音のランピング (apply_ramping_ringer) = 1"
expect_contains "BL: clean はネットワークウォッチリストが無効" "$OUT_A" "ネットワークウォッチリスト (network_watchlist_enabled) = 0"
expect_contains "BL: rooted はネットワークウォッチリストを検出" "$OUT_B" "ネットワークウォッチリスト (network_watchlist_enabled) = 1"

echo ""
echo "== シナリオBM: ドック音／電源音 =="
expect_contains "BM: clean はドック音が無効" "$OUT_A" "ドック音 (dock_sounds_enabled) = 0"
expect_contains "BM: rooted はドック音を検出" "$OUT_B" "ドック音 (dock_sounds_enabled) = 1"
expect_contains "BM: clean は電源音が無効" "$OUT_A" "電源音 (power_sounds_enabled) = 0"
expect_contains "BM: rooted は電源音を検出" "$OUT_B" "電源音 (power_sounds_enabled) = 1"

echo ""
echo "== シナリオBN: ドック音（アクセシビリティ時）／充電音 =="
expect_contains "BN: clean はドック音（アクセシビリティ時）が無効" "$OUT_A" "ドック音（アクセシビリティ時） (dock_sounds_enabled_when_accessbility) = 0"
expect_contains "BN: rooted はドック音（アクセシビリティ時）を検出" "$OUT_B" "ドック音（アクセシビリティ時） (dock_sounds_enabled_when_accessbility) = 1"
expect_contains "BN: clean は充電音が無効" "$OUT_A" "充電音 (charging_sounds_enabled) = 0"
expect_contains "BN: rooted は充電音を検出" "$OUT_B" "充電音 (charging_sounds_enabled) = 1"

echo ""
echo "== シナリオBO: 充電バイブレーション／ドック音声メディア出力 =="
expect_contains "BO: clean は充電バイブレーションが無効" "$OUT_A" "充電バイブレーション (charging_vibration_enabled) = 0"
expect_contains "BO: rooted は充電バイブレーションを検出" "$OUT_B" "充電バイブレーション (charging_vibration_enabled) = 1"
expect_contains "BO: clean はドック音声メディア出力が無効" "$OUT_A" "ドック音声メディア出力 (dock_audio_media_enabled) = 0"
expect_contains "BO: rooted はドック音声メディア出力を検出" "$OUT_B" "ドック音声メディア出力 (dock_audio_media_enabled) = 1"

echo ""
echo "== シナリオBP: ネットワーク統計／ユーザーの切り替え =="
expect_contains "BP: clean はネットワーク統計が無効" "$OUT_A" "ネットワーク統計 (netstats_enabled) = 0"
expect_contains "BP: rooted はネットワーク統計を検出" "$OUT_B" "ネットワーク統計 (netstats_enabled) = 1"
expect_contains "BP: clean はユーザーの切り替えが無効" "$OUT_A" "ユーザーの切り替え (user_switcher_enabled) = 0"
expect_contains "BP: rooted はユーザーの切り替えを検出" "$OUT_B" "ユーザーの切り替え (user_switcher_enabled) = 1"

echo ""
echo "== シナリオBQ: ネットワーク統計サンプリング／ネットワーク統計の拡張 =="
expect_contains "BQ: clean はネットワーク統計サンプリングが無効" "$OUT_A" "ネットワーク統計サンプリング (netstats_sample_enabled) = 0"
expect_contains "BQ: rooted はネットワーク統計サンプリングを検出" "$OUT_B" "ネットワーク統計サンプリング (netstats_sample_enabled) = 1"
expect_contains "BQ: clean はネットワーク統計の拡張が無効" "$OUT_A" "ネットワーク統計の拡張 (netstats_augment_enabled) = 0"
expect_contains "BQ: rooted はネットワーク統計の拡張を検出" "$OUT_B" "ネットワーク統計の拡張 (netstats_augment_enabled) = 1"

echo ""
echo "== シナリオBR: ネットワーク統計のサブタイプ統合／ネットワーク統計のポーリング間隔 =="
expect_contains "BR: clean はネットワーク統計のサブタイプ統合が無効" "$OUT_A" "ネットワーク統計のサブタイプ統合 (netstats_combine_subtype_enabled) = 0"
expect_contains "BR: rooted はネットワーク統計のサブタイプ統合を検出" "$OUT_B" "ネットワーク統計のサブタイプ統合 (netstats_combine_subtype_enabled) = 1"
expect_contains "BR: clean はネットワーク統計のポーリング間隔が未取得" "$OUT_A" "ネットワーク統計のポーリング間隔 (netstats_poll_interval): 値が取得できませんでした"
expect_contains "BR: rooted はネットワーク統計のポーリング間隔を検出" "$OUT_B" "ネットワーク統計のポーリング間隔 (netstats_poll_interval) = 3600000"

echo ""
echo "== シナリオBS: ネットワーク統計の時刻キャッシュ最大保持期間／ネットワーク統計のグローバルアラートバイト数 =="
expect_contains "BS: clean はネットワーク統計の時刻キャッシュ最大保持期間が未取得" "$OUT_A" "ネットワーク統計の時刻キャッシュ最大保持期間 (netstats_time_cache_max_age): 値が取得できませんでした"
expect_contains "BS: rooted はネットワーク統計の時刻キャッシュ最大保持期間を検出" "$OUT_B" "ネットワーク統計の時刻キャッシュ最大保持期間 (netstats_time_cache_max_age) = 43200000"
expect_contains "BS: clean はネットワーク統計のグローバルアラートバイト数が未取得" "$OUT_A" "ネットワーク統計のグローバルアラートバイト数 (netstats_global_alert_bytes): 値が取得できませんでした"
expect_contains "BS: rooted はネットワーク統計のグローバルアラートバイト数を検出" "$OUT_B" "ネットワーク統計のグローバルアラートバイト数 (netstats_global_alert_bytes) = 2097152"

echo ""
echo "== シナリオBT: ネットワーク統計のデバイス別バケット期間／ネットワーク統計のデバイス別永続化バイト数 =="
expect_contains "BT: clean はネットワーク統計のデバイス別バケット期間が未取得" "$OUT_A" "ネットワーク統計のデバイス別バケット期間 (netstats_dev_bucket_duration): 値が取得できませんでした"
expect_contains "BT: rooted はネットワーク統計のデバイス別バケット期間を検出" "$OUT_B" "ネットワーク統計のデバイス別バケット期間 (netstats_dev_bucket_duration) = 7200000"
expect_contains "BT: clean はネットワーク統計のデバイス別永続化バイト数が未取得" "$OUT_A" "ネットワーク統計のデバイス別永続化バイト数 (netstats_dev_persist_bytes): 値が取得できませんでした"
expect_contains "BT: rooted はネットワーク統計のデバイス別永続化バイト数を検出" "$OUT_B" "ネットワーク統計のデバイス別永続化バイト数 (netstats_dev_persist_bytes) = 4194304"

echo ""
echo "== シナリオBU: ネットワーク統計のUID別バケット期間／ネットワーク統計のUID別永続化バイト数 =="
expect_contains "BU: clean はネットワーク統計のUID別バケット期間が未取得" "$OUT_A" "ネットワーク統計のUID別バケット期間 (netstats_uid_bucket_duration): 値が取得できませんでした"
expect_contains "BU: rooted はネットワーク統計のUID別バケット期間を検出" "$OUT_B" "ネットワーク統計のUID別バケット期間 (netstats_uid_bucket_duration) = 3600000"
expect_contains "BU: clean はネットワーク統計のUID別永続化バイト数が未取得" "$OUT_A" "ネットワーク統計のUID別永続化バイト数 (netstats_uid_persist_bytes): 値が取得できませんでした"
expect_contains "BU: rooted はネットワーク統計のUID別永続化バイト数を検出" "$OUT_B" "ネットワーク統計のUID別永続化バイト数 (netstats_uid_persist_bytes) = 8388608"

echo ""
echo "== シナリオBV: ネットワーク統計のUIDタグ別バケット期間／ネットワーク統計のUIDタグ別永続化バイト数 =="
expect_contains "BV: clean はネットワーク統計のUIDタグ別バケット期間が未取得" "$OUT_A" "ネットワーク統計のUIDタグ別バケット期間 (netstats_uid_tag_bucket_duration): 値が取得できませんでした"
expect_contains "BV: rooted はネットワーク統計のUIDタグ別バケット期間を検出" "$OUT_B" "ネットワーク統計のUIDタグ別バケット期間 (netstats_uid_tag_bucket_duration) = 7200000"
expect_contains "BV: clean はネットワーク統計のUIDタグ別永続化バイト数が未取得" "$OUT_A" "ネットワーク統計のUIDタグ別永続化バイト数 (netstats_uid_tag_persist_bytes): 値が取得できませんでした"
expect_contains "BV: rooted はネットワーク統計のUIDタグ別永続化バイト数を検出" "$OUT_B" "ネットワーク統計のUIDタグ別永続化バイト数 (netstats_uid_tag_persist_bytes) = 16777216"

echo ""
echo "== シナリオBW: ネットワーク統計のデバイス別ローテーション期間／ネットワーク統計のデバイス別削除期間 =="
expect_contains "BW: clean はネットワーク統計のデバイス別ローテーション期間が未取得" "$OUT_A" "ネットワーク統計のデバイス別ローテーション期間 (netstats_dev_rotate_age): 値が取得できませんでした"
expect_contains "BW: rooted はネットワーク統計のデバイス別ローテーション期間を検出" "$OUT_B" "ネットワーク統計のデバイス別ローテーション期間 (netstats_dev_rotate_age) = 2592000000"
expect_contains "BW: clean はネットワーク統計のデバイス別削除期間が未取得" "$OUT_A" "ネットワーク統計のデバイス別削除期間 (netstats_dev_delete_age): 値が取得できませんでした"
expect_contains "BW: rooted はネットワーク統計のデバイス別削除期間を検出" "$OUT_B" "ネットワーク統計のデバイス別削除期間 (netstats_dev_delete_age) = 7776000000"

echo ""
echo "== シナリオBX: ネットワーク統計のUID別ローテーション期間／ネットワーク統計のUID別削除期間 =="
expect_contains "BX: clean はネットワーク統計のUID別ローテーション期間が未取得" "$OUT_A" "ネットワーク統計のUID別ローテーション期間 (netstats_uid_rotate_age): 値が取得できませんでした"
expect_contains "BX: rooted はネットワーク統計のUID別ローテーション期間を検出" "$OUT_B" "ネットワーク統計のUID別ローテーション期間 (netstats_uid_rotate_age) = 1296000000"
expect_contains "BX: clean はネットワーク統計のUID別削除期間が未取得" "$OUT_A" "ネットワーク統計のUID別削除期間 (netstats_uid_delete_age): 値が取得できませんでした"
expect_contains "BX: rooted はネットワーク統計のUID別削除期間を検出" "$OUT_B" "ネットワーク統計のUID別削除期間 (netstats_uid_delete_age) = 3888000000"

echo ""
echo "== シナリオBY: ネットワーク統計のUIDタグ別ローテーション期間／ネットワーク統計のUIDタグ別削除期間 =="
expect_contains "BY: clean はネットワーク統計のUIDタグ別ローテーション期間が未取得" "$OUT_A" "ネットワーク統計のUIDタグ別ローテーション期間 (netstats_uid_tag_rotate_age): 値が取得できませんでした"
expect_contains "BY: rooted はネットワーク統計のUIDタグ別ローテーション期間を検出" "$OUT_B" "ネットワーク統計のUIDタグ別ローテーション期間 (netstats_uid_tag_rotate_age) = 604800000"
expect_contains "BY: clean はネットワーク統計のUIDタグ別削除期間が未取得" "$OUT_A" "ネットワーク統計のUIDタグ別削除期間 (netstats_uid_tag_delete_age): 値が取得できませんでした"
expect_contains "BY: rooted はネットワーク統計のUIDタグ別削除期間を検出" "$OUT_B" "ネットワーク統計のUIDタグ別削除期間 (netstats_uid_tag_delete_age) = 1814400000"

echo ""
echo "== シナリオBZ: ネットワークポリシーのクォータ／ネットワークポリシーのクォータ無制限 =="
expect_contains "BZ: clean はネットワークポリシーのクォータが無効" "$OUT_A" "ネットワークポリシーのクォータ (netpolicy_quota_enabled) = 0"
expect_contains "BZ: rooted はネットワークポリシーのクォータを検出" "$OUT_B" "ネットワークポリシーのクォータ (netpolicy_quota_enabled) = 1"
expect_contains "BZ: clean はネットワークポリシーのクォータ無制限が無効" "$OUT_A" "ネットワークポリシーのクォータ無制限 (netpolicy_quota_unlimited) = 0"
expect_contains "BZ: rooted はネットワークポリシーのクォータ無制限を検出" "$OUT_B" "ネットワークポリシーのクォータ無制限 (netpolicy_quota_unlimited) = 1"

echo ""
echo "== シナリオCA: ネットワークポリシーのクォータ制限／ネットワークポリシーのクォータジョブ比率 =="
expect_contains "CA: clean はネットワークポリシーのクォータ制限が無効" "$OUT_A" "ネットワークポリシーのクォータ制限 (netpolicy_quota_limited) = 0"
expect_contains "CA: rooted はネットワークポリシーのクォータ制限を検出" "$OUT_B" "ネットワークポリシーのクォータ制限 (netpolicy_quota_limited) = 1"
expect_contains "CA: clean はネットワークポリシーのクォータジョブ比率が未取得" "$OUT_A" "ネットワークポリシーのクォータジョブ比率 (netpolicy_quota_frac_jobs): 値が取得できませんでした"
expect_contains "CA: rooted はネットワークポリシーのクォータジョブ比率を検出" "$OUT_B" "ネットワークポリシーのクォータジョブ比率 (netpolicy_quota_frac_jobs) = 0.5"

echo ""
echo "== シナリオCB: ネットワークポリシーのクォータマルチパス比率／ネットワークポリシーのオーバーライド =="
expect_contains "CB: clean はネットワークポリシーのクォータマルチパス比率が未取得" "$OUT_A" "ネットワークポリシーのクォータマルチパス比率 (netpolicy_quota_frac_multipath): 値が取得できませんでした"
expect_contains "CB: rooted はネットワークポリシーのクォータマルチパス比率を検出" "$OUT_B" "ネットワークポリシーのクォータマルチパス比率 (netpolicy_quota_frac_multipath) = 0.5"
expect_contains "CB: clean はネットワークポリシーのオーバーライドが無効" "$OUT_A" "ネットワークポリシーのオーバーライド (netpolicy_override_enabled) = 0"
expect_contains "CB: rooted はネットワークポリシーのオーバーライドを検出" "$OUT_B" "ネットワークポリシーのオーバーライド (netpolicy_override_enabled) = 1"

echo ""
echo "== シナリオCC: キャプティブポータルの検出有効／キャプティブポータルのサーバー =="
expect_contains "CC: clean はキャプティブポータルの検出が有効" "$OUT_A" "キャプティブポータルの検出有効 (captive_portal_detection_enabled) = 1"
expect_contains "CC: rooted はキャプティブポータルの検出無効を検出" "$OUT_B" "キャプティブポータルの検出有効 (captive_portal_detection_enabled) = 0"
expect_contains "CC: clean はキャプティブポータルのサーバーが未設定" "$OUT_A" "キャプティブポータルのサーバー (captive_portal_server) は設定されていません"
expect_contains "CC: rooted はキャプティブポータルのサーバーを検出" "$OUT_B" "キャプティブポータルのサーバー (captive_portal_server) = connectivitycheck.example.com"

echo ""
echo "== シナリオCD: プライベートDNSのモード／プライベートDNSのプロバイダー =="
expect_contains "CD: clean はプライベートDNSが自動" "$OUT_A" "プライベートDNSのモード (private_dns_mode) = opportunistic"
expect_contains "CD: rooted はプライベートDNSのプロバイダー指定を検出" "$OUT_B" "プライベートDNSのモード (private_dns_mode) = hostname"
expect_contains "CD: clean はプライベートDNSのプロバイダーが未設定" "$OUT_A" "プライベートDNSのプロバイダー (private_dns_specifier) は設定されていません"
expect_contains "CD: rooted はプライベートDNSのプロバイダーを検出" "$OUT_B" "プライベートDNSのプロバイダー (private_dns_specifier) = dns.example.com"

echo ""
echo "== シナリオCE: DNSリゾルバの最小サンプル数／DNSリゾルバの最大サンプル数 =="
expect_contains "CE: clean はDNSリゾルバの最小サンプル数が未設定" "$OUT_A" "DNSリゾルバの最小サンプル数 (dns_resolver_min_samples) は設定されていません"
expect_contains "CE: rooted はDNSリゾルバの最小サンプル数を検出" "$OUT_B" "DNSリゾルバの最小サンプル数 (dns_resolver_min_samples) = 8"
expect_contains "CE: clean はDNSリゾルバの最大サンプル数が未設定" "$OUT_A" "DNSリゾルバの最大サンプル数 (dns_resolver_max_samples) は設定されていません"
expect_contains "CE: rooted はDNSリゾルバの最大サンプル数を検出" "$OUT_B" "DNSリゾルバの最大サンプル数 (dns_resolver_max_samples) = 64"

echo ""
echo "== シナリオCF: DNSリゾルバのサンプル有効期間／DNSリゾルバの成功しきい値 =="
expect_contains "CF: clean はDNSリゾルバのサンプル有効期間が未設定" "$OUT_A" "DNSリゾルバのサンプル有効期間 (dns_resolver_sample_validity_seconds) は設定されていません"
expect_contains "CF: rooted はDNSリゾルバのサンプル有効期間を検出" "$OUT_B" "DNSリゾルバのサンプル有効期間 (dns_resolver_sample_validity_seconds) = 1800"
expect_contains "CF: clean はDNSリゾルバの成功しきい値が未設定" "$OUT_A" "DNSリゾルバの成功しきい値 (dns_resolver_success_threshold_percent) は設定されていません"
expect_contains "CF: rooted はDNSリゾルバの成功しきい値を検出" "$OUT_B" "DNSリゾルバの成功しきい値 (dns_resolver_success_threshold_percent) = 75"

echo ""
echo "== シナリオCG: NTPサーバー／NTPタイムアウト =="
expect_contains "CG: clean はNTPサーバーが未設定" "$OUT_A" "NTPサーバー (ntp_server) は設定されていません"
expect_contains "CG: rooted はNTPサーバーを検出" "$OUT_B" "NTPサーバー (ntp_server) = time.example.com"
expect_contains "CG: clean はNTPタイムアウトが未設定" "$OUT_A" "NTPタイムアウト (ntp_timeout) は設定されていません"
expect_contains "CG: rooted はNTPタイムアウトを検出" "$OUT_B" "NTPタイムアウト (ntp_timeout) = 5000"

echo ""
echo "== シナリオCH: OTA自動更新の無効化／16Kページサイズカーネル =="
expect_contains "CH: clean はOTA自動更新の無効化が無効" "$OUT_A" "OTA自動更新の無効化 (ota_disable_automatic_update) = 0"
expect_contains "CH: rooted はOTA自動更新の無効化を検出" "$OUT_B" "OTA自動更新の無効化 (ota_disable_automatic_update) = 1"
expect_contains "CH: clean は16Kページサイズカーネルが無効" "$OUT_A" "16Kページサイズカーネル (enable_16k_pages) = 0"
expect_contains "CH: rooted は16Kページサイズカーネルを検出" "$OUT_B" "16Kページサイズカーネル (enable_16k_pages) = 1"

echo ""
echo "== シナリオCI: ゲスト終了時のゲスト削除／デバイスのプロビジョニング =="
expect_contains "CI: clean はゲスト終了時のゲスト削除が無効" "$OUT_A" "ゲスト終了時のゲスト削除 (remove_guest_on_exit) = 0"
expect_contains "CI: rooted はゲスト終了時のゲスト削除を検出" "$OUT_B" "ゲスト終了時のゲスト削除 (remove_guest_on_exit) = 1"
expect_contains "CI: clean はデバイスのプロビジョニングが完了" "$OUT_A" "デバイスのプロビジョニング (device_provisioned) = 1"
expect_contains "CI: rooted はデバイスのプロビジョニング未完了を検出" "$OUT_B" "デバイスのプロビジョニング (device_provisioned) = 0"

echo ""
echo "== シナリオCJ: ソフトAPのタイムアウト／UWB =="
expect_contains "CJ: clean はソフトAPのタイムアウトが無効" "$OUT_A" "ソフトAPのタイムアウト (soft_ap_timeout_enabled) = 0"
expect_contains "CJ: rooted はソフトAPのタイムアウトを検出" "$OUT_B" "ソフトAPのタイムアウト (soft_ap_timeout_enabled) = 1"
expect_contains "CJ: clean はUWBが無効" "$OUT_A" "UWB (uwb_enabled) = 0"
expect_contains "CJ: rooted はUWBの有効を検出" "$OUT_B" "UWB (uwb_enabled) = 1"

echo ""
echo "== シナリオCK: テザリング対応／起動時のセルラー有効化 =="
expect_contains "CK: clean はテザリング対応が無効" "$OUT_A" "テザリング対応 (tether_supported) = 0"
expect_contains "CK: rooted はテザリング対応を検出" "$OUT_B" "テザリング対応 (tether_supported) = 1"
expect_contains "CK: clean は起動時のセルラー有効化が無効" "$OUT_A" "起動時のセルラー有効化 (enable_cellular_on_boot) = 0"
expect_contains "CK: rooted は起動時のセルラー有効化を検出" "$OUT_B" "起動時のセルラー有効化 (enable_cellular_on_boot) = 1"

echo ""
echo "== シナリオCL: タイムゾーンの明示設定／モーションの削減 =="
expect_contains "CL: clean はタイムゾーンの明示設定が無効" "$OUT_A" "タイムゾーンの明示設定 (auto_time_zone_explicit) = 0"
expect_contains "CL: rooted はタイムゾーンの明示設定を検出" "$OUT_B" "タイムゾーンの明示設定 (auto_time_zone_explicit) = 1"
expect_contains "CL: clean はモーションの削減が無効" "$OUT_A" "モーションの削減 (reduce_motion) = 0"
expect_contains "CL: rooted はモーションの削減を検出" "$OUT_B" "モーションの削減 (reduce_motion) = 1"

echo ""
echo "== シナリオCM: ディスク統計ログ／動的省電力 =="
expect_contains "CM: clean はディスク統計ログが無効" "$OUT_A" "ディスク統計ログ (enable_diskstats_logging) = 0"
expect_contains "CM: rooted はディスク統計ログを検出" "$OUT_B" "ディスク統計ログ (enable_diskstats_logging) = 1"
expect_contains "CM: clean は動的省電力が無効" "$OUT_A" "動的省電力 (dynamic_power_savings_enabled) = 0"
expect_contains "CM: rooted は動的省電力を検出" "$OUT_B" "動的省電力 (dynamic_power_savings_enabled) = 1"

echo ""
echo "== シナリオCN: Wi-Fiの常時要求／fstrimの強制間隔 =="
expect_contains "CN: clean はWi-Fiの常時要求が無効" "$OUT_A" "Wi-Fiの常時要求 (wifi_always_requested) = 0"
expect_contains "CN: rooted はWi-Fiの常時要求を検出" "$OUT_B" "Wi-Fiの常時要求 (wifi_always_requested) = 1"
expect_contains "CN: clean はfstrimの強制間隔が未設定" "$OUT_A" "fstrimの強制間隔 (fstrim_mandatory_interval) は設定されていません"
expect_contains "CN: rooted はfstrimの強制間隔を検出" "$OUT_B" "fstrimの強制間隔 (fstrim_mandatory_interval) = 259200000"

echo ""
echo "== シナリオCO: Wi-Fiの拡張自動接続／Wi-FiネットワークのRSSI表示 =="
expect_contains "CO: clean はWi-Fiの拡張自動接続が無効" "$OUT_A" "Wi-Fiの拡張自動接続 (wifi_enhanced_auto_join) = 0"
expect_contains "CO: rooted はWi-Fiの拡張自動接続を検出" "$OUT_B" "Wi-Fiの拡張自動接続 (wifi_enhanced_auto_join) = 1"
expect_contains "CO: clean はWi-FiネットワークのRSSI表示が無効" "$OUT_A" "Wi-FiネットワークのRSSI表示 (wifi_network_show_rssi) = 0"
expect_contains "CO: rooted はWi-FiネットワークのRSSI表示を検出" "$OUT_B" "Wi-FiネットワークのRSSI表示 (wifi_network_show_rssi) = 1"

echo ""
echo "== シナリオCP: アダプティブ充電／高度な保護モード =="
expect_contains "CP: clean はアダプティブ充電が無効" "$OUT_A" "アダプティブ充電 (adaptive_charging_enabled) = 0"
expect_contains "CP: rooted はアダプティブ充電を検出" "$OUT_B" "アダプティブ充電 (adaptive_charging_enabled) = 1"
expect_contains "CP: clean は高度な保護モードが無効" "$OUT_A" "高度な保護モード (advanced_protection_mode) = 0"
expect_contains "CP: rooted は高度な保護モードを検出" "$OUT_B" "高度な保護モード (advanced_protection_mode) = 1"

echo ""
echo "== シナリオCQ: アプリスタンバイ／アダプティブバッテリー =="
expect_contains "CQ: clean はアプリスタンバイが無効" "$OUT_A" "アプリスタンバイ (app_standby_enabled) = 0"
expect_contains "CQ: rooted はアプリスタンバイを検出" "$OUT_B" "アプリスタンバイ (app_standby_enabled) = 1"
expect_contains "CQ: clean はアダプティブバッテリーが無効" "$OUT_A" "アダプティブバッテリー (adaptive_battery_management_enabled) = 0"
expect_contains "CQ: rooted はアダプティブバッテリーを検出" "$OUT_B" "アダプティブバッテリー (adaptive_battery_management_enabled) = 1"

echo ""
echo "== シナリオCR: アプリの自動制限／小容量バッテリー向け強制アプリスタンバイ =="
expect_contains "CR: clean はアプリの自動制限が無効" "$OUT_A" "アプリの自動制限 (app_auto_restriction_enabled) = 0"
expect_contains "CR: rooted はアプリの自動制限を検出" "$OUT_B" "アプリの自動制限 (app_auto_restriction_enabled) = 1"
expect_contains "CR: clean は小容量バッテリー向け強制アプリスタンバイが無効" "$OUT_A" "小容量バッテリー向け強制アプリスタンバイ (forced_app_standby_for_small_battery_enabled) = 0"
expect_contains "CR: rooted は小容量バッテリー向け強制アプリスタンバイを検出" "$OUT_B" "小容量バッテリー向け強制アプリスタンバイ (forced_app_standby_for_small_battery_enabled) = 1"

echo ""
echo "== シナリオCS: 小容量バッテリー向け不在時無線オフ／不在時タッチオフ =="
expect_contains "CS: clean は不在時無線オフが無効" "$OUT_A" "小容量バッテリー向け不在時無線オフ (user_absent_radios_off_for_small_battery_enabled) = 0"
expect_contains "CS: rooted は不在時無線オフを検出" "$OUT_B" "小容量バッテリー向け不在時無線オフ (user_absent_radios_off_for_small_battery_enabled) = 1"
expect_contains "CS: clean は不在時タッチオフが無効" "$OUT_A" "小容量バッテリー向け不在時タッチオフ (user_absent_touch_off_for_small_battery_enabled) = 0"
expect_contains "CS: rooted は不在時タッチオフを検出" "$OUT_B" "小容量バッテリー向け不在時タッチオフ (user_absent_touch_off_for_small_battery_enabled) = 1"

echo ""
echo "== シナリオCT: 連絡先メタデータ同期／デバイスオーナーのWi-Fi設定ロックダウン =="
expect_contains "CT: clean は連絡先メタデータ同期が無効" "$OUT_A" "連絡先メタデータ同期 (contact_metadata_sync_enabled) = 0"
expect_contains "CT: rooted は連絡先メタデータ同期を検出" "$OUT_B" "連絡先メタデータ同期 (contact_metadata_sync_enabled) = 1"
expect_contains "CT: clean はWi-Fi設定ロックダウンが無効" "$OUT_A" "デバイスオーナーのWi-Fi設定ロックダウン (wifi_device_owner_configs_lockdown) = 0"
expect_contains "CT: rooted はWi-Fi設定ロックダウンを検出" "$OUT_B" "デバイスオーナーのWi-Fi設定ロックダウン (wifi_device_owner_configs_lockdown) = 1"

echo ""
echo "== シナリオCU: SMS送信チェックの最大件数／SMS送信チェックの間隔 =="
expect_contains "CU: clean はSMS送信チェック最大件数が未設定" "$OUT_A" "SMS送信チェックの最大件数 (sms_outgoing_check_max_count) は設定されていません"
expect_contains "CU: rooted はSMS送信チェック最大件数を検出" "$OUT_B" "SMS送信チェックの最大件数 (sms_outgoing_check_max_count) = 10"
expect_contains "CU: clean はSMS送信チェック間隔が未設定" "$OUT_A" "SMS送信チェックの間隔 (sms_outgoing_check_interval_ms) は設定されていません"
expect_contains "CU: rooted はSMS送信チェック間隔を検出" "$OUT_B" "SMS送信チェックの間隔 (sms_outgoing_check_interval_ms) = 900000"

echo ""
echo "== シナリオCV: SMSショートコード確認／SMSショートコード判定ルール =="
expect_contains "CV: clean はSMSショートコード確認が未設定" "$OUT_A" "SMSショートコード確認 (sms_short_code_confirmation) は設定されていません"
expect_contains "CV: rooted はSMSショートコード確認を検出" "$OUT_B" "SMSショートコード確認 (sms_short_code_confirmation) = 1"
expect_contains "CV: clean はSMSショートコード判定ルールが未設定" "$OUT_A" "SMSショートコード判定ルール (sms_short_code_rule) は設定されていません"
expect_contains "CV: rooted はSMSショートコード判定ルールを検出" "$OUT_B" "SMSショートコード判定ルール (sms_short_code_rule) = 2"

echo ""
echo "== シナリオCW: デフォルトDNSサーバー／不良ネットワーク時のデータ回復 =="
expect_contains "CW: clean はデフォルトDNSサーバーが未設定" "$OUT_A" "デフォルトDNSサーバー (default_dns_server) は設定されていません"
expect_contains "CW: rooted はデフォルトDNSサーバーを検出" "$OUT_B" "デフォルトDNSサーバー (default_dns_server) = 8.8.8.8"
expect_contains "CW: clean は不良ネットワーク時のデータ回復が未設定" "$OUT_A" "不良ネットワーク時のデータ回復 (data_stall_recovery_on_bad_network) は設定されていません"
expect_contains "CW: rooted は不良ネットワーク時のデータ回復を検出" "$OUT_B" "不良ネットワーク時のデータ回復 (data_stall_recovery_on_bad_network) = 1"

echo "== シナリオGO: 証明書ピニング更新コンテンツ／メタデータURL =="
expect_contains "GO: clean はコンテンツURLが未設定" "$OUT_A" "証明書ピニング更新コンテンツURL (cert_pin_content_url) は設定されていません"
expect_contains "GO: rooted はコンテンツURLを検出" "$OUT_B" "証明書ピニング更新コンテンツURL (cert_pin_content_url) = https://example.com/certpin/content"
expect_contains "GO: clean はメタデータURLが未設定" "$OUT_A" "証明書ピニング更新メタデータURL (cert_pin_metadata_url) は設定されていません"
expect_contains "GO: rooted はメタデータURLを検出" "$OUT_B" "証明書ピニング更新メタデータURL (cert_pin_metadata_url) = https://example.com/certpin/metadata"

echo "== シナリオGP: タイムゾーン情報更新コンテンツ／メタデータURL =="
expect_contains "GP: clean はコンテンツURLが未設定" "$OUT_A" "タイムゾーン情報更新コンテンツURL (tzinfo_content_url) は設定されていません"
expect_contains "GP: rooted はコンテンツURLを検出" "$OUT_B" "タイムゾーン情報更新コンテンツURL (tzinfo_content_url) = https://example.com/tzinfo/content"
expect_contains "GP: clean はメタデータURLが未設定" "$OUT_A" "タイムゾーン情報更新メタデータURL (tzinfo_metadata_url) は設定されていません"
expect_contains "GP: rooted はメタデータURLを検出" "$OUT_B" "タイムゾーン情報更新メタデータURL (tzinfo_metadata_url) = https://example.com/tzinfo/metadata"

echo "== シナリオGQ: SELinux更新コンテンツ／メタデータURL =="
expect_contains "GQ: clean はコンテンツURLが未設定" "$OUT_A" "SELinux更新コンテンツURL (selinux_content_url) は設定されていません"
expect_contains "GQ: rooted はコンテンツURLを検出" "$OUT_B" "SELinux更新コンテンツURL (selinux_content_url) = https://example.com/selinux/content"
expect_contains "GQ: clean はメタデータURLが未設定" "$OUT_A" "SELinux更新メタデータURL (selinux_metadata_url) は設定されていません"
expect_contains "GQ: rooted はメタデータURLを検出" "$OUT_B" "SELinux更新メタデータURL (selinux_metadata_url) = https://example.com/selinux/metadata"

echo "== シナリオGR: SMS短縮コード更新コンテンツ／メタデータURL =="
expect_contains "GR: clean はコンテンツURLが未設定" "$OUT_A" "SMS短縮コード更新コンテンツURL (sms_short_codes_content_url) は設定されていません"
expect_contains "GR: rooted はコンテンツURLを検出" "$OUT_B" "SMS短縮コード更新コンテンツURL (sms_short_codes_content_url) = https://example.com/smsshort/content"
expect_contains "GR: clean はメタデータURLが未設定" "$OUT_A" "SMS短縮コード更新メタデータURL (sms_short_codes_metadata_url) は設定されていません"
expect_contains "GR: rooted はメタデータURLを検出" "$OUT_B" "SMS短縮コード更新メタデータURL (sms_short_codes_metadata_url) = https://example.com/smsshort/metadata"

echo "== シナリオGS: APNデータベース更新コンテンツ／メタデータURL =="
expect_contains "GS: clean はコンテンツURLが未設定" "$OUT_A" "APNデータベース更新コンテンツURL (apn_db_content_url) は設定されていません"
expect_contains "GS: rooted はコンテンツURLを検出" "$OUT_B" "APNデータベース更新コンテンツURL (apn_db_content_url) = https://example.com/apndb/content"
expect_contains "GS: clean はメタデータURLが未設定" "$OUT_A" "APNデータベース更新メタデータURL (apn_db_metadata_url) は設定されていません"
expect_contains "GS: rooted はメタデータURLを検出" "$OUT_B" "APNデータベース更新メタデータURL (apn_db_metadata_url) = https://example.com/apndb/metadata"

echo "== シナリオGT: 言語識別更新コンテンツ／メタデータURL =="
expect_contains "GT: clean はコンテンツURLが未設定" "$OUT_A" "言語識別更新コンテンツURL (lang_id_content_url) は設定されていません"
expect_contains "GT: rooted はコンテンツURLを検出" "$OUT_B" "言語識別更新コンテンツURL (lang_id_content_url) = https://example.com/langid/content"
expect_contains "GT: clean はメタデータURLが未設定" "$OUT_A" "言語識別更新メタデータURL (lang_id_metadata_url) は設定されていません"
expect_contains "GT: rooted はメタデータURLを検出" "$OUT_B" "言語識別更新メタデータURL (lang_id_metadata_url) = https://example.com/langid/metadata"

echo "== シナリオGU: Intent Firewall更新コンテンツ／メタデータURL =="
expect_contains "GU: clean はコンテンツURLが未設定" "$OUT_A" "Intent Firewall更新コンテンツURL (intent_firewall_content_url) は設定されていません"
expect_contains "GU: rooted はコンテンツURLを検出" "$OUT_B" "Intent Firewall更新コンテンツURL (intent_firewall_content_url) = https://example.com/intentfw/content"
expect_contains "GU: clean はメタデータURLが未設定" "$OUT_A" "Intent Firewall更新メタデータURL (intent_firewall_metadata_url) は設定されていません"
expect_contains "GU: rooted はメタデータURLを検出" "$OUT_B" "Intent Firewall更新メタデータURL (intent_firewall_metadata_url) = https://example.com/intentfw/metadata"

echo "== シナリオGV: スマート選択更新コンテンツ／メタデータURL =="
expect_contains "GV: clean はコンテンツURLが未設定" "$OUT_A" "スマート選択更新コンテンツURL (smart_selection_content_url) は設定されていません"
expect_contains "GV: rooted はコンテンツURLを検出" "$OUT_B" "スマート選択更新コンテンツURL (smart_selection_content_url) = https://example.com/smartselection/content"
expect_contains "GV: clean はメタデータURLが未設定" "$OUT_A" "スマート選択更新メタデータURL (smart_selection_metadata_url) は設定されていません"
expect_contains "GV: rooted はメタデータURLを検出" "$OUT_B" "スマート選択更新メタデータURL (smart_selection_metadata_url) = https://example.com/smartselection/metadata"

echo "== シナリオGW: 会話アクション更新コンテンツ／メタデータURL =="
expect_contains "GW: clean はコンテンツURLが未設定" "$OUT_A" "会話アクション更新コンテンツURL (conversation_actions_content_url) は設定されていません"
expect_contains "GW: rooted はコンテンツURLを検出" "$OUT_B" "会話アクション更新コンテンツURL (conversation_actions_content_url) = https://example.com/conversationactions/content"
expect_contains "GW: clean はメタデータURLが未設定" "$OUT_A" "会話アクション更新メタデータURL (conversation_actions_metadata_url) は設定されていません"
expect_contains "GW: rooted はメタデータURLを検出" "$OUT_B" "会話アクション更新メタデータURL (conversation_actions_metadata_url) = https://example.com/conversationactions/metadata"

echo "== シナリオGX: SELinux強制状態／ユーザーが無効化したHDRフォーマット =="
expect_contains "GX: clean はSELinux強制状態が未設定" "$OUT_A" "SELinux強制状態 (selinux_status) は設定されていません"
expect_contains "GX: rooted はSELinux強制状態を検出" "$OUT_B" "SELinux強制状態 (selinux_status) = 1"
expect_contains "GX: clean はHDRフォーマットが未設定" "$OUT_A" "ユーザーが無効化したHDRフォーマット (user_disabled_hdr_formats) は設定されていません"
expect_contains "GX: rooted はHDRフォーマットを検出" "$OUT_B" "ユーザーが無効化したHDRフォーマット (user_disabled_hdr_formats) = 1,3"

echo "== シナリオGY: ウィンドウポリシー制御／ユーザーが無効化したHDRフォーマットの許可 =="
expect_contains "GY: clean はポリシー制御が未設定" "$OUT_A" "ウィンドウポリシー制御 (policy_control) は設定されていません"
expect_contains "GY: rooted はポリシー制御を検出" "$OUT_B" "ウィンドウポリシー制御 (policy_control) = immersive.full=*"
expect_contains "GY: clean はHDRフォーマット許可が未設定" "$OUT_A" "ユーザーが無効化したHDRフォーマットの許可 (are_user_disabled_hdr_formats_allowed) は設定されていません"
expect_contains "GY: rooted はHDRフォーマット許可を検出" "$OUT_B" "ユーザーが無効化したHDRフォーマットの許可 (are_user_disabled_hdr_formats_allowed) = 1"

echo "== シナリオGZ: ブロックされたスライス／HDR変換モード =="
expect_contains "GZ: clean はブロックされたスライスが未設定" "$OUT_A" "ブロックされたスライス (blocked_slices) は設定されていません"
expect_contains "GZ: rooted はブロックされたスライスを検出" "$OUT_B" "ブロックされたスライス (blocked_slices) = com.example.slice"
expect_contains "GZ: clean はHDR変換モードが未設定" "$OUT_A" "HDR変換モード (hdr_conversion_mode) は設定されていません"
expect_contains "GZ: rooted はHDR変換モードを検出" "$OUT_B" "HDR変換モード (hdr_conversion_mode) = 2"

echo "== シナリオHA: ユーザーが優先する解像度の高さ／幅 =="
expect_contains "HA: clean は解像度の高さが未設定" "$OUT_A" "ユーザーが優先する解像度の高さ (user_preferred_resolution_height) は設定されていません"
expect_contains "HA: rooted は解像度の高さを検出" "$OUT_B" "ユーザーが優先する解像度の高さ (user_preferred_resolution_height) = 2400"
expect_contains "HA: clean は解像度の幅が未設定" "$OUT_A" "ユーザーが優先する解像度の幅 (user_preferred_resolution_width) は設定されていません"
expect_contains "HA: rooted は解像度の幅を検出" "$OUT_B" "ユーザーが優先する解像度の幅 (user_preferred_resolution_width) = 1080"

echo "== シナリオHB: エンコードサラウンド出力／有効フォーマット =="
expect_contains "HB: clean はサラウンド出力が未設定" "$OUT_A" "エンコードサラウンド出力 (encoded_surround_output) は設定されていません"
expect_contains "HB: rooted はサラウンド出力を検出" "$OUT_B" "エンコードサラウンド出力 (encoded_surround_output) = 2"
expect_contains "HB: clean は有効フォーマットが未設定" "$OUT_A" "エンコードサラウンド出力の有効フォーマット (encoded_surround_output_enabled_formats) は設定されていません"
expect_contains "HB: rooted は有効フォーマットを検出" "$OUT_B" "エンコードサラウンド出力の有効フォーマット (encoded_surround_output_enabled_formats) = 5,6"

echo "== シナリオHC: 安全音量の状態／安全聴取の現在CSD値 =="
expect_contains "HC: clean は安全音量の状態が未設定" "$OUT_A" "安全音量の状態 (audio_safe_volume_state) は設定されていません"
expect_contains "HC: rooted は安全音量の状態を検出" "$OUT_B" "安全音量の状態 (audio_safe_volume_state) = 2"
expect_contains "HC: clean は現在CSD値が未設定" "$OUT_A" "安全聴取の現在CSD値 (audio_safe_csd_current_value) は設定されていません"
expect_contains "HC: rooted は現在CSD値を検出" "$OUT_B" "安全聴取の現在CSD値 (audio_safe_csd_current_value) = 0.5"

echo "== シナリオHD: 安全聴取の次回CSD警告／CSD線量記録 =="
expect_contains "HD: clean は次回CSD警告が未設定" "$OUT_A" "安全聴取の次回CSD警告 (audio_safe_csd_next_warning) は設定されていません"
expect_contains "HD: rooted は次回CSD警告を検出" "$OUT_B" "安全聴取の次回CSD警告 (audio_safe_csd_next_warning) = 1.0"
expect_contains "HD: clean はCSD線量記録が未設定" "$OUT_A" "安全聴取のCSD線量記録 (audio_safe_csd_dose_records) は設定されていません"
expect_contains "HD: rooted はCSD線量記録を検出" "$OUT_B" "安全聴取のCSD線量記録 (audio_safe_csd_dose_records) = record1"

echo "== シナリオHE: 位置情報アクセス確認の間隔／遅延 =="
expect_contains "HE: clean は確認間隔が未設定" "$OUT_A" "位置情報アクセス確認の間隔 (location_access_check_interval_millis) は設定されていません"
expect_contains "HE: rooted は確認間隔を検出" "$OUT_B" "位置情報アクセス確認の間隔 (location_access_check_interval_millis) = 3600000"
expect_contains "HE: clean は確認遅延が未設定" "$OUT_A" "位置情報アクセス確認の遅延 (location_access_check_delay_millis) は設定されていません"
expect_contains "HE: rooted は確認遅延を検出" "$OUT_B" "位置情報アクセス確認の遅延 (location_access_check_delay_millis) = 60000"

echo "== シナリオHF: 設定のPSD API使用／外部プロバイダAPI使用 =="
expect_contains "HF: clean はPSD API使用が未設定" "$OUT_A" "設定のPSD API使用 (settings_use_psd_api) は設定されていません"
expect_contains "HF: rooted はPSD API使用を検出" "$OUT_B" "設定のPSD API使用 (settings_use_psd_api) = 1"
expect_contains "HF: clean は外部プロバイダAPI使用が未設定" "$OUT_A" "設定の外部プロバイダAPI使用 (settings_use_external_provider_api) は設定されていません"
expect_contains "HF: rooted は外部プロバイダAPI使用を検出" "$OUT_B" "設定の外部プロバイダAPI使用 (settings_use_external_provider_api) = 1"

echo "== シナリオHG: アプリ整合性検証のタイムアウト／ルールプロバイダの整合性検証 =="
expect_contains "HG: clean はアプリ整合性検証のタイムアウトが未設定" "$OUT_A" "アプリ整合性検証のタイムアウト (app_integrity_verification_timeout) は設定されていません"
expect_contains "HG: rooted はアプリ整合性検証のタイムアウトを検出" "$OUT_B" "アプリ整合性検証のタイムアウト (app_integrity_verification_timeout) = 30000"
expect_contains "HG: clean はルールプロバイダの整合性検証が未設定" "$OUT_A" "ルールプロバイダの整合性検証 (verify_integrity_for_rule_provider) は設定されていません"
expect_contains "HG: rooted はルールプロバイダの整合性検証を検出" "$OUT_B" "ルールプロバイダの整合性検証 (verify_integrity_for_rule_provider) = 1"

echo "== シナリオHH: デバイスプロビジョニング時のモバイルデータ／クイック設定のメディア表示 =="
expect_contains "HH: clean はデバイスプロビジョニング時のモバイルデータが未設定" "$OUT_A" "デバイスプロビジョニング時のモバイルデータ (device_provisioning_mobile_data) は設定されていません"
expect_contains "HH: rooted はデバイスプロビジョニング時のモバイルデータを検出" "$OUT_B" "デバイスプロビジョニング時のモバイルデータ (device_provisioning_mobile_data) = 1"
expect_contains "HH: clean はクイック設定のメディア表示が未設定" "$OUT_A" "クイック設定のメディア表示 (qs_media_controls) は設定されていません"
expect_contains "HH: rooted はクイック設定のメディア表示を検出" "$OUT_B" "クイック設定のメディア表示 (qs_media_controls) = 1"

echo "== シナリオHI: 異常検出設定／異常検出設定のバージョン =="
expect_contains "HI: clean は異常検出設定が未設定" "$OUT_A" "異常検出設定 (anomaly_config) は設定されていません"
expect_contains "HI: rooted は異常検出設定を検出" "$OUT_B" "異常検出設定 (anomaly_config) = 1"
expect_contains "HI: clean は異常検出設定のバージョンが未設定" "$OUT_A" "異常検出設定のバージョン (anomaly_config_version) は設定されていません"
expect_contains "HI: rooted は異常検出設定のバージョンを検出" "$OUT_B" "異常検出設定のバージョン (anomaly_config_version) = 2"

echo "== シナリオHJ: アクティビティマネージャ定数／アプリ操作定数 =="
expect_contains "HJ: clean はアクティビティマネージャ定数が未設定" "$OUT_A" "アクティビティマネージャ定数 (activity_manager_constants) は設定されていません"
expect_contains "HJ: rooted はアクティビティマネージャ定数を検出" "$OUT_B" "アクティビティマネージャ定数 (activity_manager_constants) = max_cached_processes=32"
expect_contains "HJ: clean はアプリ操作定数が未設定" "$OUT_A" "アプリ操作定数 (app_ops_constants) は設定されていません"
expect_contains "HJ: rooted はアプリ操作定数を検出" "$OUT_B" "アプリ操作定数 (app_ops_constants) = top_state_settle_time=10000"

echo "== シナリオHK: 電源管理定数／ショートカット管理定数 =="
expect_contains "HK: clean は電源管理定数が未設定" "$OUT_A" "電源管理定数 (power_manager_constants) は設定されていません"
expect_contains "HK: rooted は電源管理定数を検出" "$OUT_B" "電源管理定数 (power_manager_constants) = screen_off_timeout=60000"
expect_contains "HK: clean はショートカット管理定数が未設定" "$OUT_A" "ショートカット管理定数 (shortcut_manager_constants) は設定されていません"
expect_contains "HK: rooted はショートカット管理定数を検出" "$OUT_B" "ショートカット管理定数 (shortcut_manager_constants) = reset_interval_sec=86400"

echo "== シナリオHL: テキスト分類定数／バッテリー統計定数 =="
expect_contains "HL: clean はテキスト分類定数が未設定" "$OUT_A" "テキスト分類定数 (text_classifier_constants) は設定されていません"
expect_contains "HL: rooted はテキスト分類定数を検出" "$OUT_B" "テキスト分類定数 (text_classifier_constants) = smart_selection_enabled=true"
expect_contains "HL: clean はバッテリー統計定数が未設定" "$OUT_A" "バッテリー統計定数 (battery_stats_constants) は設定されていません"
expect_contains "HL: rooted はバッテリー統計定数を検出" "$OUT_B" "バッテリー統計定数 (battery_stats_constants) = max_history_files=100"

echo "== シナリオHM: 同期管理定数／フォアグラウンドブロードキャスト定数 =="
expect_contains "HM: clean は同期管理定数が未設定" "$OUT_A" "同期管理定数 (sync_manager_constants) は設定されていません"
expect_contains "HM: rooted は同期管理定数を検出" "$OUT_B" "同期管理定数 (sync_manager_constants) = min_time_between_syncs_mins=5"
expect_contains "HM: clean はフォアグラウンドブロードキャスト定数が未設定" "$OUT_A" "フォアグラウンドブロードキャスト定数 (bcast_fg_constants) は設定されていません"
expect_contains "HM: rooted はフォアグラウンドブロードキャスト定数を検出" "$OUT_B" "フォアグラウンドブロードキャスト定数 (bcast_fg_constants) = bcast_timeout=10000"

echo "== シナリオHN: バックグラウンドブロードキャスト定数／オフロードブロードキャスト定数 =="
expect_contains "HN: clean はバックグラウンドブロードキャスト定数が未設定" "$OUT_A" "バックグラウンドブロードキャスト定数 (bcast_bg_constants) は設定されていません"
expect_contains "HN: rooted はバックグラウンドブロードキャスト定数を検出" "$OUT_B" "バックグラウンドブロードキャスト定数 (bcast_bg_constants) = bcast_timeout=20000"
expect_contains "HN: clean はオフロードブロードキャスト定数が未設定" "$OUT_A" "オフロードブロードキャスト定数 (bcast_offload_constants) は設定されていません"
expect_contains "HN: rooted はオフロードブロードキャスト定数を検出" "$OUT_B" "オフロードブロードキャスト定数 (bcast_offload_constants) = bcast_timeout=30000"

echo "== シナリオHO: TAREアラーム管理定数／TAREジョブスケジューラ定数 =="
expect_contains "HO: clean はTAREアラーム管理定数が未設定" "$OUT_A" "TAREアラーム管理定数 (tare_alarm_manager_constants) は設定されていません"
expect_contains "HO: rooted はTAREアラーム管理定数を検出" "$OUT_B" "TAREアラーム管理定数 (tare_alarm_manager_constants) = min_alarm_count=1"
expect_contains "HO: clean はTAREジョブスケジューラ定数が未設定" "$OUT_A" "TAREジョブスケジューラ定数 (tare_job_scheduler_constants) は設定されていません"
expect_contains "HO: rooted はTAREジョブスケジューラ定数を検出" "$OUT_B" "TAREジョブスケジューラ定数 (tare_job_scheduler_constants) = min_job_count=2"

echo "== シナリオHP: アプリバインディング定数／異常検出定数 =="
expect_contains "HP: clean はアプリバインディング定数が未設定" "$OUT_A" "アプリバインディング定数 (app_binding_constants) は設定されていません"
expect_contains "HP: rooted はアプリバインディング定数を検出" "$OUT_B" "アプリバインディング定数 (app_binding_constants) = service_reconnect_backoff_sec=10"
expect_contains "HP: clean は異常検出定数が未設定" "$OUT_A" "異常検出定数 (anomaly_detection_constants) は設定されていません"
expect_contains "HP: rooted は異常検出定数を検出" "$OUT_B" "異常検出定数 (anomaly_detection_constants) = wakelock_threshold=1000"

echo "== シナリオHQ: 常時表示定数／デバイスポリシー定数 =="
expect_contains "HQ: clean は常時表示定数が未設定" "$OUT_A" "常時表示定数 (always_on_display_constants) は設定されていません"
expect_contains "HQ: rooted は常時表示定数を検出" "$OUT_B" "常時表示定数 (always_on_display_constants) = prox_screen_off_delay=10000"
expect_contains "HQ: clean はデバイスポリシー定数が未設定" "$OUT_A" "デバイスポリシー定数 (device_policy_constants) は設定されていません"
expect_contains "HQ: rooted はデバイスポリシー定数を検出" "$OUT_B" "デバイスポリシー定数 (device_policy_constants) = das_died_service_reconnect_max_backoff_sec=3600"

echo "== シナリオHR: モックロケーション／提供元不明アプリのインストール許可 =="
expect_contains "HR: clean はモックロケーションが無効" "$OUT_A" "モックロケーションの許可 (mock_location) = 0"
expect_contains "HR: rooted はモックロケーションの有効を検出" "$OUT_B" "モックロケーションの許可 (mock_location) = 1"
expect_contains "HR: clean は提供元不明アプリのインストールが不許可" "$OUT_A" "提供元不明アプリのインストール許可 (install_non_market_apps) = 0"
expect_contains "HR: rooted は提供元不明アプリのインストール許可を検出" "$OUT_B" "提供元不明アプリのインストール許可 (install_non_market_apps) = 1"

echo "== シナリオHS: ユーザー補助サービス／通知リスナー =="
expect_contains "HS: clean はユーザー補助サービスが未設定" "$OUT_A" "有効なユーザー補助サービス (enabled_accessibility_services) は設定されていません"
expect_contains "HS: rooted はユーザー補助サービスを検出" "$OUT_B" "有効なユーザー補助サービス (enabled_accessibility_services) = com.example.a11y/.A11yService"
expect_contains "HS: clean は通知リスナーが未設定" "$OUT_A" "有効な通知リスナー (enabled_notification_listeners) は設定されていません"
expect_contains "HS: rooted は通知リスナーを検出" "$OUT_B" "有効な通知リスナー (enabled_notification_listeners) = com.example.listener/.ListenerService"

echo "== シナリオHT: 既定の入力方法／有効な入力方法 =="
expect_contains "HT: clean は既定の入力方法が未設定" "$OUT_A" "既定の入力方法 (default_input_method) は設定されていません"
expect_contains "HT: rooted は既定の入力方法を検出" "$OUT_B" "既定の入力方法 (default_input_method) = com.example.ime/.ImeService"
expect_contains "HT: clean は有効な入力方法が未設定" "$OUT_A" "有効な入力方法 (enabled_input_methods) は設定されていません"
expect_contains "HT: rooted は有効な入力方法を検出" "$OUT_B" "有効な入力方法 (enabled_input_methods) = com.example.ime/.ImeService"

echo "== シナリオHU: 音声対話サービス／音声認識サービス =="
expect_contains "HU: clean は音声対話サービスが未設定" "$OUT_A" "音声対話サービス (voice_interaction_service) は設定されていません"
expect_contains "HU: rooted は音声対話サービスを検出" "$OUT_B" "音声対話サービス (voice_interaction_service) = com.example.voice/.VoiceInteractionService"
expect_contains "HU: clean は音声認識サービスが未設定" "$OUT_A" "音声認識サービス (voice_recognition_service) は設定されていません"
expect_contains "HU: rooted は音声認識サービスを検出" "$OUT_B" "音声認識サービス (voice_recognition_service) = com.example.voice/.RecognitionService"

echo "== シナリオHV: 自動入力サービス／選択中のスペルチェッカー =="
expect_contains "HV: clean は自動入力サービスが未設定" "$OUT_A" "自動入力サービス (autofill_service) は設定されていません"
expect_contains "HV: rooted は自動入力サービスを検出" "$OUT_B" "自動入力サービス (autofill_service) = com.example.autofill/.AutofillService"
expect_contains "HV: clean はスペルチェッカーが未設定" "$OUT_A" "選択中のスペルチェッカー (selected_spell_checker) は設定されていません"
expect_contains "HV: rooted はスペルチェッカーを検出" "$OUT_B" "選択中のスペルチェッカー (selected_spell_checker) = com.example.spell/.SpellCheckerService"

echo "== シナリオHW: ユーザー補助の有効状態／タッチ探索の有効状態 =="
expect_contains "HW: clean はユーザー補助が無効" "$OUT_A" "ユーザー補助の有効状態 (accessibility_enabled) = 0"
expect_contains "HW: rooted はユーザー補助の有効を検出" "$OUT_B" "ユーザー補助の有効状態 (accessibility_enabled) = 1"
expect_contains "HW: clean はタッチ探索が無効" "$OUT_A" "タッチ探索の有効状態 (touch_exploration_enabled) = 0"
expect_contains "HW: rooted はタッチ探索の有効を検出" "$OUT_B" "タッチ探索の有効状態 (touch_exploration_enabled) = 1"

echo "== シナリオHX: 画面拡大の有効状態／色反転の有効状態 =="
expect_contains "HX: clean は画面拡大が無効" "$OUT_A" "画面拡大の有効状態 (accessibility_display_magnification_enabled) = 0"
expect_contains "HX: rooted は画面拡大の有効を検出" "$OUT_B" "画面拡大の有効状態 (accessibility_display_magnification_enabled) = 1"
expect_contains "HX: clean は色反転が無効" "$OUT_A" "色反転の有効状態 (accessibility_display_inversion_enabled) = 0"
expect_contains "HX: rooted は色反転の有効を検出" "$OUT_B" "色反転の有効状態 (accessibility_display_inversion_enabled) = 1"

echo "== シナリオHY: 高コントラスト文字の有効状態／字幕表示の有効状態 =="
expect_contains "HY: clean は高コントラスト文字が無効" "$OUT_A" "高コントラスト文字の有効状態 (high_text_contrast_enabled) = 0"
expect_contains "HY: rooted は高コントラスト文字の有効を検出" "$OUT_B" "高コントラスト文字の有効状態 (high_text_contrast_enabled) = 1"
expect_contains "HY: clean は字幕表示が無効" "$OUT_A" "字幕表示の有効状態 (accessibility_captioning_enabled) = 0"
expect_contains "HY: rooted は字幕表示の有効を検出" "$OUT_B" "字幕表示の有効状態 (accessibility_captioning_enabled) = 1"

echo "== シナリオHZ: 色覚補正の有効状態／自動クリックの有効状態 =="
expect_contains "HZ: clean は色覚補正が無効" "$OUT_A" "色覚補正の有効状態 (accessibility_display_daltonizer_enabled) = 0"
expect_contains "HZ: rooted は色覚補正の有効を検出" "$OUT_B" "色覚補正の有効状態 (accessibility_display_daltonizer_enabled) = 1"
expect_contains "HZ: clean は自動クリックが無効" "$OUT_A" "自動クリックの有効状態 (accessibility_autoclick_enabled) = 0"
expect_contains "HZ: rooted は自動クリックの有効を検出" "$OUT_B" "自動クリックの有効状態 (accessibility_autoclick_enabled) = 1"

echo "== シナリオIA: 大きなポインターアイコンの有効状態／ナビゲーションバー画面拡大の有効状態 =="
expect_contains "IA: clean は大きなポインターアイコンが無効" "$OUT_A" "大きなポインターアイコンの有効状態 (accessibility_large_pointer_icon) = 0"
expect_contains "IA: rooted は大きなポインターアイコンの有効を検出" "$OUT_B" "大きなポインターアイコンの有効状態 (accessibility_large_pointer_icon) = 1"
expect_contains "IA: clean はナビゲーションバー画面拡大が無効" "$OUT_A" "ナビゲーションバー画面拡大の有効状態 (accessibility_display_magnification_navbar_enabled) = 0"
expect_contains "IA: rooted はナビゲーションバー画面拡大の有効を検出" "$OUT_B" "ナビゲーションバー画面拡大の有効状態 (accessibility_display_magnification_navbar_enabled) = 1"

echo "== シナリオIB: 画面拡大の常時オンの有効状態／画面拡大の入力追従の有効状態 =="
expect_contains "IB: clean は画面拡大の常時オンが無効" "$OUT_A" "画面拡大の常時オンの有効状態 (accessibility_magnification_always_on_enabled) = 0"
expect_contains "IB: rooted は画面拡大の常時オンの有効を検出" "$OUT_B" "画面拡大の常時オンの有効状態 (accessibility_magnification_always_on_enabled) = 1"
expect_contains "IB: clean は画面拡大の入力追従が無効" "$OUT_A" "画面拡大の入力追従の有効状態 (accessibility_magnification_follow_typing_enabled) = 0"
expect_contains "IB: rooted は画面拡大の入力追従の有効を検出" "$OUT_B" "画面拡大の入力追従の有効状態 (accessibility_magnification_follow_typing_enabled) = 1"

echo "== シナリオIC: 画面拡大ジョイスティックの有効状態／フローティングメニューのフェードの有効状態 =="
expect_contains "IC: clean は画面拡大ジョイスティックが無効" "$OUT_A" "画面拡大ジョイスティックの有効状態 (accessibility_magnification_joystick_enabled) = 0"
expect_contains "IC: rooted は画面拡大ジョイスティックの有効を検出" "$OUT_B" "画面拡大ジョイスティックの有効状態 (accessibility_magnification_joystick_enabled) = 1"
expect_contains "IC: clean はフローティングメニューのフェードが無効" "$OUT_A" "フローティングメニューのフェードの有効状態 (accessibility_floating_menu_fade_enabled) = 0"
expect_contains "IC: rooted はフローティングメニューのフェードの有効を検出" "$OUT_B" "フローティングメニューのフェードの有効状態 (accessibility_floating_menu_fade_enabled) = 1"

echo "== シナリオID: ウィンドウ画面拡大プロンプト表示の有効状態／フローティングメニュー移行ツールチップ表示の有効状態 =="
expect_contains "ID: clean はウィンドウ画面拡大プロンプト表示が無効" "$OUT_A" "ウィンドウ画面拡大プロンプト表示の有効状態 (accessibility_show_window_magnification_prompt) = 0"
expect_contains "ID: rooted はウィンドウ画面拡大プロンプト表示の有効を検出" "$OUT_B" "ウィンドウ画面拡大プロンプト表示の有効状態 (accessibility_show_window_magnification_prompt) = 1"
expect_contains "ID: clean はフローティングメニュー移行ツールチップ表示が無効" "$OUT_A" "フローティングメニュー移行ツールチップ表示の有効状態 (accessibility_floating_menu_migration_tooltip_prompt) = 0"
expect_contains "ID: rooted はフローティングメニュー移行ツールチップ表示の有効を検出" "$OUT_B" "フローティングメニュー移行ツールチップ表示の有効状態 (accessibility_floating_menu_migration_tooltip_prompt) = 1"

echo "== シナリオIE: ロック画面でのユーザー補助ショートカットの有効状態／ユーザー補助ショートカットダイアログの表示済み状態 =="
expect_contains "IE: clean はロック画面でのユーザー補助ショートカットが無効" "$OUT_A" "ロック画面でのユーザー補助ショートカットの有効状態 (accessibility_shortcut_on_lock_screen) = 0"
expect_contains "IE: rooted はロック画面でのユーザー補助ショートカットの有効を検出" "$OUT_B" "ロック画面でのユーザー補助ショートカットの有効状態 (accessibility_shortcut_on_lock_screen) = 1"
expect_contains "IE: clean はユーザー補助ショートカットダイアログが未表示" "$OUT_A" "ユーザー補助ショートカットダイアログの表示済み状態 (accessibility_shortcut_dialog_shown) = 0"
expect_contains "IE: rooted はユーザー補助ショートカットダイアログの表示済みを検出" "$OUT_B" "ユーザー補助ショートカットダイアログの表示済み状態 (accessibility_shortcut_dialog_shown) = 1"

echo "== シナリオIF: ユーザー補助ショートカットダイアログのタイムアウト制限スキップ状態／高コントラストテキストの有効状態 =="
expect_contains "IF: clean はユーザー補助ショートカットダイアログのタイムアウト制限をスキップしない" "$OUT_A" "ユーザー補助ショートカットダイアログのタイムアウト制限スキップ状態 (skip_accessibility_shortcut_dialog_timeout_restriction) = 0"
expect_contains "IF: rooted はユーザー補助ショートカットダイアログのタイムアウト制限スキップを検出" "$OUT_B" "ユーザー補助ショートカットダイアログのタイムアウト制限スキップ状態 (skip_accessibility_shortcut_dialog_timeout_restriction) = 1"
expect_contains "IF: clean は高コントラストテキストが無効" "$OUT_A" "高コントラストテキストの有効状態 (high_text_contrast_enabled) = 0"
expect_contains "IF: rooted は高コントラストテキストの有効を検出" "$OUT_B" "高コントラストテキストの有効状態 (high_text_contrast_enabled) = 1"

echo "== シナリオIG: ユーザー補助ショートカットの対象サービス／ユーザー補助ボタンの対象 =="
expect_contains "IG: clean はユーザー補助ショートカットの対象サービスが未設定" "$OUT_A" "ユーザー補助ショートカットの対象サービス (accessibility_shortcut_target_service) は設定されていません"
expect_contains "IG: rooted はユーザー補助ショートカットの対象サービスを検出" "$OUT_B" "ユーザー補助ショートカットの対象サービス (accessibility_shortcut_target_service) = com.example.a11y/.A11yService"
expect_contains "IG: clean はユーザー補助ボタンの対象が未設定" "$OUT_A" "ユーザー補助ボタンの対象 (accessibility_button_targets) は設定されていません"
expect_contains "IG: rooted はユーザー補助ボタンの対象を検出" "$OUT_B" "ユーザー補助ボタンの対象 (accessibility_button_targets) = com.example.a11y/.A11yService"

echo "== シナリオIH: ウィンドウ画面拡大の斜めスクロール許可状態／フォントスケーリングの変更済み状態 =="
expect_contains "IH: clean はウィンドウ画面拡大の斜めスクロールを許可しない" "$OUT_A" "ウィンドウ画面拡大の斜めスクロール許可状態 (accessibility_allow_diagonal_scrolling) = 0"
expect_contains "IH: rooted はウィンドウ画面拡大の斜めスクロール許可を検出" "$OUT_B" "ウィンドウ画面拡大の斜めスクロール許可状態 (accessibility_allow_diagonal_scrolling) = 1"
expect_contains "IH: clean はフォントスケーリングが未変更" "$OUT_A" "フォントスケーリングの変更済み状態 (accessibility_font_scaling_has_been_changed) = 0"
expect_contains "IH: rooted はフォントスケーリングの変更済みを検出" "$OUT_B" "フォントスケーリングの変更済み状態 (accessibility_font_scaling_has_been_changed) = 1"

echo "== シナリオII: 物理キーボード接続時のIME表示状態／スタイラスボタンの有効状態 =="
expect_contains "II: clean は物理キーボード接続時にIMEを表示しない" "$OUT_A" "物理キーボード接続時のIME表示状態 (show_ime_with_hard_keyboard) = 0"
expect_contains "II: rooted は物理キーボード接続時のIME表示を検出" "$OUT_B" "物理キーボード接続時のIME表示状態 (show_ime_with_hard_keyboard) = 1"
expect_contains "II: clean はスタイラスボタンが設定なし" "$OUT_A" "スタイラスボタンの有効状態 (stylus_buttons_enabled) = 0"
expect_contains "II: rooted はスタイラスボタンの設定ありを検出" "$OUT_B" "スタイラスボタンの有効状態 (stylus_buttons_enabled) = 1"

echo "== シナリオIJ: スタイラス手書き入力の有効状態／ダブルタップで画面を起こす設定 =="
expect_contains "IJ: clean はスタイラス手書き入力が無効" "$OUT_A" "スタイラス手書き入力の有効状態 (stylus_handwriting_enabled) = 0"
expect_contains "IJ: rooted はスタイラス手書き入力の有効を検出" "$OUT_B" "スタイラス手書き入力の有効状態 (stylus_handwriting_enabled) = 1"
expect_contains "IJ: clean はダブルタップで画面を起こす設定が無効" "$OUT_A" "ダブルタップで画面を起こす設定 (double_tap_to_wake) = 0"
expect_contains "IJ: rooted はダブルタップで画面を起こす設定の有効を検出" "$OUT_B" "ダブルタップで画面を起こす設定 (double_tap_to_wake) = 1"

echo "== シナリオIK: ウェイクジェスチャーの有効状態／ドーズ（Doze）の有効状態 =="
expect_contains "IK: clean はウェイクジェスチャーが無効" "$OUT_A" "ウェイクジェスチャーの有効状態 (wake_gesture_enabled) = 0"
expect_contains "IK: rooted はウェイクジェスチャーの有効を検出" "$OUT_B" "ウェイクジェスチャーの有効状態 (wake_gesture_enabled) = 1"
expect_contains "IK: clean はドーズが無効" "$OUT_A" "ドーズ（Doze）の有効状態 (doze_enabled) = 0"
expect_contains "IK: rooted はドーズの有効を検出" "$OUT_B" "ドーズ（Doze）の有効状態 (doze_enabled) = 1"

echo "== シナリオIL: スクリーンセーバーの有効状態／ドック接続時のスクリーンセーバー自動起動 =="
expect_contains "IL: clean はスクリーンセーバーが無効" "$OUT_A" "スクリーンセーバーの有効状態 (screensaver_enabled) = 0"
expect_contains "IL: rooted はスクリーンセーバーの有効を検出" "$OUT_B" "スクリーンセーバーの有効状態 (screensaver_enabled) = 1"
expect_contains "IL: clean はドック接続時の自動起動が無効" "$OUT_A" "ドック接続時のスクリーンセーバー自動起動 (screensaver_activate_on_dock) = 0"
expect_contains "IL: rooted はドック接続時の自動起動の有効を検出" "$OUT_B" "ドック接続時のスクリーンセーバー自動起動 (screensaver_activate_on_dock) = 1"

echo "== シナリオIM: スリープ時のスクリーンセーバー自動起動／アシストジェスチャーの有効状態 =="
expect_contains "IM: clean はスリープ時の自動起動が無効" "$OUT_A" "スリープ時のスクリーンセーバー自動起動 (screensaver_activate_on_sleep) = 0"
expect_contains "IM: rooted はスリープ時の自動起動の有効を検出" "$OUT_B" "スリープ時のスクリーンセーバー自動起動 (screensaver_activate_on_sleep) = 1"
expect_contains "IM: clean はアシストジェスチャーが無効" "$OUT_A" "アシストジェスチャーの有効状態 (assist_gesture_enabled) = 0"
expect_contains "IM: rooted はアシストジェスチャーの有効を検出" "$OUT_B" "アシストジェスチャーの有効状態 (assist_gesture_enabled) = 1"

echo "== シナリオIN: 片手モードの有効状態／通知履歴の有効状態 =="
expect_contains "IN: clean は片手モードが無効" "$OUT_A" "片手モードの有効状態 (one_handed_mode_enabled) = 0"
expect_contains "IN: rooted は片手モードの有効を検出" "$OUT_B" "片手モードの有効状態 (one_handed_mode_enabled) = 1"
expect_contains "IN: clean は通知履歴が無効" "$OUT_A" "通知履歴の有効状態 (notification_history_enabled) = 0"
expect_contains "IN: rooted は通知履歴の有効を検出" "$OUT_B" "通知履歴の有効状態 (notification_history_enabled) = 1"

echo "== シナリオIO: バックアップの有効状態／スペルチェッカーの有効状態 =="
expect_contains "IO: clean はバックアップが無効" "$OUT_A" "バックアップの有効状態 (backup_enabled) = 0"
expect_contains "IO: rooted はバックアップの有効を検出" "$OUT_B" "バックアップの有効状態 (backup_enabled) = 1"
expect_contains "IO: clean はスペルチェッカーが無効" "$OUT_A" "スペルチェッカーの有効状態 (spell_checker_enabled) = 0"
expect_contains "IO: rooted はスペルチェッカーの有効を検出" "$OUT_B" "スペルチェッカーの有効状態 (spell_checker_enabled) = 1"

echo "== シナリオIP: 充電音の有効状態／充電バイブレーションの有効状態 =="
expect_contains "IP: clean は充電音が無効" "$OUT_A" "充電音の有効状態 (charging_sounds_enabled) = 0"
expect_contains "IP: rooted は充電音の有効を検出" "$OUT_B" "充電音の有効状態 (charging_sounds_enabled) = 1"
expect_contains "IP: clean は充電バイブレーションが無効" "$OUT_A" "充電バイブレーションの有効状態 (charging_vibration_enabled) = 0"
expect_contains "IP: rooted は充電バイブレーションの有効を検出" "$OUT_B" "充電バイブレーションの有効状態 (charging_vibration_enabled) = 1"

echo "== シナリオIQ: アダプティブスリープの有効状態／電源メニューのバグレポート表示 =="
expect_contains "IQ: clean はアダプティブスリープが無効" "$OUT_A" "アダプティブスリープの有効状態 (adaptive_sleep) = 0"
expect_contains "IQ: rooted はアダプティブスリープの有効を検出" "$OUT_B" "アダプティブスリープの有効状態 (adaptive_sleep) = 1"
expect_contains "IQ: clean は電源メニューのバグレポート表示が無効" "$OUT_A" "電源メニューのバグレポート表示 (bugreport_in_power_menu) = 0"
expect_contains "IQ: rooted は電源メニューのバグレポート表示の有効を検出" "$OUT_B" "電源メニューのバグレポート表示 (bugreport_in_power_menu) = 1"

echo "== シナリオIR: オンデバイス字幕の有効状態／グローバルアクションパネルの有効状態 =="
expect_contains "IR: clean はオンデバイス字幕が無効" "$OUT_A" "オンデバイス字幕の有効状態 (odi_captions_enabled) = 0"
expect_contains "IR: rooted はオンデバイス字幕の有効を検出" "$OUT_B" "オンデバイス字幕の有効状態 (odi_captions_enabled) = 1"
expect_contains "IR: clean はグローバルアクションパネルが無効" "$OUT_A" "グローバルアクションパネルの有効状態 (global_actions_panel_enabled) = 0"
expect_contains "IR: rooted はグローバルアクションパネルの有効を検出" "$OUT_B" "グローバルアクションパネルの有効状態 (global_actions_panel_enabled) = 1"

echo "== シナリオIS: 緊急ジェスチャーの有効状態／緊急ジェスチャー音の有効状態 =="
expect_contains "IS: clean は緊急ジェスチャーが無効" "$OUT_A" "緊急ジェスチャーの有効状態 (emergency_gesture_enabled) = 0"
expect_contains "IS: rooted は緊急ジェスチャーの有効を検出" "$OUT_B" "緊急ジェスチャーの有効状態 (emergency_gesture_enabled) = 1"
expect_contains "IS: clean は緊急ジェスチャー音が無効" "$OUT_A" "緊急ジェスチャー音の有効状態 (emergency_gesture_sound_enabled) = 0"
expect_contains "IS: rooted は緊急ジェスチャー音の有効を検出" "$OUT_B" "緊急ジェスチャー音の有効状態 (emergency_gesture_sound_enabled) = 1"

echo "== シナリオIT: カメラリフトトリガーの有効状態／顔認証のロック画面での有効状態 =="
expect_contains "IT: clean はカメラリフトトリガーが無効" "$OUT_A" "カメラリフトトリガーの有効状態 (camera_lift_trigger_enabled) = 0"
expect_contains "IT: rooted はカメラリフトトリガーの有効を検出" "$OUT_B" "カメラリフトトリガーの有効状態 (camera_lift_trigger_enabled) = 1"
expect_contains "IT: clean は顔認証のロック画面が無効" "$OUT_A" "顔認証のロック画面での有効状態 (face_unlock_keyguard_enabled) = 0"
expect_contains "IT: rooted は顔認証のロック画面の有効を検出" "$OUT_B" "顔認証のロック画面での有効状態 (face_unlock_keyguard_enabled) = 1"

echo "== シナリオIU: ロック画面での通知表示／ロック画面でのプライベート通知表示の許可 =="
expect_contains "IU: clean はロック画面の通知表示が無効" "$OUT_A" "ロック画面での通知表示 (lock_screen_show_notifications) = 0"
expect_contains "IU: rooted はロック画面の通知表示の有効を検出" "$OUT_B" "ロック画面での通知表示 (lock_screen_show_notifications) = 1"
expect_contains "IU: clean はプライベート通知表示が不許可" "$OUT_A" "ロック画面でのプライベート通知表示の許可 (lock_screen_allow_private_notifications) = 0"
expect_contains "IU: rooted はプライベート通知表示の許可を検出" "$OUT_B" "ロック画面でのプライベート通知表示の許可 (lock_screen_allow_private_notifications) = 1"

echo "== シナリオIV: ロック画面でのQRコードスキャナー表示／ロック画面でのウォレット表示 =="
expect_contains "IV: clean はQRコードスキャナー表示が無効" "$OUT_A" "ロック画面でのQRコードスキャナー表示 (lock_screen_show_qr_code_scanner) = 0"
expect_contains "IV: rooted はQRコードスキャナー表示の有効を検出" "$OUT_B" "ロック画面でのQRコードスキャナー表示 (lock_screen_show_qr_code_scanner) = 1"
expect_contains "IV: clean はウォレット表示が無効" "$OUT_A" "ロック画面でのウォレット表示 (lockscreen_show_wallet) = 0"
expect_contains "IV: rooted はウォレット表示の有効を検出" "$OUT_B" "ロック画面でのウォレット表示 (lockscreen_show_wallet) = 1"

echo "== シナリオIW: ロック画面でのサイレント通知表示／ロック画面での簡易ホームコントロールの認証なし使用 =="
expect_contains "IW: clean はサイレント通知表示が無効" "$OUT_A" "ロック画面でのサイレント通知表示 (lock_screen_show_silent_notifications) = 0"
expect_contains "IW: rooted はサイレント通知表示の有効を検出" "$OUT_B" "ロック画面でのサイレント通知表示 (lock_screen_show_silent_notifications) = 1"
expect_contains "IW: clean は簡易ホームコントロールの認証なし使用が無効" "$OUT_A" "ロック画面での簡易ホームコントロールの認証なし使用 (lockscreen_allow_trivial_controls) = 0"
expect_contains "IW: rooted は簡易ホームコントロールの認証なし使用の有効を検出" "$OUT_B" "ロック画面での簡易ホームコントロールの認証なし使用 (lockscreen_allow_trivial_controls) = 1"

echo "== シナリオIX: ロック画面でのホームコントロール表示／ロック中の電源メニューコンテンツ表示 =="
expect_contains "IX: clean はホームコントロール表示が無効" "$OUT_A" "ロック画面でのホームコントロール表示 (lockscreen_show_controls) = 0"
expect_contains "IX: rooted はホームコントロール表示の有効を検出" "$OUT_B" "ロック画面でのホームコントロール表示 (lockscreen_show_controls) = 1"
expect_contains "IX: clean は電源メニューコンテンツ表示が無効" "$OUT_A" "ロック中の電源メニューコンテンツ表示 (power_menu_locked_show_content) = 0"
expect_contains "IX: rooted は電源メニューコンテンツ表示の有効を検出" "$OUT_B" "ロック中の電源メニューコンテンツ表示 (power_menu_locked_show_content) = 1"

echo "== シナリオIY: 常時表示（アンビエント表示）の有効状態／ハッシュジェスチャーの使用履歴 =="
expect_contains "IY: clean は常時表示が無効" "$OUT_A" "常時表示（アンビエント表示）の有効状態 (doze_always_on) = 0"
expect_contains "IY: rooted は常時表示の有効を検出" "$OUT_B" "常時表示（アンビエント表示）の有効状態 (doze_always_on) = 1"
expect_contains "IY: clean はハッシュジェスチャーが未使用" "$OUT_A" "ハッシュジェスチャーの使用履歴 (hush_gesture_used) = 0"
expect_contains "IY: rooted はハッシュジェスチャーの使用済みを検出" "$OUT_B" "ハッシュジェスチャーの使用履歴 (hush_gesture_used) = 1"

echo "== シナリオIZ: 持ち上げ時のドーズ表示／タップジェスチャーでのドーズ表示 =="
expect_contains "IZ: clean は持ち上げ時のドーズ表示が無効" "$OUT_A" "持ち上げ時のドーズ表示 (doze_pulse_on_pick_up) = 0"
expect_contains "IZ: rooted は持ち上げ時のドーズ表示の有効を検出" "$OUT_B" "持ち上げ時のドーズ表示 (doze_pulse_on_pick_up) = 1"
expect_contains "IZ: clean はタップジェスチャーでのドーズ表示が無効" "$OUT_A" "タップジェスチャーでのドーズ表示 (doze_tap_gesture) = 0"
expect_contains "IZ: rooted はタップジェスチャーでのドーズ表示の有効を検出" "$OUT_B" "タップジェスチャーでのドーズ表示 (doze_tap_gesture) = 1"

echo "== シナリオJA: ダブルタップでのドーズ表示／画面を起こすジェスチャーでのドーズ表示 =="
expect_contains "JA: clean はダブルタップでのドーズ表示が無効" "$OUT_A" "ダブルタップでのドーズ表示 (doze_pulse_on_double_tap) = 0"
expect_contains "JA: rooted はダブルタップでのドーズ表示の有効を検出" "$OUT_B" "ダブルタップでのドーズ表示 (doze_pulse_on_double_tap) = 1"
expect_contains "JA: clean は画面を起こすジェスチャーでのドーズ表示が無効" "$OUT_A" "画面を起こすジェスチャーでのドーズ表示 (doze_wake_screen_gesture) = 0"
expect_contains "JA: rooted は画面を起こすジェスチャーでのドーズ表示の有効を検出" "$OUT_B" "画面を起こすジェスチャーでのドーズ表示 (doze_wake_screen_gesture) = 1"

echo "== シナリオJB: 長押しでのドーズ表示／画面表示を起こすジェスチャーでのドーズ表示 =="
expect_contains "JB: clean は長押しでのドーズ表示が無効" "$OUT_A" "長押しでのドーズ表示 (doze_pulse_on_long_press) = 0"
expect_contains "JB: rooted は長押しでのドーズ表示の有効を検出" "$OUT_B" "長押しでのドーズ表示 (doze_pulse_on_long_press) = 1"
expect_contains "JB: clean は画面表示を起こすジェスチャーでのドーズ表示が無効" "$OUT_A" "画面表示を起こすジェスチャーでのドーズ表示 (doze_wake_display_gesture) = 0"
expect_contains "JB: rooted は画面表示を起こすジェスチャーでのドーズ表示の有効を検出" "$OUT_B" "画面表示を起こすジェスチャーでのドーズ表示 (doze_wake_display_gesture) = 1"

echo "== シナリオJC: クイックピックアップでのドーズ表示／通知バッジ表示 =="
expect_contains "JC: clean はクイックピックアップでのドーズ表示が無効" "$OUT_A" "クイックピックアップでのドーズ表示 (doze_quick_pickup_gesture) = 0"
expect_contains "JC: rooted はクイックピックアップでのドーズ表示の有効を検出" "$OUT_B" "クイックピックアップでのドーズ表示 (doze_quick_pickup_gesture) = 1"
expect_contains "JC: clean は通知バッジ表示が無効" "$OUT_A" "通知バッジ表示 (notification_badging) = 0"
expect_contains "JC: rooted は通知バッジ表示の有効を検出" "$OUT_B" "通知バッジ表示 (notification_badging) = 1"

echo "== シナリオJD: サイレンスジェスチャー／カメラのダブルツイスト切り替え =="
expect_contains "JD: clean はサイレンスジェスチャーが無効" "$OUT_A" "サイレンスジェスチャー (silence_gesture) = 0"
expect_contains "JD: rooted はサイレンスジェスチャーの有効を検出" "$OUT_B" "サイレンスジェスチャー (silence_gesture) = 1"
expect_contains "JD: clean はカメラのダブルツイスト切り替えが無効" "$OUT_A" "カメラのダブルツイスト切り替え (camera_double_twist_to_flip_enabled) = 0"
expect_contains "JD: rooted はカメラのダブルツイスト切り替えの有効を検出" "$OUT_B" "カメラのダブルツイスト切り替え (camera_double_twist_to_flip_enabled) = 1"

echo "== シナリオJE: コンテンツキャプチャ／通知バブル表示 =="
expect_contains "JE: clean はコンテンツキャプチャが無効" "$OUT_A" "コンテンツキャプチャ (content_capture_enabled) = 0"
expect_contains "JE: rooted はコンテンツキャプチャの有効を検出" "$OUT_B" "コンテンツキャプチャ (content_capture_enabled) = 1"
expect_contains "JE: clean は通知バブル表示が無効" "$OUT_A" "通知バブル表示 (notification_bubbles) = 0"
expect_contains "JE: rooted は通知バブル表示の有効を検出" "$OUT_B" "通知バブル表示 (notification_bubbles) = 1"

echo "== シナリオJF: 通話中通知／通知スヌーズ表示 =="
expect_contains "JF: clean は通話中通知が無効" "$OUT_A" "通話中通知 (in_call_notification_enabled) = 0"
expect_contains "JF: rooted は通話中通知の有効を検出" "$OUT_B" "通話中通知 (in_call_notification_enabled) = 1"
expect_contains "JF: clean は通知スヌーズ表示が無効" "$OUT_A" "通知スヌーズ表示 (show_notification_snooze) = 0"
expect_contains "JF: rooted は通知スヌーズ表示の有効を検出" "$OUT_B" "通知スヌーズ表示 (show_notification_snooze) = 1"

echo "== シナリオJG: トラックパッドの戻る／ホームジェスチャー =="
expect_contains "JG: clean はトラックパッドの戻るジェスチャーが無効" "$OUT_A" "トラックパッドの戻るジェスチャー (trackpad_gesture_back_enabled) = 0"
expect_contains "JG: rooted はトラックパッドの戻るジェスチャーの有効を検出" "$OUT_B" "トラックパッドの戻るジェスチャー (trackpad_gesture_back_enabled) = 1"
expect_contains "JG: clean はトラックパッドのホームジェスチャーが無効" "$OUT_A" "トラックパッドのホームジェスチャー (trackpad_gesture_home_enabled) = 0"
expect_contains "JG: rooted はトラックパッドのホームジェスチャーの有効を検出" "$OUT_B" "トラックパッドのホームジェスチャー (trackpad_gesture_home_enabled) = 1"

echo "== シナリオJH: トラックパッドの概要／通知ジェスチャー =="
expect_contains "JH: clean はトラックパッドの概要ジェスチャーが無効" "$OUT_A" "トラックパッドの概要ジェスチャー (trackpad_gesture_overview_enabled) = 0"
expect_contains "JH: rooted はトラックパッドの概要ジェスチャーの有効を検出" "$OUT_B" "トラックパッドの概要ジェスチャー (trackpad_gesture_overview_enabled) = 1"
expect_contains "JH: clean はトラックパッドの通知ジェスチャーが無効" "$OUT_A" "トラックパッドの通知ジェスチャー (trackpad_gesture_notification_enabled) = 0"
expect_contains "JH: rooted はトラックパッドの通知ジェスチャーの有効を検出" "$OUT_B" "トラックパッドの通知ジェスチャー (trackpad_gesture_notification_enabled) = 1"

echo "== シナリオJI: アシストへの画面コンテキスト／スクリーンショット送信 =="
expect_contains "JI: clean はアシストへの画面コンテキスト送信が無効" "$OUT_A" "アシストへの画面コンテキスト送信 (assist_structure_enabled) = 0"
expect_contains "JI: rooted はアシストへの画面コンテキスト送信の有効を検出" "$OUT_B" "アシストへの画面コンテキスト送信 (assist_structure_enabled) = 1"
expect_contains "JI: clean はアシストへのスクリーンショット送信が無効" "$OUT_A" "アシストへのスクリーンショット送信 (assist_screenshot_enabled) = 0"
expect_contains "JI: rooted はアシストへのスクリーンショット送信の有効を検出" "$OUT_B" "アシストへのスクリーンショット送信 (assist_screenshot_enabled) = 1"

echo "== シナリオJJ: アシストへの画面送信の開示表示／拡張音声プライバシー =="
expect_contains "JJ: clean はアシストへの画面送信の開示表示が無効" "$OUT_A" "アシストへの画面送信の開示表示 (assist_disclosure_enabled) = 0"
expect_contains "JJ: rooted はアシストへの画面送信の開示表示の有効を検出" "$OUT_B" "アシストへの画面送信の開示表示 (assist_disclosure_enabled) = 1"
expect_contains "JJ: clean は拡張音声プライバシーが無効" "$OUT_A" "拡張音声プライバシー (enhanced_voice_privacy_enabled) = 0"
expect_contains "JJ: rooted は拡張音声プライバシーの有効を検出" "$OUT_B" "拡張音声プライバシー (enhanced_voice_privacy_enabled) = 1"

echo "== シナリオJK: アシストジェスチャーによるアラート消音／画面復帰 =="
expect_contains "JK: clean はアシストジェスチャーによるアラート消音が無効" "$OUT_A" "アシストジェスチャーによるアラート消音 (assist_gesture_silence_alerts_enabled) = 0"
expect_contains "JK: rooted はアシストジェスチャーによるアラート消音の有効を検出" "$OUT_B" "アシストジェスチャーによるアラート消音 (assist_gesture_silence_alerts_enabled) = 1"
expect_contains "JK: clean はアシストジェスチャーによる画面復帰が無効" "$OUT_A" "アシストジェスチャーによる画面復帰 (assist_gesture_wake_enabled) = 0"
expect_contains "JK: rooted はアシストジェスチャーによる画面復帰の有効を検出" "$OUT_B" "アシストジェスチャーによる画面復帰 (assist_gesture_wake_enabled) = 1"

echo "== シナリオJL: アシストのタッチジェスチャー／ホームボタン長押しによるアシスト起動 =="
expect_contains "JL: clean はアシストのタッチジェスチャーが無効" "$OUT_A" "アシストのタッチジェスチャー (assist_touch_gesture_enabled) = 0"
expect_contains "JL: rooted はアシストのタッチジェスチャーの有効を検出" "$OUT_B" "アシストのタッチジェスチャー (assist_touch_gesture_enabled) = 1"
expect_contains "JL: clean はホームボタン長押しによるアシスト起動が無効" "$OUT_A" "ホームボタン長押しによるアシスト起動 (assist_long_press_home_enabled) = 0"
expect_contains "JL: rooted はホームボタン長押しによるアシスト起動の有効を検出" "$OUT_B" "ホームボタン長押しによるアシスト起動 (assist_long_press_home_enabled) = 1"

echo "== シナリオJM: ドーズ抑制／アシストジェスチャーの遅延セットアップ完了 =="
expect_contains "JM: clean はドーズ抑制が無効" "$OUT_A" "ドーズ抑制 (suppress_doze) = 0"
expect_contains "JM: rooted はドーズ抑制の有効を検出" "$OUT_B" "ドーズ抑制 (suppress_doze) = 1"
expect_contains "JM: clean はアシストジェスチャーの遅延セットアップが未完了" "$OUT_A" "アシストジェスチャーの遅延セットアップ完了 (assist_gesture_setup_complete) = 0"
expect_contains "JM: rooted はアシストジェスチャーの遅延セットアップ完了を検出" "$OUT_B" "アシストジェスチャーの遅延セットアップ完了 (assist_gesture_setup_complete) = 1"

echo "== シナリオJN: 信頼喪失時の画面ロック／ディスプレイのホワイトバランス =="
expect_contains "JN: clean は信頼喪失時の画面ロックが無効" "$OUT_A" "信頼喪失時の画面ロック (lock_screen_when_trust_lost) = 0"
expect_contains "JN: rooted は信頼喪失時の画面ロックの有効を検出" "$OUT_B" "信頼喪失時の画面ロック (lock_screen_when_trust_lost) = 1"
expect_contains "JN: clean はディスプレイのホワイトバランスが無効" "$OUT_A" "ディスプレイのホワイトバランス (display_white_balance_enabled) = 0"
expect_contains "JN: rooted はディスプレイのホワイトバランスの有効を検出" "$OUT_B" "ディスプレイのホワイトバランス (display_white_balance_enabled) = 1"

echo "== シナリオJO: カメラ起動ジェスチャーの無効化／Aware機能の有効状態 =="
expect_contains "JO: clean はカメラ起動ジェスチャーが無効化されていない" "$OUT_A" "カメラ起動ジェスチャーの無効化 (camera_gesture_disabled) = 0"
expect_contains "JO: rooted はカメラ起動ジェスチャーの無効化を検出" "$OUT_B" "カメラ起動ジェスチャーの無効化 (camera_gesture_disabled) = 1"
expect_contains "JO: clean はAware機能が無効" "$OUT_A" "Aware機能の有効状態 (aware_enabled) = 0"
expect_contains "JO: rooted はAware機能の有効を検出" "$OUT_B" "Aware機能の有効状態 (aware_enabled) = 1"

echo "== シナリオJP: Awareロック／タップジェスチャーの有効状態 =="
expect_contains "JP: clean はAwareロックが無効" "$OUT_A" "Awareロックの有効状態 (aware_lock_enabled) = 0"
expect_contains "JP: rooted はAwareロックの有効を検出" "$OUT_B" "Awareロックの有効状態 (aware_lock_enabled) = 1"
expect_contains "JP: clean はタップジェスチャーが無効" "$OUT_A" "タップジェスチャーの有効状態 (tap_gesture) = 0"
expect_contains "JP: rooted はタップジェスチャーの有効を検出" "$OUT_B" "タップジェスチャーの有効状態 (tap_gesture) = 1"

echo "== シナリオJQ: フラッシュライト／生体認証キーガードの有効状態 =="
expect_contains "JQ: clean はフラッシュライトが無効" "$OUT_A" "フラッシュライトの有効状態 (flashlight_enabled) = 0"
expect_contains "JQ: rooted はフラッシュライトの有効を検出" "$OUT_B" "フラッシュライトの有効状態 (flashlight_enabled) = 1"
expect_contains "JQ: clean は生体認証キーガードが無効" "$OUT_A" "生体認証のキーガード利用 (biometric_keyguard_enabled) = 0"
expect_contains "JQ: rooted は生体認証キーガードの有効を検出" "$OUT_B" "生体認証のキーガード利用 (biometric_keyguard_enabled) = 1"

echo "== シナリオJR: 空間オーディオ／TTYモードの有効状態 =="
expect_contains "JR: clean は空間オーディオが無効" "$OUT_A" "空間オーディオの有効状態 (spatial_audio_enabled) = 0"
expect_contains "JR: rooted は空間オーディオの有効を検出" "$OUT_B" "空間オーディオの有効状態 (spatial_audio_enabled) = 1"
expect_contains "JR: clean はTTYモードが無効" "$OUT_A" "TTYモードの有効状態 (tty_mode_enabled) = 0"
expect_contains "JR: rooted はTTYモードの有効を検出" "$OUT_B" "TTYモードの有効状態 (tty_mode_enabled) = 1"

echo "== シナリオJS: アプリ向け顔認証／生体認証の有効状態 =="
expect_contains "JS: clean はアプリ向け顔認証が無効" "$OUT_A" "アプリ向け顔認証の有効状態 (face_unlock_app_enabled) = 0"
expect_contains "JS: rooted はアプリ向け顔認証の有効を検出" "$OUT_B" "アプリ向け顔認証の有効状態 (face_unlock_app_enabled) = 1"
expect_contains "JS: clean はアプリ向け生体認証が無効" "$OUT_A" "アプリ向け生体認証の有効状態 (biometric_app_enabled) = 0"
expect_contains "JS: rooted はアプリ向け生体認証の有効を検出" "$OUT_B" "アプリ向け生体認証の有効状態 (biometric_app_enabled) = 1"

echo "== シナリオJT: UI翻訳／コミューナルモードの有効状態 =="
expect_contains "JT: clean はUI翻訳が無効" "$OUT_A" "UI翻訳の有効状態 (ui_translation_enabled) = 0"
expect_contains "JT: rooted はUI翻訳の有効を検出" "$OUT_B" "UI翻訳の有効状態 (ui_translation_enabled) = 1"
expect_contains "JT: clean はコミューナルモードが無効" "$OUT_A" "コミューナルモードの有効状態 (communal_mode_enabled) = 0"
expect_contains "JT: rooted はコミューナルモードの有効を検出" "$OUT_B" "コミューナルモードの有効状態 (communal_mode_enabled) = 1"

echo "== シナリオJU: サイド指紋センサー高性能認証／生体認証仮想センサーの有効状態 =="
expect_contains "JU: clean はサイド指紋センサーの高性能認証が無効" "$OUT_A" "サイド指紋センサーの高性能認証の有効状態 (sfps_performant_auth_enabled_v2) = 0"
expect_contains "JU: rooted はサイド指紋センサーの高性能認証の有効を検出" "$OUT_B" "サイド指紋センサーの高性能認証の有効状態 (sfps_performant_auth_enabled_v2) = 1"
expect_contains "JU: clean は生体認証仮想センサーが無効" "$OUT_A" "生体認証仮想センサーの有効状態 (biometric_virtual_enabled) = 0"
expect_contains "JU: rooted は生体認証仮想センサーの有効を検出" "$OUT_B" "生体認証仮想センサーの有効状態 (biometric_virtual_enabled) = 1"

echo "== シナリオJV: バックアップ自動復元／バックアップスケジューリングの有効状態 =="
expect_contains "JV: clean はバックアップの自動復元が無効" "$OUT_A" "バックアップの自動復元の有効状態 (backup_auto_restore) = 0"
expect_contains "JV: rooted はバックアップの自動復元の有効を検出" "$OUT_B" "バックアップの自動復元の有効状態 (backup_auto_restore) = 1"
expect_contains "JV: clean はバックアップスケジューリングが無効" "$OUT_A" "バックアップスケジューリングの有効状態 (backup_scheduling_enabled) = 0"
expect_contains "JV: rooted はバックアップスケジューリングの有効を検出" "$OUT_B" "バックアップスケジューリングの有効状態 (backup_scheduling_enabled) = 1"

echo "== シナリオJW: インスタントアプリ／ロック画面の天気表示の有効状態 =="
expect_contains "JW: clean はインスタントアプリが無効" "$OUT_A" "インスタントアプリの有効状態 (instant_apps_enabled) = 0"
expect_contains "JW: rooted はインスタントアプリの有効を検出" "$OUT_B" "インスタントアプリの有効状態 (instant_apps_enabled) = 1"
expect_contains "JW: clean はロック画面の天気表示が無効" "$OUT_A" "ロック画面の天気表示の有効状態 (lockscreen_weather_enabled) = 0"
expect_contains "JW: rooted はロック画面の天気表示の有効を検出" "$OUT_B" "ロック画面の天気表示の有効状態 (lockscreen_weather_enabled) = 1"

echo "== シナリオJX: 回転提案表示／初回ヒント省略の有効状態 =="
expect_contains "JX: clean は回転提案表示が無効" "$OUT_A" "回転提案表示の有効状態 (show_rotation_suggestions) = 0"
expect_contains "JX: rooted は回転提案表示の有効を検出" "$OUT_B" "回転提案表示の有効状態 (show_rotation_suggestions) = 1"
expect_contains "JX: clean は初回ヒント省略が無効" "$OUT_A" "初回ヒント省略の有効状態 (skip_first_use_hints) = 0"
expect_contains "JX: rooted は初回ヒント省略の有効を検出" "$OUT_B" "初回ヒント省略の有効状態 (skip_first_use_hints) = 1"

echo "== シナリオJY: ロック画面リモート入力許可／スクリーンセーバーのホームコントロール表示 =="
expect_contains "JY: clean はロック画面リモート入力許可が無効" "$OUT_A" "ロック画面でのリモート入力許可状態 (lock_screen_allow_remote_input) = 0"
expect_contains "JY: rooted はロック画面リモート入力許可の有効を検出" "$OUT_B" "ロック画面でのリモート入力許可状態 (lock_screen_allow_remote_input) = 1"
expect_contains "JY: clean はスクリーンセーバーのホームコントロール表示が無効" "$OUT_A" "スクリーンセーバーでのホームコントロール表示の有効状態 (screensaver_home_controls_enabled) = 0"
expect_contains "JY: rooted はスクリーンセーバーのホームコントロール表示の有効を検出" "$OUT_B" "スクリーンセーバーでのホームコントロール表示の有効状態 (screensaver_home_controls_enabled) = 1"

echo "== シナリオJZ: ロック画面メディアコントロール表示／通知のRTLスワイプ消去 =="
expect_contains "JZ: clean はロック画面メディアコントロール表示が無効" "$OUT_A" "ロック画面でのメディアコントロール表示の有効状態 (media_controls_lock_screen) = 0"
expect_contains "JZ: rooted はロック画面メディアコントロール表示の有効を検出" "$OUT_B" "ロック画面でのメディアコントロール表示の有効状態 (media_controls_lock_screen) = 1"
expect_contains "JZ: clean は通知のRTLスワイプ消去が無効" "$OUT_A" "通知の右から左へのスワイプ消去の有効状態 (notification_dismiss_rtl) = 0"
expect_contains "JZ: rooted は通知のRTLスワイプ消去の有効を検出" "$OUT_B" "通知の右から左へのスワイプ消去の有効状態 (notification_dismiss_rtl) = 1"

echo "== シナリオKA: カメラベース自動回転／アダプティブ充電 =="
expect_contains "KA: clean はカメラベース自動回転が無効" "$OUT_A" "カメラベース自動回転の有効状態 (camera_autorotate) = 0"
expect_contains "KA: rooted はカメラベース自動回転の有効を検出" "$OUT_B" "カメラベース自動回転の有効状態 (camera_autorotate) = 1"
expect_contains "KA: clean はアダプティブ充電が無効" "$OUT_A" "アダプティブ充電の有効状態 (adaptive_charging_enabled) = 0"
expect_contains "KA: rooted はアダプティブ充電の有効を検出" "$OUT_B" "アダプティブ充電の有効状態 (adaptive_charging_enabled) = 1"

echo "== シナリオKB: ユーザーセットアップ完了／ナイトモード表示 =="
expect_contains "KB: clean はユーザーセットアップが未完了" "$OUT_A" "ユーザーセットアップ完了状態 (user_setup_complete) = 0"
expect_contains "KB: rooted はユーザーセットアップ完了を検出" "$OUT_B" "ユーザーセットアップ完了状態 (user_setup_complete) = 1"
expect_contains "KB: clean はナイトモード表示が無効" "$OUT_A" "ナイトモード（夜間モード）表示の有効状態 (night_display_activated) = 0"
expect_contains "KB: rooted はナイトモード表示の有効を検出" "$OUT_B" "ナイトモード（夜間モード）表示の有効状態 (night_display_activated) = 1"

echo "== シナリオKC: 電源ボタン2回押しカメラ起動ジェスチャー無効化／顔認証キーガード解除 =="
expect_contains "KC: clean は電源ボタン2回押しカメラ起動が有効" "$OUT_A" "電源ボタン2回押しによるカメラ起動ジェスチャーの無効化状態 (camera_double_tap_power_gesture_disabled) = 0"
expect_contains "KC: rooted は電源ボタン2回押しカメラ起動の無効化を検出" "$OUT_B" "電源ボタン2回押しによるカメラ起動ジェスチャーの無効化状態 (camera_double_tap_power_gesture_disabled) = 1"
expect_contains "KC: clean は顔認証キーガード解除が無効" "$OUT_A" "顔認証によるキーガード解除の有効状態 (face_unlock_dismisses_keyguard) = 0"
expect_contains "KC: rooted は顔認証キーガード解除の有効を検出" "$OUT_B" "顔認証によるキーガード解除の有効状態 (face_unlock_dismisses_keyguard) = 1"

echo "== シナリオKD: 明るさ低減／明るさ低減の再起動後維持 =="
expect_contains "KD: clean は明るさ低減が無効" "$OUT_A" "明るさ低減（Reduce Bright Colors）の有効状態 (reduce_bright_colors_activated) = 0"
expect_contains "KD: rooted は明るさ低減の有効を検出" "$OUT_B" "明るさ低減（Reduce Bright Colors）の有効状態 (reduce_bright_colors_activated) = 1"
expect_contains "KD: clean は明るさ低減の再起動後維持が無効" "$OUT_A" "明るさ低減（Reduce Bright Colors）の再起動後も維持する設定 (reduce_bright_colors_persist_across_reboots) = 0"
expect_contains "KD: rooted は明るさ低減の再起動後維持の有効を検出" "$OUT_B" "明るさ低減（Reduce Bright Colors）の再起動後も維持する設定 (reduce_bright_colors_persist_across_reboots) = 1"

echo "== シナリオKE: ロック画面2行時計表示／ステータスバーのバイブレーションアイコン表示 =="
expect_contains "KE: clean はロック画面2行時計表示が無効" "$OUT_A" "ロック画面の2行時計表示の有効状態 (lockscreen_use_double_line_clock) = 0"
expect_contains "KE: rooted はロック画面2行時計表示の有効を検出" "$OUT_B" "ロック画面の2行時計表示の有効状態 (lockscreen_use_double_line_clock) = 1"
expect_contains "KE: clean はステータスバーのバイブレーションアイコン表示が無効" "$OUT_A" "ステータスバーのバイブレーションアイコン表示の有効状態 (status_bar_show_vibrate_icon) = 0"
expect_contains "KE: rooted はステータスバーのバイブレーションアイコン表示の有効を検出" "$OUT_B" "ステータスバーのバイブレーションアイコン表示の有効状態 (status_bar_show_vibrate_icon) = 1"

echo "== シナリオKF: TVユーザーセットアップ完了／アプリ固定終了時キーガードロック =="
expect_contains "KF: clean はTVユーザーセットアップが未完了" "$OUT_A" "TVユーザーセットアップ完了の状態 (tv_user_setup_complete) = 0"
expect_contains "KF: rooted はTVユーザーセットアップ完了を検出" "$OUT_B" "TVユーザーセットアップ完了の状態 (tv_user_setup_complete) = 1"
expect_contains "KF: clean はアプリ固定終了時キーガードロックが無効" "$OUT_A" "アプリ固定終了時のキーガードロックの有効状態 (lock_to_app_exit_locked) = 0"
expect_contains "KF: rooted はアプリ固定終了時キーガードロックの有効を検出" "$OUT_B" "アプリ固定終了時のキーガードロックの有効状態 (lock_to_app_exit_locked) = 1"

echo "== シナリオKG: トラックパッドのクイック切替ジェスチャー／ナビゲーションバーのキッズモード =="
expect_contains "KG: clean はトラックパッドのクイック切替ジェスチャーが無効" "$OUT_A" "トラックパッドのクイック切替ジェスチャーの有効状態 (trackpad_gesture_quick_switch_enabled) = 0"
expect_contains "KG: rooted はトラックパッドのクイック切替ジェスチャーの有効を検出" "$OUT_B" "トラックパッドのクイック切替ジェスチャーの有効状態 (trackpad_gesture_quick_switch_enabled) = 1"
expect_contains "KG: clean はナビゲーションバーのキッズモードが無効" "$OUT_A" "ナビゲーションバーのキッズモードの有効状態 (nav_bar_kids_mode) = 0"
expect_contains "KG: rooted はナビゲーションバーのキッズモードの有効を検出" "$OUT_B" "ナビゲーションバーのキッズモードの有効状態 (nav_bar_kids_mode) = 1"

echo "== シナリオKH: 物理キーボードのスティッキキー／マウスキー =="
expect_contains "KH: clean は物理キーボードのスティッキーキーが無効" "$OUT_A" "物理キーボードのスティッキーキーの有効状態 (accessibility_sticky_keys) = 0"
expect_contains "KH: rooted は物理キーボードのスティッキーキーの有効を検出" "$OUT_B" "物理キーボードのスティッキーキーの有効状態 (accessibility_sticky_keys) = 1"
expect_contains "KH: clean は物理キーボードのマウスキーが無効" "$OUT_A" "物理キーボードのマウスキーの有効状態 (accessibility_mouse_keys_enabled) = 0"
expect_contains "KH: rooted は物理キーボードのマウスキーの有効を検出" "$OUT_B" "物理キーボードのマウスキーの有効状態 (accessibility_mouse_keys_enabled) = 1"

echo "== シナリオKI: 物理キーボードのバウンスキー／スローキー =="
expect_contains "KI: clean は物理キーボードのバウンスキーが無効" "$OUT_A" "物理キーボードのバウンスキーの有効状態 (accessibility_bounce_keys) = 0"
expect_contains "KI: rooted は物理キーボードのバウンスキーの有効を検出" "$OUT_B" "物理キーボードのバウンスキーの有効状態 (accessibility_bounce_keys) = 500"
expect_contains "KI: clean は物理キーボードのスローキーが無効" "$OUT_A" "物理キーボードのスローキーの有効状態 (accessibility_slow_keys) = 0"
expect_contains "KI: rooted は物理キーボードのスローキーの有効を検出" "$OUT_B" "物理キーボードのスローキーの有効状態 (accessibility_slow_keys) = 500"

echo "== シナリオKJ: アクセシビリティUIタイムアウト =="
expect_contains "KJ: clean はインタラクティブUIの推奨タイムアウトが未設定" "$OUT_A" "インタラクティブUIの推奨タイムアウト (accessibility_interactive_ui_timeout_ms) = 0"
expect_contains "KJ: rooted はインタラクティブUIの推奨タイムアウトの設定を検出" "$OUT_B" "インタラクティブUIの推奨タイムアウト (accessibility_interactive_ui_timeout_ms) = 10000"
expect_contains "KJ: clean は非インタラクティブUIの推奨タイムアウトが未設定" "$OUT_A" "非インタラクティブUIの推奨タイムアウト (accessibility_non_interactive_ui_timeout_ms) = 0"
expect_contains "KJ: rooted は非インタラクティブUIの推奨タイムアウトの設定を検出" "$OUT_B" "非インタラクティブUIの推奨タイムアウト (accessibility_non_interactive_ui_timeout_ms) = 10000"

echo "== シナリオKK: 画面拡大のモード／対応範囲 =="
expect_contains "KK: clean は画面拡大のモードなし" "$OUT_A" "画面拡大のモード (accessibility_magnification_mode) = 0"
expect_contains "KK: rooted は画面拡大のモード設定を検出" "$OUT_B" "画面拡大のモード (accessibility_magnification_mode) = 3"
expect_contains "KK: clean は画面拡大の対応範囲なし" "$OUT_A" "画面拡大の対応範囲 (accessibility_magnification_capability) = 0"
expect_contains "KK: rooted は画面拡大の対応範囲設定を検出" "$OUT_B" "画面拡大の対応範囲 (accessibility_magnification_capability) = 3"

echo "== シナリオKL: 画面拡大の2本指トリプルタップ起動／1本指パンニング =="
expect_contains "KL: clean は画面拡大の2本指トリプルタップ起動なし" "$OUT_A" "画面拡大の2本指トリプルタップ起動 (accessibility_magnification_two_finger_triple_tap_enabled) = 0"
expect_contains "KL: rooted は画面拡大の2本指トリプルタップ起動を検出" "$OUT_B" "画面拡大の2本指トリプルタップ起動 (accessibility_magnification_two_finger_triple_tap_enabled) = 1"
expect_contains "KL: clean は画面拡大の1本指パンニングなし" "$OUT_A" "画面拡大の1本指パンニング (accessibility_single_finger_panning_enabled) = 0"
expect_contains "KL: rooted は画面拡大の1本指パンニングを検出" "$OUT_B" "画面拡大の1本指パンニング (accessibility_single_finger_panning_enabled) = 1"

echo "== シナリオKM: 長押しタイムアウト／色補正の種類 =="
expect_contains "KM: clean は長押しタイムアウト400ミリ秒" "$OUT_A" "長押しタイムアウト (long_press_timeout) = 400"
expect_contains "KM: rooted は長押しタイムアウト1000ミリ秒を検出" "$OUT_B" "長押しタイムアウト (long_press_timeout) = 1000"
expect_contains "KM: clean は色補正の種類なし" "$OUT_A" "色補正の種類 (accessibility_display_daltonizer) = -1"
expect_contains "KM: rooted は色補正の種類を検出" "$OUT_B" "色補正の種類 (accessibility_display_daltonizer) = 12"

echo "== シナリオKN: 色の強制反転／パスワードの読み上げ =="
expect_contains "KN: clean は色の強制反転なし" "$OUT_A" "色の強制反転 (accessibility_force_invert_color_enabled) = 0"
expect_contains "KN: rooted は色の強制反転を検出" "$OUT_B" "色の強制反転 (accessibility_force_invert_color_enabled) = 1"
expect_contains "KN: clean はパスワードの読み上げなし" "$OUT_A" "パスワードの読み上げ (accessibility_speak_password) = 0"
expect_contains "KN: rooted はパスワードの読み上げを検出" "$OUT_B" "パスワードの読み上げ (accessibility_speak_password) = 1"

echo "== シナリオKO: フローティングメニューのサイズ／アイコン種別 =="
expect_contains "KO: clean はフローティングメニューのサイズが小" "$OUT_A" "フローティングメニューのサイズ (accessibility_floating_menu_size) = 0"
expect_contains "KO: rooted はフローティングメニューのサイズ大を検出" "$OUT_B" "フローティングメニューのサイズ (accessibility_floating_menu_size) = 1"
expect_contains "KO: clean はフローティングメニューのアイコンが全円" "$OUT_A" "フローティングメニューのアイコン種別 (accessibility_floating_menu_icon_type) = 0"
expect_contains "KO: rooted はフローティングメニューのアイコン半円を検出" "$OUT_B" "フローティングメニューのアイコン種別 (accessibility_floating_menu_icon_type) = 1"

echo "== シナリオKP: 通話中の電源ボタンの動作／ロックパターンの可視性 =="
expect_contains "KP: clean は通話中の電源ボタンで画面オフ" "$OUT_A" "通話中の電源ボタンの動作 (incall_power_button_behavior) = 1"
expect_contains "KP: rooted は通話中の電源ボタンで通話終了を検出" "$OUT_B" "通話中の電源ボタンの動作 (incall_power_button_behavior) = 2"
expect_contains "KP: clean はロックパターンが見えない" "$OUT_A" "ロックパターンの可視性 (lock_pattern_visible_pattern) = 0"
expect_contains "KP: rooted はロックパターン可視を検出" "$OUT_B" "ロックパターンの可視性 (lock_pattern_visible_pattern) = 1"

echo "== シナリオKQ: 通話中の戻るボタンの動作／下端スワイプで通知を開く =="
expect_contains "KQ: clean は通話中の戻るボタンが通常動作" "$OUT_A" "通話中の戻るボタンの動作 (incall_back_button_behavior) = 0"
expect_contains "KQ: rooted は通話中の戻るボタンで通話終了を検出" "$OUT_B" "通話中の戻るボタンの動作 (incall_back_button_behavior) = 1"
expect_contains "KQ: clean は下端スワイプ通知が無効" "$OUT_A" "下端スワイプで通知を開く (swipe_bottom_to_notification_enabled) = 0"
expect_contains "KQ: rooted は下端スワイプ通知を検出" "$OUT_B" "下端スワイプで通知を開く (swipe_bottom_to_notification_enabled) = 1"

echo "== シナリオKR: ゲームダッシュボードの常時表示／顔認証の再登録 =="
expect_contains "KR: clean はゲームダッシュボード常時表示が無効" "$OUT_A" "ゲームダッシュボードの常時表示 (game_dashboard_always_on) = 0"
expect_contains "KR: rooted はゲームダッシュボード常時表示を検出" "$OUT_B" "ゲームダッシュボードの常時表示 (game_dashboard_always_on) = 1"
expect_contains "KR: clean は顔認証の再登録が不要" "$OUT_A" "顔認証の再登録 (face_unlock_re_enroll) = 0"
expect_contains "KR: rooted は顔認証の再登録が必要な状態を検出" "$OUT_B" "顔認証の再登録 (face_unlock_re_enroll) = 1"

echo "== シナリオKS: 音量ボタン長押しの消音ジェスチャー／運転中のBluetooth自動オン =="
expect_contains "KS: clean は消音ジェスチャーが無効" "$OUT_A" "音量ボタン長押しの消音ジェスチャー (volume_hush_gesture) = 0"
expect_contains "KS: rooted は消音ジェスチャーを検出" "$OUT_B" "音量ボタン長押しの消音ジェスチャー (volume_hush_gesture) = 2"
expect_contains "KS: clean は運転中Bluetooth自動オンが無効" "$OUT_A" "運転中のBluetooth自動オン (bluetooth_on_while_driving) = 0"
expect_contains "KS: rooted は運転中Bluetooth自動オンを検出" "$OUT_B" "運転中のBluetooth自動オン (bluetooth_on_while_driving) = 1"

echo "== シナリオKT: ロックパターンの振動フィードバック／クリップボードアクセス通知 =="
expect_contains "KT: clean は振動フィードバックが無効" "$OUT_A" "ロックパターンの振動フィードバック (lock_pattern_tactile_feedback_enabled) = 0"
expect_contains "KT: rooted は振動フィードバックを検出" "$OUT_B" "ロックパターンの振動フィードバック (lock_pattern_tactile_feedback_enabled) = 1"
expect_contains "KT: clean はクリップボードアクセス通知が有効" "$OUT_A" "クリップボードアクセス通知 (clipboard_show_access_notifications) = 1"
expect_contains "KT: rooted はクリップボードアクセス通知の無効化を検出" "$OUT_B" "クリップボードアクセス通知 (clipboard_show_access_notifications) = 0"

echo "== シナリオKU: ライブキャプションボタンの音量UI表示／USBオーディオ自動ルーティング無効 =="
expect_contains "KU: clean はライブキャプションボタン非表示" "$OUT_A" "ライブキャプションボタンの音量UI表示 (odi_captions_volume_ui_enabled) = 0"
expect_contains "KU: rooted はライブキャプションボタン表示を検出" "$OUT_B" "ライブキャプションボタンの音量UI表示 (odi_captions_volume_ui_enabled) = 1"
expect_contains "KU: clean はUSBオーディオ自動ルーティング有効" "$OUT_A" "USBオーディオ自動ルーティング無効 (usb_audio_automatic_routing_disabled) = 0"
expect_contains "KU: rooted はUSBオーディオ自動ルーティング無効化を検出" "$OUT_B" "USBオーディオ自動ルーティング無効 (usb_audio_automatic_routing_disabled) = 1"

echo "== シナリオKV: 常時接続VPNのロックダウン／RTT通話モード =="
expect_contains "KV: clean はVPNロックダウンなし" "$OUT_A" "常時接続VPNのロックダウン (always_on_vpn_lockdown) = 0"
expect_contains "KV: rooted はVPNロックダウンを検出" "$OUT_B" "常時接続VPNのロックダウン (always_on_vpn_lockdown) = 1"
expect_contains "KV: clean はRTT通話モード無効" "$OUT_A" "RTT通話モード (rtt_calling_mode) = 0"
expect_contains "KV: rooted はRTT通話モードを検出" "$OUT_B" "RTT通話モード (rtt_calling_mode) = 1"

echo "== シナリオKW: ナビゲーションバーの常時表示／フォントの太さ調整 =="
expect_contains "KW: clean はナビゲーションバー強制表示なし" "$OUT_A" "ナビゲーションバーの常時表示 (nav_bar_force_visible) = 0"
expect_contains "KW: rooted はナビゲーションバー強制表示を検出" "$OUT_B" "ナビゲーションバーの常時表示 (nav_bar_force_visible) = 1"
expect_contains "KW: clean はフォント太さ調整なし" "$OUT_A" "フォントの太さ調整 (font_weight_adjustment) = 0"
expect_contains "KW: rooted はフォント太さ調整を検出" "$OUT_B" "フォントの太さ調整 (font_weight_adjustment) = 300"

echo "== シナリオKX: 顔認証の常時確認要求／顔認証登録時の多様なポーズ要求 =="
expect_contains "KX: clean は顔認証常時確認要求なし" "$OUT_A" "顔認証の常時確認要求 (face_unlock_always_require_confirmation) = 0"
expect_contains "KX: rooted は顔認証常時確認要求を検出" "$OUT_B" "顔認証の常時確認要求 (face_unlock_always_require_confirmation) = 1"
expect_contains "KX: clean は顔認証多様ポーズ要求なし" "$OUT_A" "顔認証登録時の多様なポーズ要求 (face_unlock_diversity_required) = 0"
expect_contains "KX: rooted は顔認証多様ポーズ要求を検出" "$OUT_B" "顔認証登録時の多様なポーズ要求 (face_unlock_diversity_required) = 1"

echo "== シナリオKY: スクリーンセーバーのコンプリケーション表示／自動ストレージマネージャー =="
expect_contains "KY: clean はスクリーンセーバーコンプリケーション表示なし" "$OUT_A" "スクリーンセーバーのコンプリケーション表示 (screensaver_complications_enabled) = 0"
expect_contains "KY: rooted はスクリーンセーバーコンプリケーション表示を検出" "$OUT_B" "スクリーンセーバーのコンプリケーション表示 (screensaver_complications_enabled) = 1"
expect_contains "KY: clean は自動ストレージマネージャーなし" "$OUT_A" "自動ストレージマネージャー (automatic_storage_manager_enabled) = 0"
expect_contains "KY: rooted は自動ストレージマネージャーを検出" "$OUT_B" "自動ストレージマネージャー (automatic_storage_manager_enabled) = 1"

echo "== シナリオKZ: ユーザー補助の音声説明トラックの既定選択／グローバルアクションパネルの切替可否 =="
expect_contains "KZ: clean は音声説明トラック既定選択なし" "$OUT_A" "ユーザー補助の音声説明トラックの既定選択 (enabled_accessibility_audio_description_by_default) = 0"
expect_contains "KZ: rooted は音声説明トラック既定選択を検出" "$OUT_B" "ユーザー補助の音声説明トラックの既定選択 (enabled_accessibility_audio_description_by_default) = 1"
expect_contains "KZ: clean はグローバルアクションパネル切替不可" "$OUT_A" "グローバルアクションパネルの切替可否 (global_actions_panel_available) = 0"
expect_contains "KZ: rooted はグローバルアクションパネル切替可を検出" "$OUT_B" "グローバルアクションパネルの切替可否 (global_actions_panel_available) = 1"

echo "== シナリオLA: ロック画面で確認済み通知の抑制／メディアコントロールの再開 =="
expect_contains "LA: clean は確認済み通知もロック画面に表示" "$OUT_A" "ロック画面で確認済み通知の抑制 (lock_screen_show_only_unseen_notifications) = 2"
expect_contains "LA: rooted は確認済み通知の抑制を検出" "$OUT_B" "ロック画面で確認済み通知の抑制 (lock_screen_show_only_unseen_notifications) = 1"
expect_contains "LA: clean はメディアコントロール再開なし" "$OUT_A" "メディアコントロールの再開 (qs_media_resumption) = 0"
expect_contains "LA: rooted はメディアコントロール再開を検出" "$OUT_B" "メディアコントロールの再開 (qs_media_resumption) = 1"

echo "== シナリオLB: USBマスストレージ有効時の通知表示／おやすみモード切替時のアップグレード通知表示 =="
expect_contains "LB: clean はUMS通知表示なし" "$OUT_A" "USBマスストレージ有効時の通知表示 (mount_ums_notify_enabled) = 0"
expect_contains "LB: rooted はUMS通知表示を検出" "$OUT_B" "USBマスストレージ有効時の通知表示 (mount_ums_notify_enabled) = 1"
expect_contains "LB: clean はzenアップグレード通知表示なし" "$OUT_A" "おやすみモード切替時のアップグレード通知表示 (show_zen_upgrade_notification) = 0"
expect_contains "LB: rooted はzenアップグレード通知表示を検出" "$OUT_B" "おやすみモード切替時のアップグレード通知表示 (show_zen_upgrade_notification) = 1"

echo "== シナリオLC: USBマスストレージの自動開始／USBマスストレージのホスト検出時通知表示 =="
expect_contains "LC: clean はUMS自動開始なし" "$OUT_A" "USBマスストレージの自動開始 (mount_ums_autostart) = 0"
expect_contains "LC: rooted はUMS自動開始を検出" "$OUT_B" "USBマスストレージの自動開始 (mount_ums_autostart) = 1"
expect_contains "LC: clean はUMSホスト検出時通知表示なし" "$OUT_A" "USBマスストレージのホスト検出時通知表示 (mount_ums_prompt) = 0"
expect_contains "LC: rooted はUMSホスト検出時通知表示を検出" "$OUT_B" "USBマスストレージのホスト検出時通知表示 (mount_ums_prompt) = 1"

echo "== シナリオLD: ストレージマウント時の通知音再生／ウェイク時のアクティブアンロック起動 =="
expect_contains "LD: clean はマウント時通知音再生なし" "$OUT_A" "ストレージマウント時の通知音再生 (mount_play_not_snd) = 0"
expect_contains "LD: rooted はマウント時通知音再生を検出" "$OUT_B" "ストレージマウント時の通知音再生 (mount_play_not_snd) = 1"
expect_contains "LD: clean はウェイク時アクティブアンロック起動なし" "$OUT_A" "ウェイク時のアクティブアンロック起動 (active_unlock_on_wake) = 0"
expect_contains "LD: rooted はウェイク時アクティブアンロック起動を検出" "$OUT_B" "ウェイク時のアクティブアンロック起動 (active_unlock_on_wake) = 1"

echo "== シナリオLE: おやすみモード設定サジェストの表示／おやすみモード設定の未更新状態 =="
expect_contains "LE: clean はおやすみモード設定サジェスト表示なし" "$OUT_A" "おやすみモード設定サジェストの表示 (show_zen_settings_suggestion) = 0"
expect_contains "LE: rooted はおやすみモード設定サジェスト表示を検出" "$OUT_B" "おやすみモード設定サジェストの表示 (show_zen_settings_suggestion) = 1"
expect_contains "LE: clean はおやすみモード設定の未更新状態なし" "$OUT_A" "おやすみモード設定の未更新状態 (zen_settings_updated) = 0"
expect_contains "LE: rooted はおやすみモード設定の未更新状態を検出" "$OUT_B" "おやすみモード設定の未更新状態 (zen_settings_updated) = 1"

echo "== シナリオLF: おやすみモード設定サジェストの表示済み状態／グローバルアクションパネルのデバッグモード =="
expect_contains "LF: clean はおやすみモード設定サジェスト未表示" "$OUT_A" "おやすみモード設定サジェストの表示済み状態 (zen_settings_suggestion_viewed) = 0"
expect_contains "LF: rooted はおやすみモード設定サジェスト表示済みを検出" "$OUT_B" "おやすみモード設定サジェストの表示済み状態 (zen_settings_suggestion_viewed) = 1"
expect_contains "LF: clean はグローバルアクションパネルのデバッグモードなし" "$OUT_A" "グローバルアクションパネルのデバッグモード (global_actions_panel_debug_enabled) = 0"
expect_contains "LF: rooted はグローバルアクションパネルのデバッグモードを検出" "$OUT_B" "グローバルアクションパネルのデバッグモード (global_actions_panel_debug_enabled) = 1"

echo "== シナリオLG: 初回クラッシュダイアログ表示の開発者オプション／生体認証のデバッグモード =="
expect_contains "LG: clean は初回クラッシュダイアログ表示なし" "$OUT_A" "初回クラッシュダイアログ表示の開発者オプション (show_first_crash_dialog_dev_option) = 0"
expect_contains "LG: rooted は初回クラッシュダイアログ表示を検出" "$OUT_B" "初回クラッシュダイアログ表示の開発者オプション (show_first_crash_dialog_dev_option) = 1"
expect_contains "LG: clean は生体認証のデバッグモードなし" "$OUT_A" "生体認証のデバッグモード (biometric_debug_enabled) = 0"
expect_contains "LG: rooted は生体認証のデバッグモードを検出" "$OUT_B" "生体認証のデバッグモード (biometric_debug_enabled) = 1"

echo "== シナリオLH: ウェア向けTalkBackの有効状態／バックアップのプロビジョニング完了状態 =="
expect_contains "LH: clean はウェア向けTalkBackなし" "$OUT_A" "ウェア向けTalkBackの有効状態 (wear_talkback_enabled) = 0"
expect_contains "LH: rooted はウェア向けTalkBackを検出" "$OUT_B" "ウェア向けTalkBackの有効状態 (wear_talkback_enabled) = 1"
expect_contains "LH: clean はバックアップ未プロビジョニング" "$OUT_A" "バックアップのプロビジョニング完了状態 (backup_provisioned) = 0"
expect_contains "LH: rooted はバックアップのプロビジョニング完了を検出" "$OUT_B" "バックアップのプロビジョニング完了状態 (backup_provisioned) = 1"

echo "== シナリオLI: トラストエージェントの初期化完了状態／既知トラストエージェント一覧の初期化完了状態 =="
expect_contains "LI: clean はトラストエージェント未初期化" "$OUT_A" "トラストエージェントの初期化完了状態 (trust_agents_initialized) = 0"
expect_contains "LI: rooted はトラストエージェントの初期化完了を検出" "$OUT_B" "トラストエージェントの初期化完了状態 (trust_agents_initialized) = 1"
expect_contains "LI: clean は既知トラストエージェント一覧未初期化" "$OUT_A" "既知トラストエージェント一覧の初期化完了状態 (known_trust_agents_initialized) = 0"
expect_contains "LI: rooted は既知トラストエージェント一覧の初期化完了を検出" "$OUT_B" "既知トラストエージェント一覧の初期化完了状態 (known_trust_agents_initialized) = 1"

echo "== シナリオLJ: スリープタイムアウト／画面消灯後のロックまでの時間 =="
expect_contains "LJ: clean はスリープタイムアウト無効" "$OUT_A" "スリープタイムアウト (sleep_timeout) = -1"
expect_contains "LJ: rooted はスリープタイムアウトを検出" "$OUT_B" "スリープタイムアウト (sleep_timeout) = 1800000"

echo "== シナリオLK: 画面拡大のスケール／画面拡大の自動更新 =="
expect_contains "LK: clean は画面拡大のスケール既定" "$OUT_A" "画面拡大のスケール (accessibility_display_magnification_scale) = 1"
expect_contains "LK: rooted は画面拡大のスケールを検出" "$OUT_B" "画面拡大のスケール (accessibility_display_magnification_scale) = 2"
expect_contains "LK: clean は画面拡大の自動更新無効" "$OUT_A" "画面拡大の自動更新 (accessibility_display_magnification_auto_update) = 0"
expect_contains "LK: rooted は画面拡大の自動更新を検出" "$OUT_B" "画面拡大の自動更新 (accessibility_display_magnification_auto_update) = 1"

echo "== シナリオLL: ロック画面のカスタム時計フェイス／ドック時の時計フェイス =="
expect_contains "LL: clean はカスタム時計フェイス未設定" "$OUT_A" "ロック画面のカスタム時計フェイス (lock_screen_custom_clock_face) は設定されていません"
expect_contains "LL: rooted はカスタム時計フェイスを検出" "$OUT_B" "ロック画面のカスタム時計フェイス (lock_screen_custom_clock_face) = com.example.clockface"
expect_contains "LL: clean はドック時の時計フェイス未設定" "$OUT_A" "ドック時の時計フェイス (docked_clock_face) は設定されていません"
expect_contains "LL: rooted はドック時の時計フェイスを検出" "$OUT_B" "ドック時の時計フェイス (docked_clock_face) = com.example.dockedclock"

echo "== シナリオLM: ロック画面の所有者情報表示／スクリーンセーバーのコンポーネント =="
echo "== シナリオLN: メディアスキップジェスチャー／電源メニューのロックダウン表示 =="
echo "== シナリオLO: スクリーンセーバーの既定コンポーネント／バックアップトランスポート =="
echo "== シナリオLP: 有効なVRリスナー／アシスタント =="
echo "== シナリオLQ: 有効な印刷サービス／選択中の入力方法サブタイプ =="
echo "== シナリオLR: 入力方法サブタイプの履歴／選択中のスペルチェッカーサブタイプ =="
echo "== シナリオLS: NFC決済の既定コンポーネント／没入モードの確認 =="
echo "== シナリオLT: 資格情報サービス／ロック画面の所有者情報 =="
echo "== シナリオLU: 既定のSMSアプリ／既定のダイヤラーアプリ =="
echo "== シナリオLV: 既定の通話スクリーニングアプリ／緊急アシスタンスアプリ =="
echo "== シナリオLW: 印刷サービス検索URI／決済サービス検索URI =="
echo "== シナリオLX: 自動入力サービス検索URI／通知ポリシーアクセス許可パッケージ =="
echo "== シナリオLY: NFC決済フォアグラウンド優先／キーガードスライスURI =="
echo "== シナリオLZ: 会話ストリップ表示／ニアバイシェアリングスライスURI =="
echo "== シナリオMA: 主要な資格情報サービス／常時接続VPNアプリ =="
echo "== シナリオMB: クイック設定タイルの並び／自動追加済みクイック設定タイル =="
echo "== シナリオMC: ステータスバーアイコンのブラックリスト／有効な通知アシスタント =="
echo "== シナリオMD: 無効化されたシステム入力メソッド／有効なTTSプラグイン =="
echo "== シナリオME: TTSの既定ピッチ／TTSの既定速度 =="
echo "== シナリオMF: 位置情報によるタイムゾーン検出／トラストエージェントのロック延長 =="
echo "== シナリオMX: セルの有効状態／LTEサービスの強制状態 =="
expect_contains "MX: clean はセルが無効" "$OUT_A" "セルの有効状態 (cell_on) = 0"
expect_contains "MX: rooted はセルの有効を検出" "$OUT_B" "セルの有効状態 (cell_on) = 1"
expect_contains "MX: clean はLTEサービスの強制が無効" "$OUT_A" "LTEサービスの強制状態 (lte_service_forced) = 0"
expect_contains "MX: rooted はLTEサービスの強制を検出" "$OUT_B" "LTEサービスの強制状態 (lte_service_forced) = 1"

echo "== シナリオND: ネイティブフラグヘルスチェック／位置情報設定から権限へのリンク =="
expect_contains "ND: clean はネイティブフラグヘルスチェックが無効" "$OUT_A" "ネイティブフラグヘルスチェック (native_flags_health_check_enabled) = 0"
expect_contains "ND: rooted はネイティブフラグヘルスチェックの有効を検出" "$OUT_B" "ネイティブフラグヘルスチェック (native_flags_health_check_enabled) = 1"
expect_contains "ND: clean は位置情報設定から権限へのリンクが無効" "$OUT_A" "位置情報設定から権限へのリンク (location_settings_link_to_permissions_enabled) = 0"
expect_contains "ND: rooted は位置情報設定から権限へのリンクの有効を検出" "$OUT_B" "位置情報設定から権限へのリンク (location_settings_link_to_permissions_enabled) = 1"

echo "== シナリオNE: プロキシ切断時のWi-Fiオン／設定プロバイダの旧バージョン復元スキップ上書き =="
expect_contains "NE: clean はプロキシ切断時のWi-Fiオンが無効" "$OUT_A" "プロキシ切断時のWi-Fiオン (wifi_on_when_proxy_disconnected) = 0"
expect_contains "NE: rooted はプロキシ切断時のWi-Fiオンの有効を検出" "$OUT_B" "プロキシ切断時のWi-Fiオン (wifi_on_when_proxy_disconnected) = 1"
expect_contains "NE: clean は設定プロバイダの旧バージョン復元スキップ上書きが無効" "$OUT_A" "設定プロバイダの旧バージョン復元スキップ上書き (override_settings_provider_restore_any_version) = 0"
expect_contains "NE: rooted は設定プロバイダの旧バージョン復元スキップ上書きの有効を検出" "$OUT_B" "設定プロバイダの旧バージョン復元スキップ上書き (override_settings_provider_restore_any_version) = 1"

echo "== シナリオNF: バグレポート／スマートイルミネート =="
expect_contains "NF: clean はバグレポートが無効" "$OUT_A" "バグレポート (bug_report) = 0"
expect_contains "NF: rooted はバグレポートの有効を検出" "$OUT_B" "バグレポート (bug_report) = 1"
expect_contains "NF: clean はスマートイルミネートが無効" "$OUT_A" "スマートイルミネート (smart_illuminate_enabled) = 0"
expect_contains "NF: rooted はスマートイルミネートの有効を検出" "$OUT_B" "スマートイルミネート (smart_illuminate_enabled) = 1"

echo "== シナリオNG: 自動Wi-Fi／充電中の常時表示無効化 =="
expect_contains "NG: clean は自動Wi-Fiが無効" "$OUT_A" "自動Wi-Fi (auto_wifi) = 0"
expect_contains "NG: rooted は自動Wi-Fiの有効を検出" "$OUT_B" "自動Wi-Fi (auto_wifi) = 1"
expect_contains "NG: clean は充電中の常時表示無効化が無効" "$OUT_A" "充電中の常時表示無効化 (disable_aod_while_plugged) = 0"
expect_contains "NG: rooted は充電中の常時表示無効化の有効を検出" "$OUT_B" "充電中の常時表示無効化 (disable_aod_while_plugged) = 1"

echo "== シナリオNH: アンビエント傾けウェイク／アンビエントタッチウェイク =="
expect_contains "NH: clean はアンビエント傾けウェイクが無効" "$OUT_A" "アンビエント傾けウェイク (ambient_tilt_to_wake) = 0"
expect_contains "NH: rooted はアンビエント傾けウェイクの有効を検出" "$OUT_B" "アンビエント傾けウェイク (ambient_tilt_to_wake) = 1"
expect_contains "NH: clean はアンビエントタッチウェイクが無効" "$OUT_A" "アンビエントタッチウェイク (ambient_touch_to_wake) = 0"
expect_contains "NH: rooted はアンビエントタッチウェイクの有効を検出" "$OUT_B" "アンビエントタッチウェイク (ambient_touch_to_wake) = 1"

echo "== シナリオNI: アンビエント傾けブライト／ドック時アンビエント強制 =="
expect_contains "NI: clean はアンビエント傾けブライトが無効" "$OUT_A" "アンビエント傾けブライト (ambient_tilt_to_bright) = 0"
expect_contains "NI: rooted はアンビエント傾けブライトの有効を検出" "$OUT_B" "アンビエント傾けブライト (ambient_tilt_to_bright) = 1"
expect_contains "NI: clean はドック時アンビエント強制が無効" "$OUT_A" "ドック時アンビエント強制 (ambient_force_when_docked) = 0"
expect_contains "NI: rooted はドック時アンビエント強制の有効を検出" "$OUT_B" "ドック時アンビエント強制 (ambient_force_when_docked) = 1"

echo "== シナリオNJ: アンビエント低ビット／Wear自動再開タイムアウトのユーザー設定 =="
expect_contains "NJ: clean はアンビエント低ビットが無効" "$OUT_A" "アンビエント低ビット (ambient_low_bit_enabled) = 0"
expect_contains "NJ: rooted はアンビエント低ビットの有効を検出" "$OUT_B" "アンビエント低ビット (ambient_low_bit_enabled) = 1"
expect_contains "NJ: clean はWear自動再開タイムアウトのユーザー設定が未設定" "$OUT_A" "Wear自動再開タイムアウトのユーザー設定 (wear_activity_auto_resume_timeout_set_by_user) = 0"
expect_contains "NJ: rooted はWear自動再開タイムアウトのユーザー設定済みを検出" "$OUT_B" "Wear自動再開タイムアウトのユーザー設定 (wear_activity_auto_resume_timeout_set_by_user) = 1"

echo "== シナリオNK: Awareの許可／TAREの有効状態 =="
expect_contains "NK: clean はAwareが許可されていない" "$OUT_A" "Awareの許可 (aware_allowed) = 0"
expect_contains "NK: rooted はAwareの許可を検出" "$OUT_B" "Awareの許可 (aware_allowed) = 1"
expect_contains "NK: clean はTAREが無効" "$OUT_A" "TAREの有効状態 (enable_tare) = 0"
expect_contains "NK: rooted はTAREの有効を検出" "$OUT_B" "TAREの有効状態 (enable_tare) = 1"

echo "== シナリオNL: 位置情報モード／強制ディスプレイ密度 =="
expect_contains "NL: clean は位置情報がオフ" "$OUT_A" "位置情報モード (location_mode) = 0"
expect_contains "NL: rooted は位置情報モードを検出" "$OUT_B" "位置情報モード (location_mode) = 3"
expect_contains "NL: clean は強制ディスプレイ密度が未設定" "$OUT_A" "強制ディスプレイ密度 (display_density_forced) は設定されていません"
expect_contains "NL: rooted は強制ディスプレイ密度を検出" "$OUT_B" "強制ディスプレイ密度 (display_density_forced) = 420"

echo "== シナリオNM: コンテンツフレームレート一致／ダークモードダイアログ表示済み =="
expect_contains "NM: clean はフレームレート切り替えなし" "$OUT_A" "コンテンツフレームレート一致 (match_content_frame_rate) = 0"
expect_contains "NM: rooted は常時フレームレート切り替えを検出" "$OUT_B" "コンテンツフレームレート一致 (match_content_frame_rate) = 2"
expect_contains "NM: clean はダークモードダイアログが未表示" "$OUT_A" "ダークモードダイアログ表示済み (dark_mode_dialog_seen) = 0"
expect_contains "NM: rooted はダークモードダイアログ表示済みを検出" "$OUT_B" "ダークモードダイアログ表示済み (dark_mode_dialog_seen) = 1"

echo "== シナリオNN: セットアップのパーソナライズ状態／位置情報モードの変更元 =="
expect_contains "NN: clean はパーソナライズ未開始" "$OUT_A" "セットアップのパーソナライズ状態 (user_setup_personalization_state) = 0"
expect_contains "NN: rooted はパーソナライズ完了を検出" "$OUT_B" "セットアップのパーソナライズ状態 (user_setup_personalization_state) = 10"
expect_contains "NN: clean は位置情報モードの変更元が不明" "$OUT_A" "位置情報モードの変更元 (location_changer) = 0"
expect_contains "NN: rooted は位置情報モードの変更元を検出" "$OUT_B" "位置情報モードの変更元 (location_changer) = 1"

echo "== シナリオNO: 管理対象プロファイルの連絡先のリモート検索／ポリシーによる自動ストレージマネージャーの無効化 =="
expect_contains "NO: clean はリモート検索が無効" "$OUT_A" "管理対象プロファイルの連絡先のリモート検索 (managed_profile_contact_remote_search) = 0"
expect_contains "NO: rooted はリモート検索を検出" "$OUT_B" "管理対象プロファイルの連絡先のリモート検索 (managed_profile_contact_remote_search) = 1"
expect_contains "NO: clean はポリシー無効化なし" "$OUT_A" "ポリシーによる自動ストレージマネージャーの無効化 (automatic_storage_manager_turned_off_by_policy) = 0"
expect_contains "NO: rooted はポリシー無効化を検出" "$OUT_B" "ポリシーによる自動ストレージマネージャーの無効化 (automatic_storage_manager_turned_off_by_policy) = 1"

echo "== シナリオNP: ユーザー補助ボタンのモード／回転提案の承認回数 =="
expect_contains "NP: clean はボタンがナビゲーションバー表示" "$OUT_A" "ユーザー補助ボタンのモード (accessibility_button_mode) = 0"
expect_contains "NP: rooted はフローティング表示を検出" "$OUT_B" "ユーザー補助ボタンのモード (accessibility_button_mode) = 1"
expect_contains "NP: clean は回転提案の承認なし" "$OUT_A" "回転提案の承認回数 (num_rotation_suggestions_accepted) = 0"
expect_contains "NP: rooted は回転提案の承認を検出" "$OUT_B" "回転提案の承認回数 (num_rotation_suggestions_accepted) = 3"

echo "== シナリオNQ: ペアレンタルコントロールの有効状態／着信音トグルの手動操作回数 =="
expect_contains "NQ: clean はペアレンタルコントロール無効" "$OUT_A" "ペアレンタルコントロールの有効状態 (parental_control_enabled) = 0"
expect_contains "NQ: rooted はペアレンタルコントロール有効を検出" "$OUT_B" "ペアレンタルコントロールの有効状態 (parental_control_enabled) = 1"
expect_contains "NQ: clean は着信音トグルの手動操作なし" "$OUT_A" "着信音トグルの手動操作回数 (manual_ringer_toggle_count) = 0"
expect_contains "NQ: rooted は着信音トグルの手動操作を検出" "$OUT_B" "着信音トグルの手動操作回数 (manual_ringer_toggle_count) = 3"

echo "== シナリオNR: メディアスキップジェスチャーの成功回数／非ジェスチャー操作回数 =="
expect_contains "NR: clean はメディアスキップジェスチャーの成功なし" "$OUT_A" "メディアスキップジェスチャーの成功回数 (skip_gesture_count) = 0"
expect_contains "NR: rooted はメディアスキップジェスチャーの成功を検出" "$OUT_B" "メディアスキップジェスチャーの成功回数 (skip_gesture_count) = 5"
expect_contains "NR: clean はメディアスキップの非ジェスチャー操作なし" "$OUT_A" "メディアスキップの非ジェスチャー操作回数 (skip_touch_count) = 0"
expect_contains "NR: rooted はメディアスキップの非ジェスチャー操作を検出" "$OUT_B" "メディアスキップの非ジェスチャー操作回数 (skip_touch_count) = 7"

echo "== シナリオNS: アラーム消音ジェスチャーの成功回数／タイマー消音ジェスチャーの成功回数 =="
expect_contains "NS: clean はアラーム消音ジェスチャーの成功なし" "$OUT_A" "アラーム消音ジェスチャーの成功回数 (silence_alarms_gesture_count) = 0"
expect_contains "NS: rooted はアラーム消音ジェスチャーの成功を検出" "$OUT_B" "アラーム消音ジェスチャーの成功回数 (silence_alarms_gesture_count) = 4"
expect_contains "NS: clean はタイマー消音ジェスチャーの成功なし" "$OUT_A" "タイマー消音ジェスチャーの成功回数 (silence_timer_gesture_count) = 0"
expect_contains "NS: rooted はタイマー消音ジェスチャーの成功を検出" "$OUT_B" "タイマー消音ジェスチャーの成功回数 (silence_timer_gesture_count) = 6"

echo "== シナリオNT: 通話消音ジェスチャーの成功回数／アラーム消音の非ジェスチャー操作回数 =="
expect_contains "NT: clean は通話消音ジェスチャーの成功なし" "$OUT_A" "通話消音ジェスチャーの成功回数 (silence_call_gesture_count) = 0"
expect_contains "NT: rooted は通話消音ジェスチャーの成功を検出" "$OUT_B" "通話消音ジェスチャーの成功回数 (silence_call_gesture_count) = 3"
expect_contains "NT: clean はアラーム消音の非ジェスチャー操作なし" "$OUT_A" "アラーム消音の非ジェスチャー操作回数 (silence_alarms_touch_count) = 0"
expect_contains "NT: rooted はアラーム消音の非ジェスチャー操作を検出" "$OUT_B" "アラーム消音の非ジェスチャー操作回数 (silence_alarms_touch_count) = 5"

echo "== シナリオNU: タイマー消音の非ジェスチャー操作回数／通話消音の非ジェスチャー操作回数 =="
expect_contains "NU: clean はタイマー消音の非ジェスチャー操作なし" "$OUT_A" "タイマー消音の非ジェスチャー操作回数 (silence_timer_touch_count) = 0"
expect_contains "NU: rooted はタイマー消音の非ジェスチャー操作を検出" "$OUT_B" "タイマー消音の非ジェスチャー操作回数 (silence_timer_touch_count) = 4"
expect_contains "NU: clean は通話消音の非ジェスチャー操作なし" "$OUT_A" "通話消音の非ジェスチャー操作回数 (silence_call_touch_count) = 0"
expect_contains "NU: rooted は通話消音の非ジェスチャー操作を検出" "$OUT_B" "通話消音の非ジェスチャー操作回数 (silence_call_touch_count) = 6"

echo "== シナリオNV: Awareタップ一時停止ジェスチャーの成功回数／タッチ操作回数 =="
expect_contains "NV: clean はAwareタップ一時停止ジェスチャーなし" "$OUT_A" "Awareタップ一時停止ジェスチャーの成功回数 (aware_tap_pause_gesture_count) = 0"
expect_contains "NV: rooted はAwareタップ一時停止ジェスチャーを検出" "$OUT_B" "Awareタップ一時停止ジェスチャーの成功回数 (aware_tap_pause_gesture_count) = 2"
expect_contains "NV: clean はAwareタップ一時停止のタッチ操作なし" "$OUT_A" "Awareタップ一時停止のタッチ操作回数 (aware_tap_pause_touch_count) = 0"
expect_contains "NV: rooted はAwareタップ一時停止のタッチ操作を検出" "$OUT_B" "Awareタップ一時停止のタッチ操作回数 (aware_tap_pause_touch_count) = 5"

echo "== シナリオNW: メディアスキップジェスチャーの方向／片手モードチュートリアルの表示回数 =="
expect_contains "NW: clean はスキップジェスチャーの方向なし" "$OUT_A" "メディアスキップジェスチャーの方向 (skip_gesture_direction) は設定されていません"
expect_contains "NW: rooted はスキップジェスチャーの方向を検出" "$OUT_B" "メディアスキップジェスチャーの方向 (skip_gesture_direction) = 1"
expect_contains "NW: clean は片手モードチュートリアル表示なし" "$OUT_A" "片手モードチュートリアルの表示回数 (one_handed_tutorial_show_count) = 0"
expect_contains "NW: rooted は片手モードチュートリアル表示を検出" "$OUT_B" "片手モードチュートリアルの表示回数 (one_handed_tutorial_show_count) = 3"

echo "== シナリオNX: 片手モードのタイムアウト／バッテリーセーバーの手動有効化回数 =="
expect_contains "NX: clean は片手モードのタイムアウトなし" "$OUT_A" "片手モードのタイムアウト (one_handed_mode_timeout) は設定されていません"
expect_contains "NX: rooted は片手モードのタイムアウトを検出" "$OUT_B" "片手モードのタイムアウト (one_handed_mode_timeout) = 3"
expect_contains "NX: clean はバッテリーセーバー手動有効化なし" "$OUT_A" "バッテリーセーバーの手動有効化回数 (low_power_manual_activation_count) = 0"
expect_contains "NX: rooted はバッテリーセーバー手動有効化を検出" "$OUT_B" "バッテリーセーバーの手動有効化回数 (low_power_manual_activation_count) = 2"

echo "== シナリオNY: 自動ストレージマネージャーのクリア済みバイト数／最終実行時刻 =="
expect_contains "NY: clean はクリア済みバイト数なし" "$OUT_A" "自動ストレージマネージャーのクリア済みバイト数 (automatic_storage_manager_bytes_cleared) = 0"
expect_contains "NY: rooted はクリア済みバイト数を検出" "$OUT_B" "自動ストレージマネージャーのクリア済みバイト数 (automatic_storage_manager_bytes_cleared) = 12345"
expect_contains "NY: clean は最終実行時刻なし" "$OUT_A" "自動ストレージマネージャーの最終実行時刻 (automatic_storage_manager_last_run) は設定されていません"
expect_contains "NY: rooted は最終実行時刻を検出" "$OUT_B" "自動ストレージマネージャーの最終実行時刻 (automatic_storage_manager_last_run) = 1700000000000"

echo "== シナリオNZ: ロック解除インテント／生体認証失敗時のアクティブアンロック起動 =="
expect_contains "NZ: clean はロック解除インテント起動なし" "$OUT_A" "ロック解除インテントでのアクティブアンロック起動 (active_unlock_on_unlock_intent) = 0"
expect_contains "NZ: rooted はロック解除インテント起動を検出" "$OUT_B" "ロック解除インテントでのアクティブアンロック起動 (active_unlock_on_unlock_intent) = 1"
expect_contains "NZ: clean は生体認証失敗時起動なし" "$OUT_A" "生体認証失敗時のアクティブアンロック起動 (active_unlock_on_biometric_fail) = 0"
expect_contains "NZ: rooted は生体認証失敗時起動を検出" "$OUT_B" "生体認証失敗時のアクティブアンロック起動 (active_unlock_on_biometric_fail) = 1"

echo "== シナリオPI: 非表示のTV入力／TV入力のカスタムラベル =="
expect_contains "PI: clean は非表示TV入力が未設定" "$OUT_A" "非表示のTV入力 (tv_input_hidden_inputs) は設定されていません"
expect_contains "PI: rooted は非表示TV入力を検出" "$OUT_B" "非表示のTV入力 (tv_input_hidden_inputs) = com.example.tv/.TvInputService"
expect_contains "PI: clean はTV入力カスタムラベルが未設定" "$OUT_A" "TV入力のカスタムラベル (tv_input_custom_labels) は設定されていません"
expect_contains "PI: rooted はTV入力カスタムラベルを検出" "$OUT_B" "TV入力のカスタムラベル (tv_input_custom_labels) = com.example.tv/.TvInputService,MyLabel"

echo "== シナリオPJ: 側面指紋のキガード電源ウィンドウ／生体認証プロンプト電源ウィンドウ =="
expect_contains "PJ: clean はキガード電源ウィンドウが未設定" "$OUT_A" "側面指紋のキガード電源ウィンドウ (fingerprint_side_fps_kg_power_window) は設定されていません"
expect_contains "PJ: rooted はキガード電源ウィンドウを検出" "$OUT_B" "側面指紋のキガード電源ウィンドウ (fingerprint_side_fps_kg_power_window) = 500"
expect_contains "PJ: clean は生体認証プロンプト電源ウィンドウが未設定" "$OUT_A" "側面指紋の生体認証プロンプト電源ウィンドウ (fingerprint_side_fps_bp_power_window) は設定されていません"
expect_contains "PJ: rooted は生体認証プロンプト電源ウィンドウを検出" "$OUT_B" "側面指紋の生体認証プロンプト電源ウィンドウ (fingerprint_side_fps_bp_power_window) = 600"

echo "== シナリオPK: 側面指紋の登録タップウィンドウ／認証ダウンタイム =="
expect_contains "PK: clean は登録タップウィンドウが未設定" "$OUT_A" "側面指紋の登録タップウィンドウ (fingerprint_side_fps_enroll_tap_window) は設定されていません"
expect_contains "PK: rooted は登録タップウィンドウを検出" "$OUT_B" "側面指紋の登録タップウィンドウ (fingerprint_side_fps_enroll_tap_window) = 700"
expect_contains "PK: clean は認証ダウンタイムが未設定" "$OUT_A" "側面指紋の認証ダウンタイム (fingerprint_side_fps_auth_downtime) は設定されていません"
expect_contains "PK: rooted は認証ダウンタイムを検出" "$OUT_B" "側面指紋の認証ダウンタイム (fingerprint_side_fps_auth_downtime) = 800"

echo "== シナリオPL: グローバル検索のプロモート対象ソース数／最大表示結果数 =="
expect_contains "PL: clean はプロモート対象ソース数が未設定" "$OUT_A" "グローバル検索のプロモート対象ソース数 (search_num_promoted_sources) は設定されていません"
expect_contains "PL: rooted はプロモート対象ソース数を検出" "$OUT_B" "グローバル検索のプロモート対象ソース数 (search_num_promoted_sources) = 3"
expect_contains "PL: clean は最大表示結果数が未設定" "$OUT_A" "グローバル検索の最大表示結果数 (search_max_results_to_display) は設定されていません"
expect_contains "PL: rooted は最大表示結果数を検出" "$OUT_B" "グローバル検索の最大表示結果数 (search_max_results_to_display) = 30"

echo "== シナリオPM: グローバル検索のソース別最大結果数／Web検索結果上書き上限数 =="
expect_contains "PM: clean はソース別最大結果数が未設定" "$OUT_A" "グローバル検索のソース別最大結果数 (search_max_results_per_source) は設定されていません"
expect_contains "PM: rooted はソース別最大結果数を検出" "$OUT_B" "グローバル検索のソース別最大結果数 (search_max_results_per_source) = 10"
expect_contains "PM: clean はWeb検索結果上書き上限数が未設定" "$OUT_A" "グローバル検索のWeb検索結果上書き上限数 (search_web_results_override_limit) は設定されていません"
expect_contains "PM: rooted はWeb検索結果上書き上限数を検出" "$OUT_B" "グローバル検索のWeb検索結果上書き上限数 (search_web_results_override_limit) = 20"

echo "== シナリオPN: グローバル検索のプロモートソース応答待機期限／検索候補クエリ中止タイムアウト =="
expect_contains "PN: clean はプロモートソース応答待機期限が未設定" "$OUT_A" "グローバル検索のプロモートソース応答待機期限 (search_promoted_source_deadline_millis) は設定されていません"
expect_contains "PN: rooted はプロモートソース応答待機期限を検出" "$OUT_B" "グローバル検索のプロモートソース応答待機期限 (search_promoted_source_deadline_millis) = 1000"
expect_contains "PN: clean は検索候補クエリ中止タイムアウトが未設定" "$OUT_A" "グローバル検索の検索候補クエリ中止タイムアウト (search_source_timeout_millis) は設定されていません"
expect_contains "PN: rooted は検索候補クエリ中止タイムアウトを検出" "$OUT_B" "グローバル検索の検索候補クエリ中止タイムアウト (search_source_timeout_millis) = 5000"

echo "== シナリオPO: グローバル検索の前回結果表示の最大時間／ショートカット用ログデータの最大保持期間 =="
expect_contains "PO: clean は前回結果表示の最大時間が未設定" "$OUT_A" "グローバル検索の前回結果表示の最大時間 (search_prefill_millis) は設定されていません"
expect_contains "PO: rooted は前回結果表示の最大時間を検出" "$OUT_B" "グローバル検索の前回結果表示の最大時間 (search_prefill_millis) = 250"
expect_contains "PO: clean はショートカット用ログデータの最大保持期間が未設定" "$OUT_A" "グローバル検索のショートカット用ログデータの最大保持期間 (search_max_stat_age_millis) は設定されていません"
expect_contains "PO: rooted はショートカット用ログデータの最大保持期間を検出" "$OUT_B" "グローバル検索のショートカット用ログデータの最大保持期間 (search_max_stat_age_millis) = 86400000"

echo "== シナリオPP: グローバル検索のソースランキング用ログデータの最大保持期間／ソースランキングに必要な最小表示回数 =="
expect_contains "PP: clean はソースランキング用ログデータの最大保持期間が未設定" "$OUT_A" "グローバル検索のソースランキング用ログデータの最大保持期間 (search_max_source_event_age_millis) は設定されていません"
expect_contains "PP: rooted はソースランキング用ログデータの最大保持期間を検出" "$OUT_B" "グローバル検索のソースランキング用ログデータの最大保持期間 (search_max_source_event_age_millis) = 604800000"
expect_contains "PP: clean はソースランキングに必要な最小表示回数が未設定" "$OUT_A" "グローバル検索のソースランキングに必要な最小表示回数 (search_min_impressions_for_source_ranking) は設定されていません"
expect_contains "PP: rooted はソースランキングに必要な最小表示回数を検出" "$OUT_B" "グローバル検索のソースランキングに必要な最小表示回数 (search_min_impressions_for_source_ranking) = 5"

echo "== シナリオPQ: グローバル検索のソースランキングに必要な最小クリック数／表示するショートカットの最大数 =="
expect_contains "PQ: clean はソースランキングに必要な最小クリック数が未設定" "$OUT_A" "グローバル検索のソースランキングに必要な最小クリック数 (search_min_clicks_for_source_ranking) は設定されていません"
expect_contains "PQ: rooted はソースランキングに必要な最小クリック数を検出" "$OUT_B" "グローバル検索のソースランキングに必要な最小クリック数 (search_min_clicks_for_source_ranking) = 3"
expect_contains "PQ: clean は表示するショートカットの最大数が未設定" "$OUT_A" "グローバル検索で表示するショートカットの最大数 (search_max_shortcuts_returned) は設定されていません"
expect_contains "PQ: rooted は表示するショートカットの最大数を検出" "$OUT_B" "グローバル検索で表示するショートカットの最大数 (search_max_shortcuts_returned) = 10"

echo "== シナリオPR: グローバル検索の候補クエリ用スレッドプールのコアサイズ／最大サイズ =="
expect_contains "PR: clean は候補クエリ用スレッドプールのコアサイズが未設定" "$OUT_A" "グローバル検索の候補クエリ用スレッドプールのコアサイズ (search_query_thread_core_pool_size) は設定されていません"
expect_contains "PR: rooted は候補クエリ用スレッドプールのコアサイズを検出" "$OUT_B" "グローバル検索の候補クエリ用スレッドプールのコアサイズ (search_query_thread_core_pool_size) = 4"
expect_contains "PR: clean は候補クエリ用スレッドプールの最大サイズが未設定" "$OUT_A" "グローバル検索の候補クエリ用スレッドプールの最大サイズ (search_query_thread_max_pool_size) は設定されていません"
expect_contains "PR: rooted は候補クエリ用スレッドプールの最大サイズを検出" "$OUT_B" "グローバル検索の候補クエリ用スレッドプールの最大サイズ (search_query_thread_max_pool_size) = 8"

echo "== シナリオPS: グローバル検索のショートカット更新用スレッドプールのコアサイズ／最大サイズ =="
expect_contains "PS: clean はショートカット更新用スレッドプールのコアサイズが未設定" "$OUT_A" "グローバル検索のショートカット更新用スレッドプールのコアサイズ (search_shortcut_refresh_core_pool_size) は設定されていません"
expect_contains "PS: rooted はショートカット更新用スレッドプールのコアサイズを検出" "$OUT_B" "グローバル検索のショートカット更新用スレッドプールのコアサイズ (search_shortcut_refresh_core_pool_size) = 2"
expect_contains "PS: clean はショートカット更新用スレッドプールの最大サイズが未設定" "$OUT_A" "グローバル検索のショートカット更新用スレッドプールの最大サイズ (search_shortcut_refresh_max_pool_size) は設定されていません"
expect_contains "PS: rooted はショートカット更新用スレッドプールの最大サイズを検出" "$OUT_B" "グローバル検索のショートカット更新用スレッドプールの最大サイズ (search_shortcut_refresh_max_pool_size) = 6"

echo "== シナリオPT: グローバル検索のスレッドプールの余剰スレッド保持時間／ソース別同時候補クエリ上限 =="
expect_contains "PT: clean は余剰スレッド保持時間が未設定" "$OUT_A" "グローバル検索のスレッドプールの余剰スレッド保持時間 (search_thread_keepalive_seconds) は設定されていません"
expect_contains "PT: rooted は余剰スレッド保持時間を検出" "$OUT_B" "グローバル検索のスレッドプールの余剰スレッド保持時間 (search_thread_keepalive_seconds) = 60"
expect_contains "PT: clean はソース別同時候補クエリ上限が未設定" "$OUT_A" "グローバル検索のソース別同時候補クエリ上限 (search_per_source_concurrent_query_limit) は設定されていません"
expect_contains "PT: rooted はソース別同時候補クエリ上限を検出" "$OUT_B" "グローバル検索のソース別同時候補クエリ上限 (search_per_source_concurrent_query_limit) = 4"

echo "== シナリオPU: セットアップウィザードの最終表示バージョン／ユーザーが選択したグローバル検索プロバイダ =="
expect_contains "PU: clean は最終表示バージョンが未設定" "$OUT_A" "セットアップウィザードの最終表示バージョン (last_setup_shown) は設定されていません"
expect_contains "PU: rooted は最終表示バージョンを検出" "$OUT_B" "セットアップウィザードの最終表示バージョン (last_setup_shown) = 3"
expect_contains "PU: clean はグローバル検索プロバイダが未設定" "$OUT_A" "ユーザーが選択したグローバル検索プロバイダ (search_global_search_activity) は設定されていません"
expect_contains "PU: rooted はグローバル検索プロバイダを検出" "$OUT_B" "ユーザーが選択したグローバル検索プロバイダ (search_global_search_activity) = com.android.quicksearchbox/.SearchActivity"

echo "== シナリオPX: アダプティブ接続の有効状態／サイレントモードの手動有効化の継続時間 =="
expect_contains "PX: clean はアダプティブ接続が未取得" "$OUT_A" "アダプティブ接続（ネットワーク自動切替）の有効状態 (adaptive_connectivity_enabled): 値が取得できませんでした"
expect_contains "PX: rooted はアダプティブ接続を検出" "$OUT_B" "アダプティブ接続（ネットワーク自動切替）の有効状態 (adaptive_connectivity_enabled) = 1"
expect_contains "PX: clean は継続時間が未取得" "$OUT_A" "サイレントモード（おやすみモード）の手動有効化の継続時間 (zen_duration): 値が取得できませんでした"
expect_contains "PX: rooted は継続時間を検出" "$OUT_B" "サイレントモード（おやすみモード）の手動有効化の継続時間 (zen_duration) = 60"

echo "== シナリオQB: お気に入り会話のバブル化／追加バッテリーセーバー警告の確認済み状態 =="
expect_contains "QB: clean はバブル化が未取得" "$OUT_A" "お気に入り会話のバブル化 (bubble_important_conversations): 値が取得できませんでした"
expect_contains "QB: rooted はバブル化を検出" "$OUT_B" "お気に入り会話のバブル化 (bubble_important_conversations) = 1"
expect_contains "QB: clean は警告確認済み状態が未取得" "$OUT_A" "追加バッテリーセーバー警告の確認済み状態 (extra_low_power_warning_acknowledged): 値が取得できませんでした"
expect_contains "QB: rooted は警告確認済み状態を検出" "$OUT_B" "追加バッテリーセーバー警告の確認済み状態 (extra_low_power_warning_acknowledged) = 1"

echo "== シナリオQC: テーマカスタマイズのオーバーレイパッケージ指定／ニアバイシェアリングの提供コンポーネント =="
expect_contains "QC: clean はテーマカスタマイズ指定なし" "$OUT_A" "テーマカスタマイズのオーバーレイパッケージ指定 (theme_customization_overlay_packages) は設定されていません"
expect_contains "QC: rooted はテーマカスタマイズ指定を検出" "$OUT_B" "テーマカスタマイズのオーバーレイパッケージ指定 (theme_customization_overlay_packages) = {theme_style:EXPRESSIVE}"
expect_contains "QC: clean はニアバイシェアリング提供コンポーネントなし" "$OUT_A" "ニアバイシェアリングの提供コンポーネント (nearby_sharing_component) は設定されていません"
expect_contains "QC: rooted はニアバイシェアリング提供コンポーネントを検出" "$OUT_B" "ニアバイシェアリングの提供コンポーネント (nearby_sharing_component) = com.example.nearby/.NearbySharingService"

echo "== シナリオQD: ユーザー補助ボタンの対象コンポーネント／Fast Pair保存済みデバイスページの提供コンポーネント =="
expect_contains "QD: clean はユーザー補助ボタン対象コンポーネントなし" "$OUT_A" "ユーザー補助ボタンの対象コンポーネント (accessibility_button_target_component) は設定されていません"
expect_contains "QD: rooted はユーザー補助ボタン対象コンポーネントを検出" "$OUT_B" "ユーザー補助ボタンの対象コンポーネント (accessibility_button_target_component) = com.example.a11y/.AccessibilityButtonService"
expect_contains "QD: clean はFast Pair提供コンポーネントなし" "$OUT_A" "Fast Pair保存済みデバイスページの提供コンポーネント (nearby_fast_pair_settings_devices_component) は設定されていません"
expect_contains "QD: rooted はFast Pair提供コンポーネントを検出" "$OUT_B" "Fast Pair保存済みデバイスページの提供コンポーネント (nearby_fast_pair_settings_devices_component) = com.example.fastpair/.FastPairDevicesService"

echo "== シナリオQE: 設定アプリのクラス名／アンビエントコンテキスト同意要求コンポーネント =="
expect_contains "QE: clean は設定アプリクラス名なし" "$OUT_A" "設定アプリのクラス名 (settings_classname) は設定されていません"
expect_contains "QE: rooted は設定アプリクラス名を検出" "$OUT_B" "設定アプリのクラス名 (settings_classname) = com.example.settings/.SettingsActivity"
expect_contains "QE: clean はアンビエントコンテキスト同意要求コンポーネントなし" "$OUT_A" "アンビエントコンテキスト同意要求コンポーネント (ambient_context_consent_component) は設定されていません"
expect_contains "QE: rooted はアンビエントコンテキスト同意要求コンポーネントを検出" "$OUT_B" "アンビエントコンテキスト同意要求コンポーネント (ambient_context_consent_component) = com.example.ambient/.AmbientContextConsentService"

echo "== シナリオQF: 既定の音声入力方法／CMASメッセージ配信先の追加パッケージ =="
expect_contains "QF: clean は既定の音声入力方法なし" "$OUT_A" "既定の音声入力方法 (default_voice_input_method) は設定されていません"
expect_contains "QF: rooted は既定の音声入力方法を検出" "$OUT_B" "既定の音声入力方法 (default_voice_input_method) = com.example.voiceime/.VoiceInputService"
expect_contains "QF: clean はCMASメッセージ配信先の追加パッケージなし" "$OUT_A" "CMASメッセージ配信先の追加パッケージ (cmas_additional_broadcast_pkg) は設定されていません"
expect_contains "QF: rooted はCMASメッセージ配信先の追加パッケージを検出" "$OUT_B" "CMASメッセージ配信先の追加パッケージ (cmas_additional_broadcast_pkg) = com.example.cmas"

echo "== シナリオQG: 有効な位置情報プロバイダー／ロギングID =="
expect_contains "QG: clean は有効な位置情報プロバイダーなし" "$OUT_A" "有効な位置情報プロバイダー (location_providers_allowed) は設定されていません"
expect_contains "QG: rooted は有効な位置情報プロバイダーを検出" "$OUT_B" "有効な位置情報プロバイダー (location_providers_allowed) = gps,network"
expect_contains "QG: clean はロギングIDなし" "$OUT_A" "ロギングID (logging_id) は設定されていません"
expect_contains "QG: rooted はロギングIDを検出" "$OUT_B" "ロギングID (logging_id) = 0123456789abcdef"

echo "== シナリオQH: 常時接続VPNロックダウンの許可リスト／フル復元前にデータを消去するパッケージ =="
expect_contains "QH: clean は常時接続VPNロックダウンの許可リストなし" "$OUT_A" "常時接続VPNロックダウンの許可リスト (always_on_vpn_lockdown_whitelist) は設定されていません"
expect_contains "QH: rooted は常時接続VPNロックダウンの許可リストを検出" "$OUT_B" "常時接続VPNロックダウンの許可リスト (always_on_vpn_lockdown_whitelist) = com.example.vpnallowed"
expect_contains "QH: clean はフル復元前にデータを消去するパッケージなし" "$OUT_A" "フル復元前にデータを消去するパッケージ (packages_to_clear_data_before_full_restore) は設定されていません"
expect_contains "QH: rooted はフル復元前にデータを消去するパッケージを検出" "$OUT_B" "フル復元前にデータを消去するパッケージ (packages_to_clear_data_before_full_restore) = com.example.clearpkg"

echo "== シナリオQI: 自動入力ユーザーデータの最大カテゴリ数／最大値長 =="
expect_contains "QI: clean は自動入力ユーザーデータの最大カテゴリ数なし" "$OUT_A" "自動入力ユーザーデータの最大カテゴリ数 (autofill_user_data_max_category_count) は設定されていません"
expect_contains "QI: rooted は自動入力ユーザーデータの最大カテゴリ数を検出" "$OUT_B" "自動入力ユーザーデータの最大カテゴリ数 (autofill_user_data_max_category_count) = 10"
expect_contains "QI: clean は自動入力ユーザーデータの最大値長なし" "$OUT_A" "自動入力ユーザーデータの最大値長 (autofill_user_data_max_value_length) は設定されていません"
expect_contains "QI: rooted は自動入力ユーザーデータの最大値長を検出" "$OUT_B" "自動入力ユーザーデータの最大値長 (autofill_user_data_max_value_length) = 1000"

echo "== シナリオQJ: 自動入力ユーザーデータの最大ユーザーデータサイズ／最小値長 =="
expect_contains "QJ: clean は自動入力ユーザーデータの最大ユーザーデータサイズなし" "$OUT_A" "自動入力ユーザーデータの最大ユーザーデータサイズ (autofill_user_data_max_user_data_size) は設定されていません"
expect_contains "QJ: rooted は自動入力ユーザーデータの最大ユーザーデータサイズを検出" "$OUT_B" "自動入力ユーザーデータの最大ユーザーデータサイズ (autofill_user_data_max_user_data_size) = 500"
expect_contains "QJ: clean は自動入力ユーザーデータの最小値長なし" "$OUT_A" "自動入力ユーザーデータの最小値長 (autofill_user_data_min_value_length) は設定されていません"
expect_contains "QJ: rooted は自動入力ユーザーデータの最小値長を検出" "$OUT_B" "自動入力ユーザーデータの最小値長 (autofill_user_data_min_value_length) = 3"

echo "== シナリオQK: 生体認証（弱）のフラグ／ドック設定の状態 =="
expect_contains "QK: clean は生体認証（弱）のフラグなし" "$OUT_A" "生体認証（弱）のフラグ (lock_biometric_weak_flags) は設定されていません"
expect_contains "QK: rooted は生体認証（弱）のフラグを検出" "$OUT_B" "生体認証（弱）のフラグ (lock_biometric_weak_flags) = 1"
expect_contains "QK: clean はドック設定の状態なし" "$OUT_A" "ドック設定の状態 (dock_setup_state) は設定されていません"
expect_contains "QK: rooted はドック設定の状態を検出" "$OUT_B" "ドック設定の状態 (dock_setup_state) = 2"

echo "== シナリオQL: キャリアアプリ処理済みSDKバージョン／バックアップマネージャーの定数 =="
expect_contains "QL: clean はキャリアアプリ処理済みSDKバージョンなし" "$OUT_A" "キャリアアプリ処理済みSDKバージョン (carrier_apps_handled) は設定されていません"
expect_contains "QL: rooted はキャリアアプリ処理済みSDKバージョンを検出" "$OUT_B" "キャリアアプリ処理済みSDKバージョン (carrier_apps_handled) = 36"
expect_contains "QL: clean はバックアップマネージャーの定数なし" "$OUT_A" "バックアップマネージャーの定数 (backup_manager_constants) は設定されていません"
expect_contains "QL: rooted はバックアップマネージャーの定数を検出" "$OUT_B" "バックアップマネージャーの定数 (backup_manager_constants) = key_value_backup_required_network_type=1"

echo "== シナリオQM: デバイスのペアリング状態／ドックユーザへの切替タイムアウト =="
expect_contains "QM: clean はデバイスのペアリング状態なし" "$OUT_A" "デバイスのペアリング状態 (device_paired) は設定されていません"
expect_contains "QM: rooted はデバイスのペアリング状態を検出" "$OUT_B" "デバイスのペアリング状態 (device_paired) = 1"
expect_contains "QM: clean はドックユーザへの切替タイムアウトなし" "$OUT_A" "ドックユーザへの切替タイムアウト (timeout_to_dock_user) は設定されていません"
expect_contains "QM: rooted はドックユーザへの切替タイムアウトを検出" "$OUT_B" "ドックユーザへの切替タイムアウト (timeout_to_dock_user) = 300000"

echo "== シナリオQN: Binder呼び出し統計／Looper統計 =="
expect_contains "QN: clean はBinder呼び出し統計なし" "$OUT_A" "Binder呼び出し統計 (binder_calls_stats) は設定されていません"
expect_contains "QN: rooted はBinder呼び出し統計を検出" "$OUT_B" "Binder呼び出し統計 (binder_calls_stats) = enabled=true"
expect_contains "QN: clean はLooper統計なし" "$OUT_A" "Looper統計 (looper_stats) は設定されていません"
expect_contains "QN: rooted はLooper統計を検出" "$OUT_B" "Looper統計 (looper_stats) = enabled=true"

echo "== シナリオQO: 設定データベースのダウングレード理由／作成時のビルドID =="
expect_contains "QO: clean は設定データベースのダウングレード理由なし" "$OUT_A" "設定データベースのダウングレード理由 (database_downgrade_reason) は設定されていません"
expect_contains "QO: rooted は設定データベースのダウングレード理由を検出" "$OUT_B" "設定データベースのダウングレード理由 (database_downgrade_reason) = fixture-downgrade"
expect_contains "QO: clean は設定データベース作成時のビルドIDなし" "$OUT_A" "設定データベース作成時のビルドID (database_creation_buildid) は設定されていません"
expect_contains "QO: rooted は設定データベース作成時のビルドIDを検出" "$OUT_B" "設定データベース作成時のビルドID (database_creation_buildid) = UP1A.231005.007"

echo "== シナリオQP: グローバルHTTPプロキシ設定／キャリアアプリ名一覧 =="
expect_contains "QP: clean はグローバルHTTPプロキシ設定なし" "$OUT_A" "グローバルHTTPプロキシ設定 (set_global_http_proxy) は設定されていません"
expect_contains "QP: rooted はグローバルHTTPプロキシ設定を検出" "$OUT_B" "グローバルHTTPプロキシ設定 (set_global_http_proxy) = 1"
expect_contains "QP: clean はキャリアアプリ名一覧なし" "$OUT_A" "キャリアアプリ名一覧 (carrier_app_names) は設定されていません"
expect_contains "QP: rooted はキャリアアプリ名一覧を検出" "$OUT_B" "キャリアアプリ名一覧 (carrier_app_names) = com.example.carrier:Carrier App"

echo "== シナリオQR: セットアップのスキップ状態／初期設定で選択したロケール =="
expect_contains "QR: clean はセットアップのスキップ状態なし" "$OUT_A" "セットアップのスキップ状態 (setup_skipped) は設定されていません"
expect_contains "QR: rooted はセットアップのスキップ状態を検出" "$OUT_B" "セットアップのスキップ状態 (setup_skipped) = 1"
expect_contains "QR: clean は初期設定ロケールなし" "$OUT_A" "初期設定で選択したロケール (setup_locale) は設定されていません"
expect_contains "QR: rooted は初期設定ロケールを検出" "$OUT_B" "初期設定で選択したロケール (setup_locale) = ja-JP"

echo "== シナリオQS: バッテリー放電サイクルの記録しきい値／高温警告の表示温度 =="
expect_contains "QS: clean は放電サイクルしきい値なし" "$OUT_A" "バッテリー放電サイクルの記録しきい値 (battery_discharge_threshold) は設定されていません"
expect_contains "QS: rooted は放電サイクルしきい値を検出" "$OUT_B" "バッテリー放電サイクルの記録しきい値 (battery_discharge_threshold) = 20"
expect_contains "QS: clean は高温警告温度なし" "$OUT_A" "高温警告の表示温度 (warning_temperature) は設定されていません"
expect_contains "QS: rooted は高温警告温度を検出" "$OUT_B" "高温警告の表示温度 (warning_temperature) = 520"

echo "== シナリオQT: 通知エンキューの上限レート／高度なバッテリー使用量 =="
expect_contains "QT: clean は通知エンキュー上限レートなし" "$OUT_A" "通知エンキューの上限レート (max_notification_enqueue_rate) は設定されていません"
expect_contains "QT: rooted は通知エンキュー上限レートを検出" "$OUT_B" "通知エンキューの上限レート (max_notification_enqueue_rate) = 5"
expect_contains "QT: clean は高度なバッテリー使用量なし" "$OUT_A" "高度なバッテリー使用量 (advanced_battery_usage_amount) は設定されていません"
expect_contains "QT: rooted は高度なバッテリー使用量を検出" "$OUT_B" "高度なバッテリー使用量 (advanced_battery_usage_amount) = 80"

echo "== シナリオQU: 通知ブロックヘルパーの連続却下上限／カーネルCPUスレッド統計 =="
expect_contains "QU: clean は連続却下上限なし" "$OUT_A" "通知ブロックヘルパーの連続却下上限 (blocking_helper_streak_limit) は設定されていません"
expect_contains "QU: rooted は連続却下上限を検出" "$OUT_B" "通知ブロックヘルパーの連続却下上限 (blocking_helper_streak_limit) = 3"
expect_contains "QU: clean はカーネルCPUスレッド統計なし" "$OUT_A" "カーネルCPUスレッド統計 (kernel_cpu_thread_reader) は設定されていません"
expect_contains "QU: rooted はカーネルCPUスレッド統計を検出" "$OUT_B" "カーネルCPUスレッド統計 (kernel_cpu_thread_reader) = enabled=true"

echo "== シナリオQV: アプリ時間制限の使用ソース／物理スロットで有効なサブスクリプション =="
expect_contains "QV: clean は使用ソースなし" "$OUT_A" "アプリ時間制限の使用ソース (app_time_limit_usage_source) は設定されていません"
expect_contains "QV: rooted は使用ソースを検出" "$OUT_B" "アプリ時間制限の使用ソース (app_time_limit_usage_source) = 1"
expect_contains "QV: clean は有効なサブスクリプションなし" "$OUT_A" "物理スロットで有効なサブスクリプション (enabled_subscription_for_slot) は設定されていません"
expect_contains "QV: rooted は有効なサブスクリプションを検出" "$OUT_B" "物理スロットで有効なサブスクリプション (enabled_subscription_for_slot) = 1"

echo "== シナリオQW: 平均放電時間／ネットワーク位置情報への同意 =="
expect_contains "QW: clean は平均放電時間なし" "$OUT_A" "平均放電時間 (average_time_to_discharge) は設定されていません"
expect_contains "QW: rooted は平均放電時間を検出" "$OUT_B" "平均放電時間 (average_time_to_discharge) = 123456789"
expect_contains "QW: clean はネットワーク位置情報への同意なし" "$OUT_A" "ネットワーク位置情報への同意 (network_location_opt_in) は設定されていません"
expect_contains "QW: rooted はネットワーク位置情報への同意を検出" "$OUT_B" "ネットワーク位置情報への同意 (network_location_opt_in) = 1"

echo "== シナリオQX: 放電サイクル記録の放電時間しきい値／充電状態更新の遅延 =="
expect_contains "QX: clean は放電時間しきい値なし" "$OUT_A" "放電サイクル記録の放電時間しきい値 (battery_discharge_duration_threshold) は設定されていません"
expect_contains "QX: rooted は放電時間しきい値を検出" "$OUT_B" "放電サイクル記録の放電時間しきい値 (battery_discharge_duration_threshold) = 3600"
expect_contains "QX: clean は充電状態更新の遅延なし" "$OUT_A" "充電状態更新の遅延 (battery_charging_state_update_delay) は設定されていません"
expect_contains "QX: rooted は充電状態更新の遅延を検出" "$OUT_B" "充電状態更新の遅延 (battery_charging_state_update_delay) = 60000"

echo "== シナリオQY: 通知スヌーズの選択肢／通知内スマートリプライのフラグ =="
expect_contains "QY: clean はスヌーズ選択肢なし" "$OUT_A" "通知スヌーズの選択肢 (notification_snooze_options) は設定されていません"
expect_contains "QY: rooted はスヌーズ選択肢を検出" "$OUT_B" "通知スヌーズの選択肢 (notification_snooze_options) = 15,60,240"
expect_contains "QY: clean はスマートリプライのフラグなし" "$OUT_A" "通知内スマートリプライのフラグ (smart_replies_in_notifications_flags) は設定されていません"
expect_contains "QY: rooted はスマートリプライのフラグを検出" "$OUT_B" "通知内スマートリプライのフラグ (smart_replies_in_notifications_flags) = generate_replies=true"

echo "== シナリオQZ: 通知内スマート提案のフラグ／おやすみモード =="
expect_contains "QZ: clean はスマート提案のフラグなし" "$OUT_A" "通知内スマート提案のフラグ (smart_suggestions_in_notifications_flags) は設定されていません"
expect_contains "QZ: rooted はスマート提案のフラグを検出" "$OUT_B" "通知内スマート提案のフラグ (smart_suggestions_in_notifications_flags) = enabled=true"
expect_contains "QZ: clean はおやすみモードなし" "$OUT_A" "おやすみモード (bedtime_mode) は設定されていません"
expect_contains "QZ: rooted はおやすみモードを検出" "$OUT_B" "おやすみモード (bedtime_mode) = 1"

echo "== シナリオRA: 支払いトークンの有無／スマートリプライの有効状態 =="
expect_contains "RA: clean は支払いトークンなし" "$OUT_A" "支払いトークンの有無 (has_pay_tokens) は設定されていません"
expect_contains "RA: rooted は支払いトークンを検出" "$OUT_B" "支払いトークンの有無 (has_pay_tokens) = 1"
expect_contains "RA: clean はスマートリプライなし" "$OUT_A" "スマートリプライの有効状態 (smart_replies_enabled) は設定されていません"
expect_contains "RA: rooted はスマートリプライを検出" "$OUT_B" "スマートリプライの有効状態 (smart_replies_enabled) = 1"

echo "== シナリオRB: オープンWi-Fi接続アプリ／Wi-Fi省電力モードまでの時間 =="
expect_contains "RB: clean はオープンWi-Fi接続アプリなし" "$OUT_A" "オープンWi-Fi接続アプリ (use_open_wifi_package) は設定されていません"
expect_contains "RB: rooted はオープンWi-Fi接続アプリを検出" "$OUT_B" "オープンWi-Fi接続アプリ (use_open_wifi_package) = com.example.openwifi"
expect_contains "RB: clean はWi-Fi省電力時間なし" "$OUT_A" "Wi-Fi省電力モードまでの時間 (wifi_power_save) は設定されていません"
expect_contains "RB: rooted はWi-Fi省電力時間を検出" "$OUT_B" "Wi-Fi省電力モードまでの時間 (wifi_power_save) = 5"

echo "== シナリオRC: ハードおやすみモード／GMSチェックインのタイムアウト =="
expect_contains "RC: clean はハードおやすみモードなし" "$OUT_A" "ハードおやすみモード (bedtime_hard_mode) は設定されていません"
expect_contains "RC: rooted はハードおやすみモードを検出" "$OUT_B" "ハードおやすみモード (bedtime_hard_mode) = 1"
expect_contains "RC: clean はGMSチェックインタイムアウトなし" "$OUT_A" "GMSチェックインのタイムアウト (gms_checkin_timeout_min) は設定されていません"
expect_contains "RC: rooted はGMSチェックインタイムアウトを検出" "$OUT_B" "GMSチェックインのタイムアウト (gms_checkin_timeout_min) = 30"

echo "== シナリオRD: 画面焼き付き保護／クールダウンモード =="
expect_contains "RD: clean は画面焼き付き保護なし" "$OUT_A" "画面焼き付き保護 (burn_in_protection) は設定されていません"
expect_contains "RD: rooted は画面焼き付き保護を検出" "$OUT_B" "画面焼き付き保護 (burn_in_protection) = 1"
expect_contains "RD: clean はクールダウンモードなし" "$OUT_A" "クールダウンモード (cooldown_mode_on) は設定されていません"
expect_contains "RD: rooted はクールダウンモードを検出" "$OUT_B" "クールダウンモード (cooldown_mode_on) = 1"

echo "== シナリオRE: 既定バイブレーション／全言語サポート =="
expect_contains "RE: clean は既定バイブレーションパターンなし" "$OUT_A" "既定のバイブレーションパターン (default_vibration) は設定されていません"
expect_contains "RE: rooted は既定バイブレーションパターンを検出" "$OUT_B" "既定のバイブレーションパターン (default_vibration) = 1"
expect_contains "RE: clean は全言語サポートなし" "$OUT_A" "全言語サポート (enable_all_languages) は設定されていません"
expect_contains "RE: rooted は全言語サポートを検出" "$OUT_B" "全言語サポート (enable_all_languages) = 1"

echo "== シナリオRF: ロック画面の状態／画面ロック解除音 =="
expect_contains "RF: clean はロック画面の状態なし" "$OUT_A" "ロック画面の状態 (lock_screen_state) は設定されていません"
expect_contains "RF: rooted はロック画面の状態を検出" "$OUT_B" "ロック画面の状態 (lock_screen_state) = 1"
expect_contains "RF: clean は画面ロック解除音の有効状態なし" "$OUT_A" "画面ロック解除音の有効状態 (screen_unlock_sound_enabled) は設定されていません"
expect_contains "RF: rooted は画面ロック解除音の有効状態を検出" "$OUT_B" "画面ロック解除音の有効状態 (screen_unlock_sound_enabled) = 1"

echo "== シナリオRG: ウェットモード／RSBウェイク機能 =="
expect_contains "RG: clean はウェットモードの有効状態なし" "$OUT_A" "ウェットモードの有効状態 (wet_mode_on) は設定されていません"
expect_contains "RG: rooted はウェットモードの有効状態を検出" "$OUT_B" "ウェットモードの有効状態 (wet_mode_on) = 1"
expect_contains "RG: clean はRSBウェイク機能の有効状態なし" "$OUT_A" "RSBウェイク機能の有効状態 (rsb_wake_enabled) は設定されていません"
expect_contains "RG: rooted はRSBウェイク機能の有効状態を検出" "$OUT_B" "RSBウェイク機能の有効状態 (rsb_wake_enabled) = 1"

echo "== シナリオRH: ジェスチャー機能／アンゲイズ =="
expect_contains "RH: clean はジェスチャー機能の有効状態なし" "$OUT_A" "ジェスチャー機能の有効状態 (master_gestures_enabled) は設定されていません"
expect_contains "RH: rooted はジェスチャー機能の有効状態を検出" "$OUT_B" "ジェスチャー機能の有効状態 (master_gestures_enabled) = 1"
expect_contains "RH: clean はアンゲイズの有効状態なし" "$OUT_A" "アンゲイズの有効状態 (ungaze_enabled) は設定されていません"
expect_contains "RH: rooted はアンゲイズの有効状態を検出" "$OUT_B" "アンゲイズの有効状態 (ungaze_enabled) = 1"

echo "== シナリオRI: システムユーザーロック時のユーザー切替／タッチを覆う不透明度の上限 =="
expect_contains "RI: clean はユーザー切替許可なし" "$OUT_A" "システムユーザーロック時のユーザー切替許可 (allow_user_switching_when_system_user_locked) は設定されていません"
expect_contains "RI: rooted はユーザー切替許可を検出" "$OUT_B" "システムユーザーロック時のユーザー切替許可 (allow_user_switching_when_system_user_locked) = 1"
expect_contains "RI: clean はタッチを覆う不透明度の上限なし" "$OUT_A" "タッチを覆う不透明度の上限 (maximum_obscuring_opacity_for_touch) は設定されていません"
expect_contains "RI: rooted はタッチを覆う不透明度の上限を検出" "$OUT_B" "タッチを覆う不透明度の上限 (maximum_obscuring_opacity_for_touch) = 0.8"

echo "== シナリオRJ: 統合位置情報／最後に要求された通話転送アクション =="
expect_contains "RJ: clean は統合位置情報の有効状態なし" "$OUT_A" "統合位置情報の有効状態 (combined_location_enable) は設定されていません"
expect_contains "RJ: rooted は統合位置情報の有効状態を検出" "$OUT_B" "統合位置情報の有効状態 (combined_location_enable) = 1"
expect_contains "RJ: clean は通話転送アクションなし" "$OUT_A" "最後に要求された通話転送アクション (last_call_forward_action) は設定されていません"
expect_contains "RJ: rooted は通話転送アクションを検出" "$OUT_B" "最後に要求された通話転送アクション (last_call_forward_action) = 1"

echo "== シナリオRK: アンビエント表示／モバイル信号検出 =="
expect_contains "RK: clean はアンビエント表示の有効状態なし" "$OUT_A" "アンビエント表示の有効状態 (ambient_enabled) は設定されていません"
expect_contains "RK: rooted はアンビエント表示の有効状態を検出" "$OUT_B" "アンビエント表示の有効状態 (ambient_enabled) = 1"
expect_contains "RK: clean はモバイル信号検出の設定なし" "$OUT_A" "モバイル信号検出の設定 (mobile_signal_detector) は設定されていません"
expect_contains "RK: rooted はモバイル信号検出の設定を検出" "$OUT_B" "モバイル信号検出の設定 (mobile_signal_detector) = 1"

echo "== シナリオRL: ウォッチの自動時刻／自動タイムゾーン =="
expect_contains "RL: clean はウォッチの自動時刻設定なし" "$OUT_A" "ウォッチの自動時刻設定 (clockwork_auto_time) は設定されていません"
expect_contains "RL: rooted はウォッチの自動時刻設定を検出" "$OUT_B" "ウォッチの自動時刻設定 (clockwork_auto_time) = 1"
expect_contains "RL: clean はウォッチの自動タイムゾーン設定なし" "$OUT_A" "ウォッチの自動タイムゾーン設定 (clockwork_auto_time_zone) は設定されていません"
expect_contains "RL: rooted はウォッチの自動タイムゾーン設定を検出" "$OUT_B" "ウォッチの自動タイムゾーン設定 (clockwork_auto_time_zone) = 1"

echo "== シナリオRM: ウォッチのホーム準備状態／24時間表示設定 =="
expect_contains "RM: clean はウォッチのホーム準備状態なし" "$OUT_A" "ウォッチのホーム準備状態 (clockwork_home_ready) は設定されていません"
expect_contains "RM: rooted はウォッチのホーム準備状態を検出" "$OUT_B" "ウォッチのホーム準備状態 (clockwork_home_ready) = 1"
expect_contains "RM: clean はウォッチの24時間表示設定なし" "$OUT_A" "ウォッチの24時間表示設定 (clockwork_24hr_time) は設定されていません"
expect_contains "RM: rooted はウォッチの24時間表示設定を検出" "$OUT_B" "ウォッチの24時間表示設定 (clockwork_24hr_time) = 1"

echo "== シナリオRN: Wear OSのバージョン文字列／Android Wearのシステムバージョン =="
expect_contains "RN: clean はWear OSのバージョン文字列なし" "$OUT_A" "Wear OSのバージョン文字列 (wear_os_version_string) は設定されていません"
expect_contains "RN: rooted はWear OSのバージョン文字列を検出" "$OUT_B" "Wear OSのバージョン文字列 (wear_os_version_string) = 5.1"
expect_contains "RN: clean はAndroid Wearのシステムバージョンなし" "$OUT_A" "Android Wearのシステムバージョン (android_wear_version) は設定されていません"
expect_contains "RN: rooted はAndroid Wearのシステムバージョンを検出" "$OUT_B" "Android Wearのシステムバージョン (android_wear_version) = 2.0"

echo "== シナリオRO: Android Wearのシステムエディション／WearプラットフォームのMR番号 =="
expect_contains "RO: clean はAndroid Wearのシステムエディションなし" "$OUT_A" "Android Wearのシステムエディション (android_wear_system_edition) は設定されていません"
expect_contains "RO: rooted はAndroid Wearのシステムエディションを検出" "$OUT_B" "Android Wearのシステムエディション (android_wear_system_edition) = 1"
expect_contains "RO: clean はWearプラットフォームのMR番号なし" "$OUT_A" "WearプラットフォームのMR番号 (wear_platform_mr_number) は設定されていません"
expect_contains "RO: rooted はWearプラットフォームのMR番号を検出" "$OUT_B" "WearプラットフォームのMR番号 (wear_platform_mr_number) = 3"

echo "== シナリオRP: Wearのシステム機能／ペアリング先デバイスのOS種別 =="
expect_contains "RP: clean はWearのシステム機能なし" "$OUT_A" "Wearのシステム機能 (system_capabilities) は設定されていません"
expect_contains "RP: rooted はWearのシステム機能を検出" "$OUT_B" "Wearのシステム機能 (system_capabilities) = 1"
expect_contains "RP: clean はペアリング先デバイスのOS種別なし" "$OUT_A" "ペアリング先デバイスのOS種別 (paired_device_os_type) は設定されていません"
expect_contains "RP: rooted はペアリング先デバイスのOS種別を検出" "$OUT_B" "ペアリング先デバイスのOS種別 (paired_device_os_type) = 1"

echo "== シナリオRQ: コンパニオンのBLEロール／コンパニオン端末のOSバージョン =="
expect_contains "RQ: clean はコンパニオンのBLEロールなし" "$OUT_A" "コンパニオンのBLEロール (companion_ble_role) は設定されていません"
expect_contains "RQ: rooted はコンパニオンのBLEロールを検出" "$OUT_B" "コンパニオンのBLEロール (companion_ble_role) = 1"
expect_contains "RQ: clean はコンパニオン端末のOSバージョンなし" "$OUT_A" "コンパニオン端末のOSバージョン (wear_companion_os_version) は設定されていません"
expect_contains "RQ: rooted はコンパニオン端末のOSバージョンを検出" "$OUT_B" "コンパニオン端末のOSバージョン (wear_companion_os_version) = 14"

echo "== シナリオRR: コンパニオン端末名／コンパニオンアプリ名 =="
expect_contains "RR: clean はコンパニオン端末名なし" "$OUT_A" "コンパニオン端末名 (companion_bt_name) は設定されていません"
expect_contains "RR: rooted はコンパニオン端末名を検出" "$OUT_B" "コンパニオン端末名 (companion_bt_name) = MyPhone"
expect_contains "RR: clean はコンパニオンアプリ名なし" "$OUT_A" "コンパニオンアプリ名 (wear_companion_app_name) は設定されていません"
expect_contains "RR: rooted はコンパニオンアプリ名を検出" "$OUT_B" "コンパニオンアプリ名 (wear_companion_app_name) = WearOS"

echo "== シナリオRS: メディアコントロールUIパッケージ名／メディアセッションパッケージ名 =="
expect_contains "RS: clean はメディアコントロールUIパッケージ名なし" "$OUT_A" "メディアコントロールUIパッケージ名 (wear_media_controls_package) は設定されていません"
expect_contains "RS: rooted はメディアコントロールUIパッケージ名を検出" "$OUT_B" "メディアコントロールUIパッケージ名 (wear_media_controls_package) = com.example.mediacontrols"
expect_contains "RS: clean はメディアセッションパッケージ名なし" "$OUT_A" "メディアセッションパッケージ名 (wear_media_sessions_package) は設定されていません"
expect_contains "RS: rooted はメディアセッションパッケージ名を検出" "$OUT_B" "メディアセッションパッケージ名 (wear_media_sessions_package) = com.example.mediasessions"

echo "== シナリオRT: OEMセットアップのバージョン／OEMセットアップ完了状態 =="
expect_contains "RT: clean はOEMセットアップのバージョンなし" "$OUT_A" "OEMセットアップのバージョン (oem_setup_version) は設定されていません"
expect_contains "RT: rooted はOEMセットアップのバージョンを検出" "$OUT_B" "OEMセットアップのバージョン (oem_setup_version) = 2"
expect_contains "RT: clean はOEMセットアップ完了状態なし" "$OUT_A" "OEMセットアップ完了状態 (oem_setup_completed_status) は設定されていません"
expect_contains "RT: rooted はOEMセットアップ完了状態を検出" "$OUT_B" "OEMセットアップ完了状態 (oem_setup_completed_status) = 1"

echo "== シナリオRU: 充電中のアンビエントモードのタイムアウト（分）／手首の向きモード =="
expect_contains "RU: clean は充電中のアンビエントモードのタイムアウトなし" "$OUT_A" "充電中のアンビエントモードのタイムアウト（分） (ambient_plugged_timeout_min) は設定されていません"
expect_contains "RU: rooted は充電中のアンビエントモードのタイムアウトを検出" "$OUT_B" "充電中のアンビエントモードのタイムアウト（分） (ambient_plugged_timeout_min) = 30"
expect_contains "RU: clean は手首の向きモードなし" "$OUT_A" "手首の向きモード (wear_wrist_orientation_mode) は設定されていません"
expect_contains "RU: rooted は手首の向きモードを検出" "$OUT_B" "手首の向きモード (wear_wrist_orientation_mode) = 2"

echo "== シナリオRV: カスタム前景色／カスタム背景色 =="
expect_contains "RV: clean はカスタム前景色なし" "$OUT_A" "カスタム前景色 (custom_foreground_color) は設定されていません"
expect_contains "RV: rooted はカスタム前景色を検出" "$OUT_B" "カスタム前景色 (custom_foreground_color) = 16711680"
expect_contains "RV: clean はカスタム背景色なし" "$OUT_A" "カスタム背景色 (custom_background_color) は設定されていません"
expect_contains "RV: rooted はカスタム背景色を検出" "$OUT_B" "カスタム背景色 (custom_background_color) = 255"

echo "== シナリオRW: 電話切替の状態／電話切替のサポート状態 =="
expect_contains "RW: clean は電話切替の状態なし" "$OUT_A" "電話切替の状態 (phone_switching_status) は設定されていません"
expect_contains "RW: rooted は電話切替の状態を検出" "$OUT_B" "電話切替の状態 (phone_switching_status) = 1"
expect_contains "RW: clean は電話切替のサポート状態なし" "$OUT_A" "電話切替のサポート状態 (phone_switching_supported) は設定されていません"
expect_contains "RW: rooted は電話切替のサポート状態を検出" "$OUT_B" "電話切替のサポート状態 (phone_switching_supported) = 1"

echo "== シナリオRX: バッテリーセーバーモード／充電サウンドの有効状態 =="
expect_contains "RX: clean はバッテリーセーバーモードなし" "$OUT_A" "バッテリーセーバーモード (battery_saver_mode) は設定されていません"
expect_contains "RX: rooted はバッテリーセーバーモードを検出" "$OUT_B" "バッテリーセーバーモード (battery_saver_mode) = 1"
expect_contains "RX: clean は充電サウンドの有効状態なし" "$OUT_A" "充電サウンドの有効状態 (wear_charging_sounds_enabled) は設定されていません"
expect_contains "RX: rooted は充電サウンドの有効状態を検出" "$OUT_B" "充電サウンドの有効状態 (wear_charging_sounds_enabled) = 1"

echo "== シナリオRY: Google Mail表記への切替／片手モード時のキーガード表示側 =="
expect_contains "RY: clean はGoogle Mail表記への切替なし" "$OUT_A" "Google Mail表記への切替 (use_google_mail) は設定されていません"
expect_contains "RY: rooted はGoogle Mail表記への切替を検出" "$OUT_B" "Google Mail表記への切替 (use_google_mail) = 1"
expect_contains "RY: clean は片手モード時のキーガード表示側なし" "$OUT_A" "片手モード時のキーガード表示側 (one_handed_keyguard_side) は設定されていません"
expect_contains "RY: rooted は片手モード時のキーガード表示側を検出" "$OUT_B" "片手モード時のキーガード表示側 (one_handed_keyguard_side) = 1"

echo "== シナリオRZ: NITZ信号の復元保持時間／WebViewデータ削減プロキシキー =="
expect_contains "RZ: clean はNITZ信号の復元保持時間なし" "$OUT_A" "NITZ信号の復元保持時間 (nitz_network_disconnect_retention) は設定されていません"
expect_contains "RZ: rooted はNITZ信号の復元保持時間を検出" "$OUT_B" "NITZ信号の復元保持時間 (nitz_network_disconnect_retention) = 1"
expect_contains "RZ: clean はWebViewデータ削減プロキシキーなし" "$OUT_A" "WebViewデータ削減プロキシキー (webview_data_reduction_proxy_key) は設定されていません"
expect_contains "RZ: rooted はWebViewデータ削減プロキシキーを検出" "$OUT_B" "WebViewデータ削減プロキシキー (webview_data_reduction_proxy_key) = 1"

echo "== シナリオSA: 体から離れた時のミュート／サイドボタンの有無 =="
expect_contains "SA: clean は体から離れた時のミュートなし" "$OUT_A" "体から離れた時のミュート (obtain_mute_when_off_body) は設定されていません"
expect_contains "SA: rooted は体から離れた時のミュートを検出" "$OUT_B" "体から離れた時のミュート (obtain_mute_when_off_body) = 1"
expect_contains "SA: clean はサイドボタンの有無なし" "$OUT_A" "サイドボタンの有無 (side_button) は設定されていません"
expect_contains "SA: rooted はサイドボタンの有無を検出" "$OUT_B" "サイドボタンの有無 (side_button) = 1"

echo "== シナリオSB: アンビエント低ビットモード（開発者向け）／HFPクライアント設定 =="
expect_contains "SB: clean はアンビエント低ビットモード（開発者向け）なし" "$OUT_A" "アンビエント低ビットモード（開発者向け） (ambient_low_bit_enabled_dev) は設定されていません"
expect_contains "SB: rooted はアンビエント低ビットモード（開発者向け）を検出" "$OUT_B" "アンビエント低ビットモード（開発者向け） (ambient_low_bit_enabled_dev) = 1"
expect_contains "SB: clean はHFPクライアント設定なし" "$OUT_A" "HFPクライアント設定 (user_hfp_client_setting) は設定されていません"
expect_contains "SB: rooted はHFPクライアント設定を検出" "$OUT_B" "HFPクライアント設定 (user_hfp_client_setting) = 1"

echo "== シナリオSC: 電源＋音量アップのキーチョード上書き／権限レビュー通知の状態 =="
expect_contains "SC: clean は電源＋音量アップのキーチョード上書きなし" "$OUT_A" "電源＋音量アップのキーチョード上書き (key_chord_power_volume_up) は設定されていません"
expect_contains "SC: rooted は電源＋音量アップのキーチョード上書きを検出" "$OUT_B" "電源＋音量アップのキーチョード上書き (key_chord_power_volume_up) = 1"
expect_contains "SC: clean は権限レビュー通知の状態なし" "$OUT_A" "権限レビュー通知の状態 (review_permissions_notification_state) は設定されていません"
expect_contains "SC: rooted は権限レビュー通知の状態を検出" "$OUT_B" "権限レビュー通知の状態 (review_permissions_notification_state) = 1"

echo "== シナリオSD: Wear OSシステムUIのメインアクティビティ／RTLスワイプで閉じる開発者設定 =="
expect_contains "SD: clean はWear OSシステムUIのメインアクティビティなし" "$OUT_A" "Wear OSシステムUIのメインアクティビティ (clockwork_sysui_main_activity) は設定されていません"
expect_contains "SD: rooted はWear OSシステムUIのメインアクティビティを検出" "$OUT_B" "Wear OSシステムUIのメインアクティビティ (clockwork_sysui_main_activity) = 1"
expect_contains "SD: clean はRTLスワイプで閉じる開発者設定なし" "$OUT_A" "RTLスワイプで閉じる開発者設定 (rtl_swipe_to_dismiss_enabled_dev) は設定されていません"
expect_contains "SD: rooted はRTLスワイプで閉じる開発者設定を検出" "$OUT_B" "RTLスワイプで閉じる開発者設定 (rtl_swipe_to_dismiss_enabled_dev) = 1"

echo "== シナリオSE: Wear OSシステムUIのパッケージ名／長押しアシスタント起動設定 =="
expect_contains "SE: clean はWear OSシステムUIのパッケージ名なし" "$OUT_A" "Wear OSシステムUIのパッケージ名 (clockwork_sysui_package) は設定されていません"
expect_contains "SE: rooted はWear OSシステムUIのパッケージ名を検出" "$OUT_B" "Wear OSシステムUIのパッケージ名 (clockwork_sysui_package) = 1"
expect_contains "SE: clean は長押しアシスタント起動設定なし" "$OUT_A" "長押しでアシスタントを起動するWear OS設定 (clockwork_long_press_to_assistant_enabled) は設定されていません"
expect_contains "SE: rooted は長押しアシスタント起動設定を検出" "$OUT_B" "長押しでアシスタントを起動するWear OS設定 (clockwork_long_press_to_assistant_enabled) = 1"

echo "== シナリオSF: ウォッチフェイスの分解可能性／ユーザー補助バイブレーション速度 =="
expect_contains "SF: clean はウォッチフェイス分解可能性なし" "$OUT_A" "現在のウォッチフェイスの分解可能性 (current_watchface_decomposable) は設定されていません"
expect_contains "SF: rooted はウォッチフェイス分解可能性を検出" "$OUT_B" "現在のウォッチフェイスの分解可能性 (current_watchface_decomposable) = 1"
expect_contains "SF: clean はバイブレーション速度なし" "$OUT_A" "ユーザー補助のバイブレーション速度 (vibration_speed) は設定されていません"
expect_contains "SF: rooted はバイブレーション速度を検出" "$OUT_B" "ユーザー補助のバイブレーション速度 (vibration_speed) = 1"

echo "== シナリオSG: ユーザー補助バイブレーションウォッチの有効状態／バイブレーションの種別 =="
expect_contains "SG: clean はバイブレーションウォッチ有効状態なし" "$OUT_A" "ユーザー補助バイブレーションウォッチの有効状態 (a11y_vibration_watch_enabled) は設定されていません"
expect_contains "SG: rooted はバイブレーションウォッチ有効状態を検出" "$OUT_B" "ユーザー補助バイブレーションウォッチの有効状態 (a11y_vibration_watch_enabled) = 1"
expect_contains "SG: clean はバイブレーション種別なし" "$OUT_A" "ユーザー補助バイブレーションの種別 (a11y_vibration_watch_type) は設定されていません"
expect_contains "SG: rooted はバイブレーション種別を検出" "$OUT_B" "ユーザー補助バイブレーションの種別 (a11y_vibration_watch_type) = 1"

echo "== シナリオSH: アクティビティ自動再開のアンビエント上限時間／Wear OSデータ移行の状態 =="
expect_contains "SH: clean は自動再開上限時間なし" "$OUT_A" "アクティビティ自動再開のアンビエント上限時間 (wear_activity_auto_resume_timeout_ms) は設定されていません"
expect_contains "SH: rooted は自動再開上限時間を検出" "$OUT_B" "アクティビティ自動再開のアンビエント上限時間 (wear_activity_auto_resume_timeout_ms) = 1"
expect_contains "SH: clean はデータ移行状態なし" "$OUT_A" "Wear OSデータ移行の状態 (upgrade_data_migration_status) は設定されていません"
expect_contains "SH: rooted はデータ移行状態を検出" "$OUT_B" "Wear OSデータ移行の状態 (upgrade_data_migration_status) = 1"

echo "== シナリオSI: テザリング設定の状態／画面消灯までの時間 =="
expect_contains "SI: clean はテザリング設定状態なし" "$OUT_A" "テザリング設定の状態 (tethered_config_state) は設定されていません"
expect_contains "SI: rooted はテザリング設定状態を検出" "$OUT_B" "テザリング設定の状態 (tethered_config_state) = 1"
expect_contains "SI: clean は画面消灯時間なし" "$OUT_A" "画面消灯までの時間 (screen_off_timeout) は設定されていません"
expect_contains "SI: rooted は画面消灯時間を検出" "$OUT_B" "画面消灯までの時間 (screen_off_timeout) = 30000"

echo "== シナリオSJ: 画面の明るさ／加速度センサーによる画面回転 =="
expect_contains "SJ: clean は画面の明るさなし" "$OUT_A" "画面の明るさ (screen_brightness) は設定されていません"
expect_contains "SJ: rooted は画面の明るさを検出" "$OUT_B" "画面の明るさ (screen_brightness) = 128"
expect_contains "SJ: clean は画面回転設定なし" "$OUT_A" "加速度センサーによる画面回転 (accelerometer_rotation) は設定されていません"
expect_contains "SJ: rooted は画面回転設定を検出" "$OUT_B" "加速度センサーによる画面回転 (accelerometer_rotation) = 1"

echo "== シナリオSK: 画面の明るさモード／既定の画面回転 =="
expect_contains "SK: clean は明るさモードなし" "$OUT_A" "画面の明るさモード (screen_brightness_mode) は設定されていません"
expect_contains "SK: rooted は明るさモードを検出" "$OUT_B" "画面の明るさモード (screen_brightness_mode) = 1"
expect_contains "SK: clean は既定の画面回転なし" "$OUT_A" "既定の画面回転 (user_rotation) は設定されていません"
expect_contains "SK: rooted は既定の画面回転を検出" "$OUT_B" "既定の画面回転 (user_rotation) = 0"

echo "== シナリオSL: 音効果の有効状態／時刻表示形式 =="
expect_contains "SL: clean は音効果なし" "$OUT_A" "音効果の有効状態 (sound_effects_enabled) は設定されていません"
expect_contains "SL: rooted は音効果を検出" "$OUT_B" "音効果の有効状態 (sound_effects_enabled) = 1"
expect_contains "SL: clean は時刻表示形式なし" "$OUT_A" "時刻表示形式 (time_12_24) は設定されていません"
expect_contains "SL: rooted は時刻表示形式を検出" "$OUT_B" "時刻表示形式 (time_12_24) = 24"

echo "== シナリオSM: 触覚フィードバックの有効状態／ロック画面の音の有効状態 =="
expect_contains "SM: clean は触覚フィードバックなし" "$OUT_A" "触覚フィードバックの有効状態 (haptic_feedback_enabled) は設定されていません"
expect_contains "SM: rooted は触覚フィードバックを検出" "$OUT_B" "触覚フィードバックの有効状態 (haptic_feedback_enabled) = 1"
expect_contains "SM: clean はロック画面の音なし" "$OUT_A" "ロック画面の音の有効状態 (lockscreen_sounds_enabled) は設定されていません"
expect_contains "SM: rooted はロック画面の音を検出" "$OUT_B" "ロック画面の音の有効状態 (lockscreen_sounds_enabled) = 1"

echo "== シナリオSN: キー押下表示の有効状態／ポインター速度 =="
expect_contains "SN: clean はキー押下表示なし" "$OUT_A" "キー押下表示の有効状態 (show_key_presses) は設定されていません"
expect_contains "SN: rooted はキー押下表示を検出" "$OUT_B" "キー押下表示の有効状態 (show_key_presses) = 1"
expect_contains "SN: clean はポインター速度なし" "$OUT_A" "ポインター速度 (pointer_speed) は設定されていません"
expect_contains "SN: rooted はポインター速度を検出" "$OUT_B" "ポインター速度 (pointer_speed) = 1"

echo "== シナリオSO: タッチパッドのポインター速度／ナチュラルスクロール =="
expect_contains "SO: clean はタッチパッドのポインター速度なし" "$OUT_A" "タッチパッドのポインター速度 (touchpad_pointer_speed) は設定されていません"
expect_contains "SO: rooted はタッチパッドのポインター速度を検出" "$OUT_B" "タッチパッドのポインター速度 (touchpad_pointer_speed) = 1"
expect_contains "SO: clean はナチュラルスクロールなし" "$OUT_A" "タッチパッドのナチュラルスクロールの有効状態 (touchpad_natural_scrolling) は設定されていません"
expect_contains "SO: rooted はナチュラルスクロールを検出" "$OUT_B" "タッチパッドのナチュラルスクロールの有効状態 (touchpad_natural_scrolling) = 1"

echo "== シナリオSP: タッチパッドのタップでクリック／右クリックゾーン =="
expect_contains "SP: clean はタップでクリックなし" "$OUT_A" "タッチパッドのタップでクリック (touchpad_tap_to_click) は設定されていません"
expect_contains "SP: rooted はタップでクリックを検出" "$OUT_B" "タッチパッドのタップでクリック (touchpad_tap_to_click) = 1"
expect_contains "SP: clean は右クリックゾーンなし" "$OUT_A" "タッチパッドの右クリックゾーン (touchpad_right_click_zone) は設定されていません"
expect_contains "SP: rooted は右クリックゾーンを検出" "$OUT_B" "タッチパッドの右クリックゾーン (touchpad_right_click_zone) = 1"

echo "== シナリオSQ: アプリ固定／イースターエッグモード =="
expect_contains "SQ: clean はアプリ固定なし" "$OUT_A" "アプリ固定 (lock_to_app_enabled) は設定されていません"
expect_contains "SQ: rooted はアプリ固定を検出" "$OUT_B" "アプリ固定 (lock_to_app_enabled) = 1"
expect_contains "SQ: clean はイースターエッグモードなし" "$OUT_A" "イースターエッグモード (egg_mode) は設定されていません"
expect_contains "SQ: rooted はイースターエッグモードを検出" "$OUT_B" "イースターエッグモード (egg_mode) = 1"

echo "== シナリオSR: フォントスケール／日付形式 =="
expect_contains "SR: clean はフォントスケールなし" "$OUT_A" "フォントスケール (font_scale) は設定されていません"
expect_contains "SR: rooted はフォントスケールを検出" "$OUT_B" "フォントスケール (font_scale) = 1"
expect_contains "SR: clean は日付形式なし" "$OUT_A" "日付形式 (date_format) は設定されていません"
expect_contains "SR: rooted は日付形式を検出" "$OUT_B" "日付形式 (date_format) = 1"

echo "== シナリオSS: 着信時バイブレーション／DTMFトーン =="
expect_contains "SS: clean は着信時バイブレーションなし" "$OUT_A" "着信時バイブレーション (vibrate_when_ringing) は設定されていません"
expect_contains "SS: rooted は着信時バイブレーションを検出" "$OUT_B" "着信時バイブレーション (vibrate_when_ringing) = 1"
expect_contains "SS: clean はDTMFトーンなし" "$OUT_A" "DTMFトーン (dtmf_tone) は設定されていません"
expect_contains "SS: rooted はDTMFトーンを検出" "$OUT_B" "DTMFトーン (dtmf_tone) = 1"

echo "== シナリオST: 画面の減光／ディスプレイの色モード =="
expect_contains "ST: clean は画面の減光なし" "$OUT_A" "画面の減光 (dim_screen) は設定されていません"
expect_contains "ST: rooted は画面の減光を検出" "$OUT_B" "画面の減光 (dim_screen) = 1"
expect_contains "ST: clean はディスプレイの色モードなし" "$OUT_A" "ディスプレイの色モード (display_color_mode) は設定されていません"
expect_contains "ST: rooted はディスプレイの色モードを検出" "$OUT_B" "ディスプレイの色モード (display_color_mode) = 1"

echo "== シナリオSU: 画面の明るさ（小数値）／自動明るさ調整 =="
expect_contains "SU: clean は画面の明るさ（小数値）なし" "$OUT_A" "画面の明るさ（小数値） (screen_brightness_float) は設定されていません"
expect_contains "SU: rooted は画面の明るさ（小数値）を検出" "$OUT_B" "画面の明るさ（小数値） (screen_brightness_float) = 1"
expect_contains "SU: clean は自動明るさ調整なし" "$OUT_A" "自動明るさ調整 (screen_auto_brightness_adj) は設定されていません"
expect_contains "SU: rooted は自動明るさ調整を検出" "$OUT_B" "自動明るさ調整 (screen_auto_brightness_adj) = 1"

echo "== シナリオSV: カメラフラッシュ通知／画面フラッシュ通知 =="
expect_contains "SV: clean はカメラフラッシュ通知なし" "$OUT_A" "カメラフラッシュ通知 (camera_flash_notification) は設定されていません"
expect_contains "SV: rooted はカメラフラッシュ通知を検出" "$OUT_B" "カメラフラッシュ通知 (camera_flash_notification) = 1"
expect_contains "SV: clean は画面フラッシュ通知なし" "$OUT_A" "画面フラッシュ通知 (screen_flash_notification) は設定されていません"
expect_contains "SV: rooted は画面フラッシュ通知を検出" "$OUT_B" "画面フラッシュ通知 (screen_flash_notification) = 1"

echo "== シナリオSW: 通知音／アラーム音 =="
expect_contains "SW: clean は通知音なし" "$OUT_A" "通知音 (notification_sound) は設定されていません"
expect_contains "SW: rooted は通知音を検出" "$OUT_B" "通知音 (notification_sound) = content://media/internal/audio/media/10"
expect_contains "SW: clean はアラーム音なし" "$OUT_A" "アラーム音 (alarm_alert) は設定されていません"
expect_contains "SW: rooted はアラーム音を検出" "$OUT_B" "アラーム音 (alarm_alert) = content://media/internal/audio/media/20"

echo "== シナリオSX: 着信音／自動置換 =="
expect_contains "SX: clean は着信音なし" "$OUT_A" "着信音 (ringtone) は設定されていません"
expect_contains "SX: rooted は着信音を検出" "$OUT_B" "着信音 (ringtone) = content://media/internal/audio/media/30"
expect_contains "SX: clean は自動置換なし" "$OUT_A" "自動置換 (auto_replace) は設定されていません"
expect_contains "SX: rooted は自動置換を検出" "$OUT_B" "自動置換 (auto_replace) = 1"

echo "== シナリオSY: アラーム音量／通知音量 =="
expect_contains "SY: clean はアラーム音量なし" "$OUT_A" "アラーム音量 (volume_alarm) は設定されていません"
expect_contains "SY: rooted はアラーム音量を検出" "$OUT_B" "アラーム音量 (volume_alarm) = 5"
expect_contains "SY: clean は通知音量なし" "$OUT_A" "通知音量 (volume_notification) は設定されていません"
expect_contains "SY: rooted は通知音量を検出" "$OUT_B" "通知音量 (volume_notification) = 4"

echo "== シナリオSZ: 音楽音量／通話音量 =="
expect_contains "SZ: clean は音楽音量なし" "$OUT_A" "音楽音量 (volume_music) は設定されていません"
expect_contains "SZ: rooted は音楽音量を検出" "$OUT_B" "音楽音量 (volume_music) = 7"
expect_contains "SZ: clean は通話音量なし" "$OUT_A" "通話音量 (volume_voice) は設定されていません"
expect_contains "SZ: rooted は通話音量を検出" "$OUT_B" "通話音量 (volume_voice) = 6"

echo "== シナリオTA: 補聴器／TTYモード =="
expect_contains "TA: clean は補聴器なし" "$OUT_A" "補聴器 (hearing_aid) は設定されていません"
expect_contains "TA: rooted は補聴器を検出" "$OUT_B" "補聴器 (hearing_aid) = 1"
expect_contains "TA: clean はTTYモードなし" "$OUT_A" "TTYモード (tty_mode) は設定されていません"
expect_contains "TA: rooted はTTYモードを検出" "$OUT_B" "TTYモード (tty_mode) = 1"

echo "== シナリオTB: 着信音量／システム音量 =="
expect_contains "TB: clean は着信音量なし" "$OUT_A" "着信音量 (volume_ring) は設定されていません"
expect_contains "TB: rooted は着信音量を検出" "$OUT_B" "着信音量 (volume_ring) = 8"
expect_contains "TB: clean はシステム音量なし" "$OUT_A" "システム音量 (volume_system) は設定されていません"
expect_contains "TB: rooted はシステム音量を検出" "$OUT_B" "システム音量 (volume_system) = 3"

echo "== シナリオTC: Bluetoothヘッドセット音量／ユーザー補助音量 =="
expect_contains "TC: clean はBluetoothヘッドセット音量なし" "$OUT_A" "Bluetoothヘッドセット音量 (volume_bluetooth_sco) は設定されていません"
expect_contains "TC: rooted はBluetoothヘッドセット音量を検出" "$OUT_B" "Bluetoothヘッドセット音量 (volume_bluetooth_sco) = 2"
expect_contains "TC: clean はユーザー補助音量なし" "$OUT_A" "ユーザー補助音量 (volume_a11y) は設定されていません"
expect_contains "TC: rooted はユーザー補助音量を検出" "$OUT_B" "ユーザー補助音量 (volume_a11y) = 9"

echo "== シナリオTD: アシスタント音量／マスター音量 =="
expect_contains "TD: clean はアシスタント音量なし" "$OUT_A" "アシスタント音量 (volume_assistant) は設定されていません"
expect_contains "TD: rooted はアシスタント音量を検出" "$OUT_B" "アシスタント音量 (volume_assistant) = 4"
expect_contains "TD: clean はマスター音量なし" "$OUT_A" "マスター音量 (volume_master) は設定されていません"
expect_contains "TD: rooted はマスター音量を検出" "$OUT_B" "マスター音量 (volume_master) = 1"

echo "== シナリオTE: マスターモノラル／マスターバランス =="
expect_contains "TE: clean はマスターモノラルなし" "$OUT_A" "マスターモノラル (master_mono) は設定されていません"
expect_contains "TE: rooted はマスターモノラルを検出" "$OUT_B" "マスターモノラル (master_mono) = 1"
expect_contains "TE: clean はマスターバランスなし" "$OUT_A" "マスターバランス (master_balance) は設定されていません"
expect_contains "TE: rooted はマスターバランスを検出" "$OUT_B" "マスターバランス (master_balance) = 0"

echo "== シナリオTF: 終話ボタン動作／着信音モード対象ストリーム =="
expect_contains "TF: clean は終話ボタン動作なし" "$OUT_A" "終話ボタン動作 (end_button_behavior) は設定されていません"
expect_contains "TF: rooted は終話ボタン動作を検出" "$OUT_B" "終話ボタン動作 (end_button_behavior) = 2"
expect_contains "TF: clean は着信音モード対象ストリームなし" "$OUT_A" "着信音モード対象ストリーム (mode_ringer_streams_affected) は設定されていません"
expect_contains "TF: rooted は着信音モード対象ストリームを検出" "$OUT_B" "着信音モード対象ストリーム (mode_ringer_streams_affected) = 1"

echo "== シナリオTG: 自動大文字化／自動句読点 =="
expect_contains "TG: clean は自動大文字化なし" "$OUT_A" "自動大文字化 (auto_caps) は設定されていません"
expect_contains "TG: rooted は自動大文字化を検出" "$OUT_B" "自動大文字化 (auto_caps) = 1"
expect_contains "TG: clean は自動句読点なし" "$OUT_A" "自動句読点 (auto_punctuate) は設定されていません"
expect_contains "TG: rooted は自動句読点を検出" "$OUT_B" "自動句読点 (auto_punctuate) = 1"

echo "== シナリオTH: パスワード表示／Web候補表示 =="
expect_contains "TH: clean はパスワード表示なし" "$OUT_A" "パスワード表示 (show_password) は設定されていません"
expect_contains "TH: rooted はパスワード表示を検出" "$OUT_B" "パスワード表示 (show_password) = 1"
expect_contains "TH: clean はWeb候補表示なし" "$OUT_A" "Web候補表示 (show_web_suggestions) は設定されていません"
expect_contains "TH: rooted はWeb候補表示を検出" "$OUT_B" "Web候補表示 (show_web_suggestions) = 1"

echo "== シナリオTI: 通知ライト点滅／電池残量パーセント表示 =="
expect_contains "TI: clean は通知ライト点滅なし" "$OUT_A" "通知ライト点滅 (notification_light_pulse) は設定されていません"
expect_contains "TI: rooted は通知ライト点滅を検出" "$OUT_B" "通知ライト点滅 (notification_light_pulse) = 1"
expect_contains "TI: clean は電池残量パーセント表示なし" "$OUT_A" "電池残量パーセント表示 (status_bar_show_battery_percent) は設定されていません"
expect_contains "TI: rooted は電池残量パーセント表示を検出" "$OUT_B" "電池残量パーセント表示 (status_bar_show_battery_percent) = 1"

echo "== シナリオTJ: バイブレーション設定／SIP着信受信 =="
expect_contains "TJ: clean はバイブレーション設定なし" "$OUT_A" "バイブレーション設定 (vibrate_on) は設定されていません"
expect_contains "TJ: rooted はバイブレーション設定を検出" "$OUT_B" "バイブレーション設定 (vibrate_on) = 1"
expect_contains "TJ: clean はSIP着信受信なし" "$OUT_A" "SIP着信受信 (sip_receive_calls) は設定されていません"
expect_contains "TJ: rooted はSIP着信受信を検出" "$OUT_B" "SIP着信受信 (sip_receive_calls) = 1"

echo "== シナリオTK: ミュート対象ストリーム／入力デバイスへのバイブレーション転送 =="
expect_contains "TK: clean はミュート対象ストリームなし" "$OUT_A" "ミュート対象ストリーム (mute_streams_affected) は設定されていません"
expect_contains "TK: rooted はミュート対象ストリームを検出" "$OUT_B" "ミュート対象ストリーム (mute_streams_affected) = 1"
expect_contains "TK: clean は入力デバイスへのバイブレーション転送なし" "$OUT_A" "入力デバイスへのバイブレーション転送 (vibrate_input_devices) は設定されていません"
expect_contains "TK: rooted は入力デバイスへのバイブレーション転送を検出" "$OUT_B" "入力デバイスへのバイブレーション転送 (vibrate_input_devices) = 1"

echo "== シナリオTL: DTMFトーン種別／通知音量の着信音量連動 =="
expect_contains "TL: clean はDTMFトーン種別なし" "$OUT_A" "DTMFトーン種別 (dtmf_tone_type) は設定されていません"
expect_contains "TL: rooted はDTMFトーン種別を検出" "$OUT_B" "DTMFトーン種別 (dtmf_tone_type) = 1"
expect_contains "TL: clean は通知音量の着信音量連動なし" "$OUT_A" "通知音量の着信音量連動 (notifications_use_ring_volume) は設定されていません"
expect_contains "TL: rooted は通知音量の着信音量連動を検出" "$OUT_B" "通知音量の着信音量連動 (notifications_use_ring_volume) = 1"

echo "== シナリオTM: システムロケール／SIP通話オプション =="
expect_contains "TM: clean はシステムロケールなし" "$OUT_A" "システムロケール (system_locales) は設定されていません"
expect_contains "TM: rooted はシステムロケールを検出" "$OUT_B" "システムロケール (system_locales) = ja-JP"
expect_contains "TM: clean はSIP通話オプションなし" "$OUT_A" "SIP通話オプション (sip_call_options) は設定されていません"
expect_contains "TM: rooted はSIP通話オプションを検出" "$OUT_B" "SIP通話オプション (sip_call_options) = SIP_ALWAYS"

echo "== シナリオTN: セットアップウィザード／Wi-Fi通話タイミング =="
expect_contains "TN: clean はセットアップウィザード実行済みなし" "$OUT_A" "セットアップウィザード実行済み (setup_wizard_has_run) は設定されていません"
expect_contains "TN: rooted はセットアップウィザード実行済みを検出" "$OUT_B" "セットアップウィザード実行済み (setup_wizard_has_run) = 1"
expect_contains "TN: clean はWi-Fi通話タイミングなし" "$OUT_A" "Wi-Fi通話の利用タイミング (when_to_make_wifi_calls) は設定されていません"
expect_contains "TN: rooted はWi-Fi通話タイミングを検出" "$OUT_B" "Wi-Fi通話の利用タイミング (when_to_make_wifi_calls) = 1"

echo "== シナリオTO: 拡張設定モード／複数オーディオフォーカス =="
expect_contains "TO: clean は拡張設定モードなし" "$OUT_A" "拡張設定モード (advanced_settings) は設定されていません"
expect_contains "TO: rooted は拡張設定モードを検出" "$OUT_B" "拡張設定モード (advanced_settings) = 1"
expect_contains "TO: clean は複数オーディオフォーカスなし" "$OUT_A" "複数オーディオフォーカス (multi_audio_focus_enabled) は設定されていません"
expect_contains "TO: rooted は複数オーディオフォーカスを検出" "$OUT_B" "複数オーディオフォーカス (multi_audio_focus_enabled) = 1"

echo "== シナリオTP: アラーム振動の強さ／メディア振動の強さ =="
expect_contains "TP: clean はアラーム振動の強さなし" "$OUT_A" "アラーム振動の強さ (alarm_vibration_intensity) は設定されていません"
expect_contains "TP: rooted はアラーム振動の強さを検出" "$OUT_B" "アラーム振動の強さ (alarm_vibration_intensity) = 2"
expect_contains "TP: clean はメディア振動の強さなし" "$OUT_A" "メディア振動の強さ (media_vibration_intensity) は設定されていません"
expect_contains "TP: rooted はメディア振動の強さを検出" "$OUT_B" "メディア振動の強さ (media_vibration_intensity) = 2"

echo "== シナリオTQ: 通知振動の強さ／着信振動の強さ =="
expect_contains "TQ: clean は通知振動の強さなし" "$OUT_A" "通知振動の強さ (notification_vibration_intensity) は設定されていません"
expect_contains "TQ: rooted は通知振動の強さを検出" "$OUT_B" "通知振動の強さ (notification_vibration_intensity) = 2"
expect_contains "TQ: clean は着信振動の強さなし" "$OUT_A" "着信振動の強さ (ring_vibration_intensity) は設定されていません"
expect_contains "TQ: rooted は着信振動の強さを検出" "$OUT_B" "着信振動の強さ (ring_vibration_intensity) = 2"

echo "== シナリオTR: 触覚フィードバックの強さ／ハードウェア触覚フィードバックの強さ =="
expect_contains "TR: clean は触覚フィードバックの強さなし" "$OUT_A" "触覚フィードバックの強さ (haptic_feedback_intensity) は設定されていません"
expect_contains "TR: rooted は触覚フィードバックの強さを検出" "$OUT_B" "触覚フィードバックの強さ (haptic_feedback_intensity) = 2"
expect_contains "TR: clean はハードウェア触覚フィードバックの強さなし" "$OUT_A" "ハードウェア触覚フィードバックの強さ (hardware_haptic_feedback_intensity) は設定されていません"
expect_contains "TR: rooted はハードウェア触覚フィードバックの強さを検出" "$OUT_B" "ハードウェア触覚フィードバックの強さ (hardware_haptic_feedback_intensity) = 2"

echo "== シナリオTS: ロック画面の無効化／ロケール設定 =="
expect_contains "TS: clean はロック画面の無効化なし" "$OUT_A" "ロック画面の無効化 (lockscreen.disabled) は設定されていません"
expect_contains "TS: rooted はロック画面の無効化を検出" "$OUT_B" "ロック画面の無効化 (lockscreen.disabled) = 1"
expect_contains "TS: clean はロケール設定なし" "$OUT_A" "ロケール設定 (locale_preferences) は設定されていません"
expect_contains "TS: rooted はロケール設定を検出" "$OUT_B" "ロケール設定 (locale_preferences) = ja-JP"

echo "== シナリオTT: Wi-Fi静的IPの使用／Wi-Fi静的IPアドレス =="
expect_contains "TT: clean はWi-Fi静的IPの使用なし" "$OUT_A" "Wi-Fi静的IPの使用 (wifi_use_static_ip) は設定されていません"
expect_contains "TT: rooted はWi-Fi静的IPの使用を検出" "$OUT_B" "Wi-Fi静的IPの使用 (wifi_use_static_ip) = 1"
expect_contains "TT: clean はWi-Fi静的IPアドレスなし" "$OUT_A" "Wi-Fi静的IPアドレス (wifi_static_ip) は設定されていません"
expect_contains "TT: rooted はWi-Fi静的IPアドレスを検出" "$OUT_B" "Wi-Fi静的IPアドレス (wifi_static_ip) = 192.168.0.50"

echo "== シナリオTU: 着信音キャッシュ／通知音キャッシュ =="
expect_contains "TU: clean は着信音キャッシュなし" "$OUT_A" "着信音キャッシュ (ringtone_cache) は設定されていません"
expect_contains "TU: rooted は着信音キャッシュを検出" "$OUT_B" "着信音キャッシュ (ringtone_cache) = content://media/internal/audio/media/32"
expect_contains "TU: clean は通知音キャッシュなし" "$OUT_A" "通知音キャッシュ (notification_sound_cache) は設定されていません"
expect_contains "TU: rooted は通知音キャッシュを検出" "$OUT_B" "通知音キャッシュ (notification_sound_cache) = content://media/internal/audio/media/33"

echo "== シナリオTV: アラーム音キャッシュ／メディアボタンレシーバー =="
expect_contains "TV: clean はアラーム音キャッシュなし" "$OUT_A" "アラーム音キャッシュ (alarm_alert_cache) は設定されていません"
expect_contains "TV: rooted はアラーム音キャッシュを検出" "$OUT_B" "アラーム音キャッシュ (alarm_alert_cache) = content://media/internal/audio/media/34"
expect_contains "TV: clean はメディアボタンレシーバーなし" "$OUT_A" "メディアボタンレシーバー (media_button_receiver) は設定されていません"
expect_contains "TV: rooted はメディアボタンレシーバーを検出" "$OUT_B" "メディアボタンレシーバー (media_button_receiver) = com.example.media/.MediaButtonReceiver"

echo "== シナリオTW: サイレント時のバイブレーション／メディアコントロールの自動起動 =="
expect_contains "TW: clean はサイレント時のバイブレーションなし" "$OUT_A" "サイレント時のバイブレーション (vibrate_in_silent) は設定されていません"
expect_contains "TW: rooted はサイレント時のバイブレーションを検出" "$OUT_B" "サイレント時のバイブレーション (vibrate_in_silent) = 1"
expect_contains "TW: clean はメディアコントロールの自動起動なし" "$OUT_A" "メディアコントロールの自動起動 (auto_launch_media_controls) は設定されていません"
expect_contains "TW: rooted はメディアコントロールの自動起動を検出" "$OUT_B" "メディアコントロールの自動起動 (auto_launch_media_controls) = 1"

echo "== シナリオTX: ウェアラブルのBluetooth設定／未読通知ドットインジケーター =="
expect_contains "TX: clean はウェアラブルのBluetooth設定なし" "$OUT_A" "ウェアラブルのBluetooth設定 (cw_bt_settings_pref) は設定されていません"
expect_contains "TX: rooted はウェアラブルのBluetooth設定を検出" "$OUT_B" "ウェアラブルのBluetooth設定 (cw_bt_settings_pref) = 1"
expect_contains "TX: clean は未読通知ドットインジケーターなし" "$OUT_A" "未読通知ドットインジケーター (unread_notification_dot_indicator) は設定されていません"
expect_contains "TX: rooted は未読通知ドットインジケーターを検出" "$OUT_B" "未読通知ドットインジケーター (unread_notification_dot_indicator) = 1"

echo "== シナリオTY: 位置情報の粗い精度／システムの位置情報アクセス表示 =="
expect_contains "TY: clean は位置情報の粗い精度なし" "$OUT_A" "位置情報の粗い精度 (locationCoarseAccuracy) は設定されていません"
expect_contains "TY: rooted は位置情報の粗い精度を検出" "$OUT_B" "位置情報の粗い精度 (locationCoarseAccuracy) = 2000.0"
expect_contains "TY: clean はシステムの位置情報アクセス表示なし" "$OUT_A" "システムの位置情報アクセス表示 (locationShowSystemOps) は設定されていません"
expect_contains "TY: rooted はシステムの位置情報アクセス表示を検出" "$OUT_B" "システムの位置情報アクセス表示 (locationShowSystemOps) = 1"

echo "== シナリオTZ: キャッシュクォータ計算／削除ヘルパーのしきい値なしトグル =="
expect_contains "TZ: clean はキャッシュクォータ計算なし" "$OUT_A" "キャッシュクォータ計算 (enable_cache_quota_calculation) は設定されていません"
expect_contains "TZ: rooted はキャッシュクォータ計算を検出" "$OUT_B" "キャッシュクォータ計算 (enable_cache_quota_calculation) = 1"
expect_contains "TZ: clean は削除ヘルパーのしきい値なしトグルなし" "$OUT_A" "削除ヘルパーのしきい値なしトグル (enable_deletion_helper_no_threshold_toggle) は設定されていません"
expect_contains "TZ: rooted は削除ヘルパーのしきい値なしトグルを検出" "$OUT_B" "削除ヘルパーのしきい値なしトグル (enable_deletion_helper_no_threshold_toggle) = 1"

echo "== シナリオUA: NR NSA画面オフ時トラッキングモード／SQLite互換WALフラグ =="
expect_contains "UA: clean はNR NSA画面オフ時トラッキングモードなし" "$OUT_A" "NR NSA画面オフ時トラッキングモード (nr_nsa_tracking_screen_off_mode) は設定されていません"
expect_contains "UA: rooted はNR NSA画面オフ時トラッキングモードを検出" "$OUT_B" "NR NSA画面オフ時トラッキングモード (nr_nsa_tracking_screen_off_mode) = 1"
expect_contains "UA: clean はSQLite互換WALフラグなし" "$OUT_A" "SQLite互換WALフラグ (sqlite_compatibility_wal_flags) は設定されていません"
expect_contains "UA: rooted はSQLite互換WALフラグを検出" "$OUT_B" "SQLite互換WALフラグ (sqlite_compatibility_wal_flags) = 1"

echo "== シナリオUB: Bluetoothスヌープログ既定モード／無線バグ検出の有効化 =="
expect_contains "UB: clean はBluetoothスヌープログ既定モードなし" "$OUT_A" "Bluetoothスヌープログ既定モード (bluetooth_btsnoop_default_mode) は設定されていません"
expect_contains "UB: rooted はBluetoothスヌープログ既定モードを検出" "$OUT_B" "Bluetoothスヌープログ既定モード (bluetooth_btsnoop_default_mode) = 1"
expect_contains "UB: clean は無線バグ検出の有効化なし" "$OUT_A" "無線バグ検出の有効化 (enable_radio_bug_detection) は設定されていません"
expect_contains "UB: rooted は無線バグ検出の有効化を検出" "$OUT_B" "無線バグ検出の有効化 (enable_radio_bug_detection) = 1"

echo "== シナリオUC: 戻るジェスチャーの左右インセット倍率 =="
expect_contains "UC: clean は戻るジェスチャーの左側インセット倍率なし" "$OUT_A" "戻るジェスチャーの左側インセット倍率 (back_gesture_inset_scale_left) は設定されていません"
expect_contains "UC: rooted は戻るジェスチャーの左側インセット倍率を検出" "$OUT_B" "戻るジェスチャーの左側インセット倍率 (back_gesture_inset_scale_left) = 1"
expect_contains "UC: clean は戻るジェスチャーの右側インセット倍率なし" "$OUT_A" "戻るジェスチャーの右側インセット倍率 (back_gesture_inset_scale_right) は設定されていません"
expect_contains "UC: rooted は戻るジェスチャーの右側インセット倍率を検出" "$OUT_B" "戻るジェスチャーの右側インセット倍率 (back_gesture_inset_scale_right) = 1"

echo "== シナリオUD: Bluetooth発見可能性とそのタイムアウト =="
expect_contains "UD: clean はBluetooth発見可能性なし" "$OUT_A" "Bluetooth発見可能性 (bluetooth_discoverability) は設定されていません"
expect_contains "UD: rooted はBluetooth発見可能性を検出" "$OUT_B" "Bluetooth発見可能性 (bluetooth_discoverability) = 2"
expect_contains "UD: clean はBluetooth発見可能性タイムアウトなし" "$OUT_A" "Bluetooth発見可能性タイムアウト (bluetooth_discoverability_timeout) は設定されていません"
expect_contains "UD: rooted はBluetooth発見可能性タイムアウトを検出" "$OUT_B" "Bluetooth発見可能性タイムアウト (bluetooth_discoverability_timeout) = 120"

echo "== シナリオUE: Wi-Fi静的ゲートウェイとネットマスク =="
expect_contains "UE: clean はWi-Fi静的ゲートウェイなし" "$OUT_A" "Wi-Fi静的ゲートウェイ (wifi_static_gateway) は設定されていません"
expect_contains "UE: rooted はWi-Fi静的ゲートウェイを検出" "$OUT_B" "Wi-Fi静的ゲートウェイ (wifi_static_gateway) = 192.168.0.1"
expect_contains "UE: clean はWi-Fi静的ネットマスクなし" "$OUT_A" "Wi-Fi静的ネットマスク (wifi_static_netmask) は設定されていません"
expect_contains "UE: rooted はWi-Fi静的ネットマスクを検出" "$OUT_B" "Wi-Fi静的ネットマスク (wifi_static_netmask) = 255.255.255.0"

echo "== シナリオUF: Wi-Fi静的DNS1とDNS2 =="
expect_contains "UF: clean はWi-Fi静的DNS1なし" "$OUT_A" "Wi-Fi静的DNS1 (wifi_static_dns1) は設定されていません"
expect_contains "UF: rooted はWi-Fi静的DNS1を検出" "$OUT_B" "Wi-Fi静的DNS1 (wifi_static_dns1) = 192.168.0.1"
expect_contains "UF: clean はWi-Fi静的DNS2なし" "$OUT_A" "Wi-Fi静的DNS2 (wifi_static_dns2) は設定されていません"
expect_contains "UF: rooted はWi-Fi静的DNS2を検出" "$OUT_B" "Wi-Fi静的DNS2 (wifi_static_dns2) = 8.8.8.8"

echo "== シナリオUG: 通知済みの非ユーザー補助カテゴリサービスとタッチ探索を許可されたユーザー補助サービス =="
expect_contains "UG: clean は通知済みの非ユーザー補助カテゴリサービスなし" "$OUT_A" "通知済みの非ユーザー補助カテゴリサービス (notified_non_accessibility_category_services) は設定されていません"
expect_contains "UG: rooted は通知済みの非ユーザー補助カテゴリサービスを検出" "$OUT_B" "通知済みの非ユーザー補助カテゴリサービス (notified_non_accessibility_category_services) = com.example.a11y/.A11yService"
expect_contains "UG: clean はタッチ探索を許可されたユーザー補助サービスなし" "$OUT_A" "タッチ探索を許可されたユーザー補助サービス (touch_exploration_granted_accessibility_services) は設定されていません"
expect_contains "UG: rooted はタッチ探索を許可されたユーザー補助サービスを検出" "$OUT_B" "タッチ探索を許可されたユーザー補助サービス (touch_exploration_granted_accessibility_services) = com.example.a11y/.A11yService"

echo "== シナリオUH: ディスプレイの色モードのベンダーヒントとユーザー補助向け画面回転ロックトグルの非表示 =="
expect_contains "UH: clean はディスプレイの色モードのベンダーヒントなし" "$OUT_A" "ディスプレイの色モードのベンダーヒント (display_color_mode_vendor_hint) は設定されていません"
expect_contains "UH: rooted はディスプレイの色モードのベンダーヒントを検出" "$OUT_B" "ディスプレイの色モードのベンダーヒント (display_color_mode_vendor_hint) = 1"
expect_contains "UH: clean はユーザー補助向け画面回転ロックトグルの非表示なし" "$OUT_A" "ユーザー補助向け画面回転ロックトグルの非表示 (hide_rotation_lock_toggle_for_accessibility) は設定されていません"
expect_contains "UH: rooted はユーザー補助向け画面回転ロックトグルの非表示を検出" "$OUT_B" "ユーザー補助向け画面回転ロックトグルの非表示 (hide_rotation_lock_toggle_for_accessibility) = 1"

echo "== シナリオUI: 画面フラッシュ通知の色とウィンドウ向きリスナーのログ =="
expect_contains "UI: clean は画面フラッシュ通知の色なし" "$OUT_A" "画面フラッシュ通知の色 (screen_flash_notification_color_global) は設定されていません"
expect_contains "UI: rooted は画面フラッシュ通知の色を検出" "$OUT_B" "画面フラッシュ通知の色 (screen_flash_notification_color_global) = 1"
expect_contains "UI: clean はウィンドウ向きリスナーのログなし" "$OUT_A" "ウィンドウ向きリスナーのログ (window_orientation_listener_log) は設定されていません"
expect_contains "UI: rooted はウィンドウ向きリスナーのログを検出" "$OUT_B" "ウィンドウ向きリスナーのログ (window_orientation_listener_log) = 1"

echo "== シナリオUJ: Wearユーザー補助ジェスチャーとコミューナルモードの信頼済みネットワーク =="
expect_contains "UJ: clean はWearユーザー補助ジェスチャーなし" "$OUT_A" "Wearユーザー補助ジェスチャー (wear_accessibility_gesture_enabled) は設定されていません"
expect_contains "UJ: rooted はWearユーザー補助ジェスチャーを検出" "$OUT_B" "Wearユーザー補助ジェスチャー (wear_accessibility_gesture_enabled) = 1"
expect_contains "UJ: clean はコミューナルモードの信頼済みネットワークなし" "$OUT_A" "コミューナルモードの信頼済みネットワーク (communal_mode_trusted_networks) は設定されていません"
expect_contains "UJ: rooted はコミューナルモードの信頼済みネットワークを検出" "$OUT_B" "コミューナルモードの信頼済みネットワーク (communal_mode_trusted_networks) = TrustedWiFi"

echo "== シナリオUK: HDMI CECメニュー言語の拒否リストとデータ復旧試行の最小間隔 =="
expect_contains "UK: clean はHDMI CECメニュー言語の拒否リストなし" "$OUT_A" "HDMI CECメニュー言語の拒否リスト (hdmi_cec_set_menu_language_denylist) は設定されていません"
expect_contains "UK: rooted はHDMI CECメニュー言語の拒否リストを検出" "$OUT_B" "HDMI CECメニュー言語の拒否リスト (hdmi_cec_set_menu_language_denylist) = deu"
expect_contains "UK: clean はデータ復旧試行の最小間隔なし" "$OUT_A" "データ復旧試行の最小間隔 (min_duration_between_recovery_steps) は設定されていません"
expect_contains "UK: rooted はデータ復旧試行の最小間隔を検出" "$OUT_B" "データ復旧試行の最小間隔 (min_duration_between_recovery_steps) = 1000"

echo "== シナリオUL: 緊急ジェスチャーUIの最終起動時刻とアクティブアンロックの顔認証エラーコード =="
expect_contains "UL: clean は緊急ジェスチャーUIの最終起動時刻なし" "$OUT_A" "緊急ジェスチャーUIの最終起動時刻 (emergency_gesture_ui_last_started_millis) は設定されていません"
expect_contains "UL: rooted は緊急ジェスチャーUIの最終起動時刻を検出" "$OUT_B" "緊急ジェスチャーUIの最終起動時刻 (emergency_gesture_ui_last_started_millis) = 1700000000000"
expect_contains "UL: clean はアクティブアンロックの顔認証エラーコードなし" "$OUT_A" "アクティブアンロックの顔認証エラーコード (active_unlock_on_face_errors) は設定されていません"
expect_contains "UL: rooted はアクティブアンロックの顔認証エラーコードを検出" "$OUT_B" "アクティブアンロックの顔認証エラーコード (active_unlock_on_face_errors) = 1|4|5"

echo "== シナリオUM: アクティブアンロックの顔認証取得情報コードとバックアップローカルトランスポートのパラメータ =="
expect_contains "UM: clean はアクティブアンロックの顔認証取得情報コードなし" "$OUT_A" "アクティブアンロックの顔認証取得情報コード (active_unlock_on_face_acquire_info) は設定されていません"
expect_contains "UM: rooted はアクティブアンロックの顔認証取得情報コードを検出" "$OUT_B" "アクティブアンロックの顔認証取得情報コード (active_unlock_on_face_acquire_info) = 1|4|5"
expect_contains "UM: clean はバックアップローカルトランスポートのパラメータなし" "$OUT_A" "バックアップローカルトランスポートのパラメータ (backup_local_transport_parameters) は設定されていません"
expect_contains "UM: rooted はバックアップローカルトランスポートのパラメータを検出" "$OUT_B" "バックアップローカルトランスポートのパラメータ (backup_local_transport_parameters) = fake_encryption_flag=true"

echo "== シナリオUN: アクティブアンロックのアンロックインテント対象生体認証種別とアンロックインテント扱いウェイク理由 =="
expect_contains "UN: clean はアクティブアンロックのアンロックインテント対象生体認証種別なし" "$OUT_A" "アクティブアンロックのアンロックインテント対象生体認証種別 (active_unlock_on_unlock_intent_when_biometric_enrolled) は設定されていません"
expect_contains "UN: rooted はアクティブアンロックのアンロックインテント対象生体認証種別を検出" "$OUT_B" "アクティブアンロックのアンロックインテント対象生体認証種別 (active_unlock_on_unlock_intent_when_biometric_enrolled) = 0|3"
expect_contains "UN: clean はアクティブアンロックのアンロックインテント扱いウェイク理由なし" "$OUT_A" "アクティブアンロックのアンロックインテント扱いウェイク理由 (active_unlock_wakeups_considered_unlock_intents) は設定されていません"
expect_contains "UN: rooted はアクティブアンロックのアンロックインテント扱いウェイク理由を検出" "$OUT_B" "アクティブアンロックのアンロックインテント扱いウェイク理由 (active_unlock_wakeups_considered_unlock_intents) = 0|3"

echo "== シナリオUO: アクティブアンロックのキーガード強制解除ウェイク理由と自動入力ユーザーデータのフィールド分類ID最大数 =="
expect_contains "UO: clean はアクティブアンロックのキーガード強制解除ウェイク理由なし" "$OUT_A" "アクティブアンロックのキーガード強制解除ウェイク理由 (active_unlock_wakeups_to_force_dismiss_keyguard) は設定されていません"
expect_contains "UO: rooted はアクティブアンロックのキーガード強制解除ウェイク理由を検出" "$OUT_B" "アクティブアンロックのキーガード強制解除ウェイク理由 (active_unlock_wakeups_to_force_dismiss_keyguard) = 0|3"
expect_contains "UO: clean は自動入力ユーザーデータのフィールド分類ID最大数なし" "$OUT_A" "自動入力ユーザーデータのフィールド分類ID最大数 (autofill_user_data_max_field_classification_size) は設定されていません"
expect_contains "UO: rooted は自動入力ユーザーデータのフィールド分類ID最大数を検出" "$OUT_B" "自動入力ユーザーデータのフィールド分類ID最大数 (autofill_user_data_max_field_classification_size) = 10"

echo "== シナリオUP: セキュアウィンドウの無効化とプライベートスペースの自動ロック =="
expect_contains "UP: clean はセキュアウィンドウの無効化なし" "$OUT_A" "セキュアウィンドウの無効化 (disable_secure_windows) は設定されていません"
expect_contains "UP: rooted はセキュアウィンドウの無効化を検出" "$OUT_B" "セキュアウィンドウの無効化 (disable_secure_windows) = 1"
expect_contains "UP: clean はプライベートスペースの自動ロックなし" "$OUT_A" "プライベートスペースの自動ロック (private_space_auto_lock) は設定されていません"
expect_contains "UP: rooted はプライベートスペースの自動ロックを検出" "$OUT_B" "プライベートスペースの自動ロック (private_space_auto_lock) = 2"

echo "== シナリオUQ: キーリピート開始までの時間とキーリピート間隔 =="
expect_contains "UQ: clean はキーリピート開始までの時間なし" "$OUT_A" "キーリピート開始までの時間 (key_repeat_timeout) は設定されていません"
expect_contains "UQ: rooted はキーリピート開始までの時間を検出" "$OUT_B" "キーリピート開始までの時間 (key_repeat_timeout) = 400"
expect_contains "UQ: clean はキーリピート間隔なし" "$OUT_A" "キーリピート間隔 (key_repeat_delay) は設定されていません"
expect_contains "UQ: rooted はキーリピート間隔を検出" "$OUT_B" "キーリピート間隔 (key_repeat_delay) = 50"

echo "== シナリオUR: スタイラスポインターアイコンと充電最適化モード =="
expect_contains "UR: clean はスタイラスポインターアイコンなし" "$OUT_A" "スタイラスポインターアイコン (stylus_pointer_icon_enabled) は設定されていません"
expect_contains "UR: rooted はスタイラスポインターアイコンを検出" "$OUT_B" "スタイラスポインターアイコン (stylus_pointer_icon_enabled) = 1"
expect_contains "UR: clean は充電最適化モードなし" "$OUT_A" "充電最適化モード (charge_optimization_mode) は設定されていません"
expect_contains "UR: rooted は充電最適化モードを検出" "$OUT_B" "充電最適化モード (charge_optimization_mode) = 3"

echo "== シナリオUS: 画面解像度モードとカメラ拡張機能フォールバック =="
expect_contains "US: clean は画面解像度モードなし" "$OUT_A" "画面解像度モード (screen_resolution_mode) は設定されていません"
expect_contains "US: rooted は画面解像度モードを検出" "$OUT_B" "画面解像度モード (screen_resolution_mode) = 1"
expect_contains "US: clean はカメラ拡張機能フォールバックなし" "$OUT_A" "カメラ拡張機能のソフトウェアフォールバック (camera_extensions_fallback) は設定されていません"
expect_contains "US: rooted はカメラ拡張機能フォールバックを検出" "$OUT_B" "カメラ拡張機能のソフトウェアフォールバック (camera_extensions_fallback) = 1"

echo "== シナリオUT: プライベートスペースのエントリーポイント非表示とグランサブルハブ =="
expect_contains "UT: clean はプライベートスペース非表示なし" "$OUT_A" "プライベートスペースのエントリーポイント非表示 (hide_privatespace_entry_point) は設定されていません"
expect_contains "UT: rooted はプライベートスペース非表示を検出" "$OUT_B" "プライベートスペースのエントリーポイント非表示 (hide_privatespace_entry_point) = 1"
expect_contains "UT: clean はグランサブルハブなし" "$OUT_A" "グランサブルハブ (glanceable_hub_enabled) は設定されていません"
expect_contains "UT: rooted はグランサブルハブを検出" "$OUT_B" "グランサブルハブ (glanceable_hub_enabled) = 1"

echo "== シナリオUU: ハブモードチュートリアルの状態とコンテクスチュアル検索パッケージ =="
expect_contains "UU: clean はハブモードチュートリアル状態なし" "$OUT_A" "ハブモードチュートリアルの状態 (hub_mode_tutorial_state) は設定されていません"
expect_contains "UU: rooted はハブモードチュートリアル状態を検出" "$OUT_B" "ハブモードチュートリアルの状態 (hub_mode_tutorial_state) = 1"
expect_contains "UU: clean はコンテクスチュアル検索パッケージなし" "$OUT_A" "コンテクスチュアル検索パッケージ (contextual_search_package) は設定されていません"
expect_contains "UU: rooted はコンテクスチュアル検索パッケージを検出" "$OUT_B" "コンテクスチュアル検索パッケージ (contextual_search_package) = 1"

echo "== シナリオUV: 音量ダイアログの消去タイムアウトとナビゲーションモードの復元値 =="
expect_contains "UV: clean は音量ダイアログ消去タイムアウトなし" "$OUT_A" "音量ダイアログの消去タイムアウト (volume_dialog_dismiss_timeout) は設定されていません"
expect_contains "UV: rooted は音量ダイアログ消去タイムアウトを検出" "$OUT_B" "音量ダイアログの消去タイムアウト (volume_dialog_dismiss_timeout) = 1"
expect_contains "UV: clean はナビゲーションモード復元値なし" "$OUT_A" "ナビゲーションモードの復元値 (navigation_mode_restore) は設定されていません"
expect_contains "UV: rooted はナビゲーションモード復元値を検出" "$OUT_B" "ナビゲーションモードの復元値 (navigation_mode_restore) = 1"

echo "== シナリオUW: Bluetooth LEブロードキャスト名とノートタスクの既定プロファイル =="
expect_contains "UW: clean はBluetooth LEブロードキャスト名なし" "$OUT_A" "Bluetooth LEブロードキャスト名 (bluetooth_le_broadcast_name) は設定されていません"
expect_contains "UW: rooted はBluetooth LEブロードキャスト名を検出" "$OUT_B" "Bluetooth LEブロードキャスト名 (bluetooth_le_broadcast_name) = 1"
expect_contains "UW: clean はノートタスク既定プロファイルなし" "$OUT_A" "ノートタスクの既定プロファイル (default_note_task_profile) は設定されていません"
expect_contains "UW: rooted はノートタスク既定プロファイルを検出" "$OUT_B" "ノートタスクの既定プロファイル (default_note_task_profile) = 1"

echo "== シナリオUX: 電源ボタン短押しと二度押し動作の上書き =="
expect_contains "UX: clean は電源ボタン短押し上書きなし" "$OUT_A" "電源ボタン短押し動作の上書き (power_button_short_press) は設定されていません"
expect_contains "UX: rooted は電源ボタン短押し上書きを検出" "$OUT_B" "電源ボタン短押し動作の上書き (power_button_short_press) = 1"
expect_contains "UX: clean は電源ボタン二度押し上書きなし" "$OUT_A" "電源ボタン二度押し動作の上書き (power_button_double_press) は設定されていません"
expect_contains "UX: rooted は電源ボタン二度押し上書きを検出" "$OUT_B" "電源ボタン二度押し動作の上書き (power_button_double_press) = 1"

echo "== シナリオUY: 仮想デバイス用デフォルト入力メソッドとクイック設定のアクセシビリティ対象 =="
expect_contains "UY: clean は仮想デバイス用デフォルト入力メソッドなし" "$OUT_A" "仮想デバイス用デフォルト入力メソッド (default_device_input_method) は設定されていません"
expect_contains "UY: rooted は仮想デバイス用デフォルト入力メソッドを検出" "$OUT_B" "仮想デバイス用デフォルト入力メソッド (default_device_input_method) = com.example/.InputMethod"
expect_contains "UY: clean はクイック設定アクセシビリティ対象なし" "$OUT_A" "クイック設定のアクセシビリティ対象 (accessibility_qs_targets) は設定されていません"
expect_contains "UY: rooted はクイック設定アクセシビリティ対象を検出" "$OUT_B" "クイック設定のアクセシビリティ対象 (accessibility_qs_targets) = com.example/.A11yService"

echo "== シナリオUZ: オーディオデバイスのインベントリとDND既定許可の移行フラグ =="
expect_contains "UZ: clean はオーディオデバイスインベントリなし" "$OUT_A" "オーディオデバイスのインベントリ (audio_device_inventory) は記録されていません"
expect_contains "UZ: rooted はオーディオデバイスインベントリを検出" "$OUT_B" "オーディオデバイスのインベントリ (audio_device_inventory) = bt_speaker_1"
expect_contains "UZ: clean はDND移行フラグなし" "$OUT_A" "DND既定許可の移行フラグ (dnd_settings_migrated) は設定されていません"
expect_contains "UZ: rooted はDND移行フラグを検出" "$OUT_B" "DND既定許可の移行フラグ (dnd_settings_migrated) = 1"

echo "== シナリオVA: V→Uダウングレード復元の許可リストと拒否リスト =="
expect_contains "VA: clean は復元許可リストなし" "$OUT_A" "V→Uダウングレード復元の許可リスト (v_to_u_restore_allowlist) は記録されていません"
expect_contains "VA: rooted は復元許可リストを検出" "$OUT_B" "V→Uダウングレード復元の許可リスト (v_to_u_restore_allowlist) = com.example.restore"
expect_contains "VA: clean は復元拒否リストなし" "$OUT_A" "V→Uダウングレード復元の拒否リスト (v_to_u_restore_denylist) は記録されていません"
expect_contains "VA: rooted は復元拒否リストを検出" "$OUT_B" "V→Uダウングレード復元の拒否リスト (v_to_u_restore_denylist) = com.example.norestore"

echo "== シナリオVB: キーボードの振動フィードバックとタッチパッドのタップドラッグ =="
expect_contains "VB: clean はキーボード振動なし" "$OUT_A" "キーボードの振動フィードバック (keyboard_vibration_enabled) は設定されていません"
expect_contains "VB: rooted はキーボード振動を検出" "$OUT_B" "キーボードの振動フィードバック (keyboard_vibration_enabled) = 1"
expect_contains "VB: clean はタップドラッグなし" "$OUT_A" "タッチパッドのタップドラッグ (touchpad_tap_dragging) は設定されていません"
expect_contains "VB: rooted はタップドラッグを検出" "$OUT_B" "タッチパッドのタップドラッグ (touchpad_tap_dragging) = 1"

echo "== シナリオVC: デバイス固有のフォントスケールと折りたたみ時のロック動作 =="
expect_contains "VC: clean はフォントスケールなし" "$OUT_A" "デバイス固有のフォントスケール (device_font_scale) は設定されていません"
expect_contains "VC: rooted はフォントスケールを検出" "$OUT_B" "デバイス固有のフォントスケール (device_font_scale) = 1"
expect_contains "VC: clean は折りたたみロック動作なし" "$OUT_A" "折りたたみ時のロック動作 (fold_lock_behavior_setting) は設定されていません"
expect_contains "VC: rooted は折りたたみロック動作を検出" "$OUT_B" "折りたたみ時のロック動作 (fold_lock_behavior_setting) = 1"

echo "== シナリオVD: 電源ボタン三度押し動作の上書きと修復モードの有効状態 =="
expect_contains "VD: clean は電源ボタン三度押し動作の上書きなし" "$OUT_A" "電源ボタン三度押し動作の上書き (power_button_triple_press) は設定されていません"
expect_contains "VD: rooted は電源ボタン三度押し動作の上書きを検出" "$OUT_B" "電源ボタン三度押し動作の上書き (power_button_triple_press) = 5"
expect_contains "VD: clean は修復モードの有効状態なし" "$OUT_A" "修復モードの有効状態 (repair_mode_active) は設定されていません"
expect_contains "VD: rooted は修復モードの有効状態を検出" "$OUT_B" "修復モードの有効状態 (repair_mode_active) = 1"

echo "== シナリオVE: 端末アイドル制御の定数とWearのモード中データ維持投票 =="
expect_contains "VE: clean は端末アイドル制御の定数なし" "$OUT_A" "端末アイドル制御の定数 (device_idle_constants) は設定されていません"
expect_contains "VE: rooted は端末アイドル制御の定数を検出" "$OUT_B" "端末アイドル制御の定数 (device_idle_constants) = inactive_to=60000"
expect_contains "VE: clean はWearのモード中データ維持投票なし" "$OUT_A" "Wearのモード中データ維持投票 (wear_connectivity_keep_data_on) は設定されていません"
expect_contains "VE: rooted はWearのモード中データ維持投票を検出" "$OUT_B" "Wearのモード中データ維持投票 (wear_connectivity_keep_data_on) = 1"

echo "== シナリオVF: Wearのアクティブアンロック時の振動と自動就寝モード =="
expect_contains "VF: clean はWearのアクティブアンロック時の振動なし" "$OUT_A" "Wearのアクティブアンロック時の振動 (wear_vibrate_for_active_unlock) は設定されていません"
expect_contains "VF: rooted はWearのアクティブアンロック時の振動を検出" "$OUT_B" "Wearのアクティブアンロック時の振動 (wear_vibrate_for_active_unlock) = 1"
expect_contains "VF: clean は自動就寝モードなし" "$OUT_A" "自動就寝モード (auto_bedtime_mode) は設定されていません"
expect_contains "VF: rooted は自動就寝モードを検出" "$OUT_B" "自動就寝モード (auto_bedtime_mode) = 1"

echo "== シナリオVG: WearのTTSプリウォームとロータリー入力の画面表示 =="
expect_contains "VG: clean はWearのTTSプリウォームなし" "$OUT_A" "WearのTTSプリウォーム (wear_tts_prewarm_enabled) は設定されていません"
expect_contains "VG: rooted はWearのTTSプリウォームを検出" "$OUT_B" "WearのTTSプリウォーム (wear_tts_prewarm_enabled) = 1"
expect_contains "VG: clean はロータリー入力の画面表示なし" "$OUT_A" "ロータリー入力の画面表示 (show_rotary_input) は設定されていません"
expect_contains "VG: rooted はロータリー入力の画面表示を検出" "$OUT_B" "ロータリー入力の画面表示 (show_rotary_input) = 1"

echo "== シナリオVH: ポインターのスケールと塗りつぶしスタイル =="
expect_contains "VH: clean はポインターのスケールなし" "$OUT_A" "ポインターのスケール (pointer_scale) は設定されていません"
expect_contains "VH: rooted はポインターのスケールを検出" "$OUT_B" "ポインターのスケール (pointer_scale) = 1"
expect_contains "VH: clean はポインターの塗りつぶしスタイルなし" "$OUT_A" "ポインターの塗りつぶしスタイル (pointer_fill_style) は設定されていません"
expect_contains "VH: rooted はポインターの塗りつぶしスタイルを検出" "$OUT_B" "ポインターの塗りつぶしスタイル (pointer_fill_style) = 1"

echo "== シナリオVI: 通知クールダウンの有効状態と全通知への適用 =="
expect_contains "VI: clean は通知クールダウンの有効状態なし" "$OUT_A" "通知クールダウンの有効状態 (notification_cooldown_enabled) は設定されていません"
expect_contains "VI: rooted は通知クールダウンの有効状態を検出" "$OUT_B" "通知クールダウンの有効状態 (notification_cooldown_enabled) = 1"
expect_contains "VI: clean は通知クールダウンの全通知への適用なし" "$OUT_A" "通知クールダウンの全通知への適用 (notification_cooldown_all) は設定されていません"
expect_contains "VI: rooted は通知クールダウンの全通知への適用を検出" "$OUT_B" "通知クールダウンの全通知への適用 (notification_cooldown_all) = 1"

echo "== シナリオVJ: 通知クールダウンの振動のみ制限と補聴器への通知音ルーティング =="
expect_contains "VJ: clean は通知クールダウンの振動のみ制限なし" "$OUT_A" "通知クールダウンの画面ロック解除中は振動のみへの制限 (notification_cooldown_vibrate_unlocked) は設定されていません"
expect_contains "VJ: rooted は通知クールダウンの振動のみ制限を検出" "$OUT_B" "通知クールダウンの画面ロック解除中は振動のみへの制限 (notification_cooldown_vibrate_unlocked) = 1"
expect_contains "VJ: clean は補聴器への通知音ルーティングが既定値" "$OUT_A" "補聴器への通知音ルーティング (hearing_aid_notification_routing) は既定値（0）です"
expect_contains "VJ: rooted は補聴器への通知音ルーティングの変更を検出" "$OUT_B" "補聴器への通知音ルーティング (hearing_aid_notification_routing) が既定以外に設定されています"

echo "== シナリオVK: Even Dimmerの有効状態と最低輝度 =="
expect_contains "VK: clean はEven Dimmerが無効" "$OUT_A" "Even Dimmer（さらに暗く）の有効状態 (even_dimmer_activated) = 0（無効です）"
expect_contains "VK: rooted はEven Dimmerの有効を検出" "$OUT_B" "Even Dimmer（さらに暗く）の有効状態 (even_dimmer_activated) = 1"
expect_contains "VK: clean はEven Dimmerの最低輝度なし" "$OUT_A" "Even Dimmer（さらに暗く）の最低輝度 (even_dimmer_min_nits) は設定されていません"
expect_contains "VK: rooted はEven Dimmerの最低輝度を検出" "$OUT_B" "Even Dimmer（さらに暗く）の最低輝度 (even_dimmer_min_nits) = 1"

echo "== シナリオVL: 色覚補正の彩度レベルとどこでもピンチで拡大 =="
expect_contains "VL: clean は色覚補正の彩度レベルなし" "$OUT_A" "色覚補正の彩度レベル (accessibility_display_daltonizer_saturation_level) は設定されていません"
expect_contains "VL: rooted は色覚補正の彩度レベルを検出" "$OUT_B" "色覚補正の彩度レベル (accessibility_display_daltonizer_saturation_level) = 5"
expect_contains "VL: clean はどこでもピンチで拡大が無効" "$OUT_A" "どこでもピンチで拡大の有効状態 (accessibility_pinch_to_zoom_anywhere_enabled) = 0（無効です）"
expect_contains "VL: rooted はどこでもピンチで拡大の有効を検出" "$OUT_B" "どこでもピンチで拡大の有効状態 (accessibility_pinch_to_zoom_anywhere_enabled) = 1"

echo "== シナリオVM: コンテキスト画面タイムアウトと画面拡大の端到達ハプティクス =="
expect_contains "VM: clean はコンテキスト画面タイムアウトが無効" "$OUT_A" "コンテキスト画面タイムアウトの有効状態 (contextual_screen_timeout_enabled) = 0（無効です）"
expect_contains "VM: rooted はコンテキスト画面タイムアウトの有効を検出" "$OUT_B" "コンテキスト画面タイムアウトの有効状態 (contextual_screen_timeout_enabled) = 1"
expect_contains "VM: clean は画面拡大の端到達ハプティクスが無効" "$OUT_A" "画面拡大の端到達ハプティクスの有効状態 (accessibility_display_magnification_edge_haptic_enabled) = 0（無効です）"
expect_contains "VM: rooted は画面拡大の端到達ハプティクスの有効を検出" "$OUT_B" "画面拡大の端到達ハプティクスの有効状態 (accessibility_display_magnification_edge_haptic_enabled) = 1"

echo "== シナリオVN: Wear電源異常サービスと手首検出による自動ロック =="
expect_contains "VN: clean はWear電源異常サービスが無効" "$OUT_A" "Wear電源異常サービスの有効状態 (wear_power_anomaly_service_enabled) = 0（無効です）"
expect_contains "VN: rooted はWear電源異常サービスの有効を検出" "$OUT_B" "Wear電源異常サービスの有効状態 (wear_power_anomaly_service_enabled) = 1"
expect_contains "VN: clean は手首検出による自動ロックが無効" "$OUT_A" "手首検出による自動ロックの有効状態 (wear_wrist_detection_auto_locking_enabled) = 0（無効です）"
expect_contains "VN: rooted は手首検出による自動ロックの有効を検出" "$OUT_B" "手首検出による自動ロックの有効状態 (wear_wrist_detection_auto_locking_enabled) = 1"

echo "== シナリオVO: 一貫した通知ブロック体験とウォッチフェイス編集のタッチ長押し =="
expect_contains "VO: clean は一貫した通知ブロック体験が無効" "$OUT_A" "一貫した通知ブロック体験の有効状態 (consistent_notification_blocking_enabled) = 0（無効です）"
expect_contains "VO: rooted は一貫した通知ブロック体験の有効を検出" "$OUT_B" "一貫した通知ブロック体験の有効状態 (consistent_notification_blocking_enabled) = 1"
expect_contains "VO: clean はウォッチフェイス編集のタッチ長押しが無効" "$OUT_A" "ウォッチフェイス編集のタッチ長押しの有効状態 (gesture_touch_and_hold_watchface_enabled) = 0（無効です）"
expect_contains "VO: rooted はウォッチフェイス編集のタッチ長押しの有効を検出" "$OUT_B" "ウォッチフェイス編集のタッチ長押しの有効状態 (gesture_touch_and_hold_watchface_enabled) = 1"

echo "== シナリオVP: 自動モード時の画面の明るさとウェアラブル端末のランチャーUIモード =="
expect_contains "VP: clean は自動モード時の画面の明るさなし" "$OUT_A" "自動モード時の画面の明るさ (screen_brightness_for_als) は設定されていません"
expect_contains "VP: rooted は自動モード時の画面の明るさを検出" "$OUT_B" "自動モード時の画面の明るさ (screen_brightness_for_als) = 1"
expect_contains "VP: clean はウェアラブル端末のランチャーUIモードなし" "$OUT_A" "ウェアラブル端末のランチャーUIモード (wear_launcher_ui_mode) は設定されていません"
expect_contains "VP: rooted はウェアラブル端末のランチャーUIモードを検出" "$OUT_B" "ウェアラブル端末のランチャーUIモード (wear_launcher_ui_mode) = 1"

echo "== シナリオVQ: ステム主ボタンの短押し動作と二度押し動作の上書き =="
expect_contains "VQ: clean はステム主ボタンの短押し動作の上書きなし" "$OUT_A" "ステム主ボタンの短押し動作の上書き (stem_primary_button_short_press) は設定されていません"
expect_contains "VQ: rooted はステム主ボタンの短押し動作の上書きを検出" "$OUT_B" "ステム主ボタンの短押し動作の上書き (stem_primary_button_short_press) = 1"
expect_contains "VQ: clean はステム主ボタンの二度押し動作の上書きなし" "$OUT_A" "ステム主ボタンの二度押し動作の上書き (stem_primary_button_double_press) は設定されていません"
expect_contains "VQ: rooted はステム主ボタンの二度押し動作の上書きを検出" "$OUT_B" "ステム主ボタンの二度押し動作の上書き (stem_primary_button_double_press) = 2"

echo "== シナリオVR: ステム主ボタンの三度押し動作と長押し動作の上書き =="
expect_contains "VR: clean はステム主ボタンの三度押し動作の上書きなし" "$OUT_A" "ステム主ボタンの三度押し動作の上書き (stem_primary_button_triple_press) は設定されていません"
expect_contains "VR: rooted はステム主ボタンの三度押し動作の上書きを検出" "$OUT_B" "ステム主ボタンの三度押し動作の上書き (stem_primary_button_triple_press) = 3"
expect_contains "VR: clean はステム主ボタンの長押し動作の上書きなし" "$OUT_A" "ステム主ボタンの長押し動作の上書き (stem_primary_button_long_press) は設定されていません"
expect_contains "VR: rooted はステム主ボタンの長押し動作の上書きを検出" "$OUT_B" "ステム主ボタンの長押し動作の上書き (stem_primary_button_long_press) = 4"

echo "== シナリオVS: 指紋仮想センサーとアラームストリームの着信音連動ミュート =="
expect_contains "VS: clean は指紋仮想センサーの有効状態なし" "$OUT_A" "指紋仮想センサーの有効状態 (biometric_fingerprint_virtual_enabled) は設定されていません"
expect_contains "VS: rooted は指紋仮想センサーの有効状態を検出" "$OUT_B" "指紋仮想センサーの有効状態 (biometric_fingerprint_virtual_enabled) = 1"
expect_contains "VS: clean はアラームストリームの着信音連動ミュートなし" "$OUT_A" "アラームストリームの着信音連動ミュート (mute_alarm_stream_with_ringer_mode) は設定されていません"
expect_contains "VS: rooted はアラームストリームの着信音連動ミュートを検出" "$OUT_B" "アラームストリームの着信音連動ミュート (mute_alarm_stream_with_ringer_mode) = 1"

echo "== シナリオVT: 顔仮想センサーと従来型ロック解除インテントでのアクティブアンロック =="
expect_contains "VT: clean は顔仮想センサーの有効状態なし" "$OUT_A" "顔仮想センサーの有効状態 (biometric_face_virtual_enabled) は設定されていません"
expect_contains "VT: rooted は顔仮想センサーの有効状態を検出" "$OUT_B" "顔仮想センサーの有効状態 (biometric_face_virtual_enabled) = 1"
expect_contains "VT: clean は従来型ロック解除インテントでのアクティブアンロック起動なし" "$OUT_A" "従来型ロック解除インテントでのアクティブアンロック起動 (active_unlock_on_unlock_intent_legacy) は設定されていません"
expect_contains "VT: rooted は従来型ロック解除インテントでのアクティブアンロック起動を検出" "$OUT_B" "従来型ロック解除インテントでのアクティブアンロック起動 (active_unlock_on_unlock_intent_legacy) = 1"

echo "== シナリオVU: Bluetooth LEブロードキャスト互換性改善と全エントリポイント検索 =="
expect_contains "VU: clean はBluetooth LEブロードキャストの互換性改善なし" "$OUT_A" "Bluetooth LEブロードキャストの互換性改善 (bluetooth_le_broadcast_improve_compatibility) は設定されていません"
expect_contains "VU: rooted はBluetooth LEブロードキャストの互換性改善を検出" "$OUT_B" "Bluetooth LEブロードキャストの互換性改善 (bluetooth_le_broadcast_improve_compatibility) = 1"
expect_contains "VU: clean は全エントリポイントからの検索起動なし" "$OUT_A" "全エントリポイントからの検索起動 (search_all_entrypoints_enabled) は設定されていません"
expect_contains "VU: rooted は全エントリポイントからの検索起動を検出" "$OUT_B" "全エントリポイントからの検索起動 (search_all_entrypoints_enabled) = 1"

echo "== シナリオVV: 音量安全機能としてのCSDとVisual Queryユーザー補助検出 =="
expect_contains "VV: clean は音量安全機能としてのCSDなし" "$OUT_A" "音量安全機能としてのCSD (audio_safe_csd_as_a_feature_enabled) は設定されていません"
expect_contains "VV: rooted は音量安全機能としてのCSDを検出" "$OUT_B" "音量安全機能としてのCSD (audio_safe_csd_as_a_feature_enabled) = 1"
expect_contains "VV: clean はVisual Queryのユーザー補助検出なし" "$OUT_A" "Visual Queryのユーザー補助検出 (visual_query_accessibility_detection_enabled) は設定されていません"
expect_contains "VV: rooted はVisual Queryのユーザー補助検出を検出" "$OUT_B" "Visual Queryのユーザー補助検出 (visual_query_accessibility_detection_enabled) = 1"

echo "== シナリオVW: 緊急熱アラートの無効化とオンデバイスインテリジェンスのアンバインドタイムアウト =="
expect_contains "VW: clean は緊急熱アラートの無効化なし" "$OUT_A" "緊急熱アラートの無効化 (emergency_thermal_alert_disabled) は設定されていません"
expect_contains "VW: rooted は緊急熱アラートの無効化を検出" "$OUT_B" "緊急熱アラートの無効化 (emergency_thermal_alert_disabled) = 1"
expect_contains "VW: clean はオンデバイスインテリジェンスのアンバインドタイムアウトなし" "$OUT_A" "オンデバイスインテリジェンスのアンバインドタイムアウト (on_device_intelligence_unbind_timeout_ms) は設定されていません"
expect_contains "VW: rooted はオンデバイスインテリジェンスのアンバインドタイムアウトを検出" "$OUT_B" "オンデバイスインテリジェンスのアンバインドタイムアウト (on_device_intelligence_unbind_timeout_ms) = 1"

echo "== シナリオVX: プライマリGAIAアカウント削除の許可とオンデバイスインテリジェンスのアイドルタイムアウト =="
expect_contains "VX: clean はプライマリGAIAアカウント削除の許可なし" "$OUT_A" "プライマリGAIAアカウント削除の許可 (allow_primary_gaia_account_removal_for_tests) は設定されていません"
expect_contains "VX: rooted はプライマリGAIAアカウント削除の許可を検出" "$OUT_B" "プライマリGAIAアカウント削除の許可 (allow_primary_gaia_account_removal_for_tests) = 1"
expect_contains "VX: clean はオンデバイスインテリジェンスのアイドルタイムアウトなし" "$OUT_A" "オンデバイスインテリジェンスのアイドルタイムアウト (on_device_intelligence_idle_timeout_ms) は設定されていません"
expect_contains "VX: rooted はオンデバイスインテリジェンスのアイドルタイムアウトを検出" "$OUT_B" "オンデバイスインテリジェンスのアイドルタイムアウト (on_device_intelligence_idle_timeout_ms) = 1"

echo "== シナリオVY: ユーザー補助ジェスチャの対象とオンデバイス推論のアンバインドタイムアウト =="
expect_contains "VY: clean はユーザー補助ジェスチャの対象なし" "$OUT_A" "ユーザー補助ジェスチャの対象 (accessibility_gesture_targets) は設定されていません"
expect_contains "VY: rooted はユーザー補助ジェスチャの対象を検出" "$OUT_B" "ユーザー補助ジェスチャの対象 (accessibility_gesture_targets) = com.example.a11y/.A11yService"
expect_contains "VY: clean はオンデバイス推論のアンバインドタイムアウトなし" "$OUT_A" "オンデバイス推論のアンバインドタイムアウト (on_device_inference_unbind_timeout_ms) は設定されていません"
expect_contains "VY: rooted はオンデバイス推論のアンバインドタイムアウトを検出" "$OUT_B" "オンデバイス推論のアンバインドタイムアウト (on_device_inference_unbind_timeout_ms) = 1"

echo "== シナリオVZ: Bluetooth LEブロードキャストのフォールバックアドレスとアシストハンドルの学習経過時間 =="
expect_contains "VZ: clean はBluetooth LEブロードキャストのフォールバックアドレスなし" "$OUT_A" "Bluetooth LEブロードキャストのフォールバック有効デバイスアドレス (bluetooth_le_broadcast_fallback_active_device_address) は設定されていません"
expect_contains "VZ: rooted はBluetooth LEブロードキャストのフォールバックアドレスを検出" "$OUT_B" "Bluetooth LEブロードキャストのフォールバック有効デバイスアドレス (bluetooth_le_broadcast_fallback_active_device_address) = AA:BB:CC:DD:EE:FF"
expect_contains "VZ: clean はアシストハンドルの学習経過時間なし" "$OUT_A" "アシストハンドルの学習経過時間 (reminder_exp_learning_time_elapsed) は設定されていません"
expect_contains "VZ: rooted はアシストハンドルの学習経過時間を検出" "$OUT_B" "アシストハンドルの学習経過時間 (reminder_exp_learning_time_elapsed) = 1"

echo "== シナリオWA: Wearユーザー補助ジェスチャーのOOBE中設定とアシストハンドルの学習イベント回数 =="
expect_contains "WA: clean はWearユーザー補助ジェスチャーのOOBE中設定なし" "$OUT_A" "Wearユーザー補助ジェスチャーのOOBE中設定 (wear_accessibility_gesture_enabled_during_oobe) は設定されていません"
expect_contains "WA: rooted はWearユーザー補助ジェスチャーのOOBE中設定を検出" "$OUT_B" "Wearユーザー補助ジェスチャーのOOBE中設定 (wear_accessibility_gesture_enabled_during_oobe) = 1"
expect_contains "WA: clean はアシストハンドルの学習イベント回数なし" "$OUT_A" "アシストハンドルの学習イベント回数 (reminder_exp_learning_event_count) は設定されていません"
expect_contains "WA: rooted はアシストハンドルの学習イベント回数を検出" "$OUT_B" "アシストハンドルの学習イベント回数 (reminder_exp_learning_event_count) = 1"

echo "== シナリオWB: データストール回復のアクション時間とeUICC初期化のタイムアウト =="
expect_contains "WB: clean はデータストール回復のアクション時間なし" "$OUT_A" "データストール回復のアクション時間 (dsrm_duration_millis) は設定されていません"
expect_contains "WB: rooted はデータストール回復のアクション時間を検出" "$OUT_B" "データストール回復のアクション時間 (dsrm_duration_millis) = 1"
expect_contains "WB: clean はeUICC初期化のタイムアウトなし" "$OUT_A" "eUICC初期化のタイムアウト (euicc_factory_reset_timeout_millis) は設定されていません"
expect_contains "WB: rooted はeUICC初期化のタイムアウトを検出" "$OUT_B" "eUICC初期化のタイムアウト (euicc_factory_reset_timeout_millis) = 1"

echo "== シナリオWC: eUICCスロット切替と不可視プロファイル削除のタイムアウト =="
expect_contains "WC: clean はeUICCスロット切替のタイムアウトなし" "$OUT_A" "eUICCスロット切替のタイムアウト (euicc_switch_slot_timeout_millis) は設定されていません"
expect_contains "WC: rooted はeUICCスロット切替のタイムアウトを検出" "$OUT_B" "eUICCスロット切替のタイムアウト (euicc_switch_slot_timeout_millis) = 1"
expect_contains "WC: clean はeUICC不可視プロファイル削除のタイムアウトなし" "$OUT_A" "eUICC不可視プロファイル削除のタイムアウト (euicc_removing_invisible_profiles_timeout_millis) は設定されていません"
expect_contains "WC: rooted はeUICC不可視プロファイル削除のタイムアウトを検出" "$OUT_B" "eUICC不可視プロファイル削除のタイムアウト (euicc_removing_invisible_profiles_timeout_millis) = 1"

echo "== シナリオWD: マルチSIMスロット有効化のタイムアウトとデータストール回復の有効アクション一覧 =="
expect_contains "WD: clean はマルチSIMスロット有効化のタイムアウトなし" "$OUT_A" "マルチSIMスロット有効化のタイムアウト (enable_multi_slot_timeout_millis) は設定されていません"
expect_contains "WD: rooted はマルチSIMスロット有効化のタイムアウトを検出" "$OUT_B" "マルチSIMスロット有効化のタイムアウト (enable_multi_slot_timeout_millis) = 1"
expect_contains "WD: clean はデータストール回復の有効アクション一覧なし" "$OUT_A" "データストール回復の有効アクション一覧 (dsrm_enabled_actions) は設定されていません"
expect_contains "WD: rooted はデータストール回復の有効アクション一覧を検出" "$OUT_B" "データストール回復の有効アクション一覧 (dsrm_enabled_actions) = 1"

echo "== シナリオWE: 生体認証の必須化と高度な保護のUSBデータ保護 =="
expect_contains "WE: clean は生体認証の必須化なし" "$OUT_A" "生体認証の必須化 (mandatory_biometrics) は設定されていません"
expect_contains "WE: rooted は生体認証の必須化を検出" "$OUT_B" "生体認証の必須化 (mandatory_biometrics) = 1"
expect_contains "WE: clean は高度な保護のUSBデータ保護なし" "$OUT_A" "高度な保護のUSBデータ保護 (aapm_usb_data_protection) は設定されていません"
expect_contains "WE: rooted は高度な保護のUSBデータ保護を検出" "$OUT_B" "高度な保護のUSBデータ保護 (aapm_usb_data_protection) = 1"

echo "== シナリオWF: 物理キーボードのキーリピートとデュアルシェード =="
expect_contains "WF: clean はキーリピートなし" "$OUT_A" "物理キーボードのキーリピート (key_repeat_enabled) は設定されていません"
expect_contains "WF: rooted はキーリピートを検出" "$OUT_B" "物理キーボードのキーリピート (key_repeat_enabled) = 1"
expect_contains "WF: clean はデュアルシェードなし" "$OUT_A" "デュアルシェード (dual_shade) は設定されていません"
expect_contains "WF: rooted はデュアルシェードを検出" "$OUT_B" "デュアルシェード (dual_shade) = 1"

echo "== シナリオWG: ダブルタップでスリープとマウスの垂直スクロール反転 =="
expect_contains "WG: clean はダブルタップでスリープなし" "$OUT_A" "ダブルタップでスリープ (double_tap_to_sleep) は設定されていません"
expect_contains "WG: rooted はダブルタップでスリープを検出" "$OUT_B" "ダブルタップでスリープ (double_tap_to_sleep) = 1"
expect_contains "WG: clean はマウスの垂直スクロール反転なし" "$OUT_A" "マウスの垂直スクロール反転 (mouse_reverse_vertical_scrolling) は設定されていません"
expect_contains "WG: rooted はマウスの垂直スクロール反転を検出" "$OUT_B" "マウスの垂直スクロール反転 (mouse_reverse_vertical_scrolling) = 1"

echo "== シナリオWH: マウスの主ボタン入れ替えとポインターの輪郭スタイル =="
expect_contains "WH: clean はマウスの主ボタン入れ替えなし" "$OUT_A" "マウスの主ボタン入れ替え (mouse_swap_primary_button) は設定されていません"
expect_contains "WH: rooted はマウスの主ボタン入れ替えを検出" "$OUT_B" "マウスの主ボタン入れ替え (mouse_swap_primary_button) = 1"
expect_contains "WH: clean はポインターの輪郭スタイルなし" "$OUT_A" "ポインターの輪郭スタイル (pointer_stroke_style) は設定されていません"
expect_contains "WH: rooted はポインターの輪郭スタイルを検出" "$OUT_B" "ポインターの輪郭スタイル (pointer_stroke_style) = 1"

echo "== シナリオWI: マウスのスクロール加速とスクロール速度 =="
expect_contains "WI: clean はマウスのスクロール加速なし" "$OUT_A" "マウスのスクロール加速 (mouse_scrolling_acceleration) は設定されていません"
expect_contains "WI: rooted はマウスのスクロール加速を検出" "$OUT_B" "マウスのスクロール加速 (mouse_scrolling_acceleration) = 1"
expect_contains "WI: clean はマウスのスクロール速度なし" "$OUT_A" "マウスのスクロール速度 (mouse_scrolling_speed) は設定されていません"
expect_contains "WI: rooted はマウスのスクロール速度を検出" "$OUT_B" "マウスのスクロール速度 (mouse_scrolling_speed) = 1"

echo "== シナリオWJ: タッチパッド入力の可視化とシステムジェスチャー =="
expect_contains "WJ: clean はタッチパッド入力の可視化なし" "$OUT_A" "タッチパッド入力の可視化 (touchpad_visualizer) は設定されていません"
expect_contains "WJ: rooted はタッチパッド入力の可視化を検出" "$OUT_B" "タッチパッド入力の可視化 (touchpad_visualizer) = 1"
expect_contains "WJ: clean はタッチパッドのシステムジェスチャーなし" "$OUT_A" "タッチパッドのシステムジェスチャー (touchpad_system_gestures) は設定されていません"
expect_contains "WJ: rooted はタッチパッドのシステムジェスチャーを検出" "$OUT_B" "タッチパッドのシステムジェスチャー (touchpad_system_gestures) = 1"

echo "== シナリオWK: タッチパッドの3本指タップカスタマイズと加速 =="
expect_contains "WK: clean はタッチパッドの3本指タップカスタマイズなし" "$OUT_A" "タッチパッドの3本指タップカスタマイズ (touchpad_three_finger_tap_customization) は設定されていません"
expect_contains "WK: rooted はタッチパッドの3本指タップカスタマイズを検出" "$OUT_B" "タッチパッドの3本指タップカスタマイズ (touchpad_three_finger_tap_customization) = 1"
expect_contains "WK: clean はタッチパッドの加速なし" "$OUT_A" "タッチパッドの加速 (touchpad_acceleration_enabled) は設定されていません"
expect_contains "WK: rooted はタッチパッドの加速を検出" "$OUT_B" "タッチパッドの加速 (touchpad_acceleration_enabled) = 1"

echo "== シナリオWL: 優先地域と内蔵ディスプレイのミラーリング =="
expect_contains "WL: clean は優先地域なし" "$OUT_A" "優先地域 (preferred_region) は設定されていません"
expect_contains "WL: rooted は優先地域を検出" "$OUT_B" "優先地域 (preferred_region) = 1"
expect_contains "WL: clean は内蔵ディスプレイのミラーリングなし" "$OUT_A" "内蔵ディスプレイのミラーリング (mirror_built_in_display) は設定されていません"
expect_contains "WL: rooted は内蔵ディスプレイのミラーリングを検出" "$OUT_B" "内蔵ディスプレイのミラーリング (mirror_built_in_display) = 1"

echo "== シナリオWM: 画面オフ時の指紋ロック解除とタイムゾーン変更通知 =="
expect_contains "WM: clean は画面オフ時の指紋ロック解除なし" "$OUT_A" "画面オフ時の指紋ロック解除 (screen_off_udfps_enabled) は設定されていません"
expect_contains "WM: rooted は画面オフ時の指紋ロック解除を検出" "$OUT_B" "画面オフ時の指紋ロック解除 (screen_off_udfps_enabled) = 1"
expect_contains "WM: clean はタイムゾーン変更通知なし" "$OUT_A" "タイムゾーン変更通知 (time_zone_notifications) は設定されていません"
expect_contains "WM: rooted はタイムゾーン変更通知を検出" "$OUT_B" "タイムゾーン変更通知 (time_zone_notifications) = 1"

echo "== シナリオWO: キーロック画面での指紋認証と顔認証 =="
expect_contains "WO: clean はキーロック画面での指紋認証なし" "$OUT_A" "キーロック画面での指紋認証 (fingerprint_keyguard_enabled) は設定されていません"
expect_contains "WO: rooted はキーロック画面での指紋認証を検出" "$OUT_B" "キーロック画面での指紋認証 (fingerprint_keyguard_enabled) = 1"
expect_contains "WO: clean はキーロック画面での顔認証なし" "$OUT_A" "キーロック画面での顔認証 (face_keyguard_enabled) は設定されていません"
expect_contains "WO: rooted はキーロック画面での顔認証を検出" "$OUT_B" "キーロック画面での顔認証 (face_keyguard_enabled) = 1"

echo "== シナリオWP: アプリでの指紋認証と顔認証 =="
expect_contains "WP: clean はアプリでの指紋認証なし" "$OUT_A" "アプリでの指紋認証 (fingerptint_app_enabled) は設定されていません"
expect_contains "WP: rooted はアプリでの指紋認証を検出" "$OUT_B" "アプリでの指紋認証 (fingerptint_app_enabled) = 1"
expect_contains "WP: clean はアプリでの顔認証なし" "$OUT_A" "アプリでの顔認証 (face_app_enabled) は設定されていません"
expect_contains "WP: rooted はアプリでの顔認証を検出" "$OUT_B" "アプリでの顔認証 (face_app_enabled) = 1"

echo "== シナリオWQ: 自動クリックの微小なカーソル移動の無視と左クリックへの復帰 =="
expect_contains "WQ: clean は自動クリックの微小なカーソル移動の無視なし" "$OUT_A" "自動クリックの微小なカーソル移動の無視 (accessibility_autoclick_ignore_minor_cursor_movement) は設定されていません"
expect_contains "WQ: rooted は自動クリックの微小なカーソル移動の無視を検出" "$OUT_B" "自動クリックの微小なカーソル移動の無視 (accessibility_autoclick_ignore_minor_cursor_movement) = 1"
expect_contains "WQ: clean は自動クリックの左クリックへの復帰なし" "$OUT_A" "自動クリックの左クリックへの復帰 (accessibility_autoclick_revert_to_left_click) は設定されていません"
expect_contains "WQ: rooted は自動クリックの左クリックへの復帰を検出" "$OUT_B" "自動クリックの左クリックへの復帰 (accessibility_autoclick_revert_to_left_click) = 1"

echo "== シナリオWR: アダプティブ接続のWi-Fiスコアラーとモバイルネットワーク =="
expect_contains "WR: clean はアダプティブ接続のWi-Fiスコアラーなし" "$OUT_A" "アダプティブ接続のWi-Fiスコアラー (adaptive_connectivity_wifi_enabled) は設定されていません"
expect_contains "WR: rooted はアダプティブ接続のWi-Fiスコアラーを検出" "$OUT_B" "アダプティブ接続のWi-Fiスコアラー (adaptive_connectivity_wifi_enabled) = 1"
expect_contains "WR: clean はアダプティブ接続のモバイルネットワークなし" "$OUT_A" "アダプティブ接続のモバイルネットワーク (adaptive_connectivity_mobile_network_enabled) は設定されていません"
expect_contains "WR: rooted はアダプティブ接続のモバイルネットワークを検出" "$OUT_B" "アダプティブ接続のモバイルネットワーク (adaptive_connectivity_mobile_network_enabled) = 1"

echo "== シナリオWS: 画面拡大のカーソル追従モードとブラウザのコンテンツフィルタ =="
expect_contains "WS: clean は画面拡大のカーソル追従モードなし" "$OUT_A" "画面拡大のカーソル追従モード (accessibility_magnification_cursor_following_mode) は設定されていません"
expect_contains "WS: rooted は画面拡大のカーソル追従モードを検出" "$OUT_B" "画面拡大のカーソル追従モード (accessibility_magnification_cursor_following_mode) = 1"
expect_contains "WS: clean はブラウザのコンテンツフィルタなし" "$OUT_A" "ブラウザのコンテンツフィルタ (browser_content_filters_enabled) は設定されていません"
expect_contains "WS: rooted はブラウザのコンテンツフィルタを検出" "$OUT_B" "ブラウザのコンテンツフィルタ (browser_content_filters_enabled) = 1"

echo "== シナリオWT: 検索のコンテンツフィルタと高コントラスト文字の矩形プロンプト状態 =="
expect_contains "WT: clean は検索のコンテンツフィルタなし" "$OUT_A" "検索のコンテンツフィルタ (search_content_filters_enabled) は設定されていません"
expect_contains "WT: rooted は検索のコンテンツフィルタを検出" "$OUT_B" "検索のコンテンツフィルタ (search_content_filters_enabled) = 1"
expect_contains "WT: clean は高コントラスト文字の矩形プロンプト状態なし" "$OUT_A" "高コントラスト文字の矩形プロンプト状態 (accessibility_hct_rect_prompt_status) は設定されていません"
expect_contains "WT: rooted は高コントラスト文字の矩形プロンプト状態を検出" "$OUT_B" "高コントラスト文字の矩形プロンプト状態 (accessibility_hct_rect_prompt_status) = 1"

echo "== シナリオWU: 常時表示の壁紙とロック画面通知の最小化 =="
expect_contains "WU: clean は常時表示の壁紙なし" "$OUT_A" "常時表示の壁紙 (doze_always_on_wallpaper_enabled) は設定されていません"
expect_contains "WU: rooted は常時表示の壁紙を検出" "$OUT_B" "常時表示の壁紙 (doze_always_on_wallpaper_enabled) = 1"
expect_contains "WU: clean はロック画面通知の最小化なし" "$OUT_A" "ロック画面通知の最小化 (lock_screen_notification_minimalism) は設定されていません"
expect_contains "WU: rooted はロック画面通知の最小化を検出" "$OUT_B" "ロック画面通知の最小化 (lock_screen_notification_minimalism) = 1"

echo "== シナリオWV: スクリーンセーバーの姿勢時起動と電源ボタン二度押しジェスチャー =="
expect_contains "WV: clean はスクリーンセーバーの姿勢時起動なし" "$OUT_A" "スクリーンセーバーの姿勢時起動 (screensaver_activate_on_postured) は設定されていません"
expect_contains "WV: rooted はスクリーンセーバーの姿勢時起動を検出" "$OUT_B" "スクリーンセーバーの姿勢時起動 (screensaver_activate_on_postured) = 1"
expect_contains "WV: clean は電源ボタン二度押しジェスチャーなし" "$OUT_A" "電源ボタン二度押しジェスチャー (double_tap_power_button_gesture_enabled) は設定されていません"
expect_contains "WV: rooted は電源ボタン二度押しジェスチャーを検出" "$OUT_B" "電源ボタン二度押しジェスチャー (double_tap_power_button_gesture_enabled) = 1"

echo "== シナリオWW: グランサブルハブの開始タイミングとヒンジ角度リッドイベント =="
expect_contains "WW: clean はグランサブルハブの開始タイミングなし" "$OUT_A" "グランサブルハブの開始タイミング (when_to_start_glanceable_hub) は設定されていません"
expect_contains "WW: rooted はグランサブルハブの開始タイミングを検出" "$OUT_B" "グランサブルハブの開始タイミング (when_to_start_glanceable_hub) = 1"
expect_contains "WW: clean はヒンジ角度リッドイベントなし" "$OUT_A" "ヒンジ角度リッドイベント (hinge_angle_lidevent_enabled) は設定されていません"
expect_contains "WW: rooted はヒンジ角度リッドイベントを検出" "$OUT_B" "ヒンジ角度リッドイベント (hinge_angle_lidevent_enabled) = 1"

echo "== シナリオYN: グランサブルハブとスクリーンセーバーのワイヤレス充電時のみ開始 =="
expect_contains "YN: clean はグランサブルハブのワイヤレス充電時のみ開始なし" "$OUT_A" "グランサブルハブのワイヤレス充電時のみ開始 (glanceable_hub_restrict_to_writeless_charging) は設定されていません"
expect_contains "YN: rooted はグランサブルハブのワイヤレス充電時のみ開始を検出" "$OUT_B" "グランサブルハブのワイヤレス充電時のみ開始 (glanceable_hub_restrict_to_writeless_charging) = 1"
expect_contains "YN: clean はスクリーンセーバーのワイヤレス充電時のみ開始なし" "$OUT_A" "スクリーンセーバーのワイヤレス充電時のみ開始 (screensaver_restrict_to_writeless_charging) は設定されていません"
expect_contains "YN: rooted はスクリーンセーバーのワイヤレス充電時のみ開始を検出" "$OUT_B" "スクリーンセーバーのワイヤレス充電時のみ開始 (screensaver_restrict_to_writeless_charging) = 1"

echo "== シナリオYO: AppFunctionエージェント許可リストとWiMAXネットワーク利用可能通知 =="
expect_contains "YO: clean はAppFunctionエージェント許可リストの有効化なし" "$OUT_A" "AppFunctionエージェント許可リストの有効化 (app_function_agent_allowlist_enabled) は設定されていません"
expect_contains "YO: rooted はAppFunctionエージェント許可リストの有効化を検出" "$OUT_B" "AppFunctionエージェント許可リストの有効化 (app_function_agent_allowlist_enabled) = 1"
expect_contains "YO: clean はWiMAXネットワーク利用可能通知なし" "$OUT_A" "WiMAXネットワーク利用可能通知 (wimax_networks_available_notification_on) は設定されていません"
expect_contains "YO: rooted はWiMAXネットワーク利用可能通知を検出" "$OUT_B" "WiMAXネットワーク利用可能通知 (wimax_networks_available_notification_on) = 1"

echo "== シナリオYP: 画面左上コーナーと右上コーナーのアクション =="
expect_contains "YP: clean は画面左上コーナーのアクションなし" "$OUT_A" "画面左上コーナーのアクション (action_corner_top_left_action) は設定されていません"
expect_contains "YP: rooted は画面左上コーナーのアクションを検出" "$OUT_B" "画面左上コーナーのアクション (action_corner_top_left_action) = 1"
expect_contains "YP: clean は画面右上コーナーのアクションなし" "$OUT_A" "画面右上コーナーのアクション (action_corner_top_right_action) は設定されていません"
expect_contains "YP: rooted は画面右上コーナーのアクションを検出" "$OUT_B" "画面右上コーナーのアクション (action_corner_top_right_action) = 1"

echo "== シナリオYQ: 画面左下コーナーと右下コーナーのアクション =="
expect_contains "YQ: clean は画面左下コーナーのアクションなし" "$OUT_A" "画面左下コーナーのアクション (action_corner_bottom_left_action) は設定されていません"
expect_contains "YQ: rooted は画面左下コーナーのアクションを検出" "$OUT_B" "画面左下コーナーのアクション (action_corner_bottom_left_action) = 1"
expect_contains "YQ: clean は画面右下コーナーのアクションなし" "$OUT_A" "画面右下コーナーのアクション (action_corner_bottom_right_action) は設定されていません"
expect_contains "YQ: rooted は画面右下コーナーのアクションを検出" "$OUT_B" "画面右下コーナーのアクション (action_corner_bottom_right_action) = 1"

echo "== シナリオYR: EM値 =="
expect_contains "YR: clean はEM値なし" "$OUT_A" "EM値 (em_value) は設定されていません"
expect_contains "YR: rooted はEM値を検出" "$OUT_B" "EM値 (em_value) = 1"

echo "== シナリオYS: ウェアラブルのステムボタン1の種別とデータ =="
expect_contains "YS: clean はステムボタン1の種別なし" "$OUT_A" "ウェアラブルのステムボタン1の種別 (STEM_1_TYPE) は設定されていません"
expect_contains "YS: rooted はステムボタン1の種別を検出" "$OUT_B" "ウェアラブルのステムボタン1の種別 (STEM_1_TYPE) = 1"
expect_contains "YS: clean はステムボタン1のデータなし" "$OUT_A" "ウェアラブルのステムボタン1のデータ (STEM_1_DATA) は設定されていません"
expect_contains "YS: rooted はステムボタン1のデータを検出" "$OUT_B" "ウェアラブルのステムボタン1のデータ (STEM_1_DATA) = 1"

echo "== シナリオYT: ウェアラブルのステムボタン2の種別とデータ =="
expect_contains "YT: clean はステムボタン2の種別なし" "$OUT_A" "ウェアラブルのステムボタン2の種別 (STEM_2_TYPE) は設定されていません"
expect_contains "YT: rooted はステムボタン2の種別を検出" "$OUT_B" "ウェアラブルのステムボタン2の種別 (STEM_2_TYPE) = 1"
expect_contains "YT: clean はステムボタン2のデータなし" "$OUT_A" "ウェアラブルのステムボタン2のデータ (STEM_2_DATA) は設定されていません"
expect_contains "YT: rooted はステムボタン2のデータを検出" "$OUT_B" "ウェアラブルのステムボタン2のデータ (STEM_2_DATA) = 1"

echo "== シナリオYU: ウェアラブルのステムボタン1と2のデフォルトデータ =="
expect_contains "YU: clean はステムボタン1のデフォルトデータなし" "$OUT_A" "ウェアラブルのステムボタン1のデフォルトデータ (STEM_1_DEFAULT_DATA) は設定されていません"
expect_contains "YU: rooted はステムボタン1のデフォルトデータを検出" "$OUT_B" "ウェアラブルのステムボタン1のデフォルトデータ (STEM_1_DEFAULT_DATA) = 1"
expect_contains "YU: clean はステムボタン2のデフォルトデータなし" "$OUT_A" "ウェアラブルのステムボタン2のデフォルトデータ (STEM_2_DEFAULT_DATA) は設定されていません"
expect_contains "YU: rooted はステムボタン2のデフォルトデータを検出" "$OUT_B" "ウェアラブルのステムボタン2のデフォルトデータ (STEM_2_DEFAULT_DATA) = 1"

echo "== シナリオYV: ウェアラブルのステムボタン3の種別とデータとデフォルトデータ =="
expect_contains "YV: clean はステムボタン3の種別なし" "$OUT_A" "ウェアラブルのステムボタン3の種別 (STEM_3_TYPE) は設定されていません"
expect_contains "YV: rooted はステムボタン3の種別を検出" "$OUT_B" "ウェアラブルのステムボタン3の種別 (STEM_3_TYPE) = 1"
expect_contains "YV: clean はステムボタン3のデータなし" "$OUT_A" "ウェアラブルのステムボタン3のデータ (STEM_3_DATA) は設定されていません"
expect_contains "YV: rooted はステムボタン3のデータを検出" "$OUT_B" "ウェアラブルのステムボタン3のデータ (STEM_3_DATA) = 1"
expect_contains "YV: clean はステムボタン3のデフォルトデータなし" "$OUT_A" "ウェアラブルのステムボタン3のデフォルトデータ (STEM_3_DEFAULT_DATA) は設定されていません"
expect_contains "YV: rooted はステムボタン3のデフォルトデータを検出" "$OUT_B" "ウェアラブルのステムボタン3のデフォルトデータ (STEM_3_DEFAULT_DATA) = 1"

echo "== シナリオYW: ウェアラブルのサンライトブースト =="
expect_contains "YW: clean はサンライトブーストなし" "$OUT_A" "ウェアラブルのサンライトブースト (com.android.server.display.HBM_SETTING_KEY) は設定されていません"
expect_contains "YW: rooted はサンライトブーストを検出" "$OUT_B" "ウェアラブルのサンライトブースト (com.android.server.display.HBM_SETTING_KEY) = 1"

echo "== シナリオYX: adb認証とTCP待ち受けポートのプロパティ =="
expect_contains "YX: clean はadb認証が有効" "$OUT_A" "ro.adb.secure = 1"
expect_contains "YX: rooted はadb認証の無効を検出" "$OUT_B" "ro.adb.secure = 0"
expect_contains "YX: clean はTCP待ち受けポートなし" "$OUT_A" "service.adb.tcp.port は設定されていません"
expect_contains "YX: rooted はTCP待ち受けポートを検出" "$OUT_B" "service.adb.tcp.port = 5555"

echo "== シナリオYY: 永続的なTCP待ち受けポートのプロパティ =="
expect_contains "YY: clean は永続TCP待ち受けポートなし" "$OUT_A" "persist.adb.tcp.port は設定されていません"
expect_contains "YY: rooted は永続TCP待ち受けポートを検出" "$OUT_B" "persist.adb.tcp.port = 5555"

echo "== シナリオZZ: adb root要求とカスタム待ち受けアドレスのプロパティ =="
expect_contains "ZZ: clean はadb root要求なし" "$OUT_A" "service.adb.root は有効化されていません"
expect_contains "ZZ: rooted はadb root要求を検出" "$OUT_B" "service.adb.root = 1"
expect_contains "ZZ: clean はカスタム待ち受けアドレスなし" "$OUT_A" "service.adb.listen_addrs は設定されていません"
expect_contains "ZZ: rooted はカスタム待ち受けアドレスを検出" "$OUT_B" "service.adb.listen_addrs = tcp:5555"

echo "== シナリオAAA: USB設定プロパティのadb含有 =="
expect_contains "AAA: clean は永続USB設定にadbなし" "$OUT_A" "persist.sys.usb.config に adb は含まれていません"
expect_contains "AAA: rooted は永続USB設定のadbを検出" "$OUT_B" "persist.sys.usb.config = mtp,adb"
expect_contains "AAA: clean は現在USB設定にadbなし" "$OUT_A" "sys.usb.config に adb は含まれていません"
expect_contains "AAA: rooted は現在USB設定のadbを検出" "$OUT_B" "sys.usb.config = mtp,adb"

echo "== シナリオAAB: USB実状態プロパティのadb含有 =="
expect_contains "AAB: clean はUSB実状態にadbなし" "$OUT_A" "sys.usb.state に adb は含まれていません"
expect_contains "AAB: rooted はUSB実状態のadbを検出" "$OUT_B" "sys.usb.state = mtp,adb"

echo "== シナリオAAC: adb TLS待ち受けポート =="
expect_contains "AAC: clean はTLS待ち受けポートなし" "$OUT_A" "service.adb.tls.port は設定されていません"
expect_contains "AAC: rooted はTLS待ち受けポートを検出" "$OUT_B" "service.adb.tls.port = 37000"

echo "== シナリオAAD: adb TLSサーバーの有効化プロパティ =="
expect_contains "AAD: clean はTLSサーバー無効" "$OUT_A" "persist.adb.tls_server.enable は有効化されていません"
expect_contains "AAD: rooted はTLSサーバー有効化を検出" "$OUT_B" "persist.adb.tls_server.enable = 1"

echo "== シナリオAAE: adbウォッチドッグの有効化プロパティ =="
expect_contains "AAE: clean はウォッチドッグ無効" "$OUT_A" "persist.adb.watchdog は有効化されていません"
expect_contains "AAE: rooted はウォッチドッグ有効化を検出" "$OUT_B" "persist.adb.watchdog = 1"

echo "== シナリオWX: 生体認証必須要件の充足状態と適応型認証の制限ロック無効化 =="
expect_contains "WX: clean は生体認証必須要件の充足状態なし" "$OUT_A" "生体認証必須要件の充足状態 (mandatory_biometrics_requirements_satisfied) は設定されていません"
expect_contains "WX: rooted は生体認証必須要件の充足状態を検出" "$OUT_B" "生体認証必須要件の充足状態 (mandatory_biometrics_requirements_satisfied) = 1"
expect_contains "WX: clean は適応型認証の制限ロック無効化なし" "$OUT_A" "適応型認証の制限ロック無効化 (disable_adaptive_auth_limit_lock) は設定されていません"
expect_contains "WX: rooted は適応型認証の制限ロック無効化を検出" "$OUT_B" "適応型認証の制限ロック無効化 (disable_adaptive_auth_limit_lock) = 1"

echo "== シナリオWY: Wi-Fi接続時のOTP通知の秘匿とOTP通知秘匿のロック時間 =="
expect_contains "WY: clean はWi-Fi接続時のOTP通知の秘匿なし" "$OUT_A" "Wi-Fi接続時のOTP通知の秘匿 (redact_otp_on_wifi) は設定されていません"
expect_contains "WY: rooted はWi-Fi接続時のOTP通知の秘匿を検出" "$OUT_B" "Wi-Fi接続時のOTP通知の秘匿 (redact_otp_on_wifi) = 1"
expect_contains "WY: clean はOTP通知秘匿のロック時間なし" "$OUT_A" "OTP通知秘匿のロック時間 (otp_redaction_lock_time) は設定されていません"
expect_contains "WY: rooted はOTP通知秘匿のロック時間を検出" "$OUT_B" "OTP通知秘匿のロック時間 (otp_redaction_lock_time) = 1"

echo "== シナリオWZ: キーボードジェスチャーのユーザー補助対象と互換UI教育の表示状態 =="
expect_contains "WZ: clean はキーボードジェスチャーのユーザー補助対象なし" "$OUT_A" "キーボードジェスチャーのユーザー補助対象 (accessibility_key_gesture_targets) は設定されていません"
expect_contains "WZ: rooted はキーボードジェスチャーのユーザー補助対象を検出" "$OUT_B" "キーボードジェスチャーのユーザー補助対象 (accessibility_key_gesture_targets) = 1"
expect_contains "WZ: clean は互換UI教育の表示状態なし" "$OUT_A" "互換UI教育の表示状態 (compat_ui_education_showing) は設定されていません"
expect_contains "WZ: rooted は互換UI教育の表示状態を検出" "$OUT_B" "互換UI教育の表示状態 (compat_ui_education_showing) = 1"

echo "== シナリオXA: 音声トリガー検出サービスの操作タイムアウトと1日あたり操作上限 =="
expect_contains "XA: clean は音声トリガー検出サービスの操作タイムアウトなし" "$OUT_A" "音声トリガー検出サービスの操作タイムアウト (sound_trigger_detection_service_op_timeout) は設定されていません"
expect_contains "XA: rooted は音声トリガー検出サービスの操作タイムアウトを検出" "$OUT_B" "音声トリガー検出サービスの操作タイムアウト (sound_trigger_detection_service_op_timeout) = 1"
expect_contains "XA: clean は1日あたりの音声トリガー検出サービス操作上限なし" "$OUT_A" "1日あたりの音声トリガー検出サービス操作上限 (max_sound_trigger_detection_service_ops_per_day) は設定されていません"
expect_contains "XA: rooted は1日あたりの音声トリガー検出サービス操作上限を検出" "$OUT_B" "1日あたりの音声トリガー検出サービス操作上限 (max_sound_trigger_detection_service_ops_per_day) = 1"

echo "== シナリオXB: 電源ボタン長押し動作の上書きとPSSプロファイリングの強制有効化 =="
expect_contains "XB: clean は電源ボタン長押し動作の上書きなし" "$OUT_A" "電源ボタン長押し動作の上書き (power_button_long_press) は設定されていません"
expect_contains "XB: rooted は電源ボタン長押し動作の上書きを検出" "$OUT_B" "電源ボタン長押し動作の上書き (power_button_long_press) = 1"
expect_contains "XB: clean はPSSプロファイリングの強制有効化なし" "$OUT_A" "PSSプロファイリングの強制有効化 (force_enable_pss_profiling) は設定されていません"
expect_contains "XB: rooted はPSSプロファイリングの強制有効化を検出" "$OUT_B" "PSSプロファイリングの強制有効化 (force_enable_pss_profiling) = 1"

echo "== シナリオXC: キャッシュ用ストレージ予約割合と同期の最大再試行遅延 =="
expect_contains "XC: clean はキャッシュ用ストレージ予約割合なし" "$OUT_A" "キャッシュ用ストレージ予約割合 (sys_storage_cache_percentage) は設定されていません"
expect_contains "XC: rooted はキャッシュ用ストレージ予約割合を検出" "$OUT_B" "キャッシュ用ストレージ予約割合 (sys_storage_cache_percentage) = 1"
expect_contains "XC: clean は同期の最大再試行遅延なし" "$OUT_A" "同期の最大再試行遅延 (sync_max_retry_delay_in_seconds) は設定されていません"
expect_contains "XC: rooted は同期の最大再試行遅延を検出" "$OUT_B" "同期の最大再試行遅延 (sync_max_retry_delay_in_seconds) = 1"

echo "== シナリオXD: インストール済みインスタントアプリのキャッシュ最小期間と最大期間 =="
expect_contains "XD: clean はキャッシュ最小期間なし" "$OUT_A" "インストール済みインスタントアプリのキャッシュ最小期間 (installed_instant_app_min_cache_period) は設定されていません"
expect_contains "XD: rooted はキャッシュ最小期間を検出" "$OUT_B" "インストール済みインスタントアプリのキャッシュ最小期間 (installed_instant_app_min_cache_period) = 1"
expect_contains "XD: clean はキャッシュ最大期間なし" "$OUT_A" "インストール済みインスタントアプリのキャッシュ最大期間 (installed_instant_app_max_cache_period) は設定されていません"
expect_contains "XD: rooted はキャッシュ最大期間を検出" "$OUT_B" "インストール済みインスタントアプリのキャッシュ最大期間 (installed_instant_app_max_cache_period) = 1"

echo "== シナリオXE: アンインストール済みインスタントアプリのキャッシュ最小期間と最大期間 =="
expect_contains "XE: clean はキャッシュ最小期間なし" "$OUT_A" "アンインストール済みインスタントアプリのキャッシュ最小期間 (uninstalled_instant_app_min_cache_period) は設定されていません"
expect_contains "XE: rooted はキャッシュ最小期間を検出" "$OUT_B" "アンインストール済みインスタントアプリのキャッシュ最小期間 (uninstalled_instant_app_min_cache_period) = 1"
expect_contains "XE: clean はキャッシュ最大期間なし" "$OUT_A" "アンインストール済みインスタントアプリのキャッシュ最大期間 (uninstalled_instant_app_max_cache_period) は設定されていません"
expect_contains "XE: rooted はキャッシュ最大期間を検出" "$OUT_B" "アンインストール済みインスタントアプリのキャッシュ最大期間 (uninstalled_instant_app_max_cache_period) = 1"

echo "== シナリオXF: 未使用の静的共有ライブラリのキャッシュ最小期間とストレージ設定キャッシュの更新しきい値 =="
expect_contains "XF: clean はキャッシュ最小期間なし" "$OUT_A" "未使用の静的共有ライブラリのキャッシュ最小期間 (unused_static_shared_lib_min_cache_period) は設定されていません"
expect_contains "XF: rooted はキャッシュ最小期間を検出" "$OUT_B" "未使用の静的共有ライブラリのキャッシュ最小期間 (unused_static_shared_lib_min_cache_period) = 1"
expect_contains "XF: clean は更新しきい値なし" "$OUT_A" "ストレージ設定キャッシュの更新しきい値 (storage_settings_clobber_threshold) は設定されていません"
expect_contains "XF: rooted は更新しきい値を検出" "$OUT_B" "ストレージ設定キャッシュの更新しきい値 (storage_settings_clobber_threshold) = 1"

echo "== シナリオXG: 非デバッグ可能ビルドの強制フラグとキャリアアプリ導入通知の非表示時間 =="
expect_contains "XG: clean は強制フラグなし" "$OUT_A" "非デバッグ可能ビルドの強制フラグ (force_non_debuggable_final_build_for_compat) は設定されていません"
expect_contains "XG: rooted は強制フラグを検出" "$OUT_B" "非デバッグ可能ビルドの強制フラグ (force_non_debuggable_final_build_for_compat) = 1"
expect_contains "XG: clean は非表示時間なし" "$OUT_A" "キャリアアプリ導入通知の非表示時間 (install_carrier_app_notification_sleep_millis) は設定されていません"
expect_contains "XG: rooted は非表示時間を検出" "$OUT_B" "キャリアアプリ導入通知の非表示時間 (install_carrier_app_notification_sleep_millis) = 1"

echo "== シナリオXH: 補聴デバイスのローカル環境音量とバックアップエージェントのタイムアウトパラメータ =="
expect_contains "XH: clean は環境音量なし" "$OUT_A" "補聴デバイスのローカル環境音量 (hearing_device_local_ambient_volume) は設定されていません"
expect_contains "XH: rooted は環境音量を検出" "$OUT_B" "補聴デバイスのローカル環境音量 (hearing_device_local_ambient_volume) = 1"
expect_contains "XH: clean はタイムアウトパラメータなし" "$OUT_A" "バックアップエージェントのタイムアウトパラメータ (backup_agent_timeout_parameters) は設定されていません"
expect_contains "XH: rooted はタイムアウトパラメータを検出" "$OUT_B" "バックアップエージェントのタイムアウトパラメータ (backup_agent_timeout_parameters) = 1"

echo "== シナリオXI: 補聴デバイスのローカル通知データと緊急ジェスチャーUIの固定表示の最大時間 =="
expect_contains "XI: clean は通知データなし" "$OUT_A" "補聴デバイスのローカル通知データ (hearing_device_local_notification) は設定されていません"
expect_contains "XI: rooted は通知データを検出" "$OUT_B" "補聴デバイスのローカル通知データ (hearing_device_local_notification) = 1"
expect_contains "XI: clean は固定表示最大時間なし" "$OUT_A" "緊急ジェスチャーUIの固定表示の最大時間 (emergency_gesture_sticky_ui_max_duration_millis) は設定されていません"
expect_contains "XI: rooted は固定表示最大時間を検出" "$OUT_B" "緊急ジェスチャーUIの固定表示の最大時間 (emergency_gesture_sticky_ui_max_duration_millis) = 1"

echo "== シナリオXJ: 接続済みアプリの許可パッケージ一覧と拒否パッケージ一覧 =="
expect_contains "XJ: clean は許可一覧なし" "$OUT_A" "接続済みアプリの許可パッケージ一覧 (connected_apps_allowed_packages) は設定されていません"
expect_contains "XJ: rooted は許可一覧を検出" "$OUT_B" "接続済みアプリの許可パッケージ一覧 (connected_apps_allowed_packages) = 1"
expect_contains "XJ: clean は拒否一覧なし" "$OUT_A" "接続済みアプリの拒否パッケージ一覧 (connected_apps_disallowed_packages) は設定されていません"
expect_contains "XJ: rooted は拒否一覧を検出" "$OUT_B" "接続済みアプリの拒否パッケージ一覧 (connected_apps_disallowed_packages) = 1"

echo "== シナリオXK: デスクトップ体験機能の上書きと外部ディスプレイ接続時の表示シェードポリシー =="
expect_contains "XK: clean はデスクトップ体験の上書きなし" "$OUT_A" "デスクトップ体験機能の上書き (override_desktop_experience_features) は設定されていません"
expect_contains "XK: rooted はデスクトップ体験の上書きを検出" "$OUT_B" "デスクトップ体験機能の上書き (override_desktop_experience_features) = 1"
expect_contains "XK: clean は表示シェードポリシーなし" "$OUT_A" "外部ディスプレイ接続時の表示シェードポリシー (shade_display_awareness) は設定されていません"
expect_contains "XK: rooted は表示シェードポリシーを検出" "$OUT_B" "外部ディスプレイ接続時の表示シェードポリシー (shade_display_awareness) = 1"

echo "== シナリオXL: アプリと通知の画面共有保護の無効化と信頼できないリスナーへのOTP通知の秘匿 =="
expect_contains "XL: clean は画面共有保護の無効化なし" "$OUT_A" "アプリと通知の画面共有保護の無効化 (disable_screen_share_protections_for_apps_and_notifications) は設定されていません"
expect_contains "XL: rooted は画面共有保護の無効化を検出" "$OUT_B" "アプリと通知の画面共有保護の無効化 (disable_screen_share_protections_for_apps_and_notifications) = 1"
expect_contains "XL: clean はOTP通知の秘匿なし" "$OUT_A" "信頼できないリスナーへのOTP通知の秘匿 (redact_otp_notifications_from_untrusted_listeners) は設定されていません"
expect_contains "XL: rooted はOTP通知の秘匿を検出" "$OUT_B" "信頼できないリスナーへのOTP通知の秘匿 (redact_otp_notifications_from_untrusted_listeners) = 1"

echo "== シナリオXM: 着信モード連動でアラームをミュートするユーザー選択とジェスチャー復帰後の電源ボタン抑制遅延 =="
expect_contains "XM: clean はアラームミュートのユーザー選択なし" "$OUT_A" "着信モード連動でアラームをミュートするユーザー選択 (mute_alarm_stream_with_ringer_mode_user_preference) は設定されていません"
expect_contains "XM: rooted はアラームミュートのユーザー選択を検出" "$OUT_B" "着信モード連動でアラームをミュートするユーザー選択 (mute_alarm_stream_with_ringer_mode_user_preference) = 1"
expect_contains "XM: clean は電源ボタン抑制遅延なし" "$OUT_A" "ジェスチャー復帰後の電源ボタン抑制遅延 (power_button_suppression_delay_after_gesture_wake) は設定されていません"
expect_contains "XM: rooted は電源ボタン抑制遅延を検出" "$OUT_B" "ジェスチャー復帰後の電源ボタン抑制遅延 (power_button_suppression_delay_after_gesture_wake) = 1"

echo "== シナリオXN: アプリ操作履歴のパラメータと権限の自動取り消しパラメータ =="
expect_contains "XN: clean はアプリ操作履歴パラメータなし" "$OUT_A" "アプリ操作履歴のパラメータ (appop_history_parameters) は設定されていません"
expect_contains "XN: rooted はアプリ操作履歴パラメータを検出" "$OUT_B" "アプリ操作履歴のパラメータ (appop_history_parameters) = 1"
expect_contains "XN: clean は権限自動取り消しパラメータなし" "$OUT_A" "権限の自動取り消しパラメータ (auto_revoke_parameters) は設定されていません"
expect_contains "XN: rooted は権限自動取り消しパラメータを検出" "$OUT_B" "権限の自動取り消しパラメータ (auto_revoke_parameters) = 1"

echo "== シナリオXO: バッテリー充電状態の強制レベルとテキスト分類アクションモデルのパラメータ =="
expect_contains "XO: clean はバッテリー充電状態強制レベルなし" "$OUT_A" "バッテリー充電状態の強制レベル (battery_charging_state_enforce_level) は設定されていません"
expect_contains "XO: rooted はバッテリー充電状態強制レベルを検出" "$OUT_B" "バッテリー充電状態の強制レベル (battery_charging_state_enforce_level) = 1"
expect_contains "XO: clean はテキスト分類パラメータなし" "$OUT_A" "テキスト分類アクションモデルのパラメータ (text_classifier_action_model_params) は設定されていません"
expect_contains "XO: rooted はテキスト分類パラメータを検出" "$OUT_B" "テキスト分類アクションモデルのパラメータ (text_classifier_action_model_params) = 1"

echo "== シナリオXP: マウスポインターの加速とシステムサーバーのウォッチドッグタイムアウト =="
expect_contains "XP: clean はマウスポインター加速なし" "$OUT_A" "マウスポインターの加速 (mouse_pointer_acceleration_enabled) は設定されていません"
expect_contains "XP: rooted はマウスポインター加速を検出" "$OUT_B" "マウスポインターの加速 (mouse_pointer_acceleration_enabled) = 1"
expect_contains "XP: clean はウォッチドッグタイムアウトなし" "$OUT_A" "システムサーバーのウォッチドッグタイムアウト (system_server_watchdog_timeout_ms) は設定されていません"
expect_contains "XP: rooted はウォッチドッグタイムアウトを検出" "$OUT_B" "システムサーバーのウォッチドッグタイムアウト (system_server_watchdog_timeout_ms) = 1"

echo "== シナリオXQ: 入力ゲインインデックス設定とリバース充電の自動有効化 =="
expect_contains "XQ: clean は入力ゲインインデックス設定なし" "$OUT_A" "入力ゲインインデックス設定 (input_gain_index_settings) は設定されていません"
expect_contains "XQ: rooted は入力ゲインインデックス設定を検出" "$OUT_B" "入力ゲインインデックス設定 (input_gain_index_settings) = 1"
expect_contains "XQ: clean はリバース充電の自動有効化なし" "$OUT_A" "リバース充電の自動有効化 (settings_key_reverse_charging_auto_turn_on) は設定されていません"
expect_contains "XQ: rooted はリバース充電の自動有効化を検出" "$OUT_B" "リバース充電の自動有効化 (settings_key_reverse_charging_auto_turn_on) = 1"

echo "== シナリオXR: 強化通話ブロックのデバッグ有効化とPeople Spaceの会話タイプ =="
expect_contains "XR: clean は強化通話ブロックのデバッグ有効化なし" "$OUT_A" "強化通話ブロックのデバッグ有効化 (debug.enable_enhanced_calling) は設定されていません"
expect_contains "XR: rooted は強化通話ブロックのデバッグ有効化を検出" "$OUT_B" "強化通話ブロックのデバッグ有効化 (debug.enable_enhanced_calling) = 1"
expect_contains "XR: clean はPeople Spaceの会話タイプなし" "$OUT_A" "People Spaceの会話タイプ (people_space_conversation_type) は設定されていません"
expect_contains "XR: rooted はPeople Spaceの会話タイプを検出" "$OUT_B" "People Spaceの会話タイプ (people_space_conversation_type) = 1"

echo "== シナリオXS: CVの有効化とTime Onlyモードの定数 =="
expect_contains "XS: clean はCVの有効化なし" "$OUT_A" "CVの有効化 (cv_enabled) は設定されていません"
expect_contains "XS: rooted はCVの有効化を検出" "$OUT_B" "CVの有効化 (cv_enabled) = 1"
expect_contains "XS: clean はTime Onlyモードの定数なし" "$OUT_A" "Time Onlyモードの定数 (time_only_mode_constants) は設定されていません"
expect_contains "XS: rooted はTime Onlyモードの定数を検出" "$OUT_B" "Time Onlyモードの定数 (time_only_mode_constants) = 1"

echo "== シナリオXT: 省電力モードの提案パラメータと通知ブロックヘルパーの表示比上限 =="
expect_contains "XT: clean は省電力モードの提案パラメータなし" "$OUT_A" "省電力モードの提案パラメータ (low_power_mode_suggestion_params) は設定されていません"
expect_contains "XT: rooted は省電力モードの提案パラメータを検出" "$OUT_B" "省電力モードの提案パラメータ (low_power_mode_suggestion_params) = 1"
expect_contains "XT: clean は通知ブロックヘルパーの表示比上限なし" "$OUT_A" "通知ブロックヘルパーの表示比上限 (blocking_helper_dismiss_to_view_ratio) は設定されていません"
expect_contains "XT: rooted は通知ブロックヘルパーの表示比上限を検出" "$OUT_B" "通知ブロックヘルパーの表示比上限 (blocking_helper_dismiss_to_view_ratio) = 1"

echo "== シナリオXU: アクセシビリティ有効化のグローバルジェスチャーと管理対象プロビジョニングのロールホルダーへの委譲 =="
expect_contains "XU: clean はアクセシビリティ有効化のグローバルジェスチャーなし" "$OUT_A" "アクセシビリティ有効化のグローバルジェスチャー (enable_accessibility_global_gesture_enabled) は設定されていません"
expect_contains "XU: rooted はアクセシビリティ有効化のグローバルジェスチャーを検出" "$OUT_B" "アクセシビリティ有効化のグローバルジェスチャー (enable_accessibility_global_gesture_enabled) = 1"
expect_contains "XU: clean は管理対象プロビジョニングのロールホルダーへの委譲なし" "$OUT_A" "管理対象プロビジョニングのロールホルダーへの委譲 (managed_provisioning_defer_provisioning_to_role_holder) は設定されていません"
expect_contains "XU: rooted は管理対象プロビジョニングのロールホルダーへの委譲を検出" "$OUT_B" "管理対象プロビジョニングのロールホルダーへの委譲 (managed_provisioning_defer_provisioning_to_role_holder) = 1"

echo "== シナリオXV: ペアリング済みデバイスからの位置情報取得とコンパニオンスマホのPlayストア利用可否 =="
expect_contains "XV: clean はペアリング済みデバイスからの位置情報取得なし" "$OUT_A" "ペアリング済みデバイスからの位置情報取得 (obtain_paired_device_location) は設定されていません"
expect_contains "XV: rooted はペアリング済みデバイスからの位置情報取得を検出" "$OUT_B" "ペアリング済みデバイスからの位置情報取得 (obtain_paired_device_location) = 1"
expect_contains "XV: clean はコンパニオンスマホのPlayストア利用可否なし" "$OUT_A" "コンパニオンスマホのPlayストア利用可否 (phone_play_store_availability) は設定されていません"
expect_contains "XV: rooted はコンパニオンスマホのPlayストア利用可否を検出" "$OUT_B" "コンパニオンスマホのPlayストア利用可否 (phone_play_store_availability) = 1"

echo "== シナリオXW: Wi-Fi要件チェックのバイパス期限と電源ボタン二度押しジェスチャーの動作 =="
expect_contains "XW: clean はWi-Fi要件チェックのバイパス期限なし" "$OUT_A" "Wi-Fi要件チェックのバイパス期限 (alt_bypass_wifi_requirement_time_millis) は設定されていません"
expect_contains "XW: rooted はWi-Fi要件チェックのバイパス期限を検出" "$OUT_B" "Wi-Fi要件チェックのバイパス期限 (alt_bypass_wifi_requirement_time_millis) = 1"
expect_contains "XW: clean は電源ボタン二度押しジェスチャーの動作なし" "$OUT_A" "電源ボタン二度押しジェスチャーの動作 (double_tap_power_button_gesture) は設定されていません"
expect_contains "XW: rooted は電源ボタン二度押しジェスチャーの動作を検出" "$OUT_B" "電源ボタン二度押しジェスチャーの動作 (double_tap_power_button_gesture) = 1"

echo "== シナリオXX: プライマリ／却下ジェスチャー入力アクションのユーザー設定 =="
expect_contains "XX: clean はプライマリジェスチャー入力アクションのユーザー設定なし" "$OUT_A" "プライマリジェスチャー入力アクションのユーザー設定 (gesture_primary_action_user_preference) は設定されていません"
expect_contains "XX: rooted はプライマリジェスチャー入力アクションのユーザー設定を検出" "$OUT_B" "プライマリジェスチャー入力アクションのユーザー設定 (gesture_primary_action_user_preference) = 1"
expect_contains "XX: clean は却下ジェスチャー入力アクションのユーザー設定なし" "$OUT_A" "却下ジェスチャー入力アクションのユーザー設定 (gesture_dismiss_action_user_preference) は設定されていません"
expect_contains "XX: rooted は却下ジェスチャー入力アクションのユーザー設定を検出" "$OUT_B" "却下ジェスチャー入力アクションのユーザー設定 (gesture_dismiss_action_user_preference) = 1"

echo "== シナリオXY: 電話切替リクエストの発生元とWearのシステムステータストレイ構成 =="
expect_contains "XY: clean は電話切替リクエストの発生元なし" "$OUT_A" "電話切替リクエストの発生元 (phone_switching_request_source) は設定されていません"
expect_contains "XY: rooted は電話切替リクエストの発生元を検出" "$OUT_B" "電話切替リクエストの発生元 (phone_switching_request_source) = 1"
expect_contains "XY: clean はWearのシステムステータストレイ構成なし" "$OUT_A" "Wearのシステムステータストレイ構成 (wear_system_status_tray_configuration) は設定されていません"
expect_contains "XY: rooted はWearのシステムステータストレイ構成を検出" "$OUT_B" "Wearのシステムステータストレイ構成 (wear_system_status_tray_configuration) = 1"

echo "== シナリオXZ: 拡大鏡のキーボードフォーカス追従とナビゲーションバー・キーボードの拡大表示 =="
expect_contains "XZ: clean は拡大鏡のキーボードフォーカス追従なし" "$OUT_A" "拡大鏡のキーボードフォーカス追従 (accessibility_magnification_follow_keyboard_enabled) は設定されていません"
expect_contains "XZ: rooted は拡大鏡のキーボードフォーカス追従を検出" "$OUT_B" "拡大鏡のキーボードフォーカス追従 (accessibility_magnification_follow_keyboard_enabled) = 1"
expect_contains "XZ: clean はナビゲーションバーとキーボードの拡大表示なし" "$OUT_A" "ナビゲーションバーとキーボードの拡大表示 (accessibility_magnification_magnify_nav_and_ime) は設定されていません"
expect_contains "XZ: rooted はナビゲーションバーとキーボードの拡大表示を検出" "$OUT_B" "ナビゲーションバーとキーボードの拡大表示 (accessibility_magnification_magnify_nav_and_ime) = 1"

echo "== シナリオYA: マウスキーの加速と最大速度 =="
expect_contains "YA: clean はマウスキーの加速なし" "$OUT_A" "マウスキーの加速 (accessibility_mouse_keys_acceleration) は設定されていません"
expect_contains "YA: rooted はマウスキーの加速を検出" "$OUT_B" "マウスキーの加速 (accessibility_mouse_keys_acceleration) = 1"
expect_contains "YA: clean はマウスキーの最大速度なし" "$OUT_A" "マウスキーの最大速度 (accessibility_mouse_keys_max_speed) は設定されていません"
expect_contains "YA: rooted はマウスキーの最大速度を検出" "$OUT_B" "マウスキーの最大速度 (accessibility_mouse_keys_max_speed) = 1"

echo "== シナリオYB: HDR輝度の有効化とブーストレベル =="
expect_contains "YB: clean はHDR輝度の有効化なし" "$OUT_A" "HDR輝度の有効化 (hdr_brightness_enabled) は設定されていません"
expect_contains "YB: rooted はHDR輝度の有効化を検出" "$OUT_B" "HDR輝度の有効化 (hdr_brightness_enabled) = 1"
expect_contains "YB: clean はHDR輝度のブーストレベルなし" "$OUT_A" "HDR輝度のブーストレベル (hdr_brightness_boost_level) は設定されていません"
expect_contains "YB: rooted はHDR輝度のブーストレベルを検出" "$OUT_B" "HDR輝度のブーストレベル (hdr_brightness_boost_level) = 1"

echo "== シナリオYC: マウスキーの主キー使用 =="
expect_contains "YC: clean はマウスキーの主キー使用なし" "$OUT_A" "マウスキーの主キー使用 (accessibility_mouse_keys_use_primary_keys) は設定されていません"
expect_contains "YC: rooted はマウスキーの主キー使用を検出" "$OUT_B" "マウスキーの主キー使用 (accessibility_mouse_keys_use_primary_keys) = 1"

echo "== シナリオYD: 低照度時の表示動作とその有効化 =="
expect_contains "YD: clean は低照度時の表示動作なし" "$OUT_A" "低照度時の表示動作 (low_light_display_behavior) は設定されていません"
expect_contains "YD: rooted は低照度時の表示動作を検出" "$OUT_B" "低照度時の表示動作 (low_light_display_behavior) = 1"
expect_contains "YD: clean は低照度時の表示動作の有効化なし" "$OUT_A" "低照度時の表示動作の有効化 (low_light_display_behavior_enabled) は設定されていません"
expect_contains "YD: rooted は低照度時の表示動作の有効化を検出" "$OUT_B" "低照度時の表示動作の有効化 (low_light_display_behavior_enabled) = 1"

echo "== シナリオYE: テキストカーソルの点滅間隔とデフォルトディスプレイのトポロジ含有 =="
expect_contains "YE: clean はテキストカーソルの点滅間隔なし" "$OUT_A" "テキストカーソルの点滅間隔 (accessibility_text_cursor_blink_interval_ms) は設定されていません"
expect_contains "YE: rooted はテキストカーソルの点滅間隔を検出" "$OUT_B" "テキストカーソルの点滅間隔 (accessibility_text_cursor_blink_interval_ms) = 1"
expect_contains "YE: clean はデフォルトディスプレイのトポロジ含有なし" "$OUT_A" "デフォルトディスプレイのトポロジへの含有 (include_default_display_in_topology) は設定されていません"
expect_contains "YE: rooted はデフォルトディスプレイのトポロジ含有を検出" "$OUT_B" "デフォルトディスプレイのトポロジへの含有 (include_default_display_in_topology) = 1"

echo "== シナリオYF: パックテーマ機能とおすすめテーマ機能の有効化 =="
expect_contains "YF: clean はパックテーマ機能の有効化なし" "$OUT_A" "パックテーマ機能の有効化 (pack_theme_feature_enabled) は設定されていません"
expect_contains "YF: rooted はパックテーマ機能の有効化を検出" "$OUT_B" "パックテーマ機能の有効化 (pack_theme_feature_enabled) = 1"
expect_contains "YF: clean はおすすめテーマ機能の有効化なし" "$OUT_A" "おすすめテーマ機能の有効化 (suggested_theme_feature_enabled) は設定されていません"
expect_contains "YF: rooted はおすすめテーマ機能の有効化を検出" "$OUT_B" "おすすめテーマ機能の有効化 (suggested_theme_feature_enabled) = 1"

echo "== シナリオYG: 3ボタン式ナビゲーションバーのボタン順序 =="
expect_contains "YG: clean はナビゲーションバーのボタン順序なし" "$OUT_A" "3ボタン式ナビゲーションバーのボタン順序 (nav_bar_order) は設定されていません"
expect_contains "YG: rooted はナビゲーションバーのボタン順序を検出" "$OUT_B" "3ボタン式ナビゲーションバーのボタン順序 (nav_bar_order) = 1"

echo "== シナリオYH: ジェスチャー入力振動の強さと電源ボタン長押し動作の復元済みフラグ =="
expect_contains "YH: clean はジェスチャー入力振動の強さなし" "$OUT_A" "ジェスチャー入力振動の強さ (gesture_input_vibration_intensity) は設定されていません"
expect_contains "YH: rooted はジェスチャー入力振動の強さを検出" "$OUT_B" "ジェスチャー入力振動の強さ (gesture_input_vibration_intensity) = 2"
expect_contains "YH: clean は電源ボタン長押し動作の復元済みフラグなし" "$OUT_A" "電源ボタン長押し動作の復元済みフラグ (power_button_long_press_restored) は設定されていません"
expect_contains "YH: rooted は電源ボタン長押し動作の復元済みフラグを検出" "$OUT_B" "電源ボタン長押し動作の復元済みフラグ (power_button_long_press_restored) = 1"

echo "== シナリオYI: CVダイナミックモードの有効化とCVの推奨強度 =="
expect_contains "YI: clean はCVダイナミックモードの有効化なし" "$OUT_A" "CVダイナミックモードの有効化 (cv_dynamic_enabled) は設定されていません"
expect_contains "YI: rooted はCVダイナミックモードの有効化を検出" "$OUT_B" "CVダイナミックモードの有効化 (cv_dynamic_enabled) = 1"
expect_contains "YI: clean はCVの推奨強度なし" "$OUT_A" "CVの推奨強度 (cv_preferred_intensity) は設定されていません"
expect_contains "YI: rooted はCVの推奨強度を検出" "$OUT_B" "CVの推奨強度 (cv_preferred_intensity) = 5"

echo "== シナリオYJ: 無線バグ検出のRILウェイクロックタイムアウト回数しきい値とRILシステムエラー回数しきい値 =="
expect_contains "YJ: clean は無線バグ検出のRILウェイクロックタイムアウト回数しきい値なし" "$OUT_A" "無線バグ検出のRILウェイクロックタイムアウト回数しきい値 (radio_bug_wakelock_timeout_count_threshold) は設定されていません"
expect_contains "YJ: rooted は無線バグ検出のRILウェイクロックタイムアウト回数しきい値を検出" "$OUT_B" "無線バグ検出のRILウェイクロックタイムアウト回数しきい値 (radio_bug_wakelock_timeout_count_threshold) = 3"
expect_contains "YJ: clean は無線バグ検出のRILシステムエラー回数しきい値なし" "$OUT_A" "無線バグ検出のRILシステムエラー回数しきい値 (radio_bug_system_error_count_threshold) は設定されていません"
expect_contains "YJ: rooted は無線バグ検出のRILシステムエラー回数しきい値を検出" "$OUT_B" "無線バグ検出のRILシステムエラー回数しきい値 (radio_bug_system_error_count_threshold) = 2"

echo "== シナリオYK: 外部ストレージ読み取り強制のデフォルト値とグローバルアクションダイアログの消去タイムアウト =="
expect_contains "YK: clean は外部ストレージ読み取り強制のデフォルト値なし" "$OUT_A" "外部ストレージ読み取り強制のデフォルト値 (read_external_storage_enforced_default) は設定されていません"
expect_contains "YK: rooted は外部ストレージ読み取り強制のデフォルト値を検出" "$OUT_B" "外部ストレージ読み取り強制のデフォルト値 (read_external_storage_enforced_default) = 1"
expect_contains "YK: clean はグローバルアクションダイアログの消去タイムアウトなし" "$OUT_A" "グローバルアクションダイアログの消去タイムアウト (global_actions_timeout_ms) は設定されていません"
expect_contains "YK: rooted はグローバルアクションダイアログの消去タイムアウトを検出" "$OUT_B" "グローバルアクションダイアログの消去タイムアウト (global_actions_timeout_ms) = 5000"

echo "== シナリオYL: ネイティブBinder統計とジェスチャーヒントの表示間隔日数 =="
expect_contains "YL: clean はネイティブBinder統計なし" "$OUT_A" "ネイティブBinder統計 (native_binder_stats) は設定されていません"
expect_contains "YL: rooted はネイティブBinder統計を検出" "$OUT_B" "ネイティブBinder統計 (native_binder_stats) = enabled=true"
expect_contains "YL: clean はジェスチャーヒントの表示間隔日数なし" "$OUT_A" "ジェスチャーヒントの表示間隔日数 (gesture_hint_period_days) は設定されていません"
expect_contains "YL: rooted はジェスチャーヒントの表示間隔日数を検出" "$OUT_B" "ジェスチャーヒントの表示間隔日数 (gesture_hint_period_days) = 7"

echo "== シナリオYM: ウェアラブルの位置情報タイムゾーン検出の有効設定とGTalkサービス状態の表示 =="
expect_contains "YM: clean はウェアラブルの位置情報タイムゾーン検出の有効設定なし" "$OUT_A" "ウェアラブルの位置情報タイムゾーン検出の有効設定 (clockwork_location_time_zone_detection_enabled) は設定されていません"
expect_contains "YM: rooted はウェアラブルの位置情報タイムゾーン検出の有効設定を検出" "$OUT_B" "ウェアラブルの位置情報タイムゾーン検出の有効設定 (clockwork_location_time_zone_detection_enabled) = 1"
expect_contains "YM: clean はGTalkサービス状態の表示なし" "$OUT_A" "GTalkサービス状態の表示 (SHOW_GTALK_SERVICE_STATUS) は設定されていません"
expect_contains "YM: rooted はGTalkサービス状態の表示を検出" "$OUT_B" "GTalkサービス状態の表示 (SHOW_GTALK_SERVICE_STATUS) = 1"

echo "== シナリオWN: 自動クリックのカーソル領域サイズとパネル位置 =="
expect_contains "WN: clean は自動クリックのカーソル領域サイズなし" "$OUT_A" "自動クリックのカーソル領域サイズ (accessibility_autoclick_cursor_area_size) は設定されていません"
expect_contains "WN: rooted は自動クリックのカーソル領域サイズを検出" "$OUT_B" "自動クリックのカーソル領域サイズ (accessibility_autoclick_cursor_area_size) = 1"
expect_contains "WN: clean は自動クリックパネルの位置なし" "$OUT_A" "自動クリックパネルの位置 (accessibility_autoclick_panel_position) は設定されていません"
expect_contains "WN: rooted は自動クリックパネルの位置を検出" "$OUT_B" "自動クリックパネルの位置 (accessibility_autoclick_panel_position) = 1"


echo "== シナリオQA: 端末ポリシー管理ロール資格のバイパス許可／非DPMロール保持者への仕事用プロファイル電話機能の許可 =="
expect_contains "QA: clean はバイパス許可が未取得" "$OUT_A" "端末ポリシー管理ロール資格のバイパス許可 (bypass_device_policy_management_role_qualifications): 値が取得できませんでした"
expect_contains "QA: rooted はバイパス許可を検出" "$OUT_B" "端末ポリシー管理ロール資格のバイパス許可 (bypass_device_policy_management_role_qualifications) = 1"
expect_contains "QA: clean は電話機能許可が未取得" "$OUT_A" "非DPMロール保持者への仕事用プロファイル電話機能の許可 (allow_work_profile_telephony_for_non_dpm_role_holders): 値が取得できませんでした"
expect_contains "QA: rooted は電話機能許可を検出" "$OUT_B" "非DPMロール保持者への仕事用プロファイル電話機能の許可 (allow_work_profile_telephony_for_non_dpm_role_holders) = 1"

echo "== シナリオPZ: 制限付きセキュアFRPモード／アクセシビリティモードでのパスワード読み上げ =="
expect_contains "PZ: clean はFRPモードが未取得" "$OUT_A" "制限付きセキュアFRPモード (secure_frp_mode): 値が取得できませんでした"
expect_contains "PZ: rooted はFRPモードを検出" "$OUT_B" "制限付きセキュアFRPモード (secure_frp_mode) = 1"
expect_contains "PZ: clean はパスワード読み上げが未取得" "$OUT_A" "アクセシビリティモードでのパスワード読み上げ (speak_password): 値が取得できませんでした"
expect_contains "PZ: rooted はパスワード読み上げを検出" "$OUT_B" "アクセシビリティモードでのパスワード読み上げ (speak_password) = 1"

echo "== シナリオPY: 提供元不明アプリのインストール既定値の反転フラグ／端末の Android ID =="
expect_contains "PY: clean は反転フラグが未取得" "$OUT_A" "提供元不明アプリのインストール既定値の反転フラグ (unknown_sources_default_reversed): 値が取得できませんでした"
expect_contains "PY: rooted は反転フラグを検出" "$OUT_B" "提供元不明アプリのインストール既定値の反転フラグ (unknown_sources_default_reversed) = 1"
expect_contains "PY: clean は Android ID が未取得" "$OUT_A" "端末の Android ID (android_id): 値が取得できませんでした"
expect_contains "PY: rooted は Android ID を検出" "$OUT_B" "端末の Android ID (android_id) = a1b2c3d4e5f60718"

echo "== シナリオPW: ロック画面の通知非表示に関する注意表示の必要状態／端末の状態ごとの画面回転ロック設定 =="
expect_contains "PW: clean は注意表示の必要状態が未取得" "$OUT_A" "ロック画面の通知非表示に関する注意表示の必要状態 (show_note_about_notification_hiding): 値が取得できませんでした"
expect_contains "PW: rooted は注意表示の必要状態を検出" "$OUT_B" "ロック画面の通知非表示に関する注意表示の必要状態 (show_note_about_notification_hiding) = 1"
expect_contains "PW: clean は回転ロック設定が未設定" "$OUT_A" "端末の状態ごとの画面回転ロック設定 (device_state_rotation_lock) は設定されていません"
expect_contains "PW: rooted は回転ロック設定を検出" "$OUT_B" "端末の状態ごとの画面回転ロック設定 (device_state_rotation_lock) = 0:1:1:2:2:1"

echo "== シナリオPV: ロック画面のフォールバックアプリウィジェットID／復元するロック画面アプリウィジェットのインデックス =="
expect_contains "PV: clean はフォールバックウィジェットIDが未設定" "$OUT_A" "ロック画面のフォールバックアプリウィジェットID (lock_screen_fallback_appwidget_id) は設定されていません"
expect_contains "PV: rooted はフォールバックウィジェットIDを検出" "$OUT_B" "ロック画面のフォールバックアプリウィジェットID (lock_screen_fallback_appwidget_id) = 67890"
expect_contains "PV: clean は復元ウィジェットインデックスが未設定" "$OUT_A" "復元するロック画面アプリウィジェットのインデックス (lock_screen_sticky_appwidget) は設定されていません"
expect_contains "PV: rooted は復元ウィジェットインデックスを検出" "$OUT_B" "復元するロック画面アプリウィジェットのインデックス (lock_screen_sticky_appwidget) = 2"

echo "== シナリオPH: ロック画面のアプリウィジェットID／無効化された印刷サービス =="
expect_contains "PH: clean はロック画面ウィジェットIDが未設定" "$OUT_A" "ロック画面のアプリウィジェットID (lock_screen_appwidget_ids) は設定されていません"
expect_contains "PH: rooted はロック画面ウィジェットIDを検出" "$OUT_B" "ロック画面のアプリウィジェットID (lock_screen_appwidget_ids) = 12345"
expect_contains "PH: clean は無効化印刷サービスが未設定" "$OUT_A" "無効化された印刷サービス (disabled_print_services) は設定されていません"
expect_contains "PH: rooted は無効化印刷サービスを検出" "$OUT_B" "無効化された印刷サービス (disabled_print_services) = com.example.print/.PrintService"

echo "== シナリオPG: ブラウザの位置情報を既定で許可するオリジン／優先TTYモード =="
expect_contains "PG: clean は位置情報許可オリジンが未設定" "$OUT_A" "ブラウザの位置情報を既定で許可するオリジン (allowed_geolocation_origins) は設定されていません"
expect_contains "PG: rooted は位置情報許可オリジンを検出" "$OUT_B" "ブラウザの位置情報を既定で許可するオリジン (allowed_geolocation_origins) = https://maps.example.com"
expect_contains "PG: clean は優先TTYモードが未設定" "$OUT_A" "優先TTYモード (preferred_tty_mode) は設定されていません"
expect_contains "PG: rooted は優先TTYモードを検出" "$OUT_B" "優先TTYモード (preferred_tty_mode) = 1"

echo "== シナリオPF: Wi-Fiウォッチドッグの監視対象リスト／接続解放PendingIntentの保持時間 =="
expect_contains "PF: clean はWi-Fiウォッチドッグの監視対象リストが未設定" "$OUT_A" "Wi-Fiウォッチドッグの監視対象リスト (wifi_watchdog_watch_list) は設定されていません"
expect_contains "PF: rooted はWi-Fiウォッチドッグの監視対象リストを検出" "$OUT_B" "Wi-Fiウォッチドッグの監視対象リスト (wifi_watchdog_watch_list) = HomeWiFi"
expect_contains "PF: clean は接続解放PendingIntentの保持時間が未設定" "$OUT_A" "接続解放PendingIntentの保持時間 (connectivity_release_pending_intent_delay_ms) は設定されていません"
expect_contains "PF: rooted は接続解放PendingIntentの保持時間を検出" "$OUT_B" "接続解放PendingIntentの保持時間 (connectivity_release_pending_intent_delay_ms) = 1000"

echo "== シナリオPE: Wi-Fiウォッチドッグの許容パケットロス率／初期無視ping回数 =="
expect_contains "PE: clean はWi-Fiウォッチドッグの許容パケットロス率が未設定" "$OUT_A" "Wi-Fiウォッチドッグの許容パケットロス率 (wifi_watchdog_acceptable_packet_loss_percentage) は設定されていません"
expect_contains "PE: rooted はWi-Fiウォッチドッグの許容パケットロス率を検出" "$OUT_B" "Wi-Fiウォッチドッグの許容パケットロス率 (wifi_watchdog_acceptable_packet_loss_percentage) = 5"
expect_contains "PE: clean はWi-Fiウォッチドッグの初期無視ping回数が未設定" "$OUT_A" "Wi-Fiウォッチドッグの初期無視ping回数 (wifi_watchdog_initial_ignored_ping_count) は設定されていません"
expect_contains "PE: rooted はWi-Fiウォッチドッグの初期無視ping回数を検出" "$OUT_B" "Wi-Fiウォッチドッグの初期無視ping回数 (wifi_watchdog_initial_ignored_ping_count) = 3"

echo "== シナリオPD: Wi-Fiウォッチドッグのバックグラウンドチェック間隔／バックグラウンドpingタイムアウト =="
expect_contains "PD: clean はWi-Fiウォッチドッグのバックグラウンドチェック間隔が未設定" "$OUT_A" "Wi-Fiウォッチドッグのバックグラウンドチェック間隔 (wifi_watchdog_background_check_delay_ms) は設定されていません"
expect_contains "PD: rooted はWi-Fiウォッチドッグのバックグラウンドチェック間隔を検出" "$OUT_B" "Wi-Fiウォッチドッグのバックグラウンドチェック間隔 (wifi_watchdog_background_check_delay_ms) = 30000"
expect_contains "PD: clean はWi-Fiウォッチドッグのバックグラウンドpingタイムアウトが未設定" "$OUT_A" "Wi-Fiウォッチドッグのバックグラウンドpingタイムアウト (wifi_watchdog_background_check_timeout_ms) は設定されていません"
expect_contains "PD: rooted はWi-Fiウォッチドッグのバックグラウンドpingタイムアウトを検出" "$OUT_B" "Wi-Fiウォッチドッグのバックグラウンドpingタイムアウト (wifi_watchdog_background_check_timeout_ms) = 10000"

echo "== シナリオPC: Wi-Fiウォッチドッグのバックグラウンドチェック／タスクバーの説明表示状態 =="
expect_contains "PC: clean はWi-Fiウォッチドッグのバックグラウンドチェックが無効" "$OUT_A" "Wi-Fiウォッチドッグのバックグラウンドチェック (wifi_watchdog_background_check_enabled) = 0"
expect_contains "PC: rooted はWi-Fiウォッチドッグのバックグラウンドチェックを検出" "$OUT_B" "Wi-Fiウォッチドッグのバックグラウンドチェック (wifi_watchdog_background_check_enabled) = 1"
expect_contains "PC: clean はタスクバーの説明が非表示" "$OUT_A" "タスクバーの説明表示状態 (launcher_taskbar_education_showing) = 0"
expect_contains "PC: rooted はタスクバーの説明表示を検出" "$OUT_B" "タスクバーの説明表示状態 (launcher_taskbar_education_showing) = 1"

echo "== シナリオPB: QRコードスキャナー設定の表示／電源ボタン長押しの判定時間 =="
expect_contains "PB: clean はQRコードスキャナー設定の表示が未設定" "$OUT_A" "QRコードスキャナー設定の表示 (show_qr_code_scanner_setting) は設定されていません"
expect_contains "PB: rooted はQRコードスキャナー設定の表示を検出" "$OUT_B" "QRコードスキャナー設定の表示 (show_qr_code_scanner_setting) = 1"
expect_contains "PB: clean は電源ボタン長押しの判定時間が未設定" "$OUT_A" "電源ボタン長押しの判定時間 (power_button_long_press_duration_ms) は設定されていません"
expect_contains "PB: rooted は電源ボタン長押しの判定時間を検出" "$OUT_B" "電源ボタン長押しの判定時間 (power_button_long_press_duration_ms) = 500"

echo "== シナリオPA: 懐中電灯の利用可否／緊急ジェスチャーUIの表示状態 =="
expect_contains "PA: clean は懐中電灯が利用不可" "$OUT_A" "懐中電灯の利用可否 (flashlight_available) = 0"
expect_contains "PA: rooted は懐中電灯の利用可を検出" "$OUT_B" "懐中電灯の利用可否 (flashlight_available) = 1"
expect_contains "PA: clean は緊急ジェスチャーUIが非表示" "$OUT_A" "緊急ジェスチャーUIの表示状態 (emergency_gesture_ui_showing) = 0"
expect_contains "PA: rooted は緊急ジェスチャーUIの表示を検出" "$OUT_B" "緊急ジェスチャーUIの表示状態 (emergency_gesture_ui_showing) = 1"

echo "== シナリオOZ: Wi-Fiウォッチドッグの最大APチェック数／ping間隔 =="
expect_contains "OZ: clean はWi-Fiウォッチドッグの最大APチェック数が未設定" "$OUT_A" "Wi-Fiウォッチドッグの最大APチェック数 (wifi_watchdog_max_ap_checks) は設定されていません"
expect_contains "OZ: rooted はWi-Fiウォッチドッグの最大APチェック数を検出" "$OUT_B" "Wi-Fiウォッチドッグの最大APチェック数 (wifi_watchdog_max_ap_checks) = 3"
expect_contains "OZ: clean はWi-Fiウォッチドッグのping間隔が未設定" "$OUT_A" "Wi-Fiウォッチドッグのping間隔 (wifi_watchdog_ping_delay_ms) は設定されていません"
expect_contains "OZ: rooted はWi-Fiウォッチドッグのping間隔を検出" "$OUT_B" "Wi-Fiウォッチドッグのping間隔 (wifi_watchdog_ping_delay_ms) = 1000"

echo "== シナリオOY: Wi-Fiウォッチドッグのping回数／pingタイムアウト =="
expect_contains "OY: clean はWi-Fiウォッチドッグのping回数が未設定" "$OUT_A" "Wi-Fiウォッチドッグのping回数 (wifi_watchdog_ping_count) は設定されていません"
expect_contains "OY: rooted はWi-Fiウォッチドッグのping回数を検出" "$OUT_B" "Wi-Fiウォッチドッグのping回数 (wifi_watchdog_ping_count) = 5"
expect_contains "OY: clean はWi-Fiウォッチドッグのpingタイムアウトが未設定" "$OUT_A" "Wi-Fiウォッチドッグのpingタイムアウト (wifi_watchdog_ping_timeout_ms) は設定されていません"
expect_contains "OY: rooted はWi-Fiウォッチドッグのpingタイムアウトを検出" "$OUT_B" "Wi-Fiウォッチドッグのpingタイムアウト (wifi_watchdog_ping_timeout_ms) = 2000"

echo "== シナリオOX: アシストジェスチャーの感度／VRモード時の表示動作 =="
expect_contains "OX: clean はアシストジェスチャーの感度が未設定" "$OUT_A" "アシストジェスチャーの感度 (assist_gesture_sensitivity) は設定されていません"
expect_contains "OX: rooted はアシストジェスチャーの感度を検出" "$OUT_B" "アシストジェスチャーの感度 (assist_gesture_sensitivity) = 1"
expect_contains "OX: clean はVRモード時の表示動作が未設定" "$OUT_A" "VRモード時の表示動作 (vr_display_mode) は設定されていません"
expect_contains "OX: rooted はVRモード時の表示動作を検出" "$OUT_B" "VRモード時の表示動作 (vr_display_mode) = 0"

echo "== シナリオOW: 明るさ低減の強度レベル／入力方法セレクタの表示状態 =="
expect_contains "OW: clean は明るさ低減の強度レベルが未設定" "$OUT_A" "明るさ低減の強度レベル (reduce_bright_colors_level) は設定されていません"
expect_contains "OW: rooted は明るさ低減の強度レベルを検出" "$OUT_B" "明るさ低減の強度レベル (reduce_bright_colors_level) = 50"
expect_contains "OW: clean は入力方法セレクタの表示状態が未設定" "$OUT_A" "入力方法セレクタの表示状態 (input_method_selector_visibility) は設定されていません"
expect_contains "OW: rooted は入力方法セレクタの表示状態を検出" "$OUT_B" "入力方法セレクタの表示状態 (input_method_selector_visibility) = 1"

echo "== シナリオOV: ソフトキーボードのモード／フローティングメニューの不透明度 =="
expect_contains "OV: clean はソフトキーボードのモードが未設定" "$OUT_A" "ソフトキーボードのモード (accessibility_soft_keyboard_mode) は設定されていません"
expect_contains "OV: rooted はソフトキーボードのモードを検出" "$OUT_B" "ソフトキーボードのモード (accessibility_soft_keyboard_mode) = 1"
expect_contains "OV: clean はフローティングメニューの不透明度が未設定" "$OUT_A" "フローティングメニューの不透明度 (accessibility_floating_menu_opacity) は設定されていません"
expect_contains "OV: rooted はフローティングメニューの不透明度を検出" "$OUT_B" "フローティングメニューの不透明度 (accessibility_floating_menu_opacity) = 0.5"

echo "== シナリオOU: 字幕の縁タイプ／自動クリックの遅延 =="
expect_contains "OU: clean は字幕の縁タイプが未設定" "$OUT_A" "字幕の縁タイプ (accessibility_captioning_edge_type) は設定されていません"
expect_contains "OU: rooted は字幕の縁タイプを検出" "$OUT_B" "字幕の縁タイプ (accessibility_captioning_edge_type) = 2"
expect_contains "OU: clean は自動クリックの遅延が未設定" "$OUT_A" "自動クリックの遅延 (accessibility_autoclick_delay) は設定されていません"
expect_contains "OU: rooted は自動クリックの遅延を検出" "$OUT_B" "自動クリックの遅延 (accessibility_autoclick_delay) = 600"

echo "== シナリオOT: 字幕の縁色／字幕のウィンドウ色 =="
expect_contains "OT: clean は字幕の縁色が未設定" "$OUT_A" "字幕の縁色 (accessibility_captioning_edge_color) は設定されていません"
expect_contains "OT: rooted は字幕の縁色を検出" "$OUT_B" "字幕の縁色 (accessibility_captioning_edge_color) = 4278255360"
expect_contains "OT: clean は字幕のウィンドウ色が未設定" "$OUT_A" "字幕のウィンドウ色 (accessibility_captioning_window_color) は設定されていません"
expect_contains "OT: rooted は字幕のウィンドウ色を検出" "$OUT_B" "字幕のウィンドウ色 (accessibility_captioning_window_color) = 4286611584"

echo "== シナリオOS: 字幕の背景色／字幕の前景色 =="
expect_contains "OS: clean は字幕の背景色が未設定" "$OUT_A" "字幕の背景色 (accessibility_captioning_background_color) は設定されていません"
expect_contains "OS: rooted は字幕の背景色を検出" "$OUT_B" "字幕の背景色 (accessibility_captioning_background_color) = 4278190080"
expect_contains "OS: clean は字幕の前景色が未設定" "$OUT_A" "字幕の前景色 (accessibility_captioning_foreground_color) は設定されていません"
expect_contains "OS: rooted は字幕の前景色を検出" "$OUT_B" "字幕の前景色 (accessibility_captioning_foreground_color) = 4294967295"

echo "== シナリオOR: 字幕のプリセット／字幕のフォントスケール =="
expect_contains "OR: clean は字幕のプリセットが未設定" "$OUT_A" "字幕のプリセット (accessibility_captioning_preset) は設定されていません"
expect_contains "OR: rooted は字幕のプリセットを検出" "$OUT_B" "字幕のプリセット (accessibility_captioning_preset) = 1（字幕のプリセットスタイルが保存されています）"
expect_contains "OR: clean は字幕のフォントスケールが未設定" "$OUT_A" "字幕のフォントスケール (accessibility_captioning_font_scale) は設定されていません"
expect_contains "OR: rooted は字幕のフォントスケールを検出" "$OUT_B" "字幕のフォントスケール (accessibility_captioning_font_scale) = 1.5"

echo "== シナリオOQ: 字幕のロケール／字幕の書体 =="
expect_contains "OQ: clean は字幕のロケールが未設定" "$OUT_A" "字幕のロケール (accessibility_captioning_locale) は設定されていません"
expect_contains "OQ: rooted は字幕のロケールを検出" "$OUT_B" "字幕のロケール (accessibility_captioning_locale) = ja_JP（字幕の言語がロケール文字列で保存されています）"
expect_contains "OQ: clean は字幕の書体が未設定" "$OUT_A" "字幕の書体 (accessibility_captioning_typeface) は設定されていません"
expect_contains "OQ: rooted は字幕の書体を検出" "$OUT_B" "字幕の書体 (accessibility_captioning_typeface) = SANS_SERIF"

echo "== シナリオOP: 夜間表示の色温度／夜間表示の最終有効化時刻 =="
expect_contains "OP: clean は夜間表示の色温度が未設定" "$OUT_A" "夜間表示の色温度 (night_display_color_temperature) は設定されていません"
expect_contains "OP: rooted は夜間表示の色温度を検出" "$OUT_B" "夜間表示の色温度 (night_display_color_temperature) = 4500（夜間表示の色温度がケルビンで保存されています）"
expect_contains "OP: clean は夜間表示の最終有効化時刻が未設定" "$OUT_A" "夜間表示の最終有効化時刻 (night_display_last_activated_time) は設定されていません"
expect_contains "OP: rooted は夜間表示の最終有効化時刻を検出" "$OUT_B" "夜間表示の最終有効化時刻 (night_display_last_activated_time) = 2025-12-24T22:00:00"

echo "== シナリオOO: カスタムバグレポートハンドラアプリ／Bluetooth LEブロードキャストのアプリソース名 =="
expect_contains "OO: clean はカスタムバグレポートハンドラアプリが未設定" "$OUT_A" "カスタムバグレポートハンドラアプリ (custom_bugreport_handler_app) は設定されていません"
expect_contains "OO: rooted はカスタムバグレポートハンドラアプリを検出" "$OUT_B" "カスタムバグレポートハンドラアプリ (custom_bugreport_handler_app) = com.example.bugreport（電源メニューのショートプレスで使われるカスタムバグレポートハンドラアプリのパッケージ名が保存されています）"
expect_contains "OO: clean はBluetooth LEブロードキャストのアプリソース名が未設定" "$OUT_A" "Bluetooth LEブロードキャストのアプリソース名 (bluetooth_le_broadcast_app_source_name) は設定されていません"
expect_contains "OO: rooted はBluetooth LEブロードキャストのアプリソース名を検出" "$OUT_B" "Bluetooth LEブロードキャストのアプリソース名 (bluetooth_le_broadcast_app_source_name) = fixture-broadcast-source"

echo "== シナリオON: Bluetooth LEブロードキャストの番組情報／自動ストレージマネージャーの保持日数 =="
expect_contains "ON: clean はBluetooth LEブロードキャストの番組情報が未設定" "$OUT_A" "Bluetooth LEブロードキャストの番組情報 (bluetooth_le_broadcast_program_info) は設定されていません"
expect_contains "ON: rooted はBluetooth LEブロードキャストの番組情報を検出" "$OUT_B" "Bluetooth LEブロードキャストの番組情報 (bluetooth_le_broadcast_program_info) = fixture-broadcast-program"
expect_contains "ON: clean は自動ストレージマネージャーの保持日数が未設定" "$OUT_A" "自動ストレージマネージャーの保持日数 (automatic_storage_manager_days_to_retain) は設定されていません"
expect_contains "ON: rooted は自動ストレージマネージャーの保持日数を検出" "$OUT_B" "自動ストレージマネージャーの保持日数 (automatic_storage_manager_days_to_retain) = 90"

echo "== シナリオOM: Wi-FiウォッチドッグのAP数／ナイトモードの最終計算結果 =="
expect_contains "OM: clean はWi-FiウォッチドッグのAP数が未設定" "$OUT_A" "Wi-FiウォッチドッグのAP数 (wifi_watchdog_ap_count) は設定されていません"
expect_contains "OM: rooted はWi-FiウォッチドッグのAP数を検出" "$OUT_B" "Wi-FiウォッチドッグのAP数 (wifi_watchdog_ap_count) = 3"
expect_contains "OM: clean はナイトモードの最終計算結果が無効" "$OUT_A" "ナイトモードの最終計算結果 (ui_night_mode_last_computed) = 0"
expect_contains "OM: rooted はナイトモードの最終計算結果が有効を検出" "$OUT_B" "ナイトモードの最終計算結果 (ui_night_mode_last_computed) = 1"

echo "== シナリオOL: ペアレンタルコントロールの最終更新／ペアレンタルコントロールのリダイレクトURL =="
expect_contains "OL: clean はペアレンタルコントロールの最終更新が未設定" "$OUT_A" "ペアレンタルコントロールの最終更新 (parental_control_last_update) は設定されていません"
expect_contains "OL: rooted はペアレンタルコントロールの最終更新を検出" "$OUT_B" "ペアレンタルコントロールの最終更新 (parental_control_last_update) = 1700000000000"
expect_contains "OL: clean はペアレンタルコントロールのリダイレクトURLが未設定" "$OUT_A" "ペアレンタルコントロールのリダイレクトURL (parental_control_redirect_url) は設定されていません"
expect_contains "OL: rooted はペアレンタルコントロールのリダイレクトURLを検出" "$OUT_B" "ペアレンタルコントロールのリダイレクトURL (parental_control_redirect_url) = https://example.com/parental-control"

echo "== シナリオOK: TTSの既定バリアント／TTSの既定設定の使用 =="
expect_contains "OK: clean はTTSの既定バリアントが未設定" "$OUT_A" "TTSの既定バリアント (tts_default_variant) は設定されていません"
expect_contains "OK: rooted はTTSの既定バリアントを検出" "$OUT_B" "TTSの既定バリアント (tts_default_variant) = FEMALE"
expect_contains "OK: clean はTTSの既定設定の使用が0" "$OUT_A" "TTSの既定設定の使用 (tts_use_defaults) = 0"
expect_contains "OK: rooted はTTSの既定設定の使用を検出" "$OUT_B" "TTSの既定設定の使用 (tts_use_defaults) = 1"

echo "== シナリオOJ: TTSの既定言語／TTSの既定国 =="
expect_contains "OJ: clean はTTSの既定言語が未設定" "$OUT_A" "TTSの既定言語 (tts_default_lang) は設定されていません"
expect_contains "OJ: rooted はTTSの既定言語を検出" "$OUT_B" "TTSの既定言語 (tts_default_lang) = jpn"
expect_contains "OJ: clean はTTSの既定国が未設定" "$OUT_A" "TTSの既定国 (tts_default_country) は設定されていません"
expect_contains "OJ: rooted はTTSの既定国を検出" "$OUT_B" "TTSの既定国 (tts_default_country) = JPN"

echo "== シナリオOI: TTSの既定エンジン／TTSの既定ロケール =="
expect_contains "OI: clean はTTSの既定エンジンが未設定" "$OUT_A" "TTSの既定エンジン (tts_default_synth) は設定されていません"
expect_contains "OI: rooted はTTSの既定エンジンを検出" "$OUT_B" "TTSの既定エンジン (tts_default_synth) = com.example.tts/.TtsService"
expect_contains "OI: clean はTTSの既定ロケールが未設定" "$OUT_A" "TTSの既定ロケール (tts_default_locale) は設定されていません"
expect_contains "OI: rooted はTTSの既定ロケールを検出" "$OUT_B" "TTSの既定ロケール (tts_default_locale) = com.example.tts:eng-USA"

echo "== シナリオOH: Bluetooth名／Bluetooth LEブロードキャストコード =="
expect_contains "OH: clean はBluetooth名が未設定" "$OUT_A" "Bluetooth名 (bluetooth_name) は設定されていません"
expect_contains "OH: rooted はBluetooth名を検出" "$OUT_B" "Bluetooth名 (bluetooth_name) = MyDevice"
expect_contains "OH: clean はBluetooth LEブロードキャストコードが未設定" "$OUT_A" "Bluetooth LEブロードキャストコード (bluetooth_le_broadcast_code) は設定されていません"
expect_contains "OH: rooted はBluetooth LEブロードキャストコードを検出" "$OUT_B" "Bluetooth LEブロードキャストコード (bluetooth_le_broadcast_code) = 123456"

echo "== シナリオOG: Bluetoothアドレス／Bluetoothアドレスの有効状態 =="
expect_contains "OG: clean はBluetoothアドレスが未設定" "$OUT_A" "Bluetoothアドレス (bluetooth_address) は設定されていません"
expect_contains "OG: rooted はBluetoothアドレスを検出" "$OUT_B" "Bluetoothアドレス (bluetooth_address) = AA:BB:CC:DD:EE:FF"
expect_contains "OG: clean はBluetoothアドレスの有効状態が無効" "$OUT_A" "Bluetoothアドレスの有効状態 (bluetooth_addr_valid) = 0"
expect_contains "OG: rooted はBluetoothアドレスの有効状態を検出" "$OUT_B" "Bluetoothアドレスの有効状態 (bluetooth_addr_valid) = 1"

echo "== シナリオOF: ナイトモードのカスタム種別／アテンティブタイムアウト =="
expect_contains "OF: clean はナイトモードのカスタム種別が未設定" "$OUT_A" "ナイトモードのカスタム種別 (ui_night_mode_custom_type) は設定されていません"
expect_contains "OF: rooted はナイトモードのカスタム種別を検出" "$OUT_B" "ナイトモードのカスタム種別 (ui_night_mode_custom_type) = 1"
expect_contains "OF: clean はアテンティブタイムアウトが未設定" "$OUT_A" "アテンティブタイムアウト (attentive_timeout) は設定されていません"
expect_contains "OF: rooted はアテンティブタイムアウトを検出" "$OUT_B" "アテンティブタイムアウト (attentive_timeout) = 30000"

echo "== シナリオOE: ダークテーマのカスタム終了時刻／自動入力のフィールド分類対応 =="
expect_contains "OE: clean はダークテーマのカスタム終了時刻が未設定" "$OUT_A" "ダークテーマのカスタム終了時刻 (dark_theme_custom_end_time) は設定されていません"
expect_contains "OE: rooted はダークテーマのカスタム終了時刻を検出" "$OUT_B" "ダークテーマのカスタム終了時刻 (dark_theme_custom_end_time) = 21600000"
expect_contains "OE: clean は自動入力のフィールド分類に未対応" "$OUT_A" "自動入力のフィールド分類対応 (autofill_field_classification) = 0"
expect_contains "OE: rooted は自動入力のフィールド分類対応を検出" "$OUT_B" "自動入力のフィールド分類対応 (autofill_field_classification) = 1"

echo "== シナリオOD: 夜間表示のカスタム開始時刻／ダークテーマのカスタム開始時刻 =="
expect_contains "OD: clean は夜間表示のカスタム開始時刻が未設定" "$OUT_A" "夜間表示のカスタム開始時刻 (night_display_custom_start_time) は設定されていません"
expect_contains "OD: rooted は夜間表示のカスタム開始時刻を検出" "$OUT_B" "夜間表示のカスタム開始時刻 (night_display_custom_start_time) = 79200000"
expect_contains "OD: clean はダークテーマのカスタム開始時刻が未設定" "$OUT_A" "ダークテーマのカスタム開始時刻 (dark_theme_custom_start_time) は設定されていません"
expect_contains "OD: rooted はダークテーマのカスタム開始時刻を検出" "$OUT_B" "ダークテーマのカスタム開始時刻 (dark_theme_custom_start_time) = 79200000"

echo "== シナリオOC: 安全でない音量確認後の再生時間／夜間表示のカスタム終了時刻 =="
expect_contains "OC: clean は安全でない音量確認後の再生時間が0" "$OUT_A" "安全でない音量確認後の再生時間 (unsafe_volume_music_active_ms) = 0"
expect_contains "OC: rooted は安全でない音量確認後の再生時間を検出" "$OUT_B" "安全でない音量確認後の再生時間 (unsafe_volume_music_active_ms) = 3600000"
expect_contains "OC: clean は夜間表示のカスタム終了時刻が未設定" "$OUT_A" "夜間表示のカスタム終了時刻 (night_display_custom_end_time) は設定されていません"
expect_contains "OC: rooted は夜間表示のカスタム終了時刻を検出" "$OUT_B" "夜間表示のカスタム終了時刻 (night_display_custom_end_time) = 21600000"

echo "== シナリオOB: クイックコントロールの有効状態／TVアプリの非システム入力使用 =="
expect_contains "OB: clean はクイックコントロール無効" "$OUT_A" "クイックコントロールの有効状態 (controls_enabled) = 0"
expect_contains "OB: rooted はクイックコントロール有効を検出" "$OUT_B" "クイックコントロールの有効状態 (controls_enabled) = 1"
expect_contains "OB: clean はTVアプリの非システム入力使用なし" "$OUT_A" "TVアプリの非システム入力使用 (tv_app_uses_non_system_inputs) = 0"
expect_contains "OB: rooted はTVアプリの非システム入力使用を検出" "$OUT_B" "TVアプリの非システム入力使用 (tv_app_uses_non_system_inputs) = 1"

echo "== シナリオOA: バイパス時のメディア自動表示／顔認証の注意要求 =="
expect_contains "OA: clean はバイパス時メディア自動表示なし" "$OUT_A" "バイパス時のメディア自動表示 (show_media_when_bypassing) = 0"
expect_contains "OA: rooted はバイパス時メディア自動表示を検出" "$OUT_B" "バイパス時のメディア自動表示 (show_media_when_bypassing) = 1"
expect_contains "OA: clean は顔認証の注意要求なし" "$OUT_A" "顔認証の注意要求 (face_unlock_attention_required) = 0"
expect_contains "OA: rooted は顔認証の注意要求を検出" "$OUT_B" "顔認証の注意要求 (face_unlock_attention_required) = 1"

echo "== シナリオNC: 制限付きネットワークモード／ナイトモード強制自動モードの利用可否 =="
expect_contains "NC: clean は制限付きネットワークモードが無効" "$OUT_A" "制限付きネットワークモード (restricted_networking_mode) = 0"
expect_contains "NC: rooted は制限付きネットワークモードの有効を検出" "$OUT_B" "制限付きネットワークモード (restricted_networking_mode) = 1"
expect_contains "NC: clean はナイトモード強制自動モードが利用不可" "$OUT_A" "ナイトモード強制自動モードの利用可否 (night_display_forced_auto_mode_available) = 0"
expect_contains "NC: rooted はナイトモード強制自動モードの利用可を検出" "$OUT_B" "ナイトモード強制自動モードの利用可否 (night_display_forced_auto_mode_available) = 1"

echo "== シナリオNB: 明示的ユーザー操作オーディオ受信／キャリアアプリインストール通知の常駐状態 =="
expect_contains "NB: clean は明示的ユーザー操作オーディオ受信が無効" "$OUT_A" "明示的ユーザー操作オーディオ受信の有効状態 (receive_explicit_user_interaction_audio_enabled) = 0"
expect_contains "NB: rooted は明示的ユーザー操作オーディオ受信の有効を検出" "$OUT_B" "明示的ユーザー操作オーディオ受信の有効状態 (receive_explicit_user_interaction_audio_enabled) = 1"
expect_contains "NB: clean はキャリアアプリインストール通知の常駐が無効" "$OUT_A" "キャリアアプリインストール通知の常駐状態 (install_carrier_app_notification_persistent) = 0"
expect_contains "NB: rooted はキャリアアプリインストール通知の常駐を検出" "$OUT_B" "キャリアアプリインストール通知の常駐状態 (install_carrier_app_notification_persistent) = 1"

echo "== シナリオNA: 視線外しスリープ／新規アプリインストール通知の有効状態 =="
expect_contains "NA: clean は視線外しスリープが無効" "$OUT_A" "視線外しスリープの有効状態 (ungaze_sleep_enabled) = 0"
expect_contains "NA: rooted は視線外しスリープの有効を検出" "$OUT_B" "視線外しスリープの有効状態 (ungaze_sleep_enabled) = 1"
expect_contains "NA: clean は新規アプリインストール通知が無効" "$OUT_A" "新規アプリインストール通知の有効状態 (show_new_app_installed_notification_enabled) = 0"
expect_contains "NA: rooted は新規アプリインストール通知の有効を検出" "$OUT_B" "新規アプリインストール通知の有効状態 (show_new_app_installed_notification_enabled) = 1"

echo "== シナリオMZ: ホットワード検出／ダイナミックカラーテーマの有効状態 =="
expect_contains "MZ: clean はホットワード検出が無効" "$OUT_A" "ホットワード検出の有効状態 (hotword_detection_enabled) = 0"
expect_contains "MZ: rooted はホットワード検出の有効を検出" "$OUT_B" "ホットワード検出の有効状態 (hotword_detection_enabled) = 1"
expect_contains "MZ: clean はダイナミックカラーテーマが無効" "$OUT_A" "ダイナミックカラーテーマの有効状態 (dynamic_color_theme_enabled) = 0"
expect_contains "MZ: rooted はダイナミックカラーテーマの有効を検出" "$OUT_B" "ダイナミックカラーテーマの有効状態 (dynamic_color_theme_enabled) = 1"

echo "== シナリオMY: ZRAMの有効状態／連絡先データベースのWALモード =="
expect_contains "MY: clean はZRAMが無効" "$OUT_A" "ZRAMの有効状態 (zram_enabled) = 0"
expect_contains "MY: rooted はZRAMの有効を検出" "$OUT_B" "ZRAMの有効状態 (zram_enabled) = 1"
expect_contains "MY: clean は連絡先データベースのWALが無効" "$OUT_A" "連絡先データベースのWALモード (contacts_database_wal_enabled) = 0"
expect_contains "MY: rooted は連絡先データベースのWALを検出" "$OUT_B" "連絡先データベースのWALモード (contacts_database_wal_enabled) = 1"

echo "== シナリオMW: モデムスタックの有効状態／新しい連絡先アグリゲーター =="
expect_contains "MW: clean はモデムスタックが無効" "$OUT_A" "モデムスタックの有効状態 (modem_stack_enabled_for_slot) = 0"
expect_contains "MW: rooted はモデムスタックの有効を検出" "$OUT_B" "モデムスタックの有効状態 (modem_stack_enabled_for_slot) = 1"
expect_contains "MW: clean は新しい連絡先アグリゲーターが無効" "$OUT_A" "新しい連絡先アグリゲーター (new_contact_aggregator) = 0"
expect_contains "MW: rooted は新しい連絡先アグリゲーターの有効を検出" "$OUT_B" "新しい連絡先アグリゲーター (new_contact_aggregator) = 1"

echo "== シナリオMV: 通知フィードバック表示／SMS送信時の回線選択表示 =="
expect_contains "MV: clean は通知フィードバック表示が無効" "$OUT_A" "通知フィードバック表示 (notification_feedback_enabled) = 0"
expect_contains "MV: rooted は通知フィードバック表示を検出" "$OUT_B" "通知フィードバック表示 (notification_feedback_enabled) = 1"
expect_contains "MV: clean はSMS送信時の回線選択表示が無効" "$OUT_A" "SMS送信時の回線選択表示 (multi_sim_sms_prompt) = 0"
expect_contains "MV: rooted はSMS送信時の回線選択表示を検出" "$OUT_B" "SMS送信時の回線選択表示 (multi_sim_sms_prompt) = 1"

echo "== シナリオMU: People Space表示／新しい通知の破棄表示 =="
expect_contains "MU: clean はPeople Space表示が無効" "$OUT_A" "People Space表示 (show_people_space) = 0"
expect_contains "MU: rooted はPeople Space表示を検出" "$OUT_B" "People Space表示 (show_people_space) = 1"
expect_contains "MU: clean は新しい通知の破棄表示が無効" "$OUT_A" "新しい通知の破棄表示 (show_new_notif_dismiss) = 0"
expect_contains "MU: rooted は新しい通知の破棄表示を検出" "$OUT_B" "新しい通知の破棄表示 (show_new_notif_dismiss) = 1"

echo "== シナリオMT: ナイトモードのシステム上書きオン／ナイトモードのシステム上書きオフ =="
expect_contains "MT: clean は上書きオンが無効" "$OUT_A" "ナイトモードのシステム上書きオン (ui_night_mode_override_on) は無効（0）です"
expect_contains "MT: rooted は上書きオンを検出" "$OUT_B" "ナイトモードのシステム上書きオン (ui_night_mode_override_on) が有効です"
expect_contains "MT: clean は上書きオフが無効" "$OUT_A" "ナイトモードのシステム上書きオフ (ui_night_mode_override_off) は無効（0）です"
expect_contains "MT: rooted は上書きオフを検出" "$OUT_B" "ナイトモードのシステム上書きオフ (ui_night_mode_override_off) が有効です"

echo "== シナリオMS: アプリ権限の自動取り消しの無効化／通知アシスタント設定の未更新状態 =="
expect_contains "MS: clean は自動取り消し無効化が無効" "$OUT_A" "アプリ権限の自動取り消しの無効化 (auto_revoke_disabled) は無効（0）です"
expect_contains "MS: rooted は自動取り消し無効化を検出" "$OUT_B" "アプリ権限の自動取り消しの無効化 (auto_revoke_disabled) が有効です"
expect_contains "MS: clean は通知アシスタント未更新が未記録" "$OUT_A" "通知アシスタント設定の未更新状態 (nas_settings_updated) は未記録（0）です"
expect_contains "MS: rooted は通知アシスタント未更新を検出" "$OUT_B" "通知アシスタント設定の未更新状態 (nas_settings_updated) が記録されています"

echo "== シナリオMR: バッテリーセーバー警告の確認済み／自動バッテリーセーバー提案の抑制 =="
expect_contains "MR: clean は警告確認が未記録" "$OUT_A" "バッテリーセーバー警告の確認済み (low_power_warning_acknowledged) は未記録（0）です"
expect_contains "MR: rooted は警告確認済みを検出" "$OUT_B" "バッテリーセーバー警告の確認済み (low_power_warning_acknowledged) が記録されています"
expect_contains "MR: clean は提案抑制が無効" "$OUT_A" "自動バッテリーセーバー提案の抑制 (suppress_auto_battery_saver_suggestion) は無効（0）です"
expect_contains "MR: rooted は提案抑制の有効化を検出" "$OUT_B" "自動バッテリーセーバー提案の抑制 (suppress_auto_battery_saver_suggestion) が有効です"

echo "== シナリオMQ: ロックパターンの自動ロック／クロスプロファイルカレンダーの共有 =="
expect_contains "MQ: clean は自動ロックが無効" "$OUT_A" "ロックパターンの自動ロック (lock_pattern_autolock) は無効（0）です"
expect_contains "MQ: rooted は自動ロックの有効化を検出" "$OUT_B" "ロックパターンの自動ロック (lock_pattern_autolock) が有効です"
expect_contains "MQ: clean はカレンダー共有が無効" "$OUT_A" "クロスプロファイルカレンダーの共有 (cross_profile_calendar_enabled) は無効（0）です"
expect_contains "MQ: rooted はカレンダー共有の有効化を検出" "$OUT_B" "クロスプロファイルカレンダーの共有 (cross_profile_calendar_enabled) が有効です"

echo "== シナリオMP: バックグラウンドプロファイルの保持／小売デモモード =="
expect_contains "MP: clean はプロファイル保持が無効" "$OUT_A" "バックグラウンドプロファイルの保持 (keep_profile_in_background) は無効（0）です"
expect_contains "MP: rooted はプロファイル保持の有効化を検出" "$OUT_B" "バックグラウンドプロファイルの保持 (keep_profile_in_background) が有効です"
expect_contains "MP: clean はデモモードが無効" "$OUT_A" "小売デモモード (device_demo_mode) は無効（0）です"
expect_contains "MP: rooted はデモモードの有効化を検出" "$OUT_B" "小売デモモード (device_demo_mode) が有効です"

echo "== シナリオMO: インストール時の圧縮ブロック解放／プロビジョニング中のDPCダウンロード =="
expect_contains "MO: clean は圧縮ブロック解放が無効" "$OUT_A" "インストール時の圧縮ブロック解放 (release_compress_blocks_on_install) は無効（0）です"
expect_contains "MO: rooted は圧縮ブロック解放の有効化を検出" "$OUT_B" "インストール時の圧縮ブロック解放 (release_compress_blocks_on_install) が有効です"
expect_contains "MO: clean はDPCダウンロードが未記録" "$OUT_A" "プロビジョニング中のDPCダウンロード (managed_provisioning_dpc_downloaded) は記録されていません（0）"
expect_contains "MO: rooted はDPCダウンロードの記録を検出" "$OUT_B" "プロビジョニング中のDPCダウンロード (managed_provisioning_dpc_downloaded) が記録されています"

echo "== シナリオMN: 補聴器へのメディア音ルーティング／補聴器へのシステム音ルーティング =="
expect_contains "MN: clean はメディア音ルーティングが既定値" "$OUT_A" "補聴器へのメディア音ルーティング (hearing_aid_media_routing) は既定値（0）です"
expect_contains "MN: rooted はメディア音ルーティングの変更を検出" "$OUT_B" "補聴器へのメディア音ルーティング (hearing_aid_media_routing) が既定以外に設定されています"
expect_contains "MN: clean はシステム音ルーティングが既定値" "$OUT_A" "補聴器へのシステム音ルーティング (hearing_aid_system_sounds_routing) は既定値（0）です"
expect_contains "MN: rooted はシステム音ルーティングの変更を検出" "$OUT_B" "補聴器へのシステム音ルーティング (hearing_aid_system_sounds_routing) が既定以外に設定されています"

echo "== シナリオMM: システムナビゲーションモード／クイック設定の明るさスライダー表示 =="
expect_contains "MM: clean はナビゲーションモードが既定値" "$OUT_A" "システムナビゲーションモード (navigation_mode) は既定値（0＝3ボタン）です"
expect_contains "MM: rooted はナビゲーションモードの変更を検出" "$OUT_B" "システムナビゲーションモード (navigation_mode) が既定（3ボタン）以外に設定されています"
expect_contains "MM: clean は明るさスライダーが表示" "$OUT_A" "クイック設定の明るさスライダー表示 (qs_show_brightness) は既定値（表示）です"
expect_contains "MM: rooted は明るさスライダー非表示を検出" "$OUT_B" "クイック設定の明るさスライダー表示 (qs_show_brightness) がオフに設定されています"

echo "== シナリオML: 補聴器への着信音ルーティング／補聴器への通話ルーティング =="
expect_contains "ML: clean は着信音ルーティングが既定値" "$OUT_A" "補聴器への着信音ルーティング (hearing_aid_ringtone_routing) は既定値（0）です"
expect_contains "ML: rooted は着信音ルーティングの変更を検出" "$OUT_B" "補聴器への着信音ルーティング (hearing_aid_ringtone_routing) が既定以外に設定されています"
expect_contains "ML: clean は通話ルーティングが既定値" "$OUT_A" "補聴器への通話ルーティング (hearing_aid_call_routing) は既定値（0）です"
expect_contains "ML: rooted は通話ルーティングの変更を検出" "$OUT_B" "補聴器への通話ルーティング (hearing_aid_call_routing) が既定以外に設定されています"

echo "== シナリオMK: 色のコントラストレベル／最小限のポストプロセッシングの許可 =="
expect_contains "MK: clean はコントラストレベルが既定値" "$OUT_A" "色のコントラストレベル (contrast_level) は既定値（0）です"
expect_contains "MK: rooted はコントラストレベルの変更を検出" "$OUT_B" "色のコントラストレベル (contrast_level) が既定値（0）から変更されています"
expect_contains "MK: clean は最小限のポストプロセッシングが許可" "$OUT_A" "最小限のポストプロセッシングの許可 (minimal_post_processing_allowed) は許可されています"
expect_contains "MK: rooted は最小限のポストプロセッシングの不許可を検出" "$OUT_B" "最小限のポストプロセッシングの許可 (minimal_post_processing_allowed) が許可されていません"

echo "== シナリオMJ: マルチプレスのタイムアウト／システムナビゲーションキーの有効化 =="
expect_contains "MJ: clean はマルチプレスのタイムアウトが既定値" "$OUT_A" "マルチプレスのタイムアウト (multi_press_timeout) は既定値（300ミリ秒）です"
expect_contains "MJ: rooted はマルチプレスのタイムアウトの変更を検出" "$OUT_B" "マルチプレスのタイムアウト (multi_press_timeout) が既定値（300ミリ秒）から変更されています"
expect_contains "MJ: clean はシステムナビゲーションキーの有効化が無効" "$OUT_A" "システムナビゲーションキーの有効化 (system_navigation_keys_enabled) は無効です"
expect_contains "MJ: rooted はシステムナビゲーションキーの有効化の有効を検出" "$OUT_B" "システムナビゲーションキーの有効化 (system_navigation_keys_enabled) が有効です"

echo "== シナリオMI: UIナイトモード／親プロファイル音の同期 =="
expect_contains "MI: clean はUIナイトモードが無効" "$OUT_A" "UIナイトモード (ui_night_mode) は無効です"
expect_contains "MI: rooted はUIナイトモードの有効を検出" "$OUT_B" "UIナイトモード (ui_night_mode) が有効です"
expect_contains "MI: clean は親プロファイル音の同期が無効" "$OUT_A" "親プロファイル音の同期 (sync_parent_sounds) は無効です"
expect_contains "MI: rooted は親プロファイル音の同期の有効を検出" "$OUT_B" "親プロファイル音の同期 (sync_parent_sounds) が有効です"

echo "== シナリオMH: 夜間表示の自動モード／メディアコントロールのレコメンド表示 =="
expect_contains "MH: clean は夜間表示の自動モードが無効" "$OUT_A" "夜間表示の自動モード (night_display_auto_mode) は無効です"
expect_contains "MH: rooted は夜間表示の自動モードの有効を検出" "$OUT_B" "夜間表示の自動モード (night_display_auto_mode) が有効です"
expect_contains "MH: clean はメディアコントロールのレコメンド表示が無効" "$OUT_A" "メディアコントロールのレコメンド表示 (qs_media_recommend) は無効です"
expect_contains "MH: rooted はメディアコントロールのレコメンド表示の有効を検出" "$OUT_B" "メディアコントロールのレコメンド表示 (qs_media_recommend) が有効です"

echo "== シナリオMG: 片手モードの起動状態／片手モードをアプリタップで終了 =="
expect_contains "MG: clean は片手モードの起動状態が無効" "$OUT_A" "片手モードの起動状態 (one_handed_mode_activated) は無効です"
expect_contains "MG: rooted は片手モードの起動状態の有効を検出" "$OUT_B" "片手モードの起動状態 (one_handed_mode_activated) が有効です"
expect_contains "MG: clean は片手モードのアプリタップ終了が無効" "$OUT_A" "片手モードをアプリタップで終了 (taps_app_to_exit) は無効です"
expect_contains "MG: rooted は片手モードのアプリタップ終了の有効を検出" "$OUT_B" "片手モードをアプリタップで終了 (taps_app_to_exit) が有効です"

expect_contains "MF: clean は位置情報タイムゾーン検出が無効" "$OUT_A" "位置情報によるタイムゾーン検出 (location_time_zone_detection_enabled) は無効です"
expect_contains "MF: rooted は位置情報タイムゾーン検出の有効を検出" "$OUT_B" "位置情報によるタイムゾーン検出 (location_time_zone_detection_enabled) が有効です"
expect_contains "MF: clean はトラストエージェントのロック延長が無効" "$OUT_A" "トラストエージェントのロック延長 (trust_agents_extend_unlock) は無効です"
expect_contains "MF: rooted はトラストエージェントのロック延長の有効を検出" "$OUT_B" "トラストエージェントのロック延長 (trust_agents_extend_unlock) が有効です"

expect_contains "ME: clean はTTS既定ピッチが既定値" "$OUT_A" "TTSの既定ピッチ (tts_default_pitch) は既定値（100）です"
expect_contains "ME: rooted はTTS既定ピッチの変更を検出" "$OUT_B" "TTSの既定ピッチ (tts_default_pitch) = 150"
expect_contains "ME: clean はTTS既定速度が既定値" "$OUT_A" "TTSの既定速度 (tts_default_rate) は既定値（100）です"
expect_contains "ME: rooted はTTS既定速度の変更を検出" "$OUT_B" "TTSの既定速度 (tts_default_rate) = 150"

expect_contains "MD: clean は無効化されたシステム入力メソッドなし" "$OUT_A" "無効化されたシステム入力メソッド (disabled_system_input_methods) は未設定です"
expect_contains "MD: rooted は無効化されたシステム入力メソッドを検出" "$OUT_B" "無効化されたシステム入力メソッド (disabled_system_input_methods) = com.example.disabledime/.DisabledInputMethodService"
expect_contains "MD: clean は有効なTTSプラグインなし" "$OUT_A" "有効なTTSプラグイン (tts_enabled_plugins) は未設定です"
expect_contains "MD: rooted は有効なTTSプラグインを検出" "$OUT_B" "有効なTTSプラグイン (tts_enabled_plugins) = com.example.tts.plugin"

expect_contains "MC: clean はステータスバーアイコンのブラックリストなし" "$OUT_A" "ステータスバーアイコンのブラックリスト (icon_blacklist) は未設定です"
expect_contains "MC: rooted はステータスバーアイコンのブラックリストを検出" "$OUT_B" "ステータスバーアイコンのブラックリスト (icon_blacklist) = wifi,bt,cast"
expect_contains "MC: clean は有効な通知アシスタントなし" "$OUT_A" "有効な通知アシスタント (enabled_notification_assistant) は未設定です"
expect_contains "MC: rooted は有効な通知アシスタントを検出" "$OUT_B" "有効な通知アシスタント (enabled_notification_assistant) = com.example.assistant/.NotificationAssistantService"

expect_contains "MB: clean はクイック設定タイルの並びなし" "$OUT_A" "クイック設定タイルの並び (sysui_qs_tiles) は未設定です"
expect_contains "MB: rooted はクイック設定タイルの並びを検出" "$OUT_B" "クイック設定タイルの並び (sysui_qs_tiles) = wifi,bt,flashlight,airplane"
expect_contains "MB: clean は自動追加済みクイック設定タイルなし" "$OUT_A" "自動追加済みクイック設定タイル (qs_auto_tiles) は未設定です"
expect_contains "MB: rooted は自動追加済みクイック設定タイルを検出" "$OUT_B" "自動追加済みクイック設定タイル (qs_auto_tiles) = wifi,bt"

expect_contains "MA: clean は主要な資格情報サービスなし" "$OUT_A" "主要な資格情報サービス (credential_service_primary) は未設定です"
expect_contains "MA: rooted は主要な資格情報サービスを検出" "$OUT_B" "主要な資格情報サービス (credential_service_primary) = com.example.cred/.CredentialService"
expect_contains "MA: clean は常時接続VPNアプリなし" "$OUT_A" "常時接続VPNアプリ (always_on_vpn_app) は未設定です"
expect_contains "MA: rooted は常時接続VPNアプリを検出" "$OUT_B" "常時接続VPNアプリ (always_on_vpn_app) = com.example.vpn"

expect_contains "LZ: clean は会話ストリップ表示なし" "$OUT_A" "会話ストリップ表示 (people_strip) は無効です"
expect_contains "LZ: rooted は会話ストリップ表示を検出" "$OUT_B" "会話ストリップ表示 (people_strip) が有効です"
expect_contains "LZ: clean はニアバイシェアリングスライスURIなし" "$OUT_A" "ニアバイシェアリングスライスURI (nearby_sharing_slice_uri) は未設定です"
expect_contains "LZ: rooted はニアバイシェアリングスライスURIを検出" "$OUT_B" "ニアバイシェアリングスライスURI (nearby_sharing_slice_uri) = content://com.example.nearby/slice"

expect_contains "LY: clean はNFC決済フォアグラウンド優先なし" "$OUT_A" "NFC決済のフォアグラウンド優先 (nfc_payment_foreground) は無効です"
expect_contains "LY: rooted はNFC決済フォアグラウンド優先を検出" "$OUT_B" "NFC決済のフォアグラウンド優先 (nfc_payment_foreground) が有効です"
expect_contains "LY: clean はキーガードスライスURIなし" "$OUT_A" "キーガードスライスURI (keyguard_slice_uri) は未設定です"
expect_contains "LY: rooted はキーガードスライスURIを検出" "$OUT_B" "キーガードスライスURI (keyguard_slice_uri) = content://com.example.keyguard/slice"

expect_contains "LX: clean は自動入力サービス検索URIなし" "$OUT_A" "自動入力サービス検索URI (autofill_service_search_uri) は未設定です"
expect_contains "LX: rooted は自動入力サービス検索URIを検出" "$OUT_B" "自動入力サービス検索URI (autofill_service_search_uri) = https://example.com/autofill-services"
expect_contains "LX: clean は通知ポリシーアクセス許可パッケージなし" "$OUT_A" "通知ポリシーアクセス許可パッケージ (enabled_notification_policy_access_packages) は未設定です"
expect_contains "LX: rooted は通知ポリシーアクセス許可パッケージを検出" "$OUT_B" "通知ポリシーアクセス許可パッケージ (enabled_notification_policy_access_packages) = com.example.dndapp"

expect_contains "LW: clean は印刷サービス検索URIなし" "$OUT_A" "印刷サービス検索URI (print_service_search_uri) は未設定です"
expect_contains "LW: rooted は印刷サービス検索URIを検出" "$OUT_B" "印刷サービス検索URI (print_service_search_uri) = https://example.com/print-services"
expect_contains "LW: clean は決済サービス検索URIなし" "$OUT_A" "決済サービス検索URI (payment_service_search_uri) は未設定です"
expect_contains "LW: rooted は決済サービス検索URIを検出" "$OUT_B" "決済サービス検索URI (payment_service_search_uri) = https://example.com/payment-services"

expect_contains "LV: clean は通話スクリーニング既定なし" "$OUT_A" "既定の通話スクリーニングアプリ (call_screening_default_component) は未設定です"
expect_contains "LV: rooted は通話スクリーニング既定を検出" "$OUT_B" "既定の通話スクリーニングアプリ (call_screening_default_component) = com.example.dialer/.CallScreeningService"
expect_contains "LV: clean は緊急アシスタンスなし" "$OUT_A" "緊急アシスタンスアプリ (emergency_assistance_application) は未設定です"
expect_contains "LV: rooted は緊急アシスタンスを検出" "$OUT_B" "緊急アシスタンスアプリ (emergency_assistance_application) = com.example.emergency"

expect_contains "LU: clean はSMS既定なし" "$OUT_A" "既定のSMSアプリ (sms_default_application) は未設定です"
expect_contains "LU: rooted はSMS既定を検出" "$OUT_B" "既定のSMSアプリ (sms_default_application) = com.example.messages"
expect_contains "LU: clean はダイヤラー既定なし" "$OUT_A" "既定のダイヤラーアプリ (dialer_default_application) は未設定です"
expect_contains "LU: rooted はダイヤラー既定を検出" "$OUT_B" "既定のダイヤラーアプリ (dialer_default_application) = com.example.dialer"

expect_contains "LT: clean は資格情報サービスなし" "$OUT_A" "資格情報サービス (credential_service) は未設定です"
expect_contains "LT: rooted は資格情報サービスを検出" "$OUT_B" "資格情報サービス (credential_service) = com.example.cred/.CredentialService"
expect_contains "LT: clean は所有者情報なし" "$OUT_A" "ロック画面の所有者情報 (lock_screen_owner_info) は未設定です"
expect_contains "LT: rooted は所有者情報を検出" "$OUT_B" "ロック画面の所有者情報 (lock_screen_owner_info) = Example Owner"

expect_contains "LS: clean はNFC決済既定なし" "$OUT_A" "NFC決済の既定コンポーネント (nfc_payment_default_component) は未設定です"
expect_contains "LS: rooted はNFC決済既定を検出" "$OUT_B" "NFC決済の既定コンポーネント (nfc_payment_default_component) = com.example.pay/.NfcPaymentService"
expect_contains "LS: clean は没入モード確認なし" "$OUT_A" "没入モードの確認 (immersive_mode_confirmations) は記録されていません"
expect_contains "LS: rooted は没入モード確認を検出" "$OUT_B" "没入モードの確認 (immersive_mode_confirmations) = confirmed"

expect_contains "LR: clean はサブタイプ履歴なし" "$OUT_A" "入力方法サブタイプの履歴 (input_methods_subtype_history) は記録されていません"
expect_contains "LR: rooted はサブタイプ履歴を検出" "$OUT_B" "入力方法サブタイプの履歴 (input_methods_subtype_history) = com.example.ime/.LatinIME;106"
expect_contains "LR: clean はスペルチェッカーサブタイプ未選択" "$OUT_A" "選択中のスペルチェッカーサブタイプ (selected_spell_checker_subtype) は未選択です"
expect_contains "LR: rooted はスペルチェッカーサブタイプを検出" "$OUT_B" "選択中のスペルチェッカーサブタイプ (selected_spell_checker_subtype) = 12345"

expect_contains "LQ: clean は印刷サービス未設定" "$OUT_A" "有効な印刷サービス (enabled_print_services) は設定されていません"
expect_contains "LQ: rooted は印刷サービスを検出" "$OUT_B" "有効な印刷サービス (enabled_print_services) = com.example.print/.PrintService"
expect_contains "LQ: clean はサブタイプ未選択" "$OUT_A" "選択中の入力方法サブタイプ (selected_input_method_subtype) は未選択です"
expect_contains "LQ: rooted はサブタイプを検出" "$OUT_B" "選択中の入力方法サブタイプ (selected_input_method_subtype) = 106"

expect_contains "LP: clean はVRリスナー未設定" "$OUT_A" "有効なVRリスナー (enabled_vr_listeners) は設定されていません"
expect_contains "LP: rooted はVRリスナーを検出" "$OUT_B" "有効なVRリスナー (enabled_vr_listeners) = com.example.vr/.VrListenerService"
expect_contains "LP: clean はアシスタント未設定" "$OUT_A" "アシスタント (assistant) は設定されていません"
expect_contains "LP: rooted はアシスタントを検出" "$OUT_B" "アシスタント (assistant) = com.example.assistant/.AssistantService"

expect_contains "LO: clean は既定コンポーネント未設定" "$OUT_A" "スクリーンセーバーの既定コンポーネント (screensaver_default_component) は設定されていません"
expect_contains "LO: rooted は既定コンポーネントを検出" "$OUT_B" "スクリーンセーバーの既定コンポーネント (screensaver_default_component) = com.example.screensaver/.DefaultScreensaverService"
expect_contains "LO: clean はバックアップトランスポート未設定" "$OUT_A" "バックアップトランスポート (backup_transport) は設定されていません"
expect_contains "LO: rooted はバックアップトランスポートを検出" "$OUT_B" "バックアップトランスポート (backup_transport) = com.example.backup/.BackupTransportService"

expect_contains "LN: clean はスキップジェスチャーが無効" "$OUT_A" "メディアスキップジェスチャー (skip_gesture) = 0"
expect_contains "LN: rooted はスキップジェスチャーを検出" "$OUT_B" "メディアスキップジェスチャー (skip_gesture) = 1"
expect_contains "LN: clean はロックダウン表示が無効" "$OUT_A" "電源メニューのロックダウン表示 (lockdown_in_power_menu) = 0"
expect_contains "LN: rooted はロックダウン表示を検出" "$OUT_B" "電源メニューのロックダウン表示 (lockdown_in_power_menu) = 1"

expect_contains "LM: clean は所有者情報表示が無効" "$OUT_A" "ロック画面の所有者情報表示 (lock_screen_owner_info_enabled) = 0"
expect_contains "LM: rooted は所有者情報表示を検出" "$OUT_B" "ロック画面の所有者情報表示 (lock_screen_owner_info_enabled) = 1"
expect_contains "LM: clean はスクリーンセーバーのコンポーネント未設定" "$OUT_A" "スクリーンセーバーのコンポーネント (screensaver_components) は設定されていません"
expect_contains "LM: rooted はスクリーンセーバーのコンポーネントを検出" "$OUT_B" "スクリーンセーバーのコンポーネント (screensaver_components) = com.example.screensaver/.ScreensaverService"



expect_contains "LJ: clean は画面消灯後のロック遅延なし" "$OUT_A" "画面消灯後のロックまでの時間 (lock_screen_lock_after_timeout) = 0"
expect_contains "LJ: rooted は画面消灯後のロック遅延を検出" "$OUT_B" "画面消灯後のロックまでの時間 (lock_screen_lock_after_timeout) = 5000"































































































































echo "== シナリオGN: 完全接続／部分接続への遷移後の接続イベント消費時間 =="
expect_contains "GN: clean は完全接続側が未設定" "$OUT_A" "完全接続への遷移後の接続イベント消費時間 (inet_condition_debounce_up_delay) は設定されていません"
expect_contains "GN: rooted は完全接続側を検出" "$OUT_B" "完全接続への遷移後の接続イベント消費時間 (inet_condition_debounce_up_delay) = 5000"
expect_contains "GN: clean は部分接続側が未設定" "$OUT_A" "部分接続への遷移後の接続イベント消費時間 (inet_condition_debounce_down_delay) は設定されていません"
expect_contains "GN: rooted は部分接続側を検出" "$OUT_B" "部分接続への遷移後の接続イベント消費時間 (inet_condition_debounce_down_delay) = 10000"


echo ""
echo "== シナリオCX: モバイル／Wi-Fiデータアクティビティタイムアウト =="
expect_contains "CX: clean はモバイルデータアクティビティタイムアウトが未設定" "$OUT_A" "モバイルデータアクティビティタイムアウト (data_activity_timeout_mobile) は設定されていません"
expect_contains "CX: rooted はモバイルデータアクティビティタイムアウトを検出" "$OUT_B" "モバイルデータアクティビティタイムアウト (data_activity_timeout_mobile) = 30000"
expect_contains "CX: clean はWi-Fiデータアクティビティタイムアウトが未設定" "$OUT_A" "Wi-Fiデータアクティビティタイムアウト (data_activity_timeout_wifi) は設定されていません"
expect_contains "CX: rooted はWi-Fiデータアクティビティタイムアウトを検出" "$OUT_B" "Wi-Fiデータアクティビティタイムアウト (data_activity_timeout_wifi) = 15000"

echo ""
echo "== シナリオCY: PDPウォッチドッグのポーリング間隔／長時間ポーリング間隔 =="
expect_contains "CY: clean はPDPウォッチドッグのポーリング間隔が未設定" "$OUT_A" "PDPウォッチドッグのポーリング間隔 (pdp_watchdog_poll_interval_ms) は設定されていません"
expect_contains "CY: rooted はPDPウォッチドッグのポーリング間隔を検出" "$OUT_B" "PDPウォッチドッグのポーリング間隔 (pdp_watchdog_poll_interval_ms) = 60000"
expect_contains "CY: clean はPDPウォッチドッグの長時間ポーリング間隔が未設定" "$OUT_A" "PDPウォッチドッグの長時間ポーリング間隔 (pdp_watchdog_long_poll_interval_ms) は設定されていません"
expect_contains "CY: rooted はPDPウォッチドッグの長時間ポーリング間隔を検出" "$OUT_B" "PDPウォッチドッグの長時間ポーリング間隔 (pdp_watchdog_long_poll_interval_ms) = 900000"

echo ""
echo "== シナリオCZ: PDPウォッチドッグのエラーポーリング間隔／トリガーパケット数 =="
expect_contains "CZ: clean はPDPウォッチドッグのエラーポーリング間隔が未設定" "$OUT_A" "PDPウォッチドッグのエラーポーリング間隔 (pdp_watchdog_error_poll_interval_ms) は設定されていません"
expect_contains "CZ: rooted はPDPウォッチドッグのエラーポーリング間隔を検出" "$OUT_B" "PDPウォッチドッグのエラーポーリング間隔 (pdp_watchdog_error_poll_interval_ms) = 30000"
expect_contains "CZ: clean はPDPウォッチドッグのトリガーパケット数が未設定" "$OUT_A" "PDPウォッチドッグのトリガーパケット数 (pdp_watchdog_trigger_packet_count) は設定されていません"
expect_contains "CZ: rooted はPDPウォッチドッグのトリガーパケット数を検出" "$OUT_B" "PDPウォッチドッグのトリガーパケット数 (pdp_watchdog_trigger_packet_count) = 10"

echo ""
echo "== シナリオDA: PDPウォッチドッグのエラーポーリング回数／最大PDPリセット失敗回数 =="
expect_contains "DA: clean はPDPウォッチドッグのエラーポーリング回数が未設定" "$OUT_A" "PDPウォッチドッグのエラーポーリング回数 (pdp_watchdog_error_poll_count) は設定されていません"
expect_contains "DA: rooted はPDPウォッチドッグのエラーポーリング回数を検出" "$OUT_B" "PDPウォッチドッグのエラーポーリング回数 (pdp_watchdog_error_poll_count) = 3"
expect_contains "DA: clean はPDPウォッチドッグの最大PDPリセット失敗回数が未設定" "$OUT_A" "PDPウォッチドッグの最大PDPリセット失敗回数 (pdp_watchdog_max_pdp_reset_fail_count) は設定されていません"
expect_contains "DA: rooted はPDPウォッチドッグの最大PDPリセット失敗回数を検出" "$OUT_B" "PDPウォッチドッグの最大PDPリセット失敗回数 (pdp_watchdog_max_pdp_reset_fail_count) = 5"

echo ""
echo "== シナリオDB: プリペイドデータサービスのURL／プリペイド検出の対象URL =="
expect_contains "DB: clean はプリペイドデータサービスのURLが未設定" "$OUT_A" "プリペイドデータサービスのURL (setup_prepaid_data_service_url) は設定されていません"
expect_contains "DB: rooted はプリペイドデータサービスのURLを検出" "$OUT_B" "プリペイドデータサービスのURL (setup_prepaid_data_service_url) = https://example.com/prepaid"
expect_contains "DB: clean はプリペイド検出の対象URLが未設定" "$OUT_A" "プリペイド検出の対象URL (setup_prepaid_detection_target_url) は設定されていません"
expect_contains "DB: rooted はプリペイド検出の対象URLを検出" "$OUT_B" "プリペイド検出の対象URL (setup_prepaid_detection_target_url) = https://example.com/detect"

echo ""
echo "== シナリオDC: プリペイド検出のリダイレクト先ホスト／TCPの初期受信ウィンドウ =="
expect_contains "DC: clean はプリペイド検出のリダイレクト先ホストが未設定" "$OUT_A" "プリペイド検出のリダイレクト先ホスト (setup_prepaid_detection_redir_host) は設定されていません"
expect_contains "DC: rooted はプリペイド検出のリダイレクト先ホストを検出" "$OUT_B" "プリペイド検出のリダイレクト先ホスト (setup_prepaid_detection_redir_host) = prepaid.example.com"
expect_contains "DC: clean はTCPの初期受信ウィンドウが未設定" "$OUT_A" "TCPの初期受信ウィンドウ (tcp_default_init_rwnd) は設定されていません"
expect_contains "DC: rooted はTCPの初期受信ウィンドウを検出" "$OUT_B" "TCPの初期受信ウィンドウ (tcp_default_init_rwnd) = 10"

echo ""
echo "== シナリオDD: キャプティブポータルのユーザーエージェント／グローバルHTTPプロキシのホスト =="
expect_contains "DD: clean はキャプティブポータルのユーザーエージェントが未設定" "$OUT_A" "キャプティブポータルのユーザーエージェント (captive_portal_user_agent) は設定されていません"
expect_contains "DD: rooted はキャプティブポータルのユーザーエージェントを検出" "$OUT_B" "キャプティブポータルのユーザーエージェント (captive_portal_user_agent) = CustomUA/1.0"
expect_contains "DD: clean はグローバルHTTPプロキシのホストが未設定" "$OUT_A" "グローバルHTTPプロキシのホスト (global_http_proxy_host) は設定されていません"
expect_contains "DD: rooted はグローバルHTTPプロキシのホストを検出" "$OUT_B" "グローバルHTTPプロキシのホスト (global_http_proxy_host) = proxy.example.com"

echo ""
echo "== シナリオDE: グローバルHTTPプロキシのポート／グローバルHTTPプロキシの除外リスト =="
expect_contains "DE: clean はグローバルHTTPプロキシのポートが未設定" "$OUT_A" "グローバルHTTPプロキシのポート (global_http_proxy_port) は設定されていません"
expect_contains "DE: rooted はグローバルHTTPプロキシのポートを検出" "$OUT_B" "グローバルHTTPプロキシのポート (global_http_proxy_port) = 8080"
expect_contains "DE: clean はグローバルHTTPプロキシの除外リストが未設定" "$OUT_A" "グローバルHTTPプロキシの除外リスト (global_http_proxy_exclusion_list) は設定されていません"
expect_contains "DE: rooted はグローバルHTTPプロキシの除外リストを検出" "$OUT_B" "グローバルHTTPプロキシの除外リスト (global_http_proxy_exclusion_list) = localhost,example.com"

echo ""
echo "== シナリオDF: グローバルプロキシのPAC URL／キャプティブポータルのその他のフォールバックURL =="
expect_contains "DF: clean はグローバルプロキシのPAC URLが未設定" "$OUT_A" "グローバルプロキシのPAC URL (global_proxy_pac_url) は設定されていません"
expect_contains "DF: rooted はグローバルプロキシのPAC URLを検出" "$OUT_B" "グローバルプロキシのPAC URL (global_proxy_pac_url) = http://example.com/proxy.pac"
expect_contains "DF: clean はキャプティブポータルのその他のフォールバックURLが未設定" "$OUT_A" "キャプティブポータルのその他のフォールバックURL (captive_portal_other_fallback_urls) は設定されていません"
expect_contains "DF: rooted はキャプティブポータルのその他のフォールバックURLを検出" "$OUT_B" "キャプティブポータルのその他のフォールバックURL (captive_portal_other_fallback_urls) = http://example.com/fallback1,http://example.com/fallback2"

echo ""
echo "== シナリオDG: キャプティブポータルのフォールバックプローブ仕様／プライベートDNSのデフォルトモード =="
expect_contains "DG: clean はキャプティブポータルのフォールバックプローブ仕様が未設定" "$OUT_A" "キャプティブポータルのフォールバックプローブ仕様 (captive_portal_fallback_probe_specs) は設定されていません"
expect_contains "DG: rooted はキャプティブポータルのフォールバックプローブ仕様を検出" "$OUT_B" "キャプティブポータルのフォールバックプローブ仕様 (captive_portal_fallback_probe_specs) = http://example.com/fallback-probe"
expect_contains "DG: clean はプライベートDNSのデフォルトモードが未設定" "$OUT_A" "プライベートDNSのデフォルトモード (private_dns_default_mode) は設定されていません"
expect_contains "DG: rooted はプライベートDNSのデフォルトモードを検出" "$OUT_B" "プライベートDNSのデフォルトモード (private_dns_default_mode) = opportunistic"

echo ""
echo "== シナリオDH: 起動回数／端末名 =="
expect_contains "DH: clean は起動回数が未設定" "$OUT_A" "起動回数 (boot_count) は設定されていません"
expect_contains "DH: rooted は起動回数を検出" "$OUT_B" "起動回数 (boot_count) = 42"
expect_contains "DH: clean は端末名が未設定" "$OUT_A" "端末名 (device_name) は設定されていません"
expect_contains "DH: rooted は端末名を検出" "$OUT_B" "端末名 (device_name) = TestDevice"

echo ""
echo "== シナリオDI: ネットワーク優先設定／テザリングDUN APN =="
expect_contains "DI: clean はネットワーク優先設定が未設定" "$OUT_A" "ネットワーク優先設定 (network_preference) は設定されていません"
expect_contains "DI: rooted はネットワーク優先設定を検出" "$OUT_B" "ネットワーク優先設定 (network_preference) = 1"
expect_contains "DI: clean はテザリングDUN APNが未設定" "$OUT_A" "テザリングDUN APN (tether_dun_apn) は設定されていません"
expect_contains "DI: rooted はテザリングDUN APNを検出" "$OUT_B" "テザリングDUN APN (tether_dun_apn) = TestDUN,dun.example.com"

echo ""
echo "== シナリオDJ: Wi-Fi P2P端末名／WebViewプロバイダ =="
expect_contains "DJ: clean はWi-Fi P2P端末名が未設定" "$OUT_A" "Wi-Fi P2P端末名 (wifi_p2p_device_name) は設定されていません"
expect_contains "DJ: rooted はWi-Fi P2P端末名を検出" "$OUT_B" "Wi-Fi P2P端末名 (wifi_p2p_device_name) = TestP2PDevice"
expect_contains "DJ: clean はWebViewプロバイダが未設定" "$OUT_A" "WebViewプロバイダ (webview_provider) は設定されていません"
expect_contains "DJ: rooted はWebViewプロバイダを検出" "$OUT_B" "WebViewプロバイダ (webview_provider) = com.example.webview"

echo ""
echo "== シナリオDK: 優先ネットワークモード／プロセス表示 =="
expect_contains "DK: clean は優先ネットワークモードが未設定" "$OUT_A" "優先ネットワークモード (preferred_network_mode) は設定されていません"
expect_contains "DK: rooted は優先ネットワークモードを検出" "$OUT_B" "優先ネットワークモード (preferred_network_mode) = 7"
expect_contains "DK: clean はプロセス表示が未設定" "$OUT_A" "プロセス表示 (show_processes) は設定されていません"
expect_contains "DK: rooted はプロセス表示を検出" "$OUT_B" "プロセス表示 (show_processes) = 1"

echo ""
echo "== シナリオDL: eUICCプロビジョニング／バックグラウンドデータ既定制限 =="
expect_contains "DL: clean はeUICCプロビジョニングが未設定" "$OUT_A" "eUICCのプロビジョニング (euicc_provisioned) は設定されていません"
expect_contains "DL: rooted はeUICCプロビジョニングを検出" "$OUT_B" "eUICCのプロビジョニング (euicc_provisioned) = 1"
expect_contains "DL: clean はバックグラウンドデータ既定制限が未設定" "$OUT_A" "バックグラウンドデータの既定制限 (default_restrict_background_data) は設定されていません"
expect_contains "DL: rooted はバックグラウンドデータ既定制限を検出" "$OUT_B" "バックグラウンドデータの既定制限 (default_restrict_background_data) = 1"

echo ""
echo "== シナリオDM: 非表示APIポリシー／非表示APIの免除リスト =="
expect_contains "DM: clean は非表示APIポリシーが未設定" "$OUT_A" "非表示APIポリシー (hidden_api_policy) は設定されていません"
expect_contains "DM: rooted は非表示APIポリシーを検出" "$OUT_B" "非表示APIポリシー (hidden_api_policy) = 2"
expect_contains "DM: clean は非表示APIの免除リストが未設定" "$OUT_A" "非表示APIの免除リスト (hidden_api_blacklist_exemptions) は設定されていません"
expect_contains "DM: rooted は非表示APIの免除リストを検出" "$OUT_B" "非表示APIの免除リスト (hidden_api_blacklist_exemptions) = com.example.app"

echo ""
echo "== シナリオDN: パッケージ検証のタイムアウト／パッケージ検証の既定応答 =="
expect_contains "DN: clean はパッケージ検証のタイムアウトが未設定" "$OUT_A" "パッケージ検証のタイムアウト (verifier_timeout) は設定されていません"
expect_contains "DN: rooted はパッケージ検証のタイムアウトを検出" "$OUT_B" "パッケージ検証のタイムアウト (verifier_timeout) = 10000"
expect_contains "DN: clean はパッケージ検証の既定応答が未設定" "$OUT_A" "パッケージ検証の既定応答 (verifier_default_response) は設定されていません"
expect_contains "DN: rooted はパッケージ検証の既定応答を検出" "$OUT_B" "パッケージ検証の既定応答 (verifier_default_response) = 1"

echo ""
echo "== シナリオDO: ストリーミング検証のタイムアウト／パッケージ検証設定の表示 =="
expect_contains "DO: clean はストリーミング検証のタイムアウトが未設定" "$OUT_A" "ストリーミング検証のタイムアウト (streaming_verifier_timeout) は設定されていません"
expect_contains "DO: rooted はストリーミング検証のタイムアウトを検出" "$OUT_B" "ストリーミング検証のタイムアウト (streaming_verifier_timeout) = 15000"
expect_contains "DO: clean はパッケージ検証設定の表示が未設定" "$OUT_A" "パッケージ検証設定の表示 (verifier_setting_visible) は設定されていません"
expect_contains "DO: rooted はパッケージ検証設定の表示を検出" "$OUT_B" "パッケージ検証設定の表示 (verifier_setting_visible) = 0"

echo ""
echo "== シナリオDP: WebViewのマルチプロセス描画／ADB接続の許可時間 =="
expect_contains "DP: clean はWebViewのマルチプロセス描画が未設定" "$OUT_A" "WebViewのマルチプロセス描画 (webview_multiprocess) は設定されていません"
expect_contains "DP: rooted はWebViewのマルチプロセス描画を検出" "$OUT_B" "WebViewのマルチプロセス描画 (webview_multiprocess) = 1"
expect_contains "DP: clean はADB接続の許可時間が未設定" "$OUT_A" "ADB接続の許可時間 (adb_allowed_connection_time) は設定されていません"
expect_contains "DP: rooted はADB接続の許可時間を検出" "$OUT_B" "ADB接続の許可時間 (adb_allowed_connection_time) = 604800000"

echo ""
echo "== シナリオDQ: IMEのアニメーション表示／HDRの変換タイプの強制 =="
expect_contains "DQ: clean はIMEのアニメーション表示が未設定" "$OUT_A" "IMEのアニメーション表示 (fancy_ime_animations) は設定されていません"
expect_contains "DQ: rooted はIMEのアニメーション表示を検出" "$OUT_B" "IMEのアニメーション表示 (fancy_ime_animations) = 1"
expect_contains "DQ: clean はHDRの変換タイプの強制が未設定" "$OUT_A" "HDRの変換タイプの強制 (hdr_force_conversion_type) は設定されていません"
expect_contains "DQ: rooted はHDRの変換タイプの強制を検出" "$OUT_B" "HDRの変換タイプの強制 (hdr_force_conversion_type) = 2"

echo ""
echo "== シナリオDR: 互換モード／緊急トーン =="
expect_contains "DR: clean は互換モードが未設定" "$OUT_A" "互換モード (compatibility_mode) は設定されていません"
expect_contains "DR: rooted は互換モードを検出" "$OUT_B" "互換モード (compatibility_mode) = 1"
expect_contains "DR: clean は緊急トーンが未設定" "$OUT_A" "緊急トーン (emergency_tone) は設定されていません"
expect_contains "DR: rooted は緊急トーンを検出" "$OUT_B" "緊急トーン (emergency_tone) = 1"

echo ""
echo "== シナリオDS: 緊急ジェスチャーのクールダウン期間／タップ検出最小時間 =="
expect_contains "DS: clean はクールダウン期間が未設定" "$OUT_A" "緊急ジェスチャーの電源ボタンクールダウン期間 (emergency_gesture_power_button_cooldown_period_ms) は設定されていません"
expect_contains "DS: rooted はクールダウン期間を検出" "$OUT_B" "緊急ジェスチャーの電源ボタンクールダウン期間 (emergency_gesture_power_button_cooldown_period_ms) = 5000"
expect_contains "DS: clean はタップ検出最小時間が未設定" "$OUT_A" "緊急ジェスチャーのタップ検出最小時間 (emergency_gesture_tap_detection_min_time_ms) は設定されていません"
expect_contains "DS: rooted はタップ検出最小時間を検出" "$OUT_B" "緊急ジェスチャーのタップ検出最小時間 (emergency_gesture_tap_detection_min_time_ms) = 300"

echo ""
echo "== シナリオDT: システムサーバーの自動ヒープダンプ／バッテリーセーバーの発動レベル =="
expect_contains "DT: clean は自動ヒープダンプが無効" "$OUT_A" "システムサーバーの自動ヒープダンプ (enable_automatic_system_server_heap_dumps) = 0"
expect_contains "DT: rooted は自動ヒープダンプの有効を検出" "$OUT_B" "システムサーバーの自動ヒープダンプ (enable_automatic_system_server_heap_dumps) = 1"
expect_contains "DT: clean は発動レベルが未設定" "$OUT_A" "バッテリーセーバーの発動レベル (low_power_trigger_level) は設定されていません"
expect_contains "DT: rooted は発動レベルを検出" "$OUT_B" "バッテリーセーバーの発動レベル (low_power_trigger_level) = 20"

echo ""
echo "== シナリオDU: BLEスキャンのバランス間隔／Wi-Fi supplicantのスキャン間隔 =="
expect_contains "DU: clean はBLEバランス間隔が未設定" "$OUT_A" "BLEスキャンのバランス間隔 (ble_scan_balanced_interval_ms) は設定されていません"
expect_contains "DU: rooted はBLEバランス間隔を検出" "$OUT_B" "BLEスキャンのバランス間隔 (ble_scan_balanced_interval_ms) = 5000"
expect_contains "DU: clean はsupplicantスキャン間隔が未設定" "$OUT_A" "Wi-Fi supplicantのスキャン間隔 (wifi_supplicant_scan_interval_ms) は設定されていません"
expect_contains "DU: rooted はsupplicantスキャン間隔を検出" "$OUT_B" "Wi-Fi supplicantのスキャン間隔 (wifi_supplicant_scan_interval_ms) = 15000"

echo ""
echo "== シナリオDV: BLEスキャンの低電力間隔／低電力ウィンドウ =="
expect_contains "DV: clean はBLE低電力間隔が未設定" "$OUT_A" "BLEスキャンの低電力間隔 (ble_scan_low_power_interval_ms) は設定されていません"
expect_contains "DV: rooted はBLE低電力間隔を検出" "$OUT_B" "BLEスキャンの低電力間隔 (ble_scan_low_power_interval_ms) = 2000"
expect_contains "DV: clean はBLE低電力ウィンドウが未設定" "$OUT_A" "BLEスキャンの低電力ウィンドウ (ble_scan_low_power_window_ms) は設定されていません"
expect_contains "DV: rooted はBLE低電力ウィンドウを検出" "$OUT_B" "BLEスキャンの低電力ウィンドウ (ble_scan_low_power_window_ms) = 500"

echo ""
echo "== シナリオDW: BLEスキャンのバランスウィンドウ／低遅延ウィンドウ =="
expect_contains "DW: clean はBLEバランスウィンドウが未設定" "$OUT_A" "BLEスキャンのバランスウィンドウ (ble_scan_balanced_window_ms) は設定されていません"
expect_contains "DW: rooted はBLEバランスウィンドウを検出" "$OUT_B" "BLEスキャンのバランスウィンドウ (ble_scan_balanced_window_ms) = 1000"
expect_contains "DW: clean はBLE低遅延ウィンドウが未設定" "$OUT_A" "BLEスキャンの低遅延ウィンドウ (ble_scan_low_latency_window_ms) は設定されていません"
expect_contains "DW: rooted はBLE低遅延ウィンドウを検出" "$OUT_B" "BLEスキャンの低遅延ウィンドウ (ble_scan_low_latency_window_ms) = 300"

echo ""
echo "== シナリオDX: BLEスキャンの低遅延間隔／バックグラウンドモード =="
expect_contains "DX: clean はBLE低遅延間隔が未設定" "$OUT_A" "BLEスキャンの低遅延間隔 (ble_scan_low_latency_interval_ms) は設定されていません"
expect_contains "DX: rooted はBLE低遅延間隔を検出" "$OUT_B" "BLEスキャンの低遅延間隔 (ble_scan_low_latency_interval_ms) = 4000"
expect_contains "DX: clean はBLEバックグラウンドモードが未設定" "$OUT_A" "BLEスキャンのバックグラウンドモード (ble_scan_background_mode) は設定されていません"
expect_contains "DX: rooted はBLEバックグラウンドモードを検出" "$OUT_B" "BLEスキャンのバックグラウンドモード (ble_scan_background_mode) = 2"

echo ""
echo "== シナリオDY: P2P接続時のWi-Fiスキャン間隔／一時ネットワークの圏外タイムアウト =="
expect_contains "DY: clean はP2Pスキャン間隔が未設定" "$OUT_A" "P2P接続時のWi-Fiスキャン間隔 (wifi_scan_interval_p2p_connected_ms) は設定されていません"
expect_contains "DY: rooted はP2Pスキャン間隔を検出" "$OUT_B" "P2P接続時のWi-Fiスキャン間隔 (wifi_scan_interval_p2p_connected_ms) = 8000"
expect_contains "DY: clean は圏外タイムアウトが未設定" "$OUT_A" "一時ネットワークの圏外タイムアウト (wifi_ephemeral_out_of_range_timeout_ms) は設定されていません"
expect_contains "DY: rooted は圏外タイムアウトを検出" "$OUT_B" "一時ネットワークの圏外タイムアウト (wifi_ephemeral_out_of_range_timeout_ms) = 60000"

echo ""
echo "== シナリオDZ: Wi-Fiからモバイルへの遷移ウェークロック／データストールの非積極検出遅延 =="
expect_contains "DZ: clean は遷移ウェークロックが未設定" "$OUT_A" "Wi-Fiからモバイルへの遷移ウェークロックタイムアウト (wifi_mobile_data_transition_wakelock_timeout_ms) は設定されていません"
expect_contains "DZ: rooted は遷移ウェークロックを検出" "$OUT_B" "Wi-Fiからモバイルへの遷移ウェークロックタイムアウト (wifi_mobile_data_transition_wakelock_timeout_ms) = 30000"
expect_contains "DZ: clean は非積極検出遅延が未設定" "$OUT_A" "データストールの非積極検出遅延 (data_stall_alarm_non_aggressive_delay_in_ms) は設定されていません"
expect_contains "DZ: rooted は非積極検出遅延を検出" "$OUT_B" "データストールの非積極検出遅延 (data_stall_alarm_non_aggressive_delay_in_ms) = 10000"

echo ""
echo "== シナリオEA: データストールの積極検出遅延／プロビジョニングAPNアラーム遅延 =="
expect_contains "EA: clean は積極検出遅延が未設定" "$OUT_A" "データストールの積極検出遅延 (data_stall_alarm_aggressive_delay_in_ms) は設定されていません"
expect_contains "EA: rooted は積極検出遅延を検出" "$OUT_B" "データストールの積極検出遅延 (data_stall_alarm_aggressive_delay_in_ms) = 5000"
expect_contains "EA: clean はプロビジョニングAPNアラーム遅延が未設定" "$OUT_A" "プロビジョニングAPNアラーム遅延 (provisioning_apn_alarm_delay_in_ms) は設定されていません"
expect_contains "EA: rooted はプロビジョニングAPNアラーム遅延を検出" "$OUT_B" "プロビジョニングAPNアラーム遅延 (provisioning_apn_alarm_delay_in_ms) = 60000"

echo ""
echo "== シナリオEB: Wi-Fiフレームワークスキャン間隔／Wi-Fiアイドル時間 =="
expect_contains "EB: clean はフレームワークスキャン間隔が未設定" "$OUT_A" "Wi-Fiフレームワークスキャン間隔 (wifi_framework_scan_interval_ms) は設定されていません"
expect_contains "EB: rooted はフレームワークスキャン間隔を検出" "$OUT_B" "Wi-Fiフレームワークスキャン間隔 (wifi_framework_scan_interval_ms) = 20000"
expect_contains "EB: clean はWi-Fiアイドル時間が未設定" "$OUT_A" "Wi-Fiアイドル時間 (wifi_idle_ms) は設定されていません"
expect_contains "EB: rooted はWi-Fiアイドル時間を検出" "$OUT_B" "Wi-Fiアイドル時間 (wifi_idle_ms) = 300000"

echo ""
echo "== シナリオEC: Wi-Fiネットワーク利用可能通知の繰り返し遅延／保持するオープンネットワーク数 =="
expect_contains "EC: clean は繰り返し遅延が未設定" "$OUT_A" "Wi-Fiネットワーク利用可能通知の繰り返し遅延 (wifi_networks_available_repeat_delay) は設定されていません"
expect_contains "EC: rooted は繰り返し遅延を検出" "$OUT_B" "Wi-Fiネットワーク利用可能通知の繰り返し遅延 (wifi_networks_available_repeat_delay) = 3600"
expect_contains "EC: clean は保持数が未設定" "$OUT_A" "保持するオープンネットワーク数 (wifi_num_open_networks_kept) は設定されていません"
expect_contains "EC: rooted は保持数を検出" "$OUT_B" "保持するオープンネットワーク数 (wifi_num_open_networks_kept) = 10"

echo ""
echo "== シナリオED: ネットワーク切替通知の1日上限／間隔制限 =="
expect_contains "ED: clean は1日上限が未設定" "$OUT_A" "ネットワーク切替通知の1日上限 (network_switch_notification_daily_limit) は設定されていません"
expect_contains "ED: rooted は1日上限を検出" "$OUT_B" "ネットワーク切替通知の1日上限 (network_switch_notification_daily_limit) = 3"
expect_contains "ED: clean は間隔制限が未設定" "$OUT_A" "ネットワーク切替通知の間隔制限 (network_switch_notification_rate_limit_millis) は設定されていません"
expect_contains "ED: rooted は間隔制限を検出" "$OUT_B" "ネットワーク切替通知の間隔制限 (network_switch_notification_rate_limit_millis) = 900000"

echo ""
echo "== シナリオEE: 従量制マルチパス設定／マルチパス1日クォータ =="
expect_contains "EE: clean はマルチパス設定が未設定" "$OUT_A" "従量制ネットワークのマルチパス設定 (network_metered_multipath_preference) は設定されていません"
expect_contains "EE: rooted はマルチパス設定を検出" "$OUT_B" "従量制ネットワークのマルチパス設定 (network_metered_multipath_preference) = 1"
expect_contains "EE: clean は1日クォータが未設定" "$OUT_A" "マルチパスの1日既定クォータ (network_default_daily_multipath_quota_bytes) は設定されていません"
expect_contains "EE: rooted は1日クォータを検出" "$OUT_B" "マルチパスの1日既定クォータ (network_default_daily_multipath_quota_bytes) = 104857600"

echo ""
echo "== シナリオEF: NITZ更新の差分／間隔しきい値 =="
expect_contains "EF: clean はNITZ差分が未設定" "$OUT_A" "NITZ更新の差分しきい値 (nitz_update_diff) は設定されていません"
expect_contains "EF: rooted はNITZ差分を検出" "$OUT_B" "NITZ更新の差分しきい値 (nitz_update_diff) = 86400000"
expect_contains "EF: clean はNITZ間隔が未設定" "$OUT_A" "NITZ更新の間隔しきい値 (nitz_update_spacing) は設定されていません"
expect_contains "EF: rooted はNITZ間隔を検出" "$OUT_B" "NITZ更新の間隔しきい値 (nitz_update_spacing) = 3600000"

echo ""
echo "== シナリオEG: GPRS登録チェック間隔／WTF致命的扱い =="
expect_contains "EG: clean はGPRS登録チェック間隔が未設定" "$OUT_A" "GPRS登録チェック間隔 (gprs_register_check_period_ms) は設定されていません"
expect_contains "EG: rooted はGPRS登録チェック間隔を検出" "$OUT_B" "GPRS登録チェック間隔 (gprs_register_check_period_ms) = 30000"
expect_contains "EG: clean はWTF致命的扱いが未設定" "$OUT_A" "WTF致命的扱い (wtf_is_fatal) は設定されていません"
expect_contains "EG: rooted はWTF致命的扱いを検出" "$OUT_B" "WTF致命的扱い (wtf_is_fatal) = 1"

echo "== シナリオEH: 接続メトリクスバッファサイズ／接続サンプリング間隔 =="
expect_contains "EH: clean は接続メトリクスバッファサイズが未設定" "$OUT_A" "接続メトリクスバッファサイズ (connectivity_metrics_buffer_size) は設定されていません"
expect_contains "EH: rooted は接続メトリクスバッファサイズを検出" "$OUT_B" "接続メトリクスバッファサイズ (connectivity_metrics_buffer_size) = 1000"
expect_contains "EH: clean は接続サンプリング間隔が未設定" "$OUT_A" "接続サンプリング間隔 (connectivity_sampling_interval_in_seconds) は設定されていません"
expect_contains "EH: rooted は接続サンプリング間隔を検出" "$OUT_B" "接続サンプリング間隔 (connectivity_sampling_interval_in_seconds) = 15"

echo "== シナリオEI: 位置情報のバックグラウンドスロットル間隔／近接アラートスロットル間隔 =="
expect_contains "EI: clean は位置情報のバックグラウンドスロットル間隔が未設定" "$OUT_A" "位置情報のバックグラウンドスロットル間隔 (location_background_throttle_interval_ms) は設定されていません"
expect_contains "EI: rooted は位置情報のバックグラウンドスロットル間隔を検出" "$OUT_B" "位置情報のバックグラウンドスロットル間隔 (location_background_throttle_interval_ms) = 1800000"
expect_contains "EI: clean は位置情報の近接アラートスロットル間隔が未設定" "$OUT_A" "位置情報の近接アラートスロットル間隔 (location_background_throttle_proximity_alert_interval_ms) は設定されていません"
expect_contains "EI: rooted は位置情報の近接アラートスロットル間隔を検出" "$OUT_B" "位置情報の近接アラートスロットル間隔 (location_background_throttle_proximity_alert_interval_ms) = 60000"

echo "== シナリオEJ: 接続変更遅延／PAC変更遅延 =="
expect_contains "EJ: clean は接続変更遅延が未設定" "$OUT_A" "接続変更遅延 (connectivity_change_delay) は設定されていません"
expect_contains "EJ: rooted は接続変更遅延を検出" "$OUT_B" "接続変更遅延 (connectivity_change_delay) = 500"
expect_contains "EJ: clean はPAC変更遅延が未設定" "$OUT_A" "PAC変更遅延 (pac_change_delay) は設定されていません"
expect_contains "EJ: rooted はPAC変更遅延を検出" "$OUT_B" "PAC変更遅延 (pac_change_delay) = 1000"

echo "== シナリオEK: Wi-Fiサスペンド最適化／ネットワーク推奨リクエストタイムアウト =="
expect_contains "EK: clean はWi-Fiサスペンド最適化が未設定" "$OUT_A" "Wi-Fiサスペンド最適化 (wifi_suspend_optimizations_enabled) は設定されていません"
expect_contains "EK: rooted はWi-Fiサスペンド最適化を検出" "$OUT_B" "Wi-Fiサスペンド最適化 (wifi_suspend_optimizations_enabled) = 1"
expect_contains "EK: clean はネットワーク推奨リクエストタイムアウトが未設定" "$OUT_A" "ネットワーク推奨リクエストタイムアウト (network_recommendation_request_timeout_ms) は設定されていません"
expect_contains "EK: rooted はネットワーク推奨リクエストタイムアウトを検出" "$OUT_B" "ネットワーク推奨リクエストタイムアウト (network_recommendation_request_timeout_ms) = 3000"

echo "== シナリオEL: Wi-Fiバウンス遅延の上書き／GNSS衛星ブロックリスト =="
expect_contains "EL: clean はWi-Fiバウンス遅延の上書きが未設定" "$OUT_A" "Wi-Fiバウンス遅延の上書き (wifi_bounce_delay_override_ms) は設定されていません"
expect_contains "EL: rooted はWi-Fiバウンス遅延の上書きを検出" "$OUT_B" "Wi-Fiバウンス遅延の上書き (wifi_bounce_delay_override_ms) = 2000"
expect_contains "EL: clean はGNSS衛星ブロックリストが未設定" "$OUT_A" "GNSS衛星ブロックリスト (gnss_satellite_blocklist) は設定されていません"
expect_contains "EL: rooted はGNSS衛星ブロックリストを検出" "$OUT_B" "GNSS衛星ブロックリスト (gnss_satellite_blocklist) = 3,0,5,24"

echo "== シナリオEM: Bluetooth無効化プロファイル／ストレージベンチマーク間隔 =="
expect_contains "EM: clean はBluetooth無効化プロファイルが未設定" "$OUT_A" "Bluetooth無効化プロファイル (bluetooth_disabled_profiles) は設定されていません"
expect_contains "EM: rooted はBluetooth無効化プロファイルを検出" "$OUT_B" "Bluetooth無効化プロファイル (bluetooth_disabled_profiles) = 1,2"
expect_contains "EM: clean はストレージベンチマーク間隔が未設定" "$OUT_A" "ストレージベンチマーク間隔 (storage_benchmark_interval) は設定されていません"
expect_contains "EM: rooted はストレージベンチマーク間隔を検出" "$OUT_B" "ストレージベンチマーク間隔 (storage_benchmark_interval) = 86400000"

echo "== シナリオEN: ネットワークスコアラーアプリ／推奨ネットワーク評価キャッシュ有効期限 =="
expect_contains "EN: clean はネットワークスコアラーアプリが未設定" "$OUT_A" "ネットワークスコアラーアプリ (network_scorer_app) は設定されていません"
expect_contains "EN: rooted はネットワークスコアラーアプリを検出" "$OUT_B" "ネットワークスコアラーアプリ (network_scorer_app) = com.example.scorer"
expect_contains "EN: clean は推奨ネットワーク評価キャッシュ有効期限が未設定" "$OUT_A" "推奨ネットワーク評価キャッシュ有効期限 (recommended_network_evaluator_cache_expiry_ms) は設定されていません"
expect_contains "EN: rooted は推奨ネットワーク評価キャッシュ有効期限を検出" "$OUT_B" "推奨ネットワーク評価キャッシュ有効期限 (recommended_network_evaluator_cache_expiry_ms) = 3600000"

echo "== シナリオEO: カスタムバグレポートハンドラアプリ／カスタムバグレポートハンドラユーザー =="
expect_contains "EO: clean はカスタムバグレポートハンドラアプリが未設定" "$OUT_A" "カスタムバグレポートハンドラアプリ (custom_bugreport_handler_app) は設定されていません"
expect_contains "EO: rooted はカスタムバグレポートハンドラアプリを検出" "$OUT_B" "カスタムバグレポートハンドラアプリ (custom_bugreport_handler_app) = com.example.bugreport"
expect_contains "EO: clean はカスタムバグレポートハンドラユーザーが未設定" "$OUT_A" "カスタムバグレポートハンドラユーザー (custom_bugreport_handler_user) は設定されていません"
expect_contains "EO: rooted はカスタムバグレポートハンドラユーザーを検出" "$OUT_B" "カスタムバグレポートハンドラユーザー (custom_bugreport_handler_user) = 10"
echo "== シナリオEP: デスクトップモード機能の上書き／WindowManager表示設定ファイルのパス =="
expect_contains "EP: clean はデスクトップモード機能の上書きが未設定" "$OUT_A" "デスクトップモード機能の上書き (override_desktop_mode_features) は設定されていません"
expect_contains "EP: rooted はデスクトップモード機能の上書きを検出" "$OUT_B" "デスクトップモード機能の上書き (override_desktop_mode_features) = 1"
expect_contains "EP: clean はWindowManager表示設定ファイルのパスが未設定" "$OUT_A" "WindowManager表示設定ファイルのパス (wm_display_settings_path) は設定されていません"
expect_contains "EP: rooted はWindowManager表示設定ファイルのパスを検出" "$OUT_B" "WindowManager表示設定ファイルのパス (wm_display_settings_path) = /data/system/display_settings.xml"
echo "== シナリオEQ: モバイル回線でのダウンロード上限／ダウンロード推奨上限 =="
expect_contains "EQ: clean はモバイル回線でのダウンロード上限が未設定" "$OUT_A" "モバイル回線でのダウンロード上限 (download_manager_max_bytes_over_mobile) は設定されていません"
expect_contains "EQ: rooted はモバイル回線でのダウンロード上限を検出" "$OUT_B" "モバイル回線でのダウンロード上限 (download_manager_max_bytes_over_mobile) = 104857600"
expect_contains "EQ: clean はモバイル回線でのダウンロード推奨上限が未設定" "$OUT_A" "モバイル回線でのダウンロード推奨上限 (download_manager_recommended_max_bytes_over_mobile) は設定されていません"
expect_contains "EQ: rooted はモバイル回線でのダウンロード推奨上限を検出" "$OUT_B" "モバイル回線でのダウンロード推奨上限 (download_manager_recommended_max_bytes_over_mobile) = 52428800"
echo "== シナリオER: ネットワーク推奨パッケージ／GNSS HAL位置リクエスト期間 =="
expect_contains "ER: clean はネットワーク推奨パッケージが未設定" "$OUT_A" "ネットワーク推奨パッケージ (network_recommendations_package) は設定されていません"
expect_contains "ER: rooted はネットワーク推奨パッケージを検出" "$OUT_B" "ネットワーク推奨パッケージ (network_recommendations_package) = com.example.networkrec"
expect_contains "ER: clean はGNSS HAL位置リクエスト期間が未設定" "$OUT_A" "GNSS HAL位置リクエスト期間 (gnss_hal_location_request_duration_millis) は設定されていません"
expect_contains "ER: rooted はGNSS HAL位置リクエスト期間を検出" "$OUT_B" "GNSS HAL位置リクエスト期間 (gnss_hal_location_request_duration_millis) = 30000"
echo "== シナリオES: GNSS生測定のフルトラッキング／静止時の位置情報スロットル =="
expect_contains "ES: clean はGNSS生測定のフルトラッキングが未設定" "$OUT_A" "GNSS生測定のフルトラッキング (enable_gnss_raw_meas_full_tracking) は設定されていません"
expect_contains "ES: rooted はGNSS生測定のフルトラッキングを検出" "$OUT_B" "GNSS生測定のフルトラッキング (enable_gnss_raw_meas_full_tracking) = 1"
expect_contains "ES: clean は静止時の位置情報スロットルが未設定" "$OUT_A" "静止時の位置情報スロットル (location_enable_stationary_throttle) は設定されていません"
expect_contains "ES: rooted は静止時の位置情報スロットルを検出" "$OUT_B" "静止時の位置情報スロットル (location_enable_stationary_throttle) = 1"
echo "== シナリオET: DeviceConfig同期の無効化／キャッシュ済みアプリのフリーザー =="
expect_contains "ET: clean はDeviceConfig同期の無効化が未設定" "$OUT_A" "DeviceConfig同期の無効化 (device_config_sync_disabled) は設定されていません"
expect_contains "ET: rooted はDeviceConfig同期の無効化を検出" "$OUT_B" "DeviceConfig同期の無効化 (device_config_sync_disabled) = 1"
expect_contains "ET: clean はキャッシュ済みアプリのフリーザーが未設定" "$OUT_A" "キャッシュ済みアプリのフリーザー (cached_apps_freezer) は設定されていません"
expect_contains "ET: rooted はキャッシュ済みアプリのフリーザーを検出" "$OUT_B" "キャッシュ済みアプリのフリーザー (cached_apps_freezer) = enabled"
echo "== シナリオEU: ADB増分インストールの既定／連鎖バッテリー帰属 =="
expect_contains "EU: clean はADB増分インストールの既定が未設定" "$OUT_A" "ADB増分インストールの既定 (enable_adb_incremental_install_default) は設定されていません"
expect_contains "EU: rooted はADB増分インストールの既定を検出" "$OUT_B" "ADB増分インストールの既定 (enable_adb_incremental_install_default) = 0"
expect_contains "EU: clean は連鎖バッテリー帰属が未設定" "$OUT_A" "連鎖バッテリー帰属 (chained_battery_attribution_enabled) は設定されていません"
expect_contains "EU: rooted は連鎖バッテリー帰属を検出" "$OUT_B" "連鎖バッテリー帰属 (chained_battery_attribution_enabled) = 1"
echo "== シナリオEV: アクティビティ開始ログ／フォアグラウンドサービス開始ログ =="
expect_contains "EV: clean はアクティビティ開始ログが未設定" "$OUT_A" "アクティビティ開始ログ (activity_starts_logging_enabled) は設定されていません"
expect_contains "EV: rooted はアクティビティ開始ログを検出" "$OUT_B" "アクティビティ開始ログ (activity_starts_logging_enabled) = 1"
expect_contains "EV: clean はフォアグラウンドサービス開始ログが未設定" "$OUT_A" "フォアグラウンドサービス開始ログ (foreground_service_starts_logging_enabled) は設定されていません"
expect_contains "EV: rooted はフォアグラウンドサービス開始ログを検出" "$OUT_B" "フォアグラウンドサービス開始ログ (foreground_service_starts_logging_enabled) = 1"
echo "== シナリオEW: 蓋の動作／一時アプリのクッキー上限 =="
expect_contains "EW: clean は蓋の動作が未設定" "$OUT_A" "蓋の動作 (lid_behavior) は設定されていません"
expect_contains "EW: rooted は蓋の動作を検出" "$OUT_B" "蓋の動作 (lid_behavior) = 1"
expect_contains "EW: clean は一時アプリのクッキー上限が未設定" "$OUT_A" "一時アプリのクッキー上限 (ephemeral_cookie_max_size_bytes) は設定されていません"
expect_contains "EW: rooted は一時アプリのクッキー上限を検出" "$OUT_B" "一時アプリのクッキー上限 (ephemeral_cookie_max_size_bytes) = 4096"
echo "== シナリオEX: 一時アプリ機能／一時アプリのdexopt =="
expect_contains "EX: clean は一時アプリ機能が未設定" "$OUT_A" "一時アプリ機能 (enable_ephemeral_feature) は設定されていません"
expect_contains "EX: rooted は一時アプリ機能を検出" "$OUT_B" "一時アプリ機能 (enable_ephemeral_feature) = 1"
expect_contains "EX: clean は一時アプリのdexoptが未設定" "$OUT_A" "一時アプリのdexopt (instant_app_dexopt_enabled) は設定されていません"
expect_contains "EX: rooted は一時アプリのdexoptを検出" "$OUT_B" "一時アプリのdexopt (instant_app_dexopt_enabled) = 1"
echo "== シナリオEY: 通知バブル／Bluetoothデバイス種別 =="
expect_contains "EY: clean は通知バブルが未設定" "$OUT_A" "通知バブル (notification_bubbles) は設定されていません"
expect_contains "EY: rooted は通知バブルを検出" "$OUT_B" "通知バブル (notification_bubbles) = 1"
expect_contains "EY: clean はBluetoothデバイス種別が未設定" "$OUT_A" "Bluetoothデバイス種別 (bluetooth_class_of_device) は設定されていません"
expect_contains "EY: rooted はBluetoothデバイス種別を検出" "$OUT_B" "Bluetoothデバイス種別 (bluetooth_class_of_device) = 524288"
echo "== シナリオEZ: Dropboxの保持期間／最大ファイル数 =="
expect_contains "EZ: clean はDropboxの保持期間が未設定" "$OUT_A" "Dropboxの保持期間 (dropbox_age_seconds) は設定されていません"
expect_contains "EZ: rooted はDropboxの保持期間を検出" "$OUT_B" "Dropboxの保持期間 (dropbox_age_seconds) = 86400"
expect_contains "EZ: clean はDropboxの最大ファイル数が未設定" "$OUT_A" "Dropboxの最大ファイル数 (dropbox_max_files) は設定されていません"
expect_contains "EZ: rooted はDropboxの最大ファイル数を検出" "$OUT_B" "Dropboxの最大ファイル数 (dropbox_max_files) = 1000"
echo "== シナリオFA: Dropboxのクォータ容量／クォータ割合 =="
expect_contains "FA: clean はDropboxのクォータ容量が未設定" "$OUT_A" "Dropboxのクォータ容量 (dropbox_quota_kb) は設定されていません"
expect_contains "FA: rooted はDropboxのクォータ容量を検出" "$OUT_B" "Dropboxのクォータ容量 (dropbox_quota_kb) = 10240"
expect_contains "FA: clean はDropboxのクォータ割合が未設定" "$OUT_A" "Dropboxのクォータ割合 (dropbox_quota_percent) は設定されていません"
expect_contains "FA: rooted はDropboxのクォータ割合を検出" "$OUT_B" "Dropboxのクォータ割合 (dropbox_quota_percent) = 10"
echo "== シナリオFB: Dropboxの予約割合／空き容量ログ間隔 =="
expect_contains "FB: clean はDropboxの予約割合が未設定" "$OUT_A" "Dropboxの予約割合 (dropbox_reserve_percent) は設定されていません"
expect_contains "FB: rooted はDropboxの予約割合を検出" "$OUT_B" "Dropboxの予約割合 (dropbox_reserve_percent) = 5"
expect_contains "FB: clean は空き容量ログ間隔が未設定" "$OUT_A" "空き容量ログ間隔 (sys_free_storage_log_interval) は設定されていません"
expect_contains "FB: rooted は空き容量ログ間隔を検出" "$OUT_B" "空き容量ログ間隔 (sys_free_storage_log_interval) = 60"
echo "== シナリオFC: 空き容量変化の報告しきい値／ストレージ不足判定の割合 =="
expect_contains "FC: clean は空き容量変化の報告しきい値が未設定" "$OUT_A" "空き容量変化の報告しきい値 (disk_free_change_reporting_threshold) は設定されていません"
expect_contains "FC: rooted は空き容量変化の報告しきい値を検出" "$OUT_B" "空き容量変化の報告しきい値 (disk_free_change_reporting_threshold) = 2097152"
expect_contains "FC: clean はストレージ不足判定の割合が未設定" "$OUT_A" "ストレージ不足判定の割合 (sys_storage_threshold_percentage) は設定されていません"
expect_contains "FC: rooted はストレージ不足判定の割合を検出" "$OUT_B" "ストレージ不足判定の割合 (sys_storage_threshold_percentage) = 10"
echo "== シナリオFD: ストレージ不足判定の上限バイト数／ストレージ満杯判定のバイト数 =="
expect_contains "FD: clean はストレージ不足判定の上限バイト数が未設定" "$OUT_A" "ストレージ不足判定の上限バイト数 (sys_storage_threshold_max_bytes) は設定されていません"
expect_contains "FD: rooted はストレージ不足判定の上限バイト数を検出" "$OUT_B" "ストレージ不足判定の上限バイト数 (sys_storage_threshold_max_bytes) = 104857600"
expect_contains "FD: clean はストレージ満杯判定のバイト数が未設定" "$OUT_A" "ストレージ満杯判定のバイト数 (sys_storage_full_threshold_bytes) は設定されていません"
expect_contains "FD: rooted はストレージ満杯判定のバイト数を検出" "$OUT_B" "ストレージ満杯判定のバイト数 (sys_storage_full_threshold_bytes) = 1048576"
echo "== シナリオFE: UID別CPU電力計測／システムトレースデーモン =="
expect_contains "FE: clean はUID別CPU電力計測が未設定" "$OUT_A" "UID別CPU電力計測 (sys_uidcpupower) は設定されていません"
expect_contains "FE: rooted はUID別CPU電力計測を検出" "$OUT_B" "UID別CPU電力計測 (sys_uidcpupower) = 1"
expect_contains "FE: clean はシステムトレースデーモンが未設定" "$OUT_A" "システムトレースデーモン (sys_traced) は設定されていません"
expect_contains "FE: rooted はシステムトレースデーモンを検出" "$OUT_B" "システムトレースデーモン (sys_traced) = 1"
echo "== シナリオFF: FPS低減係数／ディスプレイパネル低電力モード =="
expect_contains "FF: clean はFPS低減係数が未設定" "$OUT_A" "FPS低減係数 (fps_divisor) は設定されていません"
expect_contains "FF: rooted はFPS低減係数を検出" "$OUT_B" "FPS低減係数 (fps_divisor) = 2"
expect_contains "FF: clean はディスプレイパネル低電力モードが未設定" "$OUT_A" "ディスプレイパネル低電力モード (display_panel_lpm) は設定されていません"
expect_contains "FF: rooted はディスプレイパネル低電力モードを検出" "$OUT_B" "ディスプレイパネル低電力モード (display_panel_lpm) = true"
echo "== シナリオFG: ピークリフレッシュレート／最小リフレッシュレート =="
expect_contains "FG: clean はピークリフレッシュレートが未設定" "$OUT_A" "ピークリフレッシュレート (peak_refresh_rate) は設定されていません"
expect_contains "FG: rooted はピークリフレッシュレートを検出" "$OUT_B" "ピークリフレッシュレート (peak_refresh_rate) = 90"
expect_contains "FG: clean は最小リフレッシュレートが未設定" "$OUT_A" "最小リフレッシュレート (min_refresh_rate) は設定されていません"
expect_contains "FG: rooted は最小リフレッシュレートを検出" "$OUT_B" "最小リフレッシュレート (min_refresh_rate) = 60"
echo "== シナリオFH: 温度警告の表示／USB温度アラームの表示 =="
expect_contains "FH: clean は温度警告の表示が未設定" "$OUT_A" "温度警告の表示 (show_temperature_warning) は設定されていません"
expect_contains "FH: rooted は温度警告の表示を検出" "$OUT_B" "温度警告の表示 (show_temperature_warning) = 1"
expect_contains "FH: clean はUSB温度アラームの表示が未設定" "$OUT_A" "USB温度アラームの表示 (show_usb_temperature_alarm) は設定されていません"
expect_contains "FH: rooted はUSB温度アラームの表示を検出" "$OUT_B" "USB温度アラームの表示 (show_usb_temperature_alarm) = 1"
echo "== シナリオFI: VR用BLASTアダプターの使用／TARE開発者オプションの表示 =="
expect_contains "FI: clean はVR用BLASTアダプターの使用が未設定" "$OUT_A" "VR用BLASTアダプターの使用 (use_blast_adapter_vr) は設定されていません"
expect_contains "FI: rooted はVR用BLASTアダプターの使用を検出" "$OUT_B" "VR用BLASTアダプターの使用 (use_blast_adapter_vr) = 1"
expect_contains "FI: clean はTARE開発者オプションの表示が未設定" "$OUT_A" "TARE開発者オプションの表示 (show_tare_developer_options) は設定されていません"
expect_contains "FI: rooted はTARE開発者オプションの表示を検出" "$OUT_B" "TARE開発者オプションの表示 (show_tare_developer_options) = 1"
echo "== シナリオFJ: 位置情報バックグラウンドスロットルの許可リスト／位置情報設定を無視できる許可リスト =="
expect_contains "FJ: clean は位置情報バックグラウンドスロットルの許可リストが未設定" "$OUT_A" "位置情報バックグラウンドスロットルの許可リスト (location_background_throttle_package_whitelist) は設定されていません"
expect_contains "FJ: rooted は位置情報バックグラウンドスロットルの許可リストを検出" "$OUT_B" "位置情報バックグラウンドスロットルの許可リスト (location_background_throttle_package_whitelist) = com.example.location"
expect_contains "FJ: clean は位置情報設定を無視できる許可リストが未設定" "$OUT_A" "位置情報設定を無視できる許可リスト (location_ignore_settings_package_whitelist) は設定されていません"
expect_contains "FJ: rooted は位置情報設定を無視できる許可リストを検出" "$OUT_B" "位置情報設定を無視できる許可リスト (location_ignore_settings_package_whitelist) = com.example.emergency"
echo "== シナリオFK: クラッシュダイアログのミュートオプション表示／非表示ランチャーアイコンアプリの表示 =="
expect_contains "FK: clean はクラッシュダイアログのミュートオプション表示が未設定" "$OUT_A" "クラッシュダイアログのミュートオプション表示 (show_mute_in_crash_dialog) は設定されていません"
expect_contains "FK: rooted はクラッシュダイアログのミュートオプション表示を検出" "$OUT_B" "クラッシュダイアログのミュートオプション表示 (show_mute_in_crash_dialog) = 1"
expect_contains "FK: clean は非表示ランチャーアイコンアプリの表示が未設定" "$OUT_A" "非表示ランチャーアイコンアプリの表示 (show_hidden_icon_apps_enabled) は設定されていません"
expect_contains "FK: rooted は非表示ランチャーアイコンアプリの表示を検出" "$OUT_B" "非表示ランチャーアイコンアプリの表示 (show_hidden_icon_apps_enabled) = 1"
echo "== シナリオFL: 着信音モード／セキュアFRPモード =="
expect_contains "FL: clean は着信音モードが未設定" "$OUT_A" "着信音モード (mode_ringer) は設定されていません"
expect_contains "FL: rooted は着信音モードを検出" "$OUT_B" "着信音モード (mode_ringer) = 2"
expect_contains "FL: clean はセキュアFRPモードが未設定" "$OUT_A" "セキュアFRPモード (secure_frp_mode) は設定されていません"
expect_contains "FL: rooted はセキュアFRPモードを検出" "$OUT_B" "セキュアFRPモード (secure_frp_mode) = 1"
echo "== シナリオFM: 低電力モードのスティッキー／自動節電モード =="
expect_contains "FM: clean は低電力モードのスティッキーが未設定" "$OUT_A" "低電力モードのスティッキー (low_power_sticky) は設定されていません"
expect_contains "FM: rooted は低電力モードのスティッキーを検出" "$OUT_B" "低電力モードのスティッキー (low_power_sticky) = 1"
expect_contains "FM: clean は自動節電モードが未設定" "$OUT_A" "自動節電モード (automatic_power_save_mode) は設定されていません"
expect_contains "FM: rooted は自動節電モードを検出" "$OUT_B" "自動節電モード (automatic_power_save_mode) = 1"

echo "== シナリオFN: 低電力モード起動レベルの上限／低電力スタンバイ =="
expect_contains "FN: clean は低電力モード起動レベルの上限が未設定" "$OUT_A" "低電力モード起動レベルの上限 (low_power_trigger_level_max) は設定されていません"
expect_contains "FN: rooted は低電力モード起動レベルの上限を検出" "$OUT_B" "低電力モード起動レベルの上限 (low_power_trigger_level_max) = 20"
expect_contains "FN: clean は低電力スタンバイが未設定" "$OUT_A" "低電力スタンバイ (low_power_standby_enabled) は設定されていません"
expect_contains "FN: rooted は低電力スタンバイを検出" "$OUT_B" "低電力スタンバイ (low_power_standby_enabled) = 1"

echo "== シナリオFP: ネットワークスコアリングのプロビジョニング状態／電源ボタン長押しの動作上書き =="
expect_contains "FP: clean はネットワークスコアリングのプロビジョニング状態が未設定" "$OUT_A" "ネットワークスコアリングのプロビジョニング状態 (network_scoring_provisioned) は設定されていません"
expect_contains "FP: rooted はネットワークスコアリングのプロビジョニング状態を検出" "$OUT_B" "ネットワークスコアリングのプロビジョニング状態 (network_scoring_provisioned) = 1"
expect_contains "FP: clean は電源ボタン長押しの動作上書きが未設定" "$OUT_A" "電源ボタン長押しの動作上書き (power_button_very_long_press) は設定されていません"
expect_contains "FP: rooted は電源ボタン長押しの動作上書きを検出" "$OUT_B" "電源ボタン長押しの動作上書き (power_button_very_long_press) = 5"

echo "== シナリオFQ: 復号時のパスワード要求／セーフブートの禁止 =="
expect_contains "FQ: clean は復号時のパスワード要求が未設定" "$OUT_A" "復号時のパスワード要求 (require_password_to_decrypt) は設定されていません"

echo "== シナリオFR: 低電力スティッキーの自動無効化レベル／自動無効化 =="
expect_contains "FR: clean は低電力スティッキーの自動無効化レベルが未設定" "$OUT_A" "低電力スティッキーの自動無効化レベル (low_power_sticky_auto_disable_level) は設定されていません"

echo "== シナリオFS: 動的省電力の無効化しきい値／低電力モードのリマインダー =="
expect_contains "FS: clean は動的省電力の無効化しきい値が未設定" "$OUT_A" "動的省電力の無効化しきい値 (dynamic_power_savings_disable_threshold) は設定されていません"

echo "== シナリオFT: バッテリーセーバーの端末固有定数／バッテリーのヒント定数 =="
expect_contains "FT: clean はバッテリーセーバーの端末固有定数が未設定" "$OUT_A" "バッテリーセーバーの端末固有定数 (battery_saver_device_specific_constants) は設定されていません"
expect_contains "FT: rooted はバッテリーセーバーの端末固有定数を検出" "$OUT_B" "バッテリーセーバーの端末固有定数 (battery_saver_device_specific_constants) = advertise_is_enabled=true"
expect_contains "FT: clean はバッテリーのヒント定数が未設定" "$OUT_A" "バッテリーのヒント定数 (battery_tip_constants) は設定されていません"
expect_contains "FT: rooted はバッテリーのヒント定数を検出" "$OUT_B" "バッテリーのヒント定数 (battery_tip_constants) = battery_tip_enabled=true"

echo "== シナリオFU: 低バッテリー音／低バッテリー音のタイムアウト =="
expect_contains "FU: clean は低バッテリー音が未設定" "$OUT_A" "低バッテリー音 (low_battery_sound) は設定されていません"
expect_contains "FU: rooted は低バッテリー音を検出" "$OUT_B" "低バッテリー音 (low_battery_sound) = /system/media/audio/ui/LowBattery.ogg"
expect_contains "FU: clean は低バッテリー音のタイムアウトが未設定" "$OUT_A" "低バッテリー音のタイムアウト (low_battery_sound_timeout) は設定されていません"
expect_contains "FU: rooted は低バッテリー音のタイムアウトを検出" "$OUT_B" "低バッテリー音のタイムアウト (low_battery_sound_timeout) = 30000"

echo "== シナリオFV: ロック音／ロック解除音 =="
expect_contains "FV: clean はロック音が未設定" "$OUT_A" "ロック音 (lock_sound) は設定されていません"
expect_contains "FV: rooted はロック音を検出" "$OUT_B" "ロック音 (lock_sound) = /system/media/audio/ui/Lock.ogg"
expect_contains "FV: clean はロック解除音が未設定" "$OUT_A" "ロック解除音 (unlock_sound) は設定されていません"
expect_contains "FV: rooted はロック解除音を検出" "$OUT_B" "ロック解除音 (unlock_sound) = /system/media/audio/ui/Unlock.ogg"

echo "== シナリオFW: 信頼音／ワイヤレス充電開始音 =="
expect_contains "FW: clean は信頼音が未設定" "$OUT_A" "信頼音 (trusted_sound) は設定されていません"
expect_contains "FW: rooted は信頼音を検出" "$OUT_B" "信頼音 (trusted_sound) = /system/media/audio/ui/Trusted.ogg"
expect_contains "FW: clean はワイヤレス充電開始音が未設定" "$OUT_A" "ワイヤレス充電開始音 (wireless_charging_started_sound) は設定されていません"
expect_contains "FW: rooted はワイヤレス充電開始音を検出" "$OUT_B" "ワイヤレス充電開始音 (wireless_charging_started_sound) = /system/media/audio/ui/WirelessChargingStarted.ogg"

echo "== シナリオFX: 充電開始音／カードック音 =="
expect_contains "FX: clean は充電開始音が未設定" "$OUT_A" "充電開始音 (charging_started_sound) は設定されていません"
expect_contains "FX: rooted は充電開始音を検出" "$OUT_B" "充電開始音 (charging_started_sound) = /system/media/audio/ui/ChargingStarted.ogg"
expect_contains "FX: clean はカードック音が未設定" "$OUT_A" "カードック音 (car_dock_sound) は設定されていません"
expect_contains "FX: rooted はカードック音を検出" "$OUT_B" "カードック音 (car_dock_sound) = /system/media/audio/ui/CarDock.ogg"

echo "== シナリオFY: デスクドック音／デスクドック解除音 =="
expect_contains "FY: clean はデスクドック音が未設定" "$OUT_A" "デスクドック音 (desk_dock_sound) は設定されていません"
expect_contains "FY: rooted はデスクドック音を検出" "$OUT_B" "デスクドック音 (desk_dock_sound) = /system/media/audio/ui/DeskDock.ogg"
expect_contains "FY: clean はデスクドック解除音が未設定" "$OUT_A" "デスクドック解除音 (desk_undock_sound) は設定されていません"
expect_contains "FY: rooted はデスクドック解除音を検出" "$OUT_B" "デスクドック解除音 (desk_undock_sound) = /system/media/audio/ui/DeskUndock.ogg"

echo "== シナリオFZ: カードック解除音 =="
expect_contains "FZ: clean はカードック解除音が未設定" "$OUT_A" "カードック解除音 (car_undock_sound) は設定されていません"
expect_contains "FZ: rooted はカードック解除音を検出" "$OUT_B" "カードック解除音 (car_undock_sound) = /system/media/audio/ui/CarUndock.ogg"

echo "== シナリオGA: サイレントモード移行前の着信音レベル／設定ETag =="
expect_contains "GA: clean は着信音レベルが未設定" "$OUT_A" "サイレントモード移行前の着信音レベル (zen_mode_ringer_level) は設定されていません"
expect_contains "GA: rooted は着信音レベルを検出" "$OUT_B" "サイレントモード移行前の着信音レベル (zen_mode_ringer_level) = 2"
expect_contains "GA: clean は設定ETagが未設定" "$OUT_A" "サイレントモード設定のETag (zen_mode_config_etag) は設定されていません"
expect_contains "GA: rooted は設定ETagを検出" "$OUT_B" "サイレントモード設定のETag (zen_mode_config_etag) = etag-zen-001"

echo "== シナリオGB: サイレントモードの継続時間／ユーザーが優先するリフレッシュレート =="
expect_contains "GB: clean は継続時間が未設定" "$OUT_A" "サイレントモードの継続時間 (zen_duration) は設定されていません"
expect_contains "GB: rooted は継続時間を検出" "$OUT_B" "サイレントモードの継続時間 (zen_duration) = 60"
expect_contains "GB: clean はリフレッシュレートが未設定" "$OUT_A" "ユーザーが優先するリフレッシュレート (user_preferred_refresh_rate) は設定されていません"
expect_contains "GB: rooted はリフレッシュレートを検出" "$OUT_B" "ユーザーが優先するリフレッシュレート (user_preferred_refresh_rate) = 120"

echo "== シナリオGC: スタイラスの使用履歴／自動入力のログレベル =="
expect_contains "GC: clean はスタイラス使用履歴が未設定" "$OUT_A" "スタイラスの使用履歴 (stylus_ever_used) は設定されていません"
expect_contains "GC: rooted はスタイラス使用履歴を検出" "$OUT_B" "スタイラスの使用履歴 (stylus_ever_used) = 1"
expect_contains "GC: clean は自動入力ログレベルが未設定" "$OUT_A" "自動入力のログレベル (autofill_logging_level) は設定されていません"
expect_contains "GC: rooted は自動入力ログレベルを検出" "$OUT_B" "自動入力のログレベル (autofill_logging_level) = 1"

echo "== シナリオGD: 自動入力のパーティション上限／表示データセット上限 =="
expect_contains "GD: clean はパーティション上限が未設定" "$OUT_A" "自動入力のパーティション上限 (autofill_max_partitions_size) は設定されていません"
expect_contains "GD: rooted はパーティション上限を検出" "$OUT_B" "自動入力のパーティション上限 (autofill_max_partitions_size) = 10"
expect_contains "GD: clean は表示データセット上限が未設定" "$OUT_A" "自動入力の表示データセット上限 (autofill_max_visible_datasets) は設定されていません"
expect_contains "GD: rooted は表示データセット上限を検出" "$OUT_B" "自動入力の表示データセット上限 (autofill_max_visible_datasets) = 20"

echo "== シナリオGE: 自動入力の互換モード許可パッケージ／署名済み設定のバージョン =="
expect_contains "GE: clean は互換モード許可パッケージが未設定" "$OUT_A" "自動入力の互換モード許可パッケージ (autofill_compat_mode_allowed_packages) は設定されていません"
expect_contains "GE: rooted は互換モード許可パッケージを検出" "$OUT_B" "自動入力の互換モード許可パッケージ (autofill_compat_mode_allowed_packages) = com.example.autofill"
expect_contains "GE: clean は署名済み設定のバージョンが未設定" "$OUT_A" "署名済み設定のバージョン (signed_config_version) は設定されていません"
expect_contains "GE: rooted は署名済み設定のバージョンを検出" "$OUT_B" "署名済み設定のバージョン (signed_config_version) = 42"

echo "== シナリオGF: CDMAセルブロードキャストSMS／CDMA加入モード =="
expect_contains "GF: clean はセルブロードキャストSMSが未設定" "$OUT_A" "CDMAセルブロードキャストSMS (cdma_cell_broadcast_sms) は設定されていません"
expect_contains "GF: rooted はセルブロードキャストSMSを検出" "$OUT_B" "CDMAセルブロードキャストSMS (cdma_cell_broadcast_sms) = 1"
expect_contains "GF: clean は加入モードが未設定" "$OUT_A" "CDMA加入モード (subscription_mode) は設定されていません"
expect_contains "GF: rooted は加入モードを検出" "$OUT_B" "CDMA加入モード (subscription_mode) = 1"

echo "== シナリオGG: CDMAローミングモード／MDC初期接続の最大リトライ回数 =="
expect_contains "GG: clean はローミングモードが未設定" "$OUT_A" "CDMAローミングモード (roaming_settings) は設定されていません"
expect_contains "GG: rooted はローミングモードを検出" "$OUT_B" "CDMAローミングモード (roaming_settings) = 1"
expect_contains "GG: clean はMDCリトライ回数が未設定" "$OUT_A" "MDC初期接続の最大リトライ回数 (mdc_initial_max_retry) は設定されていません"
expect_contains "GG: rooted はMDCリトライ回数を検出" "$OUT_B" "MDC初期接続の最大リトライ回数 (mdc_initial_max_retry) = 3"

echo "== シナリオGH: ネットワークウォッチリストの最終レポート時刻／Wi-Fiバッジしきい値 =="
expect_contains "GH: clean は最終レポート時刻が未設定" "$OUT_A" "ネットワークウォッチリストの最終レポート時刻 (network_watchlist_last_report_time) は設定されていません"
expect_contains "GH: rooted は最終レポート時刻を検出" "$OUT_B" "ネットワークウォッチリストの最終レポート時刻 (network_watchlist_last_report_time) = 1735689600000"
expect_contains "GH: clean はバッジしきい値が未設定" "$OUT_A" "Wi-Fiスループットのバッジしきい値 (wifi_badging_thresholds) は設定されていません"
expect_contains "GH: rooted はバッジしきい値を検出" "$OUT_B" "Wi-Fiスループットのバッジしきい値 (wifi_badging_thresholds) = 10:3000,20:5000,30:25000"

echo "== シナリオGI: Wi-FiディスプレイのWPS設定／Wi-Fi移行の完了状態 =="
expect_contains "GI: clean はWPS設定が未設定" "$OUT_A" "Wi-FiディスプレイのWPS設定 (wifi_display_wps_config) は設定されていません"
expect_contains "GI: rooted はWPS設定を検出" "$OUT_B" "Wi-FiディスプレイのWPS設定 (wifi_display_wps_config) = 1"
expect_contains "GI: clean は移行完了状態が未設定" "$OUT_A" "Wi-Fi移行の完了状態 (wifi_migration_completed) は設定されていません"
expect_contains "GI: rooted は移行完了状態を検出" "$OUT_B" "Wi-Fi移行の完了状態 (wifi_migration_completed) = 1"

echo "== シナリオGJ: eSIMの既定SM-DP+サーバー／eUICC UIを表示する国コード一覧 =="
expect_contains "GJ: clean はSM-DP+が未設定" "$OUT_A" "eSIMの既定SM-DP+サーバー (default_sm_dp_plus) は設定されていません"
expect_contains "GJ: rooted はSM-DP+を検出" "$OUT_B" "eSIMの既定SM-DP+サーバー (default_sm_dp_plus) = smdp.example.com"
expect_contains "GJ: clean は国コード一覧が未設定" "$OUT_A" "eUICC UIを表示する国コード一覧 (euicc_supported_countries) は設定されていません"
expect_contains "GJ: rooted は国コード一覧を検出" "$OUT_B" "eUICC UIを表示する国コード一覧 (euicc_supported_countries) = JP,US"

echo "== シナリオGK: eUICC UIを表示しない国コード一覧／キャリアアプリの許可リスト =="
expect_contains "GK: clean は非対応国一覧が未設定" "$OUT_A" "eUICC UIを表示しない国コード一覧 (euicc_unsupported_countries) は設定されていません"
expect_contains "GK: rooted は非対応国一覧を検出" "$OUT_B" "eUICC UIを表示しない国コード一覧 (euicc_unsupported_countries) = CN,RU"
expect_contains "GK: clean はキャリアアプリ許可リストが未設定" "$OUT_A" "キャリアアプリの許可リスト (carrier_app_whitelist) は設定されていません"
expect_contains "GK: rooted はキャリアアプリ許可リストを検出" "$OUT_B" "キャリアアプリの許可リスト (carrier_app_whitelist) = com.example.carrier"

echo "== シナリオGL: マルチSIM音声通話の既定回線／マルチSIM SMSの既定回線 =="
expect_contains "GL: clean は音声通話回線が未設定" "$OUT_A" "マルチSIM音声通話の既定回線 (multi_sim_voice_call) は設定されていません"
expect_contains "GL: rooted は音声通話回線を検出" "$OUT_B" "マルチSIM音声通話の既定回線 (multi_sim_voice_call) = 1"
expect_contains "GL: clean はSMS回線が未設定" "$OUT_A" "マルチSIM SMSの既定回線 (multi_sim_sms) は設定されていません"
expect_contains "GL: rooted はSMS回線を検出" "$OUT_B" "マルチSIM SMSの既定回線 (multi_sim_sms) = 2"

echo "== シナリオGM: マルチSIMデータ通信の既定回線／マルチSIM音声通話の確認表示 =="
expect_contains "GM: clean はデータ回線が未設定" "$OUT_A" "マルチSIMデータ通信の既定回線 (multi_sim_data_call) は設定されていません"
expect_contains "GM: rooted はデータ回線を検出" "$OUT_B" "マルチSIMデータ通信の既定回線 (multi_sim_data_call) = 2"
expect_contains "GM: clean は音声確認表示が未設定" "$OUT_A" "マルチSIM音声通話の確認表示 (multi_sim_voice_prompt) は設定されていません"
expect_contains "GM: rooted は音声確認表示を検出" "$OUT_B" "マルチSIM音声通話の確認表示 (multi_sim_voice_prompt) = 1"




















expect_contains "FS: rooted は動的省電力の無効化しきい値を検出" "$OUT_B" "動的省電力の無効化しきい値 (dynamic_power_savings_disable_threshold) = 80"
expect_contains "FS: clean は低電力モードのリマインダーが未設定" "$OUT_A" "低電力モードのリマインダー (low_power_mode_reminder_enabled) は設定されていません"
expect_contains "FS: rooted は低電力モードのリマインダーを検出" "$OUT_B" "低電力モードのリマインダー (low_power_mode_reminder_enabled) = 1"

expect_contains "FR: rooted は低電力スティッキーの自動無効化レベルを検出" "$OUT_B" "低電力スティッキーの自動無効化レベル (low_power_sticky_auto_disable_level) = 90"
expect_contains "FR: clean は低電力スティッキーの自動無効化が未設定" "$OUT_A" "低電力スティッキーの自動無効化 (low_power_sticky_auto_disable_enabled) は設定されていません"
expect_contains "FR: rooted は低電力スティッキーの自動無効化を検出" "$OUT_B" "低電力スティッキーの自動無効化 (low_power_sticky_auto_disable_enabled) = 1"

expect_contains "FQ: rooted は復号時のパスワード要求を検出" "$OUT_B" "復号時のパスワード要求 (require_password_to_decrypt) = 1"
expect_contains "FQ: clean はセーフブートの禁止が未設定" "$OUT_A" "セーフブートの禁止 (safe_boot_disallowed) は設定されていません"
expect_contains "FQ: rooted はセーフブートの禁止を検出" "$OUT_B" "セーフブートの禁止 (safe_boot_disallowed) = 1"



echo "== シナリオFO: メンテナンス中の低電力スタンバイ／バッテリーセーバー定数 =="
expect_contains "FO: clean はメンテナンス中の低電力スタンバイが未設定" "$OUT_A" "メンテナンス中の低電力スタンバイ (low_power_standby_active_during_maintenance) は設定されていません"
expect_contains "FO: rooted はメンテナンス中の低電力スタンバイを検出" "$OUT_B" "メンテナンス中の低電力スタンバイ (low_power_standby_active_during_maintenance) = 1"
expect_contains "FO: clean はバッテリーセーバー定数が未設定" "$OUT_A" "バッテリーセーバー定数 (battery_saver_constants) は設定されていません"
expect_contains "FO: rooted はバッテリーセーバー定数を検出" "$OUT_B" "バッテリーセーバー定数 (battery_saver_constants) = advertise_is_enabled=true"




























echo ""
echo "=================================="
echo "結果: PASS ${PASS} / FAIL ${FAIL}"
if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
exit 0
