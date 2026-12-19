# Changelog

このプロジェクトの主な変更を記録します。
形式は [Keep a Changelog](https://keepachangelog.com/ja/1.1.0/) に準拠します。

## [Unreleased]

### Added

- シェル版にカスタムROM / aftermarket build の痕跡チェックを追加
  - `ro.lineage.version` / `ro.mod.version` / `ro.cm.version` と `org.lineageos.*` / `com.cyanogenmod.*` パッケージ名を読み取り、実際に見えた値・名前だけを検出として表示
  - 結果をカスタムROM系カテゴリと `--json` の `custom_rom` に反映。モックテストで検出あり／なしとJSON出力を検証
- シェル版に Frida / 動的インストルメンテーションの読み取り専用チェックを追加。ファイル、コマンド、プロセス名、TCP 27042 番のリスナーを確認し、結果をサマリ・JSON・差分に反映する。確認できない情報は「未確認」とする。
- ルート管理系の痕跡に Play Integrity Fix / Tricky Store / SafetyNet Fix / MagiskHide Props Config の検出を追加し、後続の判定結果がマスクされる可能性を注記。`/data/adb/tricky_store` の存在も独立表示
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 無線デバッグ（`settings get global adb_wifi_enabled`）：有効な場合は Wi-Fi 経由で adb 接続できる状態として「検出あり」に分類
  - OEMロック解除の許可状態（`getprop sys.oem_unlock_allowed`）：開発者オプションの「OEM ロック解除」に対応するプロパティで、許可されている場合はブートローダー解除の下準備が有効な状態として「検出あり」に分類。getprop が使えない環境では「未確認」
  - モックテストにシナリオIを追加（clean／rooted／コマンド不在の3分岐）。プロパティ名を壊す mutation で新規テストのみが落ちることも確認済み
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - 充電中画面常時オン（`settings get global stay_on_while_plugged_in`）：0 以外の値（ビットマスク）は有効として「検出あり」に分類
  - ウィンドウアニメーションスケール（`settings get global window_animation_scale`）：既定値（1／1.0）以外は変更ありとして「検出あり」に分類
  - モックテストにシナリオJを追加。キー名を壊す mutation で新規テストのみが落ちることも確認済み
- シェル版のセクション5（開発者向け設定）にアニメーションスケールの残り2項目を追加し、開発者オプションの3スケールを揃えた
  - 画面遷移アニメーションスケール（`settings get global transition_animation_scale`）：既定値（1／1.0）以外は変更ありとして「検出あり」に分類
  - アニメーター再生時間スケール（`settings get global animator_duration_scale`）：同上
  - モックテストにシナリオKを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - USB経由のインストール確認（`settings get global verifier_verify_adb_installs`）：無効（0）の場合は USB 経由でインストールされるアプリの検証がオフになっている状態として「検出あり」に分類
  - デバッガ待機（`settings get global wait_for_debugger`）：有効（1）の場合はデバッグ対象アプリがデバッガの接続を待つ設定として「検出あり」に分類
  - モックテストにシナリオLを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - アクティビティを保持しない（`settings get global always_finish_activities`）：0 以外の場合はアクティビティが不要になると直ちに終了する設定として「検出あり」に分類（Android公式 Settings.Global ドキュメントでキー名と意味を確認）
  - デバッグアプリ（`settings get global debug_app`）：パッケージ名が設定されている場合はデバッグ対象アプリが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」
  - モックテストにシナリオMを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - モバイルデータを常にオン（`settings get global mobile_data_always_on`）：有効（1）の場合はWi-Fi接続中もモバイルデータをアクティブに保つ設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13912行目）
  - Wi-Fiの詳細ログ（`settings get global wifi_verbose_logging_enabled`）：有効（1）の場合はWi-Fiの詳細なログ記録が有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、14998行目）
  - モックテストにシナリオTを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - 外部ストレージへの書き込みを強制許可（`settings get global force_allow_on_external`）：有効（1）の場合は全てのアプリが外部ストレージへ配置可能になる設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13590行目）
  - GPUデバッグレイヤーアプリ（`settings get global gpu_debug_layer_app`）：パッケージ名が設定されている場合はGPUデバッグレイヤーの探索対象アプリが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、16794行目）
  - モックテストにシナリオUを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - 電源メニューのバグレポート（`settings get global bugreport_in_power_menu`）：有効（1）の場合は電源メニューにバグレポート取得が追加されている設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13430行目）
  - GPUデバッグレイヤー（`settings get global gpu_debug_layers`）：レイヤー名が設定されている場合は読み込むGPUデバッグレイヤーが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、16779行目）
  - モックテストにシナリオVを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - GLES用GPUデバッグレイヤー（`settings get global gpu_debug_layers_gles`）：レイヤー名が設定されている場合はGLES向けに読み込むGPUデバッグレイヤーが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16787行目）
  - 更新可能グラフィックスドライバーの全アプリ設定（`settings get global updatable_driver_all_apps`）：既定（0）以外の値（1／2／3）の場合は既定以外のドライバーが全アプリに指定されている状態として「検出あり」に分類し、既定（0）の場合は「検出なし」（同上、16707行目）
  - モックテストにシナリオWを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - 更新可能ドライバーの本番オプトインアプリ（`settings get global updatable_driver_production_opt_in_apps`）：アプリ名が設定されている場合は更新可能ドライバーの本番ビルドへオプトインしたアプリが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - グラフィックスドライバー選択対象アプリ（`settings get global angle_gl_driver_selection_pkgs`）：アプリ名が設定されている場合はグラフィックスドライバーの選択が指定されたアプリがある状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオXを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - 更新可能ドライバーの本番オプトアウトアプリ（`settings get global updatable_driver_production_opt_out_apps`）：アプリ名が設定されている場合は更新可能ドライバーの本番ビルドをオプトアウトしたアプリが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - グラフィックスドライバー選択値（`settings get global angle_gl_driver_selection_values`）：値が設定されている場合はグラフィックスドライバーの選択値が指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオYを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - 更新可能ドライバーのプレリリースオプトインアプリ（`settings get global updatable_driver_prerelease_opt_in_apps`）：アプリ名が設定されている場合は更新可能ドライバーのプレリリースビルドへオプトインしたアプリが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16725行目）
  - 更新可能ドライバーの本番拒否リスト（`settings get global updatable_driver_production_denylist`）：アプリ名が設定されている場合は更新可能ドライバーの本番ビルドの使用が禁止されたアプリが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、16742行目）
  - モックテストにシナリオZを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - 更新可能ドライバーの本番許可リスト（`settings get global updatable_driver_production_allowlist`）：アプリ名が設定されている場合は更新可能ドライバーの本番ビルドの使用が許可されたアプリが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16760行目）
  - 更新可能ドライバーのSPHALライブラリ（`settings get global updatable_driver_sphal_libraries`）：ライブラリ名が設定されている場合は更新可能ドライバーからアクセスできるSPHALライブラリが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、16770行目）
  - モックテストにシナリオAAを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - ANGLE EGL機能リスト（`settings get global angle_egl_features`）：値が設定されている場合はANGLEのEGL機能リストが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16688行目）
  - 更新可能ドライバーのバージョン別本番拒否リスト（`settings get global updatable_driver_production_denylists`）：値が設定されている場合は更新可能ドライバーのバージョン別の本番拒否リストが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、16750行目）
  - モックテストにシナリオABを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - 外部ディスプレイでのデスクトップモード強制（`settings get global force_desktop_mode_on_external_displays`）：有効（1）の場合は外部ディスプレイでデスクトップモードが強制される設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13687行目）
  - サイズ変更不可アプリのマルチウィンドウ表示（`settings get global enable_non_resizable_multi_window`）：有効（1）の場合はサイズ変更不可のアプリもマルチウィンドウに表示できる設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、13699行目）
  - モックテストにシナリオACを追加
- シェル版のセクション5（開発者向け設定）に1項目を追加（初の Settings.Secure 名前空間のチェック）
  - バックグラウンドプロセスのANRダイアログ表示（`settings get secure anr_show_background`）：有効（1）の場合は不可視のバックグラウンドプロセスのANRでもダイアログが表示され、ANR／クラッシュダイアログの抑制が無効になる設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Secure のキー名と説明を確認、9958行目）
  - モックテストにシナリオADを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ディスプレイカットアウトのエミュレーション（`settings get global emulate_display_cutout`）：有効（1）の場合はノッチ等の切り欠き表示がエミュレーションされている設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名と説明を確認、17291行目）
  - 通知チャンネル警告の表示（`settings get global show_notification_channel_warnings`）：有効（1）の場合は有効なチャンネルを指定しない通知でトーストが表示される開発者向け設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名と説明を確認、18814行目）
  - モックテストにシナリオAEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 強制ディスプレイサイズ（`settings get global display_size_forced`）：値（幅,高さ）が設定されている場合はディスプレイサイズが実サイズと異なる値に強制設定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名と説明を確認、13789行目）
  - ディスプレイ拡大縮小の強制（`settings get global display_scaling_force`）：有効（1）の場合はディスプレイの拡大縮小が無効化されている設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、13797行目）
  - モックテストにシナリオAFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiスキャンを常に許可（`settings get global wifi_scan_always_enabled`）：有効（1）の場合はWi-Fiオフ時でもスキャンが可能な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名と説明を確認、14709行目）
  - BLEスキャンを常に許可（`settings get global ble_scan_always_enabled`）：有効（1）の場合はBluetoothオフ時でもBLEスキャンが可能な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、14872行目）
  - モックテストにシナリオAGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - シアターモード（`settings get global theater_mode_on`）：有効（1）の場合は画面を消灯し通知で起こさない設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13094行目）
  - Wi-Fiディスプレイ（`settings get global wifi_display_on`）：有効（1）の場合はワイヤレスディスプレイ接続が有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、14599行目）
  - モックテストにシナリオAHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ウィンドウ影のコンポジター描画（`settings get global render_shadows_in_compositor`）：有効（1）の場合はウィンドウの影をシステムコンポジターが描画する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13710行目）
  - RTLレイアウトの強制（`settings get global debug.force_rtl`）：有効（1）の場合はレイアウト方向が右から左へ強制される設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、17252行目）
  - モックテストにシナリオAIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - サイレントモード（`settings get global zen_mode`）：0以外の値（1=重要な通知のみ／2=通知なし／3=アラームのみ）の場合は通知を制限するサイレントモードが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名と値の意味を確認）
  - バッテリーセーバー（`settings get global low_power`）：有効（1）の場合はバッテリーセーバーが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上。LOW_POWER_MODE のキー名は "low_power"）
  - モックテストにシナリオAJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 機内モード（`settings get global airplane_mode_on`）：有効（1）の場合は機内モードが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名と説明を確認）
  - データローミング（`settings get global data_roaming`）：有効（1）の場合はデータローミングが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上。0 = false／1 = true）
  - モックテストにシナリオAKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 日時の自動設定（`settings get global auto_time`）：手動（0）の場合は日時が自動設定でない状態として「検出あり」に分類し、自動（1）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名と「1=yes, 0=no (manual)」の説明を確認）
  - タイムゾーンの自動設定（`settings get global auto_time_zone`）：手動（0）の場合はタイムゾーンが自動設定でない状態として「検出あり」に分類し、自動（1）の場合は「検出なし」（同上）
  - モックテストにシナリオALを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Bluetooth（`settings get global bluetooth_on`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名と「0=disabled, 1=enabled」の説明を確認）
  - Wi-Fi（`settings get global wifi_on`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同上）
  - モックテストにシナリオAMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - グローバルHTTPプロキシ（`settings get global http_proxy`）：ホストが設定されている場合は全通信がプロキシ経由になる設定として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15614行目）
  - キャプティブポータル検出（`settings get global captive_portal_mode`）：標準（1）以外（0=検出しない／2=検出を避ける）の場合は標準と異なる検出設定として「検出あり」に分類し、標準（1）の場合は「検出なし」（同上、15458行目）
  - モックテストにシナリオANを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - モバイルデータ（`settings get global mobile_data`）：無効（0）の場合はユーザーにより無効化されている設定として「検出あり」に分類し、許可（1）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13900行目）
  - ヘッドアップ通知（`settings get global heads_up_notifications_enabled`）：無効（0）の場合は「検出あり」に分類し、有効（1）の場合は「検出なし」（同上、17468行目。値は HEADS_UP_OFF=0／HEADS_UP_ON=1）
  - モックテストにシナリオAOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - インストール場所の選択（`settings get global set_install_location`）：有効（1）の場合はユーザーがデフォルトのインストール場所を選べる設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15572行目）
  - デフォルトのインストール場所（`settings get global default_install_location`）：自動（0）以外に固定されている場合は「検出あり」に分類し、自動（0）の場合は「検出なし」（同上、15582行目。値は 0=自動／1=内部／2=SDカード）
  - モックテストにシナリオAPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiディスプレイ認証モード（`settings get global wifi_display_certification_on`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14607行目）
  - Wi-Fi接続時のMACランダム化（`settings get global wifi_connected_mac_randomization_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、15009行目。既定は無効で、1で有効化される旨が記載されている）
  - モックテストにシナリオAQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ARTデバッグ可能アプリの検証（`settings get global art_verifier_verify_debuggable`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16132行目。0=無効／1=有効と記載されている）
  - 初回クラッシュダイアログ（`settings get global show_first_crash_dialog`）：有効（1）の場合はフォアグラウンドプロセスのクラッシュ時にダイアログを表示する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、19085行目。0以外の値でダイアログを表示する旨が記載されている）
  - モックテストにシナリオARを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ウィンドウブラーの無効化（`settings get global disable_window_blurs`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16506行目。boolean（1 or 0）と記載されている）
  - アプリエラーの報告送信（`settings get global send_action_app_error`）：有効（1）の場合はクラッシュ／ANR時に ACTION_APP_ERROR を送る設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、15232行目。int（0 = disallow, 1 = allow）と記載されている）
  - モックテストにシナリオASを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - エラーダイアログの非表示（`settings get global hide_error_dialogs`）：有効（1）の場合はクラッシュ／ANRダイアログを表示しない設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16990行目。0以外の値で全てのシステムエラーダイアログを隠す旨が記載されている）
  - バック操作のプレビューアニメーション（`settings get global enable_back_animation`）：有効（1）の場合はバックジェスチャー／バックボタンでプレビューアニメーションを再生する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、17379行目）
  - モックテストにシナリオATを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiスキャンのスロットリング（`settings get global wifi_scan_throttle_enabled`）：有効（1）の場合は Wi-Fi スキャンの頻度制限が有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14862行目。int（0 for false, 1 for true）と記載されている）
  - クラッシュダイアログの再起動オプション（`settings get global show_restart_in_crash_dialog`）：有効（1）の場合はクラッシュダイアログにアプリ再起動の選択肢を表示する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、19092行目。0以外の値で再起動オプションを表示する旨が記載されている）
  - モックテストにシナリオAUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - アダプティブ接続（`settings get global adaptive_connectivity_enabled`）：有効（1）の場合は接続状況に応じてネットワークを切り替える設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、12565行目。「Whether the Adaptive connectivity option is enabled」と記載されている）
  - アシストGPS（`settings get global assisted_gps_enabled`）：有効（1）の場合は測位を補助するアシストGPSが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、13495行目。「Whether assisted GPS should be enabled or not」と記載されている）
  - モックテストにシナリオAVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 衛星モード（`settings get global satellite_mode_enabled`）：有効（1）の場合は衛星無線がオンになり他の無線がオフになる設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13154行目。「When this setting is set to 0, it means the satellite mode is disabled. When this setting is set to 1, it means the satellite mode is enabled」と記載されている）
  - ロック画面からのユーザー追加（`settings get global add_users_when_locked`）：許可（1）の場合はロック画面からユーザーやゲストを追加できる設定として「検出あり」に分類し、不許可（0）の場合は「検出なし」（同上、13049行目。「Whether users are allowed to add more users or guest from lockscreen」と記載されている）
  - モックテストにシナリオAWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ADBセッションの失効時切断（`settings get global adb_disconnect_sessions_on_revoke`）：有効（1）の場合はデバッグ承認の取り消し時に既存のADBセッション（USB／Wi-Fi両方）を切断する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13472行目。「Whether existing ADB sessions over both USB and Wifi should be terminated when the user revokes debugging authorizations」と記載されている）
  - ビュー属性の保存を許可されたアプリ（`settings get global debug_view_attributes_application_package`）：パッケージ名が設定されている場合はビューの属性データを保存できるアプリが指定されている設定として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、13487行目。「Which application package is allowed to save View attribute data」と記載されている）
  - モックテストにシナリオAXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - USBマスストレージ（`settings get global usb_mass_storage_enabled`）：有効（1）の場合はUSBマスストレージが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14481行目。「USB Mass Storage Enabled」と記載されている）
  - テザリングのDUN APN必須（`settings get global tether_dun_required`）：必須（1）の場合はテザリングにDUN APNが必須の設定として「検出あり」に分類し、不要（0）の場合は「検出なし」（同上、14416行目。「Used to require DUN APN on the device or not」と記載されている）
  - モックテストにシナリオAYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiウェイクアップ（`settings get global wifi_wakeup_enabled`）：有効（1）の場合はWi-Fiを自動でオンにするウェイクアップ機能が有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14748行目。「Value to specify if Wi-Fi Wakeup feature is enabled. Type: int (0 for false, 1 for true)」と記載されている。キー自体は非推奨化されているが Global の実在キーとして確認）
  - 不良Wi-Fiの回避（`settings get global network_avoid_bad_wifi`）：回避する（1）の場合はインターネット接続を失ったWi-Fiから自動で切り替える設定として「検出あり」に分類し、回避しない（0）の場合は「検出なし」（同上、14550行目。「Whether to automatically switch away from wifi networks that lose Internet access」と記載されている。未設定（null）はユーザーへ確認する意味のため「未確認」に分類）
  - モックテストにシナリオAZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - オープンネットワークの通知（`settings get global wifi_networks_available_notification_on`）：通知する（1）の場合は接続可能なオープンネットワークが見つかった時に通知する設定として「検出あり」に分類し、通知しない（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14641行目。「Whether to notify the user of open networks」と記載されている。キー自体は Android O 以降この設定では制御されない旨の非推奨注記があるが Global の実在キーとして確認）
  - キャプティブポータルのHTTPS検証（`settings get global captive_portal_use_https`）：無効化（0）の場合はネットワーク検証でのHTTPS使用が無効化されている設定として「検出あり」に分類し、有効（1）の場合は「検出なし」（同上、15537行目。「Whether to use HTTPS for network validation. This is enabled by default and the setting needs to be set to 0 to disable it」と記載されているため、通常と逆に 0 を「検出あり」とする）
  - モックテストにシナリオBAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - キャプティブポータルのHTTP検証URL（`settings get global captive_portal_http_url`）：URLが設定されている場合は標準と異なる検証先URLが指定されている設定として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15498行目。「The URL used for HTTP captive portal detection upon a new connection. A 204 response code from the server is used for validation」と記載されている）
  - Wi-Fiスリープポリシー（`settings get global wifi_sleep_policy`）：スリープさせない（2）の場合はWi-Fiをスリープさせない設定として「検出あり」に分類し、標準（0）／充電中のみスリープさせない（1）の場合は「検出なし」（同上、13220行目。「The policy for deciding when Wi-Fi should go to sleep」と記載され、値は WIFI_SLEEP_POLICY_DEFAULT／NEVER_WHILE_PLUGGED／NEVER のいずれか。キー自体は非推奨化されているが Global の実在キーとして確認）
  - モックテストにシナリオBBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - キャプティブポータルのHTTPS検証URL（`settings get global captive_portal_https_url`）：URLが設定されている場合は標準と異なる検証先URLが指定されている設定として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15489行目。「The URL used for HTTPS captive portal detection upon a new connection. A 204 response code from the server is used for validation」と記載されている）
  - ネットワークの推奨（`settings get global network_recommendations_enabled`）：有効（1）の場合はネットワークの推奨が有効な設定として「検出あり」に分類し、無効（0）／強制無効（-1）の場合は「検出なし」（同上、14807行目。有効値は1、無効は0、強制無効は-1と記載され、キーは非推奨化されているが Global の実在キーとして確認）
  - モックテストにシナリオBCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - キャプティブポータルのフォールバックURL（`settings get global captive_portal_fallback_url`）：URLが設定されている場合は標準と異なるフォールバック検証先URLが指定されている設定として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15507行目。「The URL used for fallback HTTP captive portal detection」と記載されている）
  - Wi-FiのDHCPリトライ上限（`settings get global wifi_max_dhcp_retry_count`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない（空／null）場合は「未確認」（同上、15036行目。IPアドレス取得に失敗したアクセスポイントへの再接続試行回数の上限と記載されている）
  - モックテストにシナリオBDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiの国コード（`settings get global wifi_country_code`）：値が設定されている場合は802.11の国コードが明示的に設定されている設定として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14665行目。「802.11 country code in ISO 3166 format」と記載されている）
  - Wi-Fiの周波数帯（`settings get global wifi_frequency_band`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない（空／null）場合は「未確認」（同上、15067行目。「The operational wifi frequency band」と記載され、値は自動／5GHz／2.4GHzのいずれか）
  - モックテストにシナリオBEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiウォッチドッグ（`settings get global wifi_watchdog_on`）：有効（1）の場合はWi-Fiウォッチドッグが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14977行目。「Whether the Wi-Fi watchdog is enabled」と記載されている）
  - Wi-Fi不良ネットワークテスト（`settings get global wifi_watchdog_poor_network_test_enabled`）：無効（0）の場合は不良ネットワーク回避テストが無効化されている設定として「検出あり」に分類し、有効（1）の場合は「検出なし」（同上、14986行目。機能は既定で有効で、設定を0にすると無効になると記載されている）
  - モックテストにシナリオBFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワークスコアのUI表示（`settings get global network_scoring_ui_enabled`）：有効（1）の場合はネットワーク品質スコアとバッジをUIに表示する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14775行目。「Value to specify whether network quality scores and badging should be shown in the UI. Type: int (0 for false, 1 for true)」と記載されている）
  - テザリングの旧DHCPサーバー（`settings get global tether_enable_legacy_dhcp_server`）：有効（1）の場合は旧dnsmasq DHCPサーバーを使う設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、14449行目。「Use the old dnsmasq DHCP server for tethering instead of the framework implementation」と記載されている）
  - モックテストにシナリオBGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - MHL入力の自動切替（`settings get global mhl_input_switching_enabled`）：有効（1）の場合はモバイル端末を接続した時にTVがMHLポートへ切り替える設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13884行目。「Whether TV will switch to MHL port when a mobile device is plugged in. (0 = false, 1 = true)」と記載されている）
  - MHL接続時の充電（`settings get global mhl_power_charge_enabled`）：有効（1）の場合はMHLポートに接続したモバイル端末をTVが充電する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、13891行目。「Whether TV will charge the mobile device connected at MHL port. (0 = false, 1 = true)」と記載されている）
  - モックテストにシナリオBHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 通話の自動リトライ（`settings get global call_auto_retry`）：有効（1）の場合はCDMA系の通話で自動リトライが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16561行目。「CDMA only settings Whether the auto retry is enabled. The value is boolean (1 or 0).」と記載されている）
  - 緊急アフォーダンスの必要状態（`settings get global emergency_affordance_needed`）：1の場合は緊急アフォーダンスが必要と判定されている状態として「検出あり」に分類し、0の場合は「検出なし」（同上、16569行目。「A setting that can be read whether the emergency affordance is currently needed. The value is a boolean (1 or 0).」と記載されている）
  - モックテストにシナリオBIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 機内モードで無効化する無線（`settings get global airplane_mode_radios`）：一覧が設定されている場合は機内モード時に無効化される無線が指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13162行目。「A comma separated list of radios that need to be disabled when airplane mode is on.」と記載されている）
  - 機内モードで再有効化できる無線（`settings get global airplane_mode_toggleable_radios`）：一覧が設定されている場合は機内モード時でも手動で再有効化できる無線が指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、13174行目。「A comma separated list of radios that should to be disabled when airplane mode is on, but can be manually reenabled by the user.」と記載されている）
  - モックテストにシナリオBJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 衛星モードで無効化する無線（`settings get global satellite_mode_radios`）：一覧が設定されている場合は衛星モード時に無効化される無線が指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13140行目。「A comma separated list of radios that need to be disabled when satellite mode is on.」と記載されている）
  - Bluetooth相互運用回避リスト（`settings get global bluetooth_interoperability_list`）：一覧が設定されている場合はBluetoothの相互運用のための回避策が指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、13207行目。「A semi-colon separated list of Bluetooth interoperability workarounds.」と記載されている）
  - モックテストにシナリオBKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 着信音のランピング（`settings get global apply_ramping_ringer`）：有効（1）の場合は着信音が徐々に大きくなる設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13067行目。「Whether applying ramping ringer on incoming phone call ringtone. 1 = apply ramping ringer / 0 = do not apply ramping ringer」と記載されている）
  - ネットワークウォッチリスト（`settings get global network_watchlist_enabled`）：有効（1）の場合はネットワークウォッチリスト機能が有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、16429行目。「Whether or not Network Watchlist feature is enabled. Type: int (0 for false, 1 for true) Default: 0」と記載されている）
  - モックテストにシナリオBLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ドック音（`settings get global dock_sounds_enabled`）：有効（1）の場合はドック接続時の音を鳴らす設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13324行目。「Whether to play a sound for dock events.」と記載されている）
  - 電源音（`settings get global power_sounds_enabled`）：有効（1）の場合は電池残量低下などの電源関連の音を鳴らす設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、13367行目。「Whether to play a sound for low-battery alerts.」と記載されている）
  - モックテストにシナリオBMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ドック音（アクセシビリティ時）（`settings get global dock_sounds_enabled_when_accessbility`）：有効（1）の場合はアクセシビリティサービス利用時にドック接続時の音を鳴らす設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13331行目。「Whether to play a sound for dock events, only when an accessibility service is on.」と記載されている。キー値の綴りは AOSP 側の表記どおり "accessbility"）
  - 充電音（`settings get global charging_sounds_enabled`）：有効（1）の場合は充電イベントで音を鳴らす設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、13397行目。「Whether to play a sound for charging events.」と記載されている）
  - モックテストにシナリオBNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 充電バイブレーション（`settings get global charging_vibration_enabled`）：有効（1）の場合はワイヤレス充電イベントでバイブレーションする設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13405行目。「Whether to vibrate for wireless charging events.」と記載されている）
  - ドック音声メディア出力（`settings get global dock_audio_media_enabled`）：有効（1）の場合はメディア再生にドックの音声出力を使う設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、16999行目。「Use Dock audio output for media: 0 = disabled / 1 = enabled」と記載されている）
  - モックテストにシナリオBOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク統計（`settings get global netstats_enabled`）：有効（1）の場合はネットワーク使用量の統計収集が有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13958行目）
  - ユーザーの切り替え（`settings get global user_switcher_enabled`）：有効（1）の場合はユーザーの切り替え・作成が許可されている設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、14495行目。「Whether or not switching/creating users is enabled by user.」と記載されている）
  - モックテストにシナリオBPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク統計サンプリング（`settings get global netstats_sample_enabled`）：有効（1）の場合はネットワーク統計のサンプリングが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13974行目）
  - ネットワーク統計の拡張（`settings get global netstats_augment_enabled`）：有効（1）の場合はネットワーク統計の拡張収集が有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、13977行目）
  - モックテストにシナリオBQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク統計のサブタイプ統合（`settings get global netstats_combine_subtype_enabled`）：有効（1）の場合はネットワーク統計のサブタイプ統合が有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13980行目）
  - ネットワーク統計のポーリング間隔（`settings get global netstats_poll_interval`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（同上、13961行目）
  - モックテストにシナリオBRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク統計の時刻キャッシュ最大保持期間（`settings get global netstats_time_cache_max_age`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（AOSP の Settings.java で Settings.Global のキー名を確認、13968行目）
  - ネットワーク統計のグローバルアラートバイト数（`settings get global netstats_global_alert_bytes`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（同上、13971行目）
  - モックテストにシナリオBSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク統計のデバイス別バケット期間（`settings get global netstats_dev_bucket_duration`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（AOSP の Settings.java で Settings.Global のキー名を確認、NETSTATS_DEV_BUCKET_DURATION の定義行）
  - ネットワーク統計のデバイス別永続化バイト数（`settings get global netstats_dev_persist_bytes`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（同上、NETSTATS_DEV_PERSIST_BYTES の定義行）
  - モックテストにシナリオBTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク統計のUID別バケット期間（`settings get global netstats_uid_bucket_duration`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（AOSP の Settings.java で Settings.Global のキー名を確認、NETSTATS_UID_BUCKET_DURATION の定義行）
  - ネットワーク統計のUID別永続化バイト数（`settings get global netstats_uid_persist_bytes`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（同上、NETSTATS_UID_PERSIST_BYTES の定義行）
  - モックテストにシナリオBUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク統計のUIDタグ別バケット期間（`settings get global netstats_uid_tag_bucket_duration`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（AOSP の Settings.java で Settings.Global のキー名を確認、NETSTATS_UID_TAG_BUCKET_DURATION の定義行）
  - ネットワーク統計のUIDタグ別永続化バイト数（`settings get global netstats_uid_tag_persist_bytes`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（同上、NETSTATS_UID_TAG_PERSIST_BYTES の定義行）
  - モックテストにシナリオBVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク統計のデバイス別ローテーション期間（`settings get global netstats_dev_rotate_age`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（AOSP の Settings.java で Settings.Global のキー名を確認、NETSTATS_DEV_ROTATE_AGE は13991行目）
  - ネットワーク統計のデバイス別削除期間（`settings get global netstats_dev_delete_age`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（同上、NETSTATS_DEV_DELETE_AGE は13994行目）
  - モックテストにシナリオBWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク統計のUID別ローテーション期間（`settings get global netstats_uid_rotate_age`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（AOSP の Settings.java で Settings.Global のキー名を確認、NETSTATS_UID_ROTATE_AGE は14004行目）
  - ネットワーク統計のUID別削除期間（`settings get global netstats_uid_delete_age`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（同上、NETSTATS_UID_DELETE_AGE は14007行目）
  - モックテストにシナリオBXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク統計のUIDタグ別ローテーション期間（`settings get global netstats_uid_tag_rotate_age`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（AOSP の Settings.java で Settings.Global のキー名を確認、NETSTATS_UID_TAG_ROTATE_AGE は14019行目）
  - ネットワーク統計のUIDタグ別削除期間（`settings get global netstats_uid_tag_delete_age`）：値が明示的に設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（同上、NETSTATS_UID_TAG_DELETE_AGE は14022行目）
  - モックテストにシナリオBYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワークポリシーのクォータ（`settings get global netpolicy_quota_enabled`）：1=検出あり／0=検出なし（AOSP の Settings.java で Settings.Global のキー名を確認、NETPOLICY_QUOTA_ENABLED は14026行目）
  - ネットワークポリシーのクォータ無制限（`settings get global netpolicy_quota_unlimited`）：1=検出あり／0=検出なし（同上、NETPOLICY_QUOTA_UNLIMITED は14029行目）
  - モックテストにシナリオBZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワークポリシーのクォータ制限（`settings get global netpolicy_quota_limited`）：1=検出あり／0=検出なし（AOSP の Settings.java で Settings.Global のキー名を確認、NETPOLICY_QUOTA_LIMITED は14032行目）
  - ネットワークポリシーのクォータジョブ比率（`settings get global netpolicy_quota_frac_jobs`）：値が設定されていれば検出あり（同上、NETPOLICY_QUOTA_FRAC_JOBS は14035行目）
  - モックテストにシナリオCAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワークポリシーのクォータマルチパス比率（`settings get global netpolicy_quota_frac_multipath`）：値が設定されていれば検出あり（AOSP の Settings.java で Settings.Global のキー名を確認、NETPOLICY_QUOTA_FRAC_MULTIPATH は14038行目）
  - ネットワークポリシーのオーバーライド（`settings get global netpolicy_override_enabled`）：1=検出あり／0=検出なし（同上、NETPOLICY_OVERRIDE_ENABLED は14043行目）
  - モックテストにシナリオCBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - キャプティブポータルの検出有効（`settings get global captive_portal_detection_enabled`）：0=検出あり（検出が無効化されている）／1=検出なし（AOSP の Settings.java で Settings.Global のキー名を確認、CAPTIVE_PORTAL_DETECTION_ENABLED は15470行目）
  - キャプティブポータルのサーバー（`settings get global captive_portal_server`）：値が設定されていれば検出あり（同上、CAPTIVE_PORTAL_SERVER は15480行目）
  - モックテストにシナリオCCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - プライベートDNSのモード（`settings get global private_dns_mode`）：hostname=検出あり（特定プロバイダー指定）／off=検出あり（無効化）／opportunistic=検出なし（自動）（AOSP の Settings.java で Settings.Global のキー名を確認、PRIVATE_DNS_MODE は15681行目）
  - プライベートDNSのプロバイダー（`settings get global private_dns_specifier`）：値が設定されていれば検出あり（同上、PRIVATE_DNS_SPECIFIER は15687行目）
  - モックテストにシナリオCDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - DNSリゾルバの最小サンプル数（`settings get global dns_resolver_min_samples`）：値が設定されていれば検出あり（AOSP の Settings.java で Settings.Global のキー名を確認、DNS_RESOLVER_MIN_SAMPLES は14182行目）
  - DNSリゾルバの最大サンプル数（`settings get global dns_resolver_max_samples`）：値が設定されていれば検出あり（同上、DNS_RESOLVER_MAX_SAMPLES は14189行目）
  - モックテストにシナリオCEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - DNSリゾルバのサンプル有効期間（`settings get global dns_resolver_sample_validity_seconds`）：値が設定されていれば検出あり（AOSP の Settings.java で Settings.Global のキー名を確認、DNS_RESOLVER_SAMPLE_VALIDITY_SECONDS は14165行目）
  - DNSリゾルバの成功しきい値（`settings get global dns_resolver_success_threshold_percent`）：値が設定されていれば検出あり（同上、DNS_RESOLVER_SUCCESS_THRESHOLD_PERCENT は14173行目）
  - モックテストにシナリオCFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - NTPサーバー（`settings get global ntp_server`）：値が設定されていれば検出あり（AOSP の Settings.java で Settings.Global のキー名を確認、NTP_SERVER は14128行目）
  - NTPタイムアウト（`settings get global ntp_timeout`）：値が設定されていれば検出あり（同上、NTP_TIMEOUT は14139行目）
  - モックテストにシナリオCGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - OTA自動更新の無効化（`settings get global ota_disable_automatic_update`）：1=検出あり／0=検出なし（AOSP の Settings.java で Settings.Global のキー名を確認、OTA_DISABLE_AUTOMATIC_UPDATE は14200行目）
  - 16Kページサイズカーネル（`settings get global enable_16k_pages`）：1=検出あり／0=検出なし（同上、ENABLE_16K_PAGES は14210行目）
  - モックテストにシナリオCHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ゲスト終了時のゲスト削除（`settings get global remove_guest_on_exit`）：有効（1）の場合はゲストモード終了時にゲストユーザーが削除される設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、REMOVE_GUEST_ON_EXIT は13057行目）
  - デバイスのプロビジョニング（`settings get global device_provisioned`）：未完了（0）の場合は初期セットアップが完了していない状態として「検出あり」に分類し、完了（1）の場合は「検出なし」（同上、DEVICE_PROVISIONED は13734行目。「0 = false, 1 = true」の説明を確認）
  - モックテストにシナリオCIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ソフトAPのタイムアウト（`settings get global soft_ap_timeout_enabled`）：有効（1）の場合は接続デバイスがない状態が続くとソフトウェアアクセスポイントが自動で停止する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、SOFT_AP_TIMEOUT_ENABLED は14735行目。「int (0 for false, 1 for true)」の説明を確認）
  - UWB（`settings get global uwb_enabled`）：有効（1）の場合は超広帯域無線が有効化されている設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、UWB_ENABLED は14764行目）
  - モックテストにシナリオCJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - テザリング対応（`settings get global tether_supported`）：有効（1）の場合はテザリングが利用可能な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、TETHER_SUPPORTED は14408行目。「Used to disable Tethering on a device - defaults to true」の説明を確認）
  - 起動時のセルラー有効化（`settings get global enable_cellular_on_boot`）：有効（1）の場合は起動時にセルラーが有効化される設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、ENABLE_CELLULAR_ON_BOOT は18795行目。「The value 1 - enable, 0 - disable」の説明を確認）
  - モックテストにシナリオCKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - タイムゾーンの明示設定（`settings get global auto_time_zone_explicit`）：有効（1）の場合はタイムゾーンが明示的に設定された状態として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、AUTO_TIME_ZONE_EXPLICIT は13289行目。「1="has been set explicitly"」の説明を確認）
  - モーションの削減（`settings get global reduce_motion`）：有効（1）の場合はモーションとアニメーションを減らす機能が有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、REDUCE_MOTION は20433行目。「Whether the device has enabled the feature to reduce motion and animation (0 = false, 1 = true)」の説明を確認）
  - モックテストにシナリオCLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ディスク統計ログ（`settings get global enable_diskstats_logging`）：有効（1）の場合はディスク統計のログ記録タスクが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、ENABLE_DISKSTATS_LOGGING は18881行目。「Whether the diskstats logging task is enabled/disabled」の説明を確認）
  - 動的省電力（`settings get global dynamic_power_savings_enabled`）：有効（1）の場合は動的な省電力ヒントが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、DYNAMIC_POWER_SAVINGS_ENABLED は16894行目。「The setting which backs the setDynamicPowerSaveHint api in PowerManager」の説明を確認）
  - モックテストにシナリオCMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiの常時要求（`settings get global wifi_always_requested`）：有効（1）の場合は高優先度ネットワーク接続時もWi-Fiデータ接続を維持する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、WIFI_ALWAYS_REQUESTED は13946行目。「Whether the wifi data connection should remain active even when higher priority networks like Ethernet are active (0 = disabled, 1 = enabled)」の説明を確認）
  - fstrimの強制間隔（`settings get global fstrim_mandatory_interval`）：値が設定されていれば、前回fstrimからの経過時間（ミリ秒）で起動時に強制実行する間隔が明示された設定として「検出あり」に分類し、未設定の場合は「検出なし」（同上、FSTRIM_MANDATORY_INTERVAL は14268行目。「Time since last fstrim (milliseconds) after which we force one to happen during device startup」の説明を確認）
  - モックテストにシナリオCNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiの拡張自動接続（`settings get global wifi_enhanced_auto_join`）：有効（1）の場合はフレームワークがWi-Fiへの自動接続を担う設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、WIFI_ENHANCED_AUTO_JOIN は14954行目。「whether frameworks handles wifi auto-join」の説明を確認）
  - Wi-FiネットワークのRSSI表示（`settings get global wifi_network_show_rssi`）：有効（1）の場合は設定画面でWi-Fiネットワークの受信信号強度を表示する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、WIFI_NETWORK_SHOW_RSSI は14962行目。「whether settings show RSSI」の説明を確認）
  - モックテストにシナリオCOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - アダプティブ充電（`settings get global adaptive_charging_enabled`）：有効（1）の場合はバッテリー保護のために充電速度を調整する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、ADAPTIVE_CHARGING_ENABLED は12772行目）
  - 高度な保護モード（`settings get global advanced_protection_mode`）：有効（1）の場合は高度な保護機能が有効化されている設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、ADVANCED_PROTECTION_MODE は13013行目）
  - モックテストにシナリオCPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - アプリスタンバイ（`settings get global app_standby_enabled`）：有効（1）の場合は使用頻度の低いアプリを制限する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、APP_STANDBY_ENABLED は16326行目）
  - アダプティブバッテリー（`settings get global adaptive_battery_management_enabled`）：有効（1）の場合はバッテリー管理を自動で最適化する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、ADAPTIVE_BATTERY_MANAGEMENT_ENABLED は16337行目）
  - モックテストにシナリオCQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - アプリの自動制限（`settings get global app_auto_restriction_enabled`）：有効（1）の場合は問題のある動作をしたアプリを自動で制限する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、APP_AUTO_RESTRICTION_ENABLED は16350行目）
  - 小容量バッテリー向け強制アプリスタンバイ（`settings get global forced_app_standby_for_small_battery_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、FORCED_APP_STANDBY_FOR_SMALL_BATTERY_ENABLED は16360行目）
  - モックテストにシナリオCRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 小容量バッテリー向け不在時無線オフ（`settings get global user_absent_radios_off_for_small_battery_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、USER_ABSENT_RADIOS_OFF_FOR_SMALL_BATTERY_ENABLED は16370行目）
  - 小容量バッテリー向け不在時タッチオフ（`settings get global user_absent_touch_off_for_small_battery_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、USER_ABSENT_TOUCH_OFF_FOR_SMALL_BATTERY_ENABLED は16380行目）
  - モックテストにシナリオCSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 連絡先メタデータ同期（`settings get global contact_metadata_sync_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（Android Developers の Settings.Global API リファレンスでキー名と値を確認、CONTACT_METADATA_SYNC_ENABLED）
  - デバイスオーナーのWi-Fi設定ロックダウン（`settings get global wifi_device_owner_configs_lockdown`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、WIFI_DEVICE_OWNER_CONFIGS_LOCKDOWN）
  - モックテストにシナリオCTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - SMS送信チェックの最大件数（`settings get global sms_outgoing_check_max_count`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14372行目）
  - SMS送信チェックの間隔（`settings get global sms_outgoing_check_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、14363行目）
  - モックテストにシナリオCUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - SMSショートコード確認（`settings get global sms_short_code_confirmation`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14382行目）
  - SMSショートコード判定ルール（`settings get global sms_short_code_rule`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、14392行目）
  - モックテストにシナリオCVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - デフォルトDNSサーバー（`settings get global default_dns_server`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15668行目）
  - 不良ネットワーク時のデータ回復（`settings get global data_stall_recovery_on_bad_network`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、15554行目）
  - モックテストにシナリオCWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - モバイルデータアクティビティタイムアウト（`settings get global data_activity_timeout_mobile`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13558行目）
  - Wi-Fiデータアクティビティタイムアウト（`settings get global data_activity_timeout_wifi`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、13565行目）
  - モックテストにシナリオCXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - PDPウォッチドッグのポーリング間隔（`settings get global pdp_watchdog_poll_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - PDPウォッチドッグの長時間ポーリング間隔（`settings get global pdp_watchdog_long_poll_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオCYを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - アクティビティのサイズ変更を強制（`settings get global force_resizable_activities`）：有効（1）の場合は全てのアクティビティがマルチウィンドウ用にサイズ変更可能になる設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13658行目）
  - フリーフォームウィンドウサポート（`settings get global enable_freeform_support`）：有効（1）の場合は実験的なフリーフォームウィンドウが有効な設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、13666行目）
  - モックテストにシナリオSを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - ANGLEを全アプリに使用（`settings get global angle_gl_driver_all_angle`）：有効（1）の場合は全てのアプリがANGLEをOpenGLドライバーとして使う設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16662行目）
  - ANGLE使用中ダイアログ（`settings get global show_angle_in_use_dialog_box`）：有効（1）の場合はANGLE使用時にダイアログを表示する設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（同上、16696行目）
  - モックテストにシナリオRを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - セカンダリディスプレイのシミュレーション（`settings get global overlay_display_devices`）：表示仕様が設定されている場合は仮想ディスプレイが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - ANGLEデバッグパッケージ（`settings get global angle_debug_package`）：パッケージ名が設定されている場合は ANGLE デバッグ用のパッケージが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオQを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - ビュー属性の検査（`settings get global debug_view_attributes`）：有効（1）の場合はビューの属性を検査できる設定として「検出あり」に分類（AOSP の Settings.java で Settings.Global のキー名を確認）
  - テザリングハードウェアアクセラレーション（`settings get global tether_offload_disabled`）：無効化（1）の場合はテザリングのハードウェア支援がオフになっている設定として「検出あり」に分類し、有効（0）の場合は「検出なし」（同上）
  - モックテストにシナリオPを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - GPUデバッグレイヤー（`settings get global enable_gpu_debug_layers`）：有効（1）の場合はGPUデバッグレイヤーの読み込みが許可される設定として「検出あり」に分類（AOSP の Settings.java で Settings.Global のキー名を確認）
  - GPUデバッグアプリ（`settings get global gpu_debug_app`）：パッケージ名が設定されている場合はGPUデバッグレイヤーを読み込めるアプリが指定されている状態として「検出あり」に分類し、未設定（空／null）の場合は「検出なし」
  - モックテストにシナリオOを追加
- シェル版のセクション5（開発者向け設定）にさらに2項目を追加
  - タップを表示（`settings get global show_touches`）：有効（1）の場合は画面タップ位置が視覚的に表示される設定として「検出あり」に分類（AOSP の Settings.java で Settings.Global のキー名を確認）
  - ポインタの位置（`settings get global pointer_location`）：有効（1）の場合はタッチ座標のオーバーレイが表示される設定として「検出あり」に分類
  - モックテストにシナリオNを追加


## [1.2.0] - 2026-12-02

v1.2.0 のテーマは「レポートの機械可読化と Google サービス／DRM の可視化」（Issue #2・#3 の完了）。
シェル版に `--json`／`--diff` を追加し、シェル版・APK版の双方に Google サービスと DRM のセクションを新設した。

> **実機表示確認について（正直な線引き）**：本リリースでは、APK版セクション9（Widevine L1/L3 表示・GMS表示）の実機表示確認と、シェル版 `--json`／`--diff` の実機実行確認が**未実施**です。確認用端末（Pixel）がオフラインのため実施できておらず、APK はビルドと署名検証までの確認です。端末復帰後に実測し、結果はこの CHANGELOG とリリースノートへ追記します。

### Fixed

- `--json` の message が、sed / tr の無い最小環境では全て空文字になるバグを修正
  - 原因は `json_escape` が sed と tr のパイプラインだったこと（モックの最小 PATH で実測：25件全ての message が空だった）。`--diff` の突き合わせも message がキーなので同じ環境では壊れていた
  - `json_escape` をシェルの組み込み機能だけの実装に書き換え（マルチバイト文字はバイト列のまま素通し）。シナリオEに message の内容アサーションを追加して回帰を検出できるようにした

### Added

- APK版にセクション「9. Google サービスと DRM」を追加（Issue #3 の残り。これで Issue #3 の候補3件はシェル版・APK版を通して全て実装済み）
  - GMS 系3パッケージ（Google Play 開発者サービス／Google Services Framework／Play ストア）の有無を、シェル版と同じ文言で情報表示。あわせてマニフェストの <queries> に3パッケージを追加した（Android 11 以降のパッケージ可視性では、宣言がないと導入済みでも「見つからない」になるため）
  - Widevine セキュリティレベル (L1/L3) を MediaDrm で取得して表示し、シェル版で「未確認」だった項目を確定できるようにした。解釈ロジックは Android 非依存の Widevine ヘルパーに分離し、JVM 単体テスト（tests/drm/WidevineTest.java、全14件合格）を追加
  - APK はビルドと署名検証までを確認。実機での表示確認は未実施のため、次回リリース時の実測課題として残す

- シェル版にセクション「8. Google サービスと DRM」を追加（Issue #3 の一部）
  - Google Play 開発者サービス／Google Services Framework／Play ストアの有無を情報として表示（パッケージ名だけでは本物GMSかmicroGか区別できない旨を明記）
  - Widevine セキュリティレベル (L1/L3) はシェルからは判定できないため、Play Integrity と同じ流儀で「未確認」と理由を明示（レベルの確定はアプリ版の MediaDrm 側の課題として Issue #3 に残す）
  - モック pm に GMS 系パッケージと `nogms` シナリオを追加し、シナリオGで有無の両分岐を検証
- ルート管理系の痕跡に Zygisk / LSPosed 系モジュール名の照合を追加（Issue #3 の一部）
  - `/data/adb/modules` 配下のモジュール名に zygisk／lsposed／riru を含むものを検出（読み取り専用の名前照合のみ）。痕跡パスに `/data/adb/lspd` も追加
  - テスト用に `ROOTDIAG_MODULES_DIR` でモジュール置き場を差し替え可能にし、シナリオGで検証
- シェル版に `--json [保存先]` オプションを追加（Issue #2 の前半）
  - テキストレポートと同じ内容を機械可読な JSON で出力する：端末情報、集計（検出あり／なし／未確認／情報）、カテゴリ状態（su／root_manager／boot／build／selinux／system／developer／play_integrity）、全チェック項目の配列（status と message）
  - 読み取り専用・外部通信なし・追加パーミッションなしの設計原則は変更なし
  - モックテストにシナリオE（--json）を追加し、clean／rooted 両環境で JSON のパースとカテゴリ・集計の一致を検証（全29件）
- シェル版に `--diff 旧.json 新.json` オプションを追加（Issue #2 の後半。これで Issue #2 は完了）
  - 2つの JSON レポートを比べて、カテゴリ状態の変化・件数の変化・チェック項目の変化（状態変化／新規／消滅）だけを表示する。OS アップデートやアプリ導入の前後の比較用
  - 終了コード: 変化なし=0／変化あり=1／ファイルが読めない・rootdiag の JSON でない=2
  - チェック項目は message をキーに突き合わせる単純比較のため、値を含むメッセージが変わると「消えた＋新しく出た」のペアとして出る
  - モックテストにシナリオF（--diff）を追加（同一比較=変化なし、clean→rooted=ブート系の変化を検出、読めないファイル=終了コード2）

## [1.1.0] - 2026-11-29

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

### Fixed

- 実機検証（Pixel 9 Pro XL、Android 17）で判明した AttestParse のタグ番号の誤りを修正：RootOfTrust のタグは AOSP スキーマの **[704]** が正しく、初版は [709]（attestationApplicationId）を誤認していたため実機の証明書で解析に失敗していた。テストベクタ側も同じ誤りを含んでいたため単体テストでは検出できなかった（ベクタに [705] osVersion と [709] の実在タグを追加し、読み飛ばしも検証するようにした）。あわせて、解析・取得に失敗した場合は例外の詳細（クラス名とメッセージ）を結果に表示するよう改善

### Notes

- Pixel 9 Pro XL（Android 17）での実機検証を実施済み：Key Attestation の取得・解析、vbmeta／verity プロパティの表示を確認。実機では getprop が green／locked を示す一方、証明書側の RootOfTrust は Unlocked を示し、プロパティとハードウェア証明の食い違いを本機能で確認できた。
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
