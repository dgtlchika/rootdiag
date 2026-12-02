package com.dgtlchika.rootdiag;

import android.content.ContentResolver;
import android.content.Context;
import android.content.pm.PackageManager;
import android.media.MediaDrm;
import android.os.Build;
import android.provider.Settings;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.lang.reflect.Method;
import java.security.KeyPairGenerator;
import java.security.KeyStore;
import java.security.SecureRandom;
import java.security.cert.Certificate;
import java.security.cert.X509Certificate;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.concurrent.TimeUnit;

/**
* rootdiag 診断エンジン（シェル版 rootdiag.sh のアプリ移植）。
*
* 読み取り専用のチェックだけを行う。検知の回避・隠蔽は一切しない。
* 通常のアプリ権限で取れる範囲だけを確認し、取れない項目は「未確認」と正直に表示する。
* 外部通信は行わない。
*/
public class Diag {

public static final String VERSION = "1.1.0";

// カテゴリ状態: unknown（初期） < clear < hit（hit が最優先で固定、clear は unknown からのみ格上げ）
private static final int ST_UNKNOWN = 0;
private static final int ST_CLEAR = 1;
private static final int ST_HIT = 2;

private static final int CAT_SU = 0;
private static final int CAT_MGR = 1;
private static final int CAT_BOOT = 2;
private static final int CAT_BUILD = 3;
private static final int CAT_SELINUX = 4;
private static final int CAT_SYSTEM = 5;
private static final int CAT_DEV = 6;

private final Context ctx;
private final StringBuilder out = new StringBuilder();
private final int[] cat = new int[7];
private int nHit = 0, nClear = 0, nUnknown = 0, nInfo = 0;

private Diag(Context ctx) {
this.ctx = ctx.getApplicationContext();
}

public static String run(Context ctx) {
Diag d = new Diag(ctx);
d.execute();
return d.out.toString();
}

// ------------------------------------------------------------------
// 出力ヘルパー（シェル版 r_hit / r_clear / r_unknown / r_info に対応）
// ------------------------------------------------------------------

private void line(String s) {
out.append(s).append('\n');
}

private void catUpdate(int c, int st) {
if (st == ST_HIT) {
cat[c] = ST_HIT;
} else if (st == ST_CLEAR && cat[c] == ST_UNKNOWN) {
cat[c] = ST_CLEAR;
}
}

private void hit(String msg, int c) {
nHit++;
line("[検出あり] " + msg);
if (c >= 0) catUpdate(c, ST_HIT);
}

private void clear(String msg, int c) {
nClear++;
line("[なし] " + msg);
if (c >= 0) catUpdate(c, ST_CLEAR);
}

private void unknown(String msg) {
nUnknown++;
line("[未確認] " + msg);
}

private void info(String msg) {
nInfo++;
line("[情報] " + msg);
}

// ------------------------------------------------------------------
// 環境ヘルパー
// ------------------------------------------------------------------

/** コマンド実行結果 */
private static class CmdResult {
String stdout = "";
String stderr = "";
int exit = -1;
boolean started = false;
}

/** 外部コマンドをタイムアウト付きで実行する。起動できなければ started=false。 */
private static CmdResult runCmd(String... cmd) {
CmdResult r = new CmdResult();
Process p = null;
try {
p = new ProcessBuilder(cmd).start();
r.started = true;
final Process proc = p;
final StringBuilder so = new StringBuilder();
final StringBuilder se = new StringBuilder();
Thread tOut = new Thread(() -> readAll(proc.getInputStream(), so));
Thread tErr = new Thread(() -> readAll(proc.getErrorStream(), se));
tOut.start();
tErr.start();
if (p.waitFor(3, TimeUnit.SECONDS)) {
r.exit = p.exitValue();
} else {
p.destroy();
r.exit = -2;
}
tOut.join(500);
tErr.join(500);
r.stdout = so.toString().trim();
r.stderr = se.toString().trim();
} catch (Exception e) {
// 起動不可・割り込み等は呼び出し側で「未確認」に倒す
} finally {
if (p!= null) p.destroy();
}
return r;
}

private static void readAll(InputStream in, StringBuilder sb) {
try (BufferedReader br = new BufferedReader(new InputStreamReader(in))) {
String l;
while ((l = br.readLine())!= null) {
sb.append(l).append('\n');
}
} catch (Exception ignored) {
}
}

/** PATH 上のコマンドの場所を返す（なければ空文字）。シェル版の command -v に対応。 */
private static String commandV(String name) {
CmdResult r = runCmd("/system/bin/sh", "-c", "command -v " + name);
if (r.started && r.exit == 0 && r.stdout.length() > 0) {
String first = r.stdout.split("\n")[0].trim();
// command -v は組み込みの場合にコマンド名だけを返すことがある
if (first.startsWith("/")) return first;
return first;
}
return "";
}

/**
* システムプロパティを取得する。
* まず SystemProperties へリフレクションで試み、ダメなら getprop コマンドにフォールバック。
* どちらも取れなければ空文字（＝未確認扱い）。
*/
private static String prop(String name) {
try {
Class<?> c = Class.forName("android.os.SystemProperties");
Method m = c.getMethod("get", String.class);
Object v = m.invoke(null, name);
if (v!= null && v.toString().length() > 0) return v.toString();
} catch (Throwable ignored) {
// hidden API 制限等。getprop にフォールバックする
}
CmdResult r = runCmd("/system/bin/getprop", name);
if (r.started && r.exit == 0) return r.stdout;
return "";
}

/** パスの状態: exists / missing / denied（シェル版 path_state に対応） */
private static String pathState(String path) {
if (new File(path).exists()) return "exists";
CmdResult r = runCmd("/system/bin/ls", "-d", path);
if (r.started) {
if (r.stderr.contains("Permission") || r.stderr.contains("permission")) return "denied";
return "missing";
}
// ls すら起動できない場合: アプリは /data 配下を辿れないため denied として扱う
if (path.startsWith("/data/")) return "denied";
return "missing";
}

private static String nz(String s) {
return s == null? "": s;
}

// ------------------------------------------------------------------
// 診断本体
// ------------------------------------------------------------------

private void execute() {
line("================================================================");
line(" rootdiag v" + VERSION + " - root環境 診断レポート（読み取り専用）");
String now = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.JAPAN).format(new Date());
line(" 実行日時: " + now);
line("================================================================");
line("");

deviceInfo();
checkSu();
checkManager();
checkProps();
checkSelinux();
checkDevSettings();
checkSystemMods();
checkPlayIntegrity();
checkAttestation();
checkGoogleDrm();
summary();
}

private void deviceInfo() {
line("■ 端末情報");
String maker = nz(Build.MANUFACTURER);
String model = nz(Build.MODEL);
String rel = nz(Build.VERSION.RELEASE);
String bid = nz(Build.ID);
if ((maker + model + rel + bid).length() > 0) {
if (model.length() > 0) info("機種: " + maker + " " + model);
if (rel.length() > 0) info("Android バージョン: " + rel);
if (bid.length() > 0) info("ビルドID: " + bid);
} else {
unknown("端末情報: 取得できませんでした");
}
line("");
}

private void checkSu() {
line("■ 1. su バイナリの存在");
String[] paths = {
"/system/bin/su", "/system/xbin/su", "/sbin/su", "/su/bin/su",
"/data/local/su", "/data/local/bin/su", "/data/local/xbin/su",
"/system/sd/xbin/su", "/system/bin/failsafe/su", "/vendor/bin/su",
"/system/sbin/su"
};
StringBuilder found = new StringBuilder();
boolean denied = false;
for (String p: paths) {
String st = pathState(p);
if ("exists".equals(st)) found.append(' ').append(p);
else if ("denied".equals(st)) denied = true;
}
String inPath = commandV("su");
if (inPath.length() > 0 && inPath.startsWith("/")) {
if (!(" " + found.toString() + " ").contains(" " + inPath + " ")) {
found.append(' ').append(inPath).append("(PATH)");
}
}
if (found.length() > 0) {
hit("su バイナリ:" + found.toString(), CAT_SU);
} else if (denied) {
unknown("su バイナリ: 権限不足で確認できない場所がありました");
} else {
clear("su バイナリ: 主要な配置場所には見つかりませんでした", CAT_SU);
}
line("");
}

private void checkManager() {
line("■ 2. ルート管理アプリ・関連ツール");
String[][] pkgs = {
{"com.topjohnwu.magisk", "Magisk"},
{"io.github.vvb2060.magisk", "Magisk Alpha"},
{"me.weishu.kernelsu", "KernelSU"},
{"me.bmax.apatch", "APatch"},
{"eu.chainfire.supersu", "SuperSU"},
{"com.noshufou.android.su", "Superuser"},
{"com.koushikdutta.superuser", "Superuser(Koushik)"},
{"com.kingroot.kinguser", "KingRoot"},
{"org.lsposed.manager", "LSPosed"},
{"de.robv.android.xposed.installer", "Xposed Installer"},
};
StringBuilder found = new StringBuilder();
PackageManager pm = ctx.getPackageManager();
for (String[] pair: pkgs) {
boolean installed = false;
try {
pm.getPackageInfo(pair[0], 0);
installed = true;
} catch (PackageManager.NameNotFoundException e) {
installed = false;
} catch (Exception e) {
installed = false;
}
if (installed) {
found.append(' ').append(pair[1]).append('(').append(pair[0]).append(')');
}
}
for (String cmd: new String[]{"magisk", "ksud", "apd"}) {
String cp = commandV(cmd);
if (cp.length() > 0) {
found.append(' ').append(cmd).append("コマンド(").append(cp).append(')');
}
}
String[] mgrPaths = {
"/data/adb/magisk", "/data/adb/modules", "/data/adb/ksu",
"/data/adb/ap", "/sbin/.magisk", "/data/data/com.topjohnwu.magisk"
};
boolean denied = false;
for (String p: mgrPaths) {
String st = pathState(p);
if ("exists".equals(st)) found.append(' ').append(p);
else if ("denied".equals(st)) denied = true;
}
if (found.length() > 0) {
hit("ルート管理系の痕跡:" + found.toString(), CAT_MGR);
} else if (denied) {
unknown("ルート管理系の痕跡: パッケージは見つかりませんでしたが、権限不足で確認できない場所がありました");
} else {
clear("ルート管理系の痕跡: 既知のパッケージ・配置場所には見つかりませんでした", CAT_MGR);
}
line("");
}

private void checkProps() {
line("■ 3. 主要プロパティ");

// --- ブート状態系 ---
String vbs = prop("ro.boot.verifiedbootstate");
switch (vbs) {
case "green":
clear("ro.boot.verifiedbootstate = green（検証OK・ロック状態）", CAT_BOOT);
break;
case "orange":
case "yellow":
case "red":
hit("ro.boot.verifiedbootstate = " + vbs + "（ブートローダーのアンロック等を示す値です）", CAT_BOOT);
break;
case "":
unknown("ro.boot.verifiedbootstate: 値が取得できませんでした");
break;
default:
info("ro.boot.verifiedbootstate = " + vbs);
}

String vbmeta = prop("ro.boot.vbmeta.device_state");
switch (vbmeta) {
case "locked":
clear("ro.boot.vbmeta.device_state = locked", CAT_BOOT);
break;
case "unlocked":
hit("ro.boot.vbmeta.device_state = unlocked", CAT_BOOT);
break;
case "":
unknown("ro.boot.vbmeta.device_state: 値が取得できませんでした");
break;
default:
info("ro.boot.vbmeta.device_state = " + vbmeta);
}

String flash = prop("ro.boot.flash.locked");
switch (flash) {
case "1":
clear("ro.boot.flash.locked = 1（ロックされています）", CAT_BOOT);
break;
case "0":
hit("ro.boot.flash.locked = 0（アンロックされています）", CAT_BOOT);
break;
case "":
unknown("ro.boot.flash.locked: 値が取得できませんでした");
break;
default:
info("ro.boot.flash.locked = " + flash);
}

// --- ブート整合性の材料（vbmeta / verity） ---
String vdigest = prop("ro.boot.vbmeta.digest");
if (vdigest.length() > 0) {
info("ro.boot.vbmeta.digest = " + vdigest + "（vbmeta のダイジェスト。端末側では照合先がないため参考情報です）");
} else {
unknown("ro.boot.vbmeta.digest: 値が取得できませんでした");
}

String vhalg = prop("ro.boot.vbmeta.hash_alg");
if (vhalg.length() > 0) {
info("ro.boot.vbmeta.hash_alg = " + vhalg);
} else {
unknown("ro.boot.vbmeta.hash_alg: 値が取得できませんでした");
}

String verity = prop("ro.boot.veritymode");
switch (verity) {
case "enforcing":
clear("ro.boot.veritymode = enforcing（dm-verity が有効です）", CAT_BOOT);
break;
case "disabled":
hit("ro.boot.veritymode = disabled（dm-verity が無効化されています）", CAT_BOOT);
break;
case "":
unknown("ro.boot.veritymode: 値が取得できませんでした");
break;
default:
info("ro.boot.veritymode = " + verity);
}

// --- ビルド属性系 ---
String dbg = prop("ro.debuggable");
switch (dbg) {
case "1":
hit("ro.debuggable = 1（デバッグ可能なビルドです）", CAT_BUILD);
break;
case "0":
clear("ro.debuggable = 0", CAT_BUILD);
break;
case "":
unknown("ro.debuggable: 値が取得できませんでした");
break;
default:
info("ro.debuggable = " + dbg);
}

String tags = nz(Build.TAGS);
if (tags.length() == 0) tags = prop("ro.build.tags");
if (tags.contains("test-keys")) {
hit("ro.build.tags = " + tags + "（test-keys で署名されたビルドです）", CAT_BUILD);
} else if (tags.contains("release-keys")) {
clear("ro.build.tags = " + tags, CAT_BUILD);
} else if (tags.length() == 0) {
unknown("ro.build.tags: 値が取得できませんでした");
} else {
info("ro.build.tags = " + tags);
}

String btype = nz(Build.TYPE);
if (btype.length() == 0) btype = prop("ro.build.type");
switch (btype) {
case "user":
clear("ro.build.type = user", CAT_BUILD);
break;
case "userdebug":
case "eng":
hit("ro.build.type = " + btype + "（開発用ビルドです）", CAT_BUILD);
break;
case "":
unknown("ro.build.type: 値が取得できませんでした");
break;
default:
info("ro.build.type = " + btype);
}

String secure = prop("ro.secure");
switch (secure) {
case "1":
clear("ro.secure = 1", CAT_BUILD);
break;
case "0":
hit("ro.secure = 0", CAT_BUILD);
break;
case "":
unknown("ro.secure: 値が取得できませんでした");
break;
default:
info("ro.secure = " + secure);
}

// --- 情報表示のみ ---
String fp = nz(Build.FINGERPRINT);
if (fp.length() == 0) fp = prop("ro.build.fingerprint");
if (fp.length() > 0) {
info("ro.build.fingerprint = " + fp);
} else {
unknown("ro.build.fingerprint: 値が取得できませんでした");
}

String patch = nz(Build.VERSION.SECURITY_PATCH);
if (patch.length() == 0) patch = prop("ro.build.version.security_patch");
if (patch.length() > 0) {
info("ro.build.version.security_patch = " + patch);
} else {
unknown("ro.build.version.security_patch: 値が取得できませんでした");
}
line("");
}

private void checkSelinux() {
line("■ 4. SELinux の状態");
String state = "";
CmdResult r = runCmd("/system/bin/getenforce");
if (r.started && r.stdout.length() > 0) {
state = r.stdout.split("\n")[0].trim();
}
if (state.length() == 0) {
try (BufferedReader br = new BufferedReader(new FileReader("/sys/fs/selinux/enforce"))) {
String v = br.readLine();
if (v!= null) {
v = v.trim();
if ("1".equals(v)) state = "Enforcing";
else if ("0".equals(v)) state = "Permissive";
}
} catch (Exception ignored) {
}
}
switch (state) {
case "Enforcing":
clear("SELinux: Enforcing（強制モード）", CAT_SELINUX);
break;
case "Permissive":
hit("SELinux: Permissive（許可モード。純正環境では通常この値になりません）", CAT_SELINUX);
break;
default:
unknown("SELinux: 状態を取得できませんでした");
}
line("");
}

private void checkDevSettings() {
line("■ 5. 開発者向け設定");
ContentResolver cr = ctx.getContentResolver();

int adb = Integer.MIN_VALUE;
try {
adb = Settings.Global.getInt(cr, Settings.Global.ADB_ENABLED);
} catch (Exception ignored) {
}
if (adb == 1) {
hit("USBデバッグ (adb_enabled) = 1（有効です）", CAT_DEV);
} else if (adb == 0) {
clear("USBデバッグ (adb_enabled) = 0（無効です）", CAT_DEV);
} else {
unknown("USBデバッグ (adb_enabled): 値が取得できませんでした");
}

int dev = Integer.MIN_VALUE;
try {
dev = Settings.Global.getInt(cr, "development_settings_enabled");
} catch (Exception ignored) {
}
if (dev == 1) {
hit("開発者オプション (development_settings_enabled) = 1（有効です）", CAT_DEV);
} else if (dev == 0) {
clear("開発者オプション (development_settings_enabled) = 0（無効です）", CAT_DEV);
} else {
unknown("開発者オプション (development_settings_enabled): 値が取得できませんでした");
}
line("");
}

private void checkSystemMods() {
line("■ 6. busybox とシステム改変の痕跡");

String bb = commandV("busybox");
if (bb.length() == 0) {
for (String p: new String[]{"/system/xbin/busybox", "/system/bin/busybox"}) {
if ("exists".equals(pathState(p))) {
bb = p;
break;
}
}
}
if (bb.length() > 0) {
info("busybox: " + bb + " にあります（busybox の存在だけでは root の証拠にはなりません）");
} else {
info("busybox: 見つかりませんでした");
}

// マウント状態（/ と /system の overlay、/system の rw を確認）
String mountsPath = null;
for (String cand: new String[]{"/proc/mounts", "/proc/self/mounts"}) {
if (new File(cand).canRead()) {
mountsPath = cand;
break;
}
}
int mntState = ST_UNKNOWN;
String mntDetail = "";
if (mountsPath!= null) {
mntState = ST_CLEAR;
try (BufferedReader br = new BufferedReader(new FileReader(mountsPath))) {
String l;
while ((l = br.readLine())!= null) {
String[] f = l.split("\\s+");
if (f.length < 4) continue;
String dst = f[1];
String type = f[2];
String opts = f[3];
if ("/".equals(dst) || "/system".equals(dst)) {
if ("overlay".equals(type)) {
mntState = ST_HIT;
mntDetail = dst + " に overlay マウントがあります";
}
if ("/system".equals(dst)) {
for (String o: opts.split(",")) {
if ("rw".equals(o)) {
mntState = ST_HIT;
mntDetail = "/system が読み書き可能（rw）でマウントされています";
}
}
}
}
}
} catch (Exception e) {
mntState = ST_UNKNOWN;
}
}
if (mntState == ST_HIT) {
hit("マウント状態: " + mntDetail, CAT_SYSTEM);
} else if (mntState == ST_CLEAR) {
clear("マウント状態: /system の rw マウントや overlay は見つかりませんでした", CAT_SYSTEM);
} else {
unknown("マウント状態: /proc/mounts が読めないため確認できませんでした");
}
line("");
}

private void checkPlayIntegrity() {
line("■ 7. Play Integrity / SafetyNet");
unknown("Play Integrity / SafetyNet: 端末側だけでは確定できません（判定は Google のサーバー側で行われます）。このツールの項目がすべて「なし」でも、サーバー側の判定で弾かれることはあります");
line("");
}

private void checkAttestation() {
line("■ 8. Key Attestation（端末の鍵証明）");
try {
KeyStore ks = KeyStore.getInstance("AndroidKeyStore");
ks.load(null);
String alias = "rootdiag_attest";
if (ks.containsAlias(alias)) ks.deleteEntry(alias);
byte[] challenge = new byte[16];
new SecureRandom().nextBytes(challenge);
KeyPairGenerator kpg = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore");
kpg.initialize(new KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_SIGN)
.setDigests(KeyProperties.DIGEST_SHA256)
.setAttestationChallenge(challenge)
.build());
kpg.generateKeyPair();
Certificate[] chain = ks.getCertificateChain(alias);
// 確認用に作った鍵は残さない
try { ks.deleteEntry(alias); } catch (Exception ignored) {}
if (chain == null || chain.length == 0 || !(chain[0] instanceof X509Certificate)) {
unknown("Key Attestation: 証明書チェーンを取得できませんでした");
line("");
return;
}
byte[] ext = ((X509Certificate) chain[0]).getExtensionValue("1.3.6.1.4.1.11129.2.1.17");
if (ext == null) {
unknown("Key Attestation: この端末は attestation 拡張を返しませんでした");
line("");
return;
}
AttestParse.Result r;
try {
r = AttestParse.parse(ext);
} catch (Exception e) {
unknown("Key Attestation: 証明書の解析に失敗しました（" + e.getClass().getSimpleName()
+ (e.getMessage() != null ? ": " + e.getMessage() : "") + "）");
line("");
return;
}
info("attestation セキュリティレベル: " + secLevelName(r.attestationSecurityLevel)
+ "（鍵の証明レベル: " + secLevelName(r.keymasterSecurityLevel) + "）");
if (!r.hasRootOfTrust) {
unknown("Key Attestation: RootOfTrust（ブート状態の証明）が含まれていませんでした");
} else {
switch (r.verifiedBootState) {
case AttestParse.BOOT_VERIFIED:
clear("Verified Boot の証明: Verified（純正の鍵で検証済み）", CAT_BOOT);
break;
case AttestParse.BOOT_SELF_SIGNED:
hit("Verified Boot の証明: SelfSigned（純正ではない鍵で署名されています）", CAT_BOOT);
break;
case AttestParse.BOOT_UNLOCKED:
hit("Verified Boot の証明: Unlocked（ブートローダーがアンロックされています）", CAT_BOOT);
break;
case AttestParse.BOOT_FAILED:
hit("Verified Boot の証明: Failed（検証に失敗しています）", CAT_BOOT);
break;
default:
info("Verified Boot の証明: 不明な状態値 (" + r.verifiedBootState + ")");
}
if (r.deviceLocked) {
clear("デバイスのロック状態（証明書側）: ロックされています", CAT_BOOT);
} else {
hit("デバイスのロック状態（証明書側）: アンロックされています", CAT_BOOT);
}
if (r.verifiedBootKeyHex.length() > 0) {
String k = r.verifiedBootKeyHex;
info("verifiedBootKey: " + k.substring(0, Math.min(16, k.length())) + "…（先頭のみ表示）");
}
if (r.verifiedBootHashHex.length() > 0) {
info("verifiedBootHash: あり（ブートイメージのハッシュが証明書に含まれています）");
}
}
line("※ ここで表示するのは端末が提示した証明書の内容です。チェーンが Google のルート証明書まで正しいかと、失効していないかの確認はオフラインでは行っていません");
} catch (Exception e) {
unknown("Key Attestation: 取得できませんでした（" + e.getClass().getSimpleName()
+ (e.getMessage() != null ? ": " + e.getMessage() : "") + "）");
}
line("");
}

private static String secLevelName(int level) {
switch (level) {
case AttestParse.SEC_SOFTWARE:
return "Software（ソフトウェア）";
case AttestParse.SEC_TRUSTED_ENVIRONMENT:
return "TrustedEnvironment（TEE）";
case AttestParse.SEC_STRONG_BOX:
return "StrongBox（専用チップ）";
default:
return "不明 (" + level + ")";
}
}

private void checkGoogleDrm() {
line("■ 9. Google サービスと DRM");

// --- GMS の有無（シェル版セクション8と同じ流儀：情報表示のみ） ---
String[][] gmsPkgs = {
{"com.google.android.gms", "Google Play 開発者サービス"},
{"com.google.android.gsf", "Google Services Framework"},
{"com.android.vending", "Play ストア"},
};
StringBuilder gmsFound = new StringBuilder();
StringBuilder gmsMissing = new StringBuilder();
PackageManager pm = ctx.getPackageManager();
for (String[] pair : gmsPkgs) {
boolean installed = false;
try {
pm.getPackageInfo(pair[0], 0);
installed = true;
} catch (Exception e) {
installed = false;
}
if (installed) {
gmsFound.append(' ').append(pair[1]);
} else {
gmsMissing.append(' ').append(pair[1]);
}
}
if (gmsFound.length() > 0) {
info("Google サービス: あります →" + gmsFound.toString() + "（パッケージ名の確認のみ。本物GMSかmicroGかはこの方法では区別できません）");
}
if (gmsMissing.length() > 0) {
info("Google サービス: 見つかりません →" + gmsMissing.toString() + "（GMS非搭載環境の可能性があります。銀行アプリ等が前提にする場合は未充足の候補です）");
}

// --- Widevine セキュリティレベル（MediaDrm。シェル版では判定できない項目） ---
MediaDrm drm = null;
try {
drm = new MediaDrm(Widevine.SCHEME_UUID);
String level = Widevine.normalize(drm.getPropertyString(Widevine.PROPERTY_SECURITY_LEVEL));
if (level.length() == 0) {
unknown("Widevine セキュリティレベル: 値が取得できませんでした");
} else {
info("Widevine セキュリティレベル: " + Widevine.describe(level));
}
try {
String version = drm.getPropertyString(MediaDrm.PROPERTY_VERSION);
if (version != null && version.trim().length() > 0) {
info("Widevine バージョン: " + version.trim());
}
} catch (Throwable ignored) {
// バージョンは参考情報。取れなくてもレベル表示は続ける
}
} catch (Throwable e) {
unknown("Widevine セキュリティレベル: 取得できませんでした（この端末では Widevine が使えない可能性があります）");
} finally {
if (drm != null) {
try { drm.release(); } catch (Throwable ignored) {}
}
}
line("※ Widevine レベルは DRM 動画の再生可否・画質の目安です。root の有無そのものを示す値ではありません");
line("");
}

private void summary() {
line("================================================================");
line(" 切り分けサマリ");
line("================================================================");
line("集計: 検出あり " + nHit + "件 / なし " + nClear + "件 / 未確認 " + nUnknown + "件 / 情報 " + nInfo + "件");
line("");
catLine("suバイナリ系", CAT_SU,
"su の存在を直接探すタイプのチェックで引っかかりやすい状態です",
"su を探すタイプのチェックでは目立ちにくい状態です");
catLine("ルート管理アプリ系", CAT_MGR,
"ルート管理アプリや関連ツールの痕跡を探すチェックで引っかかりやすい状態です",
"既知の管理アプリ・痕跡は見つかりませんでした");
catLine("ブート状態（Verified Boot）系", CAT_BOOT,
"ブートローダーのアンロックや検証状態を見るチェックで引っかかりやすい状態です",
"ブート状態は純正に近い値でした");
catLine("ビルド属性系", CAT_BUILD,
"test-keys や debuggable など、ビルドの属性を見るチェックで引っかかりやすい状態です",
"ビルド属性は量産向けビルドの値でした");
catLine("SELinux系", CAT_SELINUX,
"SELinux が Permissive のため、このチェックで引っかかりやすい状態です",
"SELinux は Enforcing でした");
catLine("システム改変系", CAT_SYSTEM,
"/system のマウント状態を見るチェックで引っかかりやすい状態です",
"/system のマウント状態に改変の痕跡は見つかりませんでした");
catLine("開発者向け設定系", CAT_DEV,
"開発者オプションや USBデバッグの有効化を見るチェックで引っかかることがあります",
"開発者向け設定は無効でした");
line("- Play Integrity / SafetyNet系: 端末側では判定できません（サーバー側判定）");
line("");
line("※ この結果は「端末の何が見えているか」の切り分け用です。");
line("※ アプリごとの判定ロジックは非公開のため、最終的な可否は保証できません。");
line("※ rootdiag は診断専用ツールです。検知の回避・隠蔽は行いません。");
line("※ APK版は通常のアプリ権限で確認できる範囲のみを対象とします。シェル版（Termux / adb shell）とは確認できる範囲が異なる場合があります。");
}

private void catLine(String name, int c, String hitText, String clearText) {
if (cat[c] == ST_HIT) {
line("- " + name + ": " + hitText);
} else if (cat[c] == ST_CLEAR) {
line("- " + name + ": " + clearText);
} else {
line("- " + name + ": この環境では判定できませんでした（権限や道具の制限）");
}
}
}
