package com.dgtlchika.rootdiag;

import java.util.UUID;

/**
* Widevine（DRM）のセキュリティレベル表示用ヘルパー。
*
* Android 依存を持たない純粋な Java クラスにしてあり、解釈ロジックだけを
* JVM 単体テスト（tests/drm/WidevineTest.java）で検証できる。
* 実際のレベル取得は Diag 側で android.media.MediaDrm を使って行う。
*/
public class Widevine {

/** Widevine スキームの UUID（MediaDrm の生成に使う）。 */
public static final UUID SCHEME_UUID =
UUID.fromString("edef8ba9-79d6-4ace-a3c8-27dcd51d21ed");

/** MediaDrm.getPropertyString に渡すセキュリティレベルのプロパティ名。
* MediaDrm にはこの定数が無いため、ドキュメント記載の文字列を使う。 */
public static final String PROPERTY_SECURITY_LEVEL = "securityLevel";

public static final String LEVEL_L1 = "L1";
public static final String LEVEL_L3 = "L3";

private Widevine() {
}

/** MediaDrm が返した生のレベル文字列を正規化する（前後の空白除去のみ）。 */
public static String normalize(String raw) {
return raw == null ? "" : raw.trim();
}

/**
* セキュリティレベルの表示文を返す。
* L1 = 鍵と復号処理がハードウェア保護領域で処理される。
* L3 = ソフトウェア処理のみでハードウェア保護がない。
* 空文字列は「取得できなかった」ことを表し、そのまま空を返す
* （呼び出し側が「未確認」として表示する）。
* 未知の値は推測で L1 / L3 に寄せず、「不明な値」として正直に返す。
*/
public static String describe(String rawLevel) {
String level = normalize(rawLevel);
switch (level) {
case LEVEL_L1:
return "L1（鍵と復号処理がハードウェア保護領域で行われます。DRM 動画の高画質再生の前提になることが多いレベルです）";
case LEVEL_L3:
return "L3（ソフトウェア処理のみで、ハードウェア保護がありません。DRM 動画が低画質に制限されることがあります）";
case "":
return "";
default:
return "不明な値です（\"" + level + "\"。L1 / L3 のどちらとも判定できませんでした）";
}
}
}
