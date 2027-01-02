#!/usr/bin/env python3
"""Patch rootdiag YW: com.android.server.display.HBM_SETTING_KEY (Secure).
Idempotent: skips each file/part if marker already present.
Run inside ~/rootdiag-work on kohaku-01.
Verified 2027-01-02 via AOSP Settings.java android-16.0.0_r3 local file
/tmp/Settings16r3.java: HBM_SETTING_KEY declaration at lines 13187-13188,
Secure class starts line 7132, Javadoc at 13181-13186 says
"Controls the 'Sunlight boost' toggle in wearable devices
(high brightness mode). Valid values for this key are:
'0' (disabled) or '1' (enabled)." with @hide only, non-Deprecated.
Re-evaluation note: the YN-session inventory had classified this
constant in the "value constant / proprietary" bucket, the same
bucket EM_VALUE was re-evaluated from in the YR session. The
decisive extra evidence (gh code search, 2027-01-02):
frameworks/base packages/SettingsProvider registers
Secure.HBM_SETTING_KEY in the SecureSettings backup list and
SecureSettingsValidators maps it to BOOLEAN_VALIDATOR, i.e. the
SettingsProvider treats the string itself as a Secure setting key
(unlike ACCESSIBILITY_SHORTCUT_TARGET_MAGNIFICATION_CONTROLLER,
which is a *value* placed inside another setting's list and stays
excluded). Presence pattern (value stored or not), read via
`settings get secure com.android.server.display.HBM_SETTING_KEY`.
"""
import pathlib, sys
root = pathlib.Path.cwd()
def read(p): return (root/p).read_text(encoding="utf-8")
def write(p, t): (root/p).write_text(t, encoding="utf-8")
changed = []
KEY = "com.android.server.display.HBM_SETTING_KEY"

p = "rootdiag.sh"
t = read(p)
if "HBM_SETTING_KEY" in t:
    print(f"skip {p} (already)")
else:
    anchor = '''  _stem3defdata=$("$SETTINGS" get global STEM_3_DEFAULT_DATA 2>/dev/null)
  case "$_stem3defdata" in
    ""|null)
      r_clear "ウェアラブルのステムボタン3のデフォルトデータ (STEM_3_DEFAULT_DATA) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのステムボタン3のデフォルトデータ (STEM_3_DEFAULT_DATA) = ${_stem3defdata}（ウェアラブル端末のステムボタン3のデフォルト起動対象データが保存されています）" "CAT_DEV"
      ;;
  esac
'''
    if anchor not in t:
        print("ANCHOR NOT FOUND rootdiag.sh stem3defdata"); sys.exit(1)
    addition = anchor + '''
  _hbmkey=$("$SETTINGS" get secure com.android.server.display.HBM_SETTING_KEY 2>/dev/null)
  case "$_hbmkey" in
    ""|null)
      r_clear "ウェアラブルのサンライトブースト (com.android.server.display.HBM_SETTING_KEY) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのサンライトブースト (com.android.server.display.HBM_SETTING_KEY) = ${_hbmkey}（ウェアラブル端末の高輝度モード（サンライトブースト）の切り替え値が保存されています。0=無効／1=有効）" "CAT_DEV"
      ;;
  esac
'''
    t = t.replace(anchor, addition, 1)
    write(p, t); changed.append(p); print(f"patched {p}")

p = "tests/mockbin/settings"
t = read(p)
if "HBM_SETTING_KEY" in t:
    print(f"skip {p} (already)")
else:
    anchor = '        em_value) echo "1" ;;\n'
    if anchor not in t:
        print("ANCHOR NOT FOUND mock"); sys.exit(1)
    t = t.replace(anchor, anchor + '        com.android.server.display.HBM_SETTING_KEY) echo "1" ;;\n', 1)
    write(p, t); changed.append(p); print(f"patched {p}")

p = "tests/run_tests.sh"
t = read(p)
if "シナリオYW" in t:
    print(f"skip {p} (already)")
else:
    anchor = '''echo "== シナリオYV: ウェアラブルのステムボタン3の種別とデータとデフォルトデータ =="
expect_contains "YV: clean はステムボタン3の種別なし" "$OUT_A" "ウェアラブルのステムボタン3の種別 (STEM_3_TYPE) は設定されていません"
expect_contains "YV: rooted はステムボタン3の種別を検出" "$OUT_B" "ウェアラブルのステムボタン3の種別 (STEM_3_TYPE) = 1"
expect_contains "YV: clean はステムボタン3のデータなし" "$OUT_A" "ウェアラブルのステムボタン3のデータ (STEM_3_DATA) は設定されていません"
expect_contains "YV: rooted はステムボタン3のデータを検出" "$OUT_B" "ウェアラブルのステムボタン3のデータ (STEM_3_DATA) = 1"
expect_contains "YV: clean はステムボタン3のデフォルトデータなし" "$OUT_A" "ウェアラブルのステムボタン3のデフォルトデータ (STEM_3_DEFAULT_DATA) は設定されていません"
expect_contains "YV: rooted はステムボタン3のデフォルトデータを検出" "$OUT_B" "ウェアラブルのステムボタン3のデフォルトデータ (STEM_3_DEFAULT_DATA) = 1"
'''
    if anchor not in t:
        print("ANCHOR NOT FOUND run_tests"); sys.exit(1)
    addition = anchor + '''
echo "== シナリオYW: ウェアラブルのサンライトブースト =="
expect_contains "YW: clean はサンライトブーストなし" "$OUT_A" "ウェアラブルのサンライトブースト (com.android.server.display.HBM_SETTING_KEY) は設定されていません"
expect_contains "YW: rooted はサンライトブーストを検出" "$OUT_B" "ウェアラブルのサンライトブースト (com.android.server.display.HBM_SETTING_KEY) = 1"
'''
    t = t.replace(anchor, addition, 1)
    write(p, t); changed.append(p); print(f"patched {p}")

p = "README.md"
t = read(p)
if "HBM_SETTING_KEY" in t:
    print(f"skip {p} (already)")
else:
    anchor = "ウェアラブルのステムボタン3のデフォルトデータ（STEM_3_DEFAULT_DATA）、"
    if anchor not in t:
        print("ANCHOR NOT FOUND README"); sys.exit(1)
    t = t.replace(anchor, anchor + "ウェアラブルのサンライトブースト（com.android.server.display.HBM_SETTING_KEY）、", 1)
    write(p, t); changed.append(p); print(f"patched {p}")

p = "CHANGELOG.md"
t = read(p)
if "HBM_SETTING_KEY" in t and "シナリオYW" in t:
    print(f"skip {p} (already)")
else:
    anchor = "## [Unreleased]\n\n"
    if anchor not in t:
        print("ANCHOR NOT FOUND CHANGELOG"); sys.exit(1)
    entry = "- セクション5（開発者向け設定）に1項目を追加：ウェアラブルのサンライトブースト (com.android.server.display.HBM_SETTING_KEY、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、13187〜13188行目、所属クラス Secure は7132行目開始）で実ファイル確認。@hideのみ・非Deprecatedで、Javadoc に「ウェアラブル端末のサンライトブースト（高輝度モード）の切り替え。有効な値は '0'（無効）または '1'（有効）」と明記されている。再評価の経緯：YNセッションの棚卸しでは本定数を「値定数／proprietary等」に分類して見送っていたが、EM_VALUE（YRで再評価して採用）と同型であり、追加で裏取りしたところ SettingsProvider 側（frameworks/base packages/SettingsProvider の SecureSettings バックアップ対象一覧と SecureSettingsValidators の BOOLEAN_VALIDATOR 登録。gh code search で 2027-01-02 に確認）がこの文字列自体を Secure の設定キーとして扱っているため実キーとして採用した。対照的に ACCESSIBILITY_SHORTCUT_TARGET_MAGNIFICATION_CONTROLLER は別設定の値リストへ入る「値」であるため引き続き対象外。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。値の有無パターン（未設定／値が保存されている）でチェックとして成立するため採用した。`settings get secure` で読み取る。モック＋シナリオYWで検証。\n\n"
    t = t.replace(anchor, anchor + entry, 1)
    write(p, t); changed.append(p); print(f"patched {p}")

print("changed:", changed)
