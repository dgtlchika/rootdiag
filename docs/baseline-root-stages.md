# 実測ベースライン: root化とモジュールの積み増し（Pixel 9 Pro XL / Android 17）

rootdiag v1.1.0 を使い、同一端末・同一ビルド（CP3A.261005.005）で
Magisk root 化の直後からモジュールを1つずつ積み増し、各段階で計測した記録です（2026-11-29 実測）。
前提となる Verified Boot の3状態は [baseline-verified-boot.md](baseline-verified-boot.md) を参照。

## 計測結果

「検出あり」は rootdiag の判定項目のうち、root 化や改変の痕跡として検出された数。
シェル版は全15項目（検出あり／なし／未確認）、APK版は全17項目。

| 段階 | 追加したもの | props（verifiedbootstate / device_state / flash.locked） | 証明書 Verified Boot | シェル版 検出あり | APK版 検出あり |
|---|---|---|---|---|---|
| Stage C | Magisk v31.1（init_boot パッチ、モジュールなし） | orange / unlocked / 0 | Unlocked | 7 | 7 |
| Stage D | + Zygisk Next 1.5.0 | orange / unlocked / 0 | Unlocked | 7 | 7 |
| Stage E | + Vector 2.2 | orange / unlocked / 0 | Unlocked | 7 | 7 |
| Stage F | + HMA-OSS oss-173 | orange / unlocked / 0 | Unlocked | 7 | 7 |
| Stage G | + Play Integrity Fork v18 | green / locked / 1（偽装） | Unlocked | 4 | 4 |
| Stage H | + Tricky Store 1.4.1 | green / locked / 1（偽装） | Unlocked | 4 | 4 |
| Stage I | + BCR 3.9 | green / locked / 1（偽装） | Unlocked | 4 | 4 |
| Stage J | + BusyBox NDK 1.36.1 | green / locked / 1（偽装） | Unlocked | 4 | 4 |
| Stage K | + Systemless Hosts（全モジュール構成） | green / locked / 1（偽装） | Unlocked | 4 | 4 |

参考: 純正・unlock（Stage A）はシェル 5／APK 5、純正・lock（Stage B）はシェル 2（USBデバッグ起因のみ）／APK 0。
vbmeta.digest は全段階で同一（2a968ced…ac2）で、vbmeta 自体は最初から純正でした。

## 読み取れること

- **数値を動かしたのは Play Integrity Fork だけ**でした。ブート系 props 3項目
  （verifiedbootstate / vbmeta.device_state / flash.locked）が反転し、検出ありは 7 → 4 に減少。
  ただし Key Attestation は TEE 証明書由来のため props 偽装では変わらず、全段階で Unlocked のままでした。
- **Zygisk Next・Vector・HMA-OSS は無変化**。HMA はアプリ一覧の隠蔽が役割で、
  rootdiag はパッケージ列挙で判定しないため、無変化が正しい挙動です。
- **Tricky Store も無変化**。対象リスト（target.txt）に無いアプリには証明書偽装をしない設計で、
  rootdiag が対象外であることと整合します。「入れたら全部隠れる」ものではありません。
- **BCR・BusyBox・Systemless Hosts は検出面に影響なし**。全モジュール構成（Stage K）の最終値は
  シェル 4／APK 4 で、初期化前に計測した同構成の値（APK 5・証明書は正直）とも概ね整合し、再現性が取れました。
- props の green / locked は単体では信用できません。証明書（Verified かどうか＋verifiedBootKey が
  実値か全ゼロか）と突き合わせて初めて「本物」と言えます。これは銀行アプリ等の判定でも同じ構造のはずです。

## 計測上の注意

- Magisk v31.1 では `su` の事後プロンプトが廃止され、Superuser タブでの事前許可制です（本計測では Shell を許可して運用）。
- Magisk の `su -c` に複合コマンド（`;` 連結）を渡すと module install が失敗します。install は単独コマンドで実行してください（実測で再現・回避済み）。
- BusyBox は /system/bin/busybox に systemless で公開され（v1.36.1、362 applets）、
  rootdiag の busybox 項目は [情報] 扱いのため検出数の合計には入りません。
