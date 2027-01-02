#!/bin/sh
# rootdiag - root環境の診断ツール（銀行アプリ等が止まる原因の切り分け用）
#
# Android端末上で動く POSIX シェルスクリプト。
# Termux または adb shell から実行する。
#
# 【診断専用】このツールは読み取り専用のチェックだけを行う。
# 検知の回避・隠蔽は一切しない。あくまで「端末の何が見えているか」を
# 確認し、どの種類のチェックで引っかかりやすいかを切り分けるための道具。
#
# 使い方:
#   sh rootdiag.sh           画面に結果を表示
#   sh rootdiag.sh --save    結果をテキストファイルにも保存
#   sh rootdiag.sh --save result.txt   保存先を指定
#   sh rootdiag.sh --json    結果を JSON ファイルにも保存（機械可読形式）
#   sh rootdiag.sh --json result.json  保存先を指定
#   sh rootdiag.sh --diff old.json new.json
#                            2つの JSON レポートを比べて変化だけを表示
#                            （変化なし=終了コード0／変化あり=1／エラー=2）
#
# root が無い環境でも動く。取れない項目は「未確認」と表示して続行する。
#
# Version: 1.2.0
# License: MIT

# shellcheck disable=SC2034,SC2154
# 理由: カテゴリ変数 CAT_* と _cur は cat_update() の中で eval による間接参照・
# 代入を行うため、静的解析では「未使用」「未代入」に見える（誤検出）。
# 実挙動には影響しないため、コードは変更せずこの2件のみ無効化する。
VERSION="1.2.0"

# ---------------------------------------------------------------------------
# 引数処理
# ---------------------------------------------------------------------------

SAVE_FILE=""
JSON_FILE=""
DIFF_OLD=""
DIFF_NEW=""

usage() {
  printf '%s\n' "使い方: sh rootdiag.sh [--save [保存先ファイル]] [--json [保存先ファイル]]"
  printf '%s\n' "使い方: sh rootdiag.sh --diff 旧.json 新.json"
  printf '%s\n' "  --save            結果をテキストファイルにも保存する"
  printf '%s\n' "  --json            結果を JSON ファイルにも保存する（機械可読形式）"
  printf '%s\n' "  --diff            2つの JSON レポートを比べて変化だけを表示する"
  printf '%s\n' "  -h, --help        この使い方を表示する"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --save)
      SAVE_FILE="__auto__"
      if [ $# -ge 2 ]; then
        case "$2" in
          -*) : ;;
          *) SAVE_FILE="$2"; shift ;;
        esac
      fi
      ;;
    --json)
      JSON_FILE="__auto__"
      if [ $# -ge 2 ]; then
        case "$2" in
          -*) : ;;
          *) JSON_FILE="$2"; shift ;;
        esac
      fi
      ;;
    --diff)
      if [ $# -lt 3 ]; then
        printf '%s\n' "--diff には比較する2つの JSON ファイルが必要です" >&2
        usage >&2
        exit 2
      fi
      DIFF_OLD="$2"
      DIFF_NEW="$3"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf '不明なオプションです: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

# ---------------------------------------------------------------------------
# --diff モード: 2つの JSON レポート（--json の出力）を比べて変化だけ出す
# ---------------------------------------------------------------------------
# 前提は rootdiag.sh 自身が出した JSON 同士の比較。checks は message を
# キーに突き合わせるため、値を含むメッセージ（例: プロパティ値）が変わると
# 「消えた＋新しく出た」のペアとして出る（単純比較という割り切り）。
# 終了コード: 変化なし=0／変化あり=1／ファイルが読めない等=2

if [ -n "$DIFF_OLD" ]; then
  for _f in "$DIFF_OLD" "$DIFF_NEW"; do
    if [ ! -r "$_f" ]; then
      printf '読み込めません: %s\n' "$_f" >&2
      exit 2
    fi
    if ! grep -q '"tool": "rootdiag"' "$_f" 2>/dev/null; then
      printf 'rootdiag の JSON レポートではないようです: %s\n' "$_f" >&2
      exit 2
    fi
  done
  awk '
    function jp(s) {
      if (s == "hit") return "検出あり"
      if (s == "clear") return "なし"
      if (s == "unknown") return "未確認"
      if (s == "info") return "情報"
      return s
    }
    function catlabel(k) {
      if (k == "su") return "suバイナリ系"
      if (k == "root_manager") return "ルート管理アプリ系"
      if (k == "boot") return "ブート状態（Verified Boot）系"
      if (k == "build") return "ビルド属性系"
      if (k == "selinux") return "SELinux系"
      if (k == "system") return "システム改変系"
      if (k == "developer") return "開発者向け設定系"
      if (k == "custom_rom") return "カスタムROM系"
      if (k == "instrumentation") return "動的インストルメンテーション系"
      if (k == "play_integrity") return "Play Integrity / SafetyNet系"
      return k
    }
    function getnum(line, key,   pat) {
      pat = "\"" key "\": [0-9]+"
      if (match(line, pat)) {
        return substr(line, RSTART + length(key) + 4, RLENGTH - length(key) - 4) + 0
      }
      return -1
    }
    FNR == NR { side = 1 }
    FNR != NR { side = 2 }
    {
      line = $0
      if (match(line, /"generated_at": "[^"]*"/)) {
        v = substr(line, RSTART + 17, RLENGTH - 18)
        if (side == 1) gen_old = v; else gen_new = v
      }
      if (match(line, /"model": "[^"]*"/)) {
        v = substr(line, RSTART + 10, RLENGTH - 11)
        if (side == 1) mod_old = v; else mod_new = v
      }
      if (index(line, "\"counts\":") > 0) {
        if (side == 1) {
          co["hit"] = getnum(line, "hit"); co["clear"] = getnum(line, "clear")
          co["unknown"] = getnum(line, "unknown"); co["info"] = getnum(line, "info")
        } else {
          cn["hit"] = getnum(line, "hit"); cn["clear"] = getnum(line, "clear")
          cn["unknown"] = getnum(line, "unknown"); cn["info"] = getnum(line, "info")
        }
      }
      # カテゴリ行: "su": "hit" のような行（checks 行は {"status": で始まるため除外）
      if (index(line, "{\"status\":") == 0 && match(line, /"[a-z_]+": "(hit|clear|unknown)"/)) {
        k = substr(line, RSTART + 1, RLENGTH - 1)
        q = index(k, "\"")
        key = substr(k, 1, q - 1)
        val = substr(k, q + 4, length(k) - q - 4)
        if (key == "su" || key == "root_manager" || key == "boot" || key == "build" || key == "selinux" || key == "system" || key == "developer" || key == "custom_rom" || key == "instrumentation" || key == "play_integrity") {
          if (side == 1) cato[key] = val; else catn[key] = val
        }
      }
      # checks 行: {"status": "...", "message": "..."}
      i = index(line, "\"status\": \"")
      if (i > 0) {
        rest = substr(line, i + 11)
        q = index(rest, "\"")
        st = substr(rest, 1, q - 1)
        j = index(rest, "\"message\": \"")
        if (j > 0) {
          msg = substr(rest, j + 12)
          sub(/"\},?$/, "", msg)
          if (side == 1) {
            if (!(msg in so)) { no++; ord_o[no] = msg }
            so[msg] = st
          } else {
            if (!(msg in sn)) { nn++; ord_n[nn] = msg }
            sn[msg] = st
          }
        }
      }
    }
    END {
      changes = 0
      printf "=== レポート比較 ===\n"
      printf "旧: %s（%s, %s）\n", FILENAME_OLD, gen_old, mod_old
      printf "新: %s（%s, %s）\n", FILENAME_NEW, gen_new, mod_new
      printf "\n"
      # カテゴリ
      ncat = split("su root_manager boot build selinux system developer custom_rom instrumentation play_integrity", cats, " ")
      cat_changes = 0
      out = ""
      for (c = 1; c <= ncat; c++) {
        k = cats[c]
        if ((k in cato) || (k in catn)) {
          if (cato[k] != catn[k]) {
            out = out sprintf("  - %s: 【%s】→【%s】\n", catlabel(k), jp(cato[k]), jp(catn[k]))
            cat_changes++
          }
        }
      }
      if (cat_changes > 0) {
        printf "■ カテゴリの変化\n%s\n", out
        changes += cat_changes
      }
      # 件数
      cnt_out = ""
      split("hit clear unknown info", cks, " ")
      for (c = 1; c <= 4; c++) {
        k = cks[c]
        if (co[k] != cn[k]) {
          d = cn[k] - co[k]
          cnt_out = cnt_out sprintf("  - %s: %d → %d（%+d）\n", jp(k), co[k], cn[k], d)
        }
      }
      if (cnt_out != "") {
        printf "■ 件数の変化\n%s\n", cnt_out
      }
      # 変化したチェック
      ch_out = ""; nch = 0
      for (r = 1; r <= no; r++) {
        m = ord_o[r]
        if ((m in sn) && sn[m] != so[m]) {
          ch_out = ch_out sprintf("  - [%s → %s] %s\n", jp(so[m]), jp(sn[m]), m)
          nch++
        }
      }
      if (nch > 0) { printf "■ 変化したチェック\n%s\n", ch_out; changes += nch }
      # 新しく出たチェック
      ad_out = ""; nad = 0
      for (r = 1; r <= nn; r++) {
        m = ord_n[r]
        if (!(m in so)) {
          ad_out = ad_out sprintf("  - [%s] %s\n", jp(sn[m]), m)
          nad++
        }
      }
      if (nad > 0) { printf "■ 新しく出たチェック\n%s\n", ad_out; changes += nad }
      # 消えたチェック
      rm_out = ""; nrm = 0
      for (r = 1; r <= no; r++) {
        m = ord_o[r]
        if (!(m in sn)) {
          rm_out = rm_out sprintf("  - [%s] %s\n", jp(so[m]), m)
          nrm++
        }
      }
      if (nrm > 0) { printf "■ 消えたチェック\n%s\n", rm_out; changes += nrm }
      if (changes == 0 && cnt_out == "") {
        printf "変化はありませんでした\n"
        exit 0
      }
      printf "まとめ: 変化 %d 件（カテゴリ %d 件／チェック %d 件）\n", changes, cat_changes, nch + nad + nrm
      exit 1
    }
  ' FILENAME_OLD="$DIFF_OLD" FILENAME_NEW="$DIFF_NEW" "$DIFF_OLD" "$DIFF_NEW"
  exit $?
fi

if [ "$SAVE_FILE" = "__auto__" ]; then
  _ts=$(date '+%Y%m%d_%H%M%S' 2>/dev/null)
  if [ -n "$_ts" ]; then
    SAVE_FILE="rootdiag_${_ts}.txt"
  else
    SAVE_FILE="rootdiag_result.txt"
  fi
fi

if [ -n "$SAVE_FILE" ]; then
  if ! : > "$SAVE_FILE" 2>/dev/null; then
    printf '警告: %s に書き込めないため、保存なしで続行します\n' "$SAVE_FILE" >&2
    SAVE_FILE=""
  fi
fi

if [ "$JSON_FILE" = "__auto__" ]; then
  _ts=$(date '+%Y%m%d_%H%M%S' 2>/dev/null)
  if [ -n "$_ts" ]; then
    JSON_FILE="rootdiag_${_ts}.json"
  else
    JSON_FILE="rootdiag_result.json"
  fi
fi

if [ -n "$JSON_FILE" ]; then
  if ! : > "$JSON_FILE" 2>/dev/null; then
    printf '警告: %s に書き込めないため、JSON保存なしで続行します\n' "$JSON_FILE" >&2
    JSON_FILE=""
  fi
fi

# ---------------------------------------------------------------------------
# 出力ヘルパー
# ---------------------------------------------------------------------------

# p "text" : 画面に出し、--save 時はファイルにも追記する
p() {
  printf '%s\n' "$1"
  if [ -n "$SAVE_FILE" ]; then
    printf '%s\n' "$1" >> "$SAVE_FILE" 2>/dev/null
  fi
}

# ---------------------------------------------------------------------------
# JSON 出力ヘルパー（--json 用）
# ---------------------------------------------------------------------------

# json_escape "text" : JSON 文字列として安全な形にエスケープして出す
# （バックスラッシュとダブルクォートをエスケープし、改行は空白に置換する）
# sed / tr には頼らない：最小環境（モックの minbin 相当）では両方とも無く、
# その場合に JSON の message が全て空になる実測済みのバグがあったため、
# シェルの組み込み機能だけで1文字ずつ処理する。マルチバイト文字は
# バイト列のまま素通しされるので壊れない（\ と " は UTF-8 の
# 後続バイトには現れない）。
json_escape() {
  _je_s=$1
  _je_out=""
  while [ -n "$_je_s" ]; do
    _je_c=${_je_s%"${_je_s#?}"}
    _je_s=${_je_s#?}
    case "$_je_c" in
      \\) _je_out="${_je_out}\\\\" ;;
      '"') _je_out="${_je_out}\\\"" ;;
      "
") _je_out="${_je_out} " ;;
      *) _je_out="${_je_out}${_je_c}" ;;
    esac
  done
  printf '%s' "$_je_out"
}

# JSON の checks 配列（{"status": ..., "message": ...} の列）。r_* が追記する
JSON_CHECKS=""

# json_add_check status "message" : checks 配列に1件追加する
json_add_check() {
  _je=$(json_escape "$2")
  _entry="{\"status\": \"${1}\", \"message\": \"${_je}\"}"
  if [ -n "$JSON_CHECKS" ]; then
    JSON_CHECKS="${JSON_CHECKS},
    ${_entry}"
  else
    JSON_CHECKS="    ${_entry}"
  fi
}

# ---------------------------------------------------------------------------
# 集計とカテゴリ状態
# ---------------------------------------------------------------------------

N_HIT=0
N_CLEAR=0
N_UNKNOWN=0
N_INFO=0

# カテゴリ: hit / clear / unknown（初期値は unknown、clear は格上げのみ、hit が最優先）
CAT_SU="unknown"        # suバイナリ系
CAT_MGR="unknown"       # ルート管理アプリ系
CAT_BOOT="unknown"      # ブート状態（Verified Boot）系
CAT_BUILD="unknown"     # ビルド属性系
CAT_SELINUX="unknown"   # SELinux系
CAT_SYSTEM="unknown"    # システム改変系
CAT_DEV="unknown"       # 開発者向け設定系
CAT_ROM="unknown"       # カスタムROM系
CAT_INSTRUMENTATION="unknown" # 動的インストルメンテーション系

cat_update() {
  # $1=カテゴリ変数名 $2=hit/clear/unknown
  eval "_cur=\$$1"
  case "$2" in
    hit)
      eval "$1=hit"
      ;;
    clear)
      if [ "$_cur" = "unknown" ]; then
        eval "$1=clear"
      fi
      ;;
    *)
      : ;;
  esac
}

r_hit() {
  N_HIT=$((N_HIT + 1))
  p "[検出あり] $1"
  json_add_check "hit" "$1"
  if [ -n "$2" ]; then cat_update "$2" hit; fi
}

r_clear() {
  N_CLEAR=$((N_CLEAR + 1))
  p "[なし]     $1"
  json_add_check "clear" "$1"
  if [ -n "$2" ]; then cat_update "$2" clear; fi
}

r_unknown() {
  N_UNKNOWN=$((N_UNKNOWN + 1))
  p "[未確認]   $1"
  json_add_check "unknown" "$1"
  # 未確認はカテゴリ状態を変えない（判定できなかっただけ）
}

r_info() {
  N_INFO=$((N_INFO + 1))
  p "[情報]     $1"
  json_add_check "info" "$1"
}

# ---------------------------------------------------------------------------
# 環境ヘルパー
# ---------------------------------------------------------------------------

# find_cmd name : PATH -> /system/bin -> /system/xbin の順に探し、パスを出す（なければ空）
find_cmd() {
  if command -v "$1" >/dev/null 2>&1; then
    command -v "$1"
  elif [ -x "/system/bin/$1" ]; then
    printf '%s\n' "/system/bin/$1"
  elif [ -x "/system/xbin/$1" ]; then
    printf '%s\n' "/system/xbin/$1"
  else
    printf '%s\n' ""
  fi
}

# path_state path : exists / missing / denied のいずれかを出す
path_state() {
  if [ -e "$1" ]; then
    printf '%s\n' "exists"
    return
  fi
  _err=$(ls -d "$1" 2>&1 >/dev/null)
  case "$_err" in
    *[Pp]ermission*)
      printf '%s\n' "denied"
      ;;
    *)
      printf '%s\n' "missing"
      ;;
  esac
}

GETPROP=$(find_cmd getprop)
GETENFORCE=$(find_cmd getenforce)
SETTINGS=$(find_cmd settings)
PM=$(find_cmd pm)

# prop name : プロパティ値を出す（getprop が無ければ空）
prop() {
  if [ -n "$GETPROP" ]; then
    "$GETPROP" "$1" 2>/dev/null
  else
    printf '%s\n' ""
  fi
}

# ---------------------------------------------------------------------------
# ヘッダー
# ---------------------------------------------------------------------------

_now=$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)

p "================================================================"
p " rootdiag v${VERSION} - root環境 診断レポート（読み取り専用）"
if [ -n "$_now" ]; then
  p " 実行日時: $_now"
fi
p "================================================================"
p ""

p "■ 端末情報"
_maker=$(prop ro.product.manufacturer)
_model=$(prop ro.product.model)
_rel=$(prop ro.build.version.release)
_bid=$(prop ro.build.id)
if [ -n "${_maker}${_model}${_rel}${_bid}" ]; then
  if [ -n "$_model" ]; then r_info "機種: ${_maker} ${_model}"; fi
  if [ -n "$_rel" ]; then r_info "Android バージョン: ${_rel}"; fi
  if [ -n "$_bid" ]; then r_info "ビルドID: ${_bid}"; fi
else
  r_unknown "端末情報: getprop が使えないため取得できませんでした"
fi
p ""

# ---------------------------------------------------------------------------
# 1. su バイナリ
# ---------------------------------------------------------------------------

p "■ 1. su バイナリの存在"

SU_PATHS="/system/bin/su /system/xbin/su /sbin/su /su/bin/su /data/local/su /data/local/bin/su /data/local/xbin/su /system/sd/xbin/su /system/bin/failsafe/su /vendor/bin/su /system/sbin/su"
_su_found=""
_su_denied=0

for _path in $SU_PATHS; do
  _st=$(path_state "$_path")
  case "$_st" in
    exists) _su_found="${_su_found} ${_path}" ;;
    denied) _su_denied=1 ;;
  esac
done

_su_in_path=$(command -v su 2>/dev/null)
if [ -n "$_su_in_path" ]; then
  case " ${_su_found} " in
    *" ${_su_in_path} "*) : ;;
    *) _su_found="${_su_found} ${_su_in_path}(PATH)" ;;
  esac
fi

if [ -n "$_su_found" ]; then
  r_hit "su バイナリ:${_su_found}" "CAT_SU"
elif [ "$_su_denied" = "1" ]; then
  r_unknown "su バイナリ: 権限不足で確認できない場所がありました"
else
  r_clear "su バイナリ: 主要な配置場所には見つかりませんでした" "CAT_SU"
fi
p ""

# ---------------------------------------------------------------------------
# 2. ルート管理アプリ / 関連パッケージ・痕跡
# ---------------------------------------------------------------------------

p "■ 2. ルート管理アプリ・関連ツール"

KNOWN_PKGS="com.topjohnwu.magisk|Magisk io.github.vvb2060.magisk|Magisk Alpha me.weishu.kernelsu|KernelSU me.bmax.apatch|APatch eu.chainfire.supersu|SuperSU com.noshufou.android.su|Superuser com.koushikdutta.superuser|Superuser(Koushik) com.kingroot.kinguser|KingRoot org.lsposed.manager|LSPosed de.robv.android.xposed.installer|Xposed Installer"
_mgr_found=""
_pm_ok=1

if [ -n "$PM" ]; then
  _pkg_list=$("$PM" list packages 2>/dev/null)
  if [ -n "$_pkg_list" ]; then
    for _pair in $KNOWN_PKGS; do
      _pkg=${_pair%%|*}
      _label=${_pair#*|}
      for _installed in $_pkg_list; do
        if [ "$_installed" = "package:${_pkg}" ]; then
          _mgr_found="${_mgr_found} ${_label}(${_pkg})"
        fi
      done
    done
  else
    _pm_ok=0
  fi
else
  _pm_ok=0
fi

# コマンドとしての痕跡（PATH 上の magisk / ksud / apd）
for _cmd in magisk ksud apd; do
  _cp=$(command -v "$_cmd" 2>/dev/null)
  if [ -n "$_cp" ]; then
    _mgr_found="${_mgr_found} ${_cmd}コマンド(${_cp})"
  fi
done

# パスとしての痕跡
MGR_PATHS="/data/adb/magisk /data/adb/modules /data/adb/ksu /data/adb/ap /data/adb/lspd /sbin/.magisk /data/data/com.topjohnwu.magisk"
_mgr_denied=0
for _path in $MGR_PATHS; do
  _st=$(path_state "$_path")
  case "$_st" in
    exists) _mgr_found="${_mgr_found} ${_path}" ;;
    denied) _mgr_denied=1 ;;
  esac
done

# モジュール名としての痕跡（Zygisk / LSPosed 系。読み取り専用の名前照合のみ）
# テスト用に ROOTDIAG_MODULES_DIR でモジュール置き場を差し替え可能
MODULES_DIR=${ROOTDIAG_MODULES_DIR:-/data/adb/modules}
_integrity_spoofing=0
if [ -d "$MODULES_DIR" ]; then
  for _mod in "$MODULES_DIR"/*; do
    [ -d "$_mod" ] || continue
    _mod_name=${_mod##*/}
    # 大小文字の吸収は tr に頼らずシェルの文字クラスで行う
    # （最小環境では tr が無いことがモックテストで判明したため）
    case "$_mod_name" in
      *[zZ][yY][gG][iI][sS][kK]*|*[lL][sS][pP][oO][sS][eE][dD]*|*[rR][iI][rR][uU]*)
        _mgr_found="${_mgr_found} Zygisk/LSPosed系モジュール(${_mod_name})"
        ;;
    esac
    case "$_mod_name" in
      [pP][lL][aA][yY][iI][nN][tT][eE][gG][rR][iI][tT][yY][fF][iI][xX]|[tT][rR][iI][cC][kK][yY]_[sS][tT][oO][rR][eE]|[sS][aA][fF][eE][tT][yY][nN][eE][tT]-[fF][iI][xX]|[mM][aA][gG][iI][sS][kK][hH][iI][dD][eE][pP][rR][oO][pP][sS][cC][oO][nN][fF])
        _mgr_found="${_mgr_found} integrity spoofing module(${_mod_name})"
        _integrity_spoofing=1
        ;;
    esac
  done
fi

if [ -n "$_mgr_found" ]; then
  r_hit "ルート管理系の痕跡:${_mgr_found}" "CAT_MGR"
elif [ "$_pm_ok" = "0" ]; then
  r_unknown "パッケージ一覧: pm コマンドが使えないため確認できませんでした"
elif [ "$_mgr_denied" = "1" ]; then
  r_unknown "ルート管理系の痕跡: パッケージは見つかりませんでしたが、権限不足で確認できない場所がありました"
else
  r_clear "ルート管理系の痕跡: 既知のパッケージ・配置場所には見つかりませんでした" "CAT_MGR"
fi
if [ "$_integrity_spoofing" = "1" ]; then
  r_info "note: integrity spoofing module present — verdicts in later sections may be masked"
fi
TRICKY_STORE_DIR=${ROOTDIAG_TRICKY_STORE_DIR:-/data/adb/tricky_store}
if [ -d "$TRICKY_STORE_DIR" ]; then
  r_info "Tricky Store data directory: ${TRICKY_STORE_DIR}"
fi
p ""

# ---------------------------------------------------------------------------
# 3. 主要プロパティ
# ---------------------------------------------------------------------------

p "■ 3. 主要プロパティ（getprop）"

if [ -z "$GETPROP" ]; then
  r_unknown "プロパティ: getprop が使えないため、このセクションは確認できませんでした"
else
  # --- ブート状態系 ---
  _vbs=$(prop ro.boot.verifiedbootstate)
  case "$_vbs" in
    green)
      r_clear "ro.boot.verifiedbootstate = green（検証OK・ロック状態）" "CAT_BOOT"
      ;;
    orange|yellow|red)
      r_hit "ro.boot.verifiedbootstate = ${_vbs}（ブートローダーのアンロック等を示す値です）" "CAT_BOOT"
      ;;
    "")
      r_unknown "ro.boot.verifiedbootstate: 値が取得できませんでした"
      ;;
    *)
      r_info "ro.boot.verifiedbootstate = ${_vbs}"
      ;;
  esac

  _vbmeta=$(prop ro.boot.vbmeta.device_state)
  case "$_vbmeta" in
    locked)
      r_clear "ro.boot.vbmeta.device_state = locked" "CAT_BOOT"
      ;;
    unlocked)
      r_hit "ro.boot.vbmeta.device_state = unlocked" "CAT_BOOT"
      ;;
    "")
      r_unknown "ro.boot.vbmeta.device_state: 値が取得できませんでした"
      ;;
    *)
      r_info "ro.boot.vbmeta.device_state = ${_vbmeta}"
      ;;
  esac

  _flash=$(prop ro.boot.flash.locked)
  case "$_flash" in
    1)
      r_clear "ro.boot.flash.locked = 1（ロックされています）" "CAT_BOOT"
      ;;
    0)
      r_hit "ro.boot.flash.locked = 0（アンロックされています）" "CAT_BOOT"
      ;;
    "")
      r_unknown "ro.boot.flash.locked: 値が取得できませんでした"
      ;;
    *)
      r_info "ro.boot.flash.locked = ${_flash}"
      ;;
  esac

  # --- ブート整合性の材料（vbmeta / verity） ---
  _vdigest=$(prop ro.boot.vbmeta.digest)
  if [ -n "$_vdigest" ]; then
    r_info "ro.boot.vbmeta.digest = ${_vdigest}（vbmeta のダイジェスト。端末側では照合先がないため参考情報です）"
  else
    r_unknown "ro.boot.vbmeta.digest: 値が取得できませんでした"
  fi

  _vhalg=$(prop ro.boot.vbmeta.hash_alg)
  if [ -n "$_vhalg" ]; then
    r_info "ro.boot.vbmeta.hash_alg = ${_vhalg}"
  else
    r_unknown "ro.boot.vbmeta.hash_alg: 値が取得できませんでした"
  fi

  _verity=$(prop ro.boot.veritymode)
  case "$_verity" in
    enforcing)
      r_clear "ro.boot.veritymode = enforcing（dm-verity が有効です）" "CAT_BOOT"
      ;;
    disabled)
      r_hit "ro.boot.veritymode = disabled（dm-verity が無効化されています）" "CAT_BOOT"
      ;;
    "")
      r_unknown "ro.boot.veritymode: 値が取得できませんでした"
      ;;
    *)
      r_info "ro.boot.veritymode = ${_verity}"
      ;;
  esac

  # --- ビルド属性系 ---
  _dbg=$(prop ro.debuggable)
  case "$_dbg" in
    1)
      r_hit "ro.debuggable = 1（デバッグ可能なビルドです）" "CAT_BUILD"
      ;;
    0)
      r_clear "ro.debuggable = 0" "CAT_BUILD"
      ;;
    "")
      r_unknown "ro.debuggable: 値が取得できませんでした"
      ;;
    *)
      r_info "ro.debuggable = ${_dbg}"
      ;;
  esac

  _tags=$(prop ro.build.tags)
  case "$_tags" in
    *test-keys*)
      r_hit "ro.build.tags = ${_tags}（test-keys で署名されたビルドです）" "CAT_BUILD"
      ;;
    *release-keys*)
      r_clear "ro.build.tags = ${_tags}" "CAT_BUILD"
      ;;
    "")
      r_unknown "ro.build.tags: 値が取得できませんでした"
      ;;
    *)
      r_info "ro.build.tags = ${_tags}"
      ;;
  esac

  _btype=$(prop ro.build.type)
  case "$_btype" in
    user)
      r_clear "ro.build.type = user" "CAT_BUILD"
      ;;
    userdebug|eng)
      r_hit "ro.build.type = ${_btype}（開発用ビルドです）" "CAT_BUILD"
      ;;
    "")
      r_unknown "ro.build.type: 値が取得できませんでした"
      ;;
    *)
      r_info "ro.build.type = ${_btype}"
      ;;
  esac

  _secure=$(prop ro.secure)
  case "$_secure" in
    1)
      r_clear "ro.secure = 1" "CAT_BUILD"
      ;;
    0)
      r_hit "ro.secure = 0" "CAT_BUILD"
      ;;
    "")
      r_unknown "ro.secure: 値が取得できませんでした"
      ;;
    *)
      r_info "ro.secure = ${_secure}"
      ;;
  esac

  # --- ADB系プロパティ ---
  _adbsec=$(prop ro.adb.secure)
  case "$_adbsec" in
    1)
      r_clear "ro.adb.secure = 1（adb認証が有効です）" "CAT_DEV"
      ;;
    0)
      r_hit "ro.adb.secure = 0（adb認証が無効です。認証なしで adb 接続できる状態です）" "CAT_DEV"
      ;;
    "")
      r_unknown "ro.adb.secure: 値が取得できませんでした"
      ;;
    *)
      r_info "ro.adb.secure = ${_adbsec}"
      ;;
  esac

  _adbtcp=$(prop service.adb.tcp.port)
  case "$_adbtcp" in
    "")
      r_clear "service.adb.tcp.port は設定されていません（TCP経由のadb待ち受けポートは指定されていません）" "CAT_DEV"
      ;;
    *[!0-9]*)
      r_info "service.adb.tcp.port = ${_adbtcp}"
      ;;
    *)
      if [ "$_adbtcp" -gt 0 ]; then
        r_hit "service.adb.tcp.port = ${_adbtcp}（TCP経由で adb が待ち受けるポートが指定されています）" "CAT_DEV"
      else
        r_info "service.adb.tcp.port = ${_adbtcp}"
      fi
      ;;
  esac

  _adbwatchdog=$(prop persist.adb.watchdog)
  case "$_adbwatchdog" in
    1)
      r_hit "persist.adb.watchdog = 1（adbウォッチドッグが有効化されています）" "CAT_DEV"
      ;;
    *)
      r_clear "persist.adb.watchdog は有効化されていません（adbウォッチドッグは有効化されていません）" "CAT_DEV"
      ;;
  esac

  _adbtlsenable=$(prop persist.adb.tls_server.enable)
  case "$_adbtlsenable" in
    1)
      r_hit "persist.adb.tls_server.enable = 1（Wi-Fi経由のadb TLSサーバーが有効化されています）" "CAT_DEV"
      ;;
    *)
      r_clear "persist.adb.tls_server.enable は有効化されていません（Wi-Fi経由のadb TLSサーバーは有効化されていません）" "CAT_DEV"
      ;;
  esac

  _adbtls=$(prop service.adb.tls.port)
  case "$_adbtls" in
    "")
      r_clear "service.adb.tls.port は設定されていません（Wi-Fi経由のadb TLS待ち受けポートは指定されていません）" "CAT_DEV"
      ;;
    *[!0-9]*)
      r_info "service.adb.tls.port = ${_adbtls}"
      ;;
    *)
      if [ "$_adbtls" -gt 0 ]; then
        r_hit "service.adb.tls.port = ${_adbtls}（Wi-Fi経由で adb が TLS 待ち受けるポートが指定されています）" "CAT_DEV"
      else
        r_info "service.adb.tls.port = ${_adbtls}"
      fi
      ;;
  esac

  _adbtcpp=$(prop persist.adb.tcp.port)
  case "$_adbtcpp" in
    "")
      r_clear "persist.adb.tcp.port は設定されていません（再起動後も残るTCP経由のadb待ち受けポートは指定されていません）" "CAT_DEV"
      ;;
    *[!0-9]*)
      r_info "persist.adb.tcp.port = ${_adbtcpp}"
      ;;
    *)
      if [ "$_adbtcpp" -gt 0 ]; then
        r_hit "persist.adb.tcp.port = ${_adbtcpp}（再起動後も残るTCP経由のadb待ち受けポートが指定されています）" "CAT_DEV"
      else
        r_info "persist.adb.tcp.port = ${_adbtcpp}"
      fi
      ;;
  esac

  _adbroot=$(prop service.adb.root)
  case "$_adbroot" in
    ""|"0")
      r_clear "service.adb.root は有効化されていません（adbのroot権限保持は要求されていません）" "CAT_DEV"
      ;;
    "1")
      r_hit "service.adb.root = 1（adbのroot権限保持が要求されています）" "CAT_DEV"
      ;;
    *)
      r_info "service.adb.root = ${_adbroot}"
      ;;
  esac

  _adblisten=$(prop service.adb.listen_addrs)
  case "$_adblisten" in
    "")
      r_clear "service.adb.listen_addrs は設定されていません（adbのカスタム待ち受けアドレスは指定されていません）" "CAT_DEV"
      ;;
    *)
      r_hit "service.adb.listen_addrs = ${_adblisten}（adbのカスタム待ち受けアドレスが指定されています）" "CAT_DEV"
      ;;
  esac

  _pusbconf=$(prop persist.sys.usb.config)
  case ",${_pusbconf}," in
    *",adb,"*)
      r_hit "persist.sys.usb.config = ${_pusbconf}（永続的なUSB設定に adb が含まれています）" "CAT_DEV"
      ;;
    *)
      r_clear "persist.sys.usb.config に adb は含まれていません（永続的なUSB経由のadbは有効化されていません）" "CAT_DEV"
      ;;
  esac

  _sysusbconf=$(prop sys.usb.config)
  case ",${_sysusbconf}," in
    *",adb,"*)
      r_hit "sys.usb.config = ${_sysusbconf}（現在のUSB設定に adb が含まれています）" "CAT_DEV"
      ;;
    *)
      r_clear "sys.usb.config に adb は含まれていません（現在のUSB設定で adb は有効化されていません）" "CAT_DEV"
      ;;
  esac

  _sysusbstate=$(prop sys.usb.state)
  case ",${_sysusbstate}," in
    *",adb,"*)
      r_hit "sys.usb.state = ${_sysusbstate}（実際に適用されているUSB状態に adb が含まれています）" "CAT_DEV"
      ;;
    *)
      r_clear "sys.usb.state に adb は含まれていません（実際に適用されているUSB状態で adb は有効化されていません）" "CAT_DEV"
      ;;
  esac

  # --- 情報表示のみ ---
  _fp=$(prop ro.build.fingerprint)
  if [ -n "$_fp" ]; then
    r_info "ro.build.fingerprint = ${_fp}"
  else
    r_unknown "ro.build.fingerprint: 値が取得できませんでした"
  fi

  _patch=$(prop ro.build.version.security_patch)
  if [ -n "$_patch" ]; then
    r_info "ro.build.version.security_patch = ${_patch}"
  else
    r_unknown "ro.build.version.security_patch: 値が取得できませんでした"
  fi
fi
p ""

# ---------------------------------------------------------------------------
# 4. SELinux
# ---------------------------------------------------------------------------

p "■ 4. SELinux の状態"

_se_state=""
if [ -n "$GETENFORCE" ]; then
  _se_state=$("$GETENFORCE" 2>/dev/null)
fi
if [ -z "$_se_state" ] && [ -r /sys/fs/selinux/enforce ]; then
  _enf=$(cat /sys/fs/selinux/enforce 2>/dev/null)
  case "$_enf" in
    1) _se_state="Enforcing" ;;
    0) _se_state="Permissive" ;;
  esac
fi

case "$_se_state" in
  Enforcing)
    r_clear "SELinux: Enforcing（強制モード）" "CAT_SELINUX"
    ;;
  Permissive)
    r_hit "SELinux: Permissive（許可モード。純正環境では通常この値になりません）" "CAT_SELINUX"
    ;;
  *)
    r_unknown "SELinux: 状態を取得できませんでした"
    ;;
esac
p ""

# ---------------------------------------------------------------------------
# 5. 開発者向け設定
# ---------------------------------------------------------------------------

p "■ 5. 開発者向け設定"

if [ -z "$SETTINGS" ]; then
  r_unknown "開発者向け設定: settings コマンドが使えないため確認できませんでした"
else
  _dsrmdur=$("$SETTINGS" get global dsrm_duration_millis 2>/dev/null)
  case "$_dsrmdur" in
    ""|null)
      r_clear "データストール回復のアクション時間 (dsrm_duration_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "データストール回復のアクション時間 (dsrm_duration_millis) = ${_dsrmdur}（データ通信の停滞回復（Data Stall Recovery）で各アクションにかける時間がミリ秒単位でカンマ区切りで保存されています）" "CAT_DEV"
      ;;
  esac

  _euiccfrt=$("$SETTINGS" get global euicc_factory_reset_timeout_millis 2>/dev/null)
  case "$_euiccfrt" in
    ""|null)
      r_clear "eUICC初期化のタイムアウト (euicc_factory_reset_timeout_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "eUICC初期化のタイムアウト (euicc_factory_reset_timeout_millis) = ${_euiccfrt}（eSIM（eUICC）の初期化を待つ時間がミリ秒単位で保存されています）" "CAT_DEV"
      ;;
  esac

  _euiccswitch=$("$SETTINGS" get global euicc_switch_slot_timeout_millis 2>/dev/null)
  case "$_euiccswitch" in
    ""|null)
      r_clear "eUICCスロット切替のタイムアウト (euicc_switch_slot_timeout_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "eUICCスロット切替のタイムアウト (euicc_switch_slot_timeout_millis) = ${_euiccswitch}（eSIM（eUICC）のスロット切替を待つ時間がミリ秒単位で保存されています）" "CAT_DEV"
      ;;
  esac

  _euiccremove=$("$SETTINGS" get global euicc_removing_invisible_profiles_timeout_millis 2>/dev/null)
  case "$_euiccremove" in
    ""|null)
      r_clear "eUICC不可視プロファイル削除のタイムアウト (euicc_removing_invisible_profiles_timeout_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "eUICC不可視プロファイル削除のタイムアウト (euicc_removing_invisible_profiles_timeout_millis) = ${_euiccremove}（eSIM（eUICC）の不可視プロファイル削除を待つ時間がミリ秒単位で保存されています）" "CAT_DEV"
      ;;
  esac

  _multislot=$("$SETTINGS" get global enable_multi_slot_timeout_millis 2>/dev/null)
  case "$_multislot" in
    ""|null)
      r_clear "マルチSIMスロット有効化のタイムアウト (enable_multi_slot_timeout_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マルチSIMスロット有効化のタイムアウト (enable_multi_slot_timeout_millis) = ${_multislot}（複数のSIMスロットを有効化するのを待つ時間がミリ秒単位で保存されています）" "CAT_DEV"
      ;;
  esac

  _dsrmact=$("$SETTINGS" get global dsrm_enabled_actions 2>/dev/null)
  case "$_dsrmact" in
    ""|null)
      r_clear "データストール回復の有効アクション一覧 (dsrm_enabled_actions) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "データストール回復の有効アクション一覧 (dsrm_enabled_actions) = ${_dsrmact}（データ通信の停滞回復（Data Stall Recovery）で有効なアクションの一覧がカンマ区切りで保存されています）" "CAT_DEV"
      ;;
  esac

  _mandbio=$("$SETTINGS" get secure mandatory_biometrics 2>/dev/null)
  case "$_mandbio" in
    ""|null)
      r_clear "生体認証の必須化 (mandatory_biometrics) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "生体認証の必須化 (mandatory_biometrics) = ${_mandbio}（生体認証が必須かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _aapmusb=$("$SETTINGS" get secure aapm_usb_data_protection 2>/dev/null)
  case "$_aapmusb" in
    ""|null)
      r_clear "高度な保護のUSBデータ保護 (aapm_usb_data_protection) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "高度な保護のUSBデータ保護 (aapm_usb_data_protection) = ${_aapmusb}（高度な保護機能（Advanced Protection）のUSBデータ保護が有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _keyrepeat=$("$SETTINGS" get secure key_repeat_enabled 2>/dev/null)
  case "$_keyrepeat" in
    ""|null)
      r_clear "物理キーボードのキーリピート (key_repeat_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "物理キーボードのキーリピート (key_repeat_enabled) = ${_keyrepeat}（物理キーボードのキーリピートが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _dualshade=$("$SETTINGS" get secure dual_shade 2>/dev/null)
  case "$_dualshade" in
    ""|null)
      r_clear "デュアルシェード (dual_shade) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デュアルシェード (dual_shade) = ${_dualshade}（通知とクイック設定を別パネルに分けるデュアルシェードが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _doubletapsleep=$("$SETTINGS" get secure double_tap_to_sleep 2>/dev/null)
  case "$_doubletapsleep" in
    ""|null)
      r_clear "ダブルタップでスリープ (double_tap_to_sleep) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ダブルタップでスリープ (double_tap_to_sleep) = ${_doubletapsleep}（ダブルタップで画面を消してスリープさせるかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _mouserevscroll=$("$SETTINGS" get system mouse_reverse_vertical_scrolling 2>/dev/null)
  case "$_mouserevscroll" in
    ""|null)
      r_clear "マウスの垂直スクロール反転 (mouse_reverse_vertical_scrolling) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マウスの垂直スクロール反転 (mouse_reverse_vertical_scrolling) = ${_mouserevscroll}（接続したマウスの垂直スクロール方向を反転させるかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _mouseswap=$("$SETTINGS" get system mouse_swap_primary_button 2>/dev/null)
  case "$_mouseswap" in
    ""|null)
      r_clear "マウスの主ボタン入れ替え (mouse_swap_primary_button) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マウスの主ボタン入れ替え (mouse_swap_primary_button) = ${_mouseswap}（接続したマウスの主ボタンを入れ替えるかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _pointerstroke=$("$SETTINGS" get system pointer_stroke_style 2>/dev/null)
  case "$_pointerstroke" in
    ""|null)
      r_clear "ポインターの輪郭スタイル (pointer_stroke_style) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ポインターの輪郭スタイル (pointer_stroke_style) = ${_pointerstroke}（ポインターの輪郭スタイルが保存されています）" "CAT_DEV"
      ;;
  esac

  _mousescrollaccel=$("$SETTINGS" get system mouse_scrolling_acceleration 2>/dev/null)
  case "$_mousescrollaccel" in
    ""|null)
      r_clear "マウスのスクロール加速 (mouse_scrolling_acceleration) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マウスのスクロール加速 (mouse_scrolling_acceleration) = ${_mousescrollaccel}（マウスのスクロール加速を使うかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _mousepointeraccel=$("$SETTINGS" get system mouse_pointer_acceleration_enabled 2>/dev/null)
  case "$_mousepointeraccel" in
    ""|null)
      r_clear "マウスポインターの加速 (mouse_pointer_acceleration_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マウスポインターの加速 (mouse_pointer_acceleration_enabled) = ${_mousepointeraccel}（マウスを速く動かすほどカーソルが加速するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _inputgainindex=$("$SETTINGS" get system input_gain_index_settings 2>/dev/null)
  case "$_inputgainindex" in
    ""|null)
      r_clear "入力ゲインインデックス設定 (input_gain_index_settings) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "入力ゲインインデックス設定 (input_gain_index_settings) = ${_inputgainindex}（入力デバイスごとの入力ゲインインデックスの対応付けが保存されています）" "CAT_DEV"
      ;;
  esac

  _debugenhancedcalling=$("$SETTINGS" get system debug.enable_enhanced_calling 2>/dev/null)
  case "$_debugenhancedcalling" in
    ""|null)
      r_clear "強化通話ブロックのデバッグ有効化 (debug.enable_enhanced_calling) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "強化通話ブロックのデバッグ有効化 (debug.enable_enhanced_calling) = ${_debugenhancedcalling}（Telecomの強化通話ブロック機能が有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _cvenabled=$("$SETTINGS" get system cv_enabled 2>/dev/null)
  case "$_cvenabled" in
    ""|null)
      r_clear "CVの有効化 (cv_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "CVの有効化 (cv_enabled) = ${_cvenabled}（CV（独自機能）を有効にするかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _cvdynamicenabled=$("$SETTINGS" get system cv_dynamic_enabled 2>/dev/null)
  case "$_cvdynamicenabled" in
    ""|null)
      r_clear "CVダイナミックモードの有効化 (cv_dynamic_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "CVダイナミックモードの有効化 (cv_dynamic_enabled) = ${_cvdynamicenabled}（CVダイナミックモードを有効にするかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _cvpreferredintensity=$("$SETTINGS" get system cv_preferred_intensity 2>/dev/null)
  case "$_cvpreferredintensity" in
    ""|null)
      r_clear "CVの推奨強度 (cv_preferred_intensity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "CVの推奨強度 (cv_preferred_intensity) = ${_cvpreferredintensity}（CVの推奨強度の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _mousescrollspeed=$("$SETTINGS" get system mouse_scrolling_speed 2>/dev/null)
  case "$_mousescrollspeed" in
    ""|null)
      r_clear "マウスのスクロール速度 (mouse_scrolling_speed) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マウスのスクロール速度 (mouse_scrolling_speed) = ${_mousescrollspeed}（マウスのスクロール速度が保存されています）" "CAT_DEV"
      ;;
  esac

  _touchpadviz=$("$SETTINGS" get system touchpad_visualizer 2>/dev/null)
  case "$_touchpadviz" in
    ""|null)
      r_clear "タッチパッド入力の可視化 (touchpad_visualizer) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチパッド入力の可視化 (touchpad_visualizer) = ${_touchpadviz}（タッチパッド入力を画面に可視化するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _touchpadsysgest=$("$SETTINGS" get system touchpad_system_gestures 2>/dev/null)
  case "$_touchpadsysgest" in
    ""|null)
      r_clear "タッチパッドのシステムジェスチャー (touchpad_system_gestures) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチパッドのシステムジェスチャー (touchpad_system_gestures) = ${_touchpadsysgest}（タッチパッドのシステムジェスチャーを使うかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _touchpad3fingertap=$("$SETTINGS" get system touchpad_three_finger_tap_customization 2>/dev/null)
  case "$_touchpad3fingertap" in
    ""|null)
      r_clear "タッチパッドの3本指タップカスタマイズ (touchpad_three_finger_tap_customization) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチパッドの3本指タップカスタマイズ (touchpad_three_finger_tap_customization) = ${_touchpad3fingertap}（タッチパッドの3本指タップをカスタマイズするかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _touchpadaccel=$("$SETTINGS" get system touchpad_acceleration_enabled 2>/dev/null)
  case "$_touchpadaccel" in
    ""|null)
      r_clear "タッチパッドの加速 (touchpad_acceleration_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチパッドの加速 (touchpad_acceleration_enabled) = ${_touchpadaccel}（タッチパッドのポインター加速を使うかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _preferredregion=$("$SETTINGS" get system preferred_region 2>/dev/null)
  case "$_preferredregion" in
    ""|null)
      r_clear "優先地域 (preferred_region) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "優先地域 (preferred_region) = ${_preferredregion}（地域設定で選んだ優先地域が保存されています）" "CAT_DEV"
      ;;
  esac

  _mirrorbuiltin=$("$SETTINGS" get secure mirror_built_in_display 2>/dev/null)
  case "$_mirrorbuiltin" in
    ""|null)
      r_clear "内蔵ディスプレイのミラーリング (mirror_built_in_display) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "内蔵ディスプレイのミラーリング (mirror_built_in_display) = ${_mirrorbuiltin}（内蔵ディスプレイを接続中の全ディスプレイへミラーリングするかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _screenoffudfps=$("$SETTINGS" get secure screen_off_udfps_enabled 2>/dev/null)
  case "$_screenoffudfps" in
    ""|null)
      r_clear "画面オフ時の指紋ロック解除 (screen_off_udfps_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面オフ時の指紋ロック解除 (screen_off_udfps_enabled) = ${_screenoffudfps}（画面オフ状態で画面内指紋センサーによるロック解除を使うかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _tznotifications=$("$SETTINGS" get global time_zone_notifications 2>/dev/null)
  case "$_tznotifications" in
    ""|null)
      r_clear "タイムゾーン変更通知 (time_zone_notifications) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タイムゾーン変更通知 (time_zone_notifications) = ${_tznotifications}（自動タイムゾーンでゾーンが変わった時に通知するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _autoclickcursorarea=$("$SETTINGS" get secure accessibility_autoclick_cursor_area_size 2>/dev/null)
  case "$_autoclickcursorarea" in
    ""|null)
      r_clear "自動クリックのカーソル領域サイズ (accessibility_autoclick_cursor_area_size) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動クリックのカーソル領域サイズ (accessibility_autoclick_cursor_area_size) = ${_autoclickcursorarea}（自動クリックのリング表示の半径が保存されています）" "CAT_DEV"
      ;;
  esac

  _autoclickpanelpos=$("$SETTINGS" get secure accessibility_autoclick_panel_position 2>/dev/null)
  case "$_autoclickpanelpos" in
    ""|null)
      r_clear "自動クリックパネルの位置 (accessibility_autoclick_panel_position) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動クリックパネルの位置 (accessibility_autoclick_panel_position) = ${_autoclickpanelpos}（自動クリックパネルの配置（gravity・座標・コーナー）が保存されています）" "CAT_DEV"
      ;;
  esac

  _fpkeyguard=$("$SETTINGS" get secure fingerprint_keyguard_enabled 2>/dev/null)
  case "$_fpkeyguard" in
    ""|null)
      r_clear "キーロック画面での指紋認証 (fingerprint_keyguard_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キーロック画面での指紋認証 (fingerprint_keyguard_enabled) = ${_fpkeyguard}（キーロック画面で指紋認証を使えるかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _facekeyguard=$("$SETTINGS" get secure face_keyguard_enabled 2>/dev/null)
  case "$_facekeyguard" in
    ""|null)
      r_clear "キーロック画面での顔認証 (face_keyguard_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キーロック画面での顔認証 (face_keyguard_enabled) = ${_facekeyguard}（キーロック画面で顔認証を使えるかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _fpapp=$("$SETTINGS" get secure fingerptint_app_enabled 2>/dev/null)
  case "$_fpapp" in
    ""|null)
      r_clear "アプリでの指紋認証 (fingerptint_app_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アプリでの指紋認証 (fingerptint_app_enabled) = ${_fpapp}（アプリで指紋認証を使えるかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _faceapp=$("$SETTINGS" get secure face_app_enabled 2>/dev/null)
  case "$_faceapp" in
    ""|null)
      r_clear "アプリでの顔認証 (face_app_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アプリでの顔認証 (face_app_enabled) = ${_faceapp}（アプリで顔認証を使えるかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _acignore=$("$SETTINGS" get secure accessibility_autoclick_ignore_minor_cursor_movement 2>/dev/null)
  case "$_acignore" in
    ""|null)
      r_clear "自動クリックの微小なカーソル移動の無視 (accessibility_autoclick_ignore_minor_cursor_movement) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動クリックの微小なカーソル移動の無視 (accessibility_autoclick_ignore_minor_cursor_movement) = ${_acignore}（自動クリックで微小なカーソル移動を無視するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _acrevert=$("$SETTINGS" get secure accessibility_autoclick_revert_to_left_click 2>/dev/null)
  case "$_acrevert" in
    ""|null)
      r_clear "自動クリックの左クリックへの復帰 (accessibility_autoclick_revert_to_left_click) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動クリックの左クリックへの復帰 (accessibility_autoclick_revert_to_left_click) = ${_acrevert}（自動クリックの種類が操作後に左クリックへ戻るかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _acwifi=$("$SETTINGS" get secure adaptive_connectivity_wifi_enabled 2>/dev/null)
  case "$_acwifi" in
    ""|null)
      r_clear "アダプティブ接続のWi-Fiスコアラー (adaptive_connectivity_wifi_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アダプティブ接続のWi-Fiスコアラー (adaptive_connectivity_wifi_enabled) = ${_acwifi}（アダプティブ接続のWi-Fiスコアラーが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _acmobile=$("$SETTINGS" get secure adaptive_connectivity_mobile_network_enabled 2>/dev/null)
  case "$_acmobile" in
    ""|null)
      r_clear "アダプティブ接続のモバイルネットワーク (adaptive_connectivity_mobile_network_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アダプティブ接続のモバイルネットワーク (adaptive_connectivity_mobile_network_enabled) = ${_acmobile}（アダプティブ接続のモバイルネットワーク切替が有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _magcursor=$("$SETTINGS" get secure accessibility_magnification_cursor_following_mode 2>/dev/null)
  case "$_magcursor" in
    ""|null)
      r_clear "画面拡大のカーソル追従モード (accessibility_magnification_cursor_following_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面拡大のカーソル追従モード (accessibility_magnification_cursor_following_mode) = ${_magcursor}（画面拡大がカーソルに追従する方法が保存されています）" "CAT_DEV"
      ;;
  esac

  _browserfilter=$("$SETTINGS" get secure browser_content_filters_enabled 2>/dev/null)
  case "$_browserfilter" in
    ""|null)
      r_clear "ブラウザのコンテンツフィルタ (browser_content_filters_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ブラウザのコンテンツフィルタ (browser_content_filters_enabled) = ${_browserfilter}（ブラウザのコンテンツフィルタが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _searchfilter=$("$SETTINGS" get secure search_content_filters_enabled 2>/dev/null)
  case "$_searchfilter" in
    ""|null)
      r_clear "検索のコンテンツフィルタ (search_content_filters_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "検索のコンテンツフィルタ (search_content_filters_enabled) = ${_searchfilter}（検索のコンテンツフィルタが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _hctrect=$("$SETTINGS" get secure accessibility_hct_rect_prompt_status 2>/dev/null)
  case "$_hctrect" in
    ""|null)
      r_clear "高コントラスト文字の矩形プロンプト状態 (accessibility_hct_rect_prompt_status) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "高コントラスト文字の矩形プロンプト状態 (accessibility_hct_rect_prompt_status) = ${_hctrect}（高コントラスト文字の矩形更新の初回プロンプトの状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _dozewall=$("$SETTINGS" get secure doze_always_on_wallpaper_enabled 2>/dev/null)
  case "$_dozewall" in
    ""|null)
      r_clear "常時表示の壁紙 (doze_always_on_wallpaper_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "常時表示の壁紙 (doze_always_on_wallpaper_enabled) = ${_dozewall}（常時表示（AOD）でアンビエント壁紙を表示するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _locknotifmin=$("$SETTINGS" get secure lock_screen_notification_minimalism 2>/dev/null)
  case "$_locknotifmin" in
    ""|null)
      r_clear "ロック画面通知の最小化 (lock_screen_notification_minimalism) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロック画面通知の最小化 (lock_screen_notification_minimalism) = ${_locknotifmin}（ロック画面に表示する通知の数を最小化するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _sspostured=$("$SETTINGS" get secure screensaver_activate_on_postured 2>/dev/null)
  case "$_sspostured" in
    ""|null)
      r_clear "スクリーンセーバーの姿勢時起動 (screensaver_activate_on_postured) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "スクリーンセーバーの姿勢時起動 (screensaver_activate_on_postured) = ${_sspostured}（端末が静止して直立している時にスクリーンセーバーを自動起動するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _dtpower=$("$SETTINGS" get secure double_tap_power_button_gesture_enabled 2>/dev/null)
  case "$_dtpower" in
    ""|null)
      r_clear "電源ボタン二度押しジェスチャー (double_tap_power_button_gesture_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源ボタン二度押しジェスチャー (double_tap_power_button_gesture_enabled) = ${_dtpower}（電源ボタンの二度押しジェスチャーが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _glancehub=$("$SETTINGS" get secure when_to_start_glanceable_hub 2>/dev/null)
  case "$_glancehub" in
    ""|null)
      r_clear "グランサブルハブの開始タイミング (when_to_start_glanceable_hub) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グランサブルハブの開始タイミング (when_to_start_glanceable_hub) = ${_glancehub}（グランサブルハブをいつ開始するか＝開始しない／充電中は常に／直立して充電中／ドック接続時、が保存されています）" "CAT_DEV"
      ;;
  esac

  _glancewireless=$("$SETTINGS" get secure glanceable_hub_restrict_to_writeless_charging 2>/dev/null)
  case "$_glancewireless" in
    ""|null)
      r_clear "グランサブルハブのワイヤレス充電時のみ開始 (glanceable_hub_restrict_to_writeless_charging) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グランサブルハブのワイヤレス充電時のみ開始 (glanceable_hub_restrict_to_writeless_charging) = ${_glancewireless}（グランサブルハブの開始をワイヤレス充電中のみに制限するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _sswireless=$("$SETTINGS" get secure screensaver_restrict_to_writeless_charging 2>/dev/null)
  case "$_sswireless" in
    ""|null)
      r_clear "スクリーンセーバーのワイヤレス充電時のみ開始 (screensaver_restrict_to_writeless_charging) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "スクリーンセーバーのワイヤレス充電時のみ開始 (screensaver_restrict_to_writeless_charging) = ${_sswireless}（スクリーンセーバーの開始をワイヤレス充電中のみに制限するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _hingelid=$("$SETTINGS" get secure hinge_angle_lidevent_enabled 2>/dev/null)
  case "$_hingelid" in
    ""|null)
      r_clear "ヒンジ角度リッドイベント (hinge_angle_lidevent_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ヒンジ角度リッドイベント (hinge_angle_lidevent_enabled) = ${_hingelid}（ヒンジ角度によるリッドイベントが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _mandbiosat=$("$SETTINGS" get secure mandatory_biometrics_requirements_satisfied 2>/dev/null)
  case "$_mandbiosat" in
    ""|null)
      r_clear "生体認証必須要件の充足状態 (mandatory_biometrics_requirements_satisfied) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "生体認証必須要件の充足状態 (mandatory_biometrics_requirements_satisfied) = ${_mandbiosat}（生体認証を必須とする要件が満たされているかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _adaptauthlock=$("$SETTINGS" get secure disable_adaptive_auth_limit_lock 2>/dev/null)
  case "$_adaptauthlock" in
    ""|null)
      r_clear "適応型認証の制限ロック無効化 (disable_adaptive_auth_limit_lock) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "適応型認証の制限ロック無効化 (disable_adaptive_auth_limit_lock) = ${_adaptauthlock}（認証失敗が続いた時に端末をロックする適応型認証の制限を無効化するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _otpwifi=$("$SETTINGS" get secure redact_otp_on_wifi 2>/dev/null)
  case "$_otpwifi" in
    ""|null)
      r_clear "Wi-Fi接続時のOTP通知の秘匿 (redact_otp_on_wifi) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi接続時のOTP通知の秘匿 (redact_otp_on_wifi) = ${_otpwifi}（Wi-Fi接続中にワンタイムパスワード通知を秘匿するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _otplock=$("$SETTINGS" get secure otp_redaction_lock_time 2>/dev/null)
  case "$_otplock" in
    ""|null)
      r_clear "OTP通知秘匿のロック時間 (otp_redaction_lock_time) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "OTP通知秘匿のロック時間 (otp_redaction_lock_time) = ${_otplock}（OTP通知が秘匿されるまでに端末がロックされている必要がある時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _keygest=$("$SETTINGS" get secure accessibility_key_gesture_targets 2>/dev/null)
  case "$_keygest" in
    ""|null)
      r_clear "キーボードジェスチャーのユーザー補助対象 (accessibility_key_gesture_targets) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キーボードジェスチャーのユーザー補助対象 (accessibility_key_gesture_targets) = ${_keygest}（キーボードショートカットジェスチャーで切り替えるユーザー補助サービス・対象・機能の一覧（コロン区切り）が保存されています）" "CAT_DEV"
      ;;
  esac

  _compatedu=$("$SETTINGS" get secure compat_ui_education_showing 2>/dev/null)
  case "$_compatedu" in
    ""|null)
      r_clear "互換UI教育の表示状態 (compat_ui_education_showing) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "互換UI教育の表示状態 (compat_ui_education_showing) = ${_compatedu}（互換UI教育が現在表示中かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _sttimeout=$("$SETTINGS" get global sound_trigger_detection_service_op_timeout 2>/dev/null)
  case "$_sttimeout" in
    ""|null)
      r_clear "音声トリガー検出サービスの操作タイムアウト (sound_trigger_detection_service_op_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "音声トリガー検出サービスの操作タイムアウト (sound_trigger_detection_service_op_timeout) = ${_sttimeout}（音声トリガー検出サービスの1操作あたりのタイムアウト（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _stmaxops=$("$SETTINGS" get global max_sound_trigger_detection_service_ops_per_day 2>/dev/null)
  case "$_stmaxops" in
    ""|null)
      r_clear "1日あたりの音声トリガー検出サービス操作上限 (max_sound_trigger_detection_service_ops_per_day) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "1日あたりの音声トリガー検出サービス操作上限 (max_sound_trigger_detection_service_ops_per_day) = ${_stmaxops}（音声トリガー検出サービスの1日あたり操作回数の上限が保存されています）" "CAT_DEV"
      ;;
  esac

  _pblongpress=$("$SETTINGS" get global power_button_long_press 2>/dev/null)
  case "$_pblongpress" in
    ""|null)
      r_clear "電源ボタン長押し動作の上書き (power_button_long_press) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源ボタン長押し動作の上書き (power_button_long_press) = ${_pblongpress}（電源ボタンの長押し動作の上書き値が保存されています）" "CAT_DEV"
      ;;
  esac

  _pblongpressrestored=$("$SETTINGS" get global power_button_long_press_restored 2>/dev/null)
  case "$_pblongpressrestored" in
    ""|null)
      r_clear "電源ボタン長押し動作の復元済みフラグ (power_button_long_press_restored) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源ボタン長押し動作の復元済みフラグ (power_button_long_press_restored) = ${_pblongpressrestored}（電源ボタン長押し動作の設定が復元済みかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _forcepss=$("$SETTINGS" get global force_enable_pss_profiling 2>/dev/null)
  case "$_forcepss" in
    ""|null)
      r_clear "PSSプロファイリングの強制有効化 (force_enable_pss_profiling) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "PSSプロファイリングの強制有効化 (force_enable_pss_profiling) = ${_forcepss}（RSSが既定でもPSS収集を行う設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _sysstoragecache=$("$SETTINGS" get global sys_storage_cache_percentage 2>/dev/null)
  case "$_sysstoragecache" in
    ""|null)
      r_clear "キャッシュ用ストレージ予約割合 (sys_storage_cache_percentage) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャッシュ用ストレージ予約割合 (sys_storage_cache_percentage) = ${_sysstoragecache}（キャッシュデータ用に予約されるストレージ割合が保存されています）" "CAT_DEV"
      ;;
  esac

  _syncmaxretry=$("$SETTINGS" get global sync_max_retry_delay_in_seconds 2>/dev/null)
  case "$_syncmaxretry" in
    ""|null)
      r_clear "同期の最大再試行遅延 (sync_max_retry_delay_in_seconds) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "同期の最大再試行遅延 (sync_max_retry_delay_in_seconds) = ${_syncmaxretry}（短時間のネットワーク障害時の最大再接続遅延（秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _instappmincache=$("$SETTINGS" get global installed_instant_app_min_cache_period 2>/dev/null)
  case "$_instappmincache" in
    ""|null)
      r_clear "インストール済みインスタントアプリのキャッシュ最小期間 (installed_instant_app_min_cache_period) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "インストール済みインスタントアプリのキャッシュ最小期間 (installed_instant_app_min_cache_period) = ${_instappmincache}（インストール済みインスタントアプリをキャッシュする最小期間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _instappmaxcache=$("$SETTINGS" get global installed_instant_app_max_cache_period 2>/dev/null)
  case "$_instappmaxcache" in
    ""|null)
      r_clear "インストール済みインスタントアプリのキャッシュ最大期間 (installed_instant_app_max_cache_period) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "インストール済みインスタントアプリのキャッシュ最大期間 (installed_instant_app_max_cache_period) = ${_instappmaxcache}（インストール済みインスタントアプリをキャッシュする最大期間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _uninstappmincache=$("$SETTINGS" get global uninstalled_instant_app_min_cache_period 2>/dev/null)
  case "$_uninstappmincache" in
    ""|null)
      r_clear "アンインストール済みインスタントアプリのキャッシュ最小期間 (uninstalled_instant_app_min_cache_period) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アンインストール済みインスタントアプリのキャッシュ最小期間 (uninstalled_instant_app_min_cache_period) = ${_uninstappmincache}（アンインストール済みインスタントアプリをキャッシュする最小期間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _uninstappmaxcache=$("$SETTINGS" get global uninstalled_instant_app_max_cache_period 2>/dev/null)
  case "$_uninstappmaxcache" in
    ""|null)
      r_clear "アンインストール済みインスタントアプリのキャッシュ最大期間 (uninstalled_instant_app_max_cache_period) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アンインストール済みインスタントアプリのキャッシュ最大期間 (uninstalled_instant_app_max_cache_period) = ${_uninstappmaxcache}（アンインストール済みインスタントアプリをキャッシュする最大期間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _unusedstaticlibmincache=$("$SETTINGS" get global unused_static_shared_lib_min_cache_period 2>/dev/null)
  case "$_unusedstaticlibmincache" in
    ""|null)
      r_clear "未使用の静的共有ライブラリのキャッシュ最小期間 (unused_static_shared_lib_min_cache_period) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "未使用の静的共有ライブラリのキャッシュ最小期間 (unused_static_shared_lib_min_cache_period) = ${_unusedstaticlibmincache}（未使用の静的共有ライブラリをキャッシュする最小期間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _storageclobberthreshold=$("$SETTINGS" get global storage_settings_clobber_threshold 2>/dev/null)
  case "$_storageclobberthreshold" in
    ""|null)
      r_clear "ストレージ設定キャッシュの更新しきい値 (storage_settings_clobber_threshold) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ストレージ設定キャッシュの更新しきい値 (storage_settings_clobber_threshold) = ${_storageclobberthreshold}（ストレージ設定のキャッシュデータを更新するまでの時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _forcenondebuggable=$("$SETTINGS" get global force_non_debuggable_final_build_for_compat 2>/dev/null)
  case "$_forcenondebuggable" in
    ""|null)
      r_clear "非デバッグ可能ビルドの強制フラグ (force_non_debuggable_final_build_for_compat) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "非デバッグ可能ビルドの強制フラグ (force_non_debuggable_final_build_for_compat) = ${_forcenondebuggable}（互換性検証で非デバッグ可能ビルドとして扱うフラグが保存されています）" "CAT_DEV"
      ;;
  esac

  _carrierappsleep=$("$SETTINGS" get global install_carrier_app_notification_sleep_millis 2>/dev/null)
  case "$_carrierappsleep" in
    ""|null)
      r_clear "キャリアアプリ導入通知の非表示時間 (install_carrier_app_notification_sleep_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャリアアプリ導入通知の非表示時間 (install_carrier_app_notification_sleep_millis) = ${_carrierappsleep}（キャリアアプリ導入通知を無視した後に再表示するまでの時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _hearingambient=$("$SETTINGS" get global hearing_device_local_ambient_volume 2>/dev/null)
  case "$_hearingambient" in
    ""|null)
      r_clear "補聴デバイスのローカル環境音量 (hearing_device_local_ambient_volume) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "補聴デバイスのローカル環境音量 (hearing_device_local_ambient_volume) = ${_hearingambient}（Bluetooth補聴デバイスごとの周辺音量リストが保存されています）" "CAT_DEV"
      ;;
  esac

  _backuptimeout=$("$SETTINGS" get global backup_agent_timeout_parameters 2>/dev/null)
  case "$_backuptimeout" in
    ""|null)
      r_clear "バックアップエージェントのタイムアウトパラメータ (backup_agent_timeout_parameters) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バックアップエージェントのタイムアウトパラメータ (backup_agent_timeout_parameters) = ${_backuptimeout}（バックアップ／復元エージェントのタイムアウト値（ミリ秒）のリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _hearingnotif=$("$SETTINGS" get global hearing_device_local_notification 2>/dev/null)
  case "$_hearingnotif" in
    ""|null)
      r_clear "補聴デバイスのローカル通知データ (hearing_device_local_notification) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "補聴デバイスのローカル通知データ (hearing_device_local_notification) = ${_hearingnotif}（Bluetooth補聴デバイスごとの通知データリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _emergencysticky=$("$SETTINGS" get global emergency_gesture_sticky_ui_max_duration_millis 2>/dev/null)
  case "$_emergencysticky" in
    ""|null)
      r_clear "緊急ジェスチャーUIの固定表示の最大時間 (emergency_gesture_sticky_ui_max_duration_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "緊急ジェスチャーUIの固定表示の最大時間 (emergency_gesture_sticky_ui_max_duration_millis) = ${_emergencysticky}（緊急ジェスチャーUIが固定表示される最大時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _connectedallow=$("$SETTINGS" get global connected_apps_allowed_packages 2>/dev/null)
  case "$_connectedallow" in
    ""|null)
      r_clear "接続済みアプリの許可パッケージ一覧 (connected_apps_allowed_packages) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "接続済みアプリの許可パッケージ一覧 (connected_apps_allowed_packages) = ${_connectedallow}（プロファイル間通信を許可されたパッケージの許可リストが保存されています）" "CAT_DEV"
      ;;
  esac

  _connecteddeny=$("$SETTINGS" get global connected_apps_disallowed_packages 2>/dev/null)
  case "$_connecteddeny" in
    ""|null)
      r_clear "接続済みアプリの拒否パッケージ一覧 (connected_apps_disallowed_packages) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "接続済みアプリの拒否パッケージ一覧 (connected_apps_disallowed_packages) = ${_connecteddeny}（プロファイル間通信を拒否されたパッケージの拒否リストが保存されています）" "CAT_DEV"
      ;;
  esac

  _desktopexp=$("$SETTINGS" get global override_desktop_experience_features 2>/dev/null)
  case "$_desktopexp" in
    ""|null)
      r_clear "デスクトップ体験機能の上書き (override_desktop_experience_features) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デスクトップ体験機能の上書き (override_desktop_experience_features) = ${_desktopexp}（デスクトップ体験機能の利用可否を上書きする設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _shadeawareness=$("$SETTINGS" get global shade_display_awareness 2>/dev/null)
  case "$_shadeawareness" in
    ""|null)
      r_clear "外部ディスプレイ接続時の表示シェードポリシー (shade_display_awareness) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "外部ディスプレイ接続時の表示シェードポリシー (shade_display_awareness) = ${_shadeawareness}（外部ディスプレイ接続時に使う表示シェードのポリシーが保存されています）" "CAT_DEV"
      ;;
  esac

  _screenshareprotect=$("$SETTINGS" get global disable_screen_share_protections_for_apps_and_notifications 2>/dev/null)
  case "$_screenshareprotect" in
    ""|null)
      r_clear "アプリと通知の画面共有保護の無効化 (disable_screen_share_protections_for_apps_and_notifications) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アプリと通知の画面共有保護の無効化 (disable_screen_share_protections_for_apps_and_notifications) = ${_screenshareprotect}（アプリと通知の画面共有保護を無効化する設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _otpredact=$("$SETTINGS" get global redact_otp_notifications_from_untrusted_listeners 2>/dev/null)
  case "$_otpredact" in
    ""|null)
      r_clear "信頼できないリスナーへのOTP通知の秘匿 (redact_otp_notifications_from_untrusted_listeners) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "信頼できないリスナーへのOTP通知の秘匿 (redact_otp_notifications_from_untrusted_listeners) = ${_otpredact}（信頼できない通知リスナーに対してOTPを含む通知を秘匿する設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _readextenforced=$("$SETTINGS" get global read_external_storage_enforced_default 2>/dev/null)
  case "$_readextenforced" in
    ""|null)
      r_clear "外部ストレージ読み取り強制のデフォルト値 (read_external_storage_enforced_default) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "外部ストレージ読み取り強制のデフォルト値 (read_external_storage_enforced_default) = ${_readextenforced}（外部ストレージの読み取り強制に関するデフォルト値が保存されています）" "CAT_DEV"
      ;;
  esac

  _globalactionstimeout=$("$SETTINGS" get global global_actions_timeout_ms 2>/dev/null)
  case "$_globalactionstimeout" in
    ""|null)
      r_clear "グローバルアクションダイアログの消去タイムアウト (global_actions_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバルアクションダイアログの消去タイムアウト (global_actions_timeout_ms) = ${_globalactionstimeout}（グローバルアクションダイアログを自動で閉じるまでの時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _nativebinderstats=$("$SETTINGS" get global native_binder_stats 2>/dev/null)
  case "$_nativebinderstats" in
    ""|null)
      r_clear "ネイティブBinder統計 (native_binder_stats) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ネイティブBinder統計 (native_binder_stats) = ${_nativebinderstats}（ネイティブBinder統計の収集設定（カンマ区切りのキー・値リスト）が保存されています）" "CAT_DEV"
      ;;
  esac

  _gesturehintperiod=$("$SETTINGS" get global gesture_hint_period_days 2>/dev/null)
  case "$_gesturehintperiod" in
    ""|null)
      r_clear "ジェスチャーヒントの表示間隔日数 (gesture_hint_period_days) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ジェスチャーヒントの表示間隔日数 (gesture_hint_period_days) = ${_gesturehintperiod}（ジェスチャーヒントのセッション間隔（日数）が保存されています）" "CAT_DEV"
      ;;
  esac

  _clockworktzdetect=$("$SETTINGS" get global clockwork_location_time_zone_detection_enabled 2>/dev/null)
  case "$_clockworktzdetect" in
    ""|null)
      r_clear "ウェアラブルの位置情報タイムゾーン検出の有効設定 (clockwork_location_time_zone_detection_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルの位置情報タイムゾーン検出の有効設定 (clockwork_location_time_zone_detection_enabled) = ${_clockworktzdetect}（位置情報によるタイムゾーン検出のユーザー有効設定（0=無効、1=有効）が保存されています）" "CAT_DEV"
      ;;
  esac

  _gtalkstatus=$("$SETTINGS" get system SHOW_GTALK_SERVICE_STATUS 2>/dev/null)
  case "$_gtalkstatus" in
    ""|null)
      r_clear "GTalkサービス状態の表示 (SHOW_GTALK_SERVICE_STATUS) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "GTalkサービス状態の表示 (SHOW_GTALK_SERVICE_STATUS) = ${_gtalkstatus}（GTalkサービス状態を表示するかどうかの設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _mutealarm=$("$SETTINGS" get global mute_alarm_stream_with_ringer_mode_user_preference 2>/dev/null)
  case "$_mutealarm" in
    ""|null)
      r_clear "着信モード連動でアラームをミュートするユーザー選択 (mute_alarm_stream_with_ringer_mode_user_preference) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "着信モード連動でアラームをミュートするユーザー選択 (mute_alarm_stream_with_ringer_mode_user_preference) = ${_mutealarm}（着信モードと連動してアラーム音量をミュートするかどうかのユーザー選択値が保存されています）" "CAT_DEV"
      ;;
  esac

  _powerbtnsuppress=$("$SETTINGS" get global power_button_suppression_delay_after_gesture_wake 2>/dev/null)
  case "$_powerbtnsuppress" in
    ""|null)
      r_clear "ジェスチャー復帰後の電源ボタン抑制遅延 (power_button_suppression_delay_after_gesture_wake) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ジェスチャー復帰後の電源ボタン抑制遅延 (power_button_suppression_delay_after_gesture_wake) = ${_powerbtnsuppress}（ジェスチャーで画面が復帰した直後に電源ボタンの電源オフ操作を抑制する遅延時間の設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _appophist=$("$SETTINGS" get global appop_history_parameters 2>/dev/null)
  case "$_appophist" in
    ""|null)
      r_clear "アプリ操作履歴のパラメータ (appop_history_parameters) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アプリ操作履歴のパラメータ (appop_history_parameters) = ${_appophist}（アプリ操作（AppOps）の履歴記録の動作モードやスナップショット間隔などのパラメータがカンマ区切りで保存されています）" "CAT_DEV"
      ;;
  esac

  _autorevoke=$("$SETTINGS" get global auto_revoke_parameters 2>/dev/null)
  case "$_autorevoke" in
    ""|null)
      r_clear "権限の自動取り消しパラメータ (auto_revoke_parameters) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "権限の自動取り消しパラメータ (auto_revoke_parameters) = ${_autorevoke}（未使用アプリの権限を自動で取り消す動作の対象範囲やしきい値などのパラメータがカンマ区切りで保存されています）" "CAT_DEV"
      ;;
  esac

  _batchargeenforce=$("$SETTINGS" get global battery_charging_state_enforce_level 2>/dev/null)
  case "$_batchargeenforce" in
    ""|null)
      r_clear "バッテリー充電状態の強制レベル (battery_charging_state_enforce_level) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バッテリー充電状態の強制レベル (battery_charging_state_enforce_level) = ${_batchargeenforce}（バッテリー残量がこのしきい値以上では充電中として扱う強制レベルの設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _textclassifierparams=$("$SETTINGS" get global text_classifier_action_model_params 2>/dev/null)
  case "$_textclassifierparams" in
    ""|null)
      r_clear "テキスト分類アクションモデルのパラメータ (text_classifier_action_model_params) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "テキスト分類アクションモデルのパラメータ (text_classifier_action_model_params) = ${_textclassifierparams}（テキスト分類（TextClassifier）のアクションモデルへ読み込まれるパラメータがシリアライズされた文字列で保存されています）" "CAT_DEV"
      ;;
  esac

  _watchdogtimeout=$("$SETTINGS" get global system_server_watchdog_timeout_ms 2>/dev/null)
  case "$_watchdogtimeout" in
    ""|null)
      r_clear "システムサーバーのウォッチドッグタイムアウト (system_server_watchdog_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "システムサーバーのウォッチドッグタイムアウト (system_server_watchdog_timeout_ms) = ${_watchdogtimeout}（システムサーバーのウォッチドッグのタイムアウト時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _reversechargingauto=$("$SETTINGS" get global settings_key_reverse_charging_auto_turn_on 2>/dev/null)
  case "$_reversechargingauto" in
    ""|null)
      r_clear "リバース充電の自動有効化 (settings_key_reverse_charging_auto_turn_on) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "リバース充電の自動有効化 (settings_key_reverse_charging_auto_turn_on) = ${_reversechargingauto}（有線接続時にリバース充電を自動で有効にするかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _peoplespaceconvtype=$("$SETTINGS" get global people_space_conversation_type 2>/dev/null)
  case "$_peoplespaceconvtype" in
    ""|null)
      r_clear "People Spaceの会話タイプ (people_space_conversation_type) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "People Spaceの会話タイプ (people_space_conversation_type) = ${_peoplespaceconvtype}（People Spaceに表示する会話の種類が保存されています）" "CAT_DEV"
      ;;
  esac

  _timeonlymode=$("$SETTINGS" get global time_only_mode_constants 2>/dev/null)
  case "$_timeonlymode" in
    ""|null)
      r_clear "Time Onlyモードの定数 (time_only_mode_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Time Onlyモードの定数 (time_only_mode_constants) = ${_timeonlymode}（Time Onlyモード固有の設定（キー=値のリスト）が保存されています）" "CAT_DEV"
      ;;
  esac

  _lowpowersuggest=$("$SETTINGS" get global low_power_mode_suggestion_params 2>/dev/null)
  case "$_lowpowersuggest" in
    ""|null)
      r_clear "省電力モードの提案パラメータ (low_power_mode_suggestion_params) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "省電力モードの提案パラメータ (low_power_mode_suggestion_params) = ${_lowpowersuggest}（省電力モードを提案する条件のパラメータが保存されています）" "CAT_DEV"
      ;;
  esac

  _blockinghelperratio=$("$SETTINGS" get global blocking_helper_dismiss_to_view_ratio 2>/dev/null)
  case "$_blockinghelperratio" in
    ""|null)
      r_clear "通知ブロックヘルパーの表示比上限 (blocking_helper_dismiss_to_view_ratio) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知ブロックヘルパーの表示比上限 (blocking_helper_dismiss_to_view_ratio) = ${_blockinghelperratio}（通知の却下数と表示数の比率の上限（ブロックヘルパーを出す条件の一つ）が保存されています）" "CAT_DEV"
      ;;
  esac

  _a11yglobalgesture=$("$SETTINGS" get global enable_accessibility_global_gesture_enabled 2>/dev/null)
  case "$_a11yglobalgesture" in
    ""|null)
      r_clear "アクセシビリティ有効化のグローバルジェスチャー (enable_accessibility_global_gesture_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アクセシビリティ有効化のグローバルジェスチャー (enable_accessibility_global_gesture_enabled) = ${_a11yglobalgesture}（設定アプリを開かずにアクセシビリティを有効化するジェスチャーの有効／無効を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _managedprovdefer=$("$SETTINGS" get global managed_provisioning_defer_provisioning_to_role_holder 2>/dev/null)
  case "$_managedprovdefer" in
    ""|null)
      r_clear "管理対象プロビジョニングのロールホルダーへの委譲 (managed_provisioning_defer_provisioning_to_role_holder) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "管理対象プロビジョニングのロールホルダーへの委譲 (managed_provisioning_defer_provisioning_to_role_holder) = ${_managedprovdefer}（管理対象デバイスのプロビジョニングをロールホルダー経由で有効化するかどうかを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _obtainpairedloc=$("$SETTINGS" get global obtain_paired_device_location 2>/dev/null)
  case "$_obtainpairedloc" in
    ""|null)
      r_clear "ペアリング済みデバイスからの位置情報取得 (obtain_paired_device_location) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ペアリング済みデバイスからの位置情報取得 (obtain_paired_device_location) = ${_obtainpairedloc}（融合位置情報プロバイダがペアリング済みデバイスから位置データを取得するかどうかを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _phoneplaystoreavail=$("$SETTINGS" get global phone_play_store_availability 2>/dev/null)
  case "$_phoneplaystoreavail" in
    ""|null)
      r_clear "コンパニオンスマホのPlayストア利用可否 (phone_play_store_availability) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "コンパニオンスマホのPlayストア利用可否 (phone_play_store_availability) = ${_phoneplaystoreavail}（ペアリング済みのコンパニオンスマホでPlayストアが利用可能かどうかを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _altbypasswifi=$("$SETTINGS" get global alt_bypass_wifi_requirement_time_millis 2>/dev/null)
  case "$_altbypasswifi" in
    ""|null)
      r_clear "Wi-Fi要件チェックのバイパス期限 (alt_bypass_wifi_requirement_time_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi要件チェックのバイパス期限 (alt_bypass_wifi_requirement_time_millis) = ${_altbypasswifi}（Wi-Fi要件チェックをスキップしなくなる時刻（エポックミリ秒）を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _dtpowergesture=$("$SETTINGS" get secure double_tap_power_button_gesture 2>/dev/null)
  case "$_dtpowergesture" in
    ""|null)
      r_clear "電源ボタン二度押しジェスチャーの動作 (double_tap_power_button_gesture) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源ボタン二度押しジェスチャーの動作 (double_tap_power_button_gesture) = ${_dtpowergesture}（電源ボタンの二度押しで起動する対象（0=カメラ起動／1=ウォレット起動）を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _gestureprimary=$("$SETTINGS" get global gesture_primary_action_user_preference 2>/dev/null)
  case "$_gestureprimary" in
    ""|null)
      r_clear "プライマリジェスチャー入力アクションのユーザー設定 (gesture_primary_action_user_preference) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プライマリジェスチャー入力アクションのユーザー設定 (gesture_primary_action_user_preference) = ${_gestureprimary}（プライマリジェスチャー入力アクションをユーザーが有効化したかどうかを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _gesturedismiss=$("$SETTINGS" get global gesture_dismiss_action_user_preference 2>/dev/null)
  case "$_gesturedismiss" in
    ""|null)
      r_clear "却下ジェスチャー入力アクションのユーザー設定 (gesture_dismiss_action_user_preference) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "却下ジェスチャー入力アクションのユーザー設定 (gesture_dismiss_action_user_preference) = ${_gesturedismiss}（却下ジェスチャー入力アクションをユーザーが有効化したかどうかを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _phoneswitchsrc=$("$SETTINGS" get global phone_switching_request_source 2>/dev/null)
  case "$_phoneswitchsrc" in
    ""|null)
      r_clear "電話切替リクエストの発生元 (phone_switching_request_source) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電話切替リクエストの発生元 (phone_switching_request_source) = ${_phoneswitchsrc}（電話切替リクエストの発生元を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearstatustray=$("$SETTINGS" get global wear_system_status_tray_configuration 2>/dev/null)
  case "$_wearstatustray" in
    ""|null)
      r_clear "Wearのシステムステータストレイ構成 (wear_system_status_tray_configuration) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wearのシステムステータストレイ構成 (wear_system_status_tray_configuration) = ${_wearstatustray}（Wearのシステムステータストレイの構成を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _magfollowkbd=$("$SETTINGS" get secure accessibility_magnification_follow_keyboard_enabled 2>/dev/null)
  case "$_magfollowkbd" in
    ""|null)
      r_clear "拡大鏡のキーボードフォーカス追従 (accessibility_magnification_follow_keyboard_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "拡大鏡のキーボードフォーカス追従 (accessibility_magnification_follow_keyboard_enabled) = ${_magfollowkbd}（拡大鏡がキーボードフォーカスを追従する機能の有効・無効が保存されています）" "CAT_DEV"
      ;;
  esac

  _magnavime=$("$SETTINGS" get secure accessibility_magnification_magnify_nav_and_ime 2>/dev/null)
  case "$_magnavime" in
    ""|null)
      r_clear "ナビゲーションバーとキーボードの拡大表示 (accessibility_magnification_magnify_nav_and_ime) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ナビゲーションバーとキーボードの拡大表示 (accessibility_magnification_magnify_nav_and_ime) = ${_magnavime}（ナビゲーションバーとキーボードを拡大表示する機能の有効・無効が保存されています）" "CAT_DEV"
      ;;
  esac

  _mkaccel=$("$SETTINGS" get secure accessibility_mouse_keys_acceleration 2>/dev/null)
  case "$_mkaccel" in
    ""|null)
      r_clear "マウスキーの加速 (accessibility_mouse_keys_acceleration) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マウスキーの加速 (accessibility_mouse_keys_acceleration) = ${_mkaccel}（マウスキー移動の加速値が保存されています）" "CAT_DEV"
      ;;
  esac

  _mkmaxspeed=$("$SETTINGS" get secure accessibility_mouse_keys_max_speed 2>/dev/null)
  case "$_mkmaxspeed" in
    ""|null)
      r_clear "マウスキーの最大速度 (accessibility_mouse_keys_max_speed) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マウスキーの最大速度 (accessibility_mouse_keys_max_speed) = ${_mkmaxspeed}（マウスキーの最大速度が最小速度の倍率として保存されています）" "CAT_DEV"
      ;;
  esac

  _hdren=$("$SETTINGS" get secure hdr_brightness_enabled 2>/dev/null)
  case "$_hdren" in
    ""|null)
      r_clear "HDR輝度の有効化 (hdr_brightness_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "HDR輝度の有効化 (hdr_brightness_enabled) = ${_hdren}（HDR輝度の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _hdrboost=$("$SETTINGS" get secure hdr_brightness_boost_level 2>/dev/null)
  case "$_hdrboost" in
    ""|null)
      r_clear "HDR輝度のブーストレベル (hdr_brightness_boost_level) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "HDR輝度のブーストレベル (hdr_brightness_boost_level) = ${_hdrboost}（HDR輝度の強さが保存されています）" "CAT_DEV"
      ;;
  esac

  _mkprimary=$("$SETTINGS" get secure accessibility_mouse_keys_use_primary_keys 2>/dev/null)
  case "$_mkprimary" in
    ""|null)
      r_clear "マウスキーの主キー使用 (accessibility_mouse_keys_use_primary_keys) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マウスキーの主キー使用 (accessibility_mouse_keys_use_primary_keys) = ${_mkprimary}（マウスキーを主キーで制御する設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _lowlightbehavior=$("$SETTINGS" get secure low_light_display_behavior 2>/dev/null)
  case "$_lowlightbehavior" in
    ""|null)
      r_clear "低照度時の表示動作 (low_light_display_behavior) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "低照度時の表示動作 (low_light_display_behavior) = ${_lowlightbehavior}（低照度時の表示動作を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _lowlightenabled=$("$SETTINGS" get secure low_light_display_behavior_enabled 2>/dev/null)
  case "$_lowlightenabled" in
    ""|null)
      r_clear "低照度時の表示動作の有効化 (low_light_display_behavior_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "低照度時の表示動作の有効化 (low_light_display_behavior_enabled) = ${_lowlightenabled}（低照度時の表示動作の有効・無効が保存されています）" "CAT_DEV"
      ;;
  esac

  _textcursorblink=$("$SETTINGS" get secure accessibility_text_cursor_blink_interval_ms 2>/dev/null)
  case "$_textcursorblink" in
    ""|null)
      r_clear "テキストカーソルの点滅間隔 (accessibility_text_cursor_blink_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "テキストカーソルの点滅間隔 (accessibility_text_cursor_blink_interval_ms) = ${_textcursorblink}（テキストカーソルのピクセル反転間隔（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _defaultdisplaytopology=$("$SETTINGS" get secure include_default_display_in_topology 2>/dev/null)
  case "$_defaultdisplaytopology" in
    ""|null)
      r_clear "デフォルトディスプレイのトポロジへの含有 (include_default_display_in_topology) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デフォルトディスプレイのトポロジへの含有 (include_default_display_in_topology) = ${_defaultdisplaytopology}（デフォルトディスプレイをディスプレイトポロジに含めるかが保存されています）" "CAT_DEV"
      ;;
  esac

  _packtheme=$("$SETTINGS" get secure pack_theme_feature_enabled 2>/dev/null)
  case "$_packtheme" in
    ""|null)
      r_clear "パックテーマ機能の有効化 (pack_theme_feature_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "パックテーマ機能の有効化 (pack_theme_feature_enabled) = ${_packtheme}（関連アプリでテーマを有効にするかが保存されています）" "CAT_DEV"
      ;;
  esac

  _suggestedtheme=$("$SETTINGS" get secure suggested_theme_feature_enabled 2>/dev/null)
  case "$_suggestedtheme" in
    ""|null)
      r_clear "おすすめテーマ機能の有効化 (suggested_theme_feature_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "おすすめテーマ機能の有効化 (suggested_theme_feature_enabled) = ${_suggestedtheme}（関連アプリでおすすめテーマ機能を有効にするかが保存されています）" "CAT_DEV"
      ;;
  esac

  _appfuncagent=$("$SETTINGS" get secure app_function_agent_allowlist_enabled 2>/dev/null)
  case "$_appfuncagent" in
    ""|null)
      r_clear "AppFunctionエージェント許可リストの有効化 (app_function_agent_allowlist_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "AppFunctionエージェント許可リストの有効化 (app_function_agent_allowlist_enabled) = ${_appfuncagent}（AppFunctionエージェントの許可リストを有効にするかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _cornertl=$("$SETTINGS" get secure action_corner_top_left_action 2>/dev/null)
  case "$_cornertl" in
    ""|null)
      r_clear "画面左上コーナーのアクション (action_corner_top_left_action) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面左上コーナーのアクション (action_corner_top_left_action) = ${_cornertl}（ディスプレイ左上コーナーに割り当てられたアクション種別が保存されています。0=なし／1=ホーム／2=概要／3=通知／4=クイック設定）" "CAT_DEV"
      ;;
  esac

  _cornertr=$("$SETTINGS" get secure action_corner_top_right_action 2>/dev/null)
  case "$_cornertr" in
    ""|null)
      r_clear "画面右上コーナーのアクション (action_corner_top_right_action) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面右上コーナーのアクション (action_corner_top_right_action) = ${_cornertr}（ディスプレイ右上コーナーに割り当てられたアクション種別が保存されています。0=なし／1=ホーム／2=概要／3=通知／4=クイック設定）" "CAT_DEV"
      ;;
  esac

  _cornerbl=$("$SETTINGS" get secure action_corner_bottom_left_action 2>/dev/null)
  case "$_cornerbl" in
    ""|null)
      r_clear "画面左下コーナーのアクション (action_corner_bottom_left_action) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面左下コーナーのアクション (action_corner_bottom_left_action) = ${_cornerbl}（ディスプレイ左下コーナーに割り当てられたアクション種別が保存されています。0=なし／1=ホーム／2=概要／3=通知／4=クイック設定）" "CAT_DEV"
      ;;
  esac

  _cornerbr=$("$SETTINGS" get secure action_corner_bottom_right_action 2>/dev/null)
  case "$_cornerbr" in
    ""|null)
      r_clear "画面右下コーナーのアクション (action_corner_bottom_right_action) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面右下コーナーのアクション (action_corner_bottom_right_action) = ${_cornerbr}（ディスプレイ右下コーナーに割り当てられたアクション種別が保存されています。0=なし／1=ホーム／2=概要／3=通知／4=クイック設定）" "CAT_DEV"
      ;;
  esac

  _emvalue=$("$SETTINGS" get secure em_value 2>/dev/null)
  case "$_emvalue" in
    ""|null)
      r_clear "EM値 (em_value) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "EM値 (em_value) = ${_emvalue}（プロプライエタリなEM値を保持する設定に値が保存されています）" "CAT_DEV"
      ;;
  esac

  _stem1type=$("$SETTINGS" get global STEM_1_TYPE 2>/dev/null)
  case "$_stem1type" in
    ""|null)
      r_clear "ウェアラブルのステムボタン1の種別 (STEM_1_TYPE) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのステムボタン1の種別 (STEM_1_TYPE) = ${_stem1type}（ウェアラブル端末のステムボタン1に割り当てられた種別が保存されています。-1=不明／0=アプリ起動／1=連絡先起動）" "CAT_DEV"
      ;;
  esac

  _stem1data=$("$SETTINGS" get global STEM_1_DATA 2>/dev/null)
  case "$_stem1data" in
    ""|null)
      r_clear "ウェアラブルのステムボタン1のデータ (STEM_1_DATA) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのステムボタン1のデータ (STEM_1_DATA) = ${_stem1data}（ウェアラブル端末のステムボタン1の起動対象データが保存されています）" "CAT_DEV"
      ;;
  esac

  _stem2type=$("$SETTINGS" get global STEM_2_TYPE 2>/dev/null)
  case "$_stem2type" in
    ""|null)
      r_clear "ウェアラブルのステムボタン2の種別 (STEM_2_TYPE) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのステムボタン2の種別 (STEM_2_TYPE) = ${_stem2type}（ウェアラブル端末のステムボタン2に割り当てられた種別が保存されています。-1=不明／0=アプリ起動／1=連絡先起動）" "CAT_DEV"
      ;;
  esac

  _stem2data=$("$SETTINGS" get global STEM_2_DATA 2>/dev/null)
  case "$_stem2data" in
    ""|null)
      r_clear "ウェアラブルのステムボタン2のデータ (STEM_2_DATA) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのステムボタン2のデータ (STEM_2_DATA) = ${_stem2data}（ウェアラブル端末のステムボタン2の起動対象データが保存されています）" "CAT_DEV"
      ;;
  esac

  _stem1defdata=$("$SETTINGS" get global STEM_1_DEFAULT_DATA 2>/dev/null)
  case "$_stem1defdata" in
    ""|null)
      r_clear "ウェアラブルのステムボタン1のデフォルトデータ (STEM_1_DEFAULT_DATA) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのステムボタン1のデフォルトデータ (STEM_1_DEFAULT_DATA) = ${_stem1defdata}（ウェアラブル端末のステムボタン1のデフォルト起動対象データが保存されています）" "CAT_DEV"
      ;;
  esac

  _stem2defdata=$("$SETTINGS" get global STEM_2_DEFAULT_DATA 2>/dev/null)
  case "$_stem2defdata" in
    ""|null)
      r_clear "ウェアラブルのステムボタン2のデフォルトデータ (STEM_2_DEFAULT_DATA) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのステムボタン2のデフォルトデータ (STEM_2_DEFAULT_DATA) = ${_stem2defdata}（ウェアラブル端末のステムボタン2のデフォルト起動対象データが保存されています）" "CAT_DEV"
      ;;
  esac

  _stem3type=$("$SETTINGS" get global STEM_3_TYPE 2>/dev/null)
  case "$_stem3type" in
    ""|null)
      r_clear "ウェアラブルのステムボタン3の種別 (STEM_3_TYPE) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのステムボタン3の種別 (STEM_3_TYPE) = ${_stem3type}（ウェアラブル端末のステムボタン3の種別が保存されています）" "CAT_DEV"
      ;;
  esac

  _stem3data=$("$SETTINGS" get global STEM_3_DATA 2>/dev/null)
  case "$_stem3data" in
    ""|null)
      r_clear "ウェアラブルのステムボタン3のデータ (STEM_3_DATA) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのステムボタン3のデータ (STEM_3_DATA) = ${_stem3data}（ウェアラブル端末のステムボタン3の起動対象データが保存されています）" "CAT_DEV"
      ;;
  esac

  _stem3defdata=$("$SETTINGS" get global STEM_3_DEFAULT_DATA 2>/dev/null)
  case "$_stem3defdata" in
    ""|null)
      r_clear "ウェアラブルのステムボタン3のデフォルトデータ (STEM_3_DEFAULT_DATA) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのステムボタン3のデフォルトデータ (STEM_3_DEFAULT_DATA) = ${_stem3defdata}（ウェアラブル端末のステムボタン3のデフォルト起動対象データが保存されています）" "CAT_DEV"
      ;;
  esac

  _hbmkey=$("$SETTINGS" get secure com.android.server.display.HBM_SETTING_KEY 2>/dev/null)
  case "$_hbmkey" in
    ""|null)
      r_clear "ウェアラブルのサンライトブースト (com.android.server.display.HBM_SETTING_KEY) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのサンライトブースト (com.android.server.display.HBM_SETTING_KEY) = ${_hbmkey}（ウェアラブル端末の高輝度モード（サンライトブースト）の切り替え値が保存されています。0=無効／1=有効）" "CAT_DEV"
      ;;
  esac

  _navbarorder=$("$SETTINGS" get secure nav_bar_order 2>/dev/null)
  case "$_navbarorder" in
    ""|null)
      r_clear "3ボタン式ナビゲーションバーのボタン順序 (nav_bar_order) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "3ボタン式ナビゲーションバーのボタン順序 (nav_bar_order) = ${_navbarorder}（0は左から右、1は右から左のボタン順序が保存されています）" "CAT_DEV"
      ;;
  esac

  _adb=$("$SETTINGS" get global adb_enabled 2>/dev/null)
  case "$_adb" in
    1)
      r_hit "USBデバッグ (adb_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "USBデバッグ (adb_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "USBデバッグ (adb_enabled): 値が取得できませんでした"
      ;;
  esac

  _dev=$("$SETTINGS" get global development_settings_enabled 2>/dev/null)
  case "$_dev" in
    1)
      r_hit "開発者オプション (development_settings_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "開発者オプション (development_settings_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "開発者オプション (development_settings_enabled): 値が取得できませんでした"
      ;;
  esac

  _adbwifi=$("$SETTINGS" get global adb_wifi_enabled 2>/dev/null)
  case "$_adbwifi" in
    1)
      r_hit "無線デバッグ (adb_wifi_enabled) = 1（有効です。Wi-Fi 経由で adb 接続できる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "無線デバッグ (adb_wifi_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "無線デバッグ (adb_wifi_enabled): 値が取得できませんでした"
      ;;
  esac

  _stay=$("$SETTINGS" get global stay_on_while_plugged_in 2>/dev/null)
  case "$_stay" in
    0)
      r_clear "充電中画面常時オン (stay_on_while_plugged_in) = 0（無効です）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "充電中画面常時オン (stay_on_while_plugged_in): 値が取得できませんでした"
      ;;
    *)
      r_hit "充電中画面常時オン (stay_on_while_plugged_in) = ${_stay}（有効です。充電中は画面が消えません）" "CAT_DEV"
      ;;
  esac

  _anim=$("$SETTINGS" get global window_animation_scale 2>/dev/null)
  case "$_anim" in
    1|1.0)
      r_clear "ウィンドウアニメーションスケール (window_animation_scale) = ${_anim}（既定値です）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "ウィンドウアニメーションスケール (window_animation_scale): 値が取得できませんでした"
      ;;
    *)
      r_hit "ウィンドウアニメーションスケール (window_animation_scale) = ${_anim}（既定値から変更されています）" "CAT_DEV"
      ;;
  esac

  _trans=$("$SETTINGS" get global transition_animation_scale 2>/dev/null)
  case "$_trans" in
    1|1.0)
      r_clear "画面遷移アニメーションスケール (transition_animation_scale) = ${_trans}（既定値です）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "画面遷移アニメーションスケール (transition_animation_scale): 値が取得できませんでした"
      ;;
    *)
      r_hit "画面遷移アニメーションスケール (transition_animation_scale) = ${_trans}（既定値から変更されています）" "CAT_DEV"
      ;;
  esac

  _animdur=$("$SETTINGS" get global animator_duration_scale 2>/dev/null)
  case "$_animdur" in
    1|1.0)
      r_clear "アニメーター再生時間スケール (animator_duration_scale) = ${_animdur}（既定値です）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "アニメーター再生時間スケール (animator_duration_scale): 値が取得できませんでした"
      ;;
    *)
      r_hit "アニメーター再生時間スケール (animator_duration_scale) = ${_animdur}（既定値から変更されています）" "CAT_DEV"
      ;;
  esac

  _verifyadb=$("$SETTINGS" get global verifier_verify_adb_installs 2>/dev/null)
  case "$_verifyadb" in
    1)
      r_clear "USB経由のインストール確認 (verifier_verify_adb_installs) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_hit "USB経由のインストール確認 (verifier_verify_adb_installs) = 0（無効です。USB経由でインストールされるアプリの検証がオフになっています）" "CAT_DEV"
      ;;
    *)
      r_unknown "USB経由のインストール確認 (verifier_verify_adb_installs): 値が取得できませんでした"
      ;;
  esac

  _waitdbg=$("$SETTINGS" get global wait_for_debugger 2>/dev/null)
  case "$_waitdbg" in
    1)
      r_hit "デバッガ待機 (wait_for_debugger) = 1（有効です。デバッグ対象アプリがデバッガの接続を待つ設定になっています）" "CAT_DEV"
      ;;
    0)
      r_clear "デバッガ待機 (wait_for_debugger) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "デバッガ待機 (wait_for_debugger): 値が取得できませんでした"
      ;;
  esac

  _finishact=$("$SETTINGS" get global always_finish_activities 2>/dev/null)
  case "$_finishact" in
    0)
      r_clear "アクティビティを保持しない (always_finish_activities) = 0（無効です）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "アクティビティを保持しない (always_finish_activities): 値が取得できませんでした"
      ;;
    *)
      r_hit "アクティビティを保持しない (always_finish_activities) = ${_finishact}（有効です。アクティビティが不要になると直ちに終了する設定になっています）" "CAT_DEV"
      ;;
  esac

  _debugapp=$("$SETTINGS" get global debug_app 2>/dev/null)
  case "$_debugapp" in
    ""|null)
      r_clear "デバッグアプリ (debug_app) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デバッグアプリ (debug_app) = ${_debugapp}（デバッグ対象アプリが指定されています）" "CAT_DEV"
      ;;
  esac

  _showtouch=$("$SETTINGS" get global show_touches 2>/dev/null)
  case "$_showtouch" in
    1)
      r_hit "タップを表示 (show_touches) = 1（有効です。画面タップ位置が視覚的に表示される設定になっています）" "CAT_DEV"
      ;;
    0)
      r_clear "タップを表示 (show_touches) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "タップを表示 (show_touches): 値が取得できませんでした"
      ;;
  esac

  _ptrloc=$("$SETTINGS" get global pointer_location 2>/dev/null)
  case "$_ptrloc" in
    1)
      r_hit "ポインタの位置 (pointer_location) = 1（有効です。タッチ座標のオーバーレイが表示される設定になっています）" "CAT_DEV"
      ;;
    0)
      r_clear "ポインタの位置 (pointer_location) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ポインタの位置 (pointer_location): 値が取得できませんでした"
      ;;
  esac

  _gpudbg=$("$SETTINGS" get global enable_gpu_debug_layers 2>/dev/null)
  case "$_gpudbg" in
    1)
      r_hit "GPUデバッグレイヤー (enable_gpu_debug_layers) = 1（有効です。GPUデバッグレイヤーの読み込みが許可される設定になっています）" "CAT_DEV"
      ;;
    0)
      r_clear "GPUデバッグレイヤー (enable_gpu_debug_layers) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "GPUデバッグレイヤー (enable_gpu_debug_layers): 値が取得できませんでした"
      ;;
  esac

  _gpuapp=$("$SETTINGS" get global gpu_debug_app 2>/dev/null)
  case "$_gpuapp" in
    ""|null)
      r_clear "GPUデバッグアプリ (gpu_debug_app) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "GPUデバッグアプリ (gpu_debug_app) = ${_gpuapp}（GPUデバッグレイヤーを読み込めるアプリが指定されています）" "CAT_DEV"
      ;;
  esac

  _viewattr=$("$SETTINGS" get global debug_view_attributes 2>/dev/null)
  case "$_viewattr" in
    1)
      r_hit "ビュー属性の検査 (debug_view_attributes) = 1（有効です。ビューの属性を検査できる設定になっています）" "CAT_DEV"
      ;;
    0)
      r_clear "ビュー属性の検査 (debug_view_attributes) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ビュー属性の検査 (debug_view_attributes): 値が取得できませんでした"
      ;;
  esac

  _tetheroff=$("$SETTINGS" get global tether_offload_disabled 2>/dev/null)
  case "$_tetheroff" in
    1)
      r_hit "テザリングハードウェアアクセラレーション (tether_offload_disabled) = 1（無効化されています。テザリングのハードウェア支援がオフになっている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "テザリングハードウェアアクセラレーション (tether_offload_disabled) = 0（有効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "テザリングハードウェアアクセラレーション (tether_offload_disabled): 値が取得できませんでした"
      ;;
  esac

  _overlaydisp=$("$SETTINGS" get global overlay_display_devices 2>/dev/null)
  case "$_overlaydisp" in
    ""|null)
      r_clear "セカンダリディスプレイのシミュレーション (overlay_display_devices) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "セカンダリディスプレイのシミュレーション (overlay_display_devices) = ${_overlaydisp}（仮想ディスプレイの表示仕様が指定されています）" "CAT_DEV"
      ;;
  esac

  _anglepkg=$("$SETTINGS" get global angle_debug_package 2>/dev/null)
  case "$_anglepkg" in
    ""|null)
      r_clear "ANGLEデバッグパッケージ (angle_debug_package) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ANGLEデバッグパッケージ (angle_debug_package) = ${_anglepkg}（ANGLEデバッグ用のパッケージが指定されています）" "CAT_DEV"
      ;;
  esac

  _angleall=$("$SETTINGS" get global angle_gl_driver_all_angle 2>/dev/null)
  case "$_angleall" in
    1)
      r_hit "ANGLEを全アプリに使用 (angle_gl_driver_all_angle) = 1（有効です。全てのアプリがANGLEをOpenGLドライバーとして使う設定になっています）" "CAT_DEV"
      ;;
    0)
      r_clear "ANGLEを全アプリに使用 (angle_gl_driver_all_angle) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ANGLEを全アプリに使用 (angle_gl_driver_all_angle): 値が取得できませんでした"
      ;;
  esac

  _angleshow=$("$SETTINGS" get global show_angle_in_use_dialog_box 2>/dev/null)
  case "$_angleshow" in
    1)
      r_hit "ANGLE使用中ダイアログ (show_angle_in_use_dialog_box) = 1（有効です。ANGLE使用時にダイアログを表示する設定になっています）" "CAT_DEV"
      ;;
    0)
      r_clear "ANGLE使用中ダイアログ (show_angle_in_use_dialog_box) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ANGLE使用中ダイアログ (show_angle_in_use_dialog_box): 値が取得できませんでした"
      ;;
  esac

  _angleegl=$("$SETTINGS" get global angle_egl_features 2>/dev/null)
  case "$_angleegl" in
    ""|null)
      r_clear "ANGLE EGL機能リスト (angle_egl_features) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ANGLE EGL機能リスト (angle_egl_features) = ${_angleegl}（ANGLEのEGL機能リストが指定されています）" "CAT_DEV"
      ;;
  esac

  _forceresize=$("$SETTINGS" get global force_resizable_activities 2>/dev/null)
  case "$_forceresize" in
    1)
      r_hit "アクティビティのサイズ変更を強制 (force_resizable_activities) = 1（有効です。全てのアクティビティがマルチウィンドウ用にサイズ変更可能になる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アクティビティのサイズ変更を強制 (force_resizable_activities) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アクティビティのサイズ変更を強制 (force_resizable_activities): 値が取得できませんでした"
      ;;
  esac

  _freeform=$("$SETTINGS" get global enable_freeform_support 2>/dev/null)
  case "$_freeform" in
    1)
      r_hit "フリーフォームウィンドウサポート (enable_freeform_support) = 1（有効です。実験的なフリーフォームウィンドウが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "フリーフォームウィンドウサポート (enable_freeform_support) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "フリーフォームウィンドウサポート (enable_freeform_support): 値が取得できませんでした"
      ;;
  esac

  _desktopmode=$("$SETTINGS" get global force_desktop_mode_on_external_displays 2>/dev/null)
  case "$_desktopmode" in
    1)
      r_hit "外部ディスプレイでのデスクトップモード強制 (force_desktop_mode_on_external_displays) = 1（有効です。外部ディスプレイでデスクトップモードが強制される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "外部ディスプレイでのデスクトップモード強制 (force_desktop_mode_on_external_displays) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "外部ディスプレイでのデスクトップモード強制 (force_desktop_mode_on_external_displays): 値が取得できませんでした"
      ;;
  esac

  _nonresize=$("$SETTINGS" get global enable_non_resizable_multi_window 2>/dev/null)
  case "$_nonresize" in
    1)
      r_hit "サイズ変更不可アプリのマルチウィンドウ表示 (enable_non_resizable_multi_window) = 1（有効です。サイズ変更不可のアプリもマルチウィンドウに表示できる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "サイズ変更不可アプリのマルチウィンドウ表示 (enable_non_resizable_multi_window) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "サイズ変更不可アプリのマルチウィンドウ表示 (enable_non_resizable_multi_window): 値が取得できませんでした"
      ;;
  esac

  _biometricfacevirtual=$("$SETTINGS" get secure biometric_face_virtual_enabled 2>/dev/null)
  case "$_biometricfacevirtual" in
    ""|null)
      r_clear "顔仮想センサーの有効状態 (biometric_face_virtual_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "顔仮想センサーの有効状態 (biometric_face_virtual_enabled) = ${_biometricfacevirtual}（顔仮想センサーの有効状態の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _biometricfingerprintvirtual=$("$SETTINGS" get secure biometric_fingerprint_virtual_enabled 2>/dev/null)
  case "$_biometricfingerprintvirtual" in
    ""|null)
      r_clear "指紋仮想センサーの有効状態 (biometric_fingerprint_virtual_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "指紋仮想センサーの有効状態 (biometric_fingerprint_virtual_enabled) = ${_biometricfingerprintvirtual}（指紋仮想センサーの有効状態の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _anrbg=$("$SETTINGS" get secure anr_show_background 2>/dev/null)
  case "$_anrbg" in
    1)
      r_hit "バックグラウンドプロセスのANRダイアログ表示 (anr_show_background) = 1（有効です。不可視のバックグラウンドプロセスのANRでもダイアログが表示され、ANR／クラッシュダイアログの抑制が無効になる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "バックグラウンドプロセスのANRダイアログ表示 (anr_show_background) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "バックグラウンドプロセスのANRダイアログ表示 (anr_show_background): 値が取得できませんでした"
      ;;
  esac

  _mockloc=$("$SETTINGS" get secure mock_location 2>/dev/null)
  case "$_mockloc" in
    1)
      r_hit "モックロケーションの許可 (mock_location) = 1（有効です。位置情報の偽装（モックロケーション）が許可されている設定です。現行Androidではこの設定自体は使われなくなっていますが、残っている場合は痕跡として表示します）" "CAT_DEV"
      ;;
    0)
      r_clear "モックロケーションの許可 (mock_location) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "モックロケーションの許可 (mock_location): 値が取得できませんでした"
      ;;
  esac

  _nonmarket=$("$SETTINGS" get secure install_non_market_apps 2>/dev/null)
  case "$_nonmarket" in
    1)
      r_hit "提供元不明アプリのインストール許可 (install_non_market_apps) = 1（許可されています。システムのパッケージインストーラー経由で提供元不明アプリをインストールできる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "提供元不明アプリのインストール許可 (install_non_market_apps) = 0（許可されていません）" "CAT_DEV"
      ;;
    *)
      r_unknown "提供元不明アプリのインストール許可 (install_non_market_apps): 値が取得できませんでした"
      ;;
  esac

  _a11y=$("$SETTINGS" get secure enabled_accessibility_services 2>/dev/null)
  case "$_a11y" in
    ""|null)
      r_clear "有効なユーザー補助サービス (enabled_accessibility_services) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "有効なユーザー補助サービス (enabled_accessibility_services) = ${_a11y}（画面内容の読み取りや操作の自動化が可能なユーザー補助サービスが有効化されている設定です）" "CAT_DEV"
      ;;
  esac

  _notifiednonaccess=$("$SETTINGS" get secure notified_non_accessibility_category_services 2>/dev/null)
  case "$_notifiednonaccess" in
    ""|null)
      r_clear "通知済みの非ユーザー補助カテゴリサービス (notified_non_accessibility_category_services) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知済みの非ユーザー補助カテゴリサービス (notified_non_accessibility_category_services) = ${_notifiednonaccess}（非ユーザー補助カテゴリとして通知されたユーザー補助サービスの一覧が保存されています）" "CAT_DEV"
      ;;
  esac

  _touchexploregranted=$("$SETTINGS" get secure touch_exploration_granted_accessibility_services 2>/dev/null)
  case "$_touchexploregranted" in
    ""|null)
      r_clear "タッチ探索を許可されたユーザー補助サービス (touch_exploration_granted_accessibility_services) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチ探索を許可されたユーザー補助サービス (touch_exploration_granted_accessibility_services) = ${_touchexploregranted}（端末をタッチ探索モードにする許可をユーザーが与えたユーザー補助サービスの一覧が保存されています）" "CAT_DEV"
      ;;
  esac

  _notiflisten=$("$SETTINGS" get secure enabled_notification_listeners 2>/dev/null)
  case "$_notiflisten" in
    ""|null)
      r_clear "有効な通知リスナー (enabled_notification_listeners) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "有効な通知リスナー (enabled_notification_listeners) = ${_notiflisten}（通知内容を読み取れる通知リスナーサービスが有効化されている設定です）" "CAT_DEV"
      ;;
  esac

  _defime=$("$SETTINGS" get secure default_input_method 2>/dev/null)
  case "$_defime" in
    ""|null)
      r_clear "既定の入力方法 (default_input_method) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "既定の入力方法 (default_input_method) = ${_defime}（現在選択されている入力方法（キーボード等）のコンポーネント名です）" "CAT_DEV"
      ;;
  esac

  _enime=$("$SETTINGS" get secure enabled_input_methods 2>/dev/null)
  case "$_enime" in
    ""|null)
      r_clear "有効な入力方法 (enabled_input_methods) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "有効な入力方法 (enabled_input_methods) = ${_enime}（有効化されている入力方法のID一覧です）" "CAT_DEV"
      ;;
  esac

  _voiceint=$("$SETTINGS" get secure voice_interaction_service 2>/dev/null)
  case "$_voiceint" in
    ""|null)
      r_clear "音声対話サービス (voice_interaction_service) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "音声対話サービス (voice_interaction_service) = ${_voiceint}（既定のアシスタントとして選択されている音声対話サービスのコンポーネント名です）" "CAT_DEV"
      ;;
  esac

  _voicerec=$("$SETTINGS" get secure voice_recognition_service 2>/dev/null)
  case "$_voicerec" in
    ""|null)
      r_clear "音声認識サービス (voice_recognition_service) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "音声認識サービス (voice_recognition_service) = ${_voicerec}（音声認識に使われるサービスのコンポーネント名です）" "CAT_DEV"
      ;;
  esac

  _autofill=$("$SETTINGS" get secure autofill_service 2>/dev/null)
  case "$_autofill" in
    ""|null)
      r_clear "自動入力サービス (autofill_service) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力サービス (autofill_service) = ${_autofill}（フォームやパスワードの自動入力に使われるサービスのコンポーネント名です）" "CAT_DEV"
      ;;
  esac

  _spell=$("$SETTINGS" get secure selected_spell_checker 2>/dev/null)
  case "$_spell" in
    ""|null)
      r_clear "選択中のスペルチェッカー (selected_spell_checker) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "選択中のスペルチェッカー (selected_spell_checker) = ${_spell}（スペルチェックに使われるサービスのコンポーネント名です）" "CAT_DEV"
      ;;
  esac

  _a11y=$("$SETTINGS" get secure accessibility_enabled 2>/dev/null)
  case "$_a11y" in
    1)
      r_hit "ユーザー補助の有効状態 (accessibility_enabled) = 1（有効です。ユーザー補助サービスが有効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ユーザー補助の有効状態 (accessibility_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ユーザー補助の有効状態 (accessibility_enabled): 値が取得できませんでした"
      ;;
  esac

  _touch=$("$SETTINGS" get secure touch_exploration_enabled 2>/dev/null)
  case "$_touch" in
    1)
      r_hit "タッチ探索の有効状態 (touch_exploration_enabled) = 1（有効です。画面のタッチ探索（読み上げ系の操作モード）が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "タッチ探索の有効状態 (touch_exploration_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "タッチ探索の有効状態 (touch_exploration_enabled): 値が取得できませんでした"
      ;;
  esac

  _mag=$("$SETTINGS" get secure accessibility_display_magnification_enabled 2>/dev/null)
  case "$_mag" in
    1)
      r_hit "画面拡大の有効状態 (accessibility_display_magnification_enabled) = 1（有効です。画面の拡大表示が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "画面拡大の有効状態 (accessibility_display_magnification_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "画面拡大の有効状態 (accessibility_display_magnification_enabled): 値が取得できませんでした"
      ;;
  esac

  _inv=$("$SETTINGS" get secure accessibility_display_inversion_enabled 2>/dev/null)
  case "$_inv" in
    1)
      r_hit "色反転の有効状態 (accessibility_display_inversion_enabled) = 1（有効です。画面の色反転が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "色反転の有効状態 (accessibility_display_inversion_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "色反転の有効状態 (accessibility_display_inversion_enabled): 値が取得できませんでした"
      ;;
  esac

  _htc=$("$SETTINGS" get secure high_text_contrast_enabled 2>/dev/null)
  case "$_htc" in
    1)
      r_hit "高コントラスト文字の有効状態 (high_text_contrast_enabled) = 1（有効です。文字の高コントラスト表示が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "高コントラスト文字の有効状態 (high_text_contrast_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "高コントラスト文字の有効状態 (high_text_contrast_enabled): 値が取得できませんでした"
      ;;
  esac

  _cap=$("$SETTINGS" get secure accessibility_captioning_enabled 2>/dev/null)
  case "$_cap" in
    1)
      r_hit "字幕表示の有効状態 (accessibility_captioning_enabled) = 1（有効です。字幕表示が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "字幕表示の有効状態 (accessibility_captioning_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "字幕表示の有効状態 (accessibility_captioning_enabled): 値が取得できませんでした"
      ;;
  esac

  _dalt=$("$SETTINGS" get secure accessibility_display_daltonizer_enabled 2>/dev/null)
  case "$_dalt" in
    1)
      r_hit "色覚補正の有効状態 (accessibility_display_daltonizer_enabled) = 1（有効です。色覚補正が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "色覚補正の有効状態 (accessibility_display_daltonizer_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "色覚補正の有効状態 (accessibility_display_daltonizer_enabled): 値が取得できませんでした"
      ;;
  esac

  _aclick=$("$SETTINGS" get secure accessibility_autoclick_enabled 2>/dev/null)
  case "$_aclick" in
    1)
      r_hit "自動クリックの有効状態 (accessibility_autoclick_enabled) = 1（有効です。ポインタ停止時の自動クリックが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "自動クリックの有効状態 (accessibility_autoclick_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "自動クリックの有効状態 (accessibility_autoclick_enabled): 値が取得できませんでした"
      ;;
  esac

  _lpicon=$("$SETTINGS" get secure accessibility_large_pointer_icon 2>/dev/null)
  case "$_lpicon" in
    1)
      r_hit "大きなポインターアイコンの有効状態 (accessibility_large_pointer_icon) = 1（有効です。大きなポインターアイコンが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "大きなポインターアイコンの有効状態 (accessibility_large_pointer_icon) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "大きなポインターアイコンの有効状態 (accessibility_large_pointer_icon): 値が取得できませんでした"
      ;;
  esac

  _magnav=$("$SETTINGS" get secure accessibility_display_magnification_navbar_enabled 2>/dev/null)
  case "$_magnav" in
    1)
      r_hit "ナビゲーションバー画面拡大の有効状態 (accessibility_display_magnification_navbar_enabled) = 1（有効です。ナビゲーションバーからの画面拡大が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ナビゲーションバー画面拡大の有効状態 (accessibility_display_magnification_navbar_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ナビゲーションバー画面拡大の有効状態 (accessibility_display_magnification_navbar_enabled): 値が取得できませんでした"
      ;;
  esac

  _magalways=$("$SETTINGS" get secure accessibility_magnification_always_on_enabled 2>/dev/null)
  case "$_magalways" in
    1)
      r_hit "画面拡大の常時オンの有効状態 (accessibility_magnification_always_on_enabled) = 1（有効です。画面拡大が常時オンな設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "画面拡大の常時オンの有効状態 (accessibility_magnification_always_on_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "画面拡大の常時オンの有効状態 (accessibility_magnification_always_on_enabled): 値が取得できませんでした"
      ;;
  esac

  _magtype=$("$SETTINGS" get secure accessibility_magnification_follow_typing_enabled 2>/dev/null)
  case "$_magtype" in
    1)
      r_hit "画面拡大の入力追従の有効状態 (accessibility_magnification_follow_typing_enabled) = 1（有効です。画面拡大が文字入力に追従する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "画面拡大の入力追従の有効状態 (accessibility_magnification_follow_typing_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "画面拡大の入力追従の有効状態 (accessibility_magnification_follow_typing_enabled): 値が取得できませんでした"
      ;;
  esac

  _magjoy=$("$SETTINGS" get secure accessibility_magnification_joystick_enabled 2>/dev/null)
  case "$_magjoy" in
    1)
      r_hit "画面拡大ジョイスティックの有効状態 (accessibility_magnification_joystick_enabled) = 1（有効です。画面拡大のジョイスティック操作が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "画面拡大ジョイスティックの有効状態 (accessibility_magnification_joystick_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "画面拡大ジョイスティックの有効状態 (accessibility_magnification_joystick_enabled): 値が取得できませんでした"
      ;;
  esac

  _menufade=$("$SETTINGS" get secure accessibility_floating_menu_fade_enabled 2>/dev/null)
  case "$_menufade" in
    1)
      r_hit "フローティングメニューのフェードの有効状態 (accessibility_floating_menu_fade_enabled) = 1（有効です。フローティングメニューがフェードする設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "フローティングメニューのフェードの有効状態 (accessibility_floating_menu_fade_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "フローティングメニューのフェードの有効状態 (accessibility_floating_menu_fade_enabled): 値が取得できませんでした"
      ;;
  esac

  _winmagprompt=$("$SETTINGS" get secure accessibility_show_window_magnification_prompt 2>/dev/null)
  case "$_winmagprompt" in
    1)
      r_hit "ウィンドウ画面拡大プロンプト表示の有効状態 (accessibility_show_window_magnification_prompt) = 1（有効です。全画面拡大の初回利用時にウィンドウ拡大の案内ダイアログを表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ウィンドウ画面拡大プロンプト表示の有効状態 (accessibility_show_window_magnification_prompt) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ウィンドウ画面拡大プロンプト表示の有効状態 (accessibility_show_window_magnification_prompt): 値が取得できませんでした"
      ;;
  esac

  _menumig=$("$SETTINGS" get secure accessibility_floating_menu_migration_tooltip_prompt 2>/dev/null)
  case "$_menumig" in
    1)
      r_hit "フローティングメニュー移行ツールチップ表示の有効状態 (accessibility_floating_menu_migration_tooltip_prompt) = 1（有効です。ユーザー補助ボタンがフローティングメニューへ置き換わったことを知らせるツールチップを表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "フローティングメニュー移行ツールチップ表示の有効状態 (accessibility_floating_menu_migration_tooltip_prompt) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "フローティングメニュー移行ツールチップ表示の有効状態 (accessibility_floating_menu_migration_tooltip_prompt): 値が取得できませんでした"
      ;;
  esac

  _sclock=$("$SETTINGS" get secure accessibility_shortcut_on_lock_screen 2>/dev/null)
  case "$_sclock" in
    1)
      r_hit "ロック画面でのユーザー補助ショートカットの有効状態 (accessibility_shortcut_on_lock_screen) = 1（有効です。ロック画面でもユーザー補助ショートカットが使える設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面でのユーザー補助ショートカットの有効状態 (accessibility_shortcut_on_lock_screen) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面でのユーザー補助ショートカットの有効状態 (accessibility_shortcut_on_lock_screen): 値が取得できませんでした"
      ;;
  esac

  _scdialog=$("$SETTINGS" get secure accessibility_shortcut_dialog_shown 2>/dev/null)
  case "$_scdialog" in
    1)
      r_hit "ユーザー補助ショートカットダイアログの表示済み状態 (accessibility_shortcut_dialog_shown) = 1（表示済みです。ユーザー補助ショートカットの案内ダイアログがこのユーザーに表示されたことがある状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ユーザー補助ショートカットダイアログの表示済み状態 (accessibility_shortcut_dialog_shown) = 0（未表示です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ユーザー補助ショートカットダイアログの表示済み状態 (accessibility_shortcut_dialog_shown): 値が取得できませんでした"
      ;;
  esac

  _skipdlg=$("$SETTINGS" get secure skip_accessibility_shortcut_dialog_timeout_restriction 2>/dev/null)
  case "$_skipdlg" in
    1)
      r_hit "ユーザー補助ショートカットダイアログのタイムアウト制限スキップ状態 (skip_accessibility_shortcut_dialog_timeout_restriction) = 1（スキップします。ユーザー補助ショートカットダイアログのタイムアウト制限が適用されない設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ユーザー補助ショートカットダイアログのタイムアウト制限スキップ状態 (skip_accessibility_shortcut_dialog_timeout_restriction) = 0（スキップしません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ユーザー補助ショートカットダイアログのタイムアウト制限スキップ状態 (skip_accessibility_shortcut_dialog_timeout_restriction): 値が取得できませんでした"
      ;;
  esac

  _hitext=$("$SETTINGS" get secure high_text_contrast_enabled 2>/dev/null)
  case "$_hitext" in
    1)
      r_hit "高コントラストテキストの有効状態 (high_text_contrast_enabled) = 1（有効です。テキストを高コントラストで描画する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "高コントラストテキストの有効状態 (high_text_contrast_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "高コントラストテキストの有効状態 (high_text_contrast_enabled): 値が取得できませんでした"
      ;;
  esac

  _a11yshortcut=$("$SETTINGS" get secure accessibility_shortcut_target_service 2>/dev/null)
  case "$_a11yshortcut" in
    ""|null)
      r_clear "ユーザー補助ショートカットの対象サービス (accessibility_shortcut_target_service) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザー補助ショートカットの対象サービス (accessibility_shortcut_target_service) = ${_a11yshortcut}（ユーザー補助ショートカットで切り替えるサービスや機能のコンポーネント名です）" "CAT_DEV"
      ;;
  esac

  _a11ybtn=$("$SETTINGS" get secure accessibility_button_targets 2>/dev/null)
  case "$_a11ybtn" in
    ""|null)
      r_clear "ユーザー補助ボタンの対象 (accessibility_button_targets) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザー補助ボタンの対象 (accessibility_button_targets) = ${_a11ybtn}（ナビゲーションバーのユーザー補助ボタンで切り替えるサービスや機能のコンポーネント名です）" "CAT_DEV"
      ;;
  esac

  _a11ygesture=$("$SETTINGS" get secure accessibility_gesture_targets 2>/dev/null)
  case "$_a11ygesture" in
    ""|null)
      r_clear "ユーザー補助ジェスチャの対象 (accessibility_gesture_targets) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザー補助ジェスチャの対象 (accessibility_gesture_targets) = ${_a11ygesture}（ジェスチャショートカットで切り替えるサービスや機能のコンポーネント名です）" "CAT_DEV"
      ;;
  esac

  _btlefallback=$("$SETTINGS" get secure bluetooth_le_broadcast_fallback_active_device_address 2>/dev/null)
  case "$_btlefallback" in
    ""|null)
      r_clear "Bluetooth LEブロードキャストのフォールバック有効デバイスアドレス (bluetooth_le_broadcast_fallback_active_device_address) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth LEブロードキャストのフォールバック有効デバイスアドレス (bluetooth_le_broadcast_fallback_active_device_address) = ${_btlefallback}（Bluetooth LEブロードキャストのフォールバック用に保存された有効デバイスのアドレスです）" "CAT_DEV"
      ;;
  esac

  _diagscroll=$("$SETTINGS" get secure accessibility_allow_diagonal_scrolling 2>/dev/null)
  case "$_diagscroll" in
    1)
      r_hit "ウィンドウ画面拡大の斜めスクロール許可状態 (accessibility_allow_diagonal_scrolling) = 1（許可します。ウィンドウ画面拡大で斜め方向へのスクロールが許可される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ウィンドウ画面拡大の斜めスクロール許可状態 (accessibility_allow_diagonal_scrolling) = 0（許可しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ウィンドウ画面拡大の斜めスクロール許可状態 (accessibility_allow_diagonal_scrolling): 値が取得できませんでした"
      ;;
  esac

  _fontchanged=$("$SETTINGS" get secure accessibility_font_scaling_has_been_changed 2>/dev/null)
  case "$_fontchanged" in
    1)
      r_hit "フォントスケーリングの変更済み状態 (accessibility_font_scaling_has_been_changed) = 1（変更済みです。フォントサイズの倍率が変更されたことがある設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "フォントスケーリングの変更済み状態 (accessibility_font_scaling_has_been_changed) = 0（未変更です）" "CAT_DEV"
      ;;
    *)
      r_unknown "フォントスケーリングの変更済み状態 (accessibility_font_scaling_has_been_changed): 値が取得できませんでした"
      ;;
  esac

  _imehard=$("$SETTINGS" get secure show_ime_with_hard_keyboard 2>/dev/null)
  case "$_imehard" in
    1)
      r_hit "物理キーボード接続時のIME表示状態 (show_ime_with_hard_keyboard) = 1（表示します。物理キーボード接続時にもソフトウェアキーボードを表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "物理キーボード接続時のIME表示状態 (show_ime_with_hard_keyboard) = 0（表示しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "物理キーボード接続時のIME表示状態 (show_ime_with_hard_keyboard): 値が取得できませんでした"
      ;;
  esac

  _stylusbtn=$("$SETTINGS" get secure stylus_buttons_enabled 2>/dev/null)
  case "$_stylusbtn" in
    1)
      r_hit "スタイラスボタンの有効状態 (stylus_buttons_enabled) = 1（設定ありです。スタイラスボタンの扱いに関する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "スタイラスボタンの有効状態 (stylus_buttons_enabled) = 0（設定なしです）" "CAT_DEV"
      ;;
    *)
      r_unknown "スタイラスボタンの有効状態 (stylus_buttons_enabled): 値が取得できませんでした"
      ;;
  esac

  _stylushw=$("$SETTINGS" get secure stylus_handwriting_enabled 2>/dev/null)
  case "$_stylushw" in
    1)
      r_hit "スタイラス手書き入力の有効状態 (stylus_handwriting_enabled) = 1（有効です。スタイラスによる手書き入力が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "スタイラス手書き入力の有効状態 (stylus_handwriting_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "スタイラス手書き入力の有効状態 (stylus_handwriting_enabled): 値が取得できませんでした"
      ;;
  esac

  _dttw=$("$SETTINGS" get secure double_tap_to_wake 2>/dev/null)
  case "$_dttw" in
    1)
      r_hit "ダブルタップで画面を起こす設定 (double_tap_to_wake) = 1（有効です。画面をダブルタップしてスリープから復帰できる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ダブルタップで画面を起こす設定 (double_tap_to_wake) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ダブルタップで画面を起こす設定 (double_tap_to_wake): 値が取得できませんでした"
      ;;
  esac

  _wakegesture=$("$SETTINGS" get secure wake_gesture_enabled 2>/dev/null)
  case "$_wakegesture" in
    1)
      r_hit "ウェイクジェスチャーの有効状態 (wake_gesture_enabled) = 1（有効です。ウェイクジェスチャーセンサーの動きで画面を起こす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ウェイクジェスチャーの有効状態 (wake_gesture_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ウェイクジェスチャーの有効状態 (wake_gesture_enabled): 値が取得できませんでした"
      ;;
  esac

  _doze=$("$SETTINGS" get secure doze_enabled 2>/dev/null)
  case "$_doze" in
    1)
      r_hit "ドーズ（Doze）の有効状態 (doze_enabled) = 1（有効です。スリープ時にドーズへ移行する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ドーズ（Doze）の有効状態 (doze_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ドーズ（Doze）の有効状態 (doze_enabled): 値が取得できませんでした"
      ;;
  esac

  _screensaver=$("$SETTINGS" get secure screensaver_enabled 2>/dev/null)
  case "$_screensaver" in
    1)
      r_hit "スクリーンセーバーの有効状態 (screensaver_enabled) = 1（有効です。スクリーンセーバーが有効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "スクリーンセーバーの有効状態 (screensaver_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "スクリーンセーバーの有効状態 (screensaver_enabled): 値が取得できませんでした"
      ;;
  esac

  _screensaverdock=$("$SETTINGS" get secure screensaver_activate_on_dock 2>/dev/null)
  case "$_screensaverdock" in
    1)
      r_hit "ドック接続時のスクリーンセーバー自動起動 (screensaver_activate_on_dock) = 1（有効です。ドックへ接続した時にスクリーンセーバーが自動で起動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ドック接続時のスクリーンセーバー自動起動 (screensaver_activate_on_dock) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ドック接続時のスクリーンセーバー自動起動 (screensaver_activate_on_dock): 値が取得できませんでした"
      ;;
  esac

  _screensaversleep=$("$SETTINGS" get secure screensaver_activate_on_sleep 2>/dev/null)
  case "$_screensaversleep" in
    1)
      r_hit "スリープ時のスクリーンセーバー自動起動 (screensaver_activate_on_sleep) = 1（有効です。画面がタイムアウトした時にスクリーンセーバーが自動で起動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "スリープ時のスクリーンセーバー自動起動 (screensaver_activate_on_sleep) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "スリープ時のスクリーンセーバー自動起動 (screensaver_activate_on_sleep): 値が取得できませんでした"
      ;;
  esac

  _assistgesture=$("$SETTINGS" get secure assist_gesture_enabled 2>/dev/null)
  case "$_assistgesture" in
    1)
      r_hit "アシストジェスチャーの有効状態 (assist_gesture_enabled) = 1（有効です。アシストジェスチャーが有効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アシストジェスチャーの有効状態 (assist_gesture_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アシストジェスチャーの有効状態 (assist_gesture_enabled): 値が取得できませんでした"
      ;;
  esac

  _onehanded=$("$SETTINGS" get secure one_handed_mode_enabled 2>/dev/null)
  case "$_onehanded" in
    1)
      r_hit "片手モードの有効状態 (one_handed_mode_enabled) = 1（有効です。片手モードが有効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "片手モードの有効状態 (one_handed_mode_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "片手モードの有効状態 (one_handed_mode_enabled): 値が取得できませんでした"
      ;;
  esac

  _notifhistory=$("$SETTINGS" get secure notification_history_enabled 2>/dev/null)
  case "$_notifhistory" in
    1)
      r_hit "通知履歴の有効状態 (notification_history_enabled) = 1（有効です。受信した通知の履歴が保持される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "通知履歴の有効状態 (notification_history_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "通知履歴の有効状態 (notification_history_enabled): 値が取得できませんでした"
      ;;
  esac

  _backupen=$("$SETTINGS" get secure backup_enabled 2>/dev/null)
  case "$_backupen" in
    1)
      r_hit "バックアップの有効状態 (backup_enabled) = 1（有効です。設定のバックアップが有効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "バックアップの有効状態 (backup_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "バックアップの有効状態 (backup_enabled): 値が取得できませんでした"
      ;;
  esac

  _spellchk=$("$SETTINGS" get secure spell_checker_enabled 2>/dev/null)
  case "$_spellchk" in
    1)
      r_hit "スペルチェッカーの有効状態 (spell_checker_enabled) = 1（有効です。スペルチェッカーが有効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "スペルチェッカーの有効状態 (spell_checker_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "スペルチェッカーの有効状態 (spell_checker_enabled): 値が取得できませんでした"
      ;;
  esac

  _chgsnd=$("$SETTINGS" get secure charging_sounds_enabled 2>/dev/null)
  case "$_chgsnd" in
    1)
      r_hit "充電音の有効状態 (charging_sounds_enabled) = 1（有効です。充電開始時に音を鳴らす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "充電音の有効状態 (charging_sounds_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "充電音の有効状態 (charging_sounds_enabled): 値が取得できませんでした"
      ;;
  esac

  _chgvib=$("$SETTINGS" get secure charging_vibration_enabled 2>/dev/null)
  case "$_chgvib" in
    1)
      r_hit "充電バイブレーションの有効状態 (charging_vibration_enabled) = 1（有効です。充電開始時に振動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "充電バイブレーションの有効状態 (charging_vibration_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "充電バイブレーションの有効状態 (charging_vibration_enabled): 値が取得できませんでした"
      ;;
  esac

  _adpslp=$("$SETTINGS" get secure adaptive_sleep 2>/dev/null)
  case "$_adpslp" in
    1)
      r_hit "アダプティブスリープの有効状態 (adaptive_sleep) = 1（有効です。画面を見ている間はスリープしない設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アダプティブスリープの有効状態 (adaptive_sleep) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アダプティブスリープの有効状態 (adaptive_sleep): 値が取得できませんでした"
      ;;
  esac

  _bugmenu=$("$SETTINGS" get secure bugreport_in_power_menu 2>/dev/null)
  case "$_bugmenu" in
    1)
      r_hit "電源メニューのバグレポート表示 (bugreport_in_power_menu) = 1（有効です。電源メニューにバグレポート項目を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "電源メニューのバグレポート表示 (bugreport_in_power_menu) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "電源メニューのバグレポート表示 (bugreport_in_power_menu): 値が取得できませんでした"
      ;;
  esac

  _odicapt=$("$SETTINGS" get secure odi_captions_enabled 2>/dev/null)
  case "$_odicapt" in
    1)
      r_hit "オンデバイス字幕の有効状態 (odi_captions_enabled) = 1（有効です。端末上の字幕生成が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "オンデバイス字幕の有効状態 (odi_captions_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "オンデバイス字幕の有効状態 (odi_captions_enabled): 値が取得できませんでした"
      ;;
  esac

  _gapanel=$("$SETTINGS" get secure global_actions_panel_enabled 2>/dev/null)
  case "$_gapanel" in
    1)
      r_hit "グローバルアクションパネルの有効状態 (global_actions_panel_enabled) = 1（有効です。電源長押しのパネルが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "グローバルアクションパネルの有効状態 (global_actions_panel_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "グローバルアクションパネルの有効状態 (global_actions_panel_enabled): 値が取得できませんでした"
      ;;
  esac

  _emerg=$("$SETTINGS" get secure emergency_gesture_enabled 2>/dev/null)
  case "$_emerg" in
    1)
      r_hit "緊急ジェスチャーの有効状態 (emergency_gesture_enabled) = 1（有効です。緊急通報ジェスチャーが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "緊急ジェスチャーの有効状態 (emergency_gesture_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "緊急ジェスチャーの有効状態 (emergency_gesture_enabled): 値が取得できませんでした"
      ;;
  esac

  _emergsnd=$("$SETTINGS" get secure emergency_gesture_sound_enabled 2>/dev/null)
  case "$_emergsnd" in
    1)
      r_hit "緊急ジェスチャー音の有効状態 (emergency_gesture_sound_enabled) = 1（有効です。緊急ジェスチャー時の音が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "緊急ジェスチャー音の有効状態 (emergency_gesture_sound_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "緊急ジェスチャー音の有効状態 (emergency_gesture_sound_enabled): 値が取得できませんでした"
      ;;
  esac

  _camlift=$("$SETTINGS" get secure camera_lift_trigger_enabled 2>/dev/null)
  case "$_camlift" in
    1)
      r_hit "カメラリフトトリガーの有効状態 (camera_lift_trigger_enabled) = 1（有効です。端末を持ち上げてカメラを起動するトリガーが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "カメラリフトトリガーの有効状態 (camera_lift_trigger_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "カメラリフトトリガーの有効状態 (camera_lift_trigger_enabled): 値が取得できませんでした"
      ;;
  esac

  _facekg=$("$SETTINGS" get secure face_unlock_keyguard_enabled 2>/dev/null)
  case "$_facekg" in
    1)
      r_hit "顔認証のロック画面での有効状態 (face_unlock_keyguard_enabled) = 1（有効です。ロック画面での顔認証が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "顔認証のロック画面での有効状態 (face_unlock_keyguard_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "顔認証のロック画面での有効状態 (face_unlock_keyguard_enabled): 値が取得できませんでした"
      ;;
  esac

  _locknotif=$("$SETTINGS" get secure lock_screen_show_notifications 2>/dev/null)
  case "$_locknotif" in
    1)
      r_hit "ロック画面での通知表示 (lock_screen_show_notifications) = 1（有効です。ロック画面に通知を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面での通知表示 (lock_screen_show_notifications) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面での通知表示 (lock_screen_show_notifications): 値が取得できませんでした"
      ;;
  esac

  _lockpriv=$("$SETTINGS" get secure lock_screen_allow_private_notifications 2>/dev/null)
  case "$_lockpriv" in
    1)
      r_hit "ロック画面でのプライベート通知表示の許可 (lock_screen_allow_private_notifications) = 1（許可です。ロック画面に通知の全文を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面でのプライベート通知表示の許可 (lock_screen_allow_private_notifications) = 0（不許可です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面でのプライベート通知表示の許可 (lock_screen_allow_private_notifications): 値が取得できませんでした"
      ;;
  esac

  _qrscan=$("$SETTINGS" get secure lock_screen_show_qr_code_scanner 2>/dev/null)
  case "$_qrscan" in
    1)
      r_hit "ロック画面でのQRコードスキャナー表示 (lock_screen_show_qr_code_scanner) = 1（有効です。ロック画面にQRコードスキャナーの入口を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面でのQRコードスキャナー表示 (lock_screen_show_qr_code_scanner) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面でのQRコードスキャナー表示 (lock_screen_show_qr_code_scanner): 値が取得できませんでした"
      ;;
  esac

  _wallet=$("$SETTINGS" get secure lockscreen_show_wallet 2>/dev/null)
  case "$_wallet" in
    1)
      r_hit "ロック画面でのウォレット表示 (lockscreen_show_wallet) = 1（有効です。ロック画面にウォレットを表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面でのウォレット表示 (lockscreen_show_wallet) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面でのウォレット表示 (lockscreen_show_wallet): 値が取得できませんでした"
      ;;
  esac

  _silent=$("$SETTINGS" get secure lock_screen_show_silent_notifications 2>/dev/null)
  case "$_silent" in
    1)
      r_hit "ロック画面でのサイレント通知表示 (lock_screen_show_silent_notifications) = 1（有効です。ロック画面にサイレント通知を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面でのサイレント通知表示 (lock_screen_show_silent_notifications) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面でのサイレント通知表示 (lock_screen_show_silent_notifications): 値が取得できませんでした"
      ;;
  esac

  _trivial=$("$SETTINGS" get secure lockscreen_allow_trivial_controls 2>/dev/null)
  case "$_trivial" in
    1)
      r_hit "ロック画面での簡易ホームコントロールの認証なし使用 (lockscreen_allow_trivial_controls) = 1（有効です。ロック画面から認証なしで簡易なホームコントロールを使える設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面での簡易ホームコントロールの認証なし使用 (lockscreen_allow_trivial_controls) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面での簡易ホームコントロールの認証なし使用 (lockscreen_allow_trivial_controls): 値が取得できませんでした"
      ;;
  esac

  _showctl=$("$SETTINGS" get secure lockscreen_show_controls 2>/dev/null)
  case "$_showctl" in
    1)
      r_hit "ロック画面でのホームコントロール表示 (lockscreen_show_controls) = 1（有効です。ロック画面からホームコントロールを表示できる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面でのホームコントロール表示 (lockscreen_show_controls) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面でのホームコントロール表示 (lockscreen_show_controls): 値が取得できませんでした"
      ;;
  esac

  _pmcontent=$("$SETTINGS" get secure power_menu_locked_show_content 2>/dev/null)
  case "$_pmcontent" in
    1)
      r_hit "ロック中の電源メニューコンテンツ表示 (power_menu_locked_show_content) = 1（有効です。ロック中に電源メニューのコンテンツを表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック中の電源メニューコンテンツ表示 (power_menu_locked_show_content) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック中の電源メニューコンテンツ表示 (power_menu_locked_show_content): 値が取得できませんでした"
      ;;
  esac

  _dozeon=$("$SETTINGS" get secure doze_always_on 2>/dev/null)
  case "$_dozeon" in
    1)
      r_hit "常時表示（アンビエント表示）の有効状態 (doze_always_on) = 1（有効です。画面消灯中も時刻等を常時表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "常時表示（アンビエント表示）の有効状態 (doze_always_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "常時表示（アンビエント表示）の有効状態 (doze_always_on): 値が取得できませんでした"
      ;;
  esac

  _hushused=$("$SETTINGS" get secure hush_gesture_used 2>/dev/null)
  case "$_hushused" in
    1)
      r_hit "ハッシュジェスチャーの使用履歴 (hush_gesture_used) = 1（使用済みです。着信音を止めるジェスチャーが使われたことがある設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ハッシュジェスチャーの使用履歴 (hush_gesture_used) = 0（未使用です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ハッシュジェスチャーの使用履歴 (hush_gesture_used): 値が取得できませんでした"
      ;;
  esac

  _dozepickup=$("$SETTINGS" get secure doze_pulse_on_pick_up 2>/dev/null)
  case "$_dozepickup" in
    1)
      r_hit "持ち上げ時のドーズ表示 (doze_pulse_on_pick_up) = 1（有効です。端末を持ち上げると画面が点灯して通知等を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "持ち上げ時のドーズ表示 (doze_pulse_on_pick_up) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "持ち上げ時のドーズ表示 (doze_pulse_on_pick_up): 値が取得できませんでした"
      ;;
  esac

  _dozetap=$("$SETTINGS" get secure doze_tap_gesture 2>/dev/null)
  case "$_dozetap" in
    1)
      r_hit "タップジェスチャーでのドーズ表示 (doze_tap_gesture) = 1（有効です。画面タップでドーズ表示を起こす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "タップジェスチャーでのドーズ表示 (doze_tap_gesture) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "タップジェスチャーでのドーズ表示 (doze_tap_gesture): 値が取得できませんでした"
      ;;
  esac

  _dozedoubletap=$("$SETTINGS" get secure doze_pulse_on_double_tap 2>/dev/null)
  case "$_dozedoubletap" in
    1)
      r_hit "ダブルタップでのドーズ表示 (doze_pulse_on_double_tap) = 1（有効です。画面のダブルタップでドーズ表示を起こす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ダブルタップでのドーズ表示 (doze_pulse_on_double_tap) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ダブルタップでのドーズ表示 (doze_pulse_on_double_tap): 値が取得できませんでした"
      ;;
  esac

  _dozewakescreen=$("$SETTINGS" get secure doze_wake_screen_gesture 2>/dev/null)
  case "$_dozewakescreen" in
    1)
      r_hit "画面を起こすジェスチャーでのドーズ表示 (doze_wake_screen_gesture) = 1（有効です。画面を起こすジェスチャーでドーズ表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "画面を起こすジェスチャーでのドーズ表示 (doze_wake_screen_gesture) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "画面を起こすジェスチャーでのドーズ表示 (doze_wake_screen_gesture): 値が取得できませんでした"
      ;;
  esac

  _dozelongpress=$("$SETTINGS" get secure doze_pulse_on_long_press 2>/dev/null)
  case "$_dozelongpress" in
    1)
      r_hit "長押しでのドーズ表示 (doze_pulse_on_long_press) = 1（有効です。画面の長押しでドーズ表示を起こす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "長押しでのドーズ表示 (doze_pulse_on_long_press) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "長押しでのドーズ表示 (doze_pulse_on_long_press): 値が取得できませんでした"
      ;;
  esac

  _dozewakedisplay=$("$SETTINGS" get secure doze_wake_display_gesture 2>/dev/null)
  case "$_dozewakedisplay" in
    1)
      r_hit "画面表示を起こすジェスチャーでのドーズ表示 (doze_wake_display_gesture) = 1（有効です。画面表示を起こすジェスチャーでドーズ表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "画面表示を起こすジェスチャーでのドーズ表示 (doze_wake_display_gesture) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "画面表示を起こすジェスチャーでのドーズ表示 (doze_wake_display_gesture): 値が取得できませんでした"
      ;;
  esac

  _dozequickpickup=$("$SETTINGS" get secure doze_quick_pickup_gesture 2>/dev/null)
  case "$_dozequickpickup" in
    1)
      r_hit "クイックピックアップでのドーズ表示 (doze_quick_pickup_gesture) = 1（有効です。素早い持ち上げで画面表示を起こすジェスチャーの設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "クイックピックアップでのドーズ表示 (doze_quick_pickup_gesture) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "クイックピックアップでのドーズ表示 (doze_quick_pickup_gesture): 値が取得できませんでした"
      ;;
  esac

  _notifbadging=$("$SETTINGS" get secure notification_badging 2>/dev/null)
  case "$_notifbadging" in
    1)
      r_hit "通知バッジ表示 (notification_badging) = 1（有効です。ランチャーが通知バッジを表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "通知バッジ表示 (notification_badging) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "通知バッジ表示 (notification_badging): 値が取得できませんでした"
      ;;
  esac

  _silencegesture=$("$SETTINGS" get secure silence_gesture 2>/dev/null)
  case "$_silencegesture" in
    1)
      r_hit "サイレンスジェスチャー (silence_gesture) = 1（有効です。音を消すジェスチャーの設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "サイレンスジェスチャー (silence_gesture) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "サイレンスジェスチャー (silence_gesture): 値が取得できませんでした"
      ;;
  esac

  _cameradoubletwist=$("$SETTINGS" get secure camera_double_twist_to_flip_enabled 2>/dev/null)
  case "$_cameradoubletwist" in
    1)
      r_hit "カメラのダブルツイスト切り替え (camera_double_twist_to_flip_enabled) = 1（有効です。端末を2回ひねって前後カメラを切り替える設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "カメラのダブルツイスト切り替え (camera_double_twist_to_flip_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "カメラのダブルツイスト切り替え (camera_double_twist_to_flip_enabled): 値が取得できませんでした"
      ;;
  esac

  _contentcapture=$("$SETTINGS" get secure content_capture_enabled 2>/dev/null)
  case "$_contentcapture" in
    1)
      r_hit "コンテンツキャプチャ (content_capture_enabled) = 1（有効です。画面内容をキャプチャする機能の設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "コンテンツキャプチャ (content_capture_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "コンテンツキャプチャ (content_capture_enabled): 値が取得できませんでした"
      ;;
  esac

  _notificationbubbles=$("$SETTINGS" get secure notification_bubbles 2>/dev/null)
  case "$_notificationbubbles" in
    1)
      r_hit "通知バブル表示 (notification_bubbles) = 1（有効です。通知をバブルで表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "通知バブル表示 (notification_bubbles) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "通知バブル表示 (notification_bubbles): 値が取得できませんでした"
      ;;
  esac

  _incallnotif=$("$SETTINGS" get secure in_call_notification_enabled 2>/dev/null)
  case "$_incallnotif" in
    1)
      r_hit "通話中通知 (in_call_notification_enabled) = 1（有効です。通話中に通知音を鳴らす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "通話中通知 (in_call_notification_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "通話中通知 (in_call_notification_enabled): 値が取得できませんでした"
      ;;
  esac

  _notifsnooze=$("$SETTINGS" get secure show_notification_snooze 2>/dev/null)
  case "$_notifsnooze" in
    1)
      r_hit "通知スヌーズ表示 (show_notification_snooze) = 1（有効です。通知にスヌーズ選択肢を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "通知スヌーズ表示 (show_notification_snooze) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "通知スヌーズ表示 (show_notification_snooze): 値が取得できませんでした"
      ;;
  esac

  _tpback=$("$SETTINGS" get secure trackpad_gesture_back_enabled 2>/dev/null)
  case "$_tpback" in
    1)
      r_hit "トラックパッドの戻るジェスチャー (trackpad_gesture_back_enabled) = 1（有効です。トラックパッドの戻るジェスチャーが使える設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "トラックパッドの戻るジェスチャー (trackpad_gesture_back_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "トラックパッドの戻るジェスチャー (trackpad_gesture_back_enabled): 値が取得できませんでした"
      ;;
  esac

  _tphome=$("$SETTINGS" get secure trackpad_gesture_home_enabled 2>/dev/null)
  case "$_tphome" in
    1)
      r_hit "トラックパッドのホームジェスチャー (trackpad_gesture_home_enabled) = 1（有効です。トラックパッドのホームジェスチャーが使える設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "トラックパッドのホームジェスチャー (trackpad_gesture_home_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "トラックパッドのホームジェスチャー (trackpad_gesture_home_enabled): 値が取得できませんでした"
      ;;
  esac

  _tpover=$("$SETTINGS" get secure trackpad_gesture_overview_enabled 2>/dev/null)
  case "$_tpover" in
    1)
      r_hit "トラックパッドの概要ジェスチャー (trackpad_gesture_overview_enabled) = 1（有効です。トラックパッドの概要ジェスチャーが使える設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "トラックパッドの概要ジェスチャー (trackpad_gesture_overview_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "トラックパッドの概要ジェスチャー (trackpad_gesture_overview_enabled): 値が取得できませんでした"
      ;;
  esac

  _tpnotif=$("$SETTINGS" get secure trackpad_gesture_notification_enabled 2>/dev/null)
  case "$_tpnotif" in
    1)
      r_hit "トラックパッドの通知ジェスチャー (trackpad_gesture_notification_enabled) = 1（有効です。トラックパッドの通知ジェスチャーが使える設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "トラックパッドの通知ジェスチャー (trackpad_gesture_notification_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "トラックパッドの通知ジェスチャー (trackpad_gesture_notification_enabled): 値が取得できませんでした"
      ;;
  esac

  _astruct=$("$SETTINGS" get secure assist_structure_enabled 2>/dev/null)
  case "$_astruct" in
    1)
      r_hit "アシストへの画面コンテキスト送信 (assist_structure_enabled) = 1（有効です。現在のアプリの画面情報がアシストアプリへ送られる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アシストへの画面コンテキスト送信 (assist_structure_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アシストへの画面コンテキスト送信 (assist_structure_enabled): 値が取得できませんでした"
      ;;
  esac

  _ashot=$("$SETTINGS" get secure assist_screenshot_enabled 2>/dev/null)
  case "$_ashot" in
    1)
      r_hit "アシストへのスクリーンショット送信 (assist_screenshot_enabled) = 1（有効です。画面のスクリーンショットがアシストアプリへ送られる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アシストへのスクリーンショット送信 (assist_screenshot_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アシストへのスクリーンショット送信 (assist_screenshot_enabled): 値が取得できませんでした"
      ;;
  esac

  _adisc=$("$SETTINGS" get secure assist_disclosure_enabled 2>/dev/null)
  case "$_adisc" in
    1)
      r_hit "アシストへの画面送信の開示表示 (assist_disclosure_enabled) = 1（有効です。画面情報がアシストアプリへ送られる際に開示表示が行われる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アシストへの画面送信の開示表示 (assist_disclosure_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アシストへの画面送信の開示表示 (assist_disclosure_enabled): 値が取得できませんでした"
      ;;
  esac

  _evp=$("$SETTINGS" get secure enhanced_voice_privacy_enabled 2>/dev/null)
  case "$_evp" in
    1)
      r_hit "拡張音声プライバシー (enhanced_voice_privacy_enabled) = 1（有効です。拡張音声プライバシーモードが有効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "拡張音声プライバシー (enhanced_voice_privacy_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "拡張音声プライバシー (enhanced_voice_privacy_enabled): 値が取得できませんでした"
      ;;
  esac

  _agsa=$("$SETTINGS" get secure assist_gesture_silence_alerts_enabled 2>/dev/null)
  case "$_agsa" in
    1)
      r_hit "アシストジェスチャーによるアラート消音 (assist_gesture_silence_alerts_enabled) = 1（有効です。アシストジェスチャーでアラートを消音する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アシストジェスチャーによるアラート消音 (assist_gesture_silence_alerts_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アシストジェスチャーによるアラート消音 (assist_gesture_silence_alerts_enabled): 値が取得できませんでした"
      ;;
  esac

  _agw=$("$SETTINGS" get secure assist_gesture_wake_enabled 2>/dev/null)
  case "$_agw" in
    1)
      r_hit "アシストジェスチャーによる画面復帰 (assist_gesture_wake_enabled) = 1（有効です。アシストジェスチャーで端末を起こす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アシストジェスチャーによる画面復帰 (assist_gesture_wake_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アシストジェスチャーによる画面復帰 (assist_gesture_wake_enabled): 値が取得できませんでした"
      ;;
  esac

  _atg=$("$SETTINGS" get secure assist_touch_gesture_enabled 2>/dev/null)
  case "$_atg" in
    1)
      r_hit "アシストのタッチジェスチャー (assist_touch_gesture_enabled) = 1（有効です。タッチジェスチャーでアシストを起動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アシストのタッチジェスチャー (assist_touch_gesture_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アシストのタッチジェスチャー (assist_touch_gesture_enabled): 値が取得できませんでした"
      ;;
  esac

  _searchentry=$("$SETTINGS" get secure search_all_entrypoints_enabled 2>/dev/null)
  case "$_searchentry" in
    ""|null)
      r_clear "全エントリポイントからの検索起動 (search_all_entrypoints_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "全エントリポイントからの検索起動 (search_all_entrypoints_enabled) = ${_searchentry}（全エントリポイントからの検索起動の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _visualquery=$("$SETTINGS" get secure visual_query_accessibility_detection_enabled 2>/dev/null)
  case "$_visualquery" in
    ""|null)
      r_clear "Visual Queryのユーザー補助検出 (visual_query_accessibility_detection_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Visual Queryのユーザー補助検出 (visual_query_accessibility_detection_enabled) = ${_visualquery}（Visual Queryのユーザー補助検出の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _ondeviceintel=$("$SETTINGS" get secure on_device_intelligence_unbind_timeout_ms 2>/dev/null)
  case "$_ondeviceintel" in
    ""|null)
      r_clear "オンデバイスインテリジェンスのアンバインドタイムアウト (on_device_intelligence_unbind_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "オンデバイスインテリジェンスのアンバインドタイムアウト (on_device_intelligence_unbind_timeout_ms) = ${_ondeviceintel}（オンデバイスインテリジェンスのアンバインドタイムアウトの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _ondeviceidle=$("$SETTINGS" get secure on_device_intelligence_idle_timeout_ms 2>/dev/null)
  case "$_ondeviceidle" in
    ""|null)
      r_clear "オンデバイスインテリジェンスのアイドルタイムアウト (on_device_intelligence_idle_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "オンデバイスインテリジェンスのアイドルタイムアウト (on_device_intelligence_idle_timeout_ms) = ${_ondeviceidle}（オンデバイスインテリジェンスのアイドルタイムアウトの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _ondeviceinfer=$("$SETTINGS" get secure on_device_inference_unbind_timeout_ms 2>/dev/null)
  case "$_ondeviceinfer" in
    ""|null)
      r_clear "オンデバイス推論のアンバインドタイムアウト (on_device_inference_unbind_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "オンデバイス推論のアンバインドタイムアウト (on_device_inference_unbind_timeout_ms) = ${_ondeviceinfer}（オンデバイス推論のアンバインドタイムアウトの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _assistlearn=$("$SETTINGS" get secure reminder_exp_learning_time_elapsed 2>/dev/null)
  case "$_assistlearn" in
    ""|null)
      r_clear "アシストハンドルの学習経過時間 (reminder_exp_learning_time_elapsed) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アシストハンドルの学習経過時間 (reminder_exp_learning_time_elapsed) = ${_assistlearn}（アシストハンドルが有効だった時間の累計が保存されています）" "CAT_DEV"
      ;;
  esac

  _assistcount=$("$SETTINGS" get secure reminder_exp_learning_event_count 2>/dev/null)
  case "$_assistcount" in
    ""|null)
      r_clear "アシストハンドルの学習イベント回数 (reminder_exp_learning_event_count) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アシストハンドルの学習イベント回数 (reminder_exp_learning_event_count) = ${_assistcount}（タッチジェスチャーでアシストが起動された回数の累計が保存されています）" "CAT_DEV"
      ;;
  esac

  _alph=$("$SETTINGS" get secure assist_long_press_home_enabled 2>/dev/null)
  case "$_alph" in
    1)
      r_hit "ホームボタン長押しによるアシスト起動 (assist_long_press_home_enabled) = 1（有効です。ホームボタンの長押しでアシストを起動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ホームボタン長押しによるアシスト起動 (assist_long_press_home_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ホームボタン長押しによるアシスト起動 (assist_long_press_home_enabled): 値が取得できませんでした"
      ;;
  esac

  _sd=$("$SETTINGS" get secure suppress_doze 2>/dev/null)
  case "$_sd" in
    1)
      r_hit "ドーズ抑制 (suppress_doze) = 1（有効です。現在のドーズ設定を抑制してドーズを無効化する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ドーズ抑制 (suppress_doze) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ドーズ抑制 (suppress_doze): 値が取得できませんでした"
      ;;
  esac

  _agsc=$("$SETTINGS" get secure assist_gesture_setup_complete 2>/dev/null)
  case "$_agsc" in
    1)
      r_hit "アシストジェスチャーの遅延セットアップ完了 (assist_gesture_setup_complete) = 1（完了です。アシストジェスチャーの遅延セットアップが完了している状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "アシストジェスチャーの遅延セットアップ完了 (assist_gesture_setup_complete) = 0（未完了です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アシストジェスチャーの遅延セットアップ完了 (assist_gesture_setup_complete): 値が取得できませんでした"
      ;;
  esac

  _lswtl=$("$SETTINGS" get secure lock_screen_when_trust_lost 2>/dev/null)
  case "$_lswtl" in
    1)
      r_hit "信頼喪失時の画面ロック (lock_screen_when_trust_lost) = 1（有効です。信頼が失われた時に画面をロックする設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "信頼喪失時の画面ロック (lock_screen_when_trust_lost) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "信頼喪失時の画面ロック (lock_screen_when_trust_lost): 値が取得できませんでした"
      ;;
  esac

  _dwbe=$("$SETTINGS" get secure display_white_balance_enabled 2>/dev/null)
  case "$_dwbe" in
    1)
      r_hit "ディスプレイのホワイトバランス (display_white_balance_enabled) = 1（有効です。ディスプレイのホワイトバランスが有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ディスプレイのホワイトバランス (display_white_balance_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ディスプレイのホワイトバランス (display_white_balance_enabled): 値が取得できませんでした"
      ;;
  esac

  _cgd=$("$SETTINGS" get secure camera_gesture_disabled 2>/dev/null)
  case "$_cgd" in
    1)
      r_hit "カメラ起動ジェスチャーの無効化 (camera_gesture_disabled) = 1（無効化されています。カメラを起動するジェスチャーがオフになっている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "カメラ起動ジェスチャーの無効化 (camera_gesture_disabled) = 0（無効化されていません）" "CAT_DEV"
      ;;
    *)
      r_unknown "カメラ起動ジェスチャーの無効化 (camera_gesture_disabled): 値が取得できませんでした"
      ;;
  esac

  _awen=$("$SETTINGS" get secure aware_enabled 2>/dev/null)
  case "$_awen" in
    1)
      r_hit "Aware機能の有効状態 (aware_enabled) = 1（有効です。周囲の状況を検知するAware機能が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "Aware機能の有効状態 (aware_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Aware機能の有効状態 (aware_enabled): 値が取得できませんでした"
      ;;
  esac

  _awlock=$("$SETTINGS" get secure aware_lock_enabled 2>/dev/null)
  case "$_awlock" in
    1)
      r_hit "Awareロックの有効状態 (aware_lock_enabled) = 1（有効です。Awareによるロックが有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "Awareロックの有効状態 (aware_lock_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Awareロックの有効状態 (aware_lock_enabled): 値が取得できませんでした"
      ;;
  esac

  _tapg=$("$SETTINGS" get secure tap_gesture 2>/dev/null)
  case "$_tapg" in
    1)
      r_hit "タップジェスチャーの有効状態 (tap_gesture) = 1（有効です。タップジェスチャーが有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "タップジェスチャーの有効状態 (tap_gesture) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "タップジェスチャーの有効状態 (tap_gesture): 値が取得できませんでした"
      ;;
  esac

  _flash=$("$SETTINGS" get secure flashlight_enabled 2>/dev/null)
  case "$_flash" in
    1)
      r_hit "フラッシュライトの有効状態 (flashlight_enabled) = 1（有効です。フラッシュライトが点灯している状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "フラッシュライトの有効状態 (flashlight_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "フラッシュライトの有効状態 (flashlight_enabled): 値が取得できませんでした"
      ;;
  esac

  _biokg=$("$SETTINGS" get secure biometric_keyguard_enabled 2>/dev/null)
  case "$_biokg" in
    1)
      r_hit "生体認証のキーガード利用 (biometric_keyguard_enabled) = 1（有効です。生体認証がキーガードで許可されている状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "生体認証のキーガード利用 (biometric_keyguard_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "生体認証のキーガード利用 (biometric_keyguard_enabled): 値が取得できませんでした"
      ;;
  esac

  _spatial=$("$SETTINGS" get secure spatial_audio_enabled 2>/dev/null)
  case "$_spatial" in
    1)
      r_hit "空間オーディオの有効状態 (spatial_audio_enabled) = 1（有効です。空間オーディオが有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "空間オーディオの有効状態 (spatial_audio_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "空間オーディオの有効状態 (spatial_audio_enabled): 値が取得できませんでした"
      ;;
  esac

  _tty=$("$SETTINGS" get secure tty_mode_enabled 2>/dev/null)
  case "$_tty" in
    1)
      r_hit "TTYモードの有効状態 (tty_mode_enabled) = 1（有効です。TTYモードが有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "TTYモードの有効状態 (tty_mode_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "TTYモードの有効状態 (tty_mode_enabled): 値が取得できませんでした"
      ;;
  esac

  _faceapp=$("$SETTINGS" get secure face_unlock_app_enabled 2>/dev/null)
  case "$_faceapp" in
    1)
      r_hit "アプリ向け顔認証の有効状態 (face_unlock_app_enabled) = 1（有効です。アプリ向け顔認証が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "アプリ向け顔認証の有効状態 (face_unlock_app_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アプリ向け顔認証の有効状態 (face_unlock_app_enabled): 値が取得できませんでした"
      ;;
  esac

  _bioapp=$("$SETTINGS" get secure biometric_app_enabled 2>/dev/null)
  case "$_bioapp" in
    1)
      r_hit "アプリ向け生体認証の有効状態 (biometric_app_enabled) = 1（有効です。アプリ向け生体認証が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "アプリ向け生体認証の有効状態 (biometric_app_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アプリ向け生体認証の有効状態 (biometric_app_enabled): 値が取得できませんでした"
      ;;
  esac

  _uitrans=$("$SETTINGS" get secure ui_translation_enabled 2>/dev/null)
  case "$_uitrans" in
    1)
      r_hit "UI翻訳の有効状態 (ui_translation_enabled) = 1（有効です。UI翻訳が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "UI翻訳の有効状態 (ui_translation_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "UI翻訳の有効状態 (ui_translation_enabled): 値が取得できませんでした"
      ;;
  esac

  _communal=$("$SETTINGS" get secure communal_mode_enabled 2>/dev/null)
  case "$_communal" in
    1)
      r_hit "コミューナルモードの有効状態 (communal_mode_enabled) = 1（有効です。コミューナルモードが許可された状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "コミューナルモードの有効状態 (communal_mode_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "コミューナルモードの有効状態 (communal_mode_enabled): 値が取得できませんでした"
      ;;
  esac

  _sfpsauth=$("$SETTINGS" get secure sfps_performant_auth_enabled_v2 2>/dev/null)
  case "$_sfpsauth" in
    1)
      r_hit "サイド指紋センサーの高性能認証の有効状態 (sfps_performant_auth_enabled_v2) = 1（有効です。サイド指紋センサーで高性能認証が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "サイド指紋センサーの高性能認証の有効状態 (sfps_performant_auth_enabled_v2) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "サイド指紋センサーの高性能認証の有効状態 (sfps_performant_auth_enabled_v2): 値が取得できませんでした"
      ;;
  esac

  _biovirt=$("$SETTINGS" get secure biometric_virtual_enabled 2>/dev/null)
  case "$_biovirt" in
    1)
      r_hit "生体認証仮想センサーの有効状態 (biometric_virtual_enabled) = 1（有効です。生体認証の仮想センサーが有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "生体認証仮想センサーの有効状態 (biometric_virtual_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "生体認証仮想センサーの有効状態 (biometric_virtual_enabled): 値が取得できませんでした"
      ;;
  esac

  _bkprestore=$("$SETTINGS" get secure backup_auto_restore 2>/dev/null)
  case "$_bkprestore" in
    1)
      r_hit "バックアップの自動復元の有効状態 (backup_auto_restore) = 1（有効です。インストール時にバックアップからアプリデータが自動復元される状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "バックアップの自動復元の有効状態 (backup_auto_restore) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "バックアップの自動復元の有効状態 (backup_auto_restore): 値が取得できませんでした"
      ;;
  esac

  _bkpsched=$("$SETTINGS" get secure backup_scheduling_enabled 2>/dev/null)
  case "$_bkpsched" in
    1)
      r_hit "バックアップスケジューリングの有効状態 (backup_scheduling_enabled) = 1（有効です。フレームワークのバックアップスケジューリングが有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "バックアップスケジューリングの有効状態 (backup_scheduling_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "バックアップスケジューリングの有効状態 (backup_scheduling_enabled): 値が取得できませんでした"
      ;;
  esac

  _instantapps=$("$SETTINGS" get secure instant_apps_enabled 2>/dev/null)
  case "$_instantapps" in
    1)
      r_hit "インスタントアプリの有効状態 (instant_apps_enabled) = 1（有効です。WebアクションAPIが有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "インスタントアプリの有効状態 (instant_apps_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "インスタントアプリの有効状態 (instant_apps_enabled): 値が取得できませんでした"
      ;;
  esac

  _lockweather=$("$SETTINGS" get secure lockscreen_weather_enabled 2>/dev/null)
  case "$_lockweather" in
    1)
      r_hit "ロック画面の天気表示の有効状態 (lockscreen_weather_enabled) = 1（有効です。ロック画面に天気が表示される状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面の天気表示の有効状態 (lockscreen_weather_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面の天気表示の有効状態 (lockscreen_weather_enabled): 値が取得できませんでした"
      ;;
  esac

  _rotsuggest=$("$SETTINGS" get secure show_rotation_suggestions 2>/dev/null)
  case "$_rotsuggest" in
    1)
      r_hit "回転提案表示の有効状態 (show_rotation_suggestions) = 1（有効です。回転ロック中にSystem UIへ回転提案が送られる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "回転提案表示の有効状態 (show_rotation_suggestions) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "回転提案表示の有効状態 (show_rotation_suggestions): 値が取得できませんでした"
      ;;
  esac

  _skiphints=$("$SETTINGS" get secure skip_first_use_hints 2>/dev/null)
  case "$_skiphints" in
    1)
      r_hit "初回ヒント省略の有効状態 (skip_first_use_hints) = 1（有効です。アプリが初回起動時の案内ヒントを省略する状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "初回ヒント省略の有効状態 (skip_first_use_hints) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "初回ヒント省略の有効状態 (skip_first_use_hints): 値が取得できませんでした"
      ;;
  esac

  _lockremote=$("$SETTINGS" get secure lock_screen_allow_remote_input 2>/dev/null)
  case "$_lockremote" in
    1)
      r_hit "ロック画面でのリモート入力許可状態 (lock_screen_allow_remote_input) = 1（有効です。ロックを解除せずに通知へリモート入力できる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面でのリモート入力許可状態 (lock_screen_allow_remote_input) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面でのリモート入力許可状態 (lock_screen_allow_remote_input): 値が取得できませんでした"
      ;;
  esac

  _sshome=$("$SETTINGS" get secure screensaver_home_controls_enabled 2>/dev/null)
  case "$_sshome" in
    1)
      r_hit "スクリーンセーバーでのホームコントロール表示の有効状態 (screensaver_home_controls_enabled) = 1（有効です。スクリーンセーバー上にホームコントロールが表示される状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "スクリーンセーバーでのホームコントロール表示の有効状態 (screensaver_home_controls_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "スクリーンセーバーでのホームコントロール表示の有効状態 (screensaver_home_controls_enabled): 値が取得できませんでした"
      ;;
  esac

  _medialock=$("$SETTINGS" get secure media_controls_lock_screen 2>/dev/null)
  case "$_medialock" in
    1)
      r_hit "ロック画面でのメディアコントロール表示の有効状態 (media_controls_lock_screen) = 1（有効です。ロック画面にメディアコントロールが表示される状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面でのメディアコントロール表示の有効状態 (media_controls_lock_screen) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面でのメディアコントロール表示の有効状態 (media_controls_lock_screen): 値が取得できませんでした"
      ;;
  esac

  _notifrtl=$("$SETTINGS" get secure notification_dismiss_rtl 2>/dev/null)
  case "$_notifrtl" in
    1)
      r_hit "通知の右から左へのスワイプ消去の有効状態 (notification_dismiss_rtl) = 1（有効です。通知が右から左へのスワイプで消去される状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "通知の右から左へのスワイプ消去の有効状態 (notification_dismiss_rtl) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "通知の右から左へのスワイプ消去の有効状態 (notification_dismiss_rtl): 値が取得できませんでした"
      ;;
  esac

  _camrotate=$("$SETTINGS" get secure camera_autorotate 2>/dev/null)
  case "$_camrotate" in
    1)
      r_hit "カメラベース自動回転の有効状態 (camera_autorotate) = 1（有効です。カメラベースの自動回転が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "カメラベース自動回転の有効状態 (camera_autorotate) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "カメラベース自動回転の有効状態 (camera_autorotate): 値が取得できませんでした"
      ;;
  esac

  _adaptchg=$("$SETTINGS" get secure adaptive_charging_enabled 2>/dev/null)
  case "$_adaptchg" in
    1)
      r_hit "アダプティブ充電の有効状態 (adaptive_charging_enabled) = 1（有効です。アダプティブ充電が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "アダプティブ充電の有効状態 (adaptive_charging_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アダプティブ充電の有効状態 (adaptive_charging_enabled): 値が取得できませんでした"
      ;;
  esac

  _usersetup=$("$SETTINGS" get secure user_setup_complete 2>/dev/null)
  case "$_usersetup" in
    1)
      r_hit "ユーザーセットアップ完了状態 (user_setup_complete) = 1（完了です。セットアップウィザードが完了している状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ユーザーセットアップ完了状態 (user_setup_complete) = 0（未完了です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ユーザーセットアップ完了状態 (user_setup_complete): 値が取得できませんでした"
      ;;
  esac

  _nightdisp=$("$SETTINGS" get secure night_display_activated 2>/dev/null)
  case "$_nightdisp" in
    1)
      r_hit "ナイトモード（夜間モード）表示の有効状態 (night_display_activated) = 1（有効です。ナイトモード表示が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ナイトモード（夜間モード）表示の有効状態 (night_display_activated) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ナイトモード（夜間モード）表示の有効状態 (night_display_activated): 値が取得できませんでした"
      ;;
  esac

  _camdtap=$("$SETTINGS" get secure camera_double_tap_power_gesture_disabled 2>/dev/null)
  case "$_camdtap" in
    1)
      r_hit "電源ボタン2回押しによるカメラ起動ジェスチャーの無効化状態 (camera_double_tap_power_gesture_disabled) = 1（無効化です。画面オフ時に電源ボタンを2回押してカメラを起動するジェスチャーが無効化されている状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "電源ボタン2回押しによるカメラ起動ジェスチャーの無効化状態 (camera_double_tap_power_gesture_disabled) = 0（有効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "電源ボタン2回押しによるカメラ起動ジェスチャーの無効化状態 (camera_double_tap_power_gesture_disabled): 値が取得できませんでした"
      ;;
  esac

  _facekg=$("$SETTINGS" get secure face_unlock_dismisses_keyguard 2>/dev/null)
  case "$_facekg" in
    1)
      r_hit "顔認証によるキーガード解除の有効状態 (face_unlock_dismisses_keyguard) = 1（有効です。顔認証でキーガードが解除される状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "顔認証によるキーガード解除の有効状態 (face_unlock_dismisses_keyguard) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "顔認証によるキーガード解除の有効状態 (face_unlock_dismisses_keyguard): 値が取得できませんでした"
      ;;
  esac

  _rbc=$("$SETTINGS" get secure reduce_bright_colors_activated 2>/dev/null)
  case "$_rbc" in
    1)
      r_hit "明るさ低減（Reduce Bright Colors）の有効状態 (reduce_bright_colors_activated) = 1（有効です。色調整による明るさ低減が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "明るさ低減（Reduce Bright Colors）の有効状態 (reduce_bright_colors_activated) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "明るさ低減（Reduce Bright Colors）の有効状態 (reduce_bright_colors_activated): 値が取得できませんでした"
      ;;
  esac

  _rbcp=$("$SETTINGS" get secure reduce_bright_colors_persist_across_reboots 2>/dev/null)
  case "$_rbcp" in
    1)
      r_hit "明るさ低減（Reduce Bright Colors）の再起動後も維持する設定 (reduce_bright_colors_persist_across_reboots) = 1（有効です。再起動後も明るさ低減が維持される状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "明るさ低減（Reduce Bright Colors）の再起動後も維持する設定 (reduce_bright_colors_persist_across_reboots) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "明るさ低減（Reduce Bright Colors）の再起動後も維持する設定 (reduce_bright_colors_persist_across_reboots): 値が取得できませんでした"
      ;;
  esac

  _dlc=$("$SETTINGS" get secure lockscreen_use_double_line_clock 2>/dev/null)
  case "$_dlc" in
    1)
      r_hit "ロック画面の2行時計表示の有効状態 (lockscreen_use_double_line_clock) = 1（有効です。ロック画面の時計が2行表示になる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面の2行時計表示の有効状態 (lockscreen_use_double_line_clock) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面の2行時計表示の有効状態 (lockscreen_use_double_line_clock): 値が取得できませんでした"
      ;;
  esac

  _svi=$("$SETTINGS" get secure status_bar_show_vibrate_icon 2>/dev/null)
  case "$_svi" in
    1)
      r_hit "ステータスバーのバイブレーションアイコン表示の有効状態 (status_bar_show_vibrate_icon) = 1（有効です。バイブレーションアイコンがステータスバーに表示される状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ステータスバーのバイブレーションアイコン表示の有効状態 (status_bar_show_vibrate_icon) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ステータスバーのバイブレーションアイコン表示の有効状態 (status_bar_show_vibrate_icon): 値が取得できませんでした"
      ;;
  esac

  _tusc=$("$SETTINGS" get secure tv_user_setup_complete 2>/dev/null)
  case "$_tusc" in
    1)
      r_hit "TVユーザーセットアップ完了の状態 (tv_user_setup_complete) = 1（完了です。TVデバイスでセットアップウィザードによるユーザー設定が完了している状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "TVユーザーセットアップ完了の状態 (tv_user_setup_complete) = 0（未完了です）" "CAT_DEV"
      ;;
    *)
      r_unknown "TVユーザーセットアップ完了の状態 (tv_user_setup_complete): 値が取得できませんでした"
      ;;
  esac

  _lael=$("$SETTINGS" get secure lock_to_app_exit_locked 2>/dev/null)
  case "$_lael" in
    1)
      r_hit "アプリ固定終了時のキーガードロックの有効状態 (lock_to_app_exit_locked) = 1（有効です。アプリ固定を終了するとキーガードがロックされる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "アプリ固定終了時のキーガードロックの有効状態 (lock_to_app_exit_locked) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アプリ固定終了時のキーガードロックの有効状態 (lock_to_app_exit_locked): 値が取得できませんでした"
      ;;
  esac

  _tgqs=$("$SETTINGS" get secure trackpad_gesture_quick_switch_enabled 2>/dev/null)
  case "$_tgqs" in
    1)
      r_hit "トラックパッドのクイック切替ジェスチャーの有効状態 (trackpad_gesture_quick_switch_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "トラックパッドのクイック切替ジェスチャーの有効状態 (trackpad_gesture_quick_switch_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "トラックパッドのクイック切替ジェスチャーの有効状態 (trackpad_gesture_quick_switch_enabled): 値が取得できませんでした"
      ;;
  esac

  _nbkm=$("$SETTINGS" get secure nav_bar_kids_mode 2>/dev/null)
  case "$_nbkm" in
    1)
      r_hit "ナビゲーションバーのキッズモードの有効状態 (nav_bar_kids_mode) = 1（有効です。端末がキッズナビゲーションモードになっている状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ナビゲーションバーのキッズモードの有効状態 (nav_bar_kids_mode) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ナビゲーションバーのキッズモードの有効状態 (nav_bar_kids_mode): 値が取得できませんでした"
      ;;
  esac

  _astk=$("$SETTINGS" get secure accessibility_sticky_keys 2>/dev/null)
  case "$_astk" in
    1)
      r_hit "物理キーボードのスティッキーキーの有効状態 (accessibility_sticky_keys) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "物理キーボードのスティッキーキーの有効状態 (accessibility_sticky_keys) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "物理キーボードのスティッキーキーの有効状態 (accessibility_sticky_keys): 値が取得できませんでした"
      ;;
  esac

  _amke=$("$SETTINGS" get secure accessibility_mouse_keys_enabled 2>/dev/null)
  case "$_amke" in
    1)
      r_hit "物理キーボードのマウスキーの有効状態 (accessibility_mouse_keys_enabled) = 1（有効です。物理キーボードのキーでマウスポインタを操作できる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "物理キーボードのマウスキーの有効状態 (accessibility_mouse_keys_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "物理キーボードのマウスキーの有効状態 (accessibility_mouse_keys_enabled): 値が取得できませんでした"
      ;;
  esac

  _abke=$("$SETTINGS" get secure accessibility_bounce_keys 2>/dev/null)
  case "$_abke" in
    0)
      r_clear "物理キーボードのバウンスキーの有効状態 (accessibility_bounce_keys) = 0（無効です）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "物理キーボードのバウンスキーの有効状態 (accessibility_bounce_keys): 値が取得できませんでした"
      ;;
    *)
      r_hit "物理キーボードのバウンスキーの有効状態 (accessibility_bounce_keys) = $_abke（有効です。同じキーの再押下を無視する閾値ミリ秒です）" "CAT_DEV"
      ;;
  esac

  _askey=$("$SETTINGS" get secure accessibility_slow_keys 2>/dev/null)
  case "$_askey" in
    0)
      r_clear "物理キーボードのスローキーの有効状態 (accessibility_slow_keys) = 0（無効です）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "物理キーボードのスローキーの有効状態 (accessibility_slow_keys): 値が取得できませんでした"
      ;;
    *)
      r_hit "物理キーボードのスローキーの有効状態 (accessibility_slow_keys) = $_askey（有効です。キーを押し続ける必要がある閾値ミリ秒です）" "CAT_DEV"
      ;;
  esac

  _aiut=$("$SETTINGS" get secure accessibility_interactive_ui_timeout_ms 2>/dev/null)
  case "$_aiut" in
    0)
      r_clear "インタラクティブUIの推奨タイムアウト (accessibility_interactive_ui_timeout_ms) = 0（未設定です。システム既定が使われます）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "インタラクティブUIの推奨タイムアウト (accessibility_interactive_ui_timeout_ms): 値が取得できませんでした"
      ;;
    *)
      r_hit "インタラクティブUIの推奨タイムアウト (accessibility_interactive_ui_timeout_ms) = $_aiut（設定されています。操作が必要なコントロールの推奨表示時間ミリ秒です）" "CAT_DEV"
      ;;
  esac

  _aniut=$("$SETTINGS" get secure accessibility_non_interactive_ui_timeout_ms 2>/dev/null)
  case "$_aniut" in
    0)
      r_clear "非インタラクティブUIの推奨タイムアウト (accessibility_non_interactive_ui_timeout_ms) = 0（未設定です。システム既定が使われます）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "非インタラクティブUIの推奨タイムアウト (accessibility_non_interactive_ui_timeout_ms): 値が取得できませんでした"
      ;;
    *)
      r_hit "非インタラクティブUIの推奨タイムアウト (accessibility_non_interactive_ui_timeout_ms) = $_aniut（設定されています。操作が不要なコントロールの推奨表示時間ミリ秒です）" "CAT_DEV"
      ;;
  esac

  _amm=$("$SETTINGS" get secure accessibility_magnification_mode 2>/dev/null)
  case "$_amm" in
    0)
      r_clear "画面拡大のモード (accessibility_magnification_mode) = 0（拡大モードなしです）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "画面拡大のモード (accessibility_magnification_mode): 値が取得できませんでした"
      ;;
    *)
      r_hit "画面拡大のモード (accessibility_magnification_mode) = $_amm（設定されています。1=全画面／2=ウィンドウ／3=両方の拡大モードです）" "CAT_DEV"
      ;;
  esac

  _amc=$("$SETTINGS" get secure accessibility_magnification_capability 2>/dev/null)
  case "$_amc" in
    0)
      r_clear "画面拡大の対応範囲 (accessibility_magnification_capability) = 0（対応する拡大モードなしです）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "画面拡大の対応範囲 (accessibility_magnification_capability): 値が取得できませんでした"
      ;;
    *)
      r_hit "画面拡大の対応範囲 (accessibility_magnification_capability) = $_amc（設定されています。対応する拡大モードのビットマスクです）" "CAT_DEV"
      ;;
  esac

  _amtt=$("$SETTINGS" get secure accessibility_magnification_two_finger_triple_tap_enabled 2>/dev/null)
  case "$_amtt" in
    1)
      r_hit "画面拡大の2本指トリプルタップ起動 (accessibility_magnification_two_finger_triple_tap_enabled) = 1（有効です。2本指のトリプルタップで画面拡大を起動できます）" "CAT_DEV"
      ;;
    0)
      r_clear "画面拡大の2本指トリプルタップ起動 (accessibility_magnification_two_finger_triple_tap_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "画面拡大の2本指トリプルタップ起動 (accessibility_magnification_two_finger_triple_tap_enabled): 値が取得できませんでした"
      ;;
  esac

  _asfp=$("$SETTINGS" get secure accessibility_single_finger_panning_enabled 2>/dev/null)
  case "$_asfp" in
    1)
      r_hit "画面拡大の1本指パンニング (accessibility_single_finger_panning_enabled) = 1（有効です。拡大中に1本指で表示範囲を移動できます）" "CAT_DEV"
      ;;
    0)
      r_clear "画面拡大の1本指パンニング (accessibility_single_finger_panning_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "画面拡大の1本指パンニング (accessibility_single_finger_panning_enabled): 値が取得できませんでした"
      ;;
  esac

  _lpt=$("$SETTINGS" get secure long_press_timeout 2>/dev/null)
  case "$_lpt" in
    400)
      r_clear "長押しタイムアウト (long_press_timeout) = 400（既定値のままです）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "長押しタイムアウト (long_press_timeout): 値が取得できませんでした"
      ;;
    *)
      r_hit "長押しタイムアウト (long_press_timeout) = $_lpt（既定値400ミリ秒から変更されています。長押しと判定されるまでの時間ミリ秒です）" "CAT_DEV"
      ;;
  esac

  _adlz=$("$SETTINGS" get secure accessibility_display_daltonizer 2>/dev/null)
  case "$_adlz" in
    -1)
      r_clear "色補正の種類 (accessibility_display_daltonizer) = -1（無効です）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "色補正の種類 (accessibility_display_daltonizer): 値が取得できませんでした"
      ;;
    *)
      r_hit "色補正の種類 (accessibility_display_daltonizer) = $_adlz（色補正の種類が設定されています。0=モノクロ／11・12・13=色覚特性ごとの補正です）" "CAT_DEV"
      ;;
  esac

  _fic=$("$SETTINGS" get secure accessibility_force_invert_color_enabled 2>/dev/null)
  case "$_fic" in
    1)
      r_hit "色の強制反転 (accessibility_force_invert_color_enabled) = 1（有効です。ダークテーマ非対応アプリの色を強制的に反転する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "色の強制反転 (accessibility_force_invert_color_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "色の強制反転 (accessibility_force_invert_color_enabled): 値が取得できませんでした"
      ;;
  esac

  _spk=$("$SETTINGS" get secure accessibility_speak_password 2>/dev/null)
  case "$_spk" in
    1)
      r_hit "パスワードの読み上げ (accessibility_speak_password) = 1（有効です。ユーザー補助モードでパスワードを読み上げる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "パスワードの読み上げ (accessibility_speak_password) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "パスワードの読み上げ (accessibility_speak_password): 値が取得できませんでした"
      ;;
  esac

  _fms=$("$SETTINGS" get secure accessibility_floating_menu_size 2>/dev/null)
  case "$_fms" in
    1)
      r_hit "フローティングメニューのサイズ (accessibility_floating_menu_size) = 1（大サイズです。ユーザー補助フローティングメニューの大きさの設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "フローティングメニューのサイズ (accessibility_floating_menu_size) = 0（小サイズです）" "CAT_DEV"
      ;;
    *)
      r_unknown "フローティングメニューのサイズ (accessibility_floating_menu_size): 値が取得できませんでした"
      ;;
  esac

  _fmi=$("$SETTINGS" get secure accessibility_floating_menu_icon_type 2>/dev/null)
  case "$_fmi" in
    1)
      r_hit "フローティングメニューのアイコン種別 (accessibility_floating_menu_icon_type) = 1（半円タイプです。ユーザー補助フローティングメニューのアイコン形状の設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "フローティングメニューのアイコン種別 (accessibility_floating_menu_icon_type) = 0（全円タイプです）" "CAT_DEV"
      ;;
    *)
      r_unknown "フローティングメニューのアイコン種別 (accessibility_floating_menu_icon_type): 値が取得できませんでした"
      ;;
  esac

  _ipb=$("$SETTINGS" get secure incall_power_button_behavior 2>/dev/null)
  case "$_ipb" in
    2)
      r_hit "通話中の電源ボタンの動作 (incall_power_button_behavior) = 2（電源ボタンで通話を終了します。通話中の電源ボタン動作の設定です）" "CAT_DEV"
      ;;
    1)
      r_clear "通話中の電源ボタンの動作 (incall_power_button_behavior) = 1（電源ボタンで画面をオフにします）" "CAT_DEV"
      ;;
    *)
      r_unknown "通話中の電源ボタンの動作 (incall_power_button_behavior): 値が取得できませんでした"
      ;;
  esac

  _lpv=$("$SETTINGS" get secure lock_pattern_visible_pattern 2>/dev/null)
  case "$_lpv" in
    1)
      r_hit "ロックパターンの可視性 (lock_pattern_visible_pattern) = 1（入力したパターンが見える設定です。画面ロックのパターン表示の設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロックパターンの可視性 (lock_pattern_visible_pattern) = 0（入力したパターンが見えません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロックパターンの可視性 (lock_pattern_visible_pattern): 値が取得できませんでした"
      ;;
  esac

  _ibb=$("$SETTINGS" get secure incall_back_button_behavior 2>/dev/null)
  case "$_ibb" in
    1)
      r_hit "通話中の戻るボタンの動作 (incall_back_button_behavior) = 1（戻るボタンで通話を終了します。通話中の戻るボタン動作の設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "通話中の戻るボタンの動作 (incall_back_button_behavior) = 0（戻るボタンは通常の動作をします）" "CAT_DEV"
      ;;
    *)
      r_unknown "通話中の戻るボタンの動作 (incall_back_button_behavior): 値が取得できませんでした"
      ;;
  esac

  _sbn=$("$SETTINGS" get secure swipe_bottom_to_notification_enabled 2>/dev/null)
  case "$_sbn" in
    1)
      r_hit "下端スワイプで通知を開く (swipe_bottom_to_notification_enabled) = 1（画面下端のスワイプで通知シェードを開く設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "下端スワイプで通知を開く (swipe_bottom_to_notification_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "下端スワイプで通知を開く (swipe_bottom_to_notification_enabled): 値が取得できませんでした"
      ;;
  esac

  _gdao=$("$SETTINGS" get secure game_dashboard_always_on 2>/dev/null)
  case "$_gdao" in
    1)
      r_hit "ゲームダッシュボードの常時表示 (game_dashboard_always_on) = 1（全てのゲームでゲームダッシュボードのショートカットを常時表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ゲームダッシュボードの常時表示 (game_dashboard_always_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ゲームダッシュボードの常時表示 (game_dashboard_always_on): 値が取得できませんでした"
      ;;
  esac

  _fure=$("$SETTINGS" get secure face_unlock_re_enroll 2>/dev/null)
  case "$_fure" in
    1)
      r_hit "顔認証の再登録 (face_unlock_re_enroll) = 1（顔データの再登録が必要な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "顔認証の再登録 (face_unlock_re_enroll) = 0（再登録は不要です）" "CAT_DEV"
      ;;
    *)
      r_unknown "顔認証の再登録 (face_unlock_re_enroll): 値が取得できませんでした"
      ;;
  esac

  _vhg=$("$SETTINGS" get secure volume_hush_gesture 2>/dev/null)
  case "$_vhg" in
    1|2)
      r_hit "音量ボタン長押しの消音ジェスチャー (volume_hush_gesture) = $_vhg（1=バイブレーション／2=ミュートへの切替が有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "音量ボタン長押しの消音ジェスチャー (volume_hush_gesture) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "音量ボタン長押しの消音ジェスチャー (volume_hush_gesture): 値が取得できませんでした"
      ;;
  esac

  _bowd=$("$SETTINGS" get secure bluetooth_on_while_driving 2>/dev/null)
  case "$_bowd" in
    1)
      r_hit "運転中のBluetooth自動オン (bluetooth_on_while_driving) = 1（運転検出時にBluetoothを自動で再有効化する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "運転中のBluetooth自動オン (bluetooth_on_while_driving) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "運転中のBluetooth自動オン (bluetooth_on_while_driving): 値が取得できませんでした"
      ;;
  esac

  _lptf=$("$SETTINGS" get secure lock_pattern_tactile_feedback_enabled 2>/dev/null)
  case "$_lptf" in
    1)
      r_hit "ロックパターンの振動フィードバック (lock_pattern_tactile_feedback_enabled) = 1（パターン入力時に振動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロックパターンの振動フィードバック (lock_pattern_tactile_feedback_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロックパターンの振動フィードバック (lock_pattern_tactile_feedback_enabled): 値が取得できませんでした"
      ;;
  esac

  _csan=$("$SETTINGS" get secure clipboard_show_access_notifications 2>/dev/null)
  case "$_csan" in
    0)
      r_hit "クリップボードアクセス通知 (clipboard_show_access_notifications) = 0（他アプリのクリップボード読み取り時に通知を表示しない設定です）" "CAT_DEV"
      ;;
    1)
      r_clear "クリップボードアクセス通知 (clipboard_show_access_notifications) = 1（読み取り時に通知を表示します）" "CAT_DEV"
      ;;
    *)
      r_unknown "クリップボードアクセス通知 (clipboard_show_access_notifications): 値が取得できませんでした"
      ;;
  esac

  _ocvu=$("$SETTINGS" get secure odi_captions_volume_ui_enabled 2>/dev/null)
  case "$_ocvu" in
    1)
      r_hit "ライブキャプションボタンの音量UI表示 (odi_captions_volume_ui_enabled) = 1（音量ロッカーにライブキャプションボタンを表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ライブキャプションボタンの音量UI表示 (odi_captions_volume_ui_enabled) = 0（表示しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ライブキャプションボタンの音量UI表示 (odi_captions_volume_ui_enabled): 値が取得できませんでした"
      ;;
  esac

  _uaard=$("$SETTINGS" get secure usb_audio_automatic_routing_disabled 2>/dev/null)
  case "$_uaard" in
    1)
      r_hit "USBオーディオ自動ルーティング無効 (usb_audio_automatic_routing_disabled) = 1（USBオーディオ機器への自動ルーティングが無効化されています）" "CAT_DEV"
      ;;
    0)
      r_clear "USBオーディオ自動ルーティング無効 (usb_audio_automatic_routing_disabled) = 0（自動ルーティングは有効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "USBオーディオ自動ルーティング無効 (usb_audio_automatic_routing_disabled): 値が取得できませんでした"
      ;;
  esac

  _aovl=$("$SETTINGS" get secure always_on_vpn_lockdown 2>/dev/null)
  case "$_aovl" in
    1)
      r_hit "常時接続VPNのロックダウン (always_on_vpn_lockdown) = 1（常時接続VPNの外側のネットワーク接続をブロックする設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "常時接続VPNのロックダウン (always_on_vpn_lockdown) = 0（VPN外の接続も許可します）" "CAT_DEV"
      ;;
    *)
      r_unknown "常時接続VPNのロックダウン (always_on_vpn_lockdown): 値が取得できませんでした"
      ;;
  esac

  _rtt=$("$SETTINGS" get secure rtt_calling_mode 2>/dev/null)
  case "$_rtt" in
    1)
      r_hit "RTT通話モード (rtt_calling_mode) = 1（通話をRTT（リアルタイムテキスト）通話として応答する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "RTT通話モード (rtt_calling_mode) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "RTT通話モード (rtt_calling_mode): 値が取得できませんでした"
      ;;
  esac

  _nbfv=$("$SETTINGS" get secure nav_bar_force_visible 2>/dev/null)
  case "$_nbfv" in
    1)
      r_hit "ナビゲーションバーの常時表示 (nav_bar_force_visible) = 1（没入モードでもナビゲーションバーを常に表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ナビゲーションバーの常時表示 (nav_bar_force_visible) = 0（強制表示しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ナビゲーションバーの常時表示 (nav_bar_force_visible): 値が取得できませんでした"
      ;;
  esac

  _fwa=$("$SETTINGS" get secure font_weight_adjustment 2>/dev/null)
  case "$_fwa" in
    0)
      r_clear "フォントの太さ調整 (font_weight_adjustment) = 0（調整なしです）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "フォントの太さ調整 (font_weight_adjustment): 値が取得できませんでした"
      ;;
    *)
      r_hit "フォントの太さ調整 (font_weight_adjustment) = $_fwa（文字を太く／細く表示する調整値が設定されています）" "CAT_DEV"
      ;;
  esac

  _fuarc=$("$SETTINGS" get secure face_unlock_always_require_confirmation 2>/dev/null)
  case "$_fuarc" in
    1)
      r_hit "顔認証の常時確認要求 (face_unlock_always_require_confirmation) = 1（顔認証のたびにユーザー確認が常に必要になる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "顔認証の常時確認要求 (face_unlock_always_require_confirmation) = 0（常時確認は要求しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "顔認証の常時確認要求 (face_unlock_always_require_confirmation): 値が取得できませんでした"
      ;;
  esac

  _fudr=$("$SETTINGS" get secure face_unlock_diversity_required 2>/dev/null)
  case "$_fudr" in
    1)
      r_hit "顔認証登録時の多様なポーズ要求 (face_unlock_diversity_required) = 1（登録時に多様なポーズのセットが要求される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "顔認証登録時の多様なポーズ要求 (face_unlock_diversity_required) = 0（多様なポーズは要求しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "顔認証登録時の多様なポーズ要求 (face_unlock_diversity_required): 値が取得できませんでした"
      ;;
  esac

  _ssce=$("$SETTINGS" get secure screensaver_complications_enabled 2>/dev/null)
  case "$_ssce" in
    1)
      r_hit "スクリーンセーバーのコンプリケーション表示 (screensaver_complications_enabled) = 1（スクリーンセーバー上にコンプリケーションが表示される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "スクリーンセーバーのコンプリケーション表示 (screensaver_complications_enabled) = 0（コンプリケーションは表示しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "スクリーンセーバーのコンプリケーション表示 (screensaver_complications_enabled): 値が取得できませんでした"
      ;;
  esac

  _asme=$("$SETTINGS" get secure automatic_storage_manager_enabled 2>/dev/null)
  case "$_asme" in
    1)
      r_hit "自動ストレージマネージャー (automatic_storage_manager_enabled) = 1（自動ストレージマネージャーが有効で実行される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "自動ストレージマネージャー (automatic_storage_manager_enabled) = 0（自動ストレージマネージャーは無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "自動ストレージマネージャー (automatic_storage_manager_enabled): 値が取得できませんでした"
      ;;
  esac

  _eaadb=$("$SETTINGS" get secure enabled_accessibility_audio_description_by_default 2>/dev/null)
  case "$_eaadb" in
    1)
      r_hit "ユーザー補助の音声説明トラックの既定選択 (enabled_accessibility_audio_description_by_default) = 1（音声説明付きトラックを既定で選択する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ユーザー補助の音声説明トラックの既定選択 (enabled_accessibility_audio_description_by_default) = 0（音声説明付きトラックを既定では選択しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ユーザー補助の音声説明トラックの既定選択 (enabled_accessibility_audio_description_by_default): 値が取得できませんでした"
      ;;
  esac

  _gapa=$("$SETTINGS" get secure global_actions_panel_available 2>/dev/null)
  case "$_gapa" in
    1)
      r_hit "グローバルアクションパネルの切替可否 (global_actions_panel_available) = 1（設定でグローバルアクションパネルをオン／オフできる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "グローバルアクションパネルの切替可否 (global_actions_panel_available) = 0（設定でグローバルアクションパネルを切り替えられません）" "CAT_DEV"
      ;;
    *)
      r_unknown "グローバルアクションパネルの切替可否 (global_actions_panel_available): 値が取得できませんでした"
      ;;
  esac

  _lsoun=$("$SETTINGS" get secure lock_screen_show_only_unseen_notifications 2>/dev/null)
  case "$_lsoun" in
    1)
      r_hit "ロック画面で確認済み通知の抑制 (lock_screen_show_only_unseen_notifications) = 1（確認済みの通知をロック画面に表示しない設定です）" "CAT_DEV"
      ;;
    2)
      r_clear "ロック画面で確認済み通知の抑制 (lock_screen_show_only_unseen_notifications) = 2（確認済みの通知もロック画面に表示します）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面で確認済み通知の抑制 (lock_screen_show_only_unseen_notifications): 値が取得できませんでした"
      ;;
  esac

  _qmr=$("$SETTINGS" get secure qs_media_resumption 2>/dev/null)
  case "$_qmr" in
    1)
      r_hit "メディアコントロールの再開 (qs_media_resumption) = 1（クイック設定でメディアコントロールが再開される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "メディアコントロールの再開 (qs_media_resumption) = 0（クイック設定でメディアコントロールは再開されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "メディアコントロールの再開 (qs_media_resumption): 値が取得できませんでした"
      ;;
  esac

  _mums=$("$SETTINGS" get secure mount_ums_notify_enabled 2>/dev/null)
  case "$_mums" in
    1)
      r_hit "USBマスストレージ有効時の通知表示 (mount_ums_notify_enabled) = 1（UMS有効時に通知が表示される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "USBマスストレージ有効時の通知表示 (mount_ums_notify_enabled) = 0（UMS有効時に通知は表示されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "USBマスストレージ有効時の通知表示 (mount_ums_notify_enabled): 値が取得できませんでした"
      ;;
  esac

  _szun=$("$SETTINGS" get secure show_zen_upgrade_notification 2>/dev/null)
  case "$_szun" in
    1)
      r_hit "おやすみモード切替時のアップグレード通知表示 (show_zen_upgrade_notification) = 1（サイレントモードのオン／オフ時にアップグレード通知が表示される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "おやすみモード切替時のアップグレード通知表示 (show_zen_upgrade_notification) = 0（サイレントモードのオン／オフ時にアップグレード通知は表示されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "おやすみモード切替時のアップグレード通知表示 (show_zen_upgrade_notification): 値が取得できませんでした"
      ;;
  esac

  _muas=$("$SETTINGS" get secure mount_ums_autostart 2>/dev/null)
  case "$_muas" in
    1)
      r_hit "USBマスストレージの自動開始 (mount_ums_autostart) = 1（UMSホスト検出時にUMSが自動開始される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "USBマスストレージの自動開始 (mount_ums_autostart) = 0（UMSホスト検出時にUMSは自動開始されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "USBマスストレージの自動開始 (mount_ums_autostart): 値が取得できませんでした"
      ;;
  esac

  _mup=$("$SETTINGS" get secure mount_ums_prompt 2>/dev/null)
  case "$_mup" in
    1)
      r_hit "USBマスストレージのホスト検出時通知表示 (mount_ums_prompt) = 1（UMSホスト検出時に通知が表示される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "USBマスストレージのホスト検出時通知表示 (mount_ums_prompt) = 0（UMSホスト検出時に通知は表示されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "USBマスストレージのホスト検出時通知表示 (mount_ums_prompt): 値が取得できませんでした"
      ;;
  esac

  _mpns=$("$SETTINGS" get secure mount_play_not_snd 2>/dev/null)
  case "$_mpns" in
    1)
      r_hit "ストレージマウント時の通知音再生 (mount_play_not_snd) = 1（ストレージのマウント／アンマウント時に通知音が再生される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ストレージマウント時の通知音再生 (mount_play_not_snd) = 0（ストレージのマウント／アンマウント時に通知音は再生されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ストレージマウント時の通知音再生 (mount_play_not_snd): 値が取得できませんでした"
      ;;
  esac

  _auow=$("$SETTINGS" get secure active_unlock_on_wake 2>/dev/null)
  case "$_auow" in
    1)
      r_hit "ウェイク時のアクティブアンロック起動 (active_unlock_on_wake) = 1（画面復帰時にアクティブアンロックが起動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ウェイク時のアクティブアンロック起動 (active_unlock_on_wake) = 0（画面復帰時にアクティブアンロックは起動しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ウェイク時のアクティブアンロック起動 (active_unlock_on_wake): 値が取得できませんでした"
      ;;
  esac

  _szss=$("$SETTINGS" get secure show_zen_settings_suggestion 2>/dev/null)
  case "$_szss" in
    1)
      r_hit "おやすみモード設定サジェストの表示 (show_zen_settings_suggestion) = 1（おやすみモードの更新設定サジェストが表示される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "おやすみモード設定サジェストの表示 (show_zen_settings_suggestion) = 0（おやすみモードの更新設定サジェストは表示されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "おやすみモード設定サジェストの表示 (show_zen_settings_suggestion): 値が取得できませんでした"
      ;;
  esac

  _zsu=$("$SETTINGS" get secure zen_settings_updated 2>/dev/null)
  case "$_zsu" in
    1)
      r_hit "おやすみモード設定の未更新状態 (zen_settings_updated) = 1（おやすみモード設定が新しい変更を反映していない状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "おやすみモード設定の未更新状態 (zen_settings_updated) = 0（おやすみモード設定は新しい変更を反映しています）" "CAT_DEV"
      ;;
    *)
      r_unknown "おやすみモード設定の未更新状態 (zen_settings_updated): 値が取得できませんでした"
      ;;
  esac

  _zssv=$("$SETTINGS" get secure zen_settings_suggestion_viewed 2>/dev/null)
  case "$_zssv" in
    1)
      r_hit "おやすみモード設定サジェストの表示済み状態 (zen_settings_suggestion_viewed) = 1（おやすみモード設定サジェストがユーザーに表示済みの状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "おやすみモード設定サジェストの表示済み状態 (zen_settings_suggestion_viewed) = 0（おやすみモード設定サジェストはまだ表示されていません）" "CAT_DEV"
      ;;
    *)
      r_unknown "おやすみモード設定サジェストの表示済み状態 (zen_settings_suggestion_viewed): 値が取得できませんでした"
      ;;
  esac

  _gapde=$("$SETTINGS" get secure global_actions_panel_debug_enabled 2>/dev/null)
  case "$_gapde" in
    1)
      r_hit "グローバルアクションパネルのデバッグモード (global_actions_panel_debug_enabled) = 1（グローバルアクションパネルのデバッグモードが有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "グローバルアクションパネルのデバッグモード (global_actions_panel_debug_enabled) = 0（グローバルアクションパネルのデバッグモードは無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "グローバルアクションパネルのデバッグモード (global_actions_panel_debug_enabled): 値が取得できませんでした"
      ;;
  esac

  _sfcd=$("$SETTINGS" get secure show_first_crash_dialog_dev_option 2>/dev/null)
  case "$_sfcd" in
    1)
      r_hit "初回クラッシュダイアログ表示の開発者オプション (show_first_crash_dialog_dev_option) = 1（フォアグラウンドプロセスのクラッシュ時にダイアログが表示される状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "初回クラッシュダイアログ表示の開発者オプション (show_first_crash_dialog_dev_option) = 0（フォアグラウンドプロセスのクラッシュ時にダイアログは表示されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "初回クラッシュダイアログ表示の開発者オプション (show_first_crash_dialog_dev_option): 値が取得できませんでした"
      ;;
  esac

  _bde=$("$SETTINGS" get secure biometric_debug_enabled 2>/dev/null)
  case "$_bde" in
    1)
      r_hit "生体認証のデバッグモード (biometric_debug_enabled) = 1（生体認証のデバッグが有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "生体認証のデバッグモード (biometric_debug_enabled) = 0（生体認証のデバッグは無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "生体認証のデバッグモード (biometric_debug_enabled): 値が取得できませんでした"
      ;;
  esac

  _wtbe=$("$SETTINGS" get secure wear_talkback_enabled 2>/dev/null)
  case "$_wtbe" in
    1)
      r_hit "ウェア向けTalkBackの有効状態 (wear_talkback_enabled) = 1（ウェア向けTalkBackサービスが有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "ウェア向けTalkBackの有効状態 (wear_talkback_enabled) = 0（ウェア向けTalkBackサービスは無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ウェア向けTalkBackの有効状態 (wear_talkback_enabled): 値が取得できませんでした"
      ;;
  esac

  _bpv=$("$SETTINGS" get secure backup_provisioned 2>/dev/null)
  case "$_bpv" in
    1)
      r_hit "バックアップのプロビジョニング完了状態 (backup_provisioned) = 1（設定バックアップが完全にプロビジョニング済みです）" "CAT_DEV"
      ;;
    0)
      r_clear "バックアップのプロビジョニング完了状態 (backup_provisioned) = 0（設定バックアップは未プロビジョニングです）" "CAT_DEV"
      ;;
    *)
      r_unknown "バックアップのプロビジョニング完了状態 (backup_provisioned): 値が取得できませんでした"
      ;;
  esac

  _tai=$("$SETTINGS" get secure trust_agents_initialized 2>/dev/null)
  case "$_tai" in
    1)
      r_hit "トラストエージェントの初期化完了状態 (trust_agents_initialized) = 1（トラストエージェントが初期化済みです）" "CAT_DEV"
      ;;
    0)
      r_clear "トラストエージェントの初期化完了状態 (trust_agents_initialized) = 0（トラストエージェントは未初期化です）" "CAT_DEV"
      ;;
    *)
      r_unknown "トラストエージェントの初期化完了状態 (trust_agents_initialized): 値が取得できませんでした"
      ;;
  esac

  _ktai=$("$SETTINGS" get secure known_trust_agents_initialized 2>/dev/null)
  case "$_ktai" in
    1)
      r_hit "既知トラストエージェント一覧の初期化完了状態 (known_trust_agents_initialized) = 1（既知トラストエージェント一覧が初期化済みです）" "CAT_DEV"
      ;;
    0)
      r_clear "既知トラストエージェント一覧の初期化完了状態 (known_trust_agents_initialized) = 0（既知トラストエージェント一覧は未初期化です）" "CAT_DEV"
      ;;
    *)
      r_unknown "既知トラストエージェント一覧の初期化完了状態 (known_trust_agents_initialized): 値が取得できませんでした"
      ;;
  esac

  _slt=$("$SETTINGS" get secure sleep_timeout 2>/dev/null)
  case "$_slt" in
    -1)
      r_clear "スリープタイムアウト (sleep_timeout) = -1（無効です。スリープタイムアウトは設定されていません）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "スリープタイムアウト (sleep_timeout): 値が取得できませんでした"
      ;;
    *)
      r_hit "スリープタイムアウト (sleep_timeout) = $_slt（設定されています。無操作が続いた後に端末が完全にスリープするまでの上限ミリ秒です）" "CAT_DEV"
      ;;
  esac

  _lslat=$("$SETTINGS" get secure lock_screen_lock_after_timeout 2>/dev/null)
  case "$_lslat" in
    0)
      r_clear "画面消灯後のロックまでの時間 (lock_screen_lock_after_timeout) = 0（遅延なしです。画面消灯と同時にロックされます）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "画面消灯後のロックまでの時間 (lock_screen_lock_after_timeout): 値が取得できませんでした"
      ;;
    *)
      r_hit "画面消灯後のロックまでの時間 (lock_screen_lock_after_timeout) = $_lslat（設定されています。画面消灯後にロックされるまでの遅延ミリ秒です）" "CAT_DEV"
      ;;
  esac

  _adms=$("$SETTINGS" get secure accessibility_display_magnification_scale 2>/dev/null)
  case "$_adms" in
    1|1.0)
      r_clear "画面拡大のスケール (accessibility_display_magnification_scale) = $_adms（既定の倍率です。画面拡大の倍率は変更されていません）" "CAT_DEV"
      ;;
    ""|null)
      r_unknown "画面拡大のスケール (accessibility_display_magnification_scale): 値が取得できませんでした"
      ;;
    *)
      r_hit "画面拡大のスケール (accessibility_display_magnification_scale) = $_adms（設定されています。画面拡大の倍率です）" "CAT_DEV"
      ;;
  esac

  _admau=$("$SETTINGS" get secure accessibility_display_magnification_auto_update 2>/dev/null)
  case "$_admau" in
    1)
      r_hit "画面拡大の自動更新 (accessibility_display_magnification_auto_update) = 1（有効です。画面拡大は自動で更新されます）" "CAT_DEV"
      ;;
    0)
      r_clear "画面拡大の自動更新 (accessibility_display_magnification_auto_update) = 0（無効です。画面拡大は自動で更新されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "画面拡大の自動更新 (accessibility_display_magnification_auto_update): 値が取得できませんでした"
      ;;
  esac

  _lccf=$("$SETTINGS" get secure lock_screen_custom_clock_face 2>/dev/null)
  case "$_lccf" in
    ""|null)
      r_clear "ロック画面のカスタム時計フェイス (lock_screen_custom_clock_face) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロック画面のカスタム時計フェイス (lock_screen_custom_clock_face) = ${_lccf}（設定されています。ロック画面と常時表示画面に表示する時計フェイスです）" "CAT_DEV"
      ;;
  esac

  _dcf=$("$SETTINGS" get secure docked_clock_face 2>/dev/null)
  case "$_dcf" in
    ""|null)
      r_clear "ドック時の時計フェイス (docked_clock_face) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ドック時の時計フェイス (docked_clock_face) = ${_dcf}（設定されています。ドック接続時にロック画面と常時表示画面に表示する時計フェイスです）" "CAT_DEV"
      ;;
  esac

  _imsh=$("$SETTINGS" get secure input_methods_subtype_history 2>/dev/null)
  case "$_imsh" in
    ""|null)
      r_clear "入力方法サブタイプの履歴 (input_methods_subtype_history) は記録されていません" "CAT_DEV"
      ;;
    *)
      r_hit "入力方法サブタイプの履歴 (input_methods_subtype_history) = ${_imsh}（記録されています。入力方法と最後に使ったサブタイプの組の履歴です）" "CAT_DEV"
      ;;
  esac

  _sscst=$("$SETTINGS" get secure selected_spell_checker_subtype 2>/dev/null)
  case "$_sscst" in
    ""|null)
      r_clear "選択中のスペルチェッカーサブタイプ (selected_spell_checker_subtype) は未選択です" "CAT_DEV"
      ;;
    *)
      r_hit "選択中のスペルチェッカーサブタイプ (selected_spell_checker_subtype) = ${_sscst}（選択されています。選択中のスペルチェッカーのサブタイプのハッシュコードです）" "CAT_DEV"
      ;;
  esac

  _npdc=$("$SETTINGS" get secure nfc_payment_default_component 2>/dev/null)
  case "$_npdc" in
    ""|null)
      r_clear "NFC決済の既定コンポーネント (nfc_payment_default_component) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "NFC決済の既定コンポーネント (nfc_payment_default_component) = ${_npdc}（設定されています。NFC決済の既定コンポーネントです）" "CAT_DEV"
      ;;
  esac

  _imc=$("$SETTINGS" get secure immersive_mode_confirmations 2>/dev/null)
  case "$_imc" in
    ""|null)
      r_clear "没入モードの確認 (immersive_mode_confirmations) は記録されていません" "CAT_DEV"
      ;;
    *)
      r_hit "没入モードの確認 (immersive_mode_confirmations) = ${_imc}（記録されています。没入モードの確認ダイアログへの応答状態です）" "CAT_DEV"
      ;;
  esac

  _credsvc=$("$SETTINGS" get secure credential_service 2>/dev/null)
  case "$_credsvc" in
    ""|null)
      r_clear "資格情報サービス (credential_service) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "資格情報サービス (credential_service) = ${_credsvc}（設定されています。現在選択中の資格情報サービスです）" "CAT_DEV"
      ;;
  esac

  _lsoi=$("$SETTINGS" get secure lock_screen_owner_info 2>/dev/null)
  case "$_lsoi" in
    ""|null)
      r_clear "ロック画面の所有者情報 (lock_screen_owner_info) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "ロック画面の所有者情報 (lock_screen_owner_info) = ${_lsoi}（設定されています。ロック画面に表示する所有者情報の文字列です）" "CAT_DEV"
      ;;
  esac

  _smsda=$("$SETTINGS" get secure sms_default_application 2>/dev/null)
  case "$_smsda" in
    ""|null)
      r_clear "既定のSMSアプリ (sms_default_application) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "既定のSMSアプリ (sms_default_application) = ${_smsda}（設定されています。主要なSMSアプリとして構成されているパッケージです）" "CAT_DEV"
      ;;
  esac

  _dda=$("$SETTINGS" get secure dialer_default_application 2>/dev/null)
  case "$_dda" in
    ""|null)
      r_clear "既定のダイヤラーアプリ (dialer_default_application) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "既定のダイヤラーアプリ (dialer_default_application) = ${_dda}（設定されています。既定のダイヤラーアプリとして構成されているパッケージです）" "CAT_DEV"
      ;;
  esac

  _csdc=$("$SETTINGS" get secure call_screening_default_component 2>/dev/null)
  case "$_csdc" in
    ""|null)
      r_clear "既定の通話スクリーニングアプリ (call_screening_default_component) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "既定の通話スクリーニングアプリ (call_screening_default_component) = ${_csdc}（設定されています。既定の通話スクリーニングアプリとして構成されているコンポーネントです）" "CAT_DEV"
      ;;
  esac

  _eaa=$("$SETTINGS" get secure emergency_assistance_application 2>/dev/null)
  case "$_eaa" in
    ""|null)
      r_clear "緊急アシスタンスアプリ (emergency_assistance_application) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "緊急アシスタンスアプリ (emergency_assistance_application) = ${_eaa}（設定されています。緊急アシスタンスアプリとして構成されているパッケージです）" "CAT_DEV"
      ;;
  esac

  _csp=$("$SETTINGS" get secure credential_service_primary 2>/dev/null)
  case "$_csp" in
    ""|null)
      r_clear "主要な資格情報サービス (credential_service_primary) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "主要な資格情報サービス (credential_service_primary) = ${_csp}（設定されています。現在選択されている主要な資格情報サービスです）" "CAT_DEV"
      ;;
  esac

  _aova=$("$SETTINGS" get secure always_on_vpn_app 2>/dev/null)
  case "$_aova" in
    ""|null)
      r_clear "常時接続VPNアプリ (always_on_vpn_app) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "常時接続VPNアプリ (always_on_vpn_app) = ${_aova}（設定されています。常時接続VPNの提供アプリです）" "CAT_DEV"
      ;;
  esac

  _ibl=$("$SETTINGS" get secure icon_blacklist 2>/dev/null)
  case "$_ibl" in
    ""|null)
      r_clear "ステータスバーアイコンのブラックリスト (icon_blacklist) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "ステータスバーアイコンのブラックリスト (icon_blacklist) = ${_ibl}（設定されています。ステータスバーで非表示にするアイコンの一覧です）" "CAT_DEV"
      ;;
  esac

  _ena=$("$SETTINGS" get secure enabled_notification_assistant 2>/dev/null)
  case "$_ena" in
    ""|null)
      r_clear "有効な通知アシスタント (enabled_notification_assistant) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "有効な通知アシスタント (enabled_notification_assistant) = ${_ena}（設定されています。全通知の参照と支援を許可されたサービスです）" "CAT_DEV"
      ;;
  esac

  _ltz=$("$SETTINGS" get secure location_time_zone_detection_enabled 2>/dev/null)
  case "$_ltz" in
    1)
      r_hit "位置情報によるタイムゾーン検出 (location_time_zone_detection_enabled) が有効です" "CAT_DEV"
      ;;
    *)
      r_clear "位置情報によるタイムゾーン検出 (location_time_zone_detection_enabled) は無効です" "CAT_DEV"
      ;;
  esac

  _tae=$("$SETTINGS" get secure trust_agents_extend_unlock 2>/dev/null)
  case "$_tae" in
    1)
      r_hit "トラストエージェントのロック延長 (trust_agents_extend_unlock) が有効です（信頼できるデバイス等でロック解除状態を延長するモードです）" "CAT_DEV"
      ;;
    *)
      r_clear "トラストエージェントのロック延長 (trust_agents_extend_unlock) は無効です" "CAT_DEV"
      ;;
  esac

  _unm=$("$SETTINGS" get secure ui_night_mode 2>/dev/null)
  case "$_unm" in
    2)
      r_hit "UIナイトモード (ui_night_mode) が有効です（ユーザーが選択した夜間モードがオンの状態です）" "CAT_DEV"
      ;;
    *)
      r_clear "UIナイトモード (ui_night_mode) は無効です" "CAT_DEV"
      ;;
  esac

  _sps=$("$SETTINGS" get secure sync_parent_sounds 2>/dev/null)
  case "$_sps" in
    1)
      r_hit "親プロファイル音の同期 (sync_parent_sounds) が有効です（管理プロファイルの着信音が親プロファイルから同期される設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "親プロファイル音の同期 (sync_parent_sounds) は無効です" "CAT_DEV"
      ;;
  esac

  _mpt=$("$SETTINGS" get secure multi_press_timeout 2>/dev/null)
  case "$_mpt" in
    300|""|null)
      r_clear "マルチプレスのタイムアウト (multi_press_timeout) は既定値（300ミリ秒）です" "CAT_DEV"
      ;;
    *)
      r_hit "マルチプレスのタイムアウト (multi_press_timeout) が既定値（300ミリ秒）から変更されています（連続押しを同じマルチプレスとみなす間隔の設定です）" "CAT_DEV"
      ;;
  esac

  _snke=$("$SETTINGS" get secure system_navigation_keys_enabled 2>/dev/null)
  case "$_snke" in
    1)
      r_hit "システムナビゲーションキーの有効化 (system_navigation_keys_enabled) が有効です（システムナビゲーションキーが有効化されている設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "システムナビゲーションキーの有効化 (system_navigation_keys_enabled) は無効です" "CAT_DEV"
      ;;
  esac

  _nmoon=$("$SETTINGS" get secure ui_night_mode_override_on 2>/dev/null)
  case "$_nmoon" in
    1)
      r_hit "ナイトモードのシステム上書きオン (ui_night_mode_override_on) が有効です（ナイトモードがシステムによってオンへ上書きされている状態です）" "CAT_DEV"
      ;;
    *)
      r_clear "ナイトモードのシステム上書きオン (ui_night_mode_override_on) は無効（0）です" "CAT_DEV"
      ;;
  esac

  _nmooff=$("$SETTINGS" get secure ui_night_mode_override_off 2>/dev/null)
  case "$_nmooff" in
    1)
      r_hit "ナイトモードのシステム上書きオフ (ui_night_mode_override_off) が有効です（ナイトモードがシステムによってオフへ上書きされている状態です）" "CAT_DEV"
      ;;
    *)
      r_clear "ナイトモードのシステム上書きオフ (ui_night_mode_override_off) は無効（0）です" "CAT_DEV"
      ;;
  esac

  _ard=$("$SETTINGS" get secure auto_revoke_disabled 2>/dev/null)
  case "$_ard" in
    1)
      r_hit "アプリ権限の自動取り消しの無効化 (auto_revoke_disabled) が有効です（未使用アプリの権限を自動で取り消すシステム機能が無効化されている設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "アプリ権限の自動取り消しの無効化 (auto_revoke_disabled) は無効（0）です" "CAT_DEV"
      ;;
  esac

  _nasu=$("$SETTINGS" get secure nas_settings_updated 2>/dev/null)
  case "$_nasu" in
    1)
      r_hit "通知アシスタント設定の未更新状態 (nas_settings_updated) が記録されています（通知アシスタント設定が新しい変更を反映していない状態を示す記録です）" "CAT_DEV"
      ;;
    *)
      r_clear "通知アシスタント設定の未更新状態 (nas_settings_updated) は未記録（0）です" "CAT_DEV"
      ;;
  esac

  _lpwa=$("$SETTINGS" get secure low_power_warning_acknowledged 2>/dev/null)
  case "$_lpwa" in
    1)
      r_hit "バッテリーセーバー警告の確認済み (low_power_warning_acknowledged) が記録されています（初回のバッテリーセーバー警告ダイアログを確認済みとする記録です）" "CAT_DEV"
      ;;
    *)
      r_clear "バッテリーセーバー警告の確認済み (low_power_warning_acknowledged) は未記録（0）です" "CAT_DEV"
      ;;
  esac

  _sabss=$("$SETTINGS" get secure suppress_auto_battery_saver_suggestion 2>/dev/null)
  case "$_sabss" in
    1)
      r_hit "自動バッテリーセーバー提案の抑制 (suppress_auto_battery_saver_suggestion) が有効です（自動バッテリーセーバーの提案を表示しない設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "自動バッテリーセーバー提案の抑制 (suppress_auto_battery_saver_suggestion) は無効（0）です" "CAT_DEV"
      ;;
  esac

  _lpa=$("$SETTINGS" get secure lock_pattern_autolock 2>/dev/null)
  case "$_lpa" in
    1)
      r_hit "ロックパターンの自動ロック (lock_pattern_autolock) が有効です（画面消灯時にロックパターンで自動ロックする設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "ロックパターンの自動ロック (lock_pattern_autolock) は無効（0）です" "CAT_DEV"
      ;;
  esac

  _cpce=$("$SETTINGS" get secure cross_profile_calendar_enabled 2>/dev/null)
  case "$_cpce" in
    1)
      r_hit "クロスプロファイルカレンダーの共有 (cross_profile_calendar_enabled) が有効です（親プロファイルから管理対象プロファイルのカレンダーデータへアクセスできる設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "クロスプロファイルカレンダーの共有 (cross_profile_calendar_enabled) は無効（0）です" "CAT_DEV"
      ;;
  esac

  _kpib=$("$SETTINGS" get secure keep_profile_in_background 2>/dev/null)
  case "$_kpib" in
    1)
      r_hit "バックグラウンドプロファイルの保持 (keep_profile_in_background) が有効です（制限付きプロファイルを終了後もバックグラウンドで動かし続ける設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "バックグラウンドプロファイルの保持 (keep_profile_in_background) は無効（0）です" "CAT_DEV"
      ;;
  esac

  _ddm=$("$SETTINGS" get secure device_demo_mode 2>/dev/null)
  case "$_ddm" in
    1)
      r_hit "小売デモモード (device_demo_mode) が有効です（店舗展示用のデモモードで、端末の利用が大幅に制限される状態です）" "CAT_DEV"
      ;;
    *)
      r_clear "小売デモモード (device_demo_mode) は無効（0）です" "CAT_DEV"
      ;;
  esac

  _rcboi=$("$SETTINGS" get secure release_compress_blocks_on_install 2>/dev/null)
  case "$_rcboi" in
    1)
      r_hit "インストール時の圧縮ブロック解放 (release_compress_blocks_on_install) が有効です（アプリのインストール時にファイルシステムの圧縮ブロック解放を試みる設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "インストール時の圧縮ブロック解放 (release_compress_blocks_on_install) は無効（0）です" "CAT_DEV"
      ;;
  esac

  _mpdd=$("$SETTINGS" get secure managed_provisioning_dpc_downloaded 2>/dev/null)
  case "$_mpdd" in
    1)
      r_hit "プロビジョニング中のDPCダウンロード (managed_provisioning_dpc_downloaded) が記録されています（初期設定（プロビジョニング）中にデバイス管理アプリ（DPC）がダウンロードされたことを示す記録です）" "CAT_DEV"
      ;;
    *)
      r_clear "プロビジョニング中のDPCダウンロード (managed_provisioning_dpc_downloaded) は記録されていません（0）" "CAT_DEV"
      ;;
  esac

  _hamr=$("$SETTINGS" get secure hearing_aid_media_routing 2>/dev/null)
  case "$_hamr" in
    1|2)
      r_hit "補聴器へのメディア音ルーティング (hearing_aid_media_routing) が既定以外に設定されています（メディア音を補聴器／端末スピーカーのどちらへ流すかを指定する設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "補聴器へのメディア音ルーティング (hearing_aid_media_routing) は既定値（0）です" "CAT_DEV"
      ;;
  esac

  _hass=$("$SETTINGS" get secure hearing_aid_system_sounds_routing 2>/dev/null)
  case "$_hass" in
    1|2)
      r_hit "補聴器へのシステム音ルーティング (hearing_aid_system_sounds_routing) が既定以外に設定されています（システム音を補聴器／端末スピーカーのどちらへ流すかを指定する設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "補聴器へのシステム音ルーティング (hearing_aid_system_sounds_routing) は既定値（0）です" "CAT_DEV"
      ;;
  esac

  _nvm=$("$SETTINGS" get secure navigation_mode 2>/dev/null)
  case "$_nvm" in
    1|2)
      r_hit "システムナビゲーションモード (navigation_mode) が既定（3ボタン）以外に設定されています（1=2ボタン／2=ジェスチャーナビゲーションです）" "CAT_DEV"
      ;;
    *)
      r_clear "システムナビゲーションモード (navigation_mode) は既定値（0＝3ボタン）です" "CAT_DEV"
      ;;
  esac

  _qsb=$("$SETTINGS" get secure qs_show_brightness 2>/dev/null)
  case "$_qsb" in
    0)
      r_hit "クイック設定の明るさスライダー表示 (qs_show_brightness) がオフに設定されています（スライダーを隠すカスタマイズです）" "CAT_DEV"
      ;;
    *)
      r_clear "クイック設定の明るさスライダー表示 (qs_show_brightness) は既定値（表示）です" "CAT_DEV"
      ;;
  esac

  _harr=$("$SETTINGS" get secure hearing_aid_ringtone_routing 2>/dev/null)
  case "$_harr" in
    1|2)
      r_hit "補聴器への着信音ルーティング (hearing_aid_ringtone_routing) が既定以外に設定されています（着信音を補聴器／端末スピーカーのどちらへ流すかを指定する設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "補聴器への着信音ルーティング (hearing_aid_ringtone_routing) は既定値（0）です" "CAT_DEV"
      ;;
  esac

  _hacr=$("$SETTINGS" get secure hearing_aid_call_routing 2>/dev/null)
  case "$_hacr" in
    1|2)
      r_hit "補聴器への通話ルーティング (hearing_aid_call_routing) が既定以外に設定されています（通話音声を補聴器／端末スピーカーのどちらへ流すかを指定する設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "補聴器への通話ルーティング (hearing_aid_call_routing) は既定値（0）です" "CAT_DEV"
      ;;
  esac

  _ctl=$("$SETTINGS" get secure contrast_level 2>/dev/null)
  case "$_ctl" in
    0|0.0|""|null)
      r_clear "色のコントラストレベル (contrast_level) は既定値（0）です" "CAT_DEV"
      ;;
    *)
      r_hit "色のコントラストレベル (contrast_level) が既定値（0）から変更されています（画面の色のコントラストを -1〜1 で調整する設定です）" "CAT_DEV"
      ;;
  esac

  _mppa=$("$SETTINGS" get secure minimal_post_processing_allowed 2>/dev/null)
  case "$_mppa" in
    0)
      r_hit "最小限のポストプロセッシングの許可 (minimal_post_processing_allowed) が許可されていません（アプリが最小限の映像後処理を要求しても無視される設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "最小限のポストプロセッシングの許可 (minimal_post_processing_allowed) は許可されています" "CAT_DEV"
      ;;
  esac

  _ndam=$("$SETTINGS" get secure night_display_auto_mode 2>/dev/null)
  case "$_ndam" in
    1|2)
      r_hit "夜間表示の自動モード (night_display_auto_mode) が有効です（夜間表示が自動でオン／オフに切り替わる設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "夜間表示の自動モード (night_display_auto_mode) は無効です" "CAT_DEV"
      ;;
  esac

  _qmr=$("$SETTINGS" get secure qs_media_recommend 2>/dev/null)
  case "$_qmr" in
    1)
      r_hit "メディアコントロールのレコメンド表示 (qs_media_recommend) が有効です（メディアコントロールに文脈に応じた提案が表示される設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "メディアコントロールのレコメンド表示 (qs_media_recommend) は無効です" "CAT_DEV"
      ;;
  esac

  _ohm=$("$SETTINGS" get secure one_handed_mode_activated 2>/dev/null)
  case "$_ohm" in
    1)
      r_hit "片手モードの起動状態 (one_handed_mode_activated) が有効です（片手モードが現在起動中です）" "CAT_DEV"
      ;;
    *)
      r_clear "片手モードの起動状態 (one_handed_mode_activated) は無効です" "CAT_DEV"
      ;;
  esac

  _tae2=$("$SETTINGS" get secure taps_app_to_exit 2>/dev/null)
  case "$_tae2" in
    1)
      r_hit "片手モードをアプリタップで終了 (taps_app_to_exit) が有効です（アプリをタップすると片手モードが終了する設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "片手モードをアプリタップで終了 (taps_app_to_exit) は無効です" "CAT_DEV"
      ;;
  esac

  _tdp=$("$SETTINGS" get secure tts_default_pitch 2>/dev/null)
  case "$_tdp" in
    ""|null|100)
      r_clear "TTSの既定ピッチ (tts_default_pitch) は既定値（100）です" "CAT_DEV"
      ;;
    *)
      r_hit "TTSの既定ピッチ (tts_default_pitch) = ${_tdp}（既定値100から変更されています。TTSの声の高さの既定値です）" "CAT_DEV"
      ;;
  esac

  _tdr=$("$SETTINGS" get secure tts_default_rate 2>/dev/null)
  case "$_tdr" in
    ""|null|100)
      r_clear "TTSの既定速度 (tts_default_rate) は既定値（100）です" "CAT_DEV"
      ;;
    *)
      r_hit "TTSの既定速度 (tts_default_rate) = ${_tdr}（既定値100から変更されています。TTSの読み上げ速度の既定値です）" "CAT_DEV"
      ;;
  esac

  _dsi=$("$SETTINGS" get secure disabled_system_input_methods 2>/dev/null)
  case "$_dsi" in
    ""|null)
      r_clear "無効化されたシステム入力メソッド (disabled_system_input_methods) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "無効化されたシステム入力メソッド (disabled_system_input_methods) = ${_dsi}（設定されています。無効化されたシステム入力メソッドIDの一覧です）" "CAT_DEV"
      ;;
  esac

  _tep=$("$SETTINGS" get secure tts_enabled_plugins 2>/dev/null)
  case "$_tep" in
    ""|null)
      r_clear "有効なTTSプラグイン (tts_enabled_plugins) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "有効なTTSプラグイン (tts_enabled_plugins) = ${_tep}（設定されています。有効なTTSプラグインパッケージの一覧です）" "CAT_DEV"
      ;;
  esac

  _sqt=$("$SETTINGS" get secure sysui_qs_tiles 2>/dev/null)
  case "$_sqt" in
    ""|null)
      r_clear "クイック設定タイルの並び (sysui_qs_tiles) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "クイック設定タイルの並び (sysui_qs_tiles) = ${_sqt}（設定されています。クイック設定タイルの並び順です）" "CAT_DEV"
      ;;
  esac

  _qat=$("$SETTINGS" get secure qs_auto_tiles 2>/dev/null)
  case "$_qat" in
    ""|null)
      r_clear "自動追加済みクイック設定タイル (qs_auto_tiles) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "自動追加済みクイック設定タイル (qs_auto_tiles) = ${_qat}（設定されています。自動追加済みのクイック設定タイルです）" "CAT_DEV"
      ;;
  esac

  _pst=$("$SETTINGS" get secure people_strip 2>/dev/null)
  case "$_pst" in
    1)
      r_hit "会話ストリップ表示 (people_strip) が有効です" "CAT_DEV"
      ;;
    *)
      r_clear "会話ストリップ表示 (people_strip) は無効です" "CAT_DEV"
      ;;
  esac

  _nssu=$("$SETTINGS" get secure nearby_sharing_slice_uri 2>/dev/null)
  case "$_nssu" in
    ""|null)
      r_clear "ニアバイシェアリングスライスURI (nearby_sharing_slice_uri) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "ニアバイシェアリングスライスURI (nearby_sharing_slice_uri) = ${_nssu}（設定されています。ニアバイシェアリングのスキャン結果を表示するスライスのURIです）" "CAT_DEV"
      ;;
  esac

  _npf=$("$SETTINGS" get secure nfc_payment_foreground 2>/dev/null)
  case "$_npf" in
    1)
      r_hit "NFC決済のフォアグラウンド優先 (nfc_payment_foreground) が有効です" "CAT_DEV"
      ;;
    *)
      r_clear "NFC決済のフォアグラウンド優先 (nfc_payment_foreground) は無効です" "CAT_DEV"
      ;;
  esac

  _ksu=$("$SETTINGS" get secure keyguard_slice_uri 2>/dev/null)
  case "$_ksu" in
    ""|null)
      r_clear "キーガードスライスURI (keyguard_slice_uri) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "キーガードスライスURI (keyguard_slice_uri) = ${_ksu}（設定されています。ロック画面に表示されるスライスのURIです）" "CAT_DEV"
      ;;
  esac

  _afsu=$("$SETTINGS" get secure autofill_service_search_uri 2>/dev/null)
  case "$_afsu" in
    ""|null)
      r_clear "自動入力サービス検索URI (autofill_service_search_uri) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力サービス検索URI (autofill_service_search_uri) = ${_afsu}（設定されています。自動入力サービスを探すためのクエリURIです）" "CAT_DEV"
      ;;
  esac

  _enpap=$("$SETTINGS" get secure enabled_notification_policy_access_packages 2>/dev/null)
  case "$_enpap" in
    ""|null)
      r_clear "通知ポリシーアクセス許可パッケージ (enabled_notification_policy_access_packages) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "通知ポリシーアクセス許可パッケージ (enabled_notification_policy_access_packages) = ${_enpap}（設定されています。おやすみモードの管理を許可されたパッケージです）" "CAT_DEV"
      ;;
  esac

  _pssu=$("$SETTINGS" get secure print_service_search_uri 2>/dev/null)
  case "$_pssu" in
    ""|null)
      r_clear "印刷サービス検索URI (print_service_search_uri) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "印刷サービス検索URI (print_service_search_uri) = ${_pssu}（設定されています。印刷サービスを探すためのクエリURIです）" "CAT_DEV"
      ;;
  esac

  _paysu=$("$SETTINGS" get secure payment_service_search_uri 2>/dev/null)
  case "$_paysu" in
    ""|null)
      r_clear "決済サービス検索URI (payment_service_search_uri) は未設定です" "CAT_DEV"
      ;;
    *)
      r_hit "決済サービス検索URI (payment_service_search_uri) = ${_paysu}（設定されています。NFC決済サービスを探すためのクエリURIです）" "CAT_DEV"
      ;;
  esac

  _eps=$("$SETTINGS" get secure enabled_print_services 2>/dev/null)
  case "$_eps" in
    ""|null)
      r_clear "有効な印刷サービス (enabled_print_services) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "有効な印刷サービス (enabled_print_services) = ${_eps}（設定されています。有効化されている印刷サービスのコンポーネント一覧です）" "CAT_DEV"
      ;;
  esac

  _simst=$("$SETTINGS" get secure selected_input_method_subtype 2>/dev/null)
  case "$_simst" in
    ""|null|-1)
      r_clear "選択中の入力方法サブタイプ (selected_input_method_subtype) は未選択です" "CAT_DEV"
      ;;
    *)
      r_hit "選択中の入力方法サブタイプ (selected_input_method_subtype) = ${_simst}（選択されています。既定で使う入力方法サブタイプのIDです）" "CAT_DEV"
      ;;
  esac

  _evl=$("$SETTINGS" get secure enabled_vr_listeners 2>/dev/null)
  case "$_evl" in
    ""|null)
      r_clear "有効なVRリスナー (enabled_vr_listeners) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "有効なVRリスナー (enabled_vr_listeners) = ${_evl}（設定されています。VRモードのリスナーとして許可されたサービスコンポーネントです）" "CAT_DEV"
      ;;
  esac

  _ast=$("$SETTINGS" get secure assistant 2>/dev/null)
  case "$_ast" in
    ""|null)
      r_clear "アシスタント (assistant) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アシスタント (assistant) = ${_ast}（設定されています。現在選択されているアシスタントのコンポーネントです）" "CAT_DEV"
      ;;
  esac

  _ssdc=$("$SETTINGS" get secure screensaver_default_component 2>/dev/null)
  case "$_ssdc" in
    ""|null)
      r_clear "スクリーンセーバーの既定コンポーネント (screensaver_default_component) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "スクリーンセーバーの既定コンポーネント (screensaver_default_component) = ${_ssdc}（設定されています。スクリーンセーバーとして起動する既定のコンポーネントです）" "CAT_DEV"
      ;;
  esac

  _btr=$("$SETTINGS" get secure backup_transport 2>/dev/null)
  case "$_btr" in
    ""|null)
      r_clear "バックアップトランスポート (backup_transport) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バックアップトランスポート (backup_transport) = ${_btr}（設定されています。バックアップ／復元に使うトランスポートのコンポーネントです）" "CAT_DEV"
      ;;
  esac

  _skg=$("$SETTINGS" get secure skip_gesture 2>/dev/null)
  case "$_skg" in
    1)
      r_hit "メディアスキップジェスチャー (skip_gesture) = 1（有効です。メディアをスキップするジェスチャーが使える設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "メディアスキップジェスチャー (skip_gesture) = 0（無効です。メディアをスキップするジェスチャーは使えません）" "CAT_DEV"
      ;;
    *)
      r_unknown "メディアスキップジェスチャー (skip_gesture): 値が取得できませんでした"
      ;;
  esac

  _ldpm=$("$SETTINGS" get secure lockdown_in_power_menu 2>/dev/null)
  case "$_ldpm" in
    1)
      r_hit "電源メニューのロックダウン表示 (lockdown_in_power_menu) = 1（有効です。電源メニューにロックダウンボタンが表示される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "電源メニューのロックダウン表示 (lockdown_in_power_menu) = 0（無効です。電源メニューにロックダウンボタンは表示されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "電源メニューのロックダウン表示 (lockdown_in_power_menu): 値が取得できませんでした"
      ;;
  esac

  _lsoie=$("$SETTINGS" get secure lock_screen_owner_info_enabled 2>/dev/null)
  case "$_lsoie" in
    1)
      r_hit "ロック画面の所有者情報表示 (lock_screen_owner_info_enabled) = 1（有効です。ロック画面に所有者情報を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面の所有者情報表示 (lock_screen_owner_info_enabled) = 0（無効です。ロック画面に所有者情報は表示されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面の所有者情報表示 (lock_screen_owner_info_enabled): 値が取得できませんでした"
      ;;
  esac

  _ssc=$("$SETTINGS" get secure screensaver_components 2>/dev/null)
  case "$_ssc" in
    ""|null)
      r_clear "スクリーンセーバーのコンポーネント (screensaver_components) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "スクリーンセーバーのコンポーネント (screensaver_components) = ${_ssc}（設定されています。スクリーンセーバーとして起動するコンポーネントです）" "CAT_DEV"
      ;;
  esac

  _cutout=$("$SETTINGS" get global emulate_display_cutout 2>/dev/null)
  case "$_cutout" in
    0)
      r_clear "ディスプレイカットアウトのエミュレーション (emulate_display_cutout) = 0（無効です）" "CAT_DEV"
      ;;
    1)
      r_hit "ディスプレイカットアウトのエミュレーション (emulate_display_cutout) = 1（有効です。ノッチ等の切り欠き表示がエミュレーションされている設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ディスプレイカットアウトのエミュレーション (emulate_display_cutout): 値が取得できませんでした"
      ;;
  esac

  _chanwarn=$("$SETTINGS" get global show_notification_channel_warnings 2>/dev/null)
  case "$_chanwarn" in
    1)
      r_hit "通知チャンネル警告の表示 (show_notification_channel_warnings) = 1（有効です。有効なチャンネルを指定しない通知でトーストが表示される開発者向け設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "通知チャンネル警告の表示 (show_notification_channel_warnings) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "通知チャンネル警告の表示 (show_notification_channel_warnings): 値が取得できませんでした"
      ;;
  esac

  _dsize=$("$SETTINGS" get global display_size_forced 2>/dev/null)
  case "$_dsize" in
    ""|null)
      r_clear "強制ディスプレイサイズ (display_size_forced) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "強制ディスプレイサイズ (display_size_forced) = ${_dsize}（ディスプレイサイズが実サイズと異なる値に強制設定されています）" "CAT_DEV"
      ;;
  esac

  _dscale=$("$SETTINGS" get global display_scaling_force 2>/dev/null)
  case "$_dscale" in
    1)
      r_hit "ディスプレイ拡大縮小の強制 (display_scaling_force) = 1（有効です。ディスプレイの拡大縮小が無効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ディスプレイ拡大縮小の強制 (display_scaling_force) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ディスプレイ拡大縮小の強制 (display_scaling_force): 値が取得できませんでした"
      ;;
  esac

  _wifiscan=$("$SETTINGS" get global wifi_scan_always_enabled 2>/dev/null)
  case "$_wifiscan" in
    1)
      r_hit "Wi-Fiスキャンを常に許可 (wifi_scan_always_enabled) = 1（有効です。Wi-Fiオフ時でもスキャンが可能な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fiスキャンを常に許可 (wifi_scan_always_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiスキャンを常に許可 (wifi_scan_always_enabled): 値が取得できませんでした"
      ;;
  esac

  _blescan=$("$SETTINGS" get global ble_scan_always_enabled 2>/dev/null)
  case "$_blescan" in
    1)
      r_hit "BLEスキャンを常に許可 (ble_scan_always_enabled) = 1（有効です。Bluetoothオフ時でもBLEスキャンが可能な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "BLEスキャンを常に許可 (ble_scan_always_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "BLEスキャンを常に許可 (ble_scan_always_enabled): 値が取得できませんでした"
      ;;
  esac

  _theater=$("$SETTINGS" get global theater_mode_on 2>/dev/null)
  case "$_theater" in
    1)
      r_hit "シアターモード (theater_mode_on) = 1（有効です。画面を消灯し通知で起こさない設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "シアターモード (theater_mode_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "シアターモード (theater_mode_on): 値が取得できませんでした"
      ;;
  esac

  _wifidisp=$("$SETTINGS" get global wifi_display_on 2>/dev/null)
  case "$_wifidisp" in
    1)
      r_hit "Wi-Fiディスプレイ (wifi_display_on) = 1（有効です。ワイヤレスディスプレイ接続が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fiディスプレイ (wifi_display_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiディスプレイ (wifi_display_on): 値が取得できませんでした"
      ;;
  esac

  _shadow=$("$SETTINGS" get global render_shadows_in_compositor 2>/dev/null)
  case "$_shadow" in
    1)
      r_hit "ウィンドウ影のコンポジター描画 (render_shadows_in_compositor) = 1（有効です。ウィンドウの影をシステムコンポジターが描画する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ウィンドウ影のコンポジター描画 (render_shadows_in_compositor) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ウィンドウ影のコンポジター描画 (render_shadows_in_compositor): 値が取得できませんでした"
      ;;
  esac

  _rtl=$("$SETTINGS" get global debug.force_rtl 2>/dev/null)
  case "$_rtl" in
    1)
      r_hit "RTLレイアウトの強制 (debug.force_rtl) = 1（有効です。レイアウト方向が右から左へ強制される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "RTLレイアウトの強制 (debug.force_rtl) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "RTLレイアウトの強制 (debug.force_rtl): 値が取得できませんでした"
      ;;
  esac

  _zen=$("$SETTINGS" get global zen_mode 2>/dev/null)
  case "$_zen" in
    0)
      r_clear "サイレントモード (zen_mode) = 0（無効です）" "CAT_DEV"
      ;;
    1|2|3)
      r_hit "サイレントモード (zen_mode) = $_zen（有効です。通知を制限するサイレントモードが有効な設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "サイレントモード (zen_mode): 値が取得できませんでした"
      ;;
  esac

  _lowpower=$("$SETTINGS" get global low_power 2>/dev/null)
  case "$_lowpower" in
    1)
      r_hit "バッテリーセーバー (low_power) = 1（有効です。バッテリーセーバーが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "バッテリーセーバー (low_power) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "バッテリーセーバー (low_power): 値が取得できませんでした"
      ;;
  esac

  _airplane=$("$SETTINGS" get global airplane_mode_on 2>/dev/null)
  case "$_airplane" in
    1)
      r_hit "機内モード (airplane_mode_on) = 1（有効です。機内モードが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "機内モード (airplane_mode_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "機内モード (airplane_mode_on): 値が取得できませんでした"
      ;;
  esac

  _roaming=$("$SETTINGS" get global data_roaming 2>/dev/null)
  case "$_roaming" in
    1)
      r_hit "データローミング (data_roaming) = 1（有効です。データローミングが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "データローミング (data_roaming) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "データローミング (data_roaming): 値が取得できませんでした"
      ;;
  esac

  _autotime=$("$SETTINGS" get global auto_time 2>/dev/null)
  case "$_autotime" in
    0)
      r_hit "日時の自動設定 (auto_time) = 0（手動です。日時が自動設定でない状態です）" "CAT_DEV"
      ;;
    1)
      r_clear "日時の自動設定 (auto_time) = 1（自動です）" "CAT_DEV"
      ;;
    *)
      r_unknown "日時の自動設定 (auto_time): 値が取得できませんでした"
      ;;
  esac

  _autotz=$("$SETTINGS" get global auto_time_zone 2>/dev/null)
  case "$_autotz" in
    0)
      r_hit "タイムゾーンの自動設定 (auto_time_zone) = 0（手動です。タイムゾーンが自動設定でない状態です）" "CAT_DEV"
      ;;
    1)
      r_clear "タイムゾーンの自動設定 (auto_time_zone) = 1（自動です）" "CAT_DEV"
      ;;
    *)
      r_unknown "タイムゾーンの自動設定 (auto_time_zone): 値が取得できませんでした"
      ;;
  esac

  _bton=$("$SETTINGS" get global bluetooth_on 2>/dev/null)
  case "$_bton" in
    1)
      r_hit "Bluetooth (bluetooth_on) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "Bluetooth (bluetooth_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Bluetooth (bluetooth_on): 値が取得できませんでした"
      ;;
  esac

  _wifion=$("$SETTINGS" get global wifi_on 2>/dev/null)
  case "$_wifion" in
    1)
      r_hit "Wi-Fi (wifi_on) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fi (wifi_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fi (wifi_on): 値が取得できませんでした"
      ;;
  esac

  _httpproxy=$("$SETTINGS" get global http_proxy 2>/dev/null)
  case "$_httpproxy" in
    ""|null)
      r_clear "グローバルHTTPプロキシ (http_proxy) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバルHTTPプロキシ (http_proxy) = ${_httpproxy}（全通信がプロキシ経由になる設定です）" "CAT_DEV"
      ;;
  esac

  _cpmode=$("$SETTINGS" get global captive_portal_mode 2>/dev/null)
  case "$_cpmode" in
    1)
      r_clear "キャプティブポータル検出 (captive_portal_mode) = 1（標準の検出です）" "CAT_DEV"
      ;;
    0|2)
      r_hit "キャプティブポータル検出 (captive_portal_mode) = ${_cpmode}（標準と異なる検出設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "キャプティブポータル検出 (captive_portal_mode): 値が取得できませんでした"
      ;;
  esac

  _mobiledata=$("$SETTINGS" get global mobile_data 2>/dev/null)
  case "$_mobiledata" in
    1)
      r_clear "モバイルデータ (mobile_data) = 1（許可されています）" "CAT_DEV"
      ;;
    0)
      r_hit "モバイルデータ (mobile_data) = 0（ユーザーにより無効化されている設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "モバイルデータ (mobile_data): 値が取得できませんでした"
      ;;
  esac

  _headsup=$("$SETTINGS" get global heads_up_notifications_enabled 2>/dev/null)
  case "$_headsup" in
    1)
      r_clear "ヘッドアップ通知 (heads_up_notifications_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_hit "ヘッドアップ通知 (heads_up_notifications_enabled) = 0（無効化されている設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ヘッドアップ通知 (heads_up_notifications_enabled): 値が取得できませんでした"
      ;;
  esac

  _setinstall=$("$SETTINGS" get global set_install_location 2>/dev/null)
  case "$_setinstall" in
    1)
      r_hit "インストール場所の選択 (set_install_location) = 1（ユーザーがデフォルトのインストール場所を選べる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "インストール場所の選択 (set_install_location) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "インストール場所の選択 (set_install_location): 値が取得できませんでした"
      ;;
  esac

  _definstall=$("$SETTINGS" get global default_install_location 2>/dev/null)
  case "$_definstall" in
    0)
      r_clear "デフォルトのインストール場所 (default_install_location) = 0（自動：システムが判断します）" "CAT_DEV"
      ;;
    1|2)
      r_hit "デフォルトのインストール場所 (default_install_location) = $_definstall（自動以外に固定されている設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "デフォルトのインストール場所 (default_install_location): 値が取得できませんでした"
      ;;
  esac

  _wfdcert=$("$SETTINGS" get global wifi_display_certification_on 2>/dev/null)
  case "$_wfdcert" in
    1)
      r_hit "Wi-Fiディスプレイ認証モード (wifi_display_certification_on) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fiディスプレイ認証モード (wifi_display_certification_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiディスプレイ認証モード (wifi_display_certification_on): 値が取得できませんでした"
      ;;
  esac

  _wifimacrand=$("$SETTINGS" get global wifi_connected_mac_randomization_enabled 2>/dev/null)
  case "$_wifimacrand" in
    1)
      r_hit "Wi-Fi接続時のMACランダム化 (wifi_connected_mac_randomization_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fi接続時のMACランダム化 (wifi_connected_mac_randomization_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fi接続時のMACランダム化 (wifi_connected_mac_randomization_enabled): 値が取得できませんでした"
      ;;
  esac

  _artverif=$("$SETTINGS" get global art_verifier_verify_debuggable 2>/dev/null)
  case "$_artverif" in
    1)
      r_hit "ARTデバッグ可能アプリの検証 (art_verifier_verify_debuggable) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "ARTデバッグ可能アプリの検証 (art_verifier_verify_debuggable) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ARTデバッグ可能アプリの検証 (art_verifier_verify_debuggable): 値が取得できませんでした"
      ;;
  esac

  _crashdlg=$("$SETTINGS" get global show_first_crash_dialog 2>/dev/null)
  case "$_crashdlg" in
    1)
      r_hit "初回クラッシュダイアログ (show_first_crash_dialog) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "初回クラッシュダイアログ (show_first_crash_dialog) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "初回クラッシュダイアログ (show_first_crash_dialog): 値が取得できませんでした"
      ;;
  esac

  _winblur=$("$SETTINGS" get global disable_window_blurs 2>/dev/null)
  case "$_winblur" in
    1)
      r_hit "ウィンドウブラーの無効化 (disable_window_blurs) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "ウィンドウブラーの無効化 (disable_window_blurs) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ウィンドウブラーの無効化 (disable_window_blurs): 値が取得できませんでした"
      ;;
  esac

  _apperr=$("$SETTINGS" get global send_action_app_error 2>/dev/null)
  case "$_apperr" in
    1)
      r_hit "アプリエラーの報告送信 (send_action_app_error) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "アプリエラーの報告送信 (send_action_app_error) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アプリエラーの報告送信 (send_action_app_error): 値が取得できませんでした"
      ;;
  esac

  _hideerr=$("$SETTINGS" get global hide_error_dialogs 2>/dev/null)
  case "$_hideerr" in
    1)
      r_hit "エラーダイアログの非表示 (hide_error_dialogs) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "エラーダイアログの非表示 (hide_error_dialogs) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "エラーダイアログの非表示 (hide_error_dialogs): 値が取得できませんでした"
      ;;
  esac

  _backanim=$("$SETTINGS" get global enable_back_animation 2>/dev/null)
  case "$_backanim" in
    1)
      r_hit "バック操作のプレビューアニメーション (enable_back_animation) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "バック操作のプレビューアニメーション (enable_back_animation) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "バック操作のプレビューアニメーション (enable_back_animation): 値が取得できませんでした"
      ;;
  esac

  _wifithrottle=$("$SETTINGS" get global wifi_scan_throttle_enabled 2>/dev/null)
  case "$_wifithrottle" in
    1)
      r_hit "Wi-Fiスキャンのスロットリング (wifi_scan_throttle_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fiスキャンのスロットリング (wifi_scan_throttle_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiスキャンのスロットリング (wifi_scan_throttle_enabled): 値が取得できませんでした"
      ;;
  esac

  _restartdlg=$("$SETTINGS" get global show_restart_in_crash_dialog 2>/dev/null)
  case "$_restartdlg" in
    1)
      r_hit "クラッシュダイアログの再起動オプション (show_restart_in_crash_dialog) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "クラッシュダイアログの再起動オプション (show_restart_in_crash_dialog) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "クラッシュダイアログの再起動オプション (show_restart_in_crash_dialog): 値が取得できませんでした"
      ;;
  esac

  _adaptconn=$("$SETTINGS" get global adaptive_connectivity_enabled 2>/dev/null)
  case "$_adaptconn" in
    1)
      r_hit "アダプティブ接続 (adaptive_connectivity_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "アダプティブ接続 (adaptive_connectivity_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アダプティブ接続 (adaptive_connectivity_enabled): 値が取得できませんでした"
      ;;
  esac

  _agps=$("$SETTINGS" get global assisted_gps_enabled 2>/dev/null)
  case "$_agps" in
    1)
      r_hit "アシストGPS (assisted_gps_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "アシストGPS (assisted_gps_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アシストGPS (assisted_gps_enabled): 値が取得できませんでした"
      ;;
  esac

  _satmode=$("$SETTINGS" get global satellite_mode_enabled 2>/dev/null)
  case "$_satmode" in
    1)
      r_hit "衛星モード (satellite_mode_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "衛星モード (satellite_mode_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "衛星モード (satellite_mode_enabled): 値が取得できませんでした"
      ;;
  esac

  _addusers=$("$SETTINGS" get global add_users_when_locked 2>/dev/null)
  case "$_addusers" in
    1)
      r_hit "ロック画面からのユーザー追加 (add_users_when_locked) = 1（許可されています）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面からのユーザー追加 (add_users_when_locked) = 0（許可されていません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面からのユーザー追加 (add_users_when_locked): 値が取得できませんでした"
      ;;
  esac

  _adbdisconn=$("$SETTINGS" get global adb_disconnect_sessions_on_revoke 2>/dev/null)
  case "$_adbdisconn" in
    1)
      r_hit "ADBセッションの失効時切断 (adb_disconnect_sessions_on_revoke) = 1（デバッグ承認の取り消し時に既存のADBセッションを切断する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ADBセッションの失効時切断 (adb_disconnect_sessions_on_revoke) = 0（デバッグ承認を取り消しても既存のADBセッションは切断されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ADBセッションの失効時切断 (adb_disconnect_sessions_on_revoke): 値が取得できませんでした"
      ;;
  esac

  _viewattrpkg=$("$SETTINGS" get global debug_view_attributes_application_package 2>/dev/null)
  case "$_viewattrpkg" in
    ""|null)
      r_clear "ビュー属性の保存を許可されたアプリ (debug_view_attributes_application_package) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ビュー属性の保存を許可されたアプリ (debug_view_attributes_application_package) = ${_viewattrpkg}（ビューの属性データを保存できるアプリが指定されています）" "CAT_DEV"
      ;;
  esac

  _usbmass=$("$SETTINGS" get global usb_mass_storage_enabled 2>/dev/null)
  case "$_usbmass" in
    1)
      r_hit "USBマスストレージ (usb_mass_storage_enabled) = 1（USBマスストレージが有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "USBマスストレージ (usb_mass_storage_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "USBマスストレージ (usb_mass_storage_enabled): 値が取得できませんでした"
      ;;
  esac

  _dunreq=$("$SETTINGS" get global tether_dun_required 2>/dev/null)
  case "$_dunreq" in
    1)
      r_hit "テザリングのDUN APN必須 (tether_dun_required) = 1（テザリングにDUN APNが必須の設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "テザリングのDUN APN必須 (tether_dun_required) = 0（DUN APNは必須ではありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "テザリングのDUN APN必須 (tether_dun_required): 値が取得できませんでした"
      ;;
  esac

  _wifiwake=$("$SETTINGS" get global wifi_wakeup_enabled 2>/dev/null)
  case "$_wifiwake" in
    1)
      r_hit "Wi-Fiウェイクアップ (wifi_wakeup_enabled) = 1（Wi-Fiを自動でオンにするウェイクアップ機能が有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fiウェイクアップ (wifi_wakeup_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiウェイクアップ (wifi_wakeup_enabled): 値が取得できませんでした"
      ;;
  esac

  _badawifi=$("$SETTINGS" get global network_avoid_bad_wifi 2>/dev/null)
  case "$_badawifi" in
    1)
      r_hit "不良Wi-Fiの回避 (network_avoid_bad_wifi) = 1（インターネット接続を失ったWi-Fiから自動で切り替える設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "不良Wi-Fiの回避 (network_avoid_bad_wifi) = 0（不良Wi-Fiを回避しない設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "不良Wi-Fiの回避 (network_avoid_bad_wifi): 値が取得できませんでした"
      ;;
  esac

  _wifinotif=$("$SETTINGS" get global wifi_networks_available_notification_on 2>/dev/null)
  case "$_wifinotif" in
    1)
      r_hit "オープンネットワークの通知 (wifi_networks_available_notification_on) = 1（接続可能なオープンネットワークが見つかった時に通知する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "オープンネットワークの通知 (wifi_networks_available_notification_on) = 0（通知しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "オープンネットワークの通知 (wifi_networks_available_notification_on): 値が取得できませんでした"
      ;;
  esac

  _cphttps=$("$SETTINGS" get global captive_portal_use_https 2>/dev/null)
  case "$_cphttps" in
    0)
      r_hit "キャプティブポータルのHTTPS検証 (captive_portal_use_https) = 0（ネットワーク検証でのHTTPS使用が無効化されている設定です）" "CAT_DEV"
      ;;
    1)
      r_clear "キャプティブポータルのHTTPS検証 (captive_portal_use_https) = 1（HTTPSでネットワーク検証を行う設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "キャプティブポータルのHTTPS検証 (captive_portal_use_https): 値が取得できませんでした"
      ;;
  esac

  _cphttp=$("$SETTINGS" get global captive_portal_http_url 2>/dev/null)
  case "$_cphttp" in
    ""|null)
      r_clear "キャプティブポータルのHTTP検証URL (captive_portal_http_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャプティブポータルのHTTP検証URL (captive_portal_http_url) = ${_cphttp}（標準と異なる検証先URLが指定されている設定です）" "CAT_DEV"
      ;;
  esac

  _wifisleep=$("$SETTINGS" get global wifi_sleep_policy 2>/dev/null)
  case "$_wifisleep" in
    2)
      r_hit "Wi-Fiスリープポリシー (wifi_sleep_policy) = 2（Wi-Fiをスリープさせない設定です）" "CAT_DEV"
      ;;
    0|1)
      r_clear "Wi-Fiスリープポリシー (wifi_sleep_policy) = ${_wifisleep}（標準のスリープポリシーです）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiスリープポリシー (wifi_sleep_policy): 値が取得できませんでした"
      ;;
  esac

  _cphttps=$("$SETTINGS" get global captive_portal_https_url 2>/dev/null)
  case "$_cphttps" in
    ""|null)
      r_clear "キャプティブポータルのHTTPS検証URL (captive_portal_https_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャプティブポータルのHTTPS検証URL (captive_portal_https_url) = ${_cphttps}（標準と異なる検証先URLが指定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netrec=$("$SETTINGS" get global network_recommendations_enabled 2>/dev/null)
  case "$_netrec" in
    1)
      r_hit "ネットワークの推奨 (network_recommendations_enabled) = 1（ネットワークの推奨が有効な設定です）" "CAT_DEV"
      ;;
    0|-1)
      r_clear "ネットワークの推奨 (network_recommendations_enabled) = ${_netrec}（ネットワークの推奨が無効な設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワークの推奨 (network_recommendations_enabled): 値が取得できませんでした"
      ;;
  esac

  _cpfb=$("$SETTINGS" get global captive_portal_fallback_url 2>/dev/null)
  case "$_cpfb" in
    ""|null)
      r_clear "キャプティブポータルのフォールバックURL (captive_portal_fallback_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャプティブポータルのフォールバックURL (captive_portal_fallback_url) = ${_cpfb}（標準と異なるフォールバック検証先URLが指定されている設定です）" "CAT_DEV"
      ;;
  esac

  _dhcpretry=$("$SETTINGS" get global wifi_max_dhcp_retry_count 2>/dev/null)
  case "$_dhcpretry" in
    ""|null)
      r_unknown "Wi-FiのDHCPリトライ上限 (wifi_max_dhcp_retry_count): 値が取得できませんでした"
      ;;
    *)
      r_hit "Wi-FiのDHCPリトライ上限 (wifi_max_dhcp_retry_count) = ${_dhcpretry}（DHCPリトライ上限が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _wificc=$("$SETTINGS" get global wifi_country_code 2>/dev/null)
  case "$_wificc" in
    ""|null)
      r_clear "Wi-Fiの国コード (wifi_country_code) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiの国コード (wifi_country_code) = ${_wificc}（802.11の国コードが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _wifiband=$("$SETTINGS" get global wifi_frequency_band 2>/dev/null)
  case "$_wifiband" in
    ""|null)
      r_unknown "Wi-Fiの周波数帯 (wifi_frequency_band): 値が取得できませんでした"
      ;;
    *)
      r_hit "Wi-Fiの周波数帯 (wifi_frequency_band) = ${_wifiband}（Wi-Fiの動作周波数帯が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _watchdog=$("$SETTINGS" get global wifi_watchdog_on 2>/dev/null)
  case "$_watchdog" in
    1)
      r_hit "Wi-Fiウォッチドッグ (wifi_watchdog_on) = 1（有効です。Wi-Fiウォッチドッグが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fiウォッチドッグ (wifi_watchdog_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiウォッチドッグ (wifi_watchdog_on): 値が取得できませんでした"
      ;;
  esac

  _poortest=$("$SETTINGS" get global wifi_watchdog_poor_network_test_enabled 2>/dev/null)
  case "$_poortest" in
    0)
      r_hit "Wi-Fi不良ネットワークテスト (wifi_watchdog_poor_network_test_enabled) = 0（無効です。不良ネットワーク回避テストが無効化されている設定です）" "CAT_DEV"
      ;;
    1)
      r_clear "Wi-Fi不良ネットワークテスト (wifi_watchdog_poor_network_test_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fi不良ネットワークテスト (wifi_watchdog_poor_network_test_enabled): 値が取得できませんでした"
      ;;
  esac

  _netscore=$("$SETTINGS" get global network_scoring_ui_enabled 2>/dev/null)
  case "$_netscore" in
    1)
      r_hit "ネットワークスコアのUI表示 (network_scoring_ui_enabled) = 1（有効です。ネットワーク品質スコアとバッジをUIに表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネットワークスコアのUI表示 (network_scoring_ui_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワークスコアのUI表示 (network_scoring_ui_enabled): 値が取得できませんでした"
      ;;
  esac

  _legacydhcp=$("$SETTINGS" get global tether_enable_legacy_dhcp_server 2>/dev/null)
  case "$_legacydhcp" in
    1)
      r_hit "テザリングの旧DHCPサーバー (tether_enable_legacy_dhcp_server) = 1（有効です。旧dnsmasq DHCPサーバーを使う設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "テザリングの旧DHCPサーバー (tether_enable_legacy_dhcp_server) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "テザリングの旧DHCPサーバー (tether_enable_legacy_dhcp_server): 値が取得できませんでした"
      ;;
  esac

  _mhlswitch=$("$SETTINGS" get global mhl_input_switching_enabled 2>/dev/null)
  case "$_mhlswitch" in
    1)
      r_hit "MHL入力の自動切替 (mhl_input_switching_enabled) = 1（有効です。モバイル端末を接続した時にTVがMHLポートへ切り替える設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "MHL入力の自動切替 (mhl_input_switching_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "MHL入力の自動切替 (mhl_input_switching_enabled): 値が取得できませんでした"
      ;;
  esac

  _mhlcharge=$("$SETTINGS" get global mhl_power_charge_enabled 2>/dev/null)
  case "$_mhlcharge" in
    1)
      r_hit "MHL接続時の充電 (mhl_power_charge_enabled) = 1（有効です。MHLポートに接続したモバイル端末をTVが充電する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "MHL接続時の充電 (mhl_power_charge_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "MHL接続時の充電 (mhl_power_charge_enabled): 値が取得できませんでした"
      ;;
  esac

  _callretry=$("$SETTINGS" get global call_auto_retry 2>/dev/null)
  case "$_callretry" in
    1)
      r_hit "通話の自動リトライ (call_auto_retry) = 1（有効です。CDMA系の通話で自動リトライが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "通話の自動リトライ (call_auto_retry) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "通話の自動リトライ (call_auto_retry): 値が取得できませんでした"
      ;;
  esac

  _emergaff=$("$SETTINGS" get global emergency_affordance_needed 2>/dev/null)
  case "$_emergaff" in
    1)
      r_hit "緊急アフォーダンスの必要状態 (emergency_affordance_needed) = 1（緊急アフォーダンスが必要と判定されている状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "緊急アフォーダンスの必要状態 (emergency_affordance_needed) = 0（不要な状態です）" "CAT_DEV"
      ;;
    *)
      r_unknown "緊急アフォーダンスの必要状態 (emergency_affordance_needed): 値が取得できませんでした"
      ;;
  esac

  _apmradios=$("$SETTINGS" get global airplane_mode_radios 2>/dev/null)
  case "$_apmradios" in
    ""|null)
      r_clear "機内モードで無効化する無線 (airplane_mode_radios) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "機内モードで無効化する無線 (airplane_mode_radios) = ${_apmradios}（機内モード時に無効化される無線の一覧が指定されている設定です）" "CAT_DEV"
      ;;
  esac

  _apmtoggle=$("$SETTINGS" get global airplane_mode_toggleable_radios 2>/dev/null)
  case "$_apmtoggle" in
    ""|null)
      r_clear "機内モードで再有効化できる無線 (airplane_mode_toggleable_radios) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "機内モードで再有効化できる無線 (airplane_mode_toggleable_radios) = ${_apmtoggle}（機内モード時でも手動で再有効化できる無線の一覧が指定されている設定です）" "CAT_DEV"
      ;;
  esac

  _satradios=$("$SETTINGS" get global satellite_mode_radios 2>/dev/null)
  case "$_satradios" in
    ""|null)
      r_clear "衛星モードで無効化する無線 (satellite_mode_radios) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "衛星モードで無効化する無線 (satellite_mode_radios) = ${_satradios}（衛星モード時に無効化される無線の一覧が指定されている設定です）" "CAT_DEV"
      ;;
  esac

  _btinterop=$("$SETTINGS" get global bluetooth_interoperability_list 2>/dev/null)
  case "$_btinterop" in
    ""|null)
      r_clear "Bluetooth相互運用回避リスト (bluetooth_interoperability_list) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth相互運用回避リスト (bluetooth_interoperability_list) = ${_btinterop}（Bluetoothの相互運用のための回避策一覧が指定されている設定です）" "CAT_DEV"
      ;;
  esac

  _ramping=$("$SETTINGS" get global apply_ramping_ringer 2>/dev/null)
  case "$_ramping" in
    1)
      r_hit "着信音のランピング (apply_ramping_ringer) = 1（有効です。着信音が徐々に大きくなる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "着信音のランピング (apply_ramping_ringer) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "着信音のランピング (apply_ramping_ringer): 値が取得できませんでした"
      ;;
  esac

  _netwatch=$("$SETTINGS" get global network_watchlist_enabled 2>/dev/null)
  case "$_netwatch" in
    1)
      r_hit "ネットワークウォッチリスト (network_watchlist_enabled) = 1（有効です。ネットワークウォッチリスト機能が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネットワークウォッチリスト (network_watchlist_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワークウォッチリスト (network_watchlist_enabled): 値が取得できませんでした"
      ;;
  esac

  _docksnd=$("$SETTINGS" get global dock_sounds_enabled 2>/dev/null)
  case "$_docksnd" in
    1)
      r_hit "ドック音 (dock_sounds_enabled) = 1（有効です。ドック接続時の音を鳴らす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ドック音 (dock_sounds_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ドック音 (dock_sounds_enabled): 値が取得できませんでした"
      ;;
  esac

  _pwrsnd=$("$SETTINGS" get global power_sounds_enabled 2>/dev/null)
  case "$_pwrsnd" in
    1)
      r_hit "電源音 (power_sounds_enabled) = 1（有効です。電池残量低下などの電源関連の音を鳴らす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "電源音 (power_sounds_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "電源音 (power_sounds_enabled): 値が取得できませんでした"
      ;;
  esac

  _dockacc=$("$SETTINGS" get global dock_sounds_enabled_when_accessbility 2>/dev/null)
  case "$_dockacc" in
    1)
      r_hit "ドック音（アクセシビリティ時） (dock_sounds_enabled_when_accessbility) = 1（有効です。アクセシビリティサービス利用時にドック接続時の音を鳴らす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ドック音（アクセシビリティ時） (dock_sounds_enabled_when_accessbility) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ドック音（アクセシビリティ時） (dock_sounds_enabled_when_accessbility): 値が取得できませんでした"
      ;;
  esac

  _chgsnd=$("$SETTINGS" get global charging_sounds_enabled 2>/dev/null)
  case "$_chgsnd" in
    1)
      r_hit "充電音 (charging_sounds_enabled) = 1（有効です。充電開始などの充電イベントで音を鳴らす設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "充電音 (charging_sounds_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "充電音 (charging_sounds_enabled): 値が取得できませんでした"
      ;;
  esac

  _chgvib=$("$SETTINGS" get global charging_vibration_enabled 2>/dev/null)
  case "$_chgvib" in
    1)
      r_hit "充電バイブレーション (charging_vibration_enabled) = 1（有効です。ワイヤレス充電イベントでバイブレーションする設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "充電バイブレーション (charging_vibration_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "充電バイブレーション (charging_vibration_enabled): 値が取得できませんでした"
      ;;
  esac

  _dockmedia=$("$SETTINGS" get global dock_audio_media_enabled 2>/dev/null)
  case "$_dockmedia" in
    1)
      r_hit "ドック音声メディア出力 (dock_audio_media_enabled) = 1（有効です。メディア再生にドックの音声出力を使う設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ドック音声メディア出力 (dock_audio_media_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ドック音声メディア出力 (dock_audio_media_enabled): 値が取得できませんでした"
      ;;
  esac

  _netstats=$("$SETTINGS" get global netstats_enabled 2>/dev/null)
  case "$_netstats" in
    1)
      r_hit "ネットワーク統計 (netstats_enabled) = 1（有効です。ネットワーク使用量の統計収集が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネットワーク統計 (netstats_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワーク統計 (netstats_enabled): 値が取得できませんでした"
      ;;
  esac

  _userswitch=$("$SETTINGS" get global user_switcher_enabled 2>/dev/null)
  case "$_userswitch" in
    1)
      r_hit "ユーザーの切り替え (user_switcher_enabled) = 1（有効です。ユーザーの切り替え・作成が許可されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ユーザーの切り替え (user_switcher_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ユーザーの切り替え (user_switcher_enabled): 値が取得できませんでした"
      ;;
  esac

  _netstatssample=$("$SETTINGS" get global netstats_sample_enabled 2>/dev/null)
  case "$_netstatssample" in
    1)
      r_hit "ネットワーク統計サンプリング (netstats_sample_enabled) = 1（有効です。ネットワーク統計のサンプリングが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネットワーク統計サンプリング (netstats_sample_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワーク統計サンプリング (netstats_sample_enabled): 値が取得できませんでした"
      ;;
  esac

  _netstatsaugment=$("$SETTINGS" get global netstats_augment_enabled 2>/dev/null)
  case "$_netstatsaugment" in
    1)
      r_hit "ネットワーク統計の拡張 (netstats_augment_enabled) = 1（有効です。ネットワーク統計の拡張収集が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネットワーク統計の拡張 (netstats_augment_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワーク統計の拡張 (netstats_augment_enabled): 値が取得できませんでした"
      ;;
  esac

  _netstatscombine=$("$SETTINGS" get global netstats_combine_subtype_enabled 2>/dev/null)
  case "$_netstatscombine" in
    1)
      r_hit "ネットワーク統計のサブタイプ統合 (netstats_combine_subtype_enabled) = 1（有効です。ネットワーク統計のサブタイプ統合が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネットワーク統計のサブタイプ統合 (netstats_combine_subtype_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワーク統計のサブタイプ統合 (netstats_combine_subtype_enabled): 値が取得できませんでした"
      ;;
  esac

  _netstatspoll=$("$SETTINGS" get global netstats_poll_interval 2>/dev/null)
  case "$_netstatspoll" in
    ""|null)
      r_unknown "ネットワーク統計のポーリング間隔 (netstats_poll_interval): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のポーリング間隔 (netstats_poll_interval) = ${_netstatspoll}（ネットワーク統計のポーリング間隔が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatstimecache=$("$SETTINGS" get global netstats_time_cache_max_age 2>/dev/null)
  case "$_netstatstimecache" in
    ""|null)
      r_unknown "ネットワーク統計の時刻キャッシュ最大保持期間 (netstats_time_cache_max_age): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計の時刻キャッシュ最大保持期間 (netstats_time_cache_max_age) = ${_netstatstimecache}（ネットワーク統計の時刻キャッシュ最大保持期間が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsalert=$("$SETTINGS" get global netstats_global_alert_bytes 2>/dev/null)
  case "$_netstatsalert" in
    ""|null)
      r_unknown "ネットワーク統計のグローバルアラートバイト数 (netstats_global_alert_bytes): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のグローバルアラートバイト数 (netstats_global_alert_bytes) = ${_netstatsalert}（ネットワーク統計のグローバルアラートバイト数が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsdevbucket=$("$SETTINGS" get global netstats_dev_bucket_duration 2>/dev/null)
  case "$_netstatsdevbucket" in
    ""|null)
      r_unknown "ネットワーク統計のデバイス別バケット期間 (netstats_dev_bucket_duration): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のデバイス別バケット期間 (netstats_dev_bucket_duration) = ${_netstatsdevbucket}（ネットワーク統計のデバイス別バケット期間が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsdevpersist=$("$SETTINGS" get global netstats_dev_persist_bytes 2>/dev/null)
  case "$_netstatsdevpersist" in
    ""|null)
      r_unknown "ネットワーク統計のデバイス別永続化バイト数 (netstats_dev_persist_bytes): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のデバイス別永続化バイト数 (netstats_dev_persist_bytes) = ${_netstatsdevpersist}（ネットワーク統計のデバイス別永続化バイト数が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsuidbucket=$("$SETTINGS" get global netstats_uid_bucket_duration 2>/dev/null)
  case "$_netstatsuidbucket" in
    ""|null)
      r_unknown "ネットワーク統計のUID別バケット期間 (netstats_uid_bucket_duration): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のUID別バケット期間 (netstats_uid_bucket_duration) = ${_netstatsuidbucket}（ネットワーク統計のUID別バケット期間が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsuidpersist=$("$SETTINGS" get global netstats_uid_persist_bytes 2>/dev/null)
  case "$_netstatsuidpersist" in
    ""|null)
      r_unknown "ネットワーク統計のUID別永続化バイト数 (netstats_uid_persist_bytes): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のUID別永続化バイト数 (netstats_uid_persist_bytes) = ${_netstatsuidpersist}（ネットワーク統計のUID別永続化バイト数が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsuidtagbucket=$("$SETTINGS" get global netstats_uid_tag_bucket_duration 2>/dev/null)
  case "$_netstatsuidtagbucket" in
    ""|null)
      r_unknown "ネットワーク統計のUIDタグ別バケット期間 (netstats_uid_tag_bucket_duration): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のUIDタグ別バケット期間 (netstats_uid_tag_bucket_duration) = ${_netstatsuidtagbucket}（ネットワーク統計のUIDタグ別バケット期間が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsuidtagpersist=$("$SETTINGS" get global netstats_uid_tag_persist_bytes 2>/dev/null)
  case "$_netstatsuidtagpersist" in
    ""|null)
      r_unknown "ネットワーク統計のUIDタグ別永続化バイト数 (netstats_uid_tag_persist_bytes): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のUIDタグ別永続化バイト数 (netstats_uid_tag_persist_bytes) = ${_netstatsuidtagpersist}（ネットワーク統計のUIDタグ別永続化バイト数が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsdevrotate=$("$SETTINGS" get global netstats_dev_rotate_age 2>/dev/null)
  case "$_netstatsdevrotate" in
    ""|null)
      r_unknown "ネットワーク統計のデバイス別ローテーション期間 (netstats_dev_rotate_age): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のデバイス別ローテーション期間 (netstats_dev_rotate_age) = ${_netstatsdevrotate}（ネットワーク統計のデバイス別ローテーション期間が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsdevdelete=$("$SETTINGS" get global netstats_dev_delete_age 2>/dev/null)
  case "$_netstatsdevdelete" in
    ""|null)
      r_unknown "ネットワーク統計のデバイス別削除期間 (netstats_dev_delete_age): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のデバイス別削除期間 (netstats_dev_delete_age) = ${_netstatsdevdelete}（ネットワーク統計のデバイス別削除期間が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsuidrotate=$("$SETTINGS" get global netstats_uid_rotate_age 2>/dev/null)
  case "$_netstatsuidrotate" in
    ""|null)
      r_unknown "ネットワーク統計のUID別ローテーション期間 (netstats_uid_rotate_age): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のUID別ローテーション期間 (netstats_uid_rotate_age) = ${_netstatsuidrotate}（ネットワーク統計のUID別ローテーション期間が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsuiddelete=$("$SETTINGS" get global netstats_uid_delete_age 2>/dev/null)
  case "$_netstatsuiddelete" in
    ""|null)
      r_unknown "ネットワーク統計のUID別削除期間 (netstats_uid_delete_age): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のUID別削除期間 (netstats_uid_delete_age) = ${_netstatsuiddelete}（ネットワーク統計のUID別削除期間が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsuidtagrotate=$("$SETTINGS" get global netstats_uid_tag_rotate_age 2>/dev/null)
  case "$_netstatsuidtagrotate" in
    ""|null)
      r_unknown "ネットワーク統計のUIDタグ別ローテーション期間 (netstats_uid_tag_rotate_age): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のUIDタグ別ローテーション期間 (netstats_uid_tag_rotate_age) = ${_netstatsuidtagrotate}（ネットワーク統計のUIDタグ別ローテーション期間が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netstatsuidtagdelete=$("$SETTINGS" get global netstats_uid_tag_delete_age 2>/dev/null)
  case "$_netstatsuidtagdelete" in
    ""|null)
      r_unknown "ネットワーク統計のUIDタグ別削除期間 (netstats_uid_tag_delete_age): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワーク統計のUIDタグ別削除期間 (netstats_uid_tag_delete_age) = ${_netstatsuidtagdelete}（ネットワーク統計のUIDタグ別削除期間が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netpolicyquota=$("$SETTINGS" get global netpolicy_quota_enabled 2>/dev/null)
  case "$_netpolicyquota" in
    1)
      r_hit "ネットワークポリシーのクォータ (netpolicy_quota_enabled) = 1（有効です。ネットワークポリシーのクォータが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネットワークポリシーのクォータ (netpolicy_quota_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワークポリシーのクォータ (netpolicy_quota_enabled): 値が取得できませんでした"
      ;;
  esac

  _netpolicyquotaunlim=$("$SETTINGS" get global netpolicy_quota_unlimited 2>/dev/null)
  case "$_netpolicyquotaunlim" in
    1)
      r_hit "ネットワークポリシーのクォータ無制限 (netpolicy_quota_unlimited) = 1（有効です。ネットワークポリシーのクォータが無制限な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネットワークポリシーのクォータ無制限 (netpolicy_quota_unlimited) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワークポリシーのクォータ無制限 (netpolicy_quota_unlimited): 値が取得できませんでした"
      ;;
  esac

  _netpolicyquotalimited=$("$SETTINGS" get global netpolicy_quota_limited 2>/dev/null)
  case "$_netpolicyquotalimited" in
    1)
      r_hit "ネットワークポリシーのクォータ制限 (netpolicy_quota_limited) = 1（有効です。ネットワークポリシーのクォータが制限されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネットワークポリシーのクォータ制限 (netpolicy_quota_limited) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワークポリシーのクォータ制限 (netpolicy_quota_limited): 値が取得できませんでした"
      ;;
  esac

  _netpolicyquotafracjobs=$("$SETTINGS" get global netpolicy_quota_frac_jobs 2>/dev/null)
  case "$_netpolicyquotafracjobs" in
    ""|null)
      r_unknown "ネットワークポリシーのクォータジョブ比率 (netpolicy_quota_frac_jobs): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワークポリシーのクォータジョブ比率 (netpolicy_quota_frac_jobs) = ${_netpolicyquotafracjobs}（ネットワークポリシーのクォータジョブ比率が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netpolicyquotafracmultipath=$("$SETTINGS" get global netpolicy_quota_frac_multipath 2>/dev/null)
  case "$_netpolicyquotafracmultipath" in
    ""|null)
      r_unknown "ネットワークポリシーのクォータマルチパス比率 (netpolicy_quota_frac_multipath): 値が取得できませんでした"
      ;;
    *)
      r_hit "ネットワークポリシーのクォータマルチパス比率 (netpolicy_quota_frac_multipath) = ${_netpolicyquotafracmultipath}（ネットワークポリシーのクォータマルチパス比率が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _netpolicyoverride=$("$SETTINGS" get global netpolicy_override_enabled 2>/dev/null)
  case "$_netpolicyoverride" in
    1)
      r_hit "ネットワークポリシーのオーバーライド (netpolicy_override_enabled) = 1（有効です。ネットワークポリシーのオーバーライドが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネットワークポリシーのオーバーライド (netpolicy_override_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネットワークポリシーのオーバーライド (netpolicy_override_enabled): 値が取得できませんでした"
      ;;
  esac

  _cpdetect=$("$SETTINGS" get global captive_portal_detection_enabled 2>/dev/null)
  case "$_cpdetect" in
    1)
      r_clear "キャプティブポータルの検出有効 (captive_portal_detection_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_hit "キャプティブポータルの検出有効 (captive_portal_detection_enabled) = 0（無効です。キャプティブポータルの検出が無効化されている設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "キャプティブポータルの検出有効 (captive_portal_detection_enabled): 値が取得できませんでした"
      ;;
  esac

  _cpserver=$("$SETTINGS" get global captive_portal_server 2>/dev/null)
  case "$_cpserver" in
    ""|null)
      r_clear "キャプティブポータルのサーバー (captive_portal_server) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャプティブポータルのサーバー (captive_portal_server) = ${_cpserver}（キャプティブポータルのサーバーが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _pdnsmode=$("$SETTINGS" get global private_dns_mode 2>/dev/null)
  case "$_pdnsmode" in
    opportunistic)
      r_clear "プライベートDNSのモード (private_dns_mode) = opportunistic（自動です）" "CAT_DEV"
      ;;
    off)
      r_hit "プライベートDNSのモード (private_dns_mode) = off（プライベートDNSが無効化されている設定です）" "CAT_DEV"
      ;;
    hostname)
      r_hit "プライベートDNSのモード (private_dns_mode) = hostname（特定のプロバイダーを指定する設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "プライベートDNSのモード (private_dns_mode): 値が取得できませんでした"
      ;;
  esac

  _pdnsspec=$("$SETTINGS" get global private_dns_specifier 2>/dev/null)
  case "$_pdnsspec" in
    ""|null)
      r_clear "プライベートDNSのプロバイダー (private_dns_specifier) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プライベートDNSのプロバイダー (private_dns_specifier) = ${_pdnsspec}（プライベートDNSのプロバイダーが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _otadisable=$("$SETTINGS" get global ota_disable_automatic_update 2>/dev/null)
  case "$_otadisable" in
    1)
      r_hit "OTA自動更新の無効化 (ota_disable_automatic_update) = 1（有効です。システム更新の自動適用が無効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "OTA自動更新の無効化 (ota_disable_automatic_update) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "OTA自動更新の無効化 (ota_disable_automatic_update): 値が取得できませんでした"
      ;;
  esac

  _enable16k=$("$SETTINGS" get global enable_16k_pages 2>/dev/null)
  case "$_enable16k" in
    1)
      r_hit "16Kページサイズカーネル (enable_16k_pages) = 1（有効です。16Kページサイズ対応カーネルで起動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "16Kページサイズカーネル (enable_16k_pages) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "16Kページサイズカーネル (enable_16k_pages): 値が取得できませんでした"
      ;;
  esac

  _removeguest=$("$SETTINGS" get global remove_guest_on_exit 2>/dev/null)
  case "$_removeguest" in
    1)
      r_hit "ゲスト終了時のゲスト削除 (remove_guest_on_exit) = 1（有効です。ゲストモード終了時にゲストユーザーが削除される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ゲスト終了時のゲスト削除 (remove_guest_on_exit) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ゲスト終了時のゲスト削除 (remove_guest_on_exit): 値が取得できませんでした"
      ;;
  esac

  _deviceprov=$("$SETTINGS" get global device_provisioned 2>/dev/null)
  case "$_deviceprov" in
    0)
      r_hit "デバイスのプロビジョニング (device_provisioned) = 0（未完了です。初期セットアップが完了していない状態です）" "CAT_DEV"
      ;;
    1)
      r_clear "デバイスのプロビジョニング (device_provisioned) = 1（完了しています）" "CAT_DEV"
      ;;
    *)
      r_unknown "デバイスのプロビジョニング (device_provisioned): 値が取得できませんでした"
      ;;
  esac

  _softaptimeout=$("$SETTINGS" get global soft_ap_timeout_enabled 2>/dev/null)
  case "$_softaptimeout" in
    1)
      r_hit "ソフトAPのタイムアウト (soft_ap_timeout_enabled) = 1（有効です。接続デバイスがない状態が続くとソフトウェアアクセスポイントが自動で停止する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ソフトAPのタイムアウト (soft_ap_timeout_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ソフトAPのタイムアウト (soft_ap_timeout_enabled): 値が取得できませんでした"
      ;;
  esac

  _uwbenabled=$("$SETTINGS" get global uwb_enabled 2>/dev/null)
  case "$_uwbenabled" in
    1)
      r_hit "UWB (uwb_enabled) = 1（有効です。超広帯域無線が有効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "UWB (uwb_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "UWB (uwb_enabled): 値が取得できませんでした"
      ;;
  esac

  _tethersupported=$("$SETTINGS" get global tether_supported 2>/dev/null)
  case "$_tethersupported" in
    1)
      r_hit "テザリング対応 (tether_supported) = 1（有効です。テザリングが利用可能な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "テザリング対応 (tether_supported) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "テザリング対応 (tether_supported): 値が取得できませんでした"
      ;;
  esac

  _cellularonboot=$("$SETTINGS" get global enable_cellular_on_boot 2>/dev/null)
  case "$_cellularonboot" in
    1)
      r_hit "起動時のセルラー有効化 (enable_cellular_on_boot) = 1（有効です。起動時にセルラーが有効化される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "起動時のセルラー有効化 (enable_cellular_on_boot) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "起動時のセルラー有効化 (enable_cellular_on_boot): 値が取得できませんでした"
      ;;
  esac

  _autotzexplicit=$("$SETTINGS" get global auto_time_zone_explicit 2>/dev/null)
  case "$_autotzexplicit" in
    1)
      r_hit "タイムゾーンの明示設定 (auto_time_zone_explicit) = 1（有効です。タイムゾーンが明示的に設定された状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "タイムゾーンの明示設定 (auto_time_zone_explicit) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "タイムゾーンの明示設定 (auto_time_zone_explicit): 値が取得できませんでした"
      ;;
  esac

  _reducemotion=$("$SETTINGS" get global reduce_motion 2>/dev/null)
  case "$_reducemotion" in
    1)
      r_hit "モーションの削減 (reduce_motion) = 1（有効です。モーションとアニメーションを減らす機能が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "モーションの削減 (reduce_motion) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "モーションの削減 (reduce_motion): 値が取得できませんでした"
      ;;
  esac

  _diskstats=$("$SETTINGS" get global enable_diskstats_logging 2>/dev/null)
  case "$_diskstats" in
    1)
      r_hit "ディスク統計ログ (enable_diskstats_logging) = 1（有効です。ディスク統計のログ記録タスクが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ディスク統計ログ (enable_diskstats_logging) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ディスク統計ログ (enable_diskstats_logging): 値が取得できませんでした"
      ;;
  esac

  _dynpower=$("$SETTINGS" get global dynamic_power_savings_enabled 2>/dev/null)
  case "$_dynpower" in
    1)
      r_hit "動的省電力 (dynamic_power_savings_enabled) = 1（有効です。動的な省電力ヒントが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "動的省電力 (dynamic_power_savings_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "動的省電力 (dynamic_power_savings_enabled): 値が取得できませんでした"
      ;;
  esac

  _wifialways=$("$SETTINGS" get global wifi_always_requested 2>/dev/null)
  case "$_wifialways" in
    1)
      r_hit "Wi-Fiの常時要求 (wifi_always_requested) = 1（有効です。高優先度ネットワーク接続時もWi-Fiデータ接続を維持する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fiの常時要求 (wifi_always_requested) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiの常時要求 (wifi_always_requested): 値が取得できませんでした"
      ;;
  esac

  _fstrim=$("$SETTINGS" get global fstrim_mandatory_interval 2>/dev/null)
  case "$_fstrim" in
    ""|null)
      r_clear "fstrimの強制間隔 (fstrim_mandatory_interval) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "fstrimの強制間隔 (fstrim_mandatory_interval) = ${_fstrim}（前回fstrimからの経過時間（ミリ秒）で、起動時に強制実行する間隔が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _wifiautojoin=$("$SETTINGS" get global wifi_enhanced_auto_join 2>/dev/null)
  case "$_wifiautojoin" in
    1)
      r_hit "Wi-Fiの拡張自動接続 (wifi_enhanced_auto_join) = 1（有効です。フレームワークがWi-Fiへの自動接続を担う設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fiの拡張自動接続 (wifi_enhanced_auto_join) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiの拡張自動接続 (wifi_enhanced_auto_join): 値が取得できませんでした"
      ;;
  esac

  _wifirssi=$("$SETTINGS" get global wifi_network_show_rssi 2>/dev/null)
  case "$_wifirssi" in
    1)
      r_hit "Wi-FiネットワークのRSSI表示 (wifi_network_show_rssi) = 1（有効です。設定画面でWi-Fiネットワークの受信信号強度を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-FiネットワークのRSSI表示 (wifi_network_show_rssi) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-FiネットワークのRSSI表示 (wifi_network_show_rssi): 値が取得できませんでした"
      ;;
  esac

  _adaptcharge=$("$SETTINGS" get global adaptive_charging_enabled 2>/dev/null)
  case "$_adaptcharge" in
    1)
      r_hit "アダプティブ充電 (adaptive_charging_enabled) = 1（有効です。バッテリーを保護するために充電速度を調整する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アダプティブ充電 (adaptive_charging_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アダプティブ充電 (adaptive_charging_enabled): 値が取得できませんでした"
      ;;
  esac

  _advprotect=$("$SETTINGS" get global advanced_protection_mode 2>/dev/null)
  case "$_advprotect" in
    1)
      r_hit "高度な保護モード (advanced_protection_mode) = 1（有効です。高度な保護機能が有効化されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "高度な保護モード (advanced_protection_mode) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "高度な保護モード (advanced_protection_mode): 値が取得できませんでした"
      ;;
  esac

  _pspace=$("$SETTINGS" get global show_people_space 2>/dev/null)
  case "$_pspace" in
    1)
      r_hit "People Space表示 (show_people_space) = 1（有効です。People Spaceを表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "People Space表示 (show_people_space) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "People Space表示 (show_people_space): 値が取得できませんでした"
      ;;
  esac

  _newnotifdismiss=$("$SETTINGS" get global show_new_notif_dismiss 2>/dev/null)
  case "$_newnotifdismiss" in
    1)
      r_hit "新しい通知の破棄表示 (show_new_notif_dismiss) = 1（有効です。新しい通知の破棄を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "新しい通知の破棄表示 (show_new_notif_dismiss) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "新しい通知の破棄表示 (show_new_notif_dismiss): 値が取得できませんでした"
      ;;
  esac

  _notiffeedback=$("$SETTINGS" get global notification_feedback_enabled 2>/dev/null)
  case "$_notiffeedback" in
    1)
      r_hit "通知フィードバック表示 (notification_feedback_enabled) = 1（有効です。通知アシスタントが変更した通知に指標を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "通知フィードバック表示 (notification_feedback_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "通知フィードバック表示 (notification_feedback_enabled): 値が取得できませんでした"
      ;;
  esac

  _smsprompt=$("$SETTINGS" get global multi_sim_sms_prompt 2>/dev/null)
  case "$_smsprompt" in
    1)
      r_hit "SMS送信時の回線選択表示 (multi_sim_sms_prompt) = 1（有効です。SMS送信時に回線の選択肢を表示する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "SMS送信時の回線選択表示 (multi_sim_sms_prompt) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "SMS送信時の回線選択表示 (multi_sim_sms_prompt): 値が取得できませんでした"
      ;;
  esac

  _modemstack=$("$SETTINGS" get global modem_stack_enabled_for_slot 2>/dev/null)
  case "$_modemstack" in
    1)
      r_hit "モデムスタックの有効状態 (modem_stack_enabled_for_slot) = 1（有効です。物理スロットに対応する論理モデムが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "モデムスタックの有効状態 (modem_stack_enabled_for_slot) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "モデムスタックの有効状態 (modem_stack_enabled_for_slot): 値が取得できませんでした"
      ;;
  esac

  _contactagg=$("$SETTINGS" get global new_contact_aggregator 2>/dev/null)
  case "$_contactagg" in
    1)
      r_hit "新しい連絡先アグリゲーター (new_contact_aggregator) = 1（有効です。新しい連絡先の集約機能を使う設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "新しい連絡先アグリゲーター (new_contact_aggregator) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "新しい連絡先アグリゲーター (new_contact_aggregator): 値が取得できませんでした"
      ;;
  esac

  _cellon=$("$SETTINGS" get global cell_on 2>/dev/null)
  case "$_cellon" in
    1)
      r_hit "セルの有効状態 (cell_on) = 1（有効です。モバイル回線のセル機能が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "セルの有効状態 (cell_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "セルの有効状態 (cell_on): 値が取得できませんでした"
      ;;
  esac

  _lteforced=$("$SETTINGS" get global lte_service_forced 2>/dev/null)
  case "$_lteforced" in
    1)
      r_hit "LTEサービスの強制状態 (lte_service_forced) = 1（有効です。LTEを優先ネットワークとして使う状態が強制される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "LTEサービスの強制状態 (lte_service_forced) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "LTEサービスの強制状態 (lte_service_forced): 値が取得できませんでした"
      ;;
  esac

  _zram=$("$SETTINGS" get global zram_enabled 2>/dev/null)
  case "$_zram" in
    1)
      r_hit "ZRAMの有効状態 (zram_enabled) = 1（有効です。圧縮メモリ（ZRAM）が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ZRAMの有効状態 (zram_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ZRAMの有効状態 (zram_enabled): 値が取得できませんでした"
      ;;
  esac

  _contactswal=$("$SETTINGS" get global contacts_database_wal_enabled 2>/dev/null)
  case "$_contactswal" in
    1)
      r_hit "連絡先データベースのWALモード (contacts_database_wal_enabled) = 1（有効です。連絡先データベースのジャーナルモードWALが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "連絡先データベースのWALモード (contacts_database_wal_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "連絡先データベースのWALモード (contacts_database_wal_enabled): 値が取得できませんでした"
      ;;
  esac

  _hotword=$("$SETTINGS" get global hotword_detection_enabled 2>/dev/null)
  case "$_hotword" in
    1)
      r_hit "ホットワード検出の有効状態 (hotword_detection_enabled) = 1（有効です。音声ホットワード検出が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ホットワード検出の有効状態 (hotword_detection_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ホットワード検出の有効状態 (hotword_detection_enabled): 値が取得できませんでした"
      ;;
  esac

  _dyncolor=$("$SETTINGS" get global dynamic_color_theme_enabled 2>/dev/null)
  case "$_dyncolor" in
    1)
      r_hit "ダイナミックカラーテーマの有効状態 (dynamic_color_theme_enabled) = 1（有効です。ダイナミックカラー（Material You）テーマが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ダイナミックカラーテーマの有効状態 (dynamic_color_theme_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ダイナミックカラーテーマの有効状態 (dynamic_color_theme_enabled): 値が取得できませんでした"
      ;;
  esac

  _ungaze=$("$SETTINGS" get global ungaze_sleep_enabled 2>/dev/null)
  case "$_ungaze" in
    1)
      r_hit "視線外しスリープの有効状態 (ungaze_sleep_enabled) = 1（有効です。視線を外した時にスリープする設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "視線外しスリープの有効状態 (ungaze_sleep_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "視線外しスリープの有効状態 (ungaze_sleep_enabled): 値が取得できませんでした"
      ;;
  esac

  _newappnotif=$("$SETTINGS" get global show_new_app_installed_notification_enabled 2>/dev/null)
  case "$_newappnotif" in
    1)
      r_hit "新規アプリインストール通知の有効状態 (show_new_app_installed_notification_enabled) = 1（有効です。新規インストール時の通知が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "新規アプリインストール通知の有効状態 (show_new_app_installed_notification_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "新規アプリインストール通知の有効状態 (show_new_app_installed_notification_enabled): 値が取得できませんでした"
      ;;
  esac

  _explaudio=$("$SETTINGS" get global receive_explicit_user_interaction_audio_enabled 2>/dev/null)
  case "$_explaudio" in
    1)
      r_hit "明示的ユーザー操作オーディオ受信の有効状態 (receive_explicit_user_interaction_audio_enabled) = 1（有効です。近距離マイクからの録音が許可される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "明示的ユーザー操作オーディオ受信の有効状態 (receive_explicit_user_interaction_audio_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "明示的ユーザー操作オーディオ受信の有効状態 (receive_explicit_user_interaction_audio_enabled): 値が取得できませんでした"
      ;;
  esac

  _carrierpersist=$("$SETTINGS" get global install_carrier_app_notification_persistent 2>/dev/null)
  case "$_carrierpersist" in
    1)
      r_hit "キャリアアプリインストール通知の常駐状態 (install_carrier_app_notification_persistent) = 1（有効です。キャリアアプリのインストール通知が常駐する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "キャリアアプリインストール通知の常駐状態 (install_carrier_app_notification_persistent) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "キャリアアプリインストール通知の常駐状態 (install_carrier_app_notification_persistent): 値が取得できませんでした"
      ;;
  esac

  _restrictednet=$("$SETTINGS" get global restricted_networking_mode 2>/dev/null)
  case "$_restrictednet" in
    1)
      r_hit "制限付きネットワークモード (restricted_networking_mode) = 1（有効です。ネットワークアクセスが制限される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "制限付きネットワークモード (restricted_networking_mode) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "制限付きネットワークモード (restricted_networking_mode): 値が取得できませんでした"
      ;;
  esac

  _nightforced=$("$SETTINGS" get global night_display_forced_auto_mode_available 2>/dev/null)
  case "$_nightforced" in
    1)
      r_hit "ナイトモード強制自動モードの利用可否 (night_display_forced_auto_mode_available) = 1（利用可能です）" "CAT_DEV"
      ;;
    0)
      r_clear "ナイトモード強制自動モードの利用可否 (night_display_forced_auto_mode_available) = 0（利用できません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ナイトモード強制自動モードの利用可否 (night_display_forced_auto_mode_available): 値が取得できませんでした"
      ;;
  esac

  _nativeflags=$("$SETTINGS" get global native_flags_health_check_enabled 2>/dev/null)
  case "$_nativeflags" in
    1)
      r_hit "ネイティブフラグヘルスチェック (native_flags_health_check_enabled) = 1（有効です。再起動後に反映される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ネイティブフラグヘルスチェック (native_flags_health_check_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ネイティブフラグヘルスチェック (native_flags_health_check_enabled): 値が取得できませんでした"
      ;;
  esac

  _loclink=$("$SETTINGS" get global location_settings_link_to_permissions_enabled 2>/dev/null)
  case "$_loclink" in
    1)
      r_hit "位置情報設定から権限へのリンク (location_settings_link_to_permissions_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "位置情報設定から権限へのリンク (location_settings_link_to_permissions_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "位置情報設定から権限へのリンク (location_settings_link_to_permissions_enabled): 値が取得できませんでした"
      ;;
  esac

  _wifiproxy=$("$SETTINGS" get global wifi_on_when_proxy_disconnected 2>/dev/null)
  case "$_wifiproxy" in
    1)
      r_hit "プロキシ切断時のWi-Fiオン (wifi_on_when_proxy_disconnected) = 1（有効です。プロキシが切断された時にWi-Fiをオンにする設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "プロキシ切断時のWi-Fiオン (wifi_on_when_proxy_disconnected) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "プロキシ切断時のWi-Fiオン (wifi_on_when_proxy_disconnected): 値が取得できませんでした"
      ;;
  esac

  _restoreoverride=$("$SETTINGS" get global override_settings_provider_restore_any_version 2>/dev/null)
  case "$_restoreoverride" in
    1)
      r_hit "設定プロバイダの旧バージョン復元スキップ上書き (override_settings_provider_restore_any_version) = 1（有効です。旧バージョンへの復元がスキップされる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "設定プロバイダの旧バージョン復元スキップ上書き (override_settings_provider_restore_any_version) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "設定プロバイダの旧バージョン復元スキップ上書き (override_settings_provider_restore_any_version): 値が取得できませんでした"
      ;;
  esac

  _bugreport=$("$SETTINGS" get global bug_report 2>/dev/null)
  case "$_bugreport" in
    1)
      r_hit "バグレポート (bug_report) = 1（有効です。バグレポート機能が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "バグレポート (bug_report) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "バグレポート (bug_report): 値が取得できませんでした"
      ;;
  esac

  _smartilluminate=$("$SETTINGS" get global smart_illuminate_enabled 2>/dev/null)
  case "$_smartilluminate" in
    1)
      r_hit "スマートイルミネート (smart_illuminate_enabled) = 1（有効です。SmartIlluminateが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "スマートイルミネート (smart_illuminate_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "スマートイルミネート (smart_illuminate_enabled): 値が取得できませんでした"
      ;;
  esac

  _autowifi=$("$SETTINGS" get global auto_wifi 2>/dev/null)
  case "$_autowifi" in
    1)
      r_hit "自動Wi-Fi (auto_wifi) = 1（有効です。自動Wi-Fi切り替えが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "自動Wi-Fi (auto_wifi) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "自動Wi-Fi (auto_wifi): 値が取得できませんでした"
      ;;
  esac

  _disableaod=$("$SETTINGS" get global disable_aod_while_plugged 2>/dev/null)
  case "$_disableaod" in
    1)
      r_hit "充電中の常時表示無効化 (disable_aod_while_plugged) = 1（有効です。充電中は常時表示が無効になる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "充電中の常時表示無効化 (disable_aod_while_plugged) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "充電中の常時表示無効化 (disable_aod_while_plugged): 値が取得できませんでした"
      ;;
  esac

  _ambtilt=$("$SETTINGS" get global ambient_tilt_to_wake 2>/dev/null)
  case "$_ambtilt" in
    1)
      r_hit "アンビエント傾けウェイク (ambient_tilt_to_wake) = 1（有効です。傾けるとアンビエント表示が起動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アンビエント傾けウェイク (ambient_tilt_to_wake) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アンビエント傾けウェイク (ambient_tilt_to_wake): 値が取得できませんでした"
      ;;
  esac

  _ambtouch=$("$SETTINGS" get global ambient_touch_to_wake 2>/dev/null)
  case "$_ambtouch" in
    1)
      r_hit "アンビエントタッチウェイク (ambient_touch_to_wake) = 1（有効です。タッチでアンビエント表示が起動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アンビエントタッチウェイク (ambient_touch_to_wake) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アンビエントタッチウェイク (ambient_touch_to_wake): 値が取得できませんでした"
      ;;
  esac

  _ambbright=$("$SETTINGS" get global ambient_tilt_to_bright 2>/dev/null)
  case "$_ambbright" in
    1)
      r_hit "アンビエント傾けブライト (ambient_tilt_to_bright) = 1（有効です。傾けるとアンビエント表示が明るくなる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アンビエント傾けブライト (ambient_tilt_to_bright) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アンビエント傾けブライト (ambient_tilt_to_bright): 値が取得できませんでした"
      ;;
  esac

  _ambdock=$("$SETTINGS" get global ambient_force_when_docked 2>/dev/null)
  case "$_ambdock" in
    1)
      r_hit "ドック時アンビエント強制 (ambient_force_when_docked) = 1（有効です。ドック接続時にアンビエント表示を強制する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ドック時アンビエント強制 (ambient_force_when_docked) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ドック時アンビエント強制 (ambient_force_when_docked): 値が取得できませんでした"
      ;;
  esac

  _amblowbit=$("$SETTINGS" get global ambient_low_bit_enabled 2>/dev/null)
  case "$_amblowbit" in
    1)
      r_hit "アンビエント低ビット (ambient_low_bit_enabled) = 1（有効です。アンビエント表示の低ビットモードが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アンビエント低ビット (ambient_low_bit_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アンビエント低ビット (ambient_low_bit_enabled): 値が取得できませんでした"
      ;;
  esac

  _wearresume=$("$SETTINGS" get global wear_activity_auto_resume_timeout_set_by_user 2>/dev/null)
  case "$_wearresume" in
    1)
      r_hit "Wear自動再開タイムアウトのユーザー設定 (wear_activity_auto_resume_timeout_set_by_user) = 1（設定済みです。アンビエントの自動再開タイムアウトがユーザーの設定によるものです）" "CAT_DEV"
      ;;
    0)
      r_clear "Wear自動再開タイムアウトのユーザー設定 (wear_activity_auto_resume_timeout_set_by_user) = 0（未設定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wear自動再開タイムアウトのユーザー設定 (wear_activity_auto_resume_timeout_set_by_user): 値が取得できませんでした"
      ;;
  esac

  _matchframerate=$("$SETTINGS" get secure match_content_frame_rate 2>/dev/null)
  case "$_matchframerate" in
    2)
      r_hit "コンテンツフレームレート一致 (match_content_frame_rate) = 2（常に切り替えです。視覚的な中断があってもリフレッシュレート切り替えを優先する設定です）" "CAT_DEV"
      ;;
    0|1)
      r_clear "コンテンツフレームレート一致 (match_content_frame_rate) = ${_matchframerate}（0=切り替えなし／1=シームレス時のみ切り替えです）" "CAT_DEV"
      ;;
    *)
      r_unknown "コンテンツフレームレート一致 (match_content_frame_rate): 値が取得できませんでした"
      ;;
  esac

  _darkdialogseen=$("$SETTINGS" get secure dark_mode_dialog_seen 2>/dev/null)
  case "$_darkdialogseen" in
    1)
      r_hit "ダークモードダイアログ表示済み (dark_mode_dialog_seen) = 1（表示済みです。ダークモード初回切り替え時のダイアログが表示された設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ダークモードダイアログ表示済み (dark_mode_dialog_seen) = 0（未表示です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ダークモードダイアログ表示済み (dark_mode_dialog_seen): 値が取得できませんでした"
      ;;
  esac

  _setuppersonalization=$("$SETTINGS" get secure user_setup_personalization_state 2>/dev/null)
  case "$_setuppersonalization" in
    10)
      r_hit "セットアップのパーソナライズ状態 (user_setup_personalization_state) = 10（完了です。セットアップ時のパーソナライズが完了した状態です）" "CAT_DEV"
      ;;
    0|1|2)
      r_clear "セットアップのパーソナライズ状態 (user_setup_personalization_state) = ${_setuppersonalization}（0=未開始／1=開始済み／2=一時停止で、完了していません）" "CAT_DEV"
      ;;
    *)
      r_unknown "セットアップのパーソナライズ状態 (user_setup_personalization_state): 値が取得できませんでした"
      ;;
  esac

  _locchanger=$("$SETTINGS" get secure location_changer 2>/dev/null)
  case "$_locchanger" in
    1|2)
      r_hit "位置情報モードの変更元 (location_changer) = ${_locchanger}（1=システム設定／2=クイック設定で、位置情報モードを変更した元が記録されています）" "CAT_DEV"
      ;;
    0)
      r_clear "位置情報モードの変更元 (location_changer) = 0（不明です。変更元は記録されていません）" "CAT_DEV"
      ;;
    *)
      r_unknown "位置情報モードの変更元 (location_changer): 値が取得できませんでした"
      ;;
  esac

  _managedremote=$("$SETTINGS" get secure managed_profile_contact_remote_search 2>/dev/null)
  case "$_managedremote" in
    1)
      r_hit "管理対象プロファイルの連絡先のリモート検索 (managed_profile_contact_remote_search) = 1（有効です。親ユーザーが管理対象プロファイルの連絡先へリモートアクセスできる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "管理対象プロファイルの連絡先のリモート検索 (managed_profile_contact_remote_search) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "管理対象プロファイルの連絡先のリモート検索 (managed_profile_contact_remote_search): 値が取得できませんでした"
      ;;
  esac

  _autostoroff=$("$SETTINGS" get secure automatic_storage_manager_turned_off_by_policy 2>/dev/null)
  case "$_autostoroff" in
    1)
      r_hit "ポリシーによる自動ストレージマネージャーの無効化 (automatic_storage_manager_turned_off_by_policy) = 1（ポリシーで無効化されたことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "ポリシーによる自動ストレージマネージャーの無効化 (automatic_storage_manager_turned_off_by_policy) = 0（ポリシーで無効化されたことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ポリシーによる自動ストレージマネージャーの無効化 (automatic_storage_manager_turned_off_by_policy): 値が取得できませんでした"
      ;;
  esac

  _accbtnmode=$("$SETTINGS" get secure accessibility_button_mode 2>/dev/null)
  case "$_accbtnmode" in
    1|2)
      r_hit "ユーザー補助ボタンのモード (accessibility_button_mode) = ${_accbtnmode}（ナビゲーションバー以外の表示モードです）" "CAT_DEV"
      ;;
    0)
      r_clear "ユーザー補助ボタンのモード (accessibility_button_mode) = 0（ナビゲーションバー表示です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ユーザー補助ボタンのモード (accessibility_button_mode): 値が取得できませんでした"
      ;;
  esac

  _numrot=$("$SETTINGS" get secure num_rotation_suggestions_accepted 2>/dev/null)
  case "$_numrot" in
    [1-9]*)
      r_hit "回転提案の承認回数 (num_rotation_suggestions_accepted) = ${_numrot}（回転提案を承認したことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "回転提案の承認回数 (num_rotation_suggestions_accepted) = 0（回転提案を承認したことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "回転提案の承認回数 (num_rotation_suggestions_accepted): 値が取得できませんでした"
      ;;
  esac

  _parctl=$("$SETTINGS" get secure parental_control_enabled 2>/dev/null)
  case "$_parctl" in
    1)
      r_hit "ペアレンタルコントロールの有効状態 (parental_control_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "ペアレンタルコントロールの有効状態 (parental_control_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ペアレンタルコントロールの有効状態 (parental_control_enabled): 値が取得できませんでした"
      ;;
  esac

  _ringcnt=$("$SETTINGS" get secure manual_ringer_toggle_count 2>/dev/null)
  case "$_ringcnt" in
    [1-9]*)
      r_hit "着信音トグルの手動操作回数 (manual_ringer_toggle_count) = ${_ringcnt}（着信音トグルを手動で操作したことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "着信音トグルの手動操作回数 (manual_ringer_toggle_count) = 0（着信音トグルを手動で操作したことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "着信音トグルの手動操作回数 (manual_ringer_toggle_count): 値が取得できませんでした"
      ;;
  esac

  _skipg=$("$SETTINGS" get secure skip_gesture_count 2>/dev/null)
  case "$_skipg" in
    [1-9]*)
      r_hit "メディアスキップジェスチャーの成功回数 (skip_gesture_count) = ${_skipg}（メディアスキップジェスチャーが成功したことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "メディアスキップジェスチャーの成功回数 (skip_gesture_count) = 0（メディアスキップジェスチャーが成功したことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "メディアスキップジェスチャーの成功回数 (skip_gesture_count): 値が取得できませんでした"
      ;;
  esac

  _skipt=$("$SETTINGS" get secure skip_touch_count 2>/dev/null)
  case "$_skipt" in
    [1-9]*)
      r_hit "メディアスキップの非ジェスチャー操作回数 (skip_touch_count) = ${_skipt}（ジェスチャー以外でメディアスキップを操作したことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "メディアスキップの非ジェスチャー操作回数 (skip_touch_count) = 0（ジェスチャー以外でメディアスキップを操作したことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "メディアスキップの非ジェスチャー操作回数 (skip_touch_count): 値が取得できませんでした"
      ;;
  esac

  _silag=$("$SETTINGS" get secure silence_alarms_gesture_count 2>/dev/null)
  case "$_silag" in
    [1-9]*)
      r_hit "アラーム消音ジェスチャーの成功回数 (silence_alarms_gesture_count) = ${_silag}（アラーム消音ジェスチャーが成功したことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "アラーム消音ジェスチャーの成功回数 (silence_alarms_gesture_count) = 0（アラーム消音ジェスチャーが成功したことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "アラーム消音ジェスチャーの成功回数 (silence_alarms_gesture_count): 値が取得できませんでした"
      ;;
  esac

  _siltg=$("$SETTINGS" get secure silence_timer_gesture_count 2>/dev/null)
  case "$_siltg" in
    [1-9]*)
      r_hit "タイマー消音ジェスチャーの成功回数 (silence_timer_gesture_count) = ${_siltg}（タイマー消音ジェスチャーが成功したことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "タイマー消音ジェスチャーの成功回数 (silence_timer_gesture_count) = 0（タイマー消音ジェスチャーが成功したことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "タイマー消音ジェスチャーの成功回数 (silence_timer_gesture_count): 値が取得できませんでした"
      ;;
  esac

  _silcg=$("$SETTINGS" get secure silence_call_gesture_count 2>/dev/null)
  case "$_silcg" in
    [1-9]*)
      r_hit "通話消音ジェスチャーの成功回数 (silence_call_gesture_count) = ${_silcg}（通話消音ジェスチャーが成功したことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "通話消音ジェスチャーの成功回数 (silence_call_gesture_count) = 0（通話消音ジェスチャーが成功したことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "通話消音ジェスチャーの成功回数 (silence_call_gesture_count): 値が取得できませんでした"
      ;;
  esac

  _silat=$("$SETTINGS" get secure silence_alarms_touch_count 2>/dev/null)
  case "$_silat" in
    [1-9]*)
      r_hit "アラーム消音の非ジェスチャー操作回数 (silence_alarms_touch_count) = ${_silat}（アラーム消音の非ジェスチャー操作が行われたことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "アラーム消音の非ジェスチャー操作回数 (silence_alarms_touch_count) = 0（アラーム消音の非ジェスチャー操作が行われたことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "アラーム消音の非ジェスチャー操作回数 (silence_alarms_touch_count): 値が取得できませんでした"
      ;;
  esac

  _siltit=$("$SETTINGS" get secure silence_timer_touch_count 2>/dev/null)
  case "$_siltit" in
    [1-9]*)
      r_hit "タイマー消音の非ジェスチャー操作回数 (silence_timer_touch_count) = ${_siltit}（タイマー消音の非ジェスチャー操作が行われたことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "タイマー消音の非ジェスチャー操作回数 (silence_timer_touch_count) = 0（タイマー消音の非ジェスチャー操作が行われたことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "タイマー消音の非ジェスチャー操作回数 (silence_timer_touch_count): 値が取得できませんでした"
      ;;
  esac

  _silct=$("$SETTINGS" get secure silence_call_touch_count 2>/dev/null)
  case "$_silct" in
    [1-9]*)
      r_hit "通話消音の非ジェスチャー操作回数 (silence_call_touch_count) = ${_silct}（通話消音の非ジェスチャー操作が行われたことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "通話消音の非ジェスチャー操作回数 (silence_call_touch_count) = 0（通話消音の非ジェスチャー操作が行われたことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "通話消音の非ジェスチャー操作回数 (silence_call_touch_count): 値が取得できませんでした"
      ;;
  esac

  _awtg=$("$SETTINGS" get secure aware_tap_pause_gesture_count 2>/dev/null)
  case "$_awtg" in
    [1-9]*)
      r_hit "Awareタップ一時停止ジェスチャーの成功回数 (aware_tap_pause_gesture_count) = ${_awtg}（メディア一時停止のAwareタップジェスチャーが行われたことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "Awareタップ一時停止ジェスチャーの成功回数 (aware_tap_pause_gesture_count) = 0（メディア一時停止のAwareタップジェスチャーが行われたことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "Awareタップ一時停止ジェスチャーの成功回数 (aware_tap_pause_gesture_count): 値が取得できませんでした"
      ;;
  esac

  _awtt=$("$SETTINGS" get secure aware_tap_pause_touch_count 2>/dev/null)
  case "$_awtt" in
    [1-9]*)
      r_hit "Awareタップ一時停止のタッチ操作回数 (aware_tap_pause_touch_count) = ${_awtt}（ジェスチャーで代用できた場面でタッチ操作によるメディア一時停止が行われたことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "Awareタップ一時停止のタッチ操作回数 (aware_tap_pause_touch_count) = 0（ジェスチャーで代用できた場面でタッチ操作によるメディア一時停止が行われたことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "Awareタップ一時停止のタッチ操作回数 (aware_tap_pause_touch_count): 値が取得できませんでした"
      ;;
  esac

  _skipdir=$("$SETTINGS" get secure skip_gesture_direction 2>/dev/null)
  case "$_skipdir" in
    ""|null)
      r_clear "メディアスキップジェスチャーの方向 (skip_gesture_direction) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "メディアスキップジェスチャーの方向 (skip_gesture_direction) = ${_skipdir}（メディアを進めるスキップジェスチャーの方向が設定されています）" "CAT_DEV"
      ;;
  esac

  _ohmts=$("$SETTINGS" get secure one_handed_tutorial_show_count 2>/dev/null)
  case "$_ohmts" in
    [1-9]*)
      r_hit "片手モードチュートリアルの表示回数 (one_handed_tutorial_show_count) = ${_ohmts}（片手モードのチュートリアルが表示されたことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "片手モードチュートリアルの表示回数 (one_handed_tutorial_show_count) = 0（片手モードのチュートリアルが表示されたことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "片手モードチュートリアルの表示回数 (one_handed_tutorial_show_count): 値が取得できませんでした"
      ;;
  esac

  _ohmt=$("$SETTINGS" get secure one_handed_mode_timeout 2>/dev/null)
  case "$_ohmt" in
    ""|null)
      r_clear "片手モードのタイムアウト (one_handed_mode_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "片手モードのタイムアウト (one_handed_mode_timeout) = ${_ohmt}（片手モードのタイムアウトが設定されています）" "CAT_DEV"
      ;;
  esac

  _lpmac=$("$SETTINGS" get secure low_power_manual_activation_count 2>/dev/null)
  case "$_lpmac" in
    [1-9]*)
      r_hit "バッテリーセーバーの手動有効化回数 (low_power_manual_activation_count) = ${_lpmac}（バッテリーセーバーを手動で有効化したことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "バッテリーセーバーの手動有効化回数 (low_power_manual_activation_count) = 0（バッテリーセーバーを手動で有効化したことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "バッテリーセーバーの手動有効化回数 (low_power_manual_activation_count): 値が取得できませんでした"
      ;;
  esac

  _asmbc=$("$SETTINGS" get secure automatic_storage_manager_bytes_cleared 2>/dev/null)
  case "$_asmbc" in
    [1-9]*)
      r_hit "自動ストレージマネージャーのクリア済みバイト数 (automatic_storage_manager_bytes_cleared) = ${_asmbc}（自動ストレージマネージャーが容量をクリアしたことがあります）" "CAT_DEV"
      ;;
    0)
      r_clear "自動ストレージマネージャーのクリア済みバイト数 (automatic_storage_manager_bytes_cleared) = 0（自動ストレージマネージャーが容量をクリアしたことはありません）" "CAT_DEV"
      ;;
    *)
      r_unknown "自動ストレージマネージャーのクリア済みバイト数 (automatic_storage_manager_bytes_cleared): 値が取得できませんでした"
      ;;
  esac

  _asmlr=$("$SETTINGS" get secure automatic_storage_manager_last_run 2>/dev/null)
  case "$_asmlr" in
    ""|null)
      r_clear "自動ストレージマネージャーの最終実行時刻 (automatic_storage_manager_last_run) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動ストレージマネージャーの最終実行時刻 (automatic_storage_manager_last_run) = ${_asmlr}（自動ストレージマネージャーが実行されたことがあります）" "CAT_DEV"
      ;;
  esac

  _auouilegacy=$("$SETTINGS" get secure active_unlock_on_unlock_intent_legacy 2>/dev/null)
  case "$_auouilegacy" in
    ""|null)
      r_clear "従来型ロック解除インテントでのアクティブアンロック起動 (active_unlock_on_unlock_intent_legacy) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "従来型ロック解除インテントでのアクティブアンロック起動 (active_unlock_on_unlock_intent_legacy) = ${_auouilegacy}（従来型ロック解除インテントでアクティブアンロックが起動する設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _auoui=$("$SETTINGS" get secure active_unlock_on_unlock_intent 2>/dev/null)
  case "$_auoui" in
    1)
      r_hit "ロック解除インテントでのアクティブアンロック起動 (active_unlock_on_unlock_intent) = 1（ロック解除インテントでアクティブアンロックが起動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック解除インテントでのアクティブアンロック起動 (active_unlock_on_unlock_intent) = 0（ロック解除インテントでアクティブアンロックは起動しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック解除インテントでのアクティブアンロック起動 (active_unlock_on_unlock_intent): 値が取得できませんでした"
      ;;
  esac

  _auobf=$("$SETTINGS" get secure active_unlock_on_biometric_fail 2>/dev/null)
  case "$_auobf" in
    1)
      r_hit "生体認証失敗時のアクティブアンロック起動 (active_unlock_on_biometric_fail) = 1（生体認証の失敗時にアクティブアンロックが起動する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "生体認証失敗時のアクティブアンロック起動 (active_unlock_on_biometric_fail) = 0（生体認証の失敗時にアクティブアンロックは起動しません）" "CAT_DEV"
      ;;
    *)
      r_unknown "生体認証失敗時のアクティブアンロック起動 (active_unlock_on_biometric_fail): 値が取得できませんでした"
      ;;
  esac

  _smwb=$("$SETTINGS" get secure show_media_when_bypassing 2>/dev/null)
  case "$_smwb" in
    1)
      r_hit "バイパス時のメディア自動表示 (show_media_when_bypassing) = 1（ロック画面のバイパス時にメディアが自動表示される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "バイパス時のメディア自動表示 (show_media_when_bypassing) = 0（ロック画面のバイパス時にメディアは自動表示されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "バイパス時のメディア自動表示 (show_media_when_bypassing): 値が取得できませんでした"
      ;;
  esac

  _fuar=$("$SETTINGS" get secure face_unlock_attention_required 2>/dev/null)
  case "$_fuar" in
    1)
      r_hit "顔認証の注意要求 (face_unlock_attention_required) = 1（顔認証にユーザーの注意が要求される設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "顔認証の注意要求 (face_unlock_attention_required) = 0（顔認証にユーザーの注意は要求されません）" "CAT_DEV"
      ;;
    *)
      r_unknown "顔認証の注意要求 (face_unlock_attention_required): 値が取得できませんでした"
      ;;
  esac

  _ctrl=$("$SETTINGS" get secure controls_enabled 2>/dev/null)
  case "$_ctrl" in
    1)
      r_hit "クイックコントロールの有効状態 (controls_enabled) = 1（クイックコントロールが有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "クイックコントロールの有効状態 (controls_enabled) = 0（クイックコントロールは無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "クイックコントロールの有効状態 (controls_enabled): 値が取得できませんでした"
      ;;
  esac

  _tvnsi=$("$SETTINGS" get secure tv_app_uses_non_system_inputs 2>/dev/null)
  case "$_tvnsi" in
    1)
      r_hit "TVアプリの非システム入力使用 (tv_app_uses_non_system_inputs) = 1（TVアプリが非システム入力を使用できる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "TVアプリの非システム入力使用 (tv_app_uses_non_system_inputs) = 0（TVアプリは非システム入力を使用できません）" "CAT_DEV"
      ;;
    *)
      r_unknown "TVアプリの非システム入力使用 (tv_app_uses_non_system_inputs): 値が取得できませんでした"
      ;;
  esac

  _uvma=$("$SETTINGS" get secure unsafe_volume_music_active_ms 2>/dev/null)
  case "$_uvma" in
    [1-9]*)
      r_hit "安全でない音量確認後の再生時間 (unsafe_volume_music_active_ms) = ${_uvma}（安全でない音量レベルを確認した後の再生時間が保存されています）" "CAT_DEV"
      ;;
    0)
      r_clear "安全でない音量確認後の再生時間 (unsafe_volume_music_active_ms) = 0（安全でない音量レベルを確認した後の再生時間は保存されていません）" "CAT_DEV"
      ;;
    *)
      r_unknown "安全でない音量確認後の再生時間 (unsafe_volume_music_active_ms): 値が取得できませんでした"
      ;;
  esac

  _ndcet=$("$SETTINGS" get secure night_display_custom_end_time 2>/dev/null)
  case "$_ndcet" in
    ""|null)
      r_clear "夜間表示のカスタム終了時刻 (night_display_custom_end_time) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "夜間表示のカスタム終了時刻 (night_display_custom_end_time) = ${_ndcet}（夜間表示を終了するカスタム時刻が設定されています）" "CAT_DEV"
      ;;
  esac

  _ndcst=$("$SETTINGS" get secure night_display_custom_start_time 2>/dev/null)
  case "$_ndcst" in
    ""|null)
      r_clear "夜間表示のカスタム開始時刻 (night_display_custom_start_time) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "夜間表示のカスタム開始時刻 (night_display_custom_start_time) = ${_ndcst}（夜間表示を開始するカスタム時刻が設定されています）" "CAT_DEV"
      ;;
  esac

  _dtcst=$("$SETTINGS" get secure dark_theme_custom_start_time 2>/dev/null)
  case "$_dtcst" in
    ""|null)
      r_clear "ダークテーマのカスタム開始時刻 (dark_theme_custom_start_time) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ダークテーマのカスタム開始時刻 (dark_theme_custom_start_time) = ${_dtcst}（ダークテーマを開始するカスタム時刻が設定されています）" "CAT_DEV"
      ;;
  esac

  _dtcet=$("$SETTINGS" get secure dark_theme_custom_end_time 2>/dev/null)
  case "$_dtcet" in
    ""|null)
      r_clear "ダークテーマのカスタム終了時刻 (dark_theme_custom_end_time) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ダークテーマのカスタム終了時刻 (dark_theme_custom_end_time) = ${_dtcet}（ダークテーマを終了するカスタム時刻が設定されています）" "CAT_DEV"
      ;;
  esac

  _affc=$("$SETTINGS" get secure autofill_field_classification 2>/dev/null)
  case "$_affc" in
    1)
      r_hit "自動入力のフィールド分類対応 (autofill_field_classification) = 1（対応しています。自動入力サービスがフィールド分類に対応している状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "自動入力のフィールド分類対応 (autofill_field_classification) = 0（対応していません）" "CAT_DEV"
      ;;
    *)
      r_unknown "自動入力のフィールド分類対応 (autofill_field_classification): 値が取得できませんでした"
      ;;
  esac

  _uinmct=$("$SETTINGS" get secure ui_night_mode_custom_type 2>/dev/null)
  case "$_uinmct" in
    ""|null)
      r_clear "ナイトモードのカスタム種別 (ui_night_mode_custom_type) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ナイトモードのカスタム種別 (ui_night_mode_custom_type) = ${_uinmct}（ユーザーが選択したナイトモードのカスタム種別が設定されています）" "CAT_DEV"
      ;;
  esac

  _atmo=$("$SETTINGS" get secure attentive_timeout 2>/dev/null)
  case "$_atmo" in
    ""|null)
      r_clear "アテンティブタイムアウト (attentive_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アテンティブタイムアウト (attentive_timeout) = ${_atmo}（ユーザー無操作によるスリープまでのタイムアウト（ミリ秒、-1は無効）が設定されています）" "CAT_DEV"
      ;;
  esac

  _btaddr=$("$SETTINGS" get secure bluetooth_address 2>/dev/null)
  case "$_btaddr" in
    ""|null)
      r_clear "Bluetoothアドレス (bluetooth_address) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetoothアドレス (bluetooth_address) = ${_btaddr}（Bluetooth Managerがアダプタアドレスを保存しています）" "CAT_DEV"
      ;;
  esac

  _btvalid=$("$SETTINGS" get secure bluetooth_addr_valid 2>/dev/null)
  case "$_btvalid" in
    1)
      r_hit "Bluetoothアドレスの有効状態 (bluetooth_addr_valid) = 1（有効です。アダプタアドレスが有効であることが保存されています）" "CAT_DEV"
      ;;
    0)
      r_clear "Bluetoothアドレスの有効状態 (bluetooth_addr_valid) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Bluetoothアドレスの有効状態 (bluetooth_addr_valid): 値が取得できませんでした"
      ;;
  esac

  _btname=$("$SETTINGS" get secure bluetooth_name 2>/dev/null)
  case "$_btname" in
    ""|null)
      r_clear "Bluetooth名 (bluetooth_name) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth名 (bluetooth_name) = ${_btname}（Bluetooth Managerがアダプタ名を保存しています）" "CAT_DEV"
      ;;
  esac

  _btlecompat=$("$SETTINGS" get secure bluetooth_le_broadcast_improve_compatibility 2>/dev/null)
  case "$_btlecompat" in
    ""|null)
      r_clear "Bluetooth LEブロードキャストの互換性改善 (bluetooth_le_broadcast_improve_compatibility) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth LEブロードキャストの互換性改善 (bluetooth_le_broadcast_improve_compatibility) = ${_btlecompat}（Bluetooth LEブロードキャストの互換性改善の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _btlebcc=$("$SETTINGS" get secure bluetooth_le_broadcast_code 2>/dev/null)
  case "$_btlebcc" in
    ""|null)
      r_clear "Bluetooth LEブロードキャストコード (bluetooth_le_broadcast_code) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth LEブロードキャストコード (bluetooth_le_broadcast_code) = ${_btlebcc}（LocalBluetoothLeBroadcastがブロードキャストコードを保存しています）" "CAT_DEV"
      ;;
  esac

  _ttslang=$("$SETTINGS" get secure tts_default_lang 2>/dev/null)
  case "$_ttslang" in
    ""|null)
      r_clear "TTSの既定言語 (tts_default_lang) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TTSの既定言語 (tts_default_lang) = ${_ttslang}（既定のテキスト読み上げ言語が保存されています）" "CAT_DEV"
      ;;
  esac

  _ttscountry=$("$SETTINGS" get secure tts_default_country 2>/dev/null)
  case "$_ttscountry" in
    ""|null)
      r_clear "TTSの既定国 (tts_default_country) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TTSの既定国 (tts_default_country) = ${_ttscountry}（既定のテキスト読み上げ国が保存されています）" "CAT_DEV"
      ;;
  esac

  _ttsvariant=$("$SETTINGS" get secure tts_default_variant 2>/dev/null)
  case "$_ttsvariant" in
    ""|null)
      r_clear "TTSの既定バリアント (tts_default_variant) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TTSの既定バリアント (tts_default_variant) = ${_ttsvariant}（既定のテキスト読み上げロケールのバリアントが保存されています）" "CAT_DEV"
      ;;
  esac

  _ttsusedef=$("$SETTINGS" get secure tts_use_defaults 2>/dev/null)
  case "$_ttsusedef" in
    1)
      r_hit "TTSの既定設定の使用 (tts_use_defaults) = 1（アプリの設定によらず既定のテキスト読み上げ設定を使う設定が保存されています）" "CAT_DEV"
      ;;
    0)
      r_clear "TTSの既定設定の使用 (tts_use_defaults) = 0（アプリの設定を使います）" "CAT_DEV"
      ;;
    *)
      r_unknown "TTSの既定設定の使用 (tts_use_defaults): 値が取得できませんでした"
      ;;
  esac

  _wwapcount=$("$SETTINGS" get secure wifi_watchdog_ap_count 2>/dev/null)
  case "$_wwapcount" in
    ""|null)
      r_clear "Wi-FiウォッチドッグのAP数 (wifi_watchdog_ap_count) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-FiウォッチドッグのAP数 (wifi_watchdog_ap_count) = ${_wwapcount}（Wi-Fiウォッチドッグが監視対象とするためのアクセスポイント数が保存されています）" "CAT_DEV"
      ;;
  esac

  _uinightlast=$("$SETTINGS" get secure ui_night_mode_last_computed 2>/dev/null)
  case "$_uinightlast" in
    1)
      r_hit "ナイトモードの最終計算結果 (ui_night_mode_last_computed) = 1（前回電源オン時に最後に計算されたナイトモードは有効でした）" "CAT_DEV"
      ;;
    0)
      r_clear "ナイトモードの最終計算結果 (ui_night_mode_last_computed) = 0（前回電源オン時に最後に計算されたナイトモードは無効でした）" "CAT_DEV"
      ;;
    *)
      r_unknown "ナイトモードの最終計算結果 (ui_night_mode_last_computed): 値が取得できませんでした"
      ;;
  esac

  _bleprog=$("$SETTINGS" get secure bluetooth_le_broadcast_program_info 2>/dev/null)
  case "$_bleprog" in
    ""|null)
      r_clear "Bluetooth LEブロードキャストの番組情報 (bluetooth_le_broadcast_program_info) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth LEブロードキャストの番組情報 (bluetooth_le_broadcast_program_info) = ${_bleprog}（Bluetooth LEブロードキャストの番組情報が保存されています）" "CAT_DEV"
      ;;
  esac

  _asmdays=$("$SETTINGS" get secure automatic_storage_manager_days_to_retain 2>/dev/null)
  case "$_asmdays" in
    ""|null)
      r_clear "自動ストレージマネージャーの保持日数 (automatic_storage_manager_days_to_retain) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動ストレージマネージャーの保持日数 (automatic_storage_manager_days_to_retain) = ${_asmdays}（自動ストレージマネージャーが端末上に情報を保持する日数が保存されています）" "CAT_DEV"
      ;;
  esac

  _custbugapp=$("$SETTINGS" get secure custom_bugreport_handler_app 2>/dev/null)
  case "$_custbugapp" in
    ""|null)
      r_clear "カスタムバグレポートハンドラアプリ (custom_bugreport_handler_app) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "カスタムバグレポートハンドラアプリ (custom_bugreport_handler_app) = ${_custbugapp}（電源メニューのショートプレスで使われるカスタムバグレポートハンドラアプリのパッケージ名が保存されています）" "CAT_DEV"
      ;;
  esac

  _bleappsrc=$("$SETTINGS" get secure bluetooth_le_broadcast_app_source_name 2>/dev/null)
  case "$_bleappsrc" in
    ""|null)
      r_clear "Bluetooth LEブロードキャストのアプリソース名 (bluetooth_le_broadcast_app_source_name) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth LEブロードキャストのアプリソース名 (bluetooth_le_broadcast_app_source_name) = ${_bleappsrc}（Bluetooth LEブロードキャストのアプリソース名が保存されています）" "CAT_DEV"
      ;;
  esac

  _ndcolortemp=$("$SETTINGS" get secure night_display_color_temperature 2>/dev/null)
  case "$_ndcolortemp" in
    ""|null)
      r_clear "夜間表示の色温度 (night_display_color_temperature) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "夜間表示の色温度 (night_display_color_temperature) = ${_ndcolortemp}（夜間表示の色温度がケルビンで保存されています）" "CAT_DEV"
      ;;
  esac

  _ndlastact=$("$SETTINGS" get secure night_display_last_activated_time 2>/dev/null)
  case "$_ndlastact" in
    ""|null)
      r_clear "夜間表示の最終有効化時刻 (night_display_last_activated_time) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "夜間表示の最終有効化時刻 (night_display_last_activated_time) = ${_ndlastact}（夜間表示が最後に有効化された日時が保存されています）" "CAT_DEV"
      ;;
  esac

  _accaplocale=$("$SETTINGS" get secure accessibility_captioning_locale 2>/dev/null)
  case "$_accaplocale" in
    ""|null)
      r_clear "字幕のロケール (accessibility_captioning_locale) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "字幕のロケール (accessibility_captioning_locale) = ${_accaplocale}（字幕の言語がロケール文字列で保存されています）" "CAT_DEV"
      ;;
  esac

  _accaptypeface=$("$SETTINGS" get secure accessibility_captioning_typeface 2>/dev/null)
  case "$_accaptypeface" in
    ""|null)
      r_clear "字幕の書体 (accessibility_captioning_typeface) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "字幕の書体 (accessibility_captioning_typeface) = ${_accaptypeface}（字幕の書体が保存されています）" "CAT_DEV"
      ;;
  esac

  _accappreset=$("$SETTINGS" get secure accessibility_captioning_preset 2>/dev/null)
  case "$_accappreset" in
    ""|null)
      r_clear "字幕のプリセット (accessibility_captioning_preset) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "字幕のプリセット (accessibility_captioning_preset) = ${_accappreset}（字幕のプリセットスタイルが保存されています）" "CAT_DEV"
      ;;
  esac

  _accapfontscale=$("$SETTINGS" get secure accessibility_captioning_font_scale 2>/dev/null)
  case "$_accapfontscale" in
    ""|null)
      r_clear "字幕のフォントスケール (accessibility_captioning_font_scale) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "字幕のフォントスケール (accessibility_captioning_font_scale) = ${_accapfontscale}（字幕のフォントスケーリングが保存されています）" "CAT_DEV"
      ;;
  esac

  _accapbgcolor=$("$SETTINGS" get secure accessibility_captioning_background_color 2>/dev/null)
  case "$_accapbgcolor" in
    ""|null)
      r_clear "字幕の背景色 (accessibility_captioning_background_color) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "字幕の背景色 (accessibility_captioning_background_color) = ${_accapbgcolor}（字幕の背景色が32ビット色として保存されています）" "CAT_DEV"
      ;;
  esac

  _accapfgcolor=$("$SETTINGS" get secure accessibility_captioning_foreground_color 2>/dev/null)
  case "$_accapfgcolor" in
    ""|null)
      r_clear "字幕の前景色 (accessibility_captioning_foreground_color) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "字幕の前景色 (accessibility_captioning_foreground_color) = ${_accapfgcolor}（字幕の前景色が32ビット色として保存されています）" "CAT_DEV"
      ;;
  esac

  _accapedgecolor=$("$SETTINGS" get secure accessibility_captioning_edge_color 2>/dev/null)
  case "$_accapedgecolor" in
    ""|null)
      r_clear "字幕の縁色 (accessibility_captioning_edge_color) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "字幕の縁色 (accessibility_captioning_edge_color) = ${_accapedgecolor}（字幕の縁色が32ビット色として保存されています）" "CAT_DEV"
      ;;
  esac

  _accapwincolor=$("$SETTINGS" get secure accessibility_captioning_window_color 2>/dev/null)
  case "$_accapwincolor" in
    ""|null)
      r_clear "字幕のウィンドウ色 (accessibility_captioning_window_color) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "字幕のウィンドウ色 (accessibility_captioning_window_color) = ${_accapwincolor}（字幕のウィンドウ色が32ビット色として保存されています）" "CAT_DEV"
      ;;
  esac

  _accapedgetype=$("$SETTINGS" get secure accessibility_captioning_edge_type 2>/dev/null)
  case "$_accapedgetype" in
    ""|null)
      r_clear "字幕の縁タイプ (accessibility_captioning_edge_type) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "字幕の縁タイプ (accessibility_captioning_edge_type) = ${_accapedgetype}（字幕の縁タイプが保存されています）" "CAT_DEV"
      ;;
  esac

  _acautoclickdelay=$("$SETTINGS" get secure accessibility_autoclick_delay 2>/dev/null)
  case "$_acautoclickdelay" in
    ""|null)
      r_clear "自動クリックの遅延 (accessibility_autoclick_delay) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動クリックの遅延 (accessibility_autoclick_delay) = ${_acautoclickdelay}（自動クリックまでの遅延ミリ秒が保存されています）" "CAT_DEV"
      ;;
  esac

  _accsoftkbmode=$("$SETTINGS" get secure accessibility_soft_keyboard_mode 2>/dev/null)
  case "$_accsoftkbmode" in
    ""|null)
      r_clear "ソフトキーボードのモード (accessibility_soft_keyboard_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ソフトキーボードのモード (accessibility_soft_keyboard_mode) = ${_accsoftkbmode}（ソフトキーボードの表示モードが保存されています）" "CAT_DEV"
      ;;
  esac

  _accfloatmenuopacity=$("$SETTINGS" get secure accessibility_floating_menu_opacity 2>/dev/null)
  case "$_accfloatmenuopacity" in
    ""|null)
      r_clear "フローティングメニューの不透明度 (accessibility_floating_menu_opacity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "フローティングメニューの不透明度 (accessibility_floating_menu_opacity) = ${_accfloatmenuopacity}（フローティングメニューのフェードアウト不透明度が保存されています）" "CAT_DEV"
      ;;
  esac

  _redbrightlevel=$("$SETTINGS" get secure reduce_bright_colors_level 2>/dev/null)
  case "$_redbrightlevel" in
    ""|null)
      r_clear "明るさ低減の強度レベル (reduce_bright_colors_level) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "明るさ低減の強度レベル (reduce_bright_colors_level) = ${_redbrightlevel}（明るさ低減の強度レベル（0〜100）が保存されています）" "CAT_DEV"
      ;;
  esac

  _imselectvis=$("$SETTINGS" get secure input_method_selector_visibility 2>/dev/null)
  case "$_imselectvis" in
    ""|null)
      r_clear "入力方法セレクタの表示状態 (input_method_selector_visibility) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "入力方法セレクタの表示状態 (input_method_selector_visibility) = ${_imselectvis}（入力方法セレクタの表示状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _wwmaxapchecks=$("$SETTINGS" get secure wifi_watchdog_max_ap_checks 2>/dev/null)
  case "$_wwmaxapchecks" in
    ""|null)
      r_clear "Wi-Fiウォッチドッグの最大APチェック数 (wifi_watchdog_max_ap_checks) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiウォッチドッグの最大APチェック数 (wifi_watchdog_max_ap_checks) = ${_wwmaxapchecks}（ネットワークごとにテストを試みるアクセスポイントの最大数が保存されています）" "CAT_DEV"
      ;;
  esac

  _wwpingdelay=$("$SETTINGS" get secure wifi_watchdog_ping_delay_ms 2>/dev/null)
  case "$_wwpingdelay" in
    ""|null)
      r_clear "Wi-Fiウォッチドッグのping間隔 (wifi_watchdog_ping_delay_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiウォッチドッグのping間隔 (wifi_watchdog_ping_delay_ms) = ${_wwpingdelay}（ping同士の間隔（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _wwpingcount=$("$SETTINGS" get secure wifi_watchdog_ping_count 2>/dev/null)
  case "$_wwpingcount" in
    ""|null)
      r_clear "Wi-Fiウォッチドッグのping回数 (wifi_watchdog_ping_count) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiウォッチドッグのping回数 (wifi_watchdog_ping_count) = ${_wwpingcount}（アクセスポイントの接続品質を判定するためのping回数が保存されています）" "CAT_DEV"
      ;;
  esac

  _wwpingtimeout=$("$SETTINGS" get secure wifi_watchdog_ping_timeout_ms 2>/dev/null)
  case "$_wwpingtimeout" in
    ""|null)
      r_clear "Wi-Fiウォッチドッグのpingタイムアウト (wifi_watchdog_ping_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiウォッチドッグのpingタイムアウト (wifi_watchdog_ping_timeout_ms) = ${_wwpingtimeout}（pingごとのタイムアウト（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _assistgesturesens=$("$SETTINGS" get secure assist_gesture_sensitivity 2>/dev/null)
  case "$_assistgesturesens" in
    ""|null)
      r_clear "アシストジェスチャーの感度 (assist_gesture_sensitivity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アシストジェスチャーの感度 (assist_gesture_sensitivity) = ${_assistgesturesens}（アシストジェスチャーの感度が保存されています）" "CAT_DEV"
      ;;
  esac

  _vrdisplaymode=$("$SETTINGS" get secure vr_display_mode 2>/dev/null)
  case "$_vrdisplaymode" in
    ""|null)
      r_clear "VRモード時の表示動作 (vr_display_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "VRモード時の表示動作 (vr_display_mode) = ${_vrdisplaymode}（VRモード時の表示動作が保存されています）" "CAT_DEV"
      ;;
  esac

  _pclastupd=$("$SETTINGS" get secure parental_control_last_update 2>/dev/null)
  case "$_pclastupd" in
    ""|null)
      r_clear "ペアレンタルコントロールの最終更新 (parental_control_last_update) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ペアレンタルコントロールの最終更新 (parental_control_last_update) = ${_pclastupd}（ペアレンタルコントロールの最終更新時刻が保存されています）" "CAT_DEV"
      ;;
  esac

  _pcredirect=$("$SETTINGS" get secure parental_control_redirect_url 2>/dev/null)
  case "$_pcredirect" in
    ""|null)
      r_clear "ペアレンタルコントロールのリダイレクトURL (parental_control_redirect_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ペアレンタルコントロールのリダイレクトURL (parental_control_redirect_url) = ${_pcredirect}（ペアレンタルコントロールのリダイレクト先URLが保存されています）" "CAT_DEV"
      ;;
  esac

  _ttssynth=$("$SETTINGS" get secure tts_default_synth 2>/dev/null)
  case "$_ttssynth" in
    ""|null)
      r_clear "TTSの既定エンジン (tts_default_synth) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TTSの既定エンジン (tts_default_synth) = ${_ttssynth}（既定のテキスト読み上げエンジンが保存されています）" "CAT_DEV"
      ;;
  esac

  _ttslocale=$("$SETTINGS" get secure tts_default_locale 2>/dev/null)
  case "$_ttslocale" in
    ""|null)
      r_clear "TTSの既定ロケール (tts_default_locale) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TTSの既定ロケール (tts_default_locale) = ${_ttslocale}（エンジン別の既定TTSロケールが保存されています）" "CAT_DEV"
      ;;
  esac

  _showqrscanner=$("$SETTINGS" get secure show_qr_code_scanner_setting 2>/dev/null)
  case "$_showqrscanner" in
    ""|null)
      r_clear "QRコードスキャナー設定の表示 (show_qr_code_scanner_setting) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "QRコードスキャナー設定の表示 (show_qr_code_scanner_setting) = ${_showqrscanner}（ロック画面のQRコードスキャナー入口を有効化する設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _powerbtnlongpressdur=$("$SETTINGS" get secure power_button_long_press_duration_ms 2>/dev/null)
  case "$_powerbtnlongpressdur" in
    ""|null)
      r_clear "電源ボタン長押しの判定時間 (power_button_long_press_duration_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源ボタン長押しの判定時間 (power_button_long_press_duration_ms) = ${_powerbtnlongpressdur}（電源ボタンの長押しと判定されるまでの時間（ミリ秒）の上書き値が保存されています）" "CAT_DEV"
      ;;
  esac

  _wwbgcheck=$("$SETTINGS" get secure wifi_watchdog_background_check_enabled 2>/dev/null)
  case "$_wwbgcheck" in
    1)
      r_hit "Wi-Fiウォッチドッグのバックグラウンドチェック (wifi_watchdog_background_check_enabled) = 1（有効です。良好なアクセスポイントへ接続済みと判断した後もバックグラウンドチェックを行う設定が保存されています）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fiウォッチドッグのバックグラウンドチェック (wifi_watchdog_background_check_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiウォッチドッグのバックグラウンドチェック (wifi_watchdog_background_check_enabled): 値が取得できませんでした"
      ;;
  esac

  _taskbaredushow=$("$SETTINGS" get secure launcher_taskbar_education_showing 2>/dev/null)
  case "$_taskbaredushow" in
    1)
      r_hit "タスクバーの説明表示状態 (launcher_taskbar_education_showing) = 1（表示中です。タスクバーの使い方の説明が表示されようとしている、または表示されている状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "タスクバーの説明表示状態 (launcher_taskbar_education_showing) = 0（表示されていません）" "CAT_DEV"
      ;;
    *)
      r_unknown "タスクバーの説明表示状態 (launcher_taskbar_education_showing): 値が取得できませんでした"
      ;;
  esac

  _wwbgdelay=$("$SETTINGS" get secure wifi_watchdog_background_check_delay_ms 2>/dev/null)
  case "$_wwbgdelay" in
    ""|null)
      r_clear "Wi-Fiウォッチドッグのバックグラウンドチェック間隔 (wifi_watchdog_background_check_delay_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiウォッチドッグのバックグラウンドチェック間隔 (wifi_watchdog_background_check_delay_ms) = ${_wwbgdelay}（バックグラウンドチェックの間隔（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _wwbgtimeout=$("$SETTINGS" get secure wifi_watchdog_background_check_timeout_ms 2>/dev/null)
  case "$_wwbgtimeout" in
    ""|null)
      r_clear "Wi-Fiウォッチドッグのバックグラウンドpingタイムアウト (wifi_watchdog_background_check_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiウォッチドッグのバックグラウンドpingタイムアウト (wifi_watchdog_background_check_timeout_ms) = ${_wwbgtimeout}（バックグラウンドpingのタイムアウト（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _wwloss=$("$SETTINGS" get secure wifi_watchdog_acceptable_packet_loss_percentage 2>/dev/null)
  case "$_wwloss" in
    ""|null)
      r_clear "Wi-Fiウォッチドッグの許容パケットロス率 (wifi_watchdog_acceptable_packet_loss_percentage) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiウォッチドッグの許容パケットロス率 (wifi_watchdog_acceptable_packet_loss_percentage) = ${_wwloss}（別APへの切替を試みる前の許容パケットロス率（%）が保存されています）" "CAT_DEV"
      ;;
  esac

  _wwinitping=$("$SETTINGS" get secure wifi_watchdog_initial_ignored_ping_count 2>/dev/null)
  case "$_wwinitping" in
    ""|null)
      r_clear "Wi-Fiウォッチドッグの初期無視ping回数 (wifi_watchdog_initial_ignored_ping_count) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiウォッチドッグの初期無視ping回数 (wifi_watchdog_initial_ignored_ping_count) = ${_wwinitping}（失敗しても無視できる初期pingの回数が保存されています）" "CAT_DEV"
      ;;
  esac

  _wwwatch=$("$SETTINGS" get secure wifi_watchdog_watch_list 2>/dev/null)
  case "$_wwwatch" in
    ""|null)
      r_clear "Wi-Fiウォッチドッグの監視対象リスト (wifi_watchdog_watch_list) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiウォッチドッグの監視対象リスト (wifi_watchdog_watch_list) = ${_wwwatch}（ウォッチドッグを有効にするSSIDのカンマ区切りリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _connpidelay=$("$SETTINGS" get secure connectivity_release_pending_intent_delay_ms 2>/dev/null)
  case "$_connpidelay" in
    ""|null)
      r_clear "接続解放PendingIntentの保持時間 (connectivity_release_pending_intent_delay_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "接続解放PendingIntentの保持時間 (connectivity_release_pending_intent_delay_ms) = ${_connpidelay}（PendingIntentベースのリクエストを保持する時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _geolocorigins=$("$SETTINGS" get secure allowed_geolocation_origins 2>/dev/null)
  case "$_geolocorigins" in
    ""|null)
      r_clear "ブラウザの位置情報を既定で許可するオリジン (allowed_geolocation_origins) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ブラウザの位置情報を既定で許可するオリジン (allowed_geolocation_origins) = ${_geolocorigins}（ブラウザが位置情報を既定で許可するオリジンのスペース区切りリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _preftty=$("$SETTINGS" get secure preferred_tty_mode 2>/dev/null)
  case "$_preftty" in
    ""|null)
      r_clear "優先TTYモード (preferred_tty_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "優先TTYモード (preferred_tty_mode) = ${_preftty}（TTYモードの優先設定（0=オフ／1=Full／2=HCO／3=VCO）が保存されています）" "CAT_DEV"
      ;;
  esac

  _lockwidgets=$("$SETTINGS" get secure lock_screen_appwidget_ids 2>/dev/null)
  case "$_lockwidgets" in
    ""|null)
      r_clear "ロック画面のアプリウィジェットID (lock_screen_appwidget_ids) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロック画面のアプリウィジェットID (lock_screen_appwidget_ids) = ${_lockwidgets}（ユーザーがロック画面に選択したアプリウィジェットのID一覧（カンマ区切り）が保存されています）" "CAT_DEV"
      ;;
  esac

  _lockfallbackwidget=$("$SETTINGS" get secure lock_screen_fallback_appwidget_id 2>/dev/null)
  case "$_lockfallbackwidget" in
    ""|null)
      r_clear "ロック画面のフォールバックアプリウィジェットID (lock_screen_fallback_appwidget_id) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロック画面のフォールバックアプリウィジェットID (lock_screen_fallback_appwidget_id) = ${_lockfallbackwidget}（アプリウィジェットが無効化されている時にロック画面に表示されるアプリウィジェットのIDが保存されています）" "CAT_DEV"
      ;;
  esac

  _lockstickywidget=$("$SETTINGS" get secure lock_screen_sticky_appwidget 2>/dev/null)
  case "$_lockstickywidget" in
    ""|null)
      r_clear "復元するロック画面アプリウィジェットのインデックス (lock_screen_sticky_appwidget) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "復元するロック画面アプリウィジェットのインデックス (lock_screen_sticky_appwidget) = ${_lockstickywidget}（復元するロック画面アプリウィジェットのインデックスが保存されています）" "CAT_DEV"
      ;;
  esac

  _shownotehiding=$("$SETTINGS" get secure show_note_about_notification_hiding 2>/dev/null)
  case "$_shownotehiding" in
    1)
      r_hit "ロック画面の通知非表示に関する注意表示の必要状態 (show_note_about_notification_hiding) = 1（ロック画面の通知ポリシーに関する案内をユーザーがまだ見る必要がある状態として記録されています）" "CAT_DEV"
      ;;
    0)
      r_clear "ロック画面の通知非表示に関する注意表示の必要状態 (show_note_about_notification_hiding) = 0（案内表示の必要はない状態として記録されています）" "CAT_DEV"
      ;;
    *)
      r_unknown "ロック画面の通知非表示に関する注意表示の必要状態 (show_note_about_notification_hiding): 値が取得できませんでした"
      ;;
  esac

  _devrotationlock=$("$SETTINGS" get secure device_state_rotation_lock 2>/dev/null)
  case "$_devrotationlock" in
    ""|null)
      r_clear "端末の状態ごとの画面回転ロック設定 (device_state_rotation_lock) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "端末の状態ごとの画面回転ロック設定 (device_state_rotation_lock) = ${_devrotationlock}（端末の姿勢ごとの画面回転ロック設定が直列化されたマップとして保存されています）" "CAT_DEV"
      ;;
  esac

  _adaptiveconn=$("$SETTINGS" get secure adaptive_connectivity_enabled 2>/dev/null)
  case "$_adaptiveconn" in
    1)
      r_hit "アダプティブ接続（ネットワーク自動切替）の有効状態 (adaptive_connectivity_enabled) = 1（アダプティブ接続が有効な状態として記録されています）" "CAT_DEV"
      ;;
    0)
      r_clear "アダプティブ接続（ネットワーク自動切替）の有効状態 (adaptive_connectivity_enabled) = 0（アダプティブ接続が無効な状態として記録されています）" "CAT_DEV"
      ;;
    *)
      r_unknown "アダプティブ接続（ネットワーク自動切替）の有効状態 (adaptive_connectivity_enabled): 値が取得できませんでした"
      ;;
  esac

  _zenduration=$("$SETTINGS" get secure zen_duration 2>/dev/null)
  case "$_zenduration" in
    ""|null)
      r_unknown "サイレントモード（おやすみモード）の手動有効化の継続時間 (zen_duration): 値が取得できませんでした"
      ;;
    *)
      r_hit "サイレントモード（おやすみモード）の手動有効化の継続時間 (zen_duration) = ${_zenduration}（0は無期限、正の値はその分数だけ継続、負の値は都度ダイアログで指定する設定として記録されています）" "CAT_DEV"
      ;;
  esac

  _unknownsrc=$("$SETTINGS" get secure unknown_sources_default_reversed 2>/dev/null)
  case "$_unknownsrc" in
    1)
      r_hit "提供元不明アプリのインストール既定値の反転フラグ (unknown_sources_default_reversed) = 1（提供元不明アプリのインストール可否の既定値が反転している状態として記録されています）" "CAT_DEV"
      ;;
    0)
      r_clear "提供元不明アプリのインストール既定値の反転フラグ (unknown_sources_default_reversed) = 0（提供元不明アプリのインストール可否の既定値が反転していない状態として記録されています）" "CAT_DEV"
      ;;
    *)
      r_unknown "提供元不明アプリのインストール既定値の反転フラグ (unknown_sources_default_reversed): 値が取得できませんでした"
      ;;
  esac

  _androidid=$("$SETTINGS" get secure android_id 2>/dev/null)
  case "$_androidid" in
    ""|null)
      r_unknown "端末の Android ID (android_id): 値が取得できませんでした"
      ;;
    *)
      r_hit "端末の Android ID (android_id) = ${_androidid}（アプリ署名キー・ユーザー・端末の組み合わせごとに固有の64ビット16進文字列として記録されています）" "CAT_DEV"
      ;;
  esac

  _securefrp=$("$SETTINGS" get secure secure_frp_mode 2>/dev/null)
  case "$_securefrp" in
    1)
      r_hit "制限付きセキュアFRPモード (secure_frp_mode) = 1（端末がFRP（端末リセット保護）の制限モード下にある状態として記録されています）" "CAT_DEV"
      ;;
    0)
      r_clear "制限付きセキュアFRPモード (secure_frp_mode) = 0（端末がFRPの制限モード下にない状態として記録されています）" "CAT_DEV"
      ;;
    *)
      r_unknown "制限付きセキュアFRPモード (secure_frp_mode): 値が取得できませんでした"
      ;;
  esac

  _speakpw=$("$SETTINGS" get secure speak_password 2>/dev/null)
  case "$_speakpw" in
    1)
      r_hit "アクセシビリティモードでのパスワード読み上げ (speak_password) = 1（アクセシビリティ利用時にパスワードを読み上げる設定として記録されています）" "CAT_DEV"
      ;;
    0)
      r_clear "アクセシビリティモードでのパスワード読み上げ (speak_password) = 0（アクセシビリティ利用時にパスワードを読み上げない設定として記録されています）" "CAT_DEV"
      ;;
    *)
      r_unknown "アクセシビリティモードでのパスワード読み上げ (speak_password): 値が取得できませんでした"
      ;;
  esac

  _bypassdpm=$("$SETTINGS" get secure bypass_device_policy_management_role_qualifications 2>/dev/null)
  case "$_bypassdpm" in
    1)
      r_hit "端末ポリシー管理ロール資格のバイパス許可 (bypass_device_policy_management_role_qualifications) = 1（端末ポリシー管理ロールの資格要件のバイパスが許可されている状態として記録されています）" "CAT_DEV"
      ;;
    0)
      r_clear "端末ポリシー管理ロール資格のバイパス許可 (bypass_device_policy_management_role_qualifications) = 0（バイパスが許可されていない状態として記録されています）" "CAT_DEV"
      ;;
    *)
      r_unknown "端末ポリシー管理ロール資格のバイパス許可 (bypass_device_policy_management_role_qualifications): 値が取得できませんでした"
      ;;
  esac

  _worktele=$("$SETTINGS" get secure allow_work_profile_telephony_for_non_dpm_role_holders 2>/dev/null)
  case "$_worktele" in
    1)
      r_hit "非DPMロール保持者への仕事用プロファイル電話機能の許可 (allow_work_profile_telephony_for_non_dpm_role_holders) = 1（端末ポリシー管理ロール保持者以外にも仕事用プロファイルの電話機能が有効な状態として記録されています）" "CAT_DEV"
      ;;
    0)
      r_clear "非DPMロール保持者への仕事用プロファイル電話機能の許可 (allow_work_profile_telephony_for_non_dpm_role_holders) = 0（有効でない状態として記録されています）" "CAT_DEV"
      ;;
    *)
      r_unknown "非DPMロール保持者への仕事用プロファイル電話機能の許可 (allow_work_profile_telephony_for_non_dpm_role_holders): 値が取得できませんでした"
      ;;
  esac

  _bubbleconv=$("$SETTINGS" get secure bubble_important_conversations 2>/dev/null)
  case "$_bubbleconv" in
    1)
      r_hit "お気に入り会話のバブル化 (bubble_important_conversations) = 1（お気に入りに登録された会話がバブル表示される状態として記録されています）" "CAT_DEV"
      ;;
    0)
      r_clear "お気に入り会話のバブル化 (bubble_important_conversations) = 0（バブル表示されない状態として記録されています）" "CAT_DEV"
      ;;
    *)
      r_unknown "お気に入り会話のバブル化 (bubble_important_conversations): 値が取得できませんでした"
      ;;
  esac

  _extralowpwr=$("$SETTINGS" get secure extra_low_power_warning_acknowledged 2>/dev/null)
  case "$_extralowpwr" in
    1)
      r_hit "追加バッテリーセーバー警告の確認済み状態 (extra_low_power_warning_acknowledged) = 1（追加のバッテリーセーバー警告ダイアログを表示する必要がない状態として記録されています）" "CAT_DEV"
      ;;
    0)
      r_clear "追加バッテリーセーバー警告の確認済み状態 (extra_low_power_warning_acknowledged) = 0（警告ダイアログの表示が必要な状態として記録されています）" "CAT_DEV"
      ;;
    *)
      r_unknown "追加バッテリーセーバー警告の確認済み状態 (extra_low_power_warning_acknowledged): 値が取得できませんでした"
      ;;
  esac

  _themecust=$("$SETTINGS" get secure theme_customization_overlay_packages 2>/dev/null)
  case "$_themecust" in
    ""|null)
      r_clear "テーマカスタマイズのオーバーレイパッケージ指定 (theme_customization_overlay_packages) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "テーマカスタマイズのオーバーレイパッケージ指定 (theme_customization_overlay_packages) = ${_themecust}（テーマカスタマイズの仕様が保存されています）" "CAT_DEV"
      ;;
  esac

  _nearbycomp=$("$SETTINGS" get secure nearby_sharing_component 2>/dev/null)
  case "$_nearbycomp" in
    ""|null)
      r_clear "ニアバイシェアリングの提供コンポーネント (nearby_sharing_component) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ニアバイシェアリングの提供コンポーネント (nearby_sharing_component) = ${_nearbycomp}（近接共有サービスの現在の提供コンポーネントが保存されています）" "CAT_DEV"
      ;;
  esac

  _a11ybtncomp=$("$SETTINGS" get secure accessibility_button_target_component 2>/dev/null)
  case "$_a11ybtncomp" in
    ""|null)
      r_clear "ユーザー補助ボタンの対象コンポーネント (accessibility_button_target_component) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザー補助ボタンの対象コンポーネント (accessibility_button_target_component) = ${_a11ybtncomp}（ナビゲーションバーのユーザー補助ボタンで切り替えるサービス／機能が保存されています）" "CAT_DEV"
      ;;
  esac

  _nearbyfpcomp=$("$SETTINGS" get secure nearby_fast_pair_settings_devices_component 2>/dev/null)
  case "$_nearbyfpcomp" in
    ""|null)
      r_clear "Fast Pair保存済みデバイスページの提供コンポーネント (nearby_fast_pair_settings_devices_component) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Fast Pair保存済みデバイスページの提供コンポーネント (nearby_fast_pair_settings_devices_component) = ${_nearbyfpcomp}（Fast Pair保存済みデバイスページの現在の提供コンポーネントが保存されています）" "CAT_DEV"
      ;;
  esac

  _settingsclassname=$("$SETTINGS" get secure settings_classname 2>/dev/null)
  case "$_settingsclassname" in
    ""|null)
      r_clear "設定アプリのクラス名 (settings_classname) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "設定アプリのクラス名 (settings_classname) = ${_settingsclassname}（すべてのアプリ画面から設定をクリックした時に起動する設定アプリのクラス名が保存されています）" "CAT_DEV"
      ;;
  esac

  _ambientconsentcomp=$("$SETTINGS" get secure ambient_context_consent_component 2>/dev/null)
  case "$_ambientconsentcomp" in
    ""|null)
      r_clear "アンビエントコンテキスト同意要求コンポーネント (ambient_context_consent_component) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アンビエントコンテキスト同意要求コンポーネント (ambient_context_consent_component) = ${_ambientconsentcomp}（アンビエントコンテキストの同意要求を行うコンポーネントの現在の提供元が保存されています）" "CAT_DEV"
      ;;
  esac

  _defaultvoiceinput=$("$SETTINGS" get secure default_voice_input_method 2>/dev/null)
  case "$_defaultvoiceinput" in
    ""|null)
      r_clear "既定の音声入力方法 (default_voice_input_method) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "既定の音声入力方法 (default_voice_input_method) = ${_defaultvoiceinput}（既定の音声入力方法（音声IME）のIDが保存されています）" "CAT_DEV"
      ;;
  esac

  _cmasadditionalpkg=$("$SETTINGS" get secure cmas_additional_broadcast_pkg 2>/dev/null)
  case "$_cmasadditionalpkg" in
    ""|null)
      r_clear "CMASメッセージ配信先の追加パッケージ (cmas_additional_broadcast_pkg) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "CMASメッセージ配信先の追加パッケージ (cmas_additional_broadcast_pkg) = ${_cmasadditionalpkg}（CMASメッセージを配信する追加のパッケージ名が保存されています）" "CAT_DEV"
      ;;
  esac

  _locationprovidersallowed=$("$SETTINGS" get secure location_providers_allowed 2>/dev/null)
  case "$_locationprovidersallowed" in
    ""|null)
      r_clear "有効な位置情報プロバイダー (location_providers_allowed) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "有効な位置情報プロバイダー (location_providers_allowed) = ${_locationprovidersallowed}（有効な位置情報プロバイダーのカンマ区切りリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _loggingid=$("$SETTINGS" get secure logging_id 2>/dev/null)
  case "$_loggingid" in
    ""|null)
      r_clear "ロギングID (logging_id) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロギングID (logging_id) = ${_loggingid}（ロギング用の疑似匿名識別子（16進文字列の64ビット値）が保存されています）" "CAT_DEV"
      ;;
  esac

  _alwaysonvpnlockdownwhitelist=$("$SETTINGS" get secure always_on_vpn_lockdown_whitelist 2>/dev/null)
  case "$_alwaysonvpnlockdownwhitelist" in
    ""|null)
      r_clear "常時接続VPNロックダウンの許可リスト (always_on_vpn_lockdown_whitelist) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "常時接続VPNロックダウンの許可リスト (always_on_vpn_lockdown_whitelist) = ${_alwaysonvpnlockdownwhitelist}（VPNロックダウンモード時にネットワークアクセスが許可されたパッケージのカンマ区切りリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _packagestocleardatabeforefullrestore=$("$SETTINGS" get secure packages_to_clear_data_before_full_restore 2>/dev/null)
  case "$_packagestocleardatabeforefullrestore" in
    ""|null)
      r_clear "フル復元前にデータを消去するパッケージ (packages_to_clear_data_before_full_restore) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "フル復元前にデータを消去するパッケージ (packages_to_clear_data_before_full_restore) = ${_packagestocleardatabeforefullrestore}（フル復元前にデータを無条件に消去するパッケージのリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _autofilluserdatamaxcategorycount=$("$SETTINGS" get secure autofill_user_data_max_category_count 2>/dev/null)
  case "$_autofilluserdatamaxcategorycount" in
    ""|null)
      r_clear "自動入力ユーザーデータの最大カテゴリ数 (autofill_user_data_max_category_count) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力ユーザーデータの最大カテゴリ数 (autofill_user_data_max_category_count) = ${_autofilluserdatamaxcategorycount}（自動入力（Autofill）のユーザーデータの最大カテゴリ数を定義する値が保存されています）" "CAT_DEV"
      ;;
  esac

  _autofilluserdatamaxvaluelength=$("$SETTINGS" get secure autofill_user_data_max_value_length 2>/dev/null)
  case "$_autofilluserdatamaxvaluelength" in
    ""|null)
      r_clear "自動入力ユーザーデータの最大値長 (autofill_user_data_max_value_length) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力ユーザーデータの最大値長 (autofill_user_data_max_value_length) = ${_autofilluserdatamaxvaluelength}（自動入力（Autofill）のユーザーデータの値の最大長を定義する値が保存されています）" "CAT_DEV"
      ;;
  esac

  _autofilluserdatamaxuserdatasize=$("$SETTINGS" get secure autofill_user_data_max_user_data_size 2>/dev/null)
  case "$_autofilluserdatamaxuserdatasize" in
    ""|null)
      r_clear "自動入力ユーザーデータの最大ユーザーデータサイズ (autofill_user_data_max_user_data_size) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力ユーザーデータの最大ユーザーデータサイズ (autofill_user_data_max_user_data_size) = ${_autofilluserdatamaxuserdatasize}（自動入力（Autofill）のユーザーデータの最大サイズを定義する値が保存されています）" "CAT_DEV"
      ;;
  esac

  _autofilluserdataminvaluelength=$("$SETTINGS" get secure autofill_user_data_min_value_length 2>/dev/null)
  case "$_autofilluserdataminvaluelength" in
    ""|null)
      r_clear "自動入力ユーザーデータの最小値長 (autofill_user_data_min_value_length) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力ユーザーデータの最小値長 (autofill_user_data_min_value_length) = ${_autofilluserdataminvaluelength}（自動入力（Autofill）のユーザーデータの値の最小長を定義する値が保存されています）" "CAT_DEV"
      ;;
  esac

  _lockbiometricweakflags=$("$SETTINGS" get secure lock_biometric_weak_flags 2>/dev/null)
  case "$_lockbiometricweakflags" in
    ""|null)
      r_clear "生体認証（弱）のフラグ (lock_biometric_weak_flags) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "生体認証（弱）のフラグ (lock_biometric_weak_flags) = ${_lockbiometricweakflags}（生体認証（弱）に関する設定フラグが保存されています）" "CAT_DEV"
      ;;
  esac

  _docksetupstate=$("$SETTINGS" get secure dock_setup_state 2>/dev/null)
  case "$_docksetupstate" in
    ""|null)
      r_clear "ドック設定の状態 (dock_setup_state) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ドック設定の状態 (dock_setup_state) = ${_docksetupstate}（ドック設定の現在の状態を定義する値が保存されています）" "CAT_DEV"
      ;;
  esac

  _carrierappshandled=$("$SETTINGS" get secure carrier_apps_handled 2>/dev/null)
  case "$_carrierappshandled" in
    ""|null)
      r_clear "キャリアアプリ処理済みSDKバージョン (carrier_apps_handled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャリアアプリ処理済みSDKバージョン (carrier_apps_handled) = ${_carrierappshandled}（キャリアアプリの特権化まで無効化する処理が実行されたSDKバージョンが保存されています）" "CAT_DEV"
      ;;
  esac

  _backupmanagerconstants=$("$SETTINGS" get secure backup_manager_constants 2>/dev/null)
  case "$_backupmanagerconstants" in
    ""|null)
      r_clear "バックアップマネージャーの定数 (backup_manager_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バックアップマネージャーの定数 (backup_manager_constants) = ${_backupmanagerconstants}（バックアップマネージャー向けのキー／値の定数が保存されています）" "CAT_DEV"
      ;;
  esac

  _devicepaired=$("$SETTINGS" get secure device_paired 2>/dev/null)
  case "$_devicepaired" in
    ""|null)
      r_clear "デバイスのペアリング状態 (device_paired) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デバイスのペアリング状態 (device_paired) = ${_devicepaired}（ペアリング可能なデバイスがペアリング済み、または以前ペアリングしたシステムから引き継がれたことを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _timeouttodockuser=$("$SETTINGS" get secure timeout_to_dock_user 2>/dev/null)
  case "$_timeouttodockuser" in
    ""|null)
      r_clear "ドックユーザへの切替タイムアウト (timeout_to_dock_user) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ドックユーザへの切替タイムアウト (timeout_to_dock_user) = ${_timeouttodockuser}（ドック接続時にドックユーザへ切り替わるまでのタイムアウト（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _bindercallsstats=$("$SETTINGS" get global binder_calls_stats 2>/dev/null)
  case "$_bindercallsstats" in
    ""|null)
      r_clear "Binder呼び出し統計 (binder_calls_stats) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Binder呼び出し統計 (binder_calls_stats) = ${_bindercallsstats}（Binder呼び出し統計の収集設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _looperstats=$("$SETTINGS" get global looper_stats 2>/dev/null)
  case "$_looperstats" in
    ""|null)
      r_clear "Looper統計 (looper_stats) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Looper統計 (looper_stats) = ${_looperstats}（Looperメッセージ統計の収集設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _dbdowngradereason=$("$SETTINGS" get global database_downgrade_reason 2>/dev/null)
  case "$_dbdowngradereason" in
    ""|null)
      r_clear "設定データベースのダウングレード理由 (database_downgrade_reason) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "設定データベースのダウングレード理由 (database_downgrade_reason) = ${_dbdowngradereason}（設定データベースがダウングレードされた理由が保存されています）" "CAT_DEV"
      ;;
  esac

  _dbcreationbuildid=$("$SETTINGS" get global database_creation_buildid 2>/dev/null)
  case "$_dbcreationbuildid" in
    ""|null)
      r_clear "設定データベース作成時のビルドID (database_creation_buildid) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "設定データベース作成時のビルドID (database_creation_buildid) = ${_dbcreationbuildid}（設定データベースが最初に作成された時点のビルドIDが保存されています）" "CAT_DEV"
      ;;
  esac

  _setglobalproxy=$("$SETTINGS" get global set_global_http_proxy 2>/dev/null)
  case "$_setglobalproxy" in
    ""|null)
      r_clear "グローバルHTTPプロキシ設定 (set_global_http_proxy) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバルHTTPプロキシ設定 (set_global_http_proxy) = ${_setglobalproxy}（グローバルHTTPプロキシを指定できるUI設定が有効化されています）" "CAT_DEV"
      ;;
  esac

  _carrierappnames=$("$SETTINGS" get global carrier_app_names 2>/dev/null)
  case "$_carrierappnames" in
    ""|null)
      r_clear "キャリアアプリ名一覧 (carrier_app_names) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャリアアプリ名一覧 (carrier_app_names) = ${_carrierappnames}（キャリアアプリのパッケージ名とアプリ名の対応表が保存されています）" "CAT_DEV"
      ;;
  esac

  _setupskipped=$("$SETTINGS" get global setup_skipped 2>/dev/null)
  case "$_setupskipped" in
    ""|null)
      r_clear "セットアップのスキップ状態 (setup_skipped) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "セットアップのスキップ状態 (setup_skipped) = ${_setupskipped}（初期セットアップがスキップされたかどうかが記録されています）" "CAT_DEV"
      ;;
  esac

  _setuplocale=$("$SETTINGS" get global setup_locale 2>/dev/null)
  case "$_setuplocale" in
    ""|null)
      r_clear "初期設定で選択したロケール (setup_locale) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "初期設定で選択したロケール (setup_locale) = ${_setuplocale}（初期設定時にユーザーが選択したロケールが保存されています）" "CAT_DEV"
      ;;
  esac

  _battdischargeth=$("$SETTINGS" get global battery_discharge_threshold 2>/dev/null)
  case "$_battdischargeth" in
    ""|null)
      r_clear "バッテリー放電サイクルの記録しきい値 (battery_discharge_threshold) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バッテリー放電サイクルの記録しきい値 (battery_discharge_threshold) = ${_battdischargeth}（放電サイクル情報を記録する電池残量しきい値が設定されています）" "CAT_DEV"
      ;;
  esac

  _warningtemp=$("$SETTINGS" get global warning_temperature 2>/dev/null)
  case "$_warningtemp" in
    ""|null)
      r_clear "高温警告の表示温度 (warning_temperature) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "高温警告の表示温度 (warning_temperature) = ${_warningtemp}（高温警告通知を表示する温度しきい値が設定されています）" "CAT_DEV"
      ;;
  esac

  _maxnotifenqueue=$("$SETTINGS" get global max_notification_enqueue_rate 2>/dev/null)
  case "$_maxnotifenqueue" in
    ""|null)
      r_clear "通知エンキューの上限レート (max_notification_enqueue_rate) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知エンキューの上限レート (max_notification_enqueue_rate) = ${_maxnotifenqueue}（通知のエンキューが許可される最大レートが設定されています）" "CAT_DEV"
      ;;
  esac

  _advbattusage=$("$SETTINGS" get global advanced_battery_usage_amount 2>/dev/null)
  case "$_advbattusage" in
    ""|null)
      r_clear "高度なバッテリー使用量 (advanced_battery_usage_amount) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "高度なバッテリー使用量 (advanced_battery_usage_amount) = ${_advbattusage}（高度なバッテリー使用量の値が記録されています）" "CAT_DEV"
      ;;
  esac

  _blockingstreak=$("$SETTINGS" get global blocking_helper_streak_limit 2>/dev/null)
  case "$_blockingstreak" in
    ""|null)
      r_clear "通知ブロックヘルパーの連続却下上限 (blocking_helper_streak_limit) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知ブロックヘルパーの連続却下上限 (blocking_helper_streak_limit) = ${_blockingstreak}（通知ブロックヘルパー表示判定の連続却下上限が設定されています）" "CAT_DEV"
      ;;
  esac

  _kernelcputhread=$("$SETTINGS" get global kernel_cpu_thread_reader 2>/dev/null)
  case "$_kernelcputhread" in
    ""|null)
      r_clear "カーネルCPUスレッド統計 (kernel_cpu_thread_reader) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "カーネルCPUスレッド統計 (kernel_cpu_thread_reader) = ${_kernelcputhread}（スレッド別CPU使用統計の収集設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _apptimelimit=$("$SETTINGS" get global app_time_limit_usage_source 2>/dev/null)
  case "$_apptimelimit" in
    ""|null)
      r_clear "アプリ時間制限の使用ソース (app_time_limit_usage_source) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アプリ時間制限の使用ソース (app_time_limit_usage_source) = ${_apptimelimit}（アプリ時間制限の使用ソースが設定されています）" "CAT_DEV"
      ;;
  esac

  _enabledsubslot=$("$SETTINGS" get global enabled_subscription_for_slot 2>/dev/null)
  case "$_enabledsubslot" in
    ""|null)
      r_clear "物理スロットで有効なサブスクリプション (enabled_subscription_for_slot) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "物理スロットで有効なサブスクリプション (enabled_subscription_for_slot) = ${_enabledsubslot}（物理スロットで有効なサブスクリプションが設定されています）" "CAT_DEV"
      ;;
  esac

  _avgdischarge=$("$SETTINGS" get global average_time_to_discharge 2>/dev/null)
  case "$_avgdischarge" in
    ""|null)
      r_clear "平均放電時間 (average_time_to_discharge) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "平均放電時間 (average_time_to_discharge) = ${_avgdischarge}（平均放電時間が設定されています）" "CAT_DEV"
      ;;
  esac

  _netlocoptin=$("$SETTINGS" get global network_location_opt_in 2>/dev/null)
  case "$_netlocoptin" in
    ""|null)
      r_clear "ネットワーク位置情報への同意 (network_location_opt_in) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ネットワーク位置情報への同意 (network_location_opt_in) = ${_netlocoptin}（ネットワーク位置情報への同意が設定されています）" "CAT_DEV"
      ;;
  esac

  _battdischdth=$("$SETTINGS" get global battery_discharge_duration_threshold 2>/dev/null)
  case "$_battdischdth" in
    ""|null)
      r_clear "放電サイクル記録の放電時間しきい値 (battery_discharge_duration_threshold) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "放電サイクル記録の放電時間しきい値 (battery_discharge_duration_threshold) = ${_battdischdth}（放電サイクル情報を記録する放電時間のしきい値が設定されています）" "CAT_DEV"
      ;;
  esac

  _battchgdelay=$("$SETTINGS" get global battery_charging_state_update_delay 2>/dev/null)
  case "$_battchgdelay" in
    ""|null)
      r_clear "充電状態更新の遅延 (battery_charging_state_update_delay) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "充電状態更新の遅延 (battery_charging_state_update_delay) = ${_battchgdelay}（充電状態の更新遅延が設定されています）" "CAT_DEV"
      ;;
  esac

  _notsnooze=$("$SETTINGS" get global notification_snooze_options 2>/dev/null)
  case "$_notsnooze" in
    ""|null)
      r_clear "通知スヌーズの選択肢 (notification_snooze_options) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知スヌーズの選択肢 (notification_snooze_options) = ${_notsnooze}（通知をスヌーズできる時間の選択肢が設定されています）" "CAT_DEV"
      ;;
  esac

  _smartreply=$("$SETTINGS" get global smart_replies_in_notifications_flags 2>/dev/null)
  case "$_smartreply" in
    ""|null)
      r_clear "通知内スマートリプライのフラグ (smart_replies_in_notifications_flags) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知内スマートリプライのフラグ (smart_replies_in_notifications_flags) = ${_smartreply}（通知への自動返信候補・アクション生成のフラグが設定されています）" "CAT_DEV"
      ;;
  esac

  _smartsuggest=$("$SETTINGS" get global smart_suggestions_in_notifications_flags 2>/dev/null)
  case "$_smartsuggest" in
    ""|null)
      r_clear "通知内スマート提案のフラグ (smart_suggestions_in_notifications_flags) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知内スマート提案のフラグ (smart_suggestions_in_notifications_flags) = ${_smartsuggest}（通知へのスマート提案・アクション生成のフラグが設定されています）" "CAT_DEV"
      ;;
  esac

  _bedtime=$("$SETTINGS" get global bedtime_mode 2>/dev/null)
  case "$_bedtime" in
    ""|null)
      r_clear "おやすみモード (bedtime_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "おやすみモード (bedtime_mode) = ${_bedtime}（おやすみモードの設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _paytokens=$("$SETTINGS" get global has_pay_tokens 2>/dev/null)
  case "$_paytokens" in
    ""|null)
      r_clear "支払いトークンの有無 (has_pay_tokens) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "支払いトークンの有無 (has_pay_tokens) = ${_paytokens}（支払いトークンの有無が設定されています）" "CAT_DEV"
      ;;
  esac

  _smartreplies=$("$SETTINGS" get global smart_replies_enabled 2>/dev/null)
  case "$_smartreplies" in
    ""|null)
      r_clear "スマートリプライの有効状態 (smart_replies_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "スマートリプライの有効状態 (smart_replies_enabled) = ${_smartreplies}（スマートリプライの有効状態が設定されています）" "CAT_DEV"
      ;;
  esac

  _openwifipkg=$("$SETTINGS" get global use_open_wifi_package 2>/dev/null)
  case "$_openwifipkg" in
    ""|null)
      r_clear "オープンWi-Fi接続アプリ (use_open_wifi_package) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "オープンWi-Fi接続アプリ (use_open_wifi_package) = ${_openwifipkg}（オープンWi-Fiへ自動接続・保護するアプリが設定されています）" "CAT_DEV"
      ;;
  esac

  _wifipowersave=$("$SETTINGS" get global wifi_power_save 2>/dev/null)
  case "$_wifipowersave" in
    ""|null)
      r_clear "Wi-Fi省電力モードまでの時間 (wifi_power_save) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi省電力モードまでの時間 (wifi_power_save) = ${_wifipowersave}（Wi-Fiが省電力モードへ入るまでの時間（分）が設定されています）" "CAT_DEV"
      ;;
  esac

  _bedtimehard=$("$SETTINGS" get global bedtime_hard_mode 2>/dev/null)
  case "$_bedtimehard" in
    ""|null)
      r_clear "ハードおやすみモード (bedtime_hard_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ハードおやすみモード (bedtime_hard_mode) = ${_bedtimehard}（有効時はユーザー操作を制限するハードおやすみモードの設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _gmscheckin=$("$SETTINGS" get global gms_checkin_timeout_min 2>/dev/null)
  case "$_gmscheckin" in
    ""|null)
      r_clear "GMSチェックインのタイムアウト (gms_checkin_timeout_min) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "GMSチェックインのタイムアウト (gms_checkin_timeout_min) = ${_gmscheckin}（GMS（Googleモバイルサービス）のチェックインのタイムアウト（分）が設定されています）" "CAT_DEV"
      ;;
  esac

  _burnin=$("$SETTINGS" get global burn_in_protection 2>/dev/null)
  case "$_burnin" in
    ""|null)
      r_clear "画面焼き付き保護 (burn_in_protection) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面焼き付き保護 (burn_in_protection) = ${_burnin}（画面の焼き付きを防ぐ保護機能の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _cooldown=$("$SETTINGS" get global cooldown_mode_on 2>/dev/null)
  case "$_cooldown" in
    ""|null)
      r_clear "クールダウンモード (cooldown_mode_on) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "クールダウンモード (cooldown_mode_on) = ${_cooldown}（端末のクールダウンモードの有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _defvib=$("$SETTINGS" get global default_vibration 2>/dev/null)
  case "$_defvib" in
    ""|null)
      r_clear "既定のバイブレーションパターン (default_vibration) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "既定のバイブレーションパターン (default_vibration) = ${_defvib}（既定のバイブレーションパターンの設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _alllang=$("$SETTINGS" get global enable_all_languages 2>/dev/null)
  case "$_alllang" in
    ""|null)
      r_clear "全言語サポート (enable_all_languages) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "全言語サポート (enable_all_languages) = ${_alllang}（LE版での全言語サポートの有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _lockstate=$("$SETTINGS" get global lock_screen_state 2>/dev/null)
  case "$_lockstate" in
    ""|null)
      r_clear "ロック画面の状態 (lock_screen_state) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロック画面の状態 (lock_screen_state) = ${_lockstate}（端末のロック画面の状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _unlocksnd=$("$SETTINGS" get global screen_unlock_sound_enabled 2>/dev/null)
  case "$_unlocksnd" in
    ""|null)
      r_clear "画面ロック解除音の有効状態 (screen_unlock_sound_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面ロック解除音の有効状態 (screen_unlock_sound_enabled) = ${_unlocksnd}（画面ロック解除（キーがード）音の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _wetmode=$("$SETTINGS" get global wet_mode_on 2>/dev/null)
  case "$_wetmode" in
    ""|null)
      r_clear "ウェットモードの有効状態 (wet_mode_on) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェットモードの有効状態 (wet_mode_on) = ${_wetmode}（ウェットモード（タッチロックモード）の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _rsbwake=$("$SETTINGS" get global rsb_wake_enabled 2>/dev/null)
  case "$_rsbwake" in
    ""|null)
      r_clear "RSBウェイク機能の有効状態 (rsb_wake_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "RSBウェイク機能の有効状態 (rsb_wake_enabled) = ${_rsbwake}（RSBウェイク機能の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _mastergestures=$("$SETTINGS" get global master_gestures_enabled 2>/dev/null)
  case "$_mastergestures" in
    ""|null)
      r_clear "ジェスチャー機能の有効状態 (master_gestures_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ジェスチャー機能の有効状態 (master_gestures_enabled) = ${_mastergestures}（ジェスチャー機能の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _ungaze=$("$SETTINGS" get global ungaze_enabled 2>/dev/null)
  case "$_ungaze" in
    ""|null)
      r_clear "アンゲイズの有効状態 (ungaze_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アンゲイズの有効状態 (ungaze_enabled) = ${_ungaze}（アンゲイズ（視線を外すと一時停止する機能）の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _userswitchlocked=$("$SETTINGS" get global allow_user_switching_when_system_user_locked 2>/dev/null)
  case "$_userswitchlocked" in
    ""|null)
      r_clear "システムユーザーロック時のユーザー切替許可 (allow_user_switching_when_system_user_locked) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "システムユーザーロック時のユーザー切替許可 (allow_user_switching_when_system_user_locked) = ${_userswitchlocked}（システムユーザーがロックされている時のユーザー切替の許可状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _obscuringopacity=$("$SETTINGS" get global maximum_obscuring_opacity_for_touch 2>/dev/null)
  case "$_obscuringopacity" in
    ""|null)
      r_clear "タッチを覆う不透明度の上限 (maximum_obscuring_opacity_for_touch) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチを覆う不透明度の上限 (maximum_obscuring_opacity_for_touch) = ${_obscuringopacity}（タッチ伝播を許可する覆いウィンドウの不透明度の上限が保存されています）" "CAT_DEV"
      ;;
  esac

  _combinedlocation=$("$SETTINGS" get global combined_location_enable 2>/dev/null)
  case "$_combinedlocation" in
    ""|null)
      r_clear "統合位置情報の有効状態 (combined_location_enable) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "統合位置情報の有効状態 (combined_location_enable) = ${_combinedlocation}（統合位置情報が有効化されている状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _callforwardaction=$("$SETTINGS" get global last_call_forward_action 2>/dev/null)
  case "$_callforwardaction" in
    ""|null)
      r_clear "最後に要求された通話転送アクション (last_call_forward_action) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "最後に要求された通話転送アクション (last_call_forward_action) = ${_callforwardaction}（最後に要求された通話転送アクションが保存されています）" "CAT_DEV"
      ;;
  esac

  _ambientenabled=$("$SETTINGS" get global ambient_enabled 2>/dev/null)
  case "$_ambientenabled" in
    ""|null)
      r_clear "アンビエント表示の有効状態 (ambient_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アンビエント表示の有効状態 (ambient_enabled) = ${_ambientenabled}（アンビエント表示が有効化されている状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _mobilesignaldetector=$("$SETTINGS" get global mobile_signal_detector 2>/dev/null)
  case "$_mobilesignaldetector" in
    ""|null)
      r_clear "モバイル信号検出の設定 (mobile_signal_detector) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "モバイル信号検出の設定 (mobile_signal_detector) = ${_mobilesignaldetector}（モバイル信号検出の設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _clockworkautotime=$("$SETTINGS" get global clockwork_auto_time 2>/dev/null)
  case "$_clockworkautotime" in
    ""|null)
      r_clear "ウォッチの自動時刻設定 (clockwork_auto_time) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウォッチの自動時刻設定 (clockwork_auto_time) = ${_clockworkautotime}（ウォッチの自動時刻設定の状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _clockworkautotimezone=$("$SETTINGS" get global clockwork_auto_time_zone 2>/dev/null)
  case "$_clockworkautotimezone" in
    ""|null)
      r_clear "ウォッチの自動タイムゾーン設定 (clockwork_auto_time_zone) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウォッチの自動タイムゾーン設定 (clockwork_auto_time_zone) = ${_clockworkautotimezone}（ウォッチの自動タイムゾーン設定の状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _clockworkhomeready=$("$SETTINGS" get global clockwork_home_ready 2>/dev/null)
  case "$_clockworkhomeready" in
    ""|null)
      r_clear "ウォッチのホーム準備状態 (clockwork_home_ready) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウォッチのホーム準備状態 (clockwork_home_ready) = ${_clockworkhomeready}（ウォッチのホームアプリの準備状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _clockwork24hrtime=$("$SETTINGS" get global clockwork_24hr_time 2>/dev/null)
  case "$_clockwork24hrtime" in
    ""|null)
      r_clear "ウォッチの24時間表示設定 (clockwork_24hr_time) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウォッチの24時間表示設定 (clockwork_24hr_time) = ${_clockwork24hrtime}（ウォッチの24時間表示設定の状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearosversion=$("$SETTINGS" get global wear_os_version_string 2>/dev/null)
  case "$_wearosversion" in
    ""|null)
      r_clear "Wear OSのバージョン文字列 (wear_os_version_string) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wear OSのバージョン文字列 (wear_os_version_string) = ${_wearosversion}（Wear OSのバージョン文字列が保存されています）" "CAT_DEV"
      ;;
  esac

  _androidwearversion=$("$SETTINGS" get global android_wear_version 2>/dev/null)
  case "$_androidwearversion" in
    ""|null)
      r_clear "Android Wearのシステムバージョン (android_wear_version) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Android Wearのシステムバージョン (android_wear_version) = ${_androidwearversion}（Android Wearのシステムバージョンが保存されています）" "CAT_DEV"
      ;;
  esac

  _androidwearsystemedition=$("$SETTINGS" get global android_wear_system_edition 2>/dev/null)
  case "$_androidwearsystemedition" in
    ""|null)
      r_clear "Android Wearのシステムエディション (android_wear_system_edition) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Android Wearのシステムエディション (android_wear_system_edition) = ${_androidwearsystemedition}（Android Wearのシステムエディションが保存されています）" "CAT_DEV"
      ;;
  esac

  _wearplatformmrnumber=$("$SETTINGS" get global wear_platform_mr_number 2>/dev/null)
  case "$_wearplatformmrnumber" in
    ""|null)
      r_clear "WearプラットフォームのMR番号 (wear_platform_mr_number) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "WearプラットフォームのMR番号 (wear_platform_mr_number) = ${_wearplatformmrnumber}（WearプラットフォームのMR番号が保存されています）" "CAT_DEV"
      ;;
  esac

  _systemcapabilities=$("$SETTINGS" get global system_capabilities 2>/dev/null)
  case "$_systemcapabilities" in
    ""|null)
      r_clear "Wearのシステム機能 (system_capabilities) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wearのシステム機能 (system_capabilities) = ${_systemcapabilities}（Wearのシステム機能が保存されています）" "CAT_DEV"
      ;;
  esac

  _paireddeviceostype=$("$SETTINGS" get global paired_device_os_type 2>/dev/null)
  case "$_paireddeviceostype" in
    ""|null)
      r_clear "ペアリング先デバイスのOS種別 (paired_device_os_type) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ペアリング先デバイスのOS種別 (paired_device_os_type) = ${_paireddeviceostype}（ペアリング先デバイスのOS種別が保存されています）" "CAT_DEV"
      ;;
  esac

  _companionblerole=$("$SETTINGS" get global companion_ble_role 2>/dev/null)
  case "$_companionblerole" in
    ""|null)
      r_clear "コンパニオンのBLEロール (companion_ble_role) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "コンパニオンのBLEロール (companion_ble_role) = ${_companionblerole}（コンパニオン向けに選択されたBLEロールが保存されています）" "CAT_DEV"
      ;;
  esac

  _wearcompanionosversion=$("$SETTINGS" get global wear_companion_os_version 2>/dev/null)
  case "$_wearcompanionosversion" in
    ""|null)
      r_clear "コンパニオン端末のOSバージョン (wear_companion_os_version) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "コンパニオン端末のOSバージョン (wear_companion_os_version) = ${_wearcompanionosversion}（コンパニオン端末のOSバージョンが保存されています）" "CAT_DEV"
      ;;
  esac

  _companionbtname=$("$SETTINGS" get global companion_bt_name 2>/dev/null)
  case "$_companionbtname" in
    ""|null)
      r_clear "コンパニオン端末名 (companion_bt_name) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "コンパニオン端末名 (companion_bt_name) = ${_companionbtname}（コンパニオン端末の名前が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearcompanionappname=$("$SETTINGS" get global wear_companion_app_name 2>/dev/null)
  case "$_wearcompanionappname" in
    ""|null)
      r_clear "コンパニオンアプリ名 (wear_companion_app_name) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "コンパニオンアプリ名 (wear_companion_app_name) = ${_wearcompanionappname}（コンパニオンアプリの名前が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearmediacontrolspkg=$("$SETTINGS" get global wear_media_controls_package 2>/dev/null)
  case "$_wearmediacontrolspkg" in
    ""|null)
      r_clear "メディアコントロールUIパッケージ名 (wear_media_controls_package) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "メディアコントロールUIパッケージ名 (wear_media_controls_package) = ${_wearmediacontrolspkg}（メディアコントロールUIを担うWear OSパッケージ名が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearmediasessionspkg=$("$SETTINGS" get global wear_media_sessions_package 2>/dev/null)
  case "$_wearmediasessionspkg" in
    ""|null)
      r_clear "メディアセッションパッケージ名 (wear_media_sessions_package) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "メディアセッションパッケージ名 (wear_media_sessions_package) = ${_wearmediasessionspkg}（メディア連携を担うWear OSパッケージ名が保存されています）" "CAT_DEV"
      ;;
  esac

  _oemsetupversion=$("$SETTINGS" get global oem_setup_version 2>/dev/null)
  case "$_oemsetupversion" in
    ""|null)
      r_clear "OEMセットアップのバージョン (oem_setup_version) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "OEMセットアップのバージョン (oem_setup_version) = ${_oemsetupversion}（OEMセットアップのバージョンが保存されています）" "CAT_DEV"
      ;;
  esac

  _oemsetupcompleted=$("$SETTINGS" get global oem_setup_completed_status 2>/dev/null)
  case "$_oemsetupcompleted" in
    ""|null)
      r_clear "OEMセットアップ完了状態 (oem_setup_completed_status) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "OEMセットアップ完了状態 (oem_setup_completed_status) = ${_oemsetupcompleted}（Wear ServicesのOEMセットアップ完了状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _ambientpluggedtimeout=$("$SETTINGS" get global ambient_plugged_timeout_min 2>/dev/null)
  case "$_ambientpluggedtimeout" in
    ""|null)
      r_clear "充電中のアンビエントモードのタイムアウト（分） (ambient_plugged_timeout_min) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "充電中のアンビエントモードのタイムアウト（分） (ambient_plugged_timeout_min) = ${_ambientpluggedtimeout}（充電中のアンビエントモードのタイムアウトが保存されています）" "CAT_DEV"
      ;;
  esac

  _wristorientation=$("$SETTINGS" get global wear_wrist_orientation_mode 2>/dev/null)
  case "$_wristorientation" in
    ""|null)
      r_clear "手首の向きモード (wear_wrist_orientation_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "手首の向きモード (wear_wrist_orientation_mode) = ${_wristorientation}（手首の向きモードが保存されています）" "CAT_DEV"
      ;;
  esac

  _customfgcolor=$("$SETTINGS" get global custom_foreground_color 2>/dev/null)
  case "$_customfgcolor" in
    ""|null)
      r_clear "カスタム前景色 (custom_foreground_color) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "カスタム前景色 (custom_foreground_color) = ${_customfgcolor}（カスタム前景色が保存されています）" "CAT_DEV"
      ;;
  esac

  _custombgcolor=$("$SETTINGS" get global custom_background_color 2>/dev/null)
  case "$_custombgcolor" in
    ""|null)
      r_clear "カスタム背景色 (custom_background_color) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "カスタム背景色 (custom_background_color) = ${_custombgcolor}（カスタム背景色が保存されています）" "CAT_DEV"
      ;;
  esac

  _phoneswitchstatus=$("$SETTINGS" get global phone_switching_status 2>/dev/null)
  case "$_phoneswitchstatus" in
    ""|null)
      r_clear "電話切替の状態 (phone_switching_status) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電話切替の状態 (phone_switching_status) = ${_phoneswitchstatus}（電話切替プロセスの状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _phoneswitchsupported=$("$SETTINGS" get global phone_switching_supported 2>/dev/null)
  case "$_phoneswitchsupported" in
    ""|null)
      r_clear "電話切替のサポート状態 (phone_switching_supported) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電話切替のサポート状態 (phone_switching_supported) = ${_phoneswitchsupported}（電話切替のサポート状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _usegooglemail=$("$SETTINGS" get global use_google_mail 2>/dev/null)
  case "$_usegooglemail" in
    ""|null)
      r_clear "Google Mail表記への切替 (use_google_mail) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Google Mail表記への切替 (use_google_mail) = ${_usegooglemail}（Gmail表記をGoogle Mailへ切り替える設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _onehandedkeyguardside=$("$SETTINGS" get global one_handed_keyguard_side 2>/dev/null)
  case "$_onehandedkeyguardside" in
    ""|null)
      r_clear "片手モード時のキーガード表示側 (one_handed_keyguard_side) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "片手モード時のキーガード表示側 (one_handed_keyguard_side) = ${_onehandedkeyguardside}（片手モード時のキーガード表示側が保存されています）" "CAT_DEV"
      ;;
  esac

  _nitzretention=$("$SETTINGS" get global nitz_network_disconnect_retention 2>/dev/null)
  case "$_nitzretention" in
    ""|null)
      r_clear "NITZ信号の復元保持時間 (nitz_network_disconnect_retention) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "NITZ信号の復元保持時間 (nitz_network_disconnect_retention) = ${_nitzretention}（電話網切断後にNITZ信号を復元できる保持時間が保存されています）" "CAT_DEV"
      ;;
  esac

  _webviewproxykey=$("$SETTINGS" get global webview_data_reduction_proxy_key 2>/dev/null)
  case "$_webviewproxykey" in
    ""|null)
      r_clear "WebViewデータ削減プロキシキー (webview_data_reduction_proxy_key) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "WebViewデータ削減プロキシキー (webview_data_reduction_proxy_key) = ${_webviewproxykey}（WebViewのデータ削減プロキシキーが保存されています）" "CAT_DEV"
      ;;
  esac

  _mutewhenoffbody=$("$SETTINGS" get global obtain_mute_when_off_body 2>/dev/null)
  case "$_mutewhenoffbody" in
    ""|null)
      r_clear "体から離れた時のミュート (obtain_mute_when_off_body) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "体から離れた時のミュート (obtain_mute_when_off_body) = ${_mutewhenoffbody}（体から離れた時にミュートする設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _sidebutton=$("$SETTINGS" get global side_button 2>/dev/null)
  case "$_sidebutton" in
    ""|null)
      r_clear "サイドボタンの有無 (side_button) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "サイドボタンの有無 (side_button) = ${_sidebutton}（サイドボタンの有無が保存されています）" "CAT_DEV"
      ;;
  esac

  _ambientlowbitdev=$("$SETTINGS" get global ambient_low_bit_enabled_dev 2>/dev/null)
  case "$_ambientlowbitdev" in
    ""|null)
      r_clear "アンビエント低ビットモード（開発者向け） (ambient_low_bit_enabled_dev) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アンビエント低ビットモード（開発者向け） (ambient_low_bit_enabled_dev) = ${_ambientlowbitdev}（開発者向けのアンビエント低ビットモード設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _userhfpclient=$("$SETTINGS" get global user_hfp_client_setting 2>/dev/null)
  case "$_userhfpclient" in
    ""|null)
      r_clear "HFPクライアント設定 (user_hfp_client_setting) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "HFPクライアント設定 (user_hfp_client_setting) = ${_userhfpclient}（HFPクライアントの最終設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _keychordpowervolup=$("$SETTINGS" get global key_chord_power_volume_up 2>/dev/null)
  case "$_keychordpowervolup" in
    ""|null)
      r_clear "電源＋音量アップのキーチョード上書き (key_chord_power_volume_up) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源＋音量アップのキーチョード上書き (key_chord_power_volume_up) = ${_keychordpowervolup}（電源ボタンと音量アップボタンの同時押し動作の上書き設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _reviewpermsnotifstate=$("$SETTINGS" get global review_permissions_notification_state 2>/dev/null)
  case "$_reviewpermsnotifstate" in
    ""|null)
      r_clear "権限レビュー通知の状態 (review_permissions_notification_state) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "権限レビュー通知の状態 (review_permissions_notification_state) = ${_reviewpermsnotifstate}（権限レビュー通知の表示・操作状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _clockworksysuimainactivity=$("$SETTINGS" get global clockwork_sysui_main_activity 2>/dev/null)
  case "$_clockworksysuimainactivity" in
    ""|null)
      r_clear "Wear OSシステムUIのメインアクティビティ (clockwork_sysui_main_activity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wear OSシステムUIのメインアクティビティ (clockwork_sysui_main_activity) = ${_clockworksysuimainactivity}（Wear OSのシステムUIのメインアクティビティ名が保存されています）" "CAT_DEV"
      ;;
  esac

  _rtlswipetodismissdev=$("$SETTINGS" get global rtl_swipe_to_dismiss_enabled_dev 2>/dev/null)
  case "$_rtlswipetodismissdev" in
    ""|null)
      r_clear "RTLスワイプで閉じる開発者設定 (rtl_swipe_to_dismiss_enabled_dev) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "RTLスワイプで閉じる開発者設定 (rtl_swipe_to_dismiss_enabled_dev) = ${_rtlswipetodismissdev}（開発者向けオプションによるRTLスワイプで閉じる設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _clockworksysuipackage=$("$SETTINGS" get global clockwork_sysui_package 2>/dev/null)
  case "$_clockworksysuipackage" in
    ""|null)
      r_clear "Wear OSシステムUIのパッケージ名 (clockwork_sysui_package) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wear OSシステムUIのパッケージ名 (clockwork_sysui_package) = ${_clockworksysuipackage}（Wear OSのシステムUIのパッケージ名が保存されています）" "CAT_DEV"
      ;;
  esac

  _clockworklongpressassistant=$("$SETTINGS" get global clockwork_long_press_to_assistant_enabled 2>/dev/null)
  case "$_clockworklongpressassistant" in
    ""|null)
      r_clear "長押しでアシスタントを起動するWear OS設定 (clockwork_long_press_to_assistant_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "長押しでアシスタントを起動するWear OS設定 (clockwork_long_press_to_assistant_enabled) = ${_clockworklongpressassistant}（Wear OSの長押しアシスタント起動設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _watchfacedecomposable=$("$SETTINGS" get global current_watchface_decomposable 2>/dev/null)
  case "$_watchfacedecomposable" in
    ""|null)
      r_clear "現在のウォッチフェイスの分解可能性 (current_watchface_decomposable) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "現在のウォッチフェイスの分解可能性 (current_watchface_decomposable) = ${_watchfacedecomposable}（現在のウォッチフェイスが分解可能かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _vibrationspeed=$("$SETTINGS" get global vibration_speed 2>/dev/null)
  case "$_vibrationspeed" in
    ""|null)
      r_clear "ユーザー補助のバイブレーション速度 (vibration_speed) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザー補助のバイブレーション速度 (vibration_speed) = ${_vibrationspeed}（Wear OSのユーザー補助バイブレーション速度が保存されています）" "CAT_DEV"
      ;;
  esac

  _a11yvibrationwatchenabled=$("$SETTINGS" get global a11y_vibration_watch_enabled 2>/dev/null)
  case "$_a11yvibrationwatchenabled" in
    ""|null)
      r_clear "ユーザー補助バイブレーションウォッチの有効状態 (a11y_vibration_watch_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザー補助バイブレーションウォッチの有効状態 (a11y_vibration_watch_enabled) = ${_a11yvibrationwatchenabled}（Wear OSのユーザー補助バイブレーションウォッチ機能の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _a11yvibrationwatchtype=$("$SETTINGS" get global a11y_vibration_watch_type 2>/dev/null)
  case "$_a11yvibrationwatchtype" in
    ""|null)
      r_clear "ユーザー補助バイブレーションの種別 (a11y_vibration_watch_type) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザー補助バイブレーションの種別 (a11y_vibration_watch_type) = ${_a11yvibrationwatchtype}（Wear OSのユーザー補助バイブレーションの種別が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearactivityautoresumetimeoutms=$("$SETTINGS" get global wear_activity_auto_resume_timeout_ms 2>/dev/null)
  case "$_wearactivityautoresumetimeoutms" in
    ""|null)
      r_clear "アクティビティ自動再開のアンビエント上限時間 (wear_activity_auto_resume_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アクティビティ自動再開のアンビエント上限時間 (wear_activity_auto_resume_timeout_ms) = ${_wearactivityautoresumetimeoutms}（Wear OSでアクティビティの自動再開が許可されるアンビエントモードの上限時間が保存されています）" "CAT_DEV"
      ;;
  esac

  _upgradedatamigrationstatus=$("$SETTINGS" get global upgrade_data_migration_status 2>/dev/null)
  case "$_upgradedatamigrationstatus" in
    ""|null)
      r_clear "Wear OSデータ移行の状態 (upgrade_data_migration_status) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wear OSデータ移行の状態 (upgrade_data_migration_status) = ${_upgradedatamigrationstatus}（Wear OSの端末アップグレード時のデータ移行状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _tetherconfigstate=$("$SETTINGS" get global tethered_config_state 2>/dev/null)
  case "$_tetherconfigstate" in
    ""|null)
      r_clear "テザリング設定の状態 (tethered_config_state) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "テザリング設定の状態 (tethered_config_state) = ${_tetherconfigstate}（テザリングの設定状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _screenofftimeout=$("$SETTINGS" get system screen_off_timeout 2>/dev/null)
  case "$_screenofftimeout" in
    ""|null)
      r_clear "画面消灯までの時間 (screen_off_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面消灯までの時間 (screen_off_timeout) = ${_screenofftimeout}（無操作で画面が消灯するまでの時間がミリ秒で保存されています）" "CAT_DEV"
      ;;
  esac

  _screenbrightness=$("$SETTINGS" get system screen_brightness 2>/dev/null)
  case "$_screenbrightness" in
    ""|null)
      r_clear "画面の明るさ (screen_brightness) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面の明るさ (screen_brightness) = ${_screenbrightness}（画面のバックライトの明るさが 0〜255 で保存されています）" "CAT_DEV"
      ;;
  esac

  _accelrotation=$("$SETTINGS" get system accelerometer_rotation 2>/dev/null)
  case "$_accelrotation" in
    ""|null)
      r_clear "加速度センサーによる画面回転 (accelerometer_rotation) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "加速度センサーによる画面回転 (accelerometer_rotation) = ${_accelrotation}（加速度センサーで画面の向きを変えるかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _screenbrightnessmode=$("$SETTINGS" get system screen_brightness_mode 2>/dev/null)
  case "$_screenbrightnessmode" in
    ""|null)
      r_clear "画面の明るさモード (screen_brightness_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面の明るさモード (screen_brightness_mode) = ${_screenbrightnessmode}（自動の明るさ調整を有効にするかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _userrotation=$("$SETTINGS" get system user_rotation 2>/dev/null)
  case "$_userrotation" in
    ""|null)
      r_clear "既定の画面回転 (user_rotation) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "既定の画面回転 (user_rotation) = ${_userrotation}（ほかのポリシーがない場合の既定の画面回転が保存されています）" "CAT_DEV"
      ;;
  esac

  _soundeffects=$("$SETTINGS" get system sound_effects_enabled 2>/dev/null)
  case "$_soundeffects" in
    ""|null)
      r_clear "音効果の有効状態 (sound_effects_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "音効果の有効状態 (sound_effects_enabled) = ${_soundeffects}（キー操作音などの音効果が有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _time1224=$("$SETTINGS" get system time_12_24 2>/dev/null)
  case "$_time1224" in
    ""|null)
      r_clear "時刻表示形式 (time_12_24) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "時刻表示形式 (time_12_24) = ${_time1224}（時刻を12時間／24時間のどちらで表示するかが保存されています）" "CAT_DEV"
      ;;
  esac

  _hapticfeedback=$("$SETTINGS" get system haptic_feedback_enabled 2>/dev/null)
  case "$_hapticfeedback" in
    ""|null)
      r_clear "触覚フィードバックの有効状態 (haptic_feedback_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "触覚フィードバックの有効状態 (haptic_feedback_enabled) = ${_hapticfeedback}（タップ時の振動フィードバックが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _lockscreensounds=$("$SETTINGS" get system lockscreen_sounds_enabled 2>/dev/null)
  case "$_lockscreensounds" in
    ""|null)
      r_clear "ロック画面の音の有効状態 (lockscreen_sounds_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロック画面の音の有効状態 (lockscreen_sounds_enabled) = ${_lockscreensounds}（ロック画面の表示・解除時に音を鳴らすかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _showkeypresses=$("$SETTINGS" get system show_key_presses 2>/dev/null)
  case "$_showkeypresses" in
    ""|null)
      r_clear "キー押下表示の有効状態 (show_key_presses) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キー押下表示の有効状態 (show_key_presses) = ${_showkeypresses}（フォーカス中のウィンドウへ送られたキー押下やその他のイベントを画面に表示するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _pointerspeed=$("$SETTINGS" get system pointer_speed 2>/dev/null)
  case "$_pointerspeed" in
    ""|null)
      r_clear "ポインター速度 (pointer_speed) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ポインター速度 (pointer_speed) = ${_pointerspeed}（ポインターの速度（-7〜+7の整数）が保存されています）" "CAT_DEV"
      ;;
  esac

  _touchpadpointerspeed=$("$SETTINGS" get system touchpad_pointer_speed 2>/dev/null)
  case "$_touchpadpointerspeed" in
    ""|null)
      r_clear "タッチパッドのポインター速度 (touchpad_pointer_speed) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチパッドのポインター速度 (touchpad_pointer_speed) = ${_touchpadpointerspeed}（タッチパッドのポインター速度（-7〜+7の整数）が保存されています）" "CAT_DEV"
      ;;
  esac

  _touchpadnaturalscrolling=$("$SETTINGS" get system touchpad_natural_scrolling 2>/dev/null)
  case "$_touchpadnaturalscrolling" in
    ""|null)
      r_clear "タッチパッドのナチュラルスクロールの有効状態 (touchpad_natural_scrolling) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチパッドのナチュラルスクロールの有効状態 (touchpad_natural_scrolling) = ${_touchpadnaturalscrolling}（タッチパッドのスクロール方向を反転させるかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _touchpadtaptoclick=$("$SETTINGS" get system touchpad_tap_to_click 2>/dev/null)
  case "$_touchpadtaptoclick" in
    ""|null)
      r_clear "タッチパッドのタップでクリック (touchpad_tap_to_click) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチパッドのタップでクリック (touchpad_tap_to_click) = ${_touchpadtaptoclick}（タッチパッドのタップをクリックとして扱うかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _touchpadrightclickzone=$("$SETTINGS" get system touchpad_right_click_zone 2>/dev/null)
  case "$_touchpadrightclickzone" in
    ""|null)
      r_clear "タッチパッドの右クリックゾーン (touchpad_right_click_zone) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチパッドの右クリックゾーン (touchpad_right_click_zone) = ${_touchpadrightclickzone}（タッチパッド右側の押下を右クリックとして扱うかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _locktoappenabled=$("$SETTINGS" get system lock_to_app_enabled 2>/dev/null)
  case "$_locktoappenabled" in
    ""|null)
      r_clear "アプリ固定 (lock_to_app_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アプリ固定 (lock_to_app_enabled) = ${_locktoappenabled}（画面ピン留め／アプリ固定の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _eggmode=$("$SETTINGS" get system egg_mode 2>/dev/null)
  case "$_eggmode" in
    ""|null)
      r_clear "イースターエッグモード (egg_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "イースターエッグモード (egg_mode) = ${_eggmode}（Androidのイースターエッグの状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _fontscale=$("$SETTINGS" get system font_scale 2>/dev/null)
  case "$_fontscale" in
    ""|null)
      r_clear "フォントスケール (font_scale) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "フォントスケール (font_scale) = ${_fontscale}（フォントの拡大率が保存されています）" "CAT_DEV"
      ;;
  esac

  _dateformat=$("$SETTINGS" get system date_format 2>/dev/null)
  case "$_dateformat" in
    ""|null)
      r_clear "日付形式 (date_format) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "日付形式 (date_format) = ${_dateformat}（日付の表示形式が保存されています）" "CAT_DEV"
      ;;
  esac

  _vibratewhenringing=$("$SETTINGS" get system vibrate_when_ringing 2>/dev/null)
  case "$_vibratewhenringing" in
    ""|null)
      r_clear "着信時バイブレーション (vibrate_when_ringing) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "着信時バイブレーション (vibrate_when_ringing) = ${_vibratewhenringing}（着信時のバイブレーション設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _dtmftone=$("$SETTINGS" get system dtmf_tone 2>/dev/null)
  case "$_dtmftone" in
    ""|null)
      r_clear "DTMFトーン (dtmf_tone) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "DTMFトーン (dtmf_tone) = ${_dtmftone}（ダイヤル時のDTMFトーン設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _dimscreen=$("$SETTINGS" get system dim_screen 2>/dev/null)
  case "$_dimscreen" in
    ""|null)
      r_clear "画面の減光 (dim_screen) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面の減光 (dim_screen) = ${_dimscreen}（画面の減光設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _displaycolormode=$("$SETTINGS" get system display_color_mode 2>/dev/null)
  case "$_displaycolormode" in
    ""|null)
      r_clear "ディスプレイの色モード (display_color_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ディスプレイの色モード (display_color_mode) = ${_displaycolormode}（ディスプレイの色モード設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _displaycolormodevendorhint=$("$SETTINGS" get system display_color_mode_vendor_hint 2>/dev/null)
  case "$_displaycolormodevendorhint" in
    ""|null)
      r_clear "ディスプレイの色モードのベンダーヒント (display_color_mode_vendor_hint) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ディスプレイの色モードのベンダーヒント (display_color_mode_vendor_hint) = ${_displaycolormodevendorhint}（復元されたベンダー色モードが新しい端末と互換性があるかを判断するためのヒントの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _hiderotationlock=$("$SETTINGS" get system hide_rotation_lock_toggle_for_accessibility 2>/dev/null)
  case "$_hiderotationlock" in
    ""|null)
      r_clear "ユーザー補助向け画面回転ロックトグルの非表示 (hide_rotation_lock_toggle_for_accessibility) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザー補助向け画面回転ロックトグルの非表示 (hide_rotation_lock_toggle_for_accessibility) = ${_hiderotationlock}（ユーザー補助のために画面回転ロックのトグルを非表示にする設定の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _screenbrightnessfloat=$("$SETTINGS" get system screen_brightness_float 2>/dev/null)
  case "$_screenbrightnessfloat" in
    ""|null)
      r_clear "画面の明るさ（小数値） (screen_brightness_float) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面の明るさ（小数値） (screen_brightness_float) = ${_screenbrightnessfloat}（画面の明るさの小数値が保存されています）" "CAT_DEV"
      ;;
  esac

  _screenautobrightnessadj=$("$SETTINGS" get system screen_auto_brightness_adj 2>/dev/null)
  case "$_screenautobrightnessadj" in
    ""|null)
      r_clear "自動明るさ調整 (screen_auto_brightness_adj) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動明るさ調整 (screen_auto_brightness_adj) = ${_screenautobrightnessadj}（自動明るさ調整の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _cameraflashnotification=$("$SETTINGS" get system camera_flash_notification 2>/dev/null)
  case "$_cameraflashnotification" in
    ""|null)
      r_clear "カメラフラッシュ通知 (camera_flash_notification) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "カメラフラッシュ通知 (camera_flash_notification) = ${_cameraflashnotification}（カメラフラッシュ通知の設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _screenflashnotification=$("$SETTINGS" get system screen_flash_notification 2>/dev/null)
  case "$_screenflashnotification" in
    ""|null)
      r_clear "画面フラッシュ通知 (screen_flash_notification) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面フラッシュ通知 (screen_flash_notification) = ${_screenflashnotification}（画面フラッシュ通知の設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _screenflashcolor=$("$SETTINGS" get system screen_flash_notification_color_global 2>/dev/null)
  case "$_screenflashcolor" in
    ""|null)
      r_clear "画面フラッシュ通知の色 (screen_flash_notification_color_global) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面フラッシュ通知の色 (screen_flash_notification_color_global) = ${_screenflashcolor}（画面フラッシュ通知の色を32ビットカラー値で表した設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _windoworientationlog=$("$SETTINGS" get system window_orientation_listener_log 2>/dev/null)
  case "$_windoworientationlog" in
    ""|null)
      r_clear "ウィンドウ向きリスナーのログ (window_orientation_listener_log) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウィンドウ向きリスナーのログ (window_orientation_listener_log) = ${_windoworientationlog}（ウィンドウの向きリスナーの生の向きデータのログ記録設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _weara11ygesture=$("$SETTINGS" get system wear_accessibility_gesture_enabled 2>/dev/null)
  case "$_weara11ygesture" in
    ""|null)
      r_clear "Wearユーザー補助ジェスチャー (wear_accessibility_gesture_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wearユーザー補助ジェスチャー (wear_accessibility_gesture_enabled) = ${_weara11ygesture}（Wear向けにユーザー補助を切り替えるトリプルプレスジェスチャーの有効設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearoobe=$("$SETTINGS" get system wear_accessibility_gesture_enabled_during_oobe 2>/dev/null)
  case "$_wearoobe" in
    ""|null)
      r_clear "Wearユーザー補助ジェスチャーのOOBE中設定 (wear_accessibility_gesture_enabled_during_oobe) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wearユーザー補助ジェスチャーのOOBE中設定 (wear_accessibility_gesture_enabled_during_oobe) = ${_wearoobe}（初期設定（OOBE）中にユーザー補助を切り替えるトリプルプレスジェスチャーが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _communaltrusted=$("$SETTINGS" get secure communal_mode_trusted_networks 2>/dev/null)
  case "$_communaltrusted" in
    ""|null)
      r_clear "コミューナルモードの信頼済みネットワーク (communal_mode_trusted_networks) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "コミューナルモードの信頼済みネットワーク (communal_mode_trusted_networks) = ${_communaltrusted}（接続時にコミューナルモードを安全に有効化できるWi-FiネットワークのSSID一覧が保存されています）" "CAT_DEV"
      ;;
  esac

  _hdmicecdeny=$("$SETTINGS" get secure hdmi_cec_set_menu_language_denylist 2>/dev/null)
  case "$_hdmicecdeny" in
    ""|null)
      r_clear "HDMI CECメニュー言語の拒否リスト (hdmi_cec_set_menu_language_denylist) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "HDMI CECメニュー言語の拒否リスト (hdmi_cec_set_menu_language_denylist) = ${_hdmicecdeny}（CECのメニュー言語設定確認ダイアログで拒否されたシステム言語のリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _recoverysteps=$("$SETTINGS" get global min_duration_between_recovery_steps 2>/dev/null)
  case "$_recoverysteps" in
    ""|null)
      r_clear "データ復旧試行の最小間隔 (min_duration_between_recovery_steps) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "データ復旧試行の最小間隔 (min_duration_between_recovery_steps) = ${_recoverysteps}（モバイルデータの復旧試行の間隔の下限ミリ秒が保存されています）" "CAT_DEV"
      ;;
  esac

  _emerglast=$("$SETTINGS" get secure emergency_gesture_ui_last_started_millis 2>/dev/null)
  case "$_emerglast" in
    ""|null)
      r_clear "緊急ジェスチャーUIの最終起動時刻 (emergency_gesture_ui_last_started_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "緊急ジェスチャーUIの最終起動時刻 (emergency_gesture_ui_last_started_millis) = ${_emerglast}（緊急ジェスチャーUIが最後に起動した時刻ミリ秒が保存されています）" "CAT_DEV"
      ;;
  esac

  _aufaceerr=$("$SETTINGS" get secure active_unlock_on_face_errors 2>/dev/null)
  case "$_aufaceerr" in
    ""|null)
      r_clear "アクティブアンロックの顔認証エラーコード (active_unlock_on_face_errors) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アクティブアンロックの顔認証エラーコード (active_unlock_on_face_errors) = ${_aufaceerr}（生体認証失敗として扱う顔認証エラーコードのパイプ区切りリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _aufaceacq=$("$SETTINGS" get secure active_unlock_on_face_acquire_info 2>/dev/null)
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

  _auunlockintent=$("$SETTINGS" get secure active_unlock_on_unlock_intent_when_biometric_enrolled 2>/dev/null)
  case "$_auunlockintent" in
    ""|null)
      r_clear "アクティブアンロックのアンロックインテント対象生体認証種別 (active_unlock_on_unlock_intent_when_biometric_enrolled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アクティブアンロックのアンロックインテント対象生体認証種別 (active_unlock_on_unlock_intent_when_biometric_enrolled) = ${_auunlockintent}（単独で登録された場合にアンロックインテントでアクティブアンロックを要求する生体認証種別のパイプ区切りリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _auwakeups=$("$SETTINGS" get secure active_unlock_wakeups_considered_unlock_intents 2>/dev/null)
  case "$_auwakeups" in
    ""|null)
      r_clear "アクティブアンロックのアンロックインテント扱いウェイク理由 (active_unlock_wakeups_considered_unlock_intents) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アクティブアンロックのアンロックインテント扱いウェイク理由 (active_unlock_wakeups_considered_unlock_intents) = ${_auwakeups}（アンロックインテントとして扱うウェイクアップ理由のパイプ区切りリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _audismiss=$("$SETTINGS" get secure active_unlock_wakeups_to_force_dismiss_keyguard 2>/dev/null)
  case "$_audismiss" in
    ""|null)
      r_clear "アクティブアンロックのキーガード強制解除ウェイク理由 (active_unlock_wakeups_to_force_dismiss_keyguard) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アクティブアンロックのキーガード強制解除ウェイク理由 (active_unlock_wakeups_to_force_dismiss_keyguard) = ${_audismiss}（アクティブアンロック成功時にキーガードを強制解除するウェイクアップ理由のパイプ区切りリストが保存されています）" "CAT_DEV"
      ;;
  esac

  _afclasssize=$("$SETTINGS" get secure autofill_user_data_max_field_classification_size 2>/dev/null)
  case "$_afclasssize" in
    ""|null)
      r_clear "自動入力ユーザーデータのフィールド分類ID最大数 (autofill_user_data_max_field_classification_size) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力ユーザーデータのフィールド分類ID最大数 (autofill_user_data_max_field_classification_size) = ${_afclasssize}（自動入力のユーザーデータが返すフィールド分類IDの最大数が保存されています）" "CAT_DEV"
      ;;
  esac

  _dissecwin=$("$SETTINGS" get secure disable_secure_windows 2>/dev/null)
  case "$_dissecwin" in
    ""|null)
      r_clear "セキュアウィンドウの無効化 (disable_secure_windows) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "セキュアウィンドウの無効化 (disable_secure_windows) = ${_dissecwin}（セキュアウィンドウを無効化する設定が保存されています。デバッグ可能ビルドでのみ有効で、FLAG_SECURE付きウィンドウの内容がスクリーンショットや録画に写るようになります）" "CAT_DEV"
      ;;
  esac

  _psautolock=$("$SETTINGS" get secure private_space_auto_lock 2>/dev/null)
  case "$_psautolock" in
    ""|null)
      r_clear "プライベートスペースの自動ロック (private_space_auto_lock) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プライベートスペースの自動ロック (private_space_auto_lock) = ${_psautolock}（プライベートスペースの自動ロック方式＝0:端末ロック時／1:無操作時／2:端末再起動後 が保存されています）" "CAT_DEV"
      ;;
  esac

  _keyreptimeout=$("$SETTINGS" get secure key_repeat_timeout 2>/dev/null)
  case "$_keyreptimeout" in
    ""|null)
      r_clear "キーリピート開始までの時間 (key_repeat_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キーリピート開始までの時間 (key_repeat_timeout) = ${_keyreptimeout}（物理キーボードのキーを長押ししてからリピート入力が始まるまでの時間ミリ秒が保存されています）" "CAT_DEV"
      ;;
  esac

  _keyrepdelay=$("$SETTINGS" get secure key_repeat_delay 2>/dev/null)
  case "$_keyrepdelay" in
    ""|null)
      r_clear "キーリピート間隔 (key_repeat_delay) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キーリピート間隔 (key_repeat_delay) = ${_keyrepdelay}（物理キーボードのキーリピート（長押し中の連続入力）の間隔ミリ秒が保存されています）" "CAT_DEV"
      ;;
  esac

  _styluspointer=$("$SETTINGS" get secure stylus_pointer_icon_enabled 2>/dev/null)
  case "$_styluspointer" in
    ""|null)
      r_clear "スタイラスポインターアイコン (stylus_pointer_icon_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "スタイラスポインターアイコン (stylus_pointer_icon_enabled) = ${_styluspointer}（スタイラスのポインターアイコン表示の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _chargeoptmode=$("$SETTINGS" get secure charge_optimization_mode 2>/dev/null)
  case "$_chargeoptmode" in
    ""|null)
      r_clear "充電最適化モード (charge_optimization_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "充電最適化モード (charge_optimization_mode) = ${_chargeoptmode}（適用される充電最適化モード（0〜10、0は最適化なし）が保存されています）" "CAT_DEV"
      ;;
  esac

  _screenresmode=$("$SETTINGS" get secure screen_resolution_mode 2>/dev/null)
  case "$_screenresmode" in
    ""|null)
      r_clear "画面解像度モード (screen_resolution_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "画面解像度モード (screen_resolution_mode) = ${_screenresmode}（ユーザーが選択した画面解像度モードのバックアップ値が保存されています）" "CAT_DEV"
      ;;
  esac

  _camextfallback=$("$SETTINGS" get secure camera_extensions_fallback 2>/dev/null)
  case "$_camextfallback" in
    ""|null)
      r_clear "カメラ拡張機能のソフトウェアフォールバック (camera_extensions_fallback) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "カメラ拡張機能のソフトウェアフォールバック (camera_extensions_fallback) = ${_camextfallback}（カメラ拡張機能のソフトウェアフォールバックの有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _hideprivatespace=$("$SETTINGS" get secure hide_privatespace_entry_point 2>/dev/null)
  case "$_hideprivatespace" in
    ""|null)
      r_clear "プライベートスペースのエントリーポイント非表示 (hide_privatespace_entry_point) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プライベートスペースのエントリーポイント非表示 (hide_privatespace_entry_point) = ${_hideprivatespace}（すべてのアプリ一覧でプライベートスペースのエントリーポイントを隠すかどうかの設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _glanceablehub=$("$SETTINGS" get secure glanceable_hub_enabled 2>/dev/null)
  case "$_glanceablehub" in
    ""|null)
      r_clear "グランサブルハブ (glanceable_hub_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グランサブルハブ (glanceable_hub_enabled) = ${_glanceablehub}（グランサブルハブの有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _hubmodetutorial=$("$SETTINGS" get secure hub_mode_tutorial_state 2>/dev/null)
  case "$_hubmodetutorial" in
    ""|null)
      r_clear "ハブモードチュートリアルの状態 (hub_mode_tutorial_state) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ハブモードチュートリアルの状態 (hub_mode_tutorial_state) = ${_hubmodetutorial}（ハブモードチュートリアルの進行状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _contextualsearchpkg=$("$SETTINGS" get secure contextual_search_package 2>/dev/null)
  case "$_contextualsearchpkg" in
    ""|null)
      r_clear "コンテクスチュアル検索パッケージ (contextual_search_package) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "コンテクスチュアル検索パッケージ (contextual_search_package) = ${_contextualsearchpkg}（コンテクスチュアル検索プロバイダのパッケージ名が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumedialogtimeout=$("$SETTINGS" get secure volume_dialog_dismiss_timeout 2>/dev/null)
  case "$_volumedialogtimeout" in
    ""|null)
      r_clear "音量ダイアログの消去タイムアウト (volume_dialog_dismiss_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "音量ダイアログの消去タイムアウト (volume_dialog_dismiss_timeout) = ${_volumedialogtimeout}（音量ダイアログが自動で消えるまでの時間が保存されています）" "CAT_DEV"
      ;;
  esac

  _navmoderestore=$("$SETTINGS" get secure navigation_mode_restore 2>/dev/null)
  case "$_navmoderestore" in
    ""|null)
      r_clear "ナビゲーションモードの復元値 (navigation_mode_restore) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ナビゲーションモードの復元値 (navigation_mode_restore) = ${_navmoderestore}（復元用のナビゲーションモード値が保存されています）" "CAT_DEV"
      ;;
  esac

  _btlebroadcastname=$("$SETTINGS" get secure bluetooth_le_broadcast_name 2>/dev/null)
  case "$_btlebroadcastname" in
    ""|null)
      r_clear "Bluetooth LEブロードキャスト名 (bluetooth_le_broadcast_name) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth LEブロードキャスト名 (bluetooth_le_broadcast_name) = ${_btlebroadcastname}（Bluetooth LEブロードキャストの名前が保存されています）" "CAT_DEV"
      ;;
  esac

  _defaultnotetaskprofile=$("$SETTINGS" get secure default_note_task_profile 2>/dev/null)
  case "$_defaultnotetaskprofile" in
    ""|null)
      r_clear "ノートタスクの既定プロファイル (default_note_task_profile) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ノートタスクの既定プロファイル (default_note_task_profile) = ${_defaultnotetaskprofile}（ノートタスクボタン用ショートカットの既定ユーザープロファイルが保存されています）" "CAT_DEV"
      ;;
  esac

  _powerbuttonshortpress=$("$SETTINGS" get secure power_button_short_press 2>/dev/null)
  case "$_powerbuttonshortpress" in
    ""|null)
      r_clear "電源ボタン短押し動作の上書き (power_button_short_press) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源ボタン短押し動作の上書き (power_button_short_press) = ${_powerbuttonshortpress}（電源ボタンの短押し動作の上書き値が保存されています）" "CAT_DEV"
      ;;
  esac

  _powerbuttondoublepress=$("$SETTINGS" get secure power_button_double_press 2>/dev/null)
  case "$_powerbuttondoublepress" in
    ""|null)
      r_clear "電源ボタン二度押し動作の上書き (power_button_double_press) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源ボタン二度押し動作の上書き (power_button_double_press) = ${_powerbuttondoublepress}（電源ボタンの二度押し動作の上書き値が保存されています）" "CAT_DEV"
      ;;
  esac

  _defaultdeviceinputmethod=$("$SETTINGS" get secure default_device_input_method 2>/dev/null)
  case "$_defaultdeviceinputmethod" in
    ""|null)
      r_clear "仮想デバイス用デフォルト入力メソッド (default_device_input_method) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "仮想デバイス用デフォルト入力メソッド (default_device_input_method) = ${_defaultdeviceinputmethod}（仮想デバイス固有のデフォルト入力メソッドが一時保存されています）" "CAT_DEV"
      ;;
  esac

  _accessibilityqstargets=$("$SETTINGS" get secure accessibility_qs_targets 2>/dev/null)
  case "$_accessibilityqstargets" in
    ""|null)
      r_clear "クイック設定のアクセシビリティ対象 (accessibility_qs_targets) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "クイック設定のアクセシビリティ対象 (accessibility_qs_targets) = ${_accessibilityqstargets}（クイック設定タイルで切り替えるアクセシビリティ対象が保存されています）" "CAT_DEV"
      ;;
  esac

  _audiosafecsd=$("$SETTINGS" get secure audio_safe_csd_as_a_feature_enabled 2>/dev/null)
  case "$_audiosafecsd" in
    ""|null)
      r_clear "音量安全機能としてのCSD (audio_safe_csd_as_a_feature_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "音量安全機能としてのCSD (audio_safe_csd_as_a_feature_enabled) = ${_audiosafecsd}（音量安全機能としてのCSDの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _emergencythermal=$("$SETTINGS" get secure emergency_thermal_alert_disabled 2>/dev/null)
  case "$_emergencythermal" in
    ""|null)
      r_clear "緊急熱アラートの無効化 (emergency_thermal_alert_disabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "緊急熱アラートの無効化 (emergency_thermal_alert_disabled) = ${_emergencythermal}（緊急熱アラートの無効化の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _gaiaremoval=$("$SETTINGS" get secure allow_primary_gaia_account_removal_for_tests 2>/dev/null)
  case "$_gaiaremoval" in
    ""|null)
      r_clear "プライマリGAIAアカウント削除の許可 (allow_primary_gaia_account_removal_for_tests) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プライマリGAIAアカウント削除の許可 (allow_primary_gaia_account_removal_for_tests) = ${_gaiaremoval}（プライマリGAIAアカウント削除の許可の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _audiodeviceinventory=$("$SETTINGS" get secure audio_device_inventory 2>/dev/null)
  case "$_audiodeviceinventory" in
    ""|null)
      r_clear "オーディオデバイスのインベントリ (audio_device_inventory) は記録されていません" "CAT_DEV"
      ;;
    *)
      r_hit "オーディオデバイスのインベントリ (audio_device_inventory) = ${_audiodeviceinventory}（接続されたオーディオデバイスの内部インベントリが保存されています）" "CAT_DEV"
      ;;
  esac

  _dndsettingsmigrated=$("$SETTINGS" get secure dnd_settings_migrated 2>/dev/null)
  case "$_dndsettingsmigrated" in
    ""|null)
      r_clear "DND既定許可の移行フラグ (dnd_settings_migrated) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "DND既定許可の移行フラグ (dnd_settings_migrated) = ${_dndsettingsmigrated}（サイレントモードの既定許可パッケージが更新済みです）" "CAT_DEV"
      ;;
  esac

  _vtourestoreallowlist=$("$SETTINGS" get secure v_to_u_restore_allowlist 2>/dev/null)
  case "$_vtourestoreallowlist" in
    ""|null)
      r_clear "V→Uダウングレード復元の許可リスト (v_to_u_restore_allowlist) は記録されていません" "CAT_DEV"
      ;;
    *)
      r_hit "V→Uダウングレード復元の許可リスト (v_to_u_restore_allowlist) = ${_vtourestoreallowlist}（ダウングレード復元を支えるシステムコンポーネントの許可リストが保存されています）" "CAT_DEV"
      ;;
  esac

  _vtourestoredenylist=$("$SETTINGS" get secure v_to_u_restore_denylist 2>/dev/null)
  case "$_vtourestoredenylist" in
    ""|null)
      r_clear "V→Uダウングレード復元の拒否リスト (v_to_u_restore_denylist) は記録されていません" "CAT_DEV"
      ;;
    *)
      r_hit "V→Uダウングレード復元の拒否リスト (v_to_u_restore_denylist) = ${_vtourestoredenylist}（ダウングレード復元を支えないシステムコンポーネントの拒否リストが保存されています）" "CAT_DEV"
      ;;
  esac

  _keyboardvibrationenabled=$("$SETTINGS" get system keyboard_vibration_enabled 2>/dev/null)
  case "$_keyboardvibrationenabled" in
    ""|null)
      r_clear "キーボードの振動フィードバック (keyboard_vibration_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キーボードの振動フィードバック (keyboard_vibration_enabled) = ${_keyboardvibrationenabled}（キーボード入力時の振動フィードバックが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _touchpadtapdragging=$("$SETTINGS" get system touchpad_tap_dragging 2>/dev/null)
  case "$_touchpadtapdragging" in
    ""|null)
      r_clear "タッチパッドのタップドラッグ (touchpad_tap_dragging) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タッチパッドのタップドラッグ (touchpad_tap_dragging) = ${_touchpadtapdragging}（タッチパッドのタップドラッグが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _devicefontscale=$("$SETTINGS" get system device_font_scale 2>/dev/null)
  case "$_devicefontscale" in
    ""|null)
      r_clear "デバイス固有のフォントスケール (device_font_scale) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デバイス固有のフォントスケール (device_font_scale) = ${_devicefontscale}（デバイス固有のデフォルトフォント倍率が保存されています）" "CAT_DEV"
      ;;
  esac

  _foldlockbehavior=$("$SETTINGS" get system fold_lock_behavior_setting 2>/dev/null)
  case "$_foldlockbehavior" in
    ""|null)
      r_clear "折りたたみ時のロック動作 (fold_lock_behavior_setting) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "折りたたみ時のロック動作 (fold_lock_behavior_setting) = ${_foldlockbehavior}（折りたたみ端末を折りたたんだ時のロック動作が保存されています）" "CAT_DEV"
      ;;
  esac

  _notificationsound=$("$SETTINGS" get system notification_sound 2>/dev/null)
  case "$_notificationsound" in
    ""|null)
      r_clear "通知音 (notification_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知音 (notification_sound) = ${_notificationsound}（通知音のURIが保存されています）" "CAT_DEV"
      ;;
  esac

  _alarmalert=$("$SETTINGS" get system alarm_alert 2>/dev/null)
  case "$_alarmalert" in
    ""|null)
      r_clear "アラーム音 (alarm_alert) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アラーム音 (alarm_alert) = ${_alarmalert}（アラーム音のURIが保存されています）" "CAT_DEV"
      ;;
  esac

  _ringtone=$("$SETTINGS" get system ringtone 2>/dev/null)
  case "$_ringtone" in
    ""|null)
      r_clear "着信音 (ringtone) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "着信音 (ringtone) = ${_ringtone}（着信音のURIが保存されています）" "CAT_DEV"
      ;;
  esac

  _autoreplace=$("$SETTINGS" get system auto_replace 2>/dev/null)
  case "$_autoreplace" in
    ""|null)
      r_clear "自動置換 (auto_replace) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動置換 (auto_replace) = ${_autoreplace}（テキストエディタの自動置換設定が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumealarm=$("$SETTINGS" get system volume_alarm 2>/dev/null)
  case "$_volumealarm" in
    ""|null)
      r_clear "アラーム音量 (volume_alarm) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アラーム音量 (volume_alarm) = ${_volumealarm}（アラームの音量値が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumenotification=$("$SETTINGS" get system volume_notification 2>/dev/null)
  case "$_volumenotification" in
    ""|null)
      r_clear "通知音量 (volume_notification) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知音量 (volume_notification) = ${_volumenotification}（通知の音量値が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumemusic=$("$SETTINGS" get system volume_music 2>/dev/null)
  case "$_volumemusic" in
    ""|null)
      r_clear "音楽音量 (volume_music) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "音楽音量 (volume_music) = ${_volumemusic}（音楽・メディアの音量値が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumevoice=$("$SETTINGS" get system volume_voice 2>/dev/null)
  case "$_volumevoice" in
    ""|null)
      r_clear "通話音量 (volume_voice) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通話音量 (volume_voice) = ${_volumevoice}（通話の音量値が保存されています）" "CAT_DEV"
      ;;
  esac

  _hearingaid=$("$SETTINGS" get system hearing_aid 2>/dev/null)
  case "$_hearingaid" in
    ""|null)
      r_clear "補聴器 (hearing_aid) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "補聴器 (hearing_aid) = ${_hearingaid}（補聴器の有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _ttymode=$("$SETTINGS" get system tty_mode 2>/dev/null)
  case "$_ttymode" in
    ""|null)
      r_clear "TTYモード (tty_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TTYモード (tty_mode) = ${_ttymode}（TTYモードの設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumering=$("$SETTINGS" get system volume_ring 2>/dev/null)
  case "$_volumering" in
    ""|null)
      r_clear "着信音量 (volume_ring) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "着信音量 (volume_ring) = ${_volumering}（着信音量の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumesystem=$("$SETTINGS" get system volume_system 2>/dev/null)
  case "$_volumesystem" in
    ""|null)
      r_clear "システム音量 (volume_system) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "システム音量 (volume_system) = ${_volumesystem}（システム音量の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _btdiscoverability=$("$SETTINGS" get system bluetooth_discoverability 2>/dev/null)
  case "$_btdiscoverability" in
    ""|null)
      r_clear "Bluetooth発見可能性 (bluetooth_discoverability) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth発見可能性 (bluetooth_discoverability) = ${_btdiscoverability}（他のBluetooth機器からこの端末を発見・接続できるかを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _btdiscoverabilitytimeout=$("$SETTINGS" get system bluetooth_discoverability_timeout 2>/dev/null)
  case "$_btdiscoverabilitytimeout" in
    ""|null)
      r_clear "Bluetooth発見可能性タイムアウト (bluetooth_discoverability_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth発見可能性タイムアウト (bluetooth_discoverability_timeout) = ${_btdiscoverabilitytimeout}（Bluetoothが発見可能な状態を維持する秒数を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumebluetoothsco=$("$SETTINGS" get system volume_bluetooth_sco 2>/dev/null)
  case "$_volumebluetoothsco" in
    ""|null)
      r_clear "Bluetoothヘッドセット音量 (volume_bluetooth_sco) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetoothヘッドセット音量 (volume_bluetooth_sco) = ${_volumebluetoothsco}（Bluetoothヘッドセット音量の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumea11y=$("$SETTINGS" get system volume_a11y 2>/dev/null)
  case "$_volumea11y" in
    ""|null)
      r_clear "ユーザー補助音量 (volume_a11y) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザー補助音量 (volume_a11y) = ${_volumea11y}（ユーザー補助音量の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumeassistant=$("$SETTINGS" get system volume_assistant 2>/dev/null)
  case "$_volumeassistant" in
    ""|null)
      r_clear "アシスタント音量 (volume_assistant) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アシスタント音量 (volume_assistant) = ${_volumeassistant}（アシスタント音量の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _volumemaster=$("$SETTINGS" get system volume_master 2>/dev/null)
  case "$_volumemaster" in
    ""|null)
      r_clear "マスター音量 (volume_master) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マスター音量 (volume_master) = ${_volumemaster}（マスター音量の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _mastermono=$("$SETTINGS" get system master_mono 2>/dev/null)
  case "$_mastermono" in
    ""|null)
      r_clear "マスターモノラル (master_mono) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マスターモノラル (master_mono) = ${_mastermono}（マスターモノラルの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _masterbalance=$("$SETTINGS" get system master_balance 2>/dev/null)
  case "$_masterbalance" in
    ""|null)
      r_clear "マスターバランス (master_balance) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マスターバランス (master_balance) = ${_masterbalance}（マスターバランスの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _endbuttonbehavior=$("$SETTINGS" get system end_button_behavior 2>/dev/null)
  case "$_endbuttonbehavior" in
    ""|null)
      r_clear "終話ボタン動作 (end_button_behavior) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "終話ボタン動作 (end_button_behavior) = ${_endbuttonbehavior}（終話ボタンの動作の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _moderingerstreams=$("$SETTINGS" get system mode_ringer_streams_affected 2>/dev/null)
  case "$_moderingerstreams" in
    ""|null)
      r_clear "着信音モード対象ストリーム (mode_ringer_streams_affected) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "着信音モード対象ストリーム (mode_ringer_streams_affected) = ${_moderingerstreams}（着信音モードの影響を受けるストリームの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _autocaps=$("$SETTINGS" get system auto_caps 2>/dev/null)
  case "$_autocaps" in
    ""|null)
      r_clear "自動大文字化 (auto_caps) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動大文字化 (auto_caps) = ${_autocaps}（テキストエディタの自動大文字化の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _autopunctuate=$("$SETTINGS" get system auto_punctuate 2>/dev/null)
  case "$_autopunctuate" in
    ""|null)
      r_clear "自動句読点 (auto_punctuate) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動句読点 (auto_punctuate) = ${_autopunctuate}（テキストエディタの自動句読点の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _showpassword=$("$SETTINGS" get system show_password 2>/dev/null)
  case "$_showpassword" in
    ""|null)
      r_clear "パスワード表示 (show_password) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "パスワード表示 (show_password) = ${_showpassword}（テキストエディタのパスワード文字表示の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _showwebsuggestions=$("$SETTINGS" get system show_web_suggestions 2>/dev/null)
  case "$_showwebsuggestions" in
    ""|null)
      r_clear "Web候補表示 (show_web_suggestions) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Web候補表示 (show_web_suggestions) = ${_showwebsuggestions}（Web候補表示の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _notificationlightpulse=$("$SETTINGS" get system notification_light_pulse 2>/dev/null)
  case "$_notificationlightpulse" in
    ""|null)
      r_clear "通知ライト点滅 (notification_light_pulse) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知ライト点滅 (notification_light_pulse) = ${_notificationlightpulse}（通知待ち時のLED点滅の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _showbatterypercent=$("$SETTINGS" get system status_bar_show_battery_percent 2>/dev/null)
  case "$_showbatterypercent" in
    ""|null)
      r_clear "電池残量パーセント表示 (status_bar_show_battery_percent) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電池残量パーセント表示 (status_bar_show_battery_percent) = ${_showbatterypercent}（ステータスバーの電池残量パーセント表示の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _vibrateon=$("$SETTINGS" get system vibrate_on 2>/dev/null)
  case "$_vibrateon" in
    ""|null)
      r_clear "バイブレーション設定 (vibrate_on) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バイブレーション設定 (vibrate_on) = ${_vibrateon}（イベント種別ごとのバイブレーション有効状態の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _sipreceivecalls=$("$SETTINGS" get system sip_receive_calls 2>/dev/null)
  case "$_sipreceivecalls" in
    ""|null)
      r_clear "SIP着信受信 (sip_receive_calls) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SIP着信受信 (sip_receive_calls) = ${_sipreceivecalls}（SIP着信を受けるかどうかの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _mutestreamsaffected=$("$SETTINGS" get system mute_streams_affected 2>/dev/null)
  case "$_mutestreamsaffected" in
    ""|null)
      r_clear "ミュート対象ストリーム (mute_streams_affected) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ミュート対象ストリーム (mute_streams_affected) = ${_mutestreamsaffected}（ミュート時に影響を受けるストリーム種別の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _vibrateinputdevices=$("$SETTINGS" get system vibrate_input_devices 2>/dev/null)
  case "$_vibrateinputdevices" in
    ""|null)
      r_clear "入力デバイスへのバイブレーション転送 (vibrate_input_devices) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "入力デバイスへのバイブレーション転送 (vibrate_input_devices) = ${_vibrateinputdevices}（システムバイブレータを入力デバイスへ転送するかどうかの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _dtmftonetype=$("$SETTINGS" get system dtmf_tone_type 2>/dev/null)
  case "$_dtmftonetype" in
    ""|null)
      r_clear "DTMFトーン種別 (dtmf_tone_type) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "DTMFトーン種別 (dtmf_tone_type) = ${_dtmftonetype}（ダイヤル時のDTMFトーン種別の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _notificationsuseringvolume=$("$SETTINGS" get system notifications_use_ring_volume 2>/dev/null)
  case "$_notificationsuseringvolume" in
    ""|null)
      r_clear "通知音量の着信音量連動 (notifications_use_ring_volume) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知音量の着信音量連動 (notifications_use_ring_volume) = ${_notificationsuseringvolume}（通知音量を着信音量に連動させるかどうかの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _systemlocales=$("$SETTINGS" get system system_locales 2>/dev/null)
  case "$_systemlocales" in
    ""|null)
      r_clear "システムロケール (system_locales) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "システムロケール (system_locales) = ${_systemlocales}（システムロケールのシリアライズ値が保存されています）" "CAT_DEV"
      ;;
  esac

  _sipcalloptions=$("$SETTINGS" get system sip_call_options 2>/dev/null)
  case "$_sipcalloptions" in
    ""|null)
      r_clear "SIP通話オプション (sip_call_options) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SIP通話オプション (sip_call_options) = ${_sipcalloptions}（SIP通話の発信方法の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _setupwizardhasrun=$("$SETTINGS" get system setup_wizard_has_run 2>/dev/null)
  case "$_setupwizardhasrun" in
    ""|null)
      r_clear "セットアップウィザード実行済み (setup_wizard_has_run) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "セットアップウィザード実行済み (setup_wizard_has_run) = ${_setupwizardhasrun}（セットアップウィザードの実行有無の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _whentomakewificalls=$("$SETTINGS" get system when_to_make_wifi_calls 2>/dev/null)
  case "$_whentomakewificalls" in
    ""|null)
      r_clear "Wi-Fi通話の利用タイミング (when_to_make_wifi_calls) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi通話の利用タイミング (when_to_make_wifi_calls) = ${_whentomakewificalls}（Wi-Fi通話を使うタイミングの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _advancedsettings=$("$SETTINGS" get system advanced_settings 2>/dev/null)
  case "$_advancedsettings" in
    ""|null)
      r_clear "拡張設定モード (advanced_settings) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "拡張設定モード (advanced_settings) = ${_advancedsettings}（拡張設定モードの有効・無効の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _multiaudiofocusenabled=$("$SETTINGS" get system multi_audio_focus_enabled 2>/dev/null)
  case "$_multiaudiofocusenabled" in
    ""|null)
      r_clear "複数オーディオフォーカス (multi_audio_focus_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "複数オーディオフォーカス (multi_audio_focus_enabled) = ${_multiaudiofocusenabled}（複数の音声再生を同時に扱う設定の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _alarmvibrationintensity=$("$SETTINGS" get system alarm_vibration_intensity 2>/dev/null)
  case "$_alarmvibrationintensity" in
    ""|null)
      r_clear "アラーム振動の強さ (alarm_vibration_intensity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アラーム振動の強さ (alarm_vibration_intensity) = ${_alarmvibrationintensity}（アラーム振動の強さの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _mediavibrationintensity=$("$SETTINGS" get system media_vibration_intensity 2>/dev/null)
  case "$_mediavibrationintensity" in
    ""|null)
      r_clear "メディア振動の強さ (media_vibration_intensity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "メディア振動の強さ (media_vibration_intensity) = ${_mediavibrationintensity}（メディア再生に伴う振動の強さの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _notificationvibrationintensity=$("$SETTINGS" get system notification_vibration_intensity 2>/dev/null)
  case "$_notificationvibrationintensity" in
    ""|null)
      r_clear "通知振動の強さ (notification_vibration_intensity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知振動の強さ (notification_vibration_intensity) = ${_notificationvibrationintensity}（通知振動の強さの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _ringvibrationintensity=$("$SETTINGS" get system ring_vibration_intensity 2>/dev/null)
  case "$_ringvibrationintensity" in
    ""|null)
      r_clear "着信振動の強さ (ring_vibration_intensity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "着信振動の強さ (ring_vibration_intensity) = ${_ringvibrationintensity}（着信振動の強さの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _hapticfeedbackintensity=$("$SETTINGS" get system haptic_feedback_intensity 2>/dev/null)
  case "$_hapticfeedbackintensity" in
    ""|null)
      r_clear "触覚フィードバックの強さ (haptic_feedback_intensity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "触覚フィードバックの強さ (haptic_feedback_intensity) = ${_hapticfeedbackintensity}（触覚フィードバックの強さの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _hardwarehapticfeedbackintensity=$("$SETTINGS" get system hardware_haptic_feedback_intensity 2>/dev/null)
  case "$_hardwarehapticfeedbackintensity" in
    ""|null)
      r_clear "ハードウェア触覚フィードバックの強さ (hardware_haptic_feedback_intensity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ハードウェア触覚フィードバックの強さ (hardware_haptic_feedback_intensity) = ${_hardwarehapticfeedbackintensity}（ハードウェア触覚フィードバックの強さの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _gestureinputvibrationintensity=$("$SETTINGS" get system gesture_input_vibration_intensity 2>/dev/null)
  case "$_gestureinputvibrationintensity" in
    ""|null)
      r_clear "ジェスチャー入力振動の強さ (gesture_input_vibration_intensity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ジェスチャー入力振動の強さ (gesture_input_vibration_intensity) = ${_gestureinputvibrationintensity}（ジェスチャー入力に対する振動の強さの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _lockscreendisabled=$("$SETTINGS" get system lockscreen.disabled 2>/dev/null)
  case "$_lockscreendisabled" in
    ""|null)
      r_clear "ロック画面の無効化 (lockscreen.disabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロック画面の無効化 (lockscreen.disabled) = ${_lockscreendisabled}（ロック画面の無効化の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _localepreferences=$("$SETTINGS" get system locale_preferences 2>/dev/null)
  case "$_localepreferences" in
    ""|null)
      r_clear "ロケール設定 (locale_preferences) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロケール設定 (locale_preferences) = ${_localepreferences}（ロケール設定の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _wifiusestatip=$("$SETTINGS" get system wifi_use_static_ip 2>/dev/null)
  case "$_wifiusestatip" in
    ""|null)
      r_clear "Wi-Fi静的IPの使用 (wifi_use_static_ip) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi静的IPの使用 (wifi_use_static_ip) = ${_wifiusestatip}（Wi-Fi静的IPの使用の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _wifistaticip=$("$SETTINGS" get system wifi_static_ip 2>/dev/null)
  case "$_wifistaticip" in
    ""|null)
      r_clear "Wi-Fi静的IPアドレス (wifi_static_ip) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi静的IPアドレス (wifi_static_ip) = ${_wifistaticip}（Wi-Fi静的IPアドレスの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _wifistaticgateway=$("$SETTINGS" get system wifi_static_gateway 2>/dev/null)
  case "$_wifistaticgateway" in
    ""|null)
      r_clear "Wi-Fi静的ゲートウェイ (wifi_static_gateway) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi静的ゲートウェイ (wifi_static_gateway) = ${_wifistaticgateway}（Wi-Fi静的IP使用時のゲートウェイのIPアドレスの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _wifistaticnetmask=$("$SETTINGS" get system wifi_static_netmask 2>/dev/null)
  case "$_wifistaticnetmask" in
    ""|null)
      r_clear "Wi-Fi静的ネットマスク (wifi_static_netmask) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi静的ネットマスク (wifi_static_netmask) = ${_wifistaticnetmask}（Wi-Fi静的IP使用時のネットマスクの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _wifistaticdns1=$("$SETTINGS" get system wifi_static_dns1 2>/dev/null)
  case "$_wifistaticdns1" in
    ""|null)
      r_clear "Wi-Fi静的DNS1 (wifi_static_dns1) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi静的DNS1 (wifi_static_dns1) = ${_wifistaticdns1}（Wi-Fi静的IP使用時のプライマリDNSサーバーのIPアドレスの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _wifistaticdns2=$("$SETTINGS" get system wifi_static_dns2 2>/dev/null)
  case "$_wifistaticdns2" in
    ""|null)
      r_clear "Wi-Fi静的DNS2 (wifi_static_dns2) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi静的DNS2 (wifi_static_dns2) = ${_wifistaticdns2}（Wi-Fi静的IP使用時のセカンダリDNSサーバーのIPアドレスの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _ringcache=$("$SETTINGS" get system ringtone_cache 2>/dev/null)
  case "$_ringcache" in
    ""|null)
      r_clear "着信音キャッシュ (ringtone_cache) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "着信音キャッシュ (ringtone_cache) = ${_ringcache}（着信音キャッシュの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _notifcache=$("$SETTINGS" get system notification_sound_cache 2>/dev/null)
  case "$_notifcache" in
    ""|null)
      r_clear "通知音キャッシュ (notification_sound_cache) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知音キャッシュ (notification_sound_cache) = ${_notifcache}（通知音キャッシュの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _alarmcache=$("$SETTINGS" get system alarm_alert_cache 2>/dev/null)
  case "$_alarmcache" in
    ""|null)
      r_clear "アラーム音キャッシュ (alarm_alert_cache) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アラーム音キャッシュ (alarm_alert_cache) = ${_alarmcache}（アラーム音キャッシュの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _mediabtn=$("$SETTINGS" get system media_button_receiver 2>/dev/null)
  case "$_mediabtn" in
    ""|null)
      r_clear "メディアボタンレシーバー (media_button_receiver) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "メディアボタンレシーバー (media_button_receiver) = ${_mediabtn}（メディアボタンレシーバーの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _vibsilent=$("$SETTINGS" get system vibrate_in_silent 2>/dev/null)
  case "$_vibsilent" in
    ""|null)
      r_clear "サイレント時のバイブレーション (vibrate_in_silent) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "サイレント時のバイブレーション (vibrate_in_silent) = ${_vibsilent}（サイレント時のバイブレーションの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _mediallaunch=$("$SETTINGS" get system auto_launch_media_controls 2>/dev/null)
  case "$_mediallaunch" in
    ""|null)
      r_clear "メディアコントロールの自動起動 (auto_launch_media_controls) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "メディアコントロールの自動起動 (auto_launch_media_controls) = ${_mediallaunch}（メディアコントロールの自動起動の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _cwbt=$("$SETTINGS" get system cw_bt_settings_pref 2>/dev/null)
  case "$_cwbt" in
    ""|null)
      r_clear "ウェアラブルのBluetooth設定 (cw_bt_settings_pref) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブルのBluetooth設定 (cw_bt_settings_pref) = ${_cwbt}（ウェアラブルのBluetooth設定の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _unreaddot=$("$SETTINGS" get system unread_notification_dot_indicator 2>/dev/null)
  case "$_unreaddot" in
    ""|null)
      r_clear "未読通知ドットインジケーター (unread_notification_dot_indicator) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "未読通知ドットインジケーター (unread_notification_dot_indicator) = ${_unreaddot}（未読通知ドットインジケーターの値が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearttsprewarm=$("$SETTINGS" get system wear_tts_prewarm_enabled 2>/dev/null)
  case "$_wearttsprewarm" in
    ""|null)
      r_clear "WearのTTSプリウォーム (wear_tts_prewarm_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "WearのTTSプリウォーム (wear_tts_prewarm_enabled) = ${_wearttsprewarm}（TTSプリウォームが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _showrotaryinput=$("$SETTINGS" get system show_rotary_input 2>/dev/null)
  case "$_showrotaryinput" in
    ""|null)
      r_clear "ロータリー入力の画面表示 (show_rotary_input) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロータリー入力の画面表示 (show_rotary_input) = ${_showrotaryinput}（ロータリー入力を画面に表示するかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _pointerscale=$("$SETTINGS" get system pointer_scale 2>/dev/null)
  case "$_pointerscale" in
    ""|null)
      r_clear "ポインターのスケール (pointer_scale) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ポインターのスケール (pointer_scale) = ${_pointerscale}（ポインターのサイズの拡大率（float）が保存されています）" "CAT_DEV"
      ;;
  esac

  _pointerfillstyle=$("$SETTINGS" get system pointer_fill_style 2>/dev/null)
  case "$_pointerfillstyle" in
    ""|null)
      r_clear "ポインターの塗りつぶしスタイル (pointer_fill_style) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ポインターの塗りつぶしスタイル (pointer_fill_style) = ${_pointerfillstyle}（ポインターアイコンの塗りつぶしスタイルが保存されています）" "CAT_DEV"
      ;;
  esac

  _notificationcooldownenabled=$("$SETTINGS" get system notification_cooldown_enabled 2>/dev/null)
  case "$_notificationcooldownenabled" in
    ""|null)
      r_clear "通知クールダウンの有効状態 (notification_cooldown_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知クールダウンの有効状態 (notification_cooldown_enabled) = ${_notificationcooldownenabled}（通知の注意効果（音・振動・点滅）のクールダウンタイマーの有効状態（1=有効／0=無効）が保存されています）" "CAT_DEV"
      ;;
  esac

  _notificationcooldownall=$("$SETTINGS" get system notification_cooldown_all 2>/dev/null)
  case "$_notificationcooldownall" in
    ""|null)
      r_clear "通知クールダウンの全通知への適用 (notification_cooldown_all) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知クールダウンの全通知への適用 (notification_cooldown_all) = ${_notificationcooldownall}（通知クールダウンを全通知へ適用するか（1=全通知／0=会話のみ）の状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _notificationcooldownvibrateunlocked=$("$SETTINGS" get system notification_cooldown_vibrate_unlocked 2>/dev/null)
  case "$_notificationcooldownvibrateunlocked" in
    ""|null)
      r_clear "通知クールダウンの画面ロック解除中は振動のみへの制限 (notification_cooldown_vibrate_unlocked) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知クールダウンの画面ロック解除中は振動のみへの制限 (notification_cooldown_vibrate_unlocked) = ${_notificationcooldownvibrateunlocked}（画面のロック解除中は通知の注意効果を振動のみに制限するか（1=有効／0=無効）の状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _hearingaidnotificationrouting=$("$SETTINGS" get secure hearing_aid_notification_routing 2>/dev/null)
  case "$_hearingaidnotificationrouting" in
    1|2)
      r_hit "補聴器への通知音ルーティング (hearing_aid_notification_routing) が既定以外に設定されています（通知音を補聴器／端末スピーカーのどちらへ流すかを指定する設定です）" "CAT_DEV"
      ;;
    *)
      r_clear "補聴器への通知音ルーティング (hearing_aid_notification_routing) は既定値（0）です" "CAT_DEV"
      ;;
  esac

  _evendimmeractivated=$("$SETTINGS" get secure even_dimmer_activated 2>/dev/null)
  case "$_evendimmeractivated" in
    1)
      r_hit "Even Dimmer（さらに暗く）の有効状態 (even_dimmer_activated) = 1（有効です。明るさスライダーをディスプレイの通常の下限よりさらに下げられる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "Even Dimmer（さらに暗く）の有効状態 (even_dimmer_activated) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Even Dimmer（さらに暗く）の有効状態 (even_dimmer_activated): 値が取得できませんでした"
      ;;
  esac

  _evendimmerminnits=$("$SETTINGS" get secure even_dimmer_min_nits 2>/dev/null)
  case "$_evendimmerminnits" in
    ""|null)
      r_clear "Even Dimmer（さらに暗く）の最低輝度 (even_dimmer_min_nits) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Even Dimmer（さらに暗く）の最低輝度 (even_dimmer_min_nits) = ${_evendimmerminnits}（画面の明るさをどこまで下げられるか（ニト単位）の下限が保存されています）" "CAT_DEV"
      ;;
  esac

  _daltsat=$("$SETTINGS" get secure accessibility_display_daltonizer_saturation_level 2>/dev/null)
  case "$_daltsat" in
    ""|null)
      r_clear "色覚補正の彩度レベル (accessibility_display_daltonizer_saturation_level) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "色覚補正の彩度レベル (accessibility_display_daltonizer_saturation_level) = ${_daltsat}（色覚補正の彩度レベル（0〜10、0は補正なし相当）が保存されています）" "CAT_DEV"
      ;;
  esac

  _pinchzoom=$("$SETTINGS" get secure accessibility_pinch_to_zoom_anywhere_enabled 2>/dev/null)
  case "$_pinchzoom" in
    1)
      r_hit "どこでもピンチで拡大の有効状態 (accessibility_pinch_to_zoom_anywhere_enabled) = 1（有効です。ウィンドウのどこでもピンチ操作で拡大できる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "どこでもピンチで拡大の有効状態 (accessibility_pinch_to_zoom_anywhere_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "どこでもピンチで拡大の有効状態 (accessibility_pinch_to_zoom_anywhere_enabled): 値が取得できませんでした"
      ;;
  esac

  _ctxscreento=$("$SETTINGS" get secure contextual_screen_timeout_enabled 2>/dev/null)
  case "$_ctxscreento" in
    1)
      r_hit "コンテキスト画面タイムアウトの有効状態 (contextual_screen_timeout_enabled) = 1（有効です。状況に応じた画面タイムアウトが有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "コンテキスト画面タイムアウトの有効状態 (contextual_screen_timeout_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "コンテキスト画面タイムアウトの有効状態 (contextual_screen_timeout_enabled): 値が取得できませんでした"
      ;;
  esac

  _magedgehaptic=$("$SETTINGS" get secure accessibility_display_magnification_edge_haptic_enabled 2>/dev/null)
  case "$_magedgehaptic" in
    1)
      r_hit "画面拡大の端到達ハプティクスの有効状態 (accessibility_display_magnification_edge_haptic_enabled) = 1（有効です。画面拡大中に画面の端へ到達した時に触覚フィードバックが返る状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "画面拡大の端到達ハプティクスの有効状態 (accessibility_display_magnification_edge_haptic_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "画面拡大の端到達ハプティクスの有効状態 (accessibility_display_magnification_edge_haptic_enabled): 値が取得できませんでした"
      ;;
  esac

  _wearpoweranomaly=$("$SETTINGS" get global wear_power_anomaly_service_enabled 2>/dev/null)
  case "$_wearpoweranomaly" in
    1)
      r_hit "Wear電源異常サービスの有効状態 (wear_power_anomaly_service_enabled) = 1（有効です。Wearの電源異常サービスが有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wear電源異常サービスの有効状態 (wear_power_anomaly_service_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wear電源異常サービスの有効状態 (wear_power_anomaly_service_enabled): 値が取得できませんでした"
      ;;
  esac

  _wristautolock=$("$SETTINGS" get global wear_wrist_detection_auto_locking_enabled 2>/dev/null)
  case "$_wristautolock" in
    1)
      r_hit "手首検出による自動ロックの有効状態 (wear_wrist_detection_auto_locking_enabled) = 1（有効です。手首から外れたことを検出して自動ロックする状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "手首検出による自動ロックの有効状態 (wear_wrist_detection_auto_locking_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "手首検出による自動ロックの有効状態 (wear_wrist_detection_auto_locking_enabled): 値が取得できませんでした"
      ;;
  esac

  _consistentnotifblocking=$("$SETTINGS" get global consistent_notification_blocking_enabled 2>/dev/null)
  case "$_consistentnotifblocking" in
    1)
      r_hit "一貫した通知ブロック体験の有効状態 (consistent_notification_blocking_enabled) = 1（有効です。通知ブロックの一貫した体験が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "一貫した通知ブロック体験の有効状態 (consistent_notification_blocking_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "一貫した通知ブロック体験の有効状態 (consistent_notification_blocking_enabled): 値が取得できませんでした"
      ;;
  esac

  _watchfacehold=$("$SETTINGS" get global gesture_touch_and_hold_watchface_enabled 2>/dev/null)
  case "$_watchfacehold" in
    1)
      r_hit "ウォッチフェイス編集のタッチ長押しの有効状態 (gesture_touch_and_hold_watchface_enabled) = 1（有効です。タッチ長押しでウォッチフェイスを編集できる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "ウォッチフェイス編集のタッチ長押しの有効状態 (gesture_touch_and_hold_watchface_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "ウォッチフェイス編集のタッチ長押しの有効状態 (gesture_touch_and_hold_watchface_enabled): 値が取得できませんでした"
      ;;
  esac

  _alsbrightness=$("$SETTINGS" get system screen_brightness_for_als 2>/dev/null)
  case "$_alsbrightness" in
    ""|null)
      r_clear "自動モード時の画面の明るさ (screen_brightness_for_als) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動モード時の画面の明るさ (screen_brightness_for_als) = ${_alsbrightness}（自動モード時の画面バックライトの明るさ種別が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearlauncheruimode=$("$SETTINGS" get global wear_launcher_ui_mode 2>/dev/null)
  case "$_wearlauncheruimode" in
    ""|null)
      r_clear "ウェアラブル端末のランチャーUIモード (wear_launcher_ui_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウェアラブル端末のランチャーUIモード (wear_launcher_ui_mode) = ${_wearlauncheruimode}（ウェアラブル端末のランチャーUIモードが保存されています）" "CAT_DEV"
      ;;
  esac

  _batterysavermode=$("$SETTINGS" get global battery_saver_mode 2>/dev/null)
  case "$_batterysavermode" in
    ""|null)
      r_clear "バッテリーセーバーモード (battery_saver_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バッテリーセーバーモード (battery_saver_mode) = ${_batterysavermode}（バッテリーセーバーモードの種別が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearchargingsounds=$("$SETTINGS" get global wear_charging_sounds_enabled 2>/dev/null)
  case "$_wearchargingsounds" in
    ""|null)
      r_clear "充電サウンドの有効状態 (wear_charging_sounds_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "充電サウンドの有効状態 (wear_charging_sounds_enabled) = ${_wearchargingsounds}（充電サウンドの有効状態が保存されています）" "CAT_DEV"
      ;;
  esac

  _disabledprint=$("$SETTINGS" get secure disabled_print_services 2>/dev/null)
  case "$_disabledprint" in
    ""|null)
      r_clear "無効化された印刷サービス (disabled_print_services) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "無効化された印刷サービス (disabled_print_services) = ${_disabledprint}（無効化された印刷サービスの一覧が保存されています）" "CAT_DEV"
      ;;
  esac

  _tvhidden=$("$SETTINGS" get secure tv_input_hidden_inputs 2>/dev/null)
  case "$_tvhidden" in
    ""|null)
      r_clear "非表示のTV入力 (tv_input_hidden_inputs) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "非表示のTV入力 (tv_input_hidden_inputs) = ${_tvhidden}（現在非表示にされているTV入力のID一覧が保存されています）" "CAT_DEV"
      ;;
  esac

  _tvlabels=$("$SETTINGS" get secure tv_input_custom_labels 2>/dev/null)
  case "$_tvlabels" in
    ""|null)
      r_clear "TV入力のカスタムラベル (tv_input_custom_labels) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TV入力のカスタムラベル (tv_input_custom_labels) = ${_tvlabels}（TV入力IDとカスタム名のペア一覧が保存されています）" "CAT_DEV"
      ;;
  esac

  _fpskgwin=$("$SETTINGS" get secure fingerprint_side_fps_kg_power_window 2>/dev/null)
  case "$_fpskgwin" in
    ""|null)
      r_clear "側面指紋のキガード電源ウィンドウ (fingerprint_side_fps_kg_power_window) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "側面指紋のキガード電源ウィンドウ (fingerprint_side_fps_kg_power_window) = ${_fpskgwin}（側面指紋センサーで認証成功後にキガードへ送るまで電源ボタンを待つ時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _fpsbpwin=$("$SETTINGS" get secure fingerprint_side_fps_bp_power_window 2>/dev/null)
  case "$_fpsbpwin" in
    ""|null)
      r_clear "側面指紋の生体認証プロンプト電源ウィンドウ (fingerprint_side_fps_bp_power_window) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "側面指紋の生体認証プロンプト電源ウィンドウ (fingerprint_side_fps_bp_power_window) = ${_fpsbpwin}（側面指紋センサーで認証成功後に生体認証プロンプトへ送るまで電源ボタンを待つ時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _fpsenrollwin=$("$SETTINGS" get secure fingerprint_side_fps_enroll_tap_window 2>/dev/null)
  case "$_fpsenrollwin" in
    ""|null)
      r_clear "側面指紋の登録タップウィンドウ (fingerprint_side_fps_enroll_tap_window) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "側面指紋の登録タップウィンドウ (fingerprint_side_fps_enroll_tap_window) = ${_fpsenrollwin}（側面指紋センサーの登録中に指のタップが電源ダイアログを閉じるまで電源ボタンを待つ時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _fpsauthdown=$("$SETTINGS" get secure fingerprint_side_fps_auth_downtime 2>/dev/null)
  case "$_fpsauthdown" in
    ""|null)
      r_clear "側面指紋の認証ダウンタイム (fingerprint_side_fps_auth_downtime) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "側面指紋の認証ダウンタイム (fingerprint_side_fps_auth_downtime) = ${_fpsauthdown}（側面指紋センサーで電源イベント後に後続の認証を無視する時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchnumprom=$("$SETTINGS" get secure search_num_promoted_sources 2>/dev/null)
  case "$_srchnumprom" in
    ""|null)
      r_clear "グローバル検索のプロモート対象ソース数 (search_num_promoted_sources) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のプロモート対象ソース数 (search_num_promoted_sources) = ${_srchnumprom}（グローバル検索で優先表示されるソースの数が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchmaxdisp=$("$SETTINGS" get secure search_max_results_to_display 2>/dev/null)
  case "$_srchmaxdisp" in
    ""|null)
      r_clear "グローバル検索の最大表示結果数 (search_max_results_to_display) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索の最大表示結果数 (search_max_results_to_display) = ${_srchmaxdisp}（グローバル検索が返す候補の最大数が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchmaxsrc=$("$SETTINGS" get secure search_max_results_per_source 2>/dev/null)
  case "$_srchmaxsrc" in
    ""|null)
      r_clear "グローバル検索のソース別最大結果数 (search_max_results_per_source) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のソース別最大結果数 (search_max_results_per_source) = ${_srchmaxsrc}（グローバル検索が各非Web検索ソースへ要求する候補の最大数が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchweblimit=$("$SETTINGS" get secure search_web_results_override_limit 2>/dev/null)
  case "$_srchweblimit" in
    ""|null)
      r_clear "グローバル検索のWeb検索結果上書き上限数 (search_web_results_override_limit) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のWeb検索結果上書き上限数 (search_web_results_override_limit) = ${_srchweblimit}（グローバル検索がWeb検索ソースへ要求する候補数が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchpromodl=$("$SETTINGS" get secure search_promoted_source_deadline_millis 2>/dev/null)
  case "$_srchpromodl" in
    ""|null)
      r_clear "グローバル検索のプロモートソース応答待機期限 (search_promoted_source_deadline_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のプロモートソース応答待機期限 (search_promoted_source_deadline_millis) = ${_srchpromodl}（グローバル検索がプロモートソースからの候補を待ってから他の全ソースへ進むまでの時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchtimeout=$("$SETTINGS" get secure search_source_timeout_millis 2>/dev/null)
  case "$_srchtimeout" in
    ""|null)
      r_clear "グローバル検索の検索候補クエリ中止タイムアウト (search_source_timeout_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索の検索候補クエリ中止タイムアウト (search_source_timeout_millis) = ${_srchtimeout}（グローバル検索が検索候補クエリを中止するまでの時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchprefill=$("$SETTINGS" get secure search_prefill_millis 2>/dev/null)
  case "$_srchprefill" in
    ""|null)
      r_clear "グローバル検索の前回結果表示の最大時間 (search_prefill_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索の前回結果表示の最大時間 (search_prefill_millis) = ${_srchprefill}（グローバル検索が新しいクエリを受け取った後に前回の結果を表示する最大時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchmaxstatage=$("$SETTINGS" get secure search_max_stat_age_millis 2>/dev/null)
  case "$_srchmaxstatage" in
    ""|null)
      r_clear "グローバル検索のショートカット用ログデータの最大保持期間 (search_max_stat_age_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のショートカット用ログデータの最大保持期間 (search_max_stat_age_millis) = ${_srchmaxstatage}（グローバル検索のショートカットに使うログデータの最大経過時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchmaxsrcevage=$("$SETTINGS" get secure search_max_source_event_age_millis 2>/dev/null)
  case "$_srchmaxsrcevage" in
    ""|null)
      r_clear "グローバル検索のソースランキング用ログデータの最大保持期間 (search_max_source_event_age_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のソースランキング用ログデータの最大保持期間 (search_max_source_event_age_millis) = ${_srchmaxsrcevage}（グローバル検索のソースランキングに使うログデータの最大経過時間（ミリ秒）が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchminimpr=$("$SETTINGS" get secure search_min_impressions_for_source_ranking 2>/dev/null)
  case "$_srchminimpr" in
    ""|null)
      r_clear "グローバル検索のソースランキングに必要な最小表示回数 (search_min_impressions_for_source_ranking) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のソースランキングに必要な最小表示回数 (search_min_impressions_for_source_ranking) = ${_srchminimpr}（グローバル検索でソースをランキングするために必要な最小表示回数が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchminclicks=$("$SETTINGS" get secure search_min_clicks_for_source_ranking 2>/dev/null)
  case "$_srchminclicks" in
    ""|null)
      r_clear "グローバル検索のソースランキングに必要な最小クリック数 (search_min_clicks_for_source_ranking) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のソースランキングに必要な最小クリック数 (search_min_clicks_for_source_ranking) = ${_srchminclicks}（グローバル検索でソースをランキングするために必要な最小クリック数が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchmaxshortcuts=$("$SETTINGS" get secure search_max_shortcuts_returned 2>/dev/null)
  case "$_srchmaxshortcuts" in
    ""|null)
      r_clear "グローバル検索で表示するショートカットの最大数 (search_max_shortcuts_returned) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索で表示するショートカットの最大数 (search_max_shortcuts_returned) = ${_srchmaxshortcuts}（グローバル検索が表示するショートカットの最大数が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchquerycorepool=$("$SETTINGS" get secure search_query_thread_core_pool_size 2>/dev/null)
  case "$_srchquerycorepool" in
    ""|null)
      r_clear "グローバル検索の候補クエリ用スレッドプールのコアサイズ (search_query_thread_core_pool_size) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索の候補クエリ用スレッドプールのコアサイズ (search_query_thread_core_pool_size) = ${_srchquerycorepool}（グローバル検索の候補クエリ用スレッドプールのコアサイズが保存されています）" "CAT_DEV"
      ;;
  esac

  _srchquerymaxpool=$("$SETTINGS" get secure search_query_thread_max_pool_size 2>/dev/null)
  case "$_srchquerymaxpool" in
    ""|null)
      r_clear "グローバル検索の候補クエリ用スレッドプールの最大サイズ (search_query_thread_max_pool_size) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索の候補クエリ用スレッドプールの最大サイズ (search_query_thread_max_pool_size) = ${_srchquerymaxpool}（グローバル検索の候補クエリ用スレッドプールの最大サイズが保存されています）" "CAT_DEV"
      ;;
  esac

  _srchshortcutcorepool=$("$SETTINGS" get secure search_shortcut_refresh_core_pool_size 2>/dev/null)
  case "$_srchshortcutcorepool" in
    ""|null)
      r_clear "グローバル検索のショートカット更新用スレッドプールのコアサイズ (search_shortcut_refresh_core_pool_size) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のショートカット更新用スレッドプールのコアサイズ (search_shortcut_refresh_core_pool_size) = ${_srchshortcutcorepool}（グローバル検索のショートカット更新用スレッドプールのコアサイズが保存されています）" "CAT_DEV"
      ;;
  esac

  _srchshortcutmaxpool=$("$SETTINGS" get secure search_shortcut_refresh_max_pool_size 2>/dev/null)
  case "$_srchshortcutmaxpool" in
    ""|null)
      r_clear "グローバル検索のショートカット更新用スレッドプールの最大サイズ (search_shortcut_refresh_max_pool_size) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のショートカット更新用スレッドプールの最大サイズ (search_shortcut_refresh_max_pool_size) = ${_srchshortcutmaxpool}（グローバル検索のショートカット更新用スレッドプールの最大サイズが保存されています）" "CAT_DEV"
      ;;
  esac

  _srchkeepalive=$("$SETTINGS" get secure search_thread_keepalive_seconds 2>/dev/null)
  case "$_srchkeepalive" in
    ""|null)
      r_clear "グローバル検索のスレッドプールの余剰スレッド保持時間 (search_thread_keepalive_seconds) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のスレッドプールの余剰スレッド保持時間 (search_thread_keepalive_seconds) = ${_srchkeepalive}（グローバル検索のスレッドプールの余剰スレッド保持時間が保存されています）" "CAT_DEV"
      ;;
  esac

  _srchpersrclimit=$("$SETTINGS" get secure search_per_source_concurrent_query_limit 2>/dev/null)
  case "$_srchpersrclimit" in
    ""|null)
      r_clear "グローバル検索のソース別同時候補クエリ上限 (search_per_source_concurrent_query_limit) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバル検索のソース別同時候補クエリ上限 (search_per_source_concurrent_query_limit) = ${_srchpersrclimit}（グローバル検索のソース別同時候補クエリ上限が保存されています）" "CAT_DEV"
      ;;
  esac

  _lastsetupshown=$("$SETTINGS" get secure last_setup_shown 2>/dev/null)
  case "$_lastsetupshown" in
    ""|null)
      r_clear "セットアップウィザードの最終表示バージョン (last_setup_shown) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "セットアップウィザードの最終表示バージョン (last_setup_shown) = ${_lastsetupshown}（セットアップウィザードが最後に表示されたバージョンが保存されています）" "CAT_DEV"
      ;;
  esac

  _srchglobalact=$("$SETTINGS" get secure search_global_search_activity 2>/dev/null)
  case "$_srchglobalact" in
    ""|null)
      r_clear "ユーザーが選択したグローバル検索プロバイダ (search_global_search_activity) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザーが選択したグローバル検索プロバイダ (search_global_search_activity) = ${_srchglobalact}（ユーザーが選択したグローバル検索プロバイダが保存されています）" "CAT_DEV"
      ;;
  esac

  _flashavail=$("$SETTINGS" get secure flashlight_available 2>/dev/null)
  case "$_flashavail" in
    1)
      r_hit "懐中電灯の利用可否 (flashlight_available) = 1（利用可能です。カメラのトーチモードである懐中電灯が利用できる状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "懐中電灯の利用可否 (flashlight_available) = 0（利用できません）" "CAT_DEV"
      ;;
    *)
      r_unknown "懐中電灯の利用可否 (flashlight_available): 値が取得できませんでした"
      ;;
  esac

  _emerguishow=$("$SETTINGS" get secure emergency_gesture_ui_showing 2>/dev/null)
  case "$_emerguishow" in
    1)
      r_hit "緊急ジェスチャーUIの表示状態 (emergency_gesture_ui_showing) = 1（表示中です。緊急ジェスチャーのUIが現在表示されている状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "緊急ジェスチャーUIの表示状態 (emergency_gesture_ui_showing) = 0（表示されていません）" "CAT_DEV"
      ;;
    *)
      r_unknown "緊急ジェスチャーUIの表示状態 (emergency_gesture_ui_showing): 値が取得できませんでした"
      ;;
  esac

  _locmode=$("$SETTINGS" get secure location_mode 2>/dev/null)
  case "$_locmode" in
    1|2|3)
      r_hit "位置情報モード (location_mode) = ${_locmode}（有効です。位置情報がオンのモードです）" "CAT_DEV"
      ;;
    0)
      r_clear "位置情報モード (location_mode) = 0（オフです）" "CAT_DEV"
      ;;
    *)
      r_unknown "位置情報モード (location_mode): 値が取得できませんでした"
      ;;
  esac

  _loccoarse=$("$SETTINGS" get secure locationCoarseAccuracy 2>/dev/null)
  case "$_loccoarse" in
    ""|null)
      r_clear "位置情報の粗い精度 (locationCoarseAccuracy) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "位置情報の粗い精度 (locationCoarseAccuracy) = ${_loccoarse}（粗い位置情報権限向けに丸める精度（メートル）の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _locsysops=$("$SETTINGS" get secure locationShowSystemOps 2>/dev/null)
  case "$_locsysops" in
    ""|null)
      r_clear "システムの位置情報アクセス表示 (locationShowSystemOps) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "システムの位置情報アクセス表示 (locationShowSystemOps) = ${_locsysops}（システムの位置情報アクセスを表示する設定の値が保存されています）" "CAT_DEV"
      ;;
  esac

  _cachequota=$("$SETTINGS" get global enable_cache_quota_calculation 2>/dev/null)
  case "$_cachequota" in
    ""|null)
      r_clear "キャッシュクォータ計算 (enable_cache_quota_calculation) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャッシュクォータ計算 (enable_cache_quota_calculation) = ${_cachequota}（キャッシュクォータ計算タスクの有効／無効を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _delhelper=$("$SETTINGS" get global enable_deletion_helper_no_threshold_toggle 2>/dev/null)
  case "$_delhelper" in
    ""|null)
      r_clear "削除ヘルパーのしきい値なしトグル (enable_deletion_helper_no_threshold_toggle) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "削除ヘルパーのしきい値なしトグル (enable_deletion_helper_no_threshold_toggle) = ${_delhelper}（削除ヘルパーのしきい値なしトグルの利用可否を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _nrnsa=$("$SETTINGS" get global nr_nsa_tracking_screen_off_mode 2>/dev/null)
  case "$_nrnsa" in
    ""|null)
      r_clear "NR NSA画面オフ時トラッキングモード (nr_nsa_tracking_screen_off_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "NR NSA画面オフ時トラッキングモード (nr_nsa_tracking_screen_off_mode) = ${_nrnsa}（画面オフ時の5G NSAトラッキング表示モードを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _sqlitewal=$("$SETTINGS" get global sqlite_compatibility_wal_flags 2>/dev/null)
  case "$_sqlitewal" in
    ""|null)
      r_clear "SQLite互換WALフラグ (sqlite_compatibility_wal_flags) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SQLite互換WALフラグ (sqlite_compatibility_wal_flags) = ${_sqlitewal}（SQLite互換WALモード関連フラグを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _btsnoop=$("$SETTINGS" get global bluetooth_btsnoop_default_mode 2>/dev/null)
  case "$_btsnoop" in
    ""|null)
      r_clear "Bluetoothスヌープログ既定モード (bluetooth_btsnoop_default_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetoothスヌープログ既定モード (bluetooth_btsnoop_default_mode) = ${_btsnoop}（Bluetoothスヌープログの既定モードを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _radiobug=$("$SETTINGS" get global enable_radio_bug_detection 2>/dev/null)
  case "$_radiobug" in
    ""|null)
      r_clear "無線バグ検出の有効化 (enable_radio_bug_detection) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "無線バグ検出の有効化 (enable_radio_bug_detection) = ${_radiobug}（無線バグ検出の有効／無効を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _radiobugwakelockth=$("$SETTINGS" get global radio_bug_wakelock_timeout_count_threshold 2>/dev/null)
  case "$_radiobugwakelockth" in
    ""|null)
      r_clear "無線バグ検出のRILウェイクロックタイムアウト回数しきい値 (radio_bug_wakelock_timeout_count_threshold) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "無線バグ検出のRILウェイクロックタイムアウト回数しきい値 (radio_bug_wakelock_timeout_count_threshold) = ${_radiobugwakelockth}（無線バグ検出のRILウェイクロックタイムアウト回数のしきい値が保存されています）" "CAT_DEV"
      ;;
  esac

  _radiobugsyserrth=$("$SETTINGS" get global radio_bug_system_error_count_threshold 2>/dev/null)
  case "$_radiobugsyserrth" in
    ""|null)
      r_clear "無線バグ検出のRILシステムエラー回数しきい値 (radio_bug_system_error_count_threshold) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "無線バグ検出のRILシステムエラー回数しきい値 (radio_bug_system_error_count_threshold) = ${_radiobugsyserrth}（無線バグ検出のRILシステムエラー回数のしきい値が保存されています）" "CAT_DEV"
      ;;
  esac

  _backgestureleft=$("$SETTINGS" get secure back_gesture_inset_scale_left 2>/dev/null)
  case "$_backgestureleft" in
    ""|null)
      r_clear "戻るジェスチャーの左側インセット倍率 (back_gesture_inset_scale_left) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "戻るジェスチャーの左側インセット倍率 (back_gesture_inset_scale_left) = ${_backgestureleft}（画面左端の戻るジェスチャー判定範囲の倍率を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _backgestureright=$("$SETTINGS" get secure back_gesture_inset_scale_right 2>/dev/null)
  case "$_backgestureright" in
    ""|null)
      r_clear "戻るジェスチャーの右側インセット倍率 (back_gesture_inset_scale_right) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "戻るジェスチャーの右側インセット倍率 (back_gesture_inset_scale_right) = ${_backgestureright}（画面右端の戻るジェスチャー判定範囲の倍率を示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _densityforced=$("$SETTINGS" get secure display_density_forced 2>/dev/null)
  case "$_densityforced" in
    ""|null)
      r_clear "強制ディスプレイ密度 (display_density_forced) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "強制ディスプレイ密度 (display_density_forced) = ${_densityforced}（ディスプレイ密度が実密度と異なる値に強制設定されています）" "CAT_DEV"
      ;;
  esac

  _awareallowed=$("$SETTINGS" get global aware_allowed 2>/dev/null)
  case "$_awareallowed" in
    1)
      r_hit "Awareの許可 (aware_allowed) = 1（許可されています。Aware機能が許可された設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "Awareの許可 (aware_allowed) = 0（許可されていません）" "CAT_DEV"
      ;;
    *)
      r_unknown "Awareの許可 (aware_allowed): 値が取得できませんでした"
      ;;
  esac

  _enabletare=$("$SETTINGS" get global enable_tare 2>/dev/null)
  case "$_enabletare" in
    1|2)
      r_hit "TAREの有効状態 (enable_tare) = ${_enabletare}（有効です。TARE（リソース経済ポリシー）が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "TAREの有効状態 (enable_tare) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "TAREの有効状態 (enable_tare): 値が取得できませんでした"
      ;;
  esac

  _appstandby=$("$SETTINGS" get global app_standby_enabled 2>/dev/null)
  case "$_appstandby" in
    1)
      r_hit "アプリスタンバイ (app_standby_enabled) = 1（有効です。使用頻度の低いアプリを制限する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アプリスタンバイ (app_standby_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アプリスタンバイ (app_standby_enabled): 値が取得できませんでした"
      ;;
  esac

  _adaptbatt=$("$SETTINGS" get global adaptive_battery_management_enabled 2>/dev/null)
  case "$_adaptbatt" in
    1)
      r_hit "アダプティブバッテリー (adaptive_battery_management_enabled) = 1（有効です。バッテリー管理を自動で最適化する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アダプティブバッテリー (adaptive_battery_management_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アダプティブバッテリー (adaptive_battery_management_enabled): 値が取得できませんでした"
      ;;
  esac

  _appautorestrict=$("$SETTINGS" get global app_auto_restriction_enabled 2>/dev/null)
  case "$_appautorestrict" in
    1)
      r_hit "アプリの自動制限 (app_auto_restriction_enabled) = 1（有効です。問題のある動作をしたアプリを自動で制限する設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "アプリの自動制限 (app_auto_restriction_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "アプリの自動制限 (app_auto_restriction_enabled): 値が取得できませんでした"
      ;;
  esac

  _forcedstandby=$("$SETTINGS" get global forced_app_standby_for_small_battery_enabled 2>/dev/null)
  case "$_forcedstandby" in
    1)
      r_hit "小容量バッテリー向け強制アプリスタンバイ (forced_app_standby_for_small_battery_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "小容量バッテリー向け強制アプリスタンバイ (forced_app_standby_for_small_battery_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "小容量バッテリー向け強制アプリスタンバイ (forced_app_standby_for_small_battery_enabled): 値が取得できませんでした"
      ;;
  esac

  _absentradios=$("$SETTINGS" get global user_absent_radios_off_for_small_battery_enabled 2>/dev/null)
  case "$_absentradios" in
    1)
      r_hit "小容量バッテリー向け不在時無線オフ (user_absent_radios_off_for_small_battery_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "小容量バッテリー向け不在時無線オフ (user_absent_radios_off_for_small_battery_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "小容量バッテリー向け不在時無線オフ (user_absent_radios_off_for_small_battery_enabled): 値が取得できませんでした"
      ;;
  esac

  _absenttouch=$("$SETTINGS" get global user_absent_touch_off_for_small_battery_enabled 2>/dev/null)
  case "$_absenttouch" in
    1)
      r_hit "小容量バッテリー向け不在時タッチオフ (user_absent_touch_off_for_small_battery_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "小容量バッテリー向け不在時タッチオフ (user_absent_touch_off_for_small_battery_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "小容量バッテリー向け不在時タッチオフ (user_absent_touch_off_for_small_battery_enabled): 値が取得できませんでした"
      ;;
  esac

  _contactmetasync=$("$SETTINGS" get global contact_metadata_sync_enabled 2>/dev/null)
  case "$_contactmetasync" in
    1)
      r_hit "連絡先メタデータ同期 (contact_metadata_sync_enabled) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "連絡先メタデータ同期 (contact_metadata_sync_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "連絡先メタデータ同期 (contact_metadata_sync_enabled): 値が取得できませんでした"
      ;;
  esac

  _wifilockdown=$("$SETTINGS" get global wifi_device_owner_configs_lockdown 2>/dev/null)
  case "$_wifilockdown" in
    1)
      r_hit "デバイスオーナーのWi-Fi設定ロックダウン (wifi_device_owner_configs_lockdown) = 1（有効です）" "CAT_DEV"
      ;;
    0)
      r_clear "デバイスオーナーのWi-Fi設定ロックダウン (wifi_device_owner_configs_lockdown) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "デバイスオーナーのWi-Fi設定ロックダウン (wifi_device_owner_configs_lockdown): 値が取得できませんでした"
      ;;
  esac

  _smsmaxcount=$("$SETTINGS" get global sms_outgoing_check_max_count 2>/dev/null)
  case "$_smsmaxcount" in
    ""|null)
      r_clear "SMS送信チェックの最大件数 (sms_outgoing_check_max_count) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SMS送信チェックの最大件数 (sms_outgoing_check_max_count) = ${_smsmaxcount}（SMS送信チェックの対象となる最大件数が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _smsinterval=$("$SETTINGS" get global sms_outgoing_check_interval_ms 2>/dev/null)
  case "$_smsinterval" in
    ""|null)
      r_clear "SMS送信チェックの間隔 (sms_outgoing_check_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SMS送信チェックの間隔 (sms_outgoing_check_interval_ms) = ${_smsinterval}（SMS送信チェックの間隔（ミリ秒）が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _smsshortconfirm=$("$SETTINGS" get global sms_short_code_confirmation 2>/dev/null)
  case "$_smsshortconfirm" in
    ""|null)
      r_clear "SMSショートコード確認 (sms_short_code_confirmation) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SMSショートコード確認 (sms_short_code_confirmation) = ${_smsshortconfirm}（プレミアムSMS等のショートコード送信時の確認動作が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _smsshortrule=$("$SETTINGS" get global sms_short_code_rule 2>/dev/null)
  case "$_smsshortrule" in
    ""|null)
      r_clear "SMSショートコード判定ルール (sms_short_code_rule) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SMSショートコード判定ルール (sms_short_code_rule) = ${_smsshortrule}（プレミアムSMSコードの判定に使う国判定ルールが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _defaultdns=$("$SETTINGS" get global default_dns_server 2>/dev/null)
  case "$_defaultdns" in
    ""|null)
      r_clear "デフォルトDNSサーバー (default_dns_server) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デフォルトDNSサーバー (default_dns_server) = ${_defaultdns}（候補がない場合に使うデフォルトのDNSサーバーが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _datastallrecovery=$("$SETTINGS" get global data_stall_recovery_on_bad_network 2>/dev/null)
  case "$_datastallrecovery" in
    ""|null)
      r_clear "不良ネットワーク時のデータ回復 (data_stall_recovery_on_bad_network) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "不良ネットワーク時のデータ回復 (data_stall_recovery_on_bad_network) = ${_datastallrecovery}（不良ネットワークが報告された時にセルラーデータの回復を試みるかどうかが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _inetdebounceup=$("$SETTINGS" get global inet_condition_debounce_up_delay 2>/dev/null)
  case "$_inetdebounceup" in
    ""|null)
      r_clear "完全接続への遷移後の接続イベント消費時間 (inet_condition_debounce_up_delay) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "完全接続への遷移後の接続イベント消費時間 (inet_condition_debounce_up_delay) = ${_inetdebounceup}（完全接続へ遷移した後に接続イベントを消費する時間（ミリ秒）が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _inetdebouncedown=$("$SETTINGS" get global inet_condition_debounce_down_delay 2>/dev/null)
  case "$_inetdebouncedown" in
    ""|null)
      r_clear "部分接続への遷移後の接続イベント消費時間 (inet_condition_debounce_down_delay) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "部分接続への遷移後の接続イベント消費時間 (inet_condition_debounce_down_delay) = ${_inetdebouncedown}（部分接続へ遷移した後に接続イベントを消費する時間（ミリ秒）が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _apndbcontent=$("$SETTINGS" get global apn_db_content_url 2>/dev/null)
  case "$_apndbcontent" in
    ""|null)
      r_clear "APNデータベース更新コンテンツURL (apn_db_content_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "APNデータベース更新コンテンツURL (apn_db_content_url) = ${_apndbcontent}（APNデータベースの更新コンテンツを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _apndbmetadata=$("$SETTINGS" get global apn_db_metadata_url 2>/dev/null)
  case "$_apndbmetadata" in
    ""|null)
      r_clear "APNデータベース更新メタデータURL (apn_db_metadata_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "APNデータベース更新メタデータURL (apn_db_metadata_url) = ${_apndbmetadata}（APNデータベースの更新メタデータを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _intentfwcontent=$("$SETTINGS" get global intent_firewall_content_url 2>/dev/null)
  case "$_intentfwcontent" in
    ""|null)
      r_clear "Intent Firewall更新コンテンツURL (intent_firewall_content_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Intent Firewall更新コンテンツURL (intent_firewall_content_url) = ${_intentfwcontent}（Intent Firewallの更新コンテンツを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _intentfwmetadata=$("$SETTINGS" get global intent_firewall_metadata_url 2>/dev/null)
  case "$_intentfwmetadata" in
    ""|null)
      r_clear "Intent Firewall更新メタデータURL (intent_firewall_metadata_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Intent Firewall更新メタデータURL (intent_firewall_metadata_url) = ${_intentfwmetadata}（Intent Firewallの更新メタデータを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _selinuxstatus=$("$SETTINGS" get global selinux_status 2>/dev/null)
  case "$_selinuxstatus" in
    ""|null)
      r_clear "SELinux強制状態 (selinux_status) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SELinux強制状態 (selinux_status) = ${_selinuxstatus}（SELinuxの強制状態が明示的に記録されています。1=enforcing／0=permissive）" "CAT_DEV"
      ;;
  esac

  _userdisabledhdrformats=$("$SETTINGS" get global user_disabled_hdr_formats 2>/dev/null)
  case "$_userdisabledhdrformats" in
    ""|null)
      r_clear "ユーザーが無効化したHDRフォーマット (user_disabled_hdr_formats) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザーが無効化したHDRフォーマット (user_disabled_hdr_formats) = ${_userdisabledhdrformats}（ユーザーが無効化したHDRフォーマットの一覧が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _policycontrol=$("$SETTINGS" get global policy_control 2>/dev/null)
  case "$_policycontrol" in
    ""|null)
      r_clear "ウィンドウポリシー制御 (policy_control) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ウィンドウポリシー制御 (policy_control) = ${_policycontrol}（ウィンドウポリシーの実行時上書きが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _areuserdisabledhdrformatsallowed=$("$SETTINGS" get global are_user_disabled_hdr_formats_allowed 2>/dev/null)
  case "$_areuserdisabledhdrformatsallowed" in
    ""|null)
      r_clear "ユーザーが無効化したHDRフォーマットの許可 (are_user_disabled_hdr_formats_allowed) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザーが無効化したHDRフォーマットの許可 (are_user_disabled_hdr_formats_allowed) = ${_areuserdisabledhdrformatsallowed}（ユーザーが無効化したHDRフォーマットをアプリへ報告するかの設定が明示的に記録されています。1=無効化したフォーマットも報告／0=報告しない）" "CAT_DEV"
      ;;
  esac

  _userprefresheight=$("$SETTINGS" get global user_preferred_resolution_height 2>/dev/null)
  case "$_userprefresheight" in
    ""|null)
      r_clear "ユーザーが優先する解像度の高さ (user_preferred_resolution_height) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザーが優先する解像度の高さ (user_preferred_resolution_height) = ${_userprefresheight}（ユーザーが優先する解像度の高さが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _userprefreswidth=$("$SETTINGS" get global user_preferred_resolution_width 2>/dev/null)
  case "$_userprefreswidth" in
    ""|null)
      r_clear "ユーザーが優先する解像度の幅 (user_preferred_resolution_width) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザーが優先する解像度の幅 (user_preferred_resolution_width) = ${_userprefreswidth}（ユーザーが優先する解像度の幅が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _safevoldstate=$("$SETTINGS" get global audio_safe_volume_state 2>/dev/null)
  case "$_safevoldstate" in
    ""|null)
      r_clear "安全音量の状態 (audio_safe_volume_state) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "安全音量の状態 (audio_safe_volume_state) = ${_safevoldstate}（安全なヘッドホン音量管理の状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _safecsd=$("$SETTINGS" get global audio_safe_csd_current_value 2>/dev/null)
  case "$_safecsd" in
    ""|null)
      r_clear "安全聴取の現在CSD値 (audio_safe_csd_current_value) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "安全聴取の現在CSD値 (audio_safe_csd_current_value) = ${_safecsd}（音響曝露量（CSD）の現在値が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _safecsdnext=$("$SETTINGS" get global audio_safe_csd_next_warning 2>/dev/null)
  case "$_safecsdnext" in
    ""|null)
      r_clear "安全聴取の次回CSD警告 (audio_safe_csd_next_warning) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "安全聴取の次回CSD警告 (audio_safe_csd_next_warning) = ${_safecsdnext}（次回の音響曝露量（CSD）警告の閾値が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _safecsddose=$("$SETTINGS" get global audio_safe_csd_dose_records 2>/dev/null)
  case "$_safecsddose" in
    ""|null)
      r_clear "安全聴取のCSD線量記録 (audio_safe_csd_dose_records) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "安全聴取のCSD線量記録 (audio_safe_csd_dose_records) = ${_safecsddose}（音響曝露量（CSD）の線量記録が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _loccheckint=$("$SETTINGS" get global location_access_check_interval_millis 2>/dev/null)
  case "$_loccheckint" in
    ""|null)
      r_clear "位置情報アクセス確認の間隔 (location_access_check_interval_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "位置情報アクセス確認の間隔 (location_access_check_interval_millis) = ${_loccheckint}（位置情報アクセス確認の間隔（ミリ秒）が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _loccheckdelay=$("$SETTINGS" get global location_access_check_delay_millis 2>/dev/null)
  case "$_loccheckdelay" in
    ""|null)
      r_clear "位置情報アクセス確認の遅延 (location_access_check_delay_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "位置情報アクセス確認の遅延 (location_access_check_delay_millis) = ${_loccheckdelay}（位置情報アクセス確認の遅延（ミリ秒）が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _appintegto=$("$SETTINGS" get global app_integrity_verification_timeout 2>/dev/null)
  case "$_appintegto" in
    ""|null)
      r_clear "アプリ整合性検証のタイムアウト (app_integrity_verification_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アプリ整合性検証のタイムアウト (app_integrity_verification_timeout) = ${_appintegto}（アプリ整合性検証のタイムアウトが明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _verifyruleprov=$("$SETTINGS" get global verify_integrity_for_rule_provider 2>/dev/null)
  case "$_verifyruleprov" in
    ""|null)
      r_clear "ルールプロバイダの整合性検証 (verify_integrity_for_rule_provider) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ルールプロバイダの整合性検証 (verify_integrity_for_rule_provider) = ${_verifyruleprov}（ルールプロバイダ経由のインストールに対する整合性検証の実施可否が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _devprovdata=$("$SETTINGS" get global device_provisioning_mobile_data 2>/dev/null)
  case "$_devprovdata" in
    ""|null)
      r_clear "デバイスプロビジョニング時のモバイルデータ (device_provisioning_mobile_data) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デバイスプロビジョニング時のモバイルデータ (device_provisioning_mobile_data) = ${_devprovdata}（デバイスのプロビジョニング中にモバイルデータを許可するかどうかが明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _qsmedia=$("$SETTINGS" get global qs_media_controls 2>/dev/null)
  case "$_qsmedia" in
    ""|null)
      r_clear "クイック設定のメディア表示 (qs_media_controls) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "クイック設定のメディア表示 (qs_media_controls) = ${_qsmedia}（クイック設定にメディアコントロールを表示するかどうかが明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _anomcfg=$("$SETTINGS" get global anomaly_config 2>/dev/null)
  case "$_anomcfg" in
    ""|null)
      r_clear "異常検出設定 (anomaly_config) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "異常検出設定 (anomaly_config) = ${_anomcfg}（異常検出の設定が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _anomver=$("$SETTINGS" get global anomaly_config_version 2>/dev/null)
  case "$_anomver" in
    ""|null)
      r_clear "異常検出設定のバージョン (anomaly_config_version) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "異常検出設定のバージョン (anomaly_config_version) = ${_anomver}（異常検出設定のバージョンが明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _amconst=$("$SETTINGS" get global activity_manager_constants 2>/dev/null)
  case "$_amconst" in
    ""|null)
      r_clear "アクティビティマネージャ定数 (activity_manager_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アクティビティマネージャ定数 (activity_manager_constants) = ${_amconst}（アクティビティマネージャの定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _appopsconst=$("$SETTINGS" get global app_ops_constants 2>/dev/null)
  case "$_appopsconst" in
    ""|null)
      r_clear "アプリ操作定数 (app_ops_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アプリ操作定数 (app_ops_constants) = ${_appopsconst}（アプリ操作（AppOps）の定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _pmconst=$("$SETTINGS" get global power_manager_constants 2>/dev/null)
  case "$_pmconst" in
    ""|null)
      r_clear "電源管理定数 (power_manager_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源管理定数 (power_manager_constants) = ${_pmconst}（電源管理（PowerManager）の定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _scmconst=$("$SETTINGS" get global shortcut_manager_constants 2>/dev/null)
  case "$_scmconst" in
    ""|null)
      r_clear "ショートカット管理定数 (shortcut_manager_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ショートカット管理定数 (shortcut_manager_constants) = ${_scmconst}（ショートカット管理（ShortcutManager）の定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _tcconst=$("$SETTINGS" get global text_classifier_constants 2>/dev/null)
  case "$_tcconst" in
    ""|null)
      r_clear "テキスト分類定数 (text_classifier_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "テキスト分類定数 (text_classifier_constants) = ${_tcconst}（テキスト分類（TextClassifier）の定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _bsconst=$("$SETTINGS" get global battery_stats_constants 2>/dev/null)
  case "$_bsconst" in
    ""|null)
      r_clear "バッテリー統計定数 (battery_stats_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バッテリー統計定数 (battery_stats_constants) = ${_bsconst}（バッテリー統計（BatteryStats）の定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _smconst=$("$SETTINGS" get global sync_manager_constants 2>/dev/null)
  case "$_smconst" in
    ""|null)
      r_clear "同期管理定数 (sync_manager_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "同期管理定数 (sync_manager_constants) = ${_smconst}（同期管理（SyncManager）の定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _bfgconst=$("$SETTINGS" get global bcast_fg_constants 2>/dev/null)
  case "$_bfgconst" in
    ""|null)
      r_clear "フォアグラウンドブロードキャスト定数 (bcast_fg_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "フォアグラウンドブロードキャスト定数 (bcast_fg_constants) = ${_bfgconst}（フォアグラウンドブロードキャストの配信調整定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _bbgconst=$("$SETTINGS" get global bcast_bg_constants 2>/dev/null)
  case "$_bbgconst" in
    ""|null)
      r_clear "バックグラウンドブロードキャスト定数 (bcast_bg_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バックグラウンドブロードキャスト定数 (bcast_bg_constants) = ${_bbgconst}（バックグラウンドブロードキャストの配信調整定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _boffconst=$("$SETTINGS" get global bcast_offload_constants 2>/dev/null)
  case "$_boffconst" in
    ""|null)
      r_clear "オフロードブロードキャスト定数 (bcast_offload_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "オフロードブロードキャスト定数 (bcast_offload_constants) = ${_boffconst}（オフロードブロードキャストの配信調整定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _taream=$("$SETTINGS" get global tare_alarm_manager_constants 2>/dev/null)
  case "$_taream" in
    ""|null)
      r_clear "TAREアラーム管理定数 (tare_alarm_manager_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TAREアラーム管理定数 (tare_alarm_manager_constants) = ${_taream}（TARE（リソース配分）のアラーム管理側の経済係数定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _tarejs=$("$SETTINGS" get global tare_job_scheduler_constants 2>/dev/null)
  case "$_tarejs" in
    ""|null)
      r_clear "TAREジョブスケジューラ定数 (tare_job_scheduler_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TAREジョブスケジューラ定数 (tare_job_scheduler_constants) = ${_tarejs}（TARE（リソース配分）のジョブスケジューラ側の経済係数定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _appbind=$("$SETTINGS" get global app_binding_constants 2>/dev/null)
  case "$_appbind" in
    ""|null)
      r_clear "アプリバインディング定数 (app_binding_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アプリバインディング定数 (app_binding_constants) = ${_appbind}（アプリバインディング（SMS等の既定サービス接続）の定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _anomdet=$("$SETTINGS" get global anomaly_detection_constants 2>/dev/null)
  case "$_anomdet" in
    ""|null)
      r_clear "異常検出定数 (anomaly_detection_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "異常検出定数 (anomaly_detection_constants) = ${_anomdet}（バッテリー異常検出（wakelock／アラーム等）の定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _aod=$("$SETTINGS" get global always_on_display_constants 2>/dev/null)
  case "$_aod" in
    ""|null)
      r_clear "常時表示定数 (always_on_display_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "常時表示定数 (always_on_display_constants) = ${_aod}（常時表示（Always On Display）の定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _devpol=$("$SETTINGS" get global device_policy_constants 2>/dev/null)
  case "$_devpol" in
    ""|null)
      r_clear "デバイスポリシー定数 (device_policy_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デバイスポリシー定数 (device_policy_constants) = ${_devpol}（デバイスポリシー管理（DevicePolicyManager）の定数（key=value形式）が明示的に設定されています）" "CAT_DEV"
      ;;
  esac

  _usepsd=$("$SETTINGS" get global settings_use_psd_api 2>/dev/null)
  case "$_usepsd" in
    ""|null)
      r_clear "設定のPSD API使用 (settings_use_psd_api) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "設定のPSD API使用 (settings_use_psd_api) = ${_usepsd}（設定プロバイダがPSD APIを使うかどうかが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _useextprov=$("$SETTINGS" get global settings_use_external_provider_api 2>/dev/null)
  case "$_useextprov" in
    ""|null)
      r_clear "設定の外部プロバイダAPI使用 (settings_use_external_provider_api) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "設定の外部プロバイダAPI使用 (settings_use_external_provider_api) = ${_useextprov}（設定プロバイダが外部プロバイダAPIを使うかどうかが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _encsurround=$("$SETTINGS" get global encoded_surround_output 2>/dev/null)
  case "$_encsurround" in
    ""|null)
      r_clear "エンコードサラウンド出力 (encoded_surround_output) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "エンコードサラウンド出力 (encoded_surround_output) = ${_encsurround}（エンコードサラウンド出力モードが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _encsurroundfmts=$("$SETTINGS" get global encoded_surround_output_enabled_formats 2>/dev/null)
  case "$_encsurroundfmts" in
    ""|null)
      r_clear "エンコードサラウンド出力の有効フォーマット (encoded_surround_output_enabled_formats) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "エンコードサラウンド出力の有効フォーマット (encoded_surround_output_enabled_formats) = ${_encsurroundfmts}（手動モードで有効なサラウンドフォーマットが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _blockedslices=$("$SETTINGS" get global blocked_slices 2>/dev/null)
  case "$_blockedslices" in
    ""|null)
      r_clear "ブロックされたスライス (blocked_slices) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ブロックされたスライス (blocked_slices) = ${_blockedslices}（表示がブロックされたスライスのリストが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _hdrconversionmode=$("$SETTINGS" get global hdr_conversion_mode 2>/dev/null)
  case "$_hdrconversionmode" in
    ""|null)
      r_clear "HDR変換モード (hdr_conversion_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "HDR変換モード (hdr_conversion_mode) = ${_hdrconversionmode}（HDR変換モードの選択が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _conversationactionscontent=$("$SETTINGS" get global conversation_actions_content_url 2>/dev/null)
  case "$_conversationactionscontent" in
    ""|null)
      r_clear "会話アクション更新コンテンツURL (conversation_actions_content_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "会話アクション更新コンテンツURL (conversation_actions_content_url) = ${_conversationactionscontent}（会話アクションモデルの更新コンテンツを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _conversationactionsmetadata=$("$SETTINGS" get global conversation_actions_metadata_url 2>/dev/null)
  case "$_conversationactionsmetadata" in
    ""|null)
      r_clear "会話アクション更新メタデータURL (conversation_actions_metadata_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "会話アクション更新メタデータURL (conversation_actions_metadata_url) = ${_conversationactionsmetadata}（会話アクションモデルの更新メタデータを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _smartselectioncontent=$("$SETTINGS" get global smart_selection_content_url 2>/dev/null)
  case "$_smartselectioncontent" in
    ""|null)
      r_clear "スマート選択更新コンテンツURL (smart_selection_content_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "スマート選択更新コンテンツURL (smart_selection_content_url) = ${_smartselectioncontent}（スマート選択モデルの更新コンテンツを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _smartselectionmetadata=$("$SETTINGS" get global smart_selection_metadata_url 2>/dev/null)
  case "$_smartselectionmetadata" in
    ""|null)
      r_clear "スマート選択更新メタデータURL (smart_selection_metadata_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "スマート選択更新メタデータURL (smart_selection_metadata_url) = ${_smartselectionmetadata}（スマート選択モデルの更新メタデータを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _langidcontent=$("$SETTINGS" get global lang_id_content_url 2>/dev/null)
  case "$_langidcontent" in
    ""|null)
      r_clear "言語識別更新コンテンツURL (lang_id_content_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "言語識別更新コンテンツURL (lang_id_content_url) = ${_langidcontent}（言語識別モデルの更新コンテンツを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _langidmetadata=$("$SETTINGS" get global lang_id_metadata_url 2>/dev/null)
  case "$_langidmetadata" in
    ""|null)
      r_clear "言語識別更新メタデータURL (lang_id_metadata_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "言語識別更新メタデータURL (lang_id_metadata_url) = ${_langidmetadata}（言語識別モデルの更新メタデータを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _smsshortcontent=$("$SETTINGS" get global sms_short_codes_content_url 2>/dev/null)
  case "$_smsshortcontent" in
    ""|null)
      r_clear "SMS短縮コード更新コンテンツURL (sms_short_codes_content_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SMS短縮コード更新コンテンツURL (sms_short_codes_content_url) = ${_smsshortcontent}（SMS短縮コードの更新コンテンツを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _smsshortmetadata=$("$SETTINGS" get global sms_short_codes_metadata_url 2>/dev/null)
  case "$_smsshortmetadata" in
    ""|null)
      r_clear "SMS短縮コード更新メタデータURL (sms_short_codes_metadata_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SMS短縮コード更新メタデータURL (sms_short_codes_metadata_url) = ${_smsshortmetadata}（SMS短縮コードの更新メタデータを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _selinuxcontent=$("$SETTINGS" get global selinux_content_url 2>/dev/null)
  case "$_selinuxcontent" in
    ""|null)
      r_clear "SELinux更新コンテンツURL (selinux_content_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SELinux更新コンテンツURL (selinux_content_url) = ${_selinuxcontent}（SELinuxの更新コンテンツを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _selinuxmetadata=$("$SETTINGS" get global selinux_metadata_url 2>/dev/null)
  case "$_selinuxmetadata" in
    ""|null)
      r_clear "SELinux更新メタデータURL (selinux_metadata_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "SELinux更新メタデータURL (selinux_metadata_url) = ${_selinuxmetadata}（SELinuxの更新メタデータを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _tzinfocontent=$("$SETTINGS" get global tzinfo_content_url 2>/dev/null)
  case "$_tzinfocontent" in
    ""|null)
      r_clear "タイムゾーン情報更新コンテンツURL (tzinfo_content_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タイムゾーン情報更新コンテンツURL (tzinfo_content_url) = ${_tzinfocontent}（タイムゾーン情報の更新コンテンツを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _tzinfometadata=$("$SETTINGS" get global tzinfo_metadata_url 2>/dev/null)
  case "$_tzinfometadata" in
    ""|null)
      r_clear "タイムゾーン情報更新メタデータURL (tzinfo_metadata_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "タイムゾーン情報更新メタデータURL (tzinfo_metadata_url) = ${_tzinfometadata}（タイムゾーン情報の更新メタデータを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _certpincontent=$("$SETTINGS" get global cert_pin_content_url 2>/dev/null)
  case "$_certpincontent" in
    ""|null)
      r_clear "証明書ピニング更新コンテンツURL (cert_pin_content_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "証明書ピニング更新コンテンツURL (cert_pin_content_url) = ${_certpincontent}（証明書ピニングの更新コンテンツを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _certpinmetadata=$("$SETTINGS" get global cert_pin_metadata_url 2>/dev/null)
  case "$_certpinmetadata" in
    ""|null)
      r_clear "証明書ピニング更新メタデータURL (cert_pin_metadata_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "証明書ピニング更新メタデータURL (cert_pin_metadata_url) = ${_certpinmetadata}（証明書ピニングの更新メタデータを取得するURLが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _dataactmobile=$("$SETTINGS" get global data_activity_timeout_mobile 2>/dev/null)
  case "$_dataactmobile" in
    ""|null)
      r_clear "モバイルデータアクティビティタイムアウト (data_activity_timeout_mobile) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "モバイルデータアクティビティタイムアウト (data_activity_timeout_mobile) = ${_dataactmobile}（モバイルデータのアクティビティを追跡するタイムアウト（ミリ秒）が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _dataactwifi=$("$SETTINGS" get global data_activity_timeout_wifi 2>/dev/null)
  case "$_dataactwifi" in
    ""|null)
      r_clear "Wi-Fiデータアクティビティタイムアウト (data_activity_timeout_wifi) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiデータアクティビティタイムアウト (data_activity_timeout_wifi) = ${_dataactwifi}（Wi-Fiデータのアクティビティを追跡するタイムアウト（ミリ秒）が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _pdppoll=$("$SETTINGS" get global pdp_watchdog_poll_interval_ms 2>/dev/null)
  case "$_pdppoll" in
    ""|null)
      r_clear "PDPウォッチドッグのポーリング間隔 (pdp_watchdog_poll_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "PDPウォッチドッグのポーリング間隔 (pdp_watchdog_poll_interval_ms) = ${_pdppoll}（画面オン時にモバイルデータ接続の問題を検出するためパケット数をチェックする間隔（ミリ秒）が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _pdplongpoll=$("$SETTINGS" get global pdp_watchdog_long_poll_interval_ms 2>/dev/null)
  case "$_pdplongpoll" in
    ""|null)
      r_clear "PDPウォッチドッグの長時間ポーリング間隔 (pdp_watchdog_long_poll_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "PDPウォッチドッグの長時間ポーリング間隔 (pdp_watchdog_long_poll_interval_ms) = ${_pdplongpoll}（画面オフ時にモバイルデータ接続の問題を検出するためパケット数をチェックする間隔（ミリ秒）が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _pdperrorpoll=$("$SETTINGS" get global pdp_watchdog_error_poll_interval_ms 2>/dev/null)
  case "$_pdperrorpoll" in
    ""|null)
      r_clear "PDPウォッチドッグのエラーポーリング間隔 (pdp_watchdog_error_poll_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "PDPウォッチドッグのエラーポーリング間隔 (pdp_watchdog_error_poll_interval_ms) = ${_pdperrorpoll}（トリガーパケット数に到達した後にモバイルデータ接続のパケット数をチェックする間隔（ミリ秒）が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _pdptrigger=$("$SETTINGS" get global pdp_watchdog_trigger_packet_count 2>/dev/null)
  case "$_pdptrigger" in
    ""|null)
      r_clear "PDPウォッチドッグのトリガーパケット数 (pdp_watchdog_trigger_packet_count) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "PDPウォッチドッグのトリガーパケット数 (pdp_watchdog_trigger_packet_count) = ${_pdptrigger}（受信パケットなしに送信されたパケット数で、エラーカウントダウンを開始するしきい値が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _pdperrorcount=$("$SETTINGS" get global pdp_watchdog_error_poll_count 2>/dev/null)
  case "$_pdperrorcount" in
    ""|null)
      r_clear "PDPウォッチドッグのエラーポーリング回数 (pdp_watchdog_error_poll_count) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "PDPウォッチドッグのエラーポーリング回数 (pdp_watchdog_error_poll_count) = ${_pdperrorcount}（エラー状態でポーリングする回数が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _pdpmaxresetfail=$("$SETTINGS" get global pdp_watchdog_max_pdp_reset_fail_count 2>/dev/null)
  case "$_pdpmaxresetfail" in
    ""|null)
      r_clear "PDPウォッチドッグの最大PDPリセット失敗回数 (pdp_watchdog_max_pdp_reset_fail_count) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "PDPウォッチドッグの最大PDPリセット失敗回数 (pdp_watchdog_max_pdp_reset_fail_count) = ${_pdpmaxresetfail}（PDPリセットの最大失敗回数が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _prepaidurl=$("$SETTINGS" get global setup_prepaid_data_service_url 2>/dev/null)
  case "$_prepaidurl" in
    ""|null)
      r_clear "プリペイドデータサービスのURL (setup_prepaid_data_service_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プリペイドデータサービスのURL (setup_prepaid_data_service_url) = ${_prepaidurl}（プリペイドアカウント管理用のURLが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _prepaiddetecturl=$("$SETTINGS" get global setup_prepaid_detection_target_url 2>/dev/null)
  case "$_prepaiddetecturl" in
    ""|null)
      r_clear "プリペイド検出の対象URL (setup_prepaid_detection_target_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プリペイド検出の対象URL (setup_prepaid_detection_target_url) = ${_prepaiddetecturl}（プリペイド端末かどうかを判定するGET先のURLが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _prepaidredirhost=$("$SETTINGS" get global setup_prepaid_detection_redir_host 2>/dev/null)
  case "$_prepaidredirhost" in
    ""|null)
      r_clear "プリペイド検出のリダイレクト先ホスト (setup_prepaid_detection_redir_host) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プリペイド検出のリダイレクト先ホスト (setup_prepaid_detection_redir_host) = ${_prepaidredirhost}（プリペイド検出のGET後にリダイレクト先として確認するホストが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _tcpinitrwnd=$("$SETTINGS" get global tcp_default_init_rwnd 2>/dev/null)
  case "$_tcpinitrwnd" in
    ""|null)
      r_clear "TCPの初期受信ウィンドウ (tcp_default_init_rwnd) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TCPの初期受信ウィンドウ (tcp_default_init_rwnd) = ${_tcpinitrwnd}（TCPの初期受信ウィンドウサイズが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _captiveua=$("$SETTINGS" get global captive_portal_user_agent 2>/dev/null)
  case "$_captiveua" in
    ""|null)
      r_clear "キャプティブポータルのユーザーエージェント (captive_portal_user_agent) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャプティブポータルのユーザーエージェント (captive_portal_user_agent) = ${_captiveua}（キャプティブポータル検出時のHTTPリクエストで使うユーザーエージェントが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _globalproxyhost=$("$SETTINGS" get global global_http_proxy_host 2>/dev/null)
  case "$_globalproxyhost" in
    ""|null)
      r_clear "グローバルHTTPプロキシのホスト (global_http_proxy_host) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバルHTTPプロキシのホスト (global_http_proxy_host) = ${_globalproxyhost}（端末全体で使うHTTPプロキシのホストが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _globalproxyport=$("$SETTINGS" get global global_http_proxy_port 2>/dev/null)
  case "$_globalproxyport" in
    ""|null)
      r_clear "グローバルHTTPプロキシのポート (global_http_proxy_port) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバルHTTPプロキシのポート (global_http_proxy_port) = ${_globalproxyport}（端末全体で使うHTTPプロキシのポートが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _globalproxyexcl=$("$SETTINGS" get global global_http_proxy_exclusion_list 2>/dev/null)
  case "$_globalproxyexcl" in
    ""|null)
      r_clear "グローバルHTTPプロキシの除外リスト (global_http_proxy_exclusion_list) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバルHTTPプロキシの除外リスト (global_http_proxy_exclusion_list) = ${_globalproxyexcl}（HTTPプロキシを経由しないホストの除外リストが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _proxypac=$("$SETTINGS" get global global_proxy_pac_url 2>/dev/null)
  case "$_proxypac" in
    ""|null)
      r_clear "グローバルプロキシのPAC URL (global_proxy_pac_url) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グローバルプロキシのPAC URL (global_proxy_pac_url) = ${_proxypac}（端末全体で使うプロキシのPACファイルの場所が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _cpotherfallback=$("$SETTINGS" get global captive_portal_other_fallback_urls 2>/dev/null)
  case "$_cpotherfallback" in
    ""|null)
      r_clear "キャプティブポータルのその他のフォールバックURL (captive_portal_other_fallback_urls) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャプティブポータルのその他のフォールバックURL (captive_portal_other_fallback_urls) = ${_cpotherfallback}（キャプティブポータル検出で使う追加のフォールバックURLが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _cpprobespecs=$("$SETTINGS" get global captive_portal_fallback_probe_specs 2>/dev/null)
  case "$_cpprobespecs" in
    ""|null)
      r_clear "キャプティブポータルのフォールバックプローブ仕様 (captive_portal_fallback_probe_specs) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャプティブポータルのフォールバックプローブ仕様 (captive_portal_fallback_probe_specs) = ${_cpprobespecs}（キャプティブポータル検出で使う追加のプローブ仕様が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _pdnsdefault=$("$SETTINGS" get global private_dns_default_mode 2>/dev/null)
  case "$_pdnsdefault" in
    ""|null)
      r_clear "プライベートDNSのデフォルトモード (private_dns_default_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プライベートDNSのデフォルトモード (private_dns_default_mode) = ${_pdnsdefault}（プライベートDNSのデフォルトモードが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _bootcount=$("$SETTINGS" get global boot_count 2>/dev/null)
  case "$_bootcount" in
    ""|null)
      r_clear "起動回数 (boot_count) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "起動回数 (boot_count) = ${_bootcount}（端末の起動回数が記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _devicename=$("$SETTINGS" get global device_name 2>/dev/null)
  case "$_devicename" in
    ""|null)
      r_clear "端末名 (device_name) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "端末名 (device_name) = ${_devicename}（端末名が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _prefnetmode=$("$SETTINGS" get global preferred_network_mode 2>/dev/null)
  case "$_prefnetmode" in
    ""|null)
      r_clear "優先ネットワークモード (preferred_network_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "優先ネットワークモード (preferred_network_mode) = ${_prefnetmode}（優先するネットワークモードが明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _showprocesses=$("$SETTINGS" get global show_processes 2>/dev/null)
  case "$_showprocesses" in
    ""|null)
      r_clear "プロセス表示 (show_processes) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プロセス表示 (show_processes) = ${_showprocesses}（プロセス表示の設定が明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _euiccprov=$("$SETTINGS" get global euicc_provisioned 2>/dev/null)
  case "$_euiccprov" in
    ""|null)
      r_clear "eUICCのプロビジョニング (euicc_provisioned) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "eUICCのプロビジョニング (euicc_provisioned) = ${_euiccprov}（eUICCのプロビジョニング状態が明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _defrestrictbg=$("$SETTINGS" get global default_restrict_background_data 2>/dev/null)
  case "$_defrestrictbg" in
    ""|null)
      r_clear "バックグラウンドデータの既定制限 (default_restrict_background_data) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バックグラウンドデータの既定制限 (default_restrict_background_data) = ${_defrestrictbg}（バックグラウンドデータ制限の既定値が明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _hiddenapipolicy=$("$SETTINGS" get global hidden_api_policy 2>/dev/null)
  case "$_hiddenapipolicy" in
    ""|null)
      r_clear "非表示APIポリシー (hidden_api_policy) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "非表示APIポリシー (hidden_api_policy) = ${_hiddenapipolicy}（非表示APIへのアクセス制限の適用段階が明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _hiddenapiexempt=$("$SETTINGS" get global hidden_api_blacklist_exemptions 2>/dev/null)
  case "$_hiddenapiexempt" in
    ""|null)
      r_clear "非表示APIの免除リスト (hidden_api_blacklist_exemptions) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "非表示APIの免除リスト (hidden_api_blacklist_exemptions) = ${_hiddenapiexempt}（非表示API制限の免除対象が明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _verifiertimeout=$("$SETTINGS" get global verifier_timeout 2>/dev/null)
  case "$_verifiertimeout" in
    ""|null)
      r_clear "パッケージ検証のタイムアウト (verifier_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "パッケージ検証のタイムアウト (verifier_timeout) = ${_verifiertimeout}（アプリ検証の応答待ち時間上限が明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _verifierresponse=$("$SETTINGS" get global verifier_default_response 2>/dev/null)
  case "$_verifierresponse" in
    ""|null)
      r_clear "パッケージ検証の既定応答 (verifier_default_response) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "パッケージ検証の既定応答 (verifier_default_response) = ${_verifierresponse}（検証側が応答しない場合の既定の扱いが明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _streamingverifiertimeout=$("$SETTINGS" get global streaming_verifier_timeout 2>/dev/null)
  case "$_streamingverifiertimeout" in
    ""|null)
      r_clear "ストリーミング検証のタイムアウト (streaming_verifier_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ストリーミング検証のタイムアウト (streaming_verifier_timeout) = ${_streamingverifiertimeout}（ストリーミングインストール時のパッケージ検証の応答待ち時間上限が明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _verifiersettingvisible=$("$SETTINGS" get global verifier_setting_visible 2>/dev/null)
  case "$_verifiersettingvisible" in
    ""|null)
      r_clear "パッケージ検証設定の表示 (verifier_setting_visible) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "パッケージ検証設定の表示 (verifier_setting_visible) = ${_verifiersettingvisible}（設定アプリでパッケージ検証設定を表示するかどうかが明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _webviewmultiprocess=$("$SETTINGS" get global webview_multiprocess 2>/dev/null)
  case "$_webviewmultiprocess" in
    ""|null)
      r_clear "WebViewのマルチプロセス描画 (webview_multiprocess) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "WebViewのマルチプロセス描画 (webview_multiprocess) = ${_webviewmultiprocess}（WebViewのマルチプロセス描画が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _adballowedconntime=$("$SETTINGS" get global adb_allowed_connection_time 2>/dev/null)
  case "$_adballowedconntime" in
    ""|null)
      r_clear "ADB接続の許可時間 (adb_allowed_connection_time) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ADB接続の許可時間 (adb_allowed_connection_time) = ${_adballowedconntime}（無線デバッグ等のADB接続が許可される時間の上限が明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _fancyimeanimations=$("$SETTINGS" get global fancy_ime_animations 2>/dev/null)
  case "$_fancyimeanimations" in
    ""|null)
      r_clear "IMEのアニメーション表示 (fancy_ime_animations) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "IMEのアニメーション表示 (fancy_ime_animations) = ${_fancyimeanimations}（IMEのアニメーション表示が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _hdrforceconversiontype=$("$SETTINGS" get global hdr_force_conversion_type 2>/dev/null)
  case "$_hdrforceconversiontype" in
    ""|null)
      r_clear "HDRの変換タイプの強制 (hdr_force_conversion_type) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "HDRの変換タイプの強制 (hdr_force_conversion_type) = ${_hdrforceconversiontype}（HDRコンテンツの変換タイプの強制が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _compatibilitymode=$("$SETTINGS" get global compatibility_mode 2>/dev/null)
  case "$_compatibilitymode" in
    ""|null)
      r_clear "互換モード (compatibility_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "互換モード (compatibility_mode) = ${_compatibilitymode}（互換モードが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _emergencytone=$("$SETTINGS" get global emergency_tone 2>/dev/null)
  case "$_emergencytone" in
    ""|null)
      r_clear "緊急トーン (emergency_tone) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "緊急トーン (emergency_tone) = ${_emergencytone}（緊急トーンが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _emerggesturecooldown=$("$SETTINGS" get global emergency_gesture_power_button_cooldown_period_ms 2>/dev/null)
  case "$_emerggesturecooldown" in
    ""|null)
      r_clear "緊急ジェスチャーの電源ボタンクールダウン期間 (emergency_gesture_power_button_cooldown_period_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "緊急ジェスチャーの電源ボタンクールダウン期間 (emergency_gesture_power_button_cooldown_period_ms) = ${_emerggesturecooldown}（緊急ジェスチャー後の電源ボタン単押し抑制期間が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _emerggesturetapmin=$("$SETTINGS" get global emergency_gesture_tap_detection_min_time_ms 2>/dev/null)
  case "$_emerggesturetapmin" in
    ""|null)
      r_clear "緊急ジェスチャーのタップ検出最小時間 (emergency_gesture_tap_detection_min_time_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "緊急ジェスチャーのタップ検出最小時間 (emergency_gesture_tap_detection_min_time_ms) = ${_emerggesturetapmin}（緊急ジェスチャーの実行に必要な最小時間が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _autoheapdump=$("$SETTINGS" get global enable_automatic_system_server_heap_dumps 2>/dev/null)
  case "$_autoheapdump" in
    1)
      r_hit "システムサーバーの自動ヒープダンプ (enable_automatic_system_server_heap_dumps) = 1（有効です。システムサーバーのヒープダンプが自動で有効化される開発者向け設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "システムサーバーの自動ヒープダンプ (enable_automatic_system_server_heap_dumps) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "システムサーバーの自動ヒープダンプ (enable_automatic_system_server_heap_dumps): 値が取得できませんでした"
      ;;
  esac

  _lowpowertrigger=$("$SETTINGS" get global low_power_trigger_level 2>/dev/null)
  case "$_lowpowertrigger" in
    ""|null)
      r_clear "バッテリーセーバーの発動レベル (low_power_trigger_level) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バッテリーセーバーの発動レベル (low_power_trigger_level) = ${_lowpowertrigger}（バッテリーセーバーが自動で発動する残量レベルが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _blescanbalanced=$("$SETTINGS" get global ble_scan_balanced_interval_ms 2>/dev/null)
  case "$_blescanbalanced" in
    ""|null)
      r_clear "BLEスキャンのバランス間隔 (ble_scan_balanced_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "BLEスキャンのバランス間隔 (ble_scan_balanced_interval_ms) = ${_blescanbalanced}（BLEスキャンのバランスモード間隔が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wifisuppscan=$("$SETTINGS" get global wifi_supplicant_scan_interval_ms 2>/dev/null)
  case "$_wifisuppscan" in
    ""|null)
      r_clear "Wi-Fi supplicantのスキャン間隔 (wifi_supplicant_scan_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi supplicantのスキャン間隔 (wifi_supplicant_scan_interval_ms) = ${_wifisuppscan}（Wi-Fi supplicantのスキャン間隔が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _blescanlowinterval=$("$SETTINGS" get global ble_scan_low_power_interval_ms 2>/dev/null)
  case "$_blescanlowinterval" in
    ""|null)
      r_clear "BLEスキャンの低電力間隔 (ble_scan_low_power_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "BLEスキャンの低電力間隔 (ble_scan_low_power_interval_ms) = ${_blescanlowinterval}（BLEスキャンの低電力モード間隔が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _blescanlowwindow=$("$SETTINGS" get global ble_scan_low_power_window_ms 2>/dev/null)
  case "$_blescanlowwindow" in
    ""|null)
      r_clear "BLEスキャンの低電力ウィンドウ (ble_scan_low_power_window_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "BLEスキャンの低電力ウィンドウ (ble_scan_low_power_window_ms) = ${_blescanlowwindow}（BLEスキャンの低電力モードのウィンドウ長が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _blescanbalancedwindow=$("$SETTINGS" get global ble_scan_balanced_window_ms 2>/dev/null)
  case "$_blescanbalancedwindow" in
    ""|null)
      r_clear "BLEスキャンのバランスウィンドウ (ble_scan_balanced_window_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "BLEスキャンのバランスウィンドウ (ble_scan_balanced_window_ms) = ${_blescanbalancedwindow}（BLEスキャンのバランスモードのウィンドウ長が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _blescanlowlatencywindow=$("$SETTINGS" get global ble_scan_low_latency_window_ms 2>/dev/null)
  case "$_blescanlowlatencywindow" in
    ""|null)
      r_clear "BLEスキャンの低遅延ウィンドウ (ble_scan_low_latency_window_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "BLEスキャンの低遅延ウィンドウ (ble_scan_low_latency_window_ms) = ${_blescanlowlatencywindow}（BLEスキャンの低遅延モードのウィンドウ長が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _blescanlowlatencyinterval=$("$SETTINGS" get global ble_scan_low_latency_interval_ms 2>/dev/null)
  case "$_blescanlowlatencyinterval" in
    ""|null)
      r_clear "BLEスキャンの低遅延間隔 (ble_scan_low_latency_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "BLEスキャンの低遅延間隔 (ble_scan_low_latency_interval_ms) = ${_blescanlowlatencyinterval}（BLEスキャンの低遅延モードの間隔が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _blescanbackgroundmode=$("$SETTINGS" get global ble_scan_background_mode 2>/dev/null)
  case "$_blescanbackgroundmode" in
    ""|null)
      r_clear "BLEスキャンのバックグラウンドモード (ble_scan_background_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "BLEスキャンのバックグラウンドモード (ble_scan_background_mode) = ${_blescanbackgroundmode}（BLEスキャンのクライアントがバックグラウンド時に移行するモードが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wifiscanp2pinterval=$("$SETTINGS" get global wifi_scan_interval_p2p_connected_ms 2>/dev/null)
  case "$_wifiscanp2pinterval" in
    ""|null)
      r_clear "P2P接続時のWi-Fiスキャン間隔 (wifi_scan_interval_p2p_connected_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "P2P接続時のWi-Fiスキャン間隔 (wifi_scan_interval_p2p_connected_ms) = ${_wifiscanp2pinterval}（Wi-Fi P2P接続中にsupplicantが使うスキャン間隔が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wifiephemeraloot=$("$SETTINGS" get global wifi_ephemeral_out_of_range_timeout_ms 2>/dev/null)
  case "$_wifiephemeraloot" in
    ""|null)
      r_clear "一時ネットワークの圏外タイムアウト (wifi_ephemeral_out_of_range_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "一時ネットワークの圏外タイムアウト (wifi_ephemeral_out_of_range_timeout_ms) = ${_wifiephemeraloot}（一時ネットワークの既知BSSIDが全て圏外になった際の切断までの猶予が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wifimobilewakelock=$("$SETTINGS" get global wifi_mobile_data_transition_wakelock_timeout_ms 2>/dev/null)
  case "$_wifimobilewakelock" in
    ""|null)
      r_clear "Wi-Fiからモバイルへの遷移ウェークロックタイムアウト (wifi_mobile_data_transition_wakelock_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiからモバイルへの遷移ウェークロックタイムアウト (wifi_mobile_data_transition_wakelock_timeout_ms) = ${_wifimobilewakelock}（Wi-Fi切断後にモバイルデータ接続が確立するまで保持するウェークロックの上限時間が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _datastallnonagg=$("$SETTINGS" get global data_stall_alarm_non_aggressive_delay_in_ms 2>/dev/null)
  case "$_datastallnonagg" in
    ""|null)
      r_clear "データストールの非積極検出遅延 (data_stall_alarm_non_aggressive_delay_in_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "データストールの非積極検出遅延 (data_stall_alarm_non_aggressive_delay_in_ms) = ${_datastallnonagg}（画面オフ時の非積極的なデータストール検出の遅延時間が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _datastallagg=$("$SETTINGS" get global data_stall_alarm_aggressive_delay_in_ms 2>/dev/null)
  case "$_datastallagg" in
    ""|null)
      r_clear "データストールの積極検出遅延 (data_stall_alarm_aggressive_delay_in_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "データストールの積極検出遅延 (data_stall_alarm_aggressive_delay_in_ms) = ${_datastallagg}（画面オン時やデータストール疑い時の積極的なデータストール検出の遅延時間が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _provapnalarm=$("$SETTINGS" get global provisioning_apn_alarm_delay_in_ms 2>/dev/null)
  case "$_provapnalarm" in
    ""|null)
      r_clear "プロビジョニングAPNアラーム遅延 (provisioning_apn_alarm_delay_in_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "プロビジョニングAPNアラーム遅延 (provisioning_apn_alarm_delay_in_ms) = ${_provapnalarm}（プロビジョニングAPNをアクティブに保てる上限時間が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wififwscan=$("$SETTINGS" get global wifi_framework_scan_interval_ms 2>/dev/null)
  case "$_wififwscan" in
    ""|null)
      r_clear "Wi-Fiフレームワークスキャン間隔 (wifi_framework_scan_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiフレームワークスキャン間隔 (wifi_framework_scan_interval_ms) = ${_wififwscan}（Wi-Fi接続が必要な時に発行するウェイクアップスキャンの間隔が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wifiidle=$("$SETTINGS" get global wifi_idle_ms 2>/dev/null)
  case "$_wifiidle" in
    ""|null)
      r_clear "Wi-Fiアイドル時間 (wifi_idle_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiアイドル時間 (wifi_idle_ms) = ${_wifiidle}（Wi-Fiがアイドルと見なされモバイルデータへ切り替え可能になるまでの時間が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wifinetrepeat=$("$SETTINGS" get global wifi_networks_available_repeat_delay 2>/dev/null)
  case "$_wifinetrepeat" in
    ""|null)
      r_clear "Wi-Fiネットワーク利用可能通知の繰り返し遅延 (wifi_networks_available_repeat_delay) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiネットワーク利用可能通知の繰り返し遅延 (wifi_networks_available_repeat_delay) = ${_wifinetrepeat}（オープンネットワークの利用可能通知を繰り返すまでの遅延秒数が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wimaxnotif=$("$SETTINGS" get global wimax_networks_available_notification_on 2>/dev/null)
  case "$_wimaxnotif" in
    ""|null)
      r_clear "WiMAXネットワーク利用可能通知 (wimax_networks_available_notification_on) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "WiMAXネットワーク利用可能通知 (wimax_networks_available_notification_on) = ${_wimaxnotif}（WiMAXの利用可能なネットワークが見つかった時に通知するかどうかが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wifinumopen=$("$SETTINGS" get global wifi_num_open_networks_kept 2>/dev/null)
  case "$_wifinumopen" in
    ""|null)
      r_clear "保持するオープンネットワーク数 (wifi_num_open_networks_kept) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "保持するオープンネットワーク数 (wifi_num_open_networks_kept) = ${_wifinumopen}（保持するオープンネットワークの上限数が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _netswitchdaily=$("$SETTINGS" get global network_switch_notification_daily_limit 2>/dev/null)
  case "$_netswitchdaily" in
    ""|null)
      r_clear "ネットワーク切替通知の1日上限 (network_switch_notification_daily_limit) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ネットワーク切替通知の1日上限 (network_switch_notification_daily_limit) = ${_netswitchdaily}（ネットワーク切替通知の1日あたり上限回数が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _netswitchrate=$("$SETTINGS" get global network_switch_notification_rate_limit_millis 2>/dev/null)
  case "$_netswitchrate" in
    ""|null)
      r_clear "ネットワーク切替通知の間隔制限 (network_switch_notification_rate_limit_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ネットワーク切替通知の間隔制限 (network_switch_notification_rate_limit_millis) = ${_netswitchrate}（ネットワーク切替通知の最小間隔ミリ秒が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _netmeteredmulti=$("$SETTINGS" get global network_metered_multipath_preference 2>/dev/null)
  case "$_netmeteredmulti" in
    ""|null)
      r_clear "従量制ネットワークのマルチパス設定 (network_metered_multipath_preference) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "従量制ネットワークのマルチパス設定 (network_metered_multipath_preference) = ${_netmeteredmulti}（従量制ネットワークでのマルチパス利用の可否が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _netmultiquota=$("$SETTINGS" get global network_default_daily_multipath_quota_bytes 2>/dev/null)
  case "$_netmultiquota" in
    ""|null)
      r_clear "マルチパスの1日既定クォータ (network_default_daily_multipath_quota_bytes) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マルチパスの1日既定クォータ (network_default_daily_multipath_quota_bytes) = ${_netmultiquota}（マルチパスの1日あたり既定クォータバイト数が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _nitzdiff=$("$SETTINGS" get global nitz_update_diff 2>/dev/null)
  case "$_nitzdiff" in
    ""|null)
      r_clear "NITZ更新の差分しきい値 (nitz_update_diff) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "NITZ更新の差分しきい値 (nitz_update_diff) = ${_nitzdiff}（NITZ信号による時刻更新を無視できる差分のしきい値が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _nitzspacing=$("$SETTINGS" get global nitz_update_spacing 2>/dev/null)
  case "$_nitzspacing" in
    ""|null)
      r_clear "NITZ更新の間隔しきい値 (nitz_update_spacing) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "NITZ更新の間隔しきい値 (nitz_update_spacing) = ${_nitzspacing}（NITZ信号の間隔しきい値が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _gprscheck=$("$SETTINGS" get global gprs_register_check_period_ms 2>/dev/null)
  case "$_gprscheck" in
    ""|null)
      r_clear "GPRS登録チェック間隔 (gprs_register_check_period_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "GPRS登録チェック間隔 (gprs_register_check_period_ms) = ${_gprscheck}（GPRSと音声サービスの登録不一致後にデータネットワーク登録を確認する間隔が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wtffatal=$("$SETTINGS" get global wtf_is_fatal 2>/dev/null)
  case "$_wtffatal" in
    ""|null)
      r_clear "WTF致命的扱い (wtf_is_fatal) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "WTF致命的扱い (wtf_is_fatal) = ${_wtffatal}（Log.wtf() をクラッシュとして扱う設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _connbuf=$("$SETTINGS" get global connectivity_metrics_buffer_size 2>/dev/null)
  case "$_connbuf" in
    ""|null)
      r_clear "接続メトリクスバッファサイズ (connectivity_metrics_buffer_size) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "接続メトリクスバッファサイズ (connectivity_metrics_buffer_size) = ${_connbuf}（IP接続メトリクスのイベントバッファサイズが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _connsamp=$("$SETTINGS" get global connectivity_sampling_interval_in_seconds 2>/dev/null)
  case "$_connsamp" in
    ""|null)
      r_clear "接続サンプリング間隔 (connectivity_sampling_interval_in_seconds) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "接続サンプリング間隔 (connectivity_sampling_interval_in_seconds) = ${_connsamp}（接続状態のサンプリング間隔（秒）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _locbgthr=$("$SETTINGS" get global location_background_throttle_interval_ms 2>/dev/null)
  case "$_locbgthr" in
    ""|null)
      r_clear "位置情報のバックグラウンドスロットル間隔 (location_background_throttle_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "位置情報のバックグラウンドスロットル間隔 (location_background_throttle_interval_ms) = ${_locbgthr}（バックグラウンドからの位置情報リクエストのスロットル間隔（ミリ秒）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _locbgprox=$("$SETTINGS" get global location_background_throttle_proximity_alert_interval_ms 2>/dev/null)
  case "$_locbgprox" in
    ""|null)
      r_clear "位置情報の近接アラートスロットル間隔 (location_background_throttle_proximity_alert_interval_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "位置情報の近接アラートスロットル間隔 (location_background_throttle_proximity_alert_interval_ms) = ${_locbgprox}（近接アラートが要求できる最短の位置情報更新間隔（ミリ秒）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _connchgdelay=$("$SETTINGS" get global connectivity_change_delay 2>/dev/null)
  case "$_connchgdelay" in
    ""|null)
      r_clear "接続変更遅延 (connectivity_change_delay) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "接続変更遅延 (connectivity_change_delay) = ${_connchgdelay}（接続状態の変更ブロードキャストを送る前に遅らせる時間（ミリ秒）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _pacchgdelay=$("$SETTINGS" get global pac_change_delay 2>/dev/null)
  case "$_pacchgdelay" in
    ""|null)
      r_clear "PAC変更遅延 (pac_change_delay) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "PAC変更遅延 (pac_change_delay) = ${_pacchgdelay}（PACファイルのダウンロード再試行に使う段階的な遅延が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wifisuspopt=$("$SETTINGS" get global wifi_suspend_optimizations_enabled 2>/dev/null)
  case "$_wifisuspopt" in
    ""|null)
      r_clear "Wi-Fiサスペンド最適化 (wifi_suspend_optimizations_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiサスペンド最適化 (wifi_suspend_optimizations_enabled) = ${_wifisuspopt}（画面オフ時のWi-Fiサスペンド最適化の有効・無効が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _netrectimeout=$("$SETTINGS" get global network_recommendation_request_timeout_ms 2>/dev/null)
  case "$_netrectimeout" in
    ""|null)
      r_clear "ネットワーク推奨リクエストタイムアウト (network_recommendation_request_timeout_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ネットワーク推奨リクエストタイムアウト (network_recommendation_request_timeout_ms) = ${_netrectimeout}（ネットワークスコアサービスが推奨リクエストの完了を待つ時間（ミリ秒）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wifibouncedelay=$("$SETTINGS" get global wifi_bounce_delay_override_ms 2>/dev/null)
  case "$_wifibouncedelay" in
    ""|null)
      r_clear "Wi-Fiバウンス遅延の上書き (wifi_bounce_delay_override_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiバウンス遅延の上書き (wifi_bounce_delay_override_ms) = ${_wifibouncedelay}（設定の復元後にWi-Fiを再接続（バウンス）するまでの待ち時間（ミリ秒）の上書きが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _gnssblocklist=$("$SETTINGS" get global gnss_satellite_blocklist 2>/dev/null)
  case "$_gnssblocklist" in
    ""|null)
      r_clear "GNSS衛星ブロックリスト (gnss_satellite_blocklist) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "GNSS衛星ブロックリスト (gnss_satellite_blocklist) = ${_gnssblocklist}（GNSS衛星のブロックリスト（コンステレーションと衛星IDのペア）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _btdisabledprofiles=$("$SETTINGS" get global bluetooth_disabled_profiles 2>/dev/null)
  case "$_btdisabledprofiles" in
    ""|null)
      r_clear "Bluetooth無効化プロファイル (bluetooth_disabled_profiles) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetooth無効化プロファイル (bluetooth_disabled_profiles) = ${_btdisabledprofiles}（無効化するBluetoothプロファイルのリストが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _storagebenchmark=$("$SETTINGS" get global storage_benchmark_interval 2>/dev/null)
  case "$_storagebenchmark" in
    ""|null)
      r_clear "ストレージベンチマーク間隔 (storage_benchmark_interval) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ストレージベンチマーク間隔 (storage_benchmark_interval) = ${_storagebenchmark}（ストレージベンチマークを実行する間隔（ミリ秒）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _networkscorerapp=$("$SETTINGS" get global network_scorer_app 2>/dev/null)
  case "$_networkscorerapp" in
    ""|null)
      r_clear "ネットワークスコアラーアプリ (network_scorer_app) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ネットワークスコアラーアプリ (network_scorer_app) = ${_networkscorerapp}（ネットワークのスコア付けを行うアプリが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _recevalcacheexpiry=$("$SETTINGS" get global recommended_network_evaluator_cache_expiry_ms 2>/dev/null)
  case "$_recevalcacheexpiry" in
    ""|null)
      r_clear "推奨ネットワーク評価キャッシュ有効期限 (recommended_network_evaluator_cache_expiry_ms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "推奨ネットワーク評価キャッシュ有効期限 (recommended_network_evaluator_cache_expiry_ms) = ${_recevalcacheexpiry}（推奨ネットワーク評価のキャッシュが有効な期間（ミリ秒）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _custombugreportapp=$("$SETTINGS" get global custom_bugreport_handler_app 2>/dev/null)
  case "$_custombugreportapp" in
    ""|null)
      r_clear "カスタムバグレポートハンドラアプリ (custom_bugreport_handler_app) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "カスタムバグレポートハンドラアプリ (custom_bugreport_handler_app) = ${_custombugreportapp}（バグレポートの処理を担うアプリが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _custombugreportuser=$("$SETTINGS" get global custom_bugreport_handler_user 2>/dev/null)
  case "$_custombugreportuser" in
    ""|null)
      r_clear "カスタムバグレポートハンドラユーザー (custom_bugreport_handler_user) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "カスタムバグレポートハンドラユーザー (custom_bugreport_handler_user) = ${_custombugreportuser}（バグレポートの処理を担うユーザーが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _desktopmodeoverride=$("$SETTINGS" get global override_desktop_mode_features 2>/dev/null)
  case "$_desktopmodeoverride" in
    ""|null)
      r_clear "デスクトップモード機能の上書き (override_desktop_mode_features) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デスクトップモード機能の上書き (override_desktop_mode_features) = ${_desktopmodeoverride}（デスクトップモードの利用可否が明示的に上書きされている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wmdisplaypath=$("$SETTINGS" get global wm_display_settings_path 2>/dev/null)
  case "$_wmdisplaypath" in
    ""|null)
      r_clear "WindowManager表示設定ファイルのパス (wm_display_settings_path) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "WindowManager表示設定ファイルのパス (wm_display_settings_path) = ${_wmdisplaypath}（表示設定ファイルの場所が既定から変更されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _dlmaxmobile=$("$SETTINGS" get global download_manager_max_bytes_over_mobile 2>/dev/null)
  case "$_dlmaxmobile" in
    ""|null)
      r_clear "モバイル回線でのダウンロード上限 (download_manager_max_bytes_over_mobile) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "モバイル回線でのダウンロード上限 (download_manager_max_bytes_over_mobile) = ${_dlmaxmobile}（モバイル回線で転送できるダウンロードの最大サイズが明示的に設定されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _dlrecmobile=$("$SETTINGS" get global download_manager_recommended_max_bytes_over_mobile 2>/dev/null)
  case "$_dlrecmobile" in
    ""|null)
      r_clear "モバイル回線でのダウンロード推奨上限 (download_manager_recommended_max_bytes_over_mobile) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "モバイル回線でのダウンロード推奨上限 (download_manager_recommended_max_bytes_over_mobile) = ${_dlrecmobile}（このサイズを超えると警告が出る推奨上限が明示的に設定されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _netrecpkg=$("$SETTINGS" get global network_recommendations_package 2>/dev/null)
  case "$_netrecpkg" in
    ""|null)
      r_clear "ネットワーク推奨パッケージ (network_recommendations_package) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ネットワーク推奨パッケージ (network_recommendations_package) = ${_netrecpkg}（ネットワークの推奨を担うパッケージが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _gnsshaldur=$("$SETTINGS" get global gnss_hal_location_request_duration_millis 2>/dev/null)
  case "$_gnsshaldur" in
    ""|null)
      r_clear "GNSS HAL位置リクエスト期間 (gnss_hal_location_request_duration_millis) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "GNSS HAL位置リクエスト期間 (gnss_hal_location_request_duration_millis) = ${_gnsshaldur}（GNSS HALへの位置リクエストを継続する期間（ミリ秒）が明示的に設定されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _gnssraw=$("$SETTINGS" get global enable_gnss_raw_meas_full_tracking 2>/dev/null)
  case "$_gnssraw" in
    ""|null)
      r_clear "GNSS生測定のフルトラッキング (enable_gnss_raw_meas_full_tracking) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "GNSS生測定のフルトラッキング (enable_gnss_raw_meas_full_tracking) = ${_gnssraw}（GNSSの生測定をフルトラッキングで取得する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _locstatthr=$("$SETTINGS" get global location_enable_stationary_throttle 2>/dev/null)
  case "$_locstatthr" in
    ""|null)
      r_clear "静止時の位置情報スロットル (location_enable_stationary_throttle) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "静止時の位置情報スロットル (location_enable_stationary_throttle) = ${_locstatthr}（端末が静止している間の位置情報をスロットルする設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _devcfgsync=$("$SETTINGS" get global device_config_sync_disabled 2>/dev/null)
  case "$_devcfgsync" in
    ""|null)
      r_clear "DeviceConfig同期の無効化 (device_config_sync_disabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "DeviceConfig同期の無効化 (device_config_sync_disabled) = ${_devcfgsync}（DeviceConfigの同期を無効化する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _cachedfreezer=$("$SETTINGS" get global cached_apps_freezer 2>/dev/null)
  case "$_cachedfreezer" in
    ""|null)
      r_clear "キャッシュ済みアプリのフリーザー (cached_apps_freezer) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャッシュ済みアプリのフリーザー (cached_apps_freezer) = ${_cachedfreezer}（キャッシュ済みアプリのフリーザーを制御する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _adbincremental=$("$SETTINGS" get global enable_adb_incremental_install_default 2>/dev/null)
  case "$_adbincremental" in
    ""|null)
      r_clear "ADB増分インストールの既定 (enable_adb_incremental_install_default) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ADB増分インストールの既定 (enable_adb_incremental_install_default) = ${_adbincremental}（ADB増分インストールを既定にするかどうかが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _chainedbattery=$("$SETTINGS" get global chained_battery_attribution_enabled 2>/dev/null)
  case "$_chainedbattery" in
    ""|null)
      r_clear "連鎖バッテリー帰属 (chained_battery_attribution_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "連鎖バッテリー帰属 (chained_battery_attribution_enabled) = ${_chainedbattery}（バッテリー使用の帰属チェーン報告を制御する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _activitystartslog=$("$SETTINGS" get global activity_starts_logging_enabled 2>/dev/null)
  case "$_activitystartslog" in
    ""|null)
      r_clear "アクティビティ開始ログ (activity_starts_logging_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アクティビティ開始ログ (activity_starts_logging_enabled) = ${_activitystartslog}（アクティビティ開始のログ記録を制御する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _fgstartslog=$("$SETTINGS" get global foreground_service_starts_logging_enabled 2>/dev/null)
  case "$_fgstartslog" in
    ""|null)
      r_clear "フォアグラウンドサービス開始ログ (foreground_service_starts_logging_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "フォアグラウンドサービス開始ログ (foreground_service_starts_logging_enabled) = ${_fgstartslog}（フォアグラウンドサービス開始のログ記録を制御する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _lidbehavior=$("$SETTINGS" get global lid_behavior 2>/dev/null)
  case "$_lidbehavior" in
    ""|null)
      r_clear "蓋の動作 (lid_behavior) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "蓋の動作 (lid_behavior) = ${_lidbehavior}（蓋を閉じた時の動作を制御する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _ephemeralcookie=$("$SETTINGS" get global ephemeral_cookie_max_size_bytes 2>/dev/null)
  case "$_ephemeralcookie" in
    ""|null)
      r_clear "一時アプリのクッキー上限 (ephemeral_cookie_max_size_bytes) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "一時アプリのクッキー上限 (ephemeral_cookie_max_size_bytes) = ${_ephemeralcookie}（一時アプリのクッキー最大サイズを制御する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _ephemeralfeature=$("$SETTINGS" get global enable_ephemeral_feature 2>/dev/null)
  case "$_ephemeralfeature" in
    ""|null)
      r_clear "一時アプリ機能 (enable_ephemeral_feature) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "一時アプリ機能 (enable_ephemeral_feature) = ${_ephemeralfeature}（一時アプリ（Instant Apps）機能の有効化を制御する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _instantdexopt=$("$SETTINGS" get global instant_app_dexopt_enabled 2>/dev/null)
  case "$_instantdexopt" in
    ""|null)
      r_clear "一時アプリのdexopt (instant_app_dexopt_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "一時アプリのdexopt (instant_app_dexopt_enabled) = ${_instantdexopt}（一時アプリのdex最適化を制御する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _notifbubbles=$("$SETTINGS" get global notification_bubbles 2>/dev/null)
  case "$_notifbubbles" in
    ""|null)
      r_clear "通知バブル (notification_bubbles) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "通知バブル (notification_bubbles) = ${_notifbubbles}（通知をバブル表示するか制御する設定が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _btclass=$("$SETTINGS" get global bluetooth_class_of_device 2>/dev/null)
  case "$_btclass" in
    ""|null)
      r_clear "Bluetoothデバイス種別 (bluetooth_class_of_device) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Bluetoothデバイス種別 (bluetooth_class_of_device) = ${_btclass}（BluetoothのClass of Device値が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _dropboxreserve=$("$SETTINGS" get global dropbox_reserve_percent 2>/dev/null)
  case "$_dropboxreserve" in
    ""|null)
      r_clear "Dropboxの予約割合 (dropbox_reserve_percent) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Dropboxの予約割合 (dropbox_reserve_percent) = ${_dropboxreserve}（システムのDropboxが侵食しない総容量の割合（%）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _sysfreestoragelog=$("$SETTINGS" get global sys_free_storage_log_interval 2>/dev/null)
  case "$_sysfreestoragelog" in
    ""|null)
      r_clear "空き容量ログ間隔 (sys_free_storage_log_interval) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "空き容量ログ間隔 (sys_free_storage_log_interval) = ${_sysfreestoragelog}（端末の空き容量をイベントログへ記録する間隔（分）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _sysuidcpupower=$("$SETTINGS" get global sys_uidcpupower 2>/dev/null)
  case "$_sysuidcpupower" in
    ""|null)
      r_clear "UID別CPU電力計測 (sys_uidcpupower) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "UID別CPU電力計測 (sys_uidcpupower) = ${_sysuidcpupower}（UID別のCPU電力計測（/proc/uid_cpupower）の有効状態が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _systraced=$("$SETTINGS" get global sys_traced 2>/dev/null)
  case "$_systraced" in
    ""|null)
      r_clear "システムトレースデーモン (sys_traced) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "システムトレースデーモン (sys_traced) = ${_systraced}（システムトレースデーモン（traced／traced_probes）の有効状態が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _mutecrash=$("$SETTINGS" get global show_mute_in_crash_dialog 2>/dev/null)
  case "$_mutecrash" in
    ""|null)
      r_clear "クラッシュダイアログのミュートオプション表示 (show_mute_in_crash_dialog) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "クラッシュダイアログのミュートオプション表示 (show_mute_in_crash_dialog) = ${_mutecrash}（クラッシュダイアログに今後のミュート選択肢を表示する開発者向け設定が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _hiddeniconapps=$("$SETTINGS" get global show_hidden_icon_apps_enabled 2>/dev/null)
  case "$_hiddeniconapps" in
    ""|null)
      r_clear "非表示ランチャーアイコンアプリの表示 (show_hidden_icon_apps_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "非表示ランチャーアイコンアプリの表示 (show_hidden_icon_apps_enabled) = ${_hiddeniconapps}（ランチャーで非表示にしたアプリアイコンを表示する設定が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _lowpowerstandbymaint=$("$SETTINGS" get global low_power_standby_active_during_maintenance 2>/dev/null)
  case "$_lowpowerstandbymaint" in
    ""|null)
      r_clear "メンテナンス中の低電力スタンバイ (low_power_standby_active_during_maintenance) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "メンテナンス中の低電力スタンバイ (low_power_standby_active_during_maintenance) = ${_lowpowerstandbymaint}（メンテナンス中も低電力スタンバイを有効にする状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _batterysaverconstants=$("$SETTINGS" get global battery_saver_constants 2>/dev/null)
  case "$_batterysaverconstants" in
    ""|null)
      r_clear "バッテリーセーバー定数 (battery_saver_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バッテリーセーバー定数 (battery_saver_constants) = ${_batterysaverconstants}（バッテリーセーバーの動作定数が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _networkscoringprovisioned=$("$SETTINGS" get global network_scoring_provisioned 2>/dev/null)
  case "$_networkscoringprovisioned" in
    ""|null)
      r_clear "ネットワークスコアリングのプロビジョニング状態 (network_scoring_provisioned) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ネットワークスコアリングのプロビジョニング状態 (network_scoring_provisioned) = ${_networkscoringprovisioned}（ネットワークスコアリングサービスが初期化済みである状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _powerbuttonverylongpress=$("$SETTINGS" get global power_button_very_long_press 2>/dev/null)
  case "$_powerbuttonverylongpress" in
    ""|null)
      r_clear "電源ボタン長押しの動作上書き (power_button_very_long_press) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源ボタン長押しの動作上書き (power_button_very_long_press) = ${_powerbuttonverylongpress}（電源ボタンの長押し動作の上書きが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _stemprimaryshortpress=$("$SETTINGS" get global stem_primary_button_short_press 2>/dev/null)
  case "$_stemprimaryshortpress" in
    ""|null)
      r_clear "ステム主ボタンの短押し動作の上書き (stem_primary_button_short_press) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ステム主ボタンの短押し動作の上書き (stem_primary_button_short_press) = ${_stemprimaryshortpress}（ステム主ボタンの短押し動作の上書き値が保存されています）" "CAT_DEV"
      ;;
  esac

  _stemprimarydoublepress=$("$SETTINGS" get global stem_primary_button_double_press 2>/dev/null)
  case "$_stemprimarydoublepress" in
    ""|null)
      r_clear "ステム主ボタンの二度押し動作の上書き (stem_primary_button_double_press) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ステム主ボタンの二度押し動作の上書き (stem_primary_button_double_press) = ${_stemprimarydoublepress}（ステム主ボタンの二度押し動作の上書き値が保存されています）" "CAT_DEV"
      ;;
  esac

  _stemprimarytriplepress=$("$SETTINGS" get global stem_primary_button_triple_press 2>/dev/null)
  case "$_stemprimarytriplepress" in
    ""|null)
      r_clear "ステム主ボタンの三度押し動作の上書き (stem_primary_button_triple_press) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ステム主ボタンの三度押し動作の上書き (stem_primary_button_triple_press) = ${_stemprimarytriplepress}（ステム主ボタンの三度押し動作の上書き値が保存されています）" "CAT_DEV"
      ;;
  esac

  _stemprimarylongpress=$("$SETTINGS" get global stem_primary_button_long_press 2>/dev/null)
  case "$_stemprimarylongpress" in
    ""|null)
      r_clear "ステム主ボタンの長押し動作の上書き (stem_primary_button_long_press) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ステム主ボタンの長押し動作の上書き (stem_primary_button_long_press) = ${_stemprimarylongpress}（ステム主ボタンの長押し動作の上書き値が保存されています）" "CAT_DEV"
      ;;
  esac

  _powerbuttontriplepress=$("$SETTINGS" get global power_button_triple_press 2>/dev/null)
  case "$_powerbuttontriplepress" in
    ""|null)
      r_clear "電源ボタン三度押し動作の上書き (power_button_triple_press) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "電源ボタン三度押し動作の上書き (power_button_triple_press) = ${_powerbuttontriplepress}（電源ボタンの三度押し動作の上書き値が保存されています）" "CAT_DEV"
      ;;
  esac

  _repairmodeactive=$("$SETTINGS" get global repair_mode_active 2>/dev/null)
  case "$_repairmodeactive" in
    ""|null)
      r_clear "修復モードの有効状態 (repair_mode_active) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "修復モードの有効状態 (repair_mode_active) = ${_repairmodeactive}（修復モードが有効かどうかを示す値が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearvibrateforactiveunlock=$("$SETTINGS" get global wear_vibrate_for_active_unlock 2>/dev/null)
  case "$_wearvibrateforactiveunlock" in
    ""|null)
      r_clear "Wearのアクティブアンロック時の振動 (wear_vibrate_for_active_unlock) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wearのアクティブアンロック時の振動 (wear_vibrate_for_active_unlock) = ${_wearvibrateforactiveunlock}（Wearでアクティブアンロック時に振動させるかどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _autobedtimemode=$("$SETTINGS" get global auto_bedtime_mode 2>/dev/null)
  case "$_autobedtimemode" in
    ""|null)
      r_clear "自動就寝モード (auto_bedtime_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動就寝モード (auto_bedtime_mode) = ${_autobedtimemode}（自動就寝モードが有効かどうかが保存されています）" "CAT_DEV"
      ;;
  esac

  _deviceidleconstants=$("$SETTINGS" get global device_idle_constants 2>/dev/null)
  case "$_deviceidleconstants" in
    ""|null)
      r_clear "端末アイドル制御の定数 (device_idle_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "端末アイドル制御の定数 (device_idle_constants) = ${_deviceidleconstants}（Doze等の端末アイドル制御の定数が保存されています）" "CAT_DEV"
      ;;
  esac

  _wearconnectivitykeepdataon=$("$SETTINGS" get global wear_connectivity_keep_data_on 2>/dev/null)
  case "$_wearconnectivitykeepdataon" in
    ""|null)
      r_clear "Wearのモード中データ維持投票 (wear_connectivity_keep_data_on) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wearのモード中データ維持投票 (wear_connectivity_keep_data_on) = ${_wearconnectivitykeepdataon}（Wearで各モード中にデータ通信を有効化するかどうかの投票値が保存されています）" "CAT_DEV"
      ;;
  esac

  _batterysaverdevicespecificconstants=$("$SETTINGS" get global battery_saver_device_specific_constants 2>/dev/null)
  case "$_batterysaverdevicespecificconstants" in
    ""|null)
      r_clear "バッテリーセーバーの端末固有定数 (battery_saver_device_specific_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バッテリーセーバーの端末固有定数 (battery_saver_device_specific_constants) = ${_batterysaverdevicespecificconstants}（端末固有のバッテリーセーバー定数が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _batterytipconstants=$("$SETTINGS" get global battery_tip_constants 2>/dev/null)
  case "$_batterytipconstants" in
    ""|null)
      r_clear "バッテリーのヒント定数 (battery_tip_constants) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "バッテリーのヒント定数 (battery_tip_constants) = ${_batterytipconstants}（バッテリーのヒント表示に関する定数が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _locksound=$("$SETTINGS" get global lock_sound 2>/dev/null)
  case "$_locksound" in
    ""|null)
      r_clear "ロック音 (lock_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロック音 (lock_sound) = ${_locksound}（画面ロック時の効果音ファイルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _unlocksound=$("$SETTINGS" get global unlock_sound 2>/dev/null)
  case "$_unlocksound" in
    ""|null)
      r_clear "ロック解除音 (unlock_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ロック解除音 (unlock_sound) = ${_unlocksound}（画面ロック解除時の効果音ファイルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _trustedsound=$("$SETTINGS" get global trusted_sound 2>/dev/null)
  case "$_trustedsound" in
    ""|null)
      r_clear "信頼音 (trusted_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "信頼音 (trusted_sound) = ${_trustedsound}（端末が信頼状態に入る時の効果音ファイルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _wirelesschargingstartedsound=$("$SETTINGS" get global wireless_charging_started_sound 2>/dev/null)
  case "$_wirelesschargingstartedsound" in
    ""|null)
      r_clear "ワイヤレス充電開始音 (wireless_charging_started_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ワイヤレス充電開始音 (wireless_charging_started_sound) = ${_wirelesschargingstartedsound}（ワイヤレス充電開始時の効果音ファイルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _chargingstartedsound=$("$SETTINGS" get global charging_started_sound 2>/dev/null)
  case "$_chargingstartedsound" in
    ""|null)
      r_clear "充電開始音 (charging_started_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "充電開始音 (charging_started_sound) = ${_chargingstartedsound}（充電開始時の効果音ファイルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _cardocksound=$("$SETTINGS" get global car_dock_sound 2>/dev/null)
  case "$_cardocksound" in
    ""|null)
      r_clear "カードック音 (car_dock_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "カードック音 (car_dock_sound) = ${_cardocksound}（車載ドック接続時の効果音ファイルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _carundocksound=$("$SETTINGS" get global car_undock_sound 2>/dev/null)
  case "$_carundocksound" in
    ""|null)
      r_clear "カードック解除音 (car_undock_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "カードック解除音 (car_undock_sound) = ${_carundocksound}（車載ドック解除時の効果音ファイルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _zenring=$("$SETTINGS" get global zen_mode_ringer_level 2>/dev/null)
  case "$_zenring" in
    ""|null)
      r_clear "サイレントモード移行前の着信音レベル (zen_mode_ringer_level) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "サイレントモード移行前の着信音レベル (zen_mode_ringer_level) = ${_zenring}（サイレントモードへ入る前の着信音レベルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _zenetag=$("$SETTINGS" get global zen_mode_config_etag 2>/dev/null)
  case "$_zenetag" in
    ""|null)
      r_clear "サイレントモード設定のETag (zen_mode_config_etag) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "サイレントモード設定のETag (zen_mode_config_etag) = ${_zenetag}（永続化されたサイレントモード設定のETagが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _zendur=$("$SETTINGS" get global zen_duration 2>/dev/null)
  case "$_zendur" in
    ""|null)
      r_clear "サイレントモードの継続時間 (zen_duration) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "サイレントモードの継続時間 (zen_duration) = ${_zendur}（サイレントモードの継続時間が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _userrefreshrate=$("$SETTINGS" get global user_preferred_refresh_rate 2>/dev/null)
  case "$_userrefreshrate" in
    ""|null)
      r_clear "ユーザーが優先するリフレッシュレート (user_preferred_refresh_rate) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ユーザーが優先するリフレッシュレート (user_preferred_refresh_rate) = ${_userrefreshrate}（ユーザーが優先するリフレッシュレートが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _styluseverused=$("$SETTINGS" get global stylus_ever_used 2>/dev/null)
  case "$_styluseverused" in
    ""|null)
      r_clear "スタイラスの使用履歴 (stylus_ever_used) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "スタイラスの使用履歴 (stylus_ever_used) = ${_styluseverused}（スタイラスが使用された記録が明示的に残されています）" "CAT_DEV"
      ;;
  esac

  _autofillloglevel=$("$SETTINGS" get global autofill_logging_level 2>/dev/null)
  case "$_autofillloglevel" in
    ""|null)
      r_clear "自動入力のログレベル (autofill_logging_level) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力のログレベル (autofill_logging_level) = ${_autofillloglevel}（自動入力のログレベルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _autofillmaxpartitions=$("$SETTINGS" get global autofill_max_partitions_size 2>/dev/null)
  case "$_autofillmaxpartitions" in
    ""|null)
      r_clear "自動入力のパーティション上限 (autofill_max_partitions_size) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力のパーティション上限 (autofill_max_partitions_size) = ${_autofillmaxpartitions}（自動入力のパーティション上限が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _autofillmaxdatasets=$("$SETTINGS" get global autofill_max_visible_datasets 2>/dev/null)
  case "$_autofillmaxdatasets" in
    ""|null)
      r_clear "自動入力の表示データセット上限 (autofill_max_visible_datasets) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力の表示データセット上限 (autofill_max_visible_datasets) = ${_autofillmaxdatasets}（自動入力の表示データセット上限が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _autofillcompatpackages=$("$SETTINGS" get global autofill_compat_mode_allowed_packages 2>/dev/null)
  case "$_autofillcompatpackages" in
    ""|null)
      r_clear "自動入力の互換モード許可パッケージ (autofill_compat_mode_allowed_packages) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動入力の互換モード許可パッケージ (autofill_compat_mode_allowed_packages) = ${_autofillcompatpackages}（自動入力の互換モードが許可されたパッケージが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _signedconfigversion=$("$SETTINGS" get global signed_config_version 2>/dev/null)
  case "$_signedconfigversion" in
    ""|null)
      r_clear "署名済み設定のバージョン (signed_config_version) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "署名済み設定のバージョン (signed_config_version) = ${_signedconfigversion}（署名済み設定の適用バージョンが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _networkwatchlistlastreporttime=$("$SETTINGS" get global network_watchlist_last_report_time 2>/dev/null)
  case "$_networkwatchlistlastreporttime" in
    ""|null)
      r_clear "ネットワークウォッチリストの最終レポート時刻 (network_watchlist_last_report_time) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ネットワークウォッチリストの最終レポート時刻 (network_watchlist_last_report_time) = ${_networkwatchlistlastreporttime}（ネットワークウォッチリストの最終レポート時刻が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _wifibadgingthresholds=$("$SETTINGS" get global wifi_badging_thresholds 2>/dev/null)
  case "$_wifibadgingthresholds" in
    ""|null)
      r_clear "Wi-Fiスループットのバッジしきい値 (wifi_badging_thresholds) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fiスループットのバッジしきい値 (wifi_badging_thresholds) = ${_wifibadgingthresholds}（Wi-Fiスループットのバッジ（SD／HD等）しきい値が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _wifidisplaywpsconfig=$("$SETTINGS" get global wifi_display_wps_config 2>/dev/null)
  case "$_wifidisplaywpsconfig" in
    ""|null)
      r_clear "Wi-FiディスプレイのWPS設定 (wifi_display_wps_config) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-FiディスプレイのWPS設定 (wifi_display_wps_config) = ${_wifidisplaywpsconfig}（Wi-FiディスプレイのWPS設定方式が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _wifimigrationcompleted=$("$SETTINGS" get global wifi_migration_completed 2>/dev/null)
  case "$_wifimigrationcompleted" in
    ""|null)
      r_clear "Wi-Fi移行の完了状態 (wifi_migration_completed) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi移行の完了状態 (wifi_migration_completed) = ${_wifimigrationcompleted}（Wi-Fi設定の移行完了状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _euiccunsupportedcountries=$("$SETTINGS" get global euicc_unsupported_countries 2>/dev/null)
  case "$_euiccunsupportedcountries" in
    ""|null)
      r_clear "eUICC UIを表示しない国コード一覧 (euicc_unsupported_countries) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "eUICC UIを表示しない国コード一覧 (euicc_unsupported_countries) = ${_euiccunsupportedcountries}（eUICC UIを表示しない国コード一覧が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _carrierappwhitelist=$("$SETTINGS" get global carrier_app_whitelist 2>/dev/null)
  case "$_carrierappwhitelist" in
    ""|null)
      r_clear "キャリアアプリの許可リスト (carrier_app_whitelist) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "キャリアアプリの許可リスト (carrier_app_whitelist) = ${_carrierappwhitelist}（キャリアアプリの許可リストが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _multisimvoicecall=$("$SETTINGS" get global multi_sim_voice_call 2>/dev/null)
  case "$_multisimvoicecall" in
    ""|null)
      r_clear "マルチSIM音声通話の既定回線 (multi_sim_voice_call) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マルチSIM音声通話の既定回線 (multi_sim_voice_call) = ${_multisimvoicecall}（音声通話に使う回線の識別子が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _multisimsms=$("$SETTINGS" get global multi_sim_sms 2>/dev/null)
  case "$_multisimsms" in
    ""|null)
      r_clear "マルチSIM SMSの既定回線 (multi_sim_sms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マルチSIM SMSの既定回線 (multi_sim_sms) = ${_multisimsms}（SMSに使う回線の識別子が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _multisimdatacall=$("$SETTINGS" get global multi_sim_data_call 2>/dev/null)
  case "$_multisimdatacall" in
    ""|null)
      r_clear "マルチSIMデータ通信の既定回線 (multi_sim_data_call) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マルチSIMデータ通信の既定回線 (multi_sim_data_call) = ${_multisimdatacall}（データ通信に使う回線の識別子が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _multisimvoiceprompt=$("$SETTINGS" get global multi_sim_voice_prompt 2>/dev/null)
  case "$_multisimvoiceprompt" in
    ""|null)
      r_clear "マルチSIM音声通話の確認表示 (multi_sim_voice_prompt) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "マルチSIM音声通話の確認表示 (multi_sim_voice_prompt) = ${_multisimvoiceprompt}（通話時に回線確認を表示する設定が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _defaultsmdpplus=$("$SETTINGS" get global default_sm_dp_plus 2>/dev/null)
  case "$_defaultsmdpplus" in
    ""|null)
      r_clear "eSIMの既定SM-DP+サーバー (default_sm_dp_plus) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "eSIMの既定SM-DP+サーバー (default_sm_dp_plus) = ${_defaultsmdpplus}（eSIMプロファイル取得用の既定サーバーが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _euiccsupportedcountries=$("$SETTINGS" get global euicc_supported_countries 2>/dev/null)
  case "$_euiccsupportedcountries" in
    ""|null)
      r_clear "eUICC UIを表示する国コード一覧 (euicc_supported_countries) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "eUICC UIを表示する国コード一覧 (euicc_supported_countries) = ${_euiccsupportedcountries}（eUICC UIを表示する国コード一覧が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _cdmaroamingmode=$("$SETTINGS" get global roaming_settings 2>/dev/null)
  case "$_cdmaroamingmode" in
    ""|null)
      r_clear "CDMAローミングモード (roaming_settings) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "CDMAローミングモード (roaming_settings) = ${_cdmaroamingmode}（CDMAのローミングモードが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _mdcinitialmaxretry=$("$SETTINGS" get global mdc_initial_max_retry 2>/dev/null)
  case "$_mdcinitialmaxretry" in
    ""|null)
      r_clear "MDC初期接続の最大リトライ回数 (mdc_initial_max_retry) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "MDC初期接続の最大リトライ回数 (mdc_initial_max_retry) = ${_mdcinitialmaxretry}（モバイルデータ初期接続のリトライ回数が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _cdmacellbroadcastsms=$("$SETTINGS" get global cdma_cell_broadcast_sms 2>/dev/null)
  case "$_cdmacellbroadcastsms" in
    ""|null)
      r_clear "CDMAセルブロードキャストSMS (cdma_cell_broadcast_sms) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "CDMAセルブロードキャストSMS (cdma_cell_broadcast_sms) = ${_cdmacellbroadcastsms}（CDMAのセルブロードキャストSMS設定が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _subscriptionmode=$("$SETTINGS" get global subscription_mode 2>/dev/null)
  case "$_subscriptionmode" in
    ""|null)
      r_clear "CDMA加入モード (subscription_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "CDMA加入モード (subscription_mode) = ${_subscriptionmode}（CDMAの加入モードが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _deskdocksound=$("$SETTINGS" get global desk_dock_sound 2>/dev/null)
  case "$_deskdocksound" in
    ""|null)
      r_clear "デスクドック音 (desk_dock_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デスクドック音 (desk_dock_sound) = ${_deskdocksound}（デスクドック接続時の効果音ファイルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _deskundocksound=$("$SETTINGS" get global desk_undock_sound 2>/dev/null)
  case "$_deskundocksound" in
    ""|null)
      r_clear "デスクドック解除音 (desk_undock_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "デスクドック解除音 (desk_undock_sound) = ${_deskundocksound}（デスクドック解除時の効果音ファイルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _lowbatterysound=$("$SETTINGS" get global low_battery_sound 2>/dev/null)
  case "$_lowbatterysound" in
    ""|null)
      r_clear "低バッテリー音 (low_battery_sound) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "低バッテリー音 (low_battery_sound) = ${_lowbatterysound}（低バッテリー警告音のファイルが明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _lowbatterysoundtimeout=$("$SETTINGS" get global low_battery_sound_timeout 2>/dev/null)
  case "$_lowbatterysoundtimeout" in
    ""|null)
      r_clear "低バッテリー音のタイムアウト (low_battery_sound_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "低バッテリー音のタイムアウト (low_battery_sound_timeout) = ${_lowbatterysoundtimeout}（画面オフ後に低バッテリー音を消音するまでの時間が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _dynpowersavdisablethreshold=$("$SETTINGS" get global dynamic_power_savings_disable_threshold 2>/dev/null)
  case "$_dynpowersavdisablethreshold" in
    ""|null)
      r_clear "動的省電力の無効化しきい値 (dynamic_power_savings_disable_threshold) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "動的省電力の無効化しきい値 (dynamic_power_savings_disable_threshold) = ${_dynpowersavdisablethreshold}（動的省電力ヒントを無効化する電池レベルのしきい値が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _lowpowermodereminderenabled=$("$SETTINGS" get global low_power_mode_reminder_enabled 2>/dev/null)
  case "$_lowpowermodereminderenabled" in
    ""|null)
      r_clear "低電力モードのリマインダー (low_power_mode_reminder_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "低電力モードのリマインダー (low_power_mode_reminder_enabled) = ${_lowpowermodereminderenabled}（低電力モードの提案リマインダーの状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _lowpowerstickyautodisablelevel=$("$SETTINGS" get global low_power_sticky_auto_disable_level 2>/dev/null)
  case "$_lowpowerstickyautodisablelevel" in
    ""|null)
      r_clear "低電力スティッキーの自動無効化レベル (low_power_sticky_auto_disable_level) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "低電力スティッキーの自動無効化レベル (low_power_sticky_auto_disable_level) = ${_lowpowerstickyautodisablelevel}（スティッキーなバッテリーセーバーを自動で無効化する電池レベルのしきい値が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _lowpowerstickyautodisableenabled=$("$SETTINGS" get global low_power_sticky_auto_disable_enabled 2>/dev/null)
  case "$_lowpowerstickyautodisableenabled" in
    ""|null)
      r_clear "低電力スティッキーの自動無効化 (low_power_sticky_auto_disable_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "低電力スティッキーの自動無効化 (low_power_sticky_auto_disable_enabled) = ${_lowpowerstickyautodisableenabled}（電池レベル到達時にスティッキーなバッテリーセーバーを無効化する状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _requirepasswordtodecrypt=$("$SETTINGS" get global require_password_to_decrypt 2>/dev/null)
  case "$_requirepasswordtodecrypt" in
    ""|null)
      r_clear "復号時のパスワード要求 (require_password_to_decrypt) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "復号時のパスワード要求 (require_password_to_decrypt) = ${_requirepasswordtodecrypt}（起動時の復号にパスワードを要求する状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _safebootdisallowed=$("$SETTINGS" get global safe_boot_disallowed 2>/dev/null)
  case "$_safebootdisallowed" in
    ""|null)
      r_clear "セーフブートの禁止 (safe_boot_disallowed) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "セーフブートの禁止 (safe_boot_disallowed) = ${_safebootdisallowed}（セーフブートが禁止されている状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _lowpowertriggermax=$("$SETTINGS" get global low_power_trigger_level_max 2>/dev/null)
  case "$_lowpowertriggermax" in
    ""|null)
      r_clear "低電力モード起動レベルの上限 (low_power_trigger_level_max) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "低電力モード起動レベルの上限 (low_power_trigger_level_max) = ${_lowpowertriggermax}（バッテリーセーバーが起動する残量レベルの上限が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _lowpowerstandby=$("$SETTINGS" get global low_power_standby_enabled 2>/dev/null)
  case "$_lowpowerstandby" in
    ""|null)
      r_clear "低電力スタンバイ (low_power_standby_enabled) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "低電力スタンバイ (low_power_standby_enabled) = ${_lowpowerstandby}（低電力スタンバイの有効状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _lowpowersticky=$("$SETTINGS" get global low_power_sticky 2>/dev/null)
  case "$_lowpowersticky" in
    ""|null)
      r_clear "低電力モードのスティッキー (low_power_sticky) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "低電力モードのスティッキー (low_power_sticky) = ${_lowpowersticky}（充電後もバッテリーセーバーを維持する設定が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _autopowersave=$("$SETTINGS" get global automatic_power_save_mode 2>/dev/null)
  case "$_autopowersave" in
    ""|null)
      r_clear "自動節電モード (automatic_power_save_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "自動節電モード (automatic_power_save_mode) = ${_autopowersave}（バッテリー残量に応じて節電モードへ自動で切り替える設定が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _mutealarmringer=$("$SETTINGS" get global mute_alarm_stream_with_ringer_mode 2>/dev/null)
  case "$_mutealarmringer" in
    ""|null)
      r_clear "アラームストリームの着信音連動ミュート (mute_alarm_stream_with_ringer_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "アラームストリームの着信音連動ミュート (mute_alarm_stream_with_ringer_mode) = ${_mutealarmringer}（アラームストリームを着信音と連動してミュートする設定値が保存されています）" "CAT_DEV"
      ;;
  esac

  _moderinger=$("$SETTINGS" get global mode_ringer 2>/dev/null)
  case "$_moderinger" in
    ""|null)
      r_clear "着信音モード (mode_ringer) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "着信音モード (mode_ringer) = ${_moderinger}（着信音モードの内部状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _securefrp=$("$SETTINGS" get global secure_frp_mode 2>/dev/null)
  case "$_securefrp" in
    ""|null)
      r_clear "セキュアFRPモード (secure_frp_mode) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "セキュアFRPモード (secure_frp_mode) = ${_securefrp}（工場出荷時リセット保護（FRP）の制限モード状態が明示的に記録されています）" "CAT_DEV"
      ;;
  esac

  _locbgwhite=$("$SETTINGS" get global location_background_throttle_package_whitelist 2>/dev/null)
  case "$_locbgwhite" in
    ""|null)
      r_clear "位置情報バックグラウンドスロットルの許可リスト (location_background_throttle_package_whitelist) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "位置情報バックグラウンドスロットルの許可リスト (location_background_throttle_package_whitelist) = ${_locbgwhite}（位置情報のバックグラウンドスロットルが適用されないパッケージが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _locignorewhite=$("$SETTINGS" get global location_ignore_settings_package_whitelist 2>/dev/null)
  case "$_locignorewhite" in
    ""|null)
      r_clear "位置情報設定を無視できる許可リスト (location_ignore_settings_package_whitelist) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "位置情報設定を無視できる許可リスト (location_ignore_settings_package_whitelist) = ${_locignorewhite}（位置情報設定がオフでも位置情報を取得できるパッケージが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _useblastvr=$("$SETTINGS" get global use_blast_adapter_vr 2>/dev/null)
  case "$_useblastvr" in
    ""|null)
      r_clear "VR用BLASTアダプターの使用 (use_blast_adapter_vr) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "VR用BLASTアダプターの使用 (use_blast_adapter_vr) = ${_useblastvr}（VR向けBLASTアダプターの使用が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _showtaredev=$("$SETTINGS" get global show_tare_developer_options 2>/dev/null)
  case "$_showtaredev" in
    ""|null)
      r_clear "TARE開発者オプションの表示 (show_tare_developer_options) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "TARE開発者オプションの表示 (show_tare_developer_options) = ${_showtaredev}（TARE開発者オプションの表示が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _showtempwarning=$("$SETTINGS" get global show_temperature_warning 2>/dev/null)
  case "$_showtempwarning" in
    ""|null)
      r_clear "温度警告の表示 (show_temperature_warning) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "温度警告の表示 (show_temperature_warning) = ${_showtempwarning}（端末の温度警告表示が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _showusbtempalarm=$("$SETTINGS" get global show_usb_temperature_alarm 2>/dev/null)
  case "$_showusbtempalarm" in
    ""|null)
      r_clear "USB温度アラームの表示 (show_usb_temperature_alarm) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "USB温度アラームの表示 (show_usb_temperature_alarm) = ${_showusbtempalarm}（USB接続時の温度アラーム表示が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _peakrefreshrate=$("$SETTINGS" get global peak_refresh_rate 2>/dev/null)
  case "$_peakrefreshrate" in
    ""|null)
      r_clear "ピークリフレッシュレート (peak_refresh_rate) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ピークリフレッシュレート (peak_refresh_rate) = ${_peakrefreshrate}（ユーザーが選択したピークリフレッシュレートが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _minrefreshrate=$("$SETTINGS" get global min_refresh_rate 2>/dev/null)
  case "$_minrefreshrate" in
    ""|null)
      r_clear "最小リフレッシュレート (min_refresh_rate) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "最小リフレッシュレート (min_refresh_rate) = ${_minrefreshrate}（ユーザーが選択した最小リフレッシュレートが明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _fpsdivisor=$("$SETTINGS" get global fps_divisor 2>/dev/null)
  case "$_fpsdivisor" in
    ""|null)
      r_clear "FPS低減係数 (fps_divisor) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "FPS低減係数 (fps_divisor) = ${_fpsdivisor}（実験用のFPS低減係数が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _displaypanellpm=$("$SETTINGS" get global display_panel_lpm 2>/dev/null)
  case "$_displaypanellpm" in
    ""|null)
      r_clear "ディスプレイパネル低電力モード (display_panel_lpm) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ディスプレイパネル低電力モード (display_panel_lpm) = ${_displaypanellpm}（ディスプレイパネルの低電力モードの有効状態が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _sysstoragemaxbytes=$("$SETTINGS" get global sys_storage_threshold_max_bytes 2>/dev/null)
  case "$_sysstoragemaxbytes" in
    ""|null)
      r_clear "ストレージ不足判定の上限バイト数 (sys_storage_threshold_max_bytes) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ストレージ不足判定の上限バイト数 (sys_storage_threshold_max_bytes) = ${_sysstoragemaxbytes}（ストレージ不足判定のしきい値の上限（バイト）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _sysstoragefullbytes=$("$SETTINGS" get global sys_storage_full_threshold_bytes 2>/dev/null)
  case "$_sysstoragefullbytes" in
    ""|null)
      r_clear "ストレージ満杯判定のバイト数 (sys_storage_full_threshold_bytes) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ストレージ満杯判定のバイト数 (sys_storage_full_threshold_bytes) = ${_sysstoragefullbytes}（ストレージ満杯を判定する空き容量（バイト）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _diskfreechange=$("$SETTINGS" get global disk_free_change_reporting_threshold 2>/dev/null)
  case "$_diskfreechange" in
    ""|null)
      r_clear "空き容量変化の報告しきい値 (disk_free_change_reporting_threshold) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "空き容量変化の報告しきい値 (disk_free_change_reporting_threshold) = ${_diskfreechange}（空き容量の変化を報告するしきい値（バイト）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _sysstoragethreshpct=$("$SETTINGS" get global sys_storage_threshold_percentage 2>/dev/null)
  case "$_sysstoragethreshpct" in
    ""|null)
      r_clear "ストレージ不足判定の割合 (sys_storage_threshold_percentage) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ストレージ不足判定の割合 (sys_storage_threshold_percentage) = ${_sysstoragethreshpct}（端末のストレージ不足を判定する空き容量の割合（%）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _dropboxquota=$("$SETTINGS" get global dropbox_quota_kb 2>/dev/null)
  case "$_dropboxquota" in
    ""|null)
      r_clear "Dropboxのクォータ容量 (dropbox_quota_kb) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Dropboxのクォータ容量 (dropbox_quota_kb) = ${_dropboxquota}（システムのDropboxが使用できる容量上限（KB）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _dropboxquotapct=$("$SETTINGS" get global dropbox_quota_percent 2>/dev/null)
  case "$_dropboxquotapct" in
    ""|null)
      r_clear "Dropboxのクォータ割合 (dropbox_quota_percent) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Dropboxのクォータ割合 (dropbox_quota_percent) = ${_dropboxquotapct}（システムのDropboxが使用できる容量割合（%）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _dropboxage=$("$SETTINGS" get global dropbox_age_seconds 2>/dev/null)
  case "$_dropboxage" in
    ""|null)
      r_clear "Dropboxの保持期間 (dropbox_age_seconds) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Dropboxの保持期間 (dropbox_age_seconds) = ${_dropboxage}（システムのDropboxへ記録したログを保持する期間（秒）が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _dropboxmax=$("$SETTINGS" get global dropbox_max_files 2>/dev/null)
  case "$_dropboxmax" in
    ""|null)
      r_clear "Dropboxの最大ファイル数 (dropbox_max_files) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Dropboxの最大ファイル数 (dropbox_max_files) = ${_dropboxmax}（システムのDropboxへ記録するログファイルの最大数が明示的に記録されている開発者向け設定です）" "CAT_DEV"
      ;;
  esac

  _wifip2pname=$("$SETTINGS" get global wifi_p2p_device_name 2>/dev/null)
  case "$_wifip2pname" in
    ""|null)
      r_clear "Wi-Fi P2P端末名 (wifi_p2p_device_name) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "Wi-Fi P2P端末名 (wifi_p2p_device_name) = ${_wifip2pname}（Wi-Fi Directで表示される端末名が明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _webviewprovider=$("$SETTINGS" get global webview_provider 2>/dev/null)
  case "$_webviewprovider" in
    ""|null)
      r_clear "WebViewプロバイダ (webview_provider) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "WebViewプロバイダ (webview_provider) = ${_webviewprovider}（WebViewの実装プロバイダが明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _netpref=$("$SETTINGS" get global network_preference 2>/dev/null)
  case "$_netpref" in
    ""|null)
      r_clear "ネットワーク優先設定 (network_preference) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "ネットワーク優先設定 (network_preference) = ${_netpref}（使用するネットワークの優先設定が明示的に記録されている設定です）" "CAT_DEV"
      ;;
  esac

  _tetherdunapn=$("$SETTINGS" get global tether_dun_apn 2>/dev/null)
  case "$_tetherdunapn" in
    ""|null)
      r_clear "テザリングDUN APN (tether_dun_apn) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "テザリングDUN APN (tether_dun_apn) = ${_tetherdunapn}（テザリング用DUN APNがAPNデータベースの値を上書きする設定です）" "CAT_DEV"
      ;;
  esac

  _ntpserver=$("$SETTINGS" get global ntp_server 2>/dev/null)
  case "$_ntpserver" in
    ""|null)
      r_clear "NTPサーバー (ntp_server) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "NTPサーバー (ntp_server) = ${_ntpserver}（時刻同期に使うNTPサーバーが明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _ntptimeout=$("$SETTINGS" get global ntp_timeout 2>/dev/null)
  case "$_ntptimeout" in
    ""|null)
      r_clear "NTPタイムアウト (ntp_timeout) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "NTPタイムアウト (ntp_timeout) = ${_ntptimeout}（NTPサーバーの応答待ちタイムアウト（ミリ秒）が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _dnsvalid=$("$SETTINGS" get global dns_resolver_sample_validity_seconds 2>/dev/null)
  case "$_dnsvalid" in
    ""|null)
      r_clear "DNSリゾルバのサンプル有効期間 (dns_resolver_sample_validity_seconds) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "DNSリゾルバのサンプル有効期間 (dns_resolver_sample_validity_seconds) = ${_dnsvalid}（DNSリゾルバの統計サンプルの有効期間（秒）が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _dnsthresh=$("$SETTINGS" get global dns_resolver_success_threshold_percent 2>/dev/null)
  case "$_dnsthresh" in
    ""|null)
      r_clear "DNSリゾルバの成功しきい値 (dns_resolver_success_threshold_percent) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "DNSリゾルバの成功しきい値 (dns_resolver_success_threshold_percent) = ${_dnsthresh}（DNSリゾルバの成功しきい値（パーセント）が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _dnsmin=$("$SETTINGS" get global dns_resolver_min_samples 2>/dev/null)
  case "$_dnsmin" in
    ""|null)
      r_clear "DNSリゾルバの最小サンプル数 (dns_resolver_min_samples) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "DNSリゾルバの最小サンプル数 (dns_resolver_min_samples) = ${_dnsmin}（DNSリゾルバの統計サンプルの最小数が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _dnsmax=$("$SETTINGS" get global dns_resolver_max_samples 2>/dev/null)
  case "$_dnsmax" in
    ""|null)
      r_clear "DNSリゾルバの最大サンプル数 (dns_resolver_max_samples) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "DNSリゾルバの最大サンプル数 (dns_resolver_max_samples) = ${_dnsmax}（DNSリゾルバの統計サンプルの最大数が明示的に設定されている設定です）" "CAT_DEV"
      ;;
  esac

  _mobdata=$("$SETTINGS" get global mobile_data_always_on 2>/dev/null)
  case "$_mobdata" in
    1)
      r_hit "モバイルデータを常にオン (mobile_data_always_on) = 1（有効です。Wi-Fi接続中もモバイルデータをアクティブに保つ設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "モバイルデータを常にオン (mobile_data_always_on) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "モバイルデータを常にオン (mobile_data_always_on): 値が取得できませんでした"
      ;;
  esac

  _wifiverbose=$("$SETTINGS" get global wifi_verbose_logging_enabled 2>/dev/null)
  case "$_wifiverbose" in
    1)
      r_hit "Wi-Fiの詳細ログ (wifi_verbose_logging_enabled) = 1（有効です。Wi-Fiの詳細なログ記録が有効な設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "Wi-Fiの詳細ログ (wifi_verbose_logging_enabled) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "Wi-Fiの詳細ログ (wifi_verbose_logging_enabled): 値が取得できませんでした"
      ;;
  esac

  _forceext=$("$SETTINGS" get global force_allow_on_external 2>/dev/null)
  case "$_forceext" in
    1)
      r_hit "外部ストレージへの書き込みを強制許可 (force_allow_on_external) = 1（有効です。全てのアプリが外部ストレージへ配置可能になる設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "外部ストレージへの書き込みを強制許可 (force_allow_on_external) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "外部ストレージへの書き込みを強制許可 (force_allow_on_external): 値が取得できませんでした"
      ;;
  esac

  _gpulayerapp=$("$SETTINGS" get global gpu_debug_layer_app 2>/dev/null)
  case "$_gpulayerapp" in
    ""|null)
      r_clear "GPUデバッグレイヤーアプリ (gpu_debug_layer_app) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "GPUデバッグレイヤーアプリ (gpu_debug_layer_app) = ${_gpulayerapp}（GPUデバッグレイヤーの探索対象アプリが指定されています）" "CAT_DEV"
      ;;
  esac

  _bugreport=$("$SETTINGS" get global bugreport_in_power_menu 2>/dev/null)
  case "$_bugreport" in
    1)
      r_hit "電源メニューのバグレポート (bugreport_in_power_menu) = 1（有効です。電源メニューにバグレポート取得が追加されている設定です）" "CAT_DEV"
      ;;
    0)
      r_clear "電源メニューのバグレポート (bugreport_in_power_menu) = 0（無効です）" "CAT_DEV"
      ;;
    *)
      r_unknown "電源メニューのバグレポート (bugreport_in_power_menu): 値が取得できませんでした"
      ;;
  esac

  _gpulayers=$("$SETTINGS" get global gpu_debug_layers 2>/dev/null)
  case "$_gpulayers" in
    ""|null)
      r_clear "GPUデバッグレイヤー (gpu_debug_layers) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "GPUデバッグレイヤー (gpu_debug_layers) = ${_gpulayers}（読み込むGPUデバッグレイヤーが指定されています）" "CAT_DEV"
      ;;
  esac

  _gpulayersgles=$("$SETTINGS" get global gpu_debug_layers_gles 2>/dev/null)
  case "$_gpulayersgles" in
    ""|null)
      r_clear "GLES用GPUデバッグレイヤー (gpu_debug_layers_gles) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "GLES用GPUデバッグレイヤー (gpu_debug_layers_gles) = ${_gpulayersgles}（GLES向けに読み込むGPUデバッグレイヤーが指定されています）" "CAT_DEV"
      ;;
  esac

  _updtdriver=$("$SETTINGS" get global updatable_driver_all_apps 2>/dev/null)
  case "$_updtdriver" in
    1|2|3)
      r_hit "更新可能グラフィックスドライバーの全アプリ設定 (updatable_driver_all_apps) = ${_updtdriver}（既定（0）以外のドライバーが全アプリに指定されています）" "CAT_DEV"
      ;;
    0)
      r_clear "更新可能グラフィックスドライバーの全アプリ設定 (updatable_driver_all_apps) = 0（既定です）" "CAT_DEV"
      ;;
    *)
      r_unknown "更新可能グラフィックスドライバーの全アプリ設定 (updatable_driver_all_apps): 値が取得できませんでした"
      ;;
  esac

  _updtoptin=$("$SETTINGS" get global updatable_driver_production_opt_in_apps 2>/dev/null)
  case "$_updtoptin" in
    ""|null)
      r_clear "更新可能ドライバーの本番オプトインアプリ (updatable_driver_production_opt_in_apps) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "更新可能ドライバーの本番オプトインアプリ (updatable_driver_production_opt_in_apps) = ${_updtoptin}（更新可能ドライバーの本番ビルドへオプトインしたアプリが指定されています）" "CAT_DEV"
      ;;
  esac

  _angleselpkgs=$("$SETTINGS" get global angle_gl_driver_selection_pkgs 2>/dev/null)
  case "$_angleselpkgs" in
    ""|null)
      r_clear "グラフィックスドライバー選択対象アプリ (angle_gl_driver_selection_pkgs) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グラフィックスドライバー選択対象アプリ (angle_gl_driver_selection_pkgs) = ${_angleselpkgs}（グラフィックスドライバーの選択が指定されたアプリがあります）" "CAT_DEV"
      ;;
  esac

  _updtoptout=$("$SETTINGS" get global updatable_driver_production_opt_out_apps 2>/dev/null)
  case "$_updtoptout" in
    ""|null)
      r_clear "更新可能ドライバーの本番オプトアウトアプリ (updatable_driver_production_opt_out_apps) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "更新可能ドライバーの本番オプトアウトアプリ (updatable_driver_production_opt_out_apps) = ${_updtoptout}（更新可能ドライバーの本番ビルドをオプトアウトしたアプリが指定されています）" "CAT_DEV"
      ;;
  esac

  _angleselvals=$("$SETTINGS" get global angle_gl_driver_selection_values 2>/dev/null)
  case "$_angleselvals" in
    ""|null)
      r_clear "グラフィックスドライバー選択値 (angle_gl_driver_selection_values) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "グラフィックスドライバー選択値 (angle_gl_driver_selection_values) = ${_angleselvals}（グラフィックスドライバーの選択値が指定されています）" "CAT_DEV"
      ;;
  esac

  _updtprein=$("$SETTINGS" get global updatable_driver_prerelease_opt_in_apps 2>/dev/null)
  case "$_updtprein" in
    ""|null)
      r_clear "更新可能ドライバーのプレリリースオプトインアプリ (updatable_driver_prerelease_opt_in_apps) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "更新可能ドライバーのプレリリースオプトインアプリ (updatable_driver_prerelease_opt_in_apps) = ${_updtprein}（更新可能ドライバーのプレリリースビルドへオプトインしたアプリが指定されています）" "CAT_DEV"
      ;;
  esac

  _updtdeny=$("$SETTINGS" get global updatable_driver_production_denylist 2>/dev/null)
  case "$_updtdeny" in
    ""|null)
      r_clear "更新可能ドライバーの本番拒否リスト (updatable_driver_production_denylist) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "更新可能ドライバーの本番拒否リスト (updatable_driver_production_denylist) = ${_updtdeny}（更新可能ドライバーの本番ビルドの使用が禁止されたアプリが指定されています）" "CAT_DEV"
      ;;
  esac

  _updtdenys=$("$SETTINGS" get global updatable_driver_production_denylists 2>/dev/null)
  case "$_updtdenys" in
    ""|null)
      r_clear "更新可能ドライバーのバージョン別本番拒否リスト (updatable_driver_production_denylists) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "更新可能ドライバーのバージョン別本番拒否リスト (updatable_driver_production_denylists) = ${_updtdenys}（更新可能ドライバーのバージョン別の本番拒否リストが指定されています）" "CAT_DEV"
      ;;
  esac

  _updtallow=$("$SETTINGS" get global updatable_driver_production_allowlist 2>/dev/null)
  case "$_updtallow" in
    ""|null)
      r_clear "更新可能ドライバーの本番許可リスト (updatable_driver_production_allowlist) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "更新可能ドライバーの本番許可リスト (updatable_driver_production_allowlist) = ${_updtallow}（更新可能ドライバーの本番ビルドの使用が許可されたアプリが指定されています）" "CAT_DEV"
      ;;
  esac

  _updtsphal=$("$SETTINGS" get global updatable_driver_sphal_libraries 2>/dev/null)
  case "$_updtsphal" in
    ""|null)
      r_clear "更新可能ドライバーのSPHALライブラリ (updatable_driver_sphal_libraries) は設定されていません" "CAT_DEV"
      ;;
    *)
      r_hit "更新可能ドライバーのSPHALライブラリ (updatable_driver_sphal_libraries) = ${_updtsphal}（更新可能ドライバーからアクセスできるSPHALライブラリが指定されています）" "CAT_DEV"
      ;;
  esac
fi

# OEM ロック解除の許可状態（開発者オプションの「OEM ロック解除」に対応するプロパティ）
if [ -z "$GETPROP" ]; then
  r_unknown "OEMロック解除 (sys.oem_unlock_allowed): getprop が使えないため確認できませんでした"
else
  _oem=$(prop sys.oem_unlock_allowed)
  case "$_oem" in
    1)
      r_hit "OEMロック解除 (sys.oem_unlock_allowed) = 1（許可されています。ブートローダー解除の下準備が有効な状態です）" "CAT_DEV"
      ;;
    0)
      r_clear "OEMロック解除 (sys.oem_unlock_allowed) = 0（許可されていません）" "CAT_DEV"
      ;;
    "")
      r_unknown "OEMロック解除 (sys.oem_unlock_allowed): 値が取得できませんでした"
      ;;
    *)
      r_info "OEMロック解除 (sys.oem_unlock_allowed) = ${_oem}"
      ;;
  esac
fi
p ""

# ---------------------------------------------------------------------------
# 6. busybox / システム改変の痕跡
# ---------------------------------------------------------------------------

p "■ 6. busybox とシステム改変の痕跡"

_bb=$(command -v busybox 2>/dev/null)
if [ -z "$_bb" ]; then
  for _path in /system/xbin/busybox /system/bin/busybox; do
    if [ "$(path_state "$_path")" = "exists" ]; then
      _bb="$_path"
    fi
  done
fi
if [ -n "$_bb" ]; then
  r_info "busybox: ${_bb} にあります（busybox の存在だけでは root の証拠にはなりません）"
else
  r_info "busybox: 見つかりませんでした"
fi

# マウント状態（/ と /system の overlay / /system の rw を確認）
# テスト用に ROOTDIAG_MOUNTS でマウント情報ファイルを差し替え可能
MOUNTS_FILE=${ROOTDIAG_MOUNTS:-/proc/mounts}
_mnt_state="unknown"
_mnt_detail=""
if [ -r "$MOUNTS_FILE" ]; then
  _mnt_state="clear"
  while read -r _src _dst _type _opts _rest; do
    case "$_dst" in
      /|/system)
        if [ "$_type" = "overlay" ]; then
          _mnt_state="hit"
          _mnt_detail="${_dst} に overlay マウントがあります"
        fi
        if [ "$_dst" = "/system" ]; then
          case ",${_opts}," in
            *,rw,*)
              _mnt_state="hit"
              _mnt_detail="/system が読み書き可能（rw）でマウントされています"
              ;;
          esac
        fi
        ;;
    esac
  done < "$MOUNTS_FILE"
fi

case "$_mnt_state" in
  hit)
    r_hit "マウント状態: ${_mnt_detail}" "CAT_SYSTEM"
    ;;
  clear)
    r_clear "マウント状態: /system の rw マウントや overlay は見つかりませんでした" "CAT_SYSTEM"
    ;;
  *)
    r_unknown "マウント状態: /proc/mounts が読めないため確認できませんでした"
    ;;
esac
p ""

# ---------------------------------------------------------------------------
# 7. Play Integrity / SafetyNet
# ---------------------------------------------------------------------------

p "■ 7. Play Integrity / SafetyNet"
r_unknown "Play Integrity / SafetyNet: 端末側だけでは確定できません（判定は Google のサーバー側で行われます）。このツールの項目がすべて「なし」でも、サーバー側の判定で弾かれることはあります"
p ""

# ---------------------------------------------------------------------------
# 8. Google サービスと DRM（Issue #3）
# ---------------------------------------------------------------------------

p "■ 8. Google サービスと DRM"

if [ -n "$PM" ]; then
  _gms_list=$("$PM" list packages 2>/dev/null)
else
  _gms_list=""
fi
if [ -n "$_gms_list" ]; then
  _gms_found=""
  _gms_missing=""
  for _pair in "com.google.android.gms|Google Play 開発者サービス" "com.google.android.gsf|Google Services Framework" "com.android.vending|Play ストア"; do
    _pkg=${_pair%%|*}
    _label=${_pair#*|}
    _has=0
    for _installed in $_gms_list; do
      if [ "$_installed" = "package:${_pkg}" ]; then
        _has=1
      fi
    done
    if [ "$_has" = "1" ]; then
      _gms_found="${_gms_found} ${_label}"
    else
      _gms_missing="${_gms_missing} ${_label}"
    fi
  done
  if [ -n "$_gms_found" ]; then
    r_info "Google サービス: あります →${_gms_found}（パッケージ名の確認のみ。本物GMSかmicroGかはこの方法では区別できません）"
  fi
  if [ -n "$_gms_missing" ]; then
    r_info "Google サービス: 見つかりません →${_gms_missing}（GMS非搭載環境の可能性があります。銀行アプリ等が前提にする場合は未充足の候補です）"
  fi
else
  r_unknown "Google サービス: pm コマンドが使えないため確認できませんでした"
fi
r_unknown "Widevine セキュリティレベル (L1/L3): シェルからは判定できません（端末内の MediaDrm による判定が必要なため、アプリ版での確認項目です）"
p ""

# ---------------------------------------------------------------------------
# 9. カスタムROM / aftermarket build の痕跡
# ---------------------------------------------------------------------------

p "■ 9. カスタムROM / aftermarket build の痕跡"

_rom_found=""
_rom_props_ok=0
_rom_pm_ok=0
if [ -n "$GETPROP" ]; then
  _rom_props_ok=1
  for _rom_prop in ro.lineage.version ro.mod.version ro.cm.version; do
    _rom_value=$(prop "$_rom_prop")
    if [ -n "$_rom_value" ]; then
      _rom_found="${_rom_found} ${_rom_prop}=${_rom_value}"
    fi
  done
fi

if [ -n "$PM" ]; then
  _rom_pkg_list=$("$PM" list packages 2>/dev/null)
  if [ -n "$_rom_pkg_list" ]; then
    _rom_pm_ok=1
    for _rom_installed in $_rom_pkg_list; do
      case "$_rom_installed" in
        package:org.lineageos.*|package:com.cyanogenmod.*)
          _rom_found="${_rom_found} ${_rom_installed#package:}"
          ;;
      esac
    done
  fi
fi

if [ -n "$_rom_found" ]; then
  r_hit "カスタムROMの痕跡:${_rom_found}" "CAT_ROM"
elif [ "$_rom_props_ok" = "0" ] || [ "$_rom_pm_ok" = "0" ]; then
  r_unknown "カスタムROMの痕跡: getprop または pm が使えず確認できませんでした"
else
  r_clear "カスタムROMの痕跡: 既知のプロパティ・パッケージは見つかりませんでした" "CAT_ROM"
fi
p ""

# ---------------------------------------------------------------------------
# 10. Frida / 動的インストルメンテーション
# ---------------------------------------------------------------------------

p "■ 10. Frida / 動的インストルメンテーション"
_instr_hit=0
_instr_unknown=0
_instr_found=""
_instr_denied=0
# テスト用に検索パスと TCP 情報ファイルを差し替え可能
FRIDA_PATHS=${ROOTDIAG_FRIDA_PATHS:-"/data/local/tmp/frida-server /data/local/tmp/frida-agent /data/local/tmp/frida-agent.so /data/local/bin/frida-server /data/local/bin/frida-agent /data/local/bin/frida-agent.so /data/local/xbin/frida-server /data/local/xbin/frida-agent /data/local/xbin/frida-agent.so /system/bin/frida-server /system/bin/frida-agent /system/bin/frida-agent.so /system/xbin/frida-server /system/xbin/frida-agent /system/xbin/frida-agent.so"}
for _path in $FRIDA_PATHS; do
  case "$(path_state "$_path")" in
    exists) _instr_found="${_instr_found} ${_path}" ;;
    denied) _instr_denied=1 ;;
  esac
done
if [ -n "$_instr_found" ]; then
  r_hit "Frida ファイル:${_instr_found}"
  _instr_hit=1
elif [ "$_instr_denied" = 1 ]; then
  r_unknown "Frida ファイル: 権限不足で確認できない場所がありました"
  _instr_unknown=1
else
  r_clear "Frida ファイル: 主要な配置場所には見つかりませんでした"
fi

_instr_found=""
for _cmd in frida frida-ps objection; do
  _cp=$(find_cmd "$_cmd")
  [ -z "$_cp" ] || _instr_found="${_instr_found} ${_cmd}(${_cp})"
done
if [ -n "$_instr_found" ]; then
  r_hit "動的インストルメンテーションコマンド:${_instr_found}"
  _instr_hit=1
else
  r_clear "動的インストルメンテーションコマンド: 見つかりませんでした"
fi

_ps=$(find_cmd ps)
_proc_found=""
_proc_seen=0
if [ -n "$_ps" ] && _processes=$("$_ps" -A -o comm 2>/dev/null) && [ -n "$_processes" ]; then
  for _proc in $_processes; do
    case "$_proc" in
      COMMAND|COMM|comm) continue ;;
    esac
    _proc_seen=1
    case "$_proc" in
      *[fF][rR][iI][dD][aA]*|*[oO][bB][jJ][eE][cC][tT][iI][oO][nN]*)
        _proc_found="${_proc_found} ${_proc}" ;;
    esac
  done
fi
if [ -n "$_proc_found" ]; then
  r_hit "動的インストルメンテーションプロセス:${_proc_found}"
  _instr_hit=1
elif [ "$_proc_seen" = 1 ]; then
  r_clear "動的インストルメンテーションプロセス: 見つかりませんでした"
else
  r_unknown "動的インストルメンテーションプロセス: 一覧を取得できませんでした"
  _instr_unknown=1
fi

TCP_FILE=${ROOTDIAG_TCP_FILE:-/proc/net/tcp}
_tcp_state=$(
  (
    read -r _h1 _h2 _h3 _h4 _rest || exit 1
    [ "$_h1 $_h2 $_h3 $_h4" = "sl local_address rem_address st" ] || exit 1
    while read -r _slot _local _remote _state _rest; do
      case "$_local" in
        *:????) : ;;
        *) exit 1 ;;
      esac
      case "$_local:$_state" in
        *:69[Aa]2:0[Aa]) printf '%s\n' hit; exit 0 ;;
      esac
    done
    printf '%s\n' clear
  ) 2>/dev/null < "$TCP_FILE"
)
case "$_tcp_state" in
  hit)
    r_hit "Frida 既定 TCP ポート 27042: リスナーが見つかりました（Frida とは限りません）"
    _instr_hit=1 ;;
  clear) r_clear "Frida 既定 TCP ポート 27042: リスナーは見つかりませんでした" ;;
  *)
    r_unknown "Frida 既定 TCP ポート 27042: /proc/net/tcp を確認できませんでした"
    _instr_unknown=1 ;;
esac
if [ "$_instr_hit" = 1 ]; then
  cat_update CAT_INSTRUMENTATION hit
elif [ "$_instr_unknown" = 0 ]; then
  cat_update CAT_INSTRUMENTATION clear
fi
p ""

# ---------------------------------------------------------------------------
# 切り分けサマリ
# ---------------------------------------------------------------------------

p "================================================================"
p " 切り分けサマリ"
p "================================================================"
p "集計: 検出あり ${N_HIT}件 / なし ${N_CLEAR}件 / 未確認 ${N_UNKNOWN}件 / 情報 ${N_INFO}件"
p ""

cat_line() {
  # $1=表示名 $2=カテゴリ変数名 $3=検出あり時の説明 $4=なし時の説明
  eval "_st=\$$2"
  case "$_st" in
    hit)
      p "- ${1}: 【検出あり】${3}"
      ;;
    clear)
      p "- ${1}: 【なし】${4}"
      ;;
    *)
      p "- ${1}: 【未確認】この環境では判定できませんでした（権限や道具の制限）"
      ;;
  esac
}

cat_line "suバイナリ系" "CAT_SU" \
  "su の存在を直接探すタイプのチェックで引っかかりやすい状態です" \
  "su を探すタイプのチェックでは目立ちにくい状態です"
cat_line "ルート管理アプリ系" "CAT_MGR" \
  "ルート管理アプリや関連ツールの痕跡を探すチェックで引っかかりやすい状態です" \
  "既知の管理アプリ・痕跡は見つかりませんでした"
cat_line "ブート状態（Verified Boot）系" "CAT_BOOT" \
  "ブートローダーのアンロックや検証状態を見るチェックで引っかかりやすい状態です" \
  "ブート状態は純正に近い値でした"
cat_line "ビルド属性系" "CAT_BUILD" \
  "test-keys や debuggable など、ビルドの属性を見るチェックで引っかかりやすい状態です" \
  "ビルド属性は量産向けビルドの値でした"
cat_line "SELinux系" "CAT_SELINUX" \
  "SELinux が Permissive のため、このチェックで引っかかりやすい状態です" \
  "SELinux は Enforcing でした"
cat_line "システム改変系" "CAT_SYSTEM" \
  "/system のマウント状態を見るチェックで引っかかりやすい状態です" \
  "/system のマウント状態に改変の痕跡は見つかりませんでした"
cat_line "開発者向け設定系" "CAT_DEV" \
  "開発者オプションや USBデバッグの有効化を見るチェックで引っかかることがあります" \
  "開発者向け設定は無効でした"
cat_line "カスタムROM系" "CAT_ROM" \
  "カスタムROM固有のプロパティやパッケージ名が見えています" \
  "既知のカスタムROM固有の痕跡は見つかりませんでした"
cat_line "動的インストルメンテーション系" "CAT_INSTRUMENTATION" \
  "Frida などの痕跡を探すチェックで引っかかることがあります" \
  "確認した範囲に Frida などの痕跡は見つかりませんでした"
p "- Play Integrity / SafetyNet系: 【未確認】端末側では判定できません（サーバー側判定）"
p ""
p "※ この結果は「端末の何が見えているか」の切り分け用です。"
p "※ アプリごとの判定ロジックは非公開のため、最終的な可否は保証できません。"
p "※ rootdiag は診断専用ツールです。検知の回避・隠蔽は行いません。"

if [ -n "$SAVE_FILE" ]; then
  printf '結果を保存しました: %s\n' "$SAVE_FILE"
fi

# ---------------------------------------------------------------------------
# JSON レポート書き出し（--json 指定時）
# ---------------------------------------------------------------------------

if [ -n "$JSON_FILE" ]; then
  {
    printf '{\n'
    printf '  "tool": "rootdiag",\n'
    printf '  "version": "%s",\n' "$(json_escape "$VERSION")"
    printf '  "generated_at": "%s",\n' "$(json_escape "$_now")"
    printf '  "device": {\n'
    printf '    "manufacturer": "%s",\n' "$(json_escape "$_maker")"
    printf '    "model": "%s",\n' "$(json_escape "$_model")"
    printf '    "android_version": "%s",\n' "$(json_escape "$_rel")"
    printf '    "build_id": "%s"\n' "$(json_escape "$_bid")"
    printf '  },\n'
    printf '  "counts": {"hit": %s, "clear": %s, "unknown": %s, "info": %s},\n' "$N_HIT" "$N_CLEAR" "$N_UNKNOWN" "$N_INFO"
    printf '  "categories": {\n'
    printf '    "su": "%s",\n' "$CAT_SU"
    printf '    "root_manager": "%s",\n' "$CAT_MGR"
    printf '    "boot": "%s",\n' "$CAT_BOOT"
    printf '    "build": "%s",\n' "$CAT_BUILD"
    printf '    "selinux": "%s",\n' "$CAT_SELINUX"
    printf '    "system": "%s",\n' "$CAT_SYSTEM"
    printf '    "developer": "%s",\n' "$CAT_DEV"
    printf '    "custom_rom": "%s",\n' "$CAT_ROM"
    printf '    "instrumentation": "%s",\n' "$CAT_INSTRUMENTATION"
    printf '    "play_integrity": "unknown"\n'
    printf '  },\n'
    printf '  "checks": [\n'
    if [ -n "$JSON_CHECKS" ]; then
      printf '%s\n' "$JSON_CHECKS"
    fi
    printf '  ]\n'
    printf '}\n'
  } > "$JSON_FILE" 2>/dev/null
  if [ -s "$JSON_FILE" ]; then
    printf 'JSONを保存しました: %s\n' "$JSON_FILE"
  else
    printf '警告: %s へのJSON書き込みに失敗しました\n' "$JSON_FILE" >&2
  fi
fi

exit 0
