#!/usr/bin/env python3
"""rootdiag UM: active_unlock_on_face_acquire_info + backup_local_transport_parameters checks.
AOSP Settings.java (android-14.0.0_r1, fetched from aosp-mirror/platform_frameworks_base):
- ACTIVE_UNLOCK_ON_FACE_ACQUIRE_INFO = "active_unlock_on_face_acquire_info" lines 10346-10347 (multi-line decl, @hide, non-Deprecated, Settings.Secure)
- BACKUP_LOCAL_TRANSPORT_PARAMETERS = "backup_local_transport_parameters" lines 10867-10868 (multi-line decl, @Readable, @hide, non-Deprecated, Settings.Secure)
Both grep 0 in rootdiag.sh (verified 2026-12-29).
Value-present pattern. Inserted right after the UL block, before the
notification_sound anchor in section 5.
"""
import pathlib
root = pathlib.Path.home() / "rootdiag-work"
def sub(path, old, new, count=1):
    p=root/path; t=p.read_text(encoding="utf-8")
    assert old in t, f"anchor not found in {path}: {old[:80]!r}"
    p.write_text(t.replace(old,new,count), encoding="utf-8")

anchor='''  _notificationsound=$("$SETTINGS" get system notification_sound 2>/dev/null)'''
new_block='''  _aufaceacq=$("$SETTINGS" get secure active_unlock_on_face_acquire_info 2>/dev/null)
  case "$_aufaceacq" in
    ""|null)
      r_clear "アクティブアンロックの顔認証取得情報コード (active_unlock_on_face_acquire_info) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アクティブアンロックの顔認証取得情報コード (active_unlock_on_face_acquire_info) = ${_aufaceacq}（生体認証失敗として扱う顔認証の取得情報コードのパイプ区切りリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _backuplocal=$("$SETTINGS" get secure backup_local_transport_parameters 2>/dev/null)
  case "$_backuplocal" in
    ""|null)
      r_clear "バックアップローカルトランスポートのパラメータ (backup_local_transport_parameters) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バックアップローカルトランスポートのパラメータ (backup_local_transport_parameters) = ${_backuplocal}（ローカルバックアップトランスポート向けのパラメータ文字列が保存されています）" "CAT_DEV"
      ;;
  esac

'''+anchor
if "get secure active_unlock_on_face_acquire_info " not in (root/"rootdiag.sh").read_text(encoding="utf-8"):
    sub("rootdiag.sh", anchor, new_block)

mock = (root/"tests/mockbin/settings").read_text(encoding="utf-8")
if '\n        active_unlock_on_face_acquire_info) echo' not in mock:
    sub("tests/mockbin/settings",
        '        active_unlock_on_face_errors) echo "1|4|5" ;;\n',
        '        active_unlock_on_face_errors) echo "1|4|5" ;;\n        active_unlock_on_face_acquire_info) echo "1|4|5" ;;\n        backup_local_transport_parameters) echo "fake_encryption_flag=true" ;;\n')

tp=root/"tests/run_tests.sh"
if "シナリオUM" not in tp.read_text(encoding="utf-8"):
    last='expect_contains "UL: rooted はアクティブアンロックの顔認証エラーコードを検出" "$OUT_B" "アクティブアンロックの顔認証エラーコード (active_unlock_on_face_errors) = 1|4|5"\n'
    block=last+'''
echo "== シナリオUM: アクティブアンロックの顔認証取得情報コードとバックアップローカルトランスポートのパラメータ =="
expect_contains "UM: clean はアクティブアンロックの顔認証取得情報コードなし" "$OUT_A" "アクティブアンロックの顔認証取得情報コード (active_unlock_on_face_acquire_info) は設定されていません"
expect_contains "UM: rooted はアクティブアンロックの顔認証取得情報コードを検出" "$OUT_B" "アクティブアンロックの顔認証取得情報コード (active_unlock_on_face_acquire_info) = 1|4|5"
expect_contains "UM: clean はバックアップローカルトランスポートのパラメータなし" "$OUT_A" "バックアップローカルトランスポートのパラメータ (backup_local_transport_parameters) は設定されていません"
expect_contains "UM: rooted はバックアップローカルトランスポートのパラメータを検出" "$OUT_B" "バックアップローカルトランスポートのパラメータ (backup_local_transport_parameters) = fake_encryption_flag=true"
'''
    sub("tests/run_tests.sh", last, block)

p=root/"README.md"; t=p.read_text(encoding="utf-8")
if "アクティブアンロックの顔認証取得情報コード（active_unlock_on_face_acquire_info）" not in t:
    a="アクティブアンロックの顔認証エラーコード（active_unlock_on_face_errors）"
    assert a in t; i=t.find(a)+len(a)
    p.write_text(t[:i]+"、アクティブアンロックの顔認証取得情報コード（active_unlock_on_face_acquire_info）、バックアップローカルトランスポートのパラメータ（backup_local_transport_parameters）"+t[i:], encoding="utf-8")

p=root/"CHANGELOG.md"; t=p.read_text(encoding="utf-8")
if "active_unlock_on_face_acquire_info" not in t.split("## [Unreleased]")[1].split("## [")[0]:
    m="## [Unreleased]\n"
    e=m+"\n- セクション5（開発者向け設定）に2項目を追加：アクティブアンロックの顔認証取得情報コード (active_unlock_on_face_acquire_info、Settings.Secure) とバックアップローカルトランスポートのパラメータ (backup_local_transport_parameters、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、10346〜10347行目／10867〜10868行目）で実ファイル確認し、いずれも複数行定義・@hide・非Deprecated、既存カバーなしを grep 0件で確認。active_unlock_on_face_acquire_info は生体認証失敗として扱う顔認証の取得情報コードのパイプ区切りリスト、backup_local_transport_parameters はローカルバックアップトランスポート向けのパラメータ文字列で、いずれも値の有無パターンで実装し、モック＋シナリオUMで検証（シナリオULの続き）。\n"
    p.write_text(t.replace(m,e,1), encoding="utf-8")
print("rootdiag patch UM OK")
