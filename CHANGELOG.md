# Changelog

このプロジェクトの主な変更を記録します。
形式は [Keep a Changelog](https://keepachangelog.com/ja/1.1.0/) に準拠します。

## [1.1.0] - Unreleased（開発中）

v1.1 のテーマは「ブート整合性の証拠を端末側で増やす」（roadmap Issue #1）。
Play Integrity のサーバー側判定に依存しない材料を、端末内で読める範囲で追加する。

### Added

- APK版に「8. Key Attestation（端末の鍵証明）」セクションを追加（Issue #1）
  - Android Keystore で attestation 付きの鍵を生成し、証明書拡張（OID 1.3.6.1.4.1.11129.2.1.17）を自前の最小DERパーサ（`AttestParse.java`、外部ライブラリ不使用）で解釈
  - 表示項目：attestation／鍵のセキュリティレベル（Software / TEE / StrongBox）、RootOfTrust（Verified Boot の状態、デバイスのロック状態、verifiedBootKey の先頭、verifiedBootHash の有無）。結果は既存の「ブート状態（Verified Boot）系」カテゴリに反映
  - 確認用に生成した鍵は取得後に削除する。パーミッション追加・外部通信はなし
  - 正直な線引きとして、チェーンが Google のルート証明書まで正しいかと失効の確認はオフラインでは行っていない旨を結果に明記
  - パーサの単体テストを追加（`tests/attestation/`、合成DERによる JVM テスト 17件）
- シェル版・APK版の主要プロパティにブート整合性の材料を追加
  - `ro.boot.vbmeta.digest`（情報表示）、`ro.boot.vbmeta.hash_alg`（情報表示）、`ro.boot.veritymode`（enforcing=なし / disabled=検出あり、ブート状態系カテゴリに反映）
  - モックテストに新プロパティのシナリオと期待値を追加（全27件）

### Notes

- リリース前に Pixel 9 Pro XL での実機検証を行う（Issue #1 の前提条件）。この変更時点では未実施のため、タグと配布用APKの差し替えは行っていない。
- 設計原則（読み取り専用・権限なし・完全オフライン・検知回避は扱わない）は変更なし。

## [1.0.0] - 2026-11-23

初回リリース。

### Added

- POSIXシェルスクリプト版 `rootdiag.sh`（Termux / adb shell で実行、root権限不要）
  - 7カテゴリのチェック：suバイナリ／ルート管理アプリ・関連ツール／主要プロパティ（Verified Boot・ビルド属性など）／SELinux／開発者向け設定／busybox・システム改変／Play Integrity・SafetyNet（端末側では確定できないため常に「未確認（サーバー側判定）」と正直に表示）
  - 各項目を「検出あり / なし / 未確認 / 情報」で表示し、最後にカテゴリ別の切り分けサマリを日本語で表示
  - `--save` で結果をテキストファイルにも保存
- APK版（`app/` 配下）
  - パッケージ名 `com.dgtlchika.rootdiag`、Android 8.0（API 26）以上、パーミッション要求なし・外部通信なし
  - シェル版と同一構成のチェックを通常アプリとして実行、結果の共有・保存に対応
  - Pixel 9 Pro XL（Android 17）で実機検証済み（2026-11-23）
- モック環境でのテストスイート（`tests/run_tests.sh`、4シナリオ・全24件）

### Notes

- 診断専用ツールです。検知の回避・隠蔽は一切扱いません。
- 読み取り専用・外部通信なしを設計原則とします。
