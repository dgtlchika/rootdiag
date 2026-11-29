# 実測ベースライン: Verified Boot の3状態（Pixel 9 Pro XL / Android 17）

rootdiag v1.1.0 を使い、同一端末・同一ビルド（CP3A.261005.005）で
ブートローダーの状態だけを変えて計測した記録です（2026-11-29 実測）。

| 状態 | props（verifiedbootstate / device_state / flash.locked） | 証明書 Verified Boot | 証明書 ロック状態 | verifiedBootKey | APK版 検出あり |
|---|---|---|---|---|---|
| Magisk + props偽装モジュール等あり | green / locked / 1（偽装） | Unlocked | アンロックされています | 全ゼロ | 5 |
| 純正ROM・ブートローダー unlock | orange / unlocked / 0 | Unlocked | アンロックされています | 全ゼロ | 5 |
| 純正ROM・ブートローダー lock（完全な純正） | green / locked / 1（本物） | Verified | ロックされています | 実値あり（先頭8桁 d05975cf…） | 0 |

## 読み取れること

- `ro.boot.verifiedbootstate` などの props は、モジュールで書き換えると
  純正状態とまったく同じ表示（green / locked）にできます。
  props だけを見て「ロックされている」と判断するのは危険です。
- Key Attestation の証明書側は、今回の構成では偽装の影響を受けず、
  3状態とも実際のブート状態と一致しました。
- 証明書の Verified Boot が `Verified` で、かつ verifiedBootKey が
  全ゼロでない実値であることが、「本物の純正・ロック状態」の根拠になります。
- vbmeta.digest は3状態とも同一でした。vbmeta 自体は最初から純正で、
  変わっていたのは「見せかけの値」のほうでした。

## 注意

- これは1機種・1ビルドでの実測です。端末や構成によって結果は変わります。
- rootdiag は診断専用ツールです。検知の回避・隠蔽は行いません。
  この記録も「何が見えているか」を切り分けるためのものです。
