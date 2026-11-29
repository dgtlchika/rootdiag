# Changelog

このプロジェクトの主な変更を記録します。
形式は [Keep a Changelog](https://keepachangelog.com/ja/1.1.0/) に準拠します。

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
