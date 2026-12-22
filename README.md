# rootdiag

**[English README →](README.en.md)**

Android端末の「root環境まわりで何が見えているか」を読み取り専用でチェックし、銀行アプリやWalletなどが止まるときの原因切り分けに使う診断ツールです。POSIXシェルスクリプト1枚（`rootdiag.sh`）で動き、Termux または adb shell から実行できます。

> **診断専用です。** rootdiag は端末の状態を「見るだけ」のツールです。検知の回避・隠蔽は一切しませんし、そのための手順も扱いません。銀行アプリ個別の回避方法も書いていません。目的は「どの種類のチェックで引っかかりやすいか」を切り分けることです。

## 使い方

端末に `rootdiag.sh` を置いて実行します。

```sh
# Termux / adb shell 共通
sh rootdiag.sh

# 結果をテキストファイルにも保存する
sh rootdiag.sh --save
sh rootdiag.sh --save result.txt

# 結果を JSON ファイルにも保存する（機械可読形式。Issue #2）
sh rootdiag.sh --json
sh rootdiag.sh --json result.json

# 2つの JSON レポートを比べて変化だけを表示する（Issue #2）
# OS アップデートやアプリ導入の前後で何が変わったかを確認する用。
# 終了コード: 変化なし=0 / 変化あり=1 / エラー=2
sh rootdiag.sh --diff old.json new.json
```

- root権限は不要です。rootが無い環境でも動き、権限や道具の都合で取れない項目は「未確認」と表示して続行します。
- 外部への通信は一切しません。

## チェック項目

各項目を「検出あり / なし / 未確認 / 情報」のいずれかで表示します。

| # | 項目 | 内容 |
|---|------|------|
| 1 | suバイナリ | 主要な配置場所（/system/xbin/su など）とPATH上の su の有無 |
| 2 | ルート管理アプリ・関連ツール | Magisk / KernelSU / APatch 系などの既知パッケージ、関連コマンド、/data/adb 配下などの痕跡、モジュール名からの Zygisk / LSPosed 系の検出（名前照合のみ） |
| 3 | 主要プロパティ | ro.boot.verifiedbootstate、ro.boot.vbmeta.device_state、ro.boot.flash.locked、ro.debuggable、ro.build.tags、ro.build.type、ro.secure、ro.build.fingerprint（情報表示）、ro.build.version.security_patch（情報表示） |
| 4 | SELinux | getenforce の結果（Enforcing / Permissive） |
| 5 | 開発者向け設定 | USBデバッグ（adb_enabled）、開発者オプション、無線デバッグ（adb_wifi_enabled）、OEMロック解除の許可状態（sys.oem_unlock_allowed）、充電中画面常時オン（stay_on_while_plugged_in）、ウィンドウアニメーションスケール（window_animation_scale）、画面遷移アニメーションスケール（transition_animation_scale）、アニメーター再生時間スケール（animator_duration_scale）、USB経由のインストール確認（verifier_verify_adb_installs）、デバッガ待機（wait_for_debugger）、アクティビティを保持しない（always_finish_activities）、デバッグアプリ（debug_app）、タップを表示（show_touches）、ポインタの位置（pointer_location）、GPUデバッグレイヤー（enable_gpu_debug_layers）、GPUデバッグアプリ（gpu_debug_app）、ビュー属性の検査（debug_view_attributes）、テザリングハードウェアアクセラレーション（tether_offload_disabled）、セカンダリディスプレイのシミュレーション（overlay_display_devices）、ANGLEデバッグパッケージ（angle_debug_package）、ANGLEを全アプリに使用（angle_gl_driver_all_angle）、ANGLE使用中ダイアログ（show_angle_in_use_dialog_box）、アクティビティのサイズ変更を強制（force_resizable_activities）、フリーフォームウィンドウサポート（enable_freeform_support）、外部ディスプレイでのデスクトップモード強制（force_desktop_mode_on_external_displays）、サイズ変更不可アプリのマルチウィンドウ表示（enable_non_resizable_multi_window）、バックグラウンドプロセスのANRダイアログ表示（anr_show_background）、モックロケーションの許可（mock_location）、提供元不明アプリのインストール許可（install_non_market_apps）、有効なユーザー補助サービス（enabled_accessibility_services）、有効な通知リスナー（enabled_notification_listeners）、既定の入力方法（default_input_method）、有効な入力方法（enabled_input_methods）、音声対話サービス（voice_interaction_service）、音声認識サービス（voice_recognition_service）、自動入力サービス（autofill_service）、選択中のスペルチェッカー（selected_spell_checker）、ユーザー補助の有効状態（accessibility_enabled）、タッチ探索の有効状態（touch_exploration_enabled）、画面拡大の有効状態（accessibility_display_magnification_enabled）、色反転の有効状態（accessibility_display_inversion_enabled）、高コントラスト文字の有効状態（high_text_contrast_enabled）、字幕表示の有効状態（accessibility_captioning_enabled）、色覚補正の有効状態（accessibility_display_daltonizer_enabled）、自動クリックの有効状態（accessibility_autoclick_enabled）、大きなポインターアイコンの有効状態（accessibility_large_pointer_icon）、ナビゲーションバー画面拡大の有効状態（accessibility_display_magnification_navbar_enabled）、画面拡大の常時オンの有効状態（accessibility_magnification_always_on_enabled）、画面拡大の入力追従の有効状態（accessibility_magnification_follow_typing_enabled）、画面拡大ジョイスティックの有効状態（accessibility_magnification_joystick_enabled）、フローティングメニューのフェードの有効状態（accessibility_floating_menu_fade_enabled）、ウィンドウ画面拡大プロンプト表示の有効状態（accessibility_show_window_magnification_prompt）、フローティングメニュー移行ツールチップ表示の有効状態（accessibility_floating_menu_migration_tooltip_prompt）、ロック画面でのユーザー補助ショートカットの有効状態（accessibility_shortcut_on_lock_screen）、ユーザー補助ショートカットダイアログの表示済み状態（accessibility_shortcut_dialog_shown）、ユーザー補助ショートカットダイアログのタイムアウト制限スキップ状態（skip_accessibility_shortcut_dialog_timeout_restriction）、高コントラストテキストの有効状態（high_text_contrast_enabled）、ユーザー補助ショートカットの対象サービス（accessibility_shortcut_target_service）、ユーザー補助ボタンの対象（accessibility_button_targets）、ウィンドウ画面拡大の斜めスクロール許可状態（accessibility_allow_diagonal_scrolling）、フォントスケーリングの変更済み状態（accessibility_font_scaling_has_been_changed）、物理キーボード接続時のIME表示状態（show_ime_with_hard_keyboard）、スタイラスボタンの有効状態（stylus_buttons_enabled）、スタイラス手書き入力の有効状態（stylus_handwriting_enabled）、ダブルタップで画面を起こす設定（double_tap_to_wake）、ウェイクジェスチャーの有効状態（wake_gesture_enabled）、ドーズ（Doze）の有効状態（doze_enabled）、スクリーンセーバーの有効状態（screensaver_enabled）、ドック接続時のスクリーンセーバー自動起動（screensaver_activate_on_dock）、スリープ時のスクリーンセーバー自動起動（screensaver_activate_on_sleep）、アシストジェスチャーの有効状態（assist_gesture_enabled）、片手モードの有効状態（one_handed_mode_enabled）、通知履歴の有効状態（notification_history_enabled）、バックアップの有効状態（backup_enabled）、スペルチェッカーの有効状態（spell_checker_enabled）、充電音の有効状態（charging_sounds_enabled）、充電バイブレーションの有効状態（charging_vibration_enabled）、アダプティブスリープの有効状態（adaptive_sleep）、電源メニューのバグレポート表示（bugreport_in_power_menu）、オンデバイス字幕の有効状態（odi_captions_enabled）、グローバルアクションパネルの有効状態（global_actions_panel_enabled）、緊急ジェスチャーの有効状態（emergency_gesture_enabled）、緊急ジェスチャー音の有効状態（emergency_gesture_sound_enabled）、カメラリフトトリガーの有効状態（camera_lift_trigger_enabled）、顔認証のロック画面での有効状態（face_unlock_keyguard_enabled）、ロック画面での通知表示（lock_screen_show_notifications）、ロック画面でのプライベート通知表示の許可（lock_screen_allow_private_notifications）、ロック画面でのQRコードスキャナー表示（lock_screen_show_qr_code_scanner）、ロック画面でのウォレット表示（lockscreen_show_wallet）、ロック画面でのサイレント通知表示（lock_screen_show_silent_notifications）、ロック画面での簡易ホームコントロールの認証なし使用（lockscreen_allow_trivial_controls）、ロック画面でのホームコントロール表示（lockscreen_show_controls）、常時表示（アンビエント表示）の有効状態（doze_always_on）、ハッシュジェスチャーの使用履歴（hush_gesture_used）、持ち上げ時のドーズ表示（doze_pulse_on_pick_up）、タップジェスチャーでのドーズ表示（doze_tap_gesture）、ダブルタップでのドーズ表示（doze_pulse_on_double_tap）、画面を起こすジェスチャーでのドーズ表示（doze_wake_screen_gesture）、ロック中の電源メニューコンテンツ表示（power_menu_locked_show_content）、ディスプレイカットアウトのエミュレーション（emulate_display_cutout）、通知チャンネル警告の表示（show_notification_channel_warnings）、強制ディスプレイサイズ（display_size_forced）、ディスプレイ拡大縮小の強制（display_scaling_force）、Wi-Fiスキャンを常に許可（wifi_scan_always_enabled）、BLEスキャンを常に許可（ble_scan_always_enabled）、シアターモード（theater_mode_on）、Wi-Fiディスプレイ（wifi_display_on）、ウィンドウ影のコンポジター描画（render_shadows_in_compositor）、RTLレイアウトの強制（debug.force_rtl）、サイレントモード（zen_mode）、バッテリーセーバー（low_power）、機内モード（airplane_mode_on）、データローミング（data_roaming）、日時の自動設定（auto_time）、タイムゾーンの自動設定（auto_time_zone）、Bluetooth（bluetooth_on）、Wi-Fi（wifi_on）、グローバルHTTPプロキシ（http_proxy）、キャプティブポータル検出（captive_portal_mode）、モバイルデータ（mobile_data）、ヘッドアップ通知（heads_up_notifications_enabled）、Wi-Fiディスプレイ認証モード（wifi_display_certification_on）、Wi-Fi接続時のMACランダム化（wifi_connected_mac_randomization_enabled）、ARTデバッグ可能アプリの検証（art_verifier_verify_debuggable）、初回クラッシュダイアログ（show_first_crash_dialog）、ウィンドウブラーの無効化（disable_window_blurs）、アプリエラーの報告送信（send_action_app_error）、エラーダイアログの非表示（hide_error_dialogs）、バック操作のプレビューアニメーション（enable_back_animation）、Wi-Fiスキャンのスロットリング（wifi_scan_throttle_enabled）、クラッシュダイアログの再起動オプション（show_restart_in_crash_dialog）、アダプティブ接続（adaptive_connectivity_enabled）、アシストGPS（assisted_gps_enabled）、衛星モード（satellite_mode_enabled）、ロック画面からのユーザー追加（add_users_when_locked）、ADBセッションの失効時切断（adb_disconnect_sessions_on_revoke）、ビュー属性の保存を許可されたアプリ（debug_view_attributes_application_package）、USBマスストレージ（usb_mass_storage_enabled）、テザリングのDUN APN必須（tether_dun_required）、Wi-Fiウェイクアップ（wifi_wakeup_enabled）、不良Wi-Fiの回避（network_avoid_bad_wifi）、オープンネットワークの通知（wifi_networks_available_notification_on）、キャプティブポータルのHTTPS検証（captive_portal_use_https）、キャプティブポータルのHTTP検証URL（captive_portal_http_url）、Wi-Fiスリープポリシー（wifi_sleep_policy）、キャプティブポータルのHTTPS検証URL（captive_portal_https_url）、ネットワークの推奨（network_recommendations_enabled）、キャプティブポータルのフォールバックURL（captive_portal_fallback_url）、Wi-FiのDHCPリトライ上限（wifi_max_dhcp_retry_count）、Wi-Fiの国コード（wifi_country_code）、Wi-Fiの周波数帯（wifi_frequency_band）、Wi-Fiウォッチドッグ（wifi_watchdog_on）、Wi-Fi不良ネットワークテスト（wifi_watchdog_poor_network_test_enabled）、ネットワークスコアのUI表示（network_scoring_ui_enabled）、テザリングの旧DHCPサーバー（tether_enable_legacy_dhcp_server）、MHL入力の自動切替（mhl_input_switching_enabled）、MHL接続時の充電（mhl_power_charge_enabled）、通話の自動リトライ（call_auto_retry）、緊急アフォーダンスの必要状態（emergency_affordance_needed）、機内モードで無効化する無線（airplane_mode_radios）、機内モードで再有効化できる無線（airplane_mode_toggleable_radios）、衛星モードで無効化する無線（satellite_mode_radios）、Bluetooth相互運用回避リスト（bluetooth_interoperability_list）、着信音のランピング（apply_ramping_ringer）、ネットワークウォッチリスト（network_watchlist_enabled）、ドック音（dock_sounds_enabled）、電源音（power_sounds_enabled）、ドック音（アクセシビリティ時）（dock_sounds_enabled_when_accessbility）、充電音（charging_sounds_enabled）、充電バイブレーション（charging_vibration_enabled）、ドック音声メディア出力（dock_audio_media_enabled）、ネットワーク統計（netstats_enabled）、ユーザーの切り替え（user_switcher_enabled）、ネットワーク統計サンプリング（netstats_sample_enabled）、ネットワーク統計の拡張（netstats_augment_enabled）、ネットワーク統計のサブタイプ統合（netstats_combine_subtype_enabled）、ネットワーク統計のポーリング間隔（netstats_poll_interval）、ネットワーク統計の時刻キャッシュ最大保持期間（netstats_time_cache_max_age）、ネットワーク統計のグローバルアラートバイト数（netstats_global_alert_bytes）、ネットワーク統計のデバイス別バケット期間（netstats_dev_bucket_duration）、ネットワーク統計のデバイス別永続化バイト数（netstats_dev_persist_bytes）、ネットワーク統計のUID別バケット期間（netstats_uid_bucket_duration）、ネットワーク統計のUID別永続化バイト数（netstats_uid_persist_bytes）、ネットワーク統計のUIDタグ別バケット期間（netstats_uid_tag_bucket_duration）、ネットワーク統計のUIDタグ別永続化バイト数（netstats_uid_tag_persist_bytes）、ネットワーク統計のデバイス別ローテーション期間（netstats_dev_rotate_age）、ネットワーク統計のデバイス別削除期間（netstats_dev_delete_age）、ネットワーク統計のUID別ローテーション期間（netstats_uid_rotate_age）、ネットワーク統計のUID別削除期間（netstats_uid_delete_age）、ネットワーク統計のUIDタグ別ローテーション期間（netstats_uid_tag_rotate_age）、ネットワーク統計のUIDタグ別削除期間（netstats_uid_tag_delete_age）、ネットワークポリシーのクォータ（netpolicy_quota_enabled）、ネットワークポリシーのクォータ無制限（netpolicy_quota_unlimited）、ネットワークポリシーのクォータ制限（netpolicy_quota_limited）、ネットワークポリシーのクォータジョブ比率（netpolicy_quota_frac_jobs）、ネットワークポリシーのクォータマルチパス比率（netpolicy_quota_frac_multipath）、ネットワークポリシーのオーバーライド（netpolicy_override_enabled）、キャプティブポータルの検出有効（captive_portal_detection_enabled）、キャプティブポータルのサーバー（captive_portal_server）、プライベートDNSのモード（private_dns_mode）、プライベートDNSのプロバイダー（private_dns_specifier）、DNSリゾルバの最小サンプル数（dns_resolver_min_samples）、DNSリゾルバの最大サンプル数（dns_resolver_max_samples）、DNSリゾルバのサンプル有効期間（dns_resolver_sample_validity_seconds）、DNSリゾルバの成功しきい値（dns_resolver_success_threshold_percent）、NTPサーバー（ntp_server）、NTPタイムアウト（ntp_timeout）、OTA自動更新の無効化（ota_disable_automatic_update）、16Kページサイズカーネル（enable_16k_pages）、ゲスト終了時のゲスト削除（remove_guest_on_exit）、デバイスのプロビジョニング（device_provisioned）、ソフトAPのタイムアウト（soft_ap_timeout_enabled）、UWB（uwb_enabled）、テザリング対応（tether_supported）、起動時のセルラー有効化（enable_cellular_on_boot）、タイムゾーンの明示設定（auto_time_zone_explicit）、モーションの削減（reduce_motion）、ディスク統計ログ（enable_diskstats_logging）、動的省電力（dynamic_power_savings_enabled）、Wi-Fiの常時要求（wifi_always_requested）、fstrimの強制間隔（fstrim_mandatory_interval）、Wi-Fiの拡張自動接続（wifi_enhanced_auto_join）、Wi-FiネットワークのRSSI表示（wifi_network_show_rssi）、アダプティブ充電（adaptive_charging_enabled）、高度な保護モード（advanced_protection_mode）、アプリスタンバイ（app_standby_enabled）、アダプティブバッテリー（adaptive_battery_management_enabled）、アプリの自動制限（app_auto_restriction_enabled）、小容量バッテリー向け強制アプリスタンバイ（forced_app_standby_for_small_battery_enabled）、小容量バッテリー向け不在時無線オフ（user_absent_radios_off_for_small_battery_enabled）、小容量バッテリー向け不在時タッチオフ（user_absent_touch_off_for_small_battery_enabled）、連絡先メタデータ同期（contact_metadata_sync_enabled）、デバイスオーナーのWi-Fi設定ロックダウン（wifi_device_owner_configs_lockdown）、SMS送信チェックの最大件数（sms_outgoing_check_max_count）、SMS送信チェックの間隔（sms_outgoing_check_interval_ms）、SMSショートコード確認（sms_short_code_confirmation）、SMSショートコード判定ルール（sms_short_code_rule）、デフォルトDNSサーバー（default_dns_server）、モバイルデータアクティビティタイムアウト（data_activity_timeout_mobile）、Wi-Fiデータアクティビティタイムアウト（data_activity_timeout_wifi）、PDPウォッチドッグのポーリング間隔（pdp_watchdog_poll_interval_ms）、PDPウォッチドッグの長時間ポーリング間隔（pdp_watchdog_long_poll_interval_ms）、PDPウォッチドッグのエラーポーリング間隔（pdp_watchdog_error_poll_interval_ms）、PDPウォッチドッグのトリガーパケット数（pdp_watchdog_trigger_packet_count）、PDPウォッチドッグのエラーポーリング回数（pdp_watchdog_error_poll_count）、PDPウォッチドッグの最大PDPリセット失敗回数（pdp_watchdog_max_pdp_reset_fail_count）、プリペイドデータサービスのURL（setup_prepaid_data_service_url）、プリペイド検出の対象URL（setup_prepaid_detection_target_url）、プリペイド検出のリダイレクト先ホスト（setup_prepaid_detection_redir_host）、TCPの初期受信ウィンドウ（tcp_default_init_rwnd）、キャプティブポータルのユーザーエージェント（captive_portal_user_agent）、グローバルHTTPプロキシのホスト（global_http_proxy_host）、グローバルHTTPプロキシのポート（global_http_proxy_port）、グローバルHTTPプロキシの除外リスト（global_http_proxy_exclusion_list）、グローバルプロキシのPAC URL（global_proxy_pac_url）、キャプティブポータルのその他のフォールバックURL（captive_portal_other_fallback_urls）、キャプティブポータルのフォールバックプローブ仕様（captive_portal_fallback_probe_specs）、プライベートDNSのデフォルトモード（private_dns_default_mode）、起動回数（boot_count）、端末名（device_name）、ネットワーク優先設定（network_preference）、テザリングDUN APN（tether_dun_apn）、Wi-Fi P2P端末名（wifi_p2p_device_name）、WebViewプロバイダ（webview_provider）、eUICCのプロビジョニング（euicc_provisioned）、バックグラウンドデータの既定制限（default_restrict_background_data）、非表示APIポリシー（hidden_api_policy）、非表示APIの免除リスト（hidden_api_blacklist_exemptions）、パッケージ検証のタイムアウト（verifier_timeout）、パッケージ検証の既定応答（verifier_default_response）、ストリーミング検証のタイムアウト（streaming_verifier_timeout）、パッケージ検証設定の表示（verifier_setting_visible）、WebViewのマルチプロセス描画（webview_multiprocess）、ADB接続の許可時間（adb_allowed_connection_time）、IMEのアニメーション表示（fancy_ime_animations）、HDRの変換タイプの強制（hdr_force_conversion_type）、互換モード（compatibility_mode）、緊急トーン（emergency_tone）、緊急ジェスチャーの電源ボタンクールダウン期間（emergency_gesture_power_button_cooldown_period_ms）、緊急ジェスチャーのタップ検出最小時間（emergency_gesture_tap_detection_min_time_ms）、システムサーバーの自動ヒープダンプ（enable_automatic_system_server_heap_dumps）、バッテリーセーバーの発動レベル（low_power_trigger_level）、BLEスキャンの低電力間隔（ble_scan_low_power_interval_ms）、BLEスキャンの低電力ウィンドウ（ble_scan_low_power_window_ms）、BLEスキャンのバランスウィンドウ（ble_scan_balanced_window_ms）、BLEスキャンの低遅延ウィンドウ（ble_scan_low_latency_window_ms）、BLEスキャンの低遅延間隔（ble_scan_low_latency_interval_ms）、BLEスキャンのバックグラウンドモード（ble_scan_background_mode）、P2P接続時のWi-Fiスキャン間隔（wifi_scan_interval_p2p_connected_ms）、一時ネットワークの圏外タイムアウト（wifi_ephemeral_out_of_range_timeout_ms）、Wi-Fiからモバイルへの遷移ウェークロックタイムアウト（wifi_mobile_data_transition_wakelock_timeout_ms）、データストールの非積極検出遅延（data_stall_alarm_non_aggressive_delay_in_ms）、データストールの積極検出遅延（data_stall_alarm_aggressive_delay_in_ms）、プロビジョニングAPNアラーム遅延（provisioning_apn_alarm_delay_in_ms）、Wi-Fiフレームワークスキャン間隔（wifi_framework_scan_interval_ms）、Wi-Fiアイドル時間（wifi_idle_ms）、Wi-Fiネットワーク利用可能通知の繰り返し遅延（wifi_networks_available_repeat_delay）、保持するオープンネットワーク数（wifi_num_open_networks_kept）、ネットワーク切替通知の1日上限（network_switch_notification_daily_limit）、ネットワーク切替通知の間隔制限（network_switch_notification_rate_limit_millis）、従量制ネットワークのマルチパス設定（network_metered_multipath_preference）、マルチパスの1日既定クォータ（network_default_daily_multipath_quota_bytes）、NITZ更新の差分しきい値（nitz_update_diff）、NITZ更新の間隔しきい値（nitz_update_spacing）、GPRS登録チェック間隔（gprs_register_check_period_ms）、WTF致命的扱い（wtf_is_fatal）、接続メトリクスバッファサイズ（connectivity_metrics_buffer_size）、接続サンプリング間隔（connectivity_sampling_interval_in_seconds）、位置情報のバックグラウンドスロットル間隔（location_background_throttle_interval_ms）、位置情報の近接アラートスロットル間隔（location_background_throttle_proximity_alert_interval_ms）、接続変更遅延（connectivity_change_delay）、PAC変更遅延（pac_change_delay）、Wi-Fiサスペンド最適化（wifi_suspend_optimizations_enabled）、ネットワーク推奨リクエストタイムアウト（network_recommendation_request_timeout_ms）、Wi-Fiバウンス遅延の上書き（wifi_bounce_delay_override_ms）、GNSS衛星ブロックリスト（gnss_satellite_blocklist）、Bluetooth無効化プロファイル（bluetooth_disabled_profiles）、ストレージベンチマーク間隔（storage_benchmark_interval）、ネットワークスコアラーアプリ（network_scorer_app）、推奨ネットワーク評価キャッシュ有効期限（recommended_network_evaluator_cache_expiry_ms）、カスタムバグレポートハンドラアプリ（custom_bugreport_handler_app）、カスタムバグレポートハンドラユーザー（custom_bugreport_handler_user）、デスクトップモード機能の上書き（override_desktop_mode_features）、WindowManager表示設定ファイルのパス（wm_display_settings_path）、モバイル回線でのダウンロード上限（download_manager_max_bytes_over_mobile）、モバイル回線でのダウンロード推奨上限（download_manager_recommended_max_bytes_over_mobile）、ネットワーク推奨パッケージ（network_recommendations_package）、GNSS HAL位置リクエスト期間（gnss_hal_location_request_duration_millis）、GNSS生測定のフルトラッキング（enable_gnss_raw_meas_full_tracking）、静止時の位置情報スロットル（location_enable_stationary_throttle）、DeviceConfig同期の無効化（device_config_sync_disabled）、キャッシュ済みアプリのフリーザー（cached_apps_freezer）、ADB増分インストールの既定（enable_adb_incremental_install_default）、連鎖バッテリー帰属（chained_battery_attribution_enabled）、アクティビティ開始ログ（activity_starts_logging_enabled）、フォアグラウンドサービス開始ログ（foreground_service_starts_logging_enabled）、蓋の動作（lid_behavior）、一時アプリのクッキー上限（ephemeral_cookie_max_size_bytes）、一時アプリ機能（enable_ephemeral_feature）、一時アプリのdexopt（instant_app_dexopt_enabled）、通知バブル（notification_bubbles）、Bluetoothデバイス種別（bluetooth_class_of_device）、Dropboxの保持期間（dropbox_age_seconds）、Dropboxの最大ファイル数（dropbox_max_files）、Dropboxのクォータ容量（dropbox_quota_kb）、Dropboxのクォータ割合（dropbox_quota_percent）、Dropboxの予約割合（dropbox_reserve_percent）、空き容量ログ間隔（sys_free_storage_log_interval）、空き容量変化の報告しきい値（disk_free_change_reporting_threshold）、ストレージ不足判定の割合（sys_storage_threshold_percentage）、ストレージ不足判定の上限バイト数（sys_storage_threshold_max_bytes）、ストレージ満杯判定のバイト数（sys_storage_full_threshold_bytes）、UID別CPU電力計測（sys_uidcpupower）、システムトレースデーモン（sys_traced）、ロック音（lock_sound）、ロック解除音（unlock_sound）、信頼音（trusted_sound）、ワイヤレス充電開始音（wireless_charging_started_sound）、充電開始音（charging_started_sound）、カードック音（car_dock_sound）、カードック解除音（car_undock_sound）、サイレントモード移行前の着信音レベル（zen_mode_ringer_level）、サイレントモード設定のETag（zen_mode_config_etag）、サイレントモードの継続時間（zen_duration）、ユーザーが優先するリフレッシュレート（user_preferred_refresh_rate）、スタイラスの使用履歴（stylus_ever_used）、自動入力のログレベル（autofill_logging_level）、自動入力のパーティション上限（autofill_max_partitions_size）、自動入力の表示データセット上限（autofill_max_visible_datasets）、自動入力の互換モード許可パッケージ（autofill_compat_mode_allowed_packages）、署名済み設定のバージョン（signed_config_version）、CDMAセルブロードキャストSMS（cdma_cell_broadcast_sms）、CDMA加入モード（subscription_mode）、CDMAローミングモード（roaming_settings）、MDC初期接続の最大リトライ回数（mdc_initial_max_retry）、ネットワークウォッチリストの最終レポート時刻（network_watchlist_last_report_time）、Wi-Fiスループットのバッジしきい値（wifi_badging_thresholds）、Wi-FiディスプレイのWPS設定（wifi_display_wps_config）、Wi-Fi移行の完了状態（wifi_migration_completed）、eSIMの既定SM-DP+サーバー（default_sm_dp_plus）、eUICC UIを表示する国コード一覧（euicc_supported_countries）、eUICC UIを表示しない国コード一覧（euicc_unsupported_countries）、キャリアアプリの許可リスト（carrier_app_whitelist）、マルチSIM音声通話の既定回線（multi_sim_voice_call）、マルチSIM SMSの既定回線（multi_sim_sms）、マルチSIMデータ通信の既定回線（multi_sim_data_call）、マルチSIM音声通話の確認表示（multi_sim_voice_prompt）、デスクドック音（desk_dock_sound）、デスクドック解除音（desk_undock_sound）、低バッテリー音（low_battery_sound）、低バッテリー音のタイムアウト（low_battery_sound_timeout）、バッテリーセーバーの端末固有定数（battery_saver_device_specific_constants）、バッテリーのヒント定数（battery_tip_constants）、動的省電力の無効化しきい値（dynamic_power_savings_disable_threshold）、低電力モードのリマインダー（low_power_mode_reminder_enabled）、低電力スティッキーの自動無効化レベル（low_power_sticky_auto_disable_level）、低電力スティッキーの自動無効化（low_power_sticky_auto_disable_enabled）、復号時のパスワード要求（require_password_to_decrypt）、セーフブートの禁止（safe_boot_disallowed）、ネットワークスコアリングのプロビジョニング状態（network_scoring_provisioned）、電源ボタン長押しの動作上書き（power_button_very_long_press）、メンテナンス中の低電力スタンバイ（low_power_standby_active_during_maintenance）、バッテリーセーバー定数（battery_saver_constants）、低電力モード起動レベルの上限（low_power_trigger_level_max）、低電力スタンバイ（low_power_standby_enabled）、低電力モードのスティッキー（low_power_sticky）、自動節電モード（automatic_power_save_mode）、着信音モード（mode_ringer）、セキュアFRPモード（secure_frp_mode）、クラッシュダイアログのミュートオプション表示（show_mute_in_crash_dialog）、非表示ランチャーアイコンアプリの表示（show_hidden_icon_apps_enabled）、位置情報バックグラウンドスロットルの許可リスト（location_background_throttle_package_whitelist）、位置情報設定を無視できる許可リスト（location_ignore_settings_package_whitelist）、VR用BLASTアダプターの使用（use_blast_adapter_vr）、TARE開発者オプションの表示（show_tare_developer_options）、温度警告の表示（show_temperature_warning）、USB温度アラームの表示（show_usb_temperature_alarm）、ピークリフレッシュレート（peak_refresh_rate）、最小リフレッシュレート（min_refresh_rate）、FPS低減係数（fps_divisor）、ディスプレイパネル低電力モード（display_panel_lpm）、BLEスキャンのバランス間隔（ble_scan_balanced_interval_ms）、Wi-Fi supplicantのスキャン間隔（wifi_supplicant_scan_interval_ms）、優先ネットワークモード（preferred_network_mode）、プロセス表示（show_processes）、不良ネットワーク時のデータ回復（data_stall_recovery_on_bad_network）、証明書ピニング更新コンテンツURL（cert_pin_content_url）、証明書ピニング更新メタデータURL（cert_pin_metadata_url）、タイムゾーン情報更新コンテンツURL（tzinfo_content_url）、タイムゾーン情報更新メタデータURL（tzinfo_metadata_url）、SELinux更新コンテンツURL（selinux_content_url）、SELinux更新メタデータURL（selinux_metadata_url）、SMS短縮コード更新コンテンツURL（sms_short_codes_content_url）、SMS短縮コード更新メタデータURL（sms_short_codes_metadata_url）、APNデータベース更新コンテンツURL（apn_db_content_url）、APNデータベース更新メタデータURL（apn_db_metadata_url）、言語識別更新コンテンツURL（lang_id_content_url）、言語識別更新メタデータURL（lang_id_metadata_url）、Intent Firewall更新コンテンツURL（intent_firewall_content_url）、Intent Firewall更新メタデータURL（intent_firewall_metadata_url）、スマート選択更新コンテンツURL（smart_selection_content_url）、スマート選択更新メタデータURL（smart_selection_metadata_url）、会話アクション更新コンテンツURL（conversation_actions_content_url）、会話アクション更新メタデータURL（conversation_actions_metadata_url）、SELinux強制状態（selinux_status）、ユーザーが無効化したHDRフォーマット（user_disabled_hdr_formats）、ウィンドウポリシー制御（policy_control）、ユーザーが無効化したHDRフォーマットの許可（are_user_disabled_hdr_formats_allowed）、ブロックされたスライス（blocked_slices）、HDR変換モード（hdr_conversion_mode）、ユーザーが優先する解像度の高さ（user_preferred_resolution_height）、ユーザーが優先する解像度の幅（user_preferred_resolution_width）、エンコードサラウンド出力（encoded_surround_output）、エンコードサラウンド出力の有効フォーマット（encoded_surround_output_enabled_formats）、安全音量の状態（audio_safe_volume_state）、安全聴取の現在CSD値（audio_safe_csd_current_value）、安全聴取の次回CSD警告（audio_safe_csd_next_warning）、安全聴取のCSD線量記録（audio_safe_csd_dose_records）、位置情報アクセス確認の間隔（location_access_check_interval_millis）、位置情報アクセス確認の遅延（location_access_check_delay_millis）、設定のPSD API使用（settings_use_psd_api）、設定の外部プロバイダAPI使用（settings_use_external_provider_api）、異常検出設定（anomaly_config）、異常検出設定のバージョン（anomaly_config_version）、アクティビティマネージャ定数（activity_manager_constants）、アプリ操作定数（app_ops_constants）、電源管理定数（power_manager_constants）、ショートカット管理定数（shortcut_manager_constants）、テキスト分類定数（text_classifier_constants）、バッテリー統計定数（battery_stats_constants）、同期管理定数（sync_manager_constants）、フォアグラウンドブロードキャスト定数（bcast_fg_constants）、バックグラウンドブロードキャスト定数（bcast_bg_constants）、オフロードブロードキャスト定数（bcast_offload_constants）、TAREアラーム管理定数（tare_alarm_manager_constants）、TAREジョブスケジューラ定数（tare_job_scheduler_constants）、アプリバインディング定数（app_binding_constants）、異常検出定数（anomaly_detection_constants）、常時表示定数（always_on_display_constants）、デバイスポリシー定数（device_policy_constants）、デバイスプロビジョニング時のモバイルデータ（device_provisioning_mobile_data）、クイック設定のメディア表示（qs_media_controls）、アプリ整合性検証のタイムアウト（app_integrity_verification_timeout）、ルールプロバイダの整合性検証（verify_integrity_for_rule_provider）、完全接続への遷移後の接続イベント消費時間（inet_condition_debounce_up_delay）、部分接続への遷移後の接続イベント消費時間（inet_condition_debounce_down_delay）、インストール場所の選択（set_install_location）、デフォルトのインストール場所（default_install_location）、モバイルデータを常にオン（mobile_data_always_on）、Wi-Fiの詳細ログ（wifi_verbose_logging_enabled）、外部ストレージへの書き込みを強制許可（force_allow_on_external）、GPUデバッグレイヤーアプリ（gpu_debug_layer_app）、電源メニューのバグレポート（bugreport_in_power_menu）、GPUデバッグレイヤー（gpu_debug_layers）、GLES用GPUデバッグレイヤー（gpu_debug_layers_gles）、更新可能グラフィックスドライバーの全アプリ設定（updatable_driver_all_apps）、更新可能ドライバーの本番オプトインアプリ（updatable_driver_production_opt_in_apps）、グラフィックスドライバー選択対象アプリ（angle_gl_driver_selection_pkgs）、更新可能ドライバーの本番オプトアウトアプリ（updatable_driver_production_opt_out_apps）、グラフィックスドライバー選択値（angle_gl_driver_selection_values）、更新可能ドライバーのプレリリースオプトインアプリ（updatable_driver_prerelease_opt_in_apps）、更新可能ドライバーの本番拒否リスト（updatable_driver_production_denylist）、更新可能ドライバーの本番許可リスト（updatable_driver_production_allowlist）、更新可能ドライバーのSPHALライブラリ（updatable_driver_sphal_libraries）、ANGLE EGL機能リスト（angle_egl_features）、更新可能ドライバーのバージョン別本番拒否リスト（updatable_driver_production_denylists）の有効・無効・変更状態 |
| 6 | busybox / システム改変 | busybox の有無（情報表示）、/system の rw マウントや overlay マウントの有無 |
| 7 | Play Integrity / SafetyNet | 端末側では確定できないため、常に「未確認（サーバー側判定）」と表示します |
| 8 | Google サービスと DRM | Google Play 開発者サービス等の有無（情報表示。本物GMSかmicroGかは区別できません）。Widevine レベル (L1/L3) はシェルからは判定できないため「未確認」と明示します |
| 9 | カスタムROMの痕跡（シェル版） | `ro.lineage.version` / `ro.mod.version` / `ro.cm.version` と `org.lineageos.*` / `com.cyanogenmod.*` パッケージ名を確認（見えている名前・値の照合のみ） |

最後に、カテゴリ別（suバイナリ系 / ルート管理アプリ系 / ブート状態系 / ビルド属性系 / SELinux系 / システム改変系 / 開発者向け設定系 / カスタムROM系 / Play Integrity系）の切り分けサマリを日本語で表示します。カスタムROMの痕跡チェックはシェル版のみです。APK版は従来どおり7カテゴリです。
| 10 | 動的インストルメンテーション（シェル版のみ） | 主要な配置場所の Frida server/agent ファイル、`frida` / `frida-ps` / `objection` コマンド、見えるプロセス名、TCP 27042 番のリスナー |

最後に、カテゴリ別（suバイナリ系 / ルート管理アプリ系 / ブート状態系 / ビルド属性系 / SELinux系 / システム改変系 / 開発者向け設定系 / 動的インストルメンテーション系 / Play Integrity系）の切り分けサマリを日本語で表示します。

動的インストルメンテーションの確認は見える痕跡に限られ、すべての配置場所やプロセスを網羅するものではありません。TCP 27042 番のリスナーは Frida とは限りません。確認できない情報があり、痕跡も見つからない場合はカテゴリを「未確認」とします。

## 出力の読み方

- **検出あり**: その方式で探すチェックでは「見えている」状態です。アプリが止まる原因の候補になります。
- **なし**: その項目については純正に近い状態でした。
- **未確認**: 権限不足・コマンド不在などで判定できませんでした。「問題なし」ではありません。
- **情報**: 判定ではなく値の表示です（fingerprint など）。

注意: アプリごとの判定ロジックは非公開です。このツールの結果は切り分けの目安であり、「このアプリが動く/動かない」を保証するものではありません。特に Play Integrity / SafetyNet はサーバー側判定のため、ローカルの項目がすべて「なし」でも弾かれることがあります。

## APK版（Androidアプリ）

シェル版と似たチェックを、通常のAndroidアプリとして実行できる版も用意しています（`app/` 配下）。動的インストルメンテーションのチェックはシェル版のみです。

- パッケージ名: `com.dgtlchika.rootdiag` / バージョン: 1.0.0（versionCode 1）
- 対象: Android 8.0（API 26）以上
- 画面: 「診断を実行」ボタン → 結果リスト＋切り分けサマリ（日本語）。結果テキストの共有（他アプリへ送信）と保存（アプリ専用フォルダにテキスト保存）ができます。
- パーミッションは一切要求しません。外部通信もしません（オフライン動作）。
- APK版は通常のアプリ権限で確認できる範囲だけが対象で、/data/adb 配下などアプリからは辿れない場所は「未確認」と表示します。シェル版（特に adb shell）とは確認できる範囲が異なる場合があります。
- APK版のみ、Widevine セキュリティレベル (L1/L3) を MediaDrm で取得して表示します（シェル版では判定できないため「未確認」表示になる項目）。GMS 系パッケージの有無の表示はシェル版と共通です。
- 成果物: `app/rootdiag.apk`（署名済み release ビルド）。

![APK版の実行画面（Pixel 9 Pro XL、Android 17）](docs/screenshot-apk.png)

*APK版の実行画面（Pixel 9 Pro XL、Android 17）*

### ビルド方法

依存ゼロの素のアプリのため、Android Gradle Plugin は使わず、SDKのコマンドラインツールで直接ビルドします。

```sh
# 前提: JDK 17 と Android SDK（platform android-34 / build-tools 34.0.0）
#       署名用キーストア（リポジトリ外の安全な場所に保管）
cd app
./build.sh
```

`build.sh` は aapt2 → javac → d8 → zipalign → apksigner の順に実行し、署名検証まで行います。ツールチェーンやキーストアの場所は環境変数（`JAVA_HOME` / `ANDROID_HOME` / `KEYSTORE` / `KEYSTORE_PASS_FILE`）で上書きできます。

## 制限・正直な注意書き

- **シェル版の実機検証は未実施です。** シェル版の開発はモック環境でのテスト（`tests/run_tests.sh`）までで、実際のAndroid端末での動作確認はまだ行っていません。端末やROMによっては表示が想定と異なる可能性があります。（APK版は実機検証済み。下記参照）
- **APK版は Pixel 9 Pro XL（Android 17）で実機検証済みです（2026-11-23）。** 検出2件（suバイナリとMagiskの痕跡）は検証端末のroot状態と整合し、未確認4件はアプリ権限の範囲によるものでした。署名とパッケージ情報の検証（apksigner / aapt）も確認済みです。
- Termux環境では、アプリの権限の都合で「未確認」になる項目が増えます（例: /data/adb 配下は権限不足で確認できないことがあります）。
- Termux の `tsu` など、環境によっては正規の su ラッパーが「suバイナリ」として検出されることがあります。

## テスト

```sh
sh tests/run_tests.sh
```

モックコマンド（getprop / pm / settings / getenforce）で「純正寄り」「root化」「コマンド不在」「--save」「カスタムROMの痕跡」などのシナリオを回し、分岐を確認します。
モックを使い、純正寄り・root化・コマンド不在・保存／JSON／差分・Google サービス・動的インストルメンテーションの各シナリオを確認します。

## ロードマップ

- [v1.1: Key Attestation result display (APK)](https://github.com/dgtlchika/rootdiag/issues/1) — APK版に Key Attestation の結果表示を追加。あわせて、リリース形式を JA/EN 2フレーバー（日本語版・英語版のAPKを単一コードベースからビルド）に移行
- [v1.2: JSON report output and run-to-run diff](https://github.com/dgtlchika/rootdiag/issues/2) — レポートのJSON出力と、実行間の差分表示
- [v1.3: Additional checks (Widevine level, GMS presence, Zygisk/LSPosed traces)](https://github.com/dgtlchika/rootdiag/issues/3) — チェック項目の拡充（Widevineレベル、GMSの有無、Zygisk/LSPosedの痕跡）

## English summary

**rootdiag** is a read-only diagnostic shell script for Android (Termux or adb shell). It checks common root-environment indicators — su binaries, root-manager packages (Magisk / KernelSU / APatch), verified-boot and build properties, SELinux mode, developer settings, busybox, and /system mount state — and prints a categorized summary in Japanese showing which kinds of checks your device is most likely to trip. It is a **diagnostics-only** tool: it performs no detection evasion or hiding of any kind. Play Integrity / SafetyNet verdicts are server-side and are honestly reported as "unverifiable from the device". Note: the APK build has been verified on a real device (Pixel 9 Pro XL, Android 17, 2026-11-23); the shell version has so far been validated via the bundled mock test suite only.

## License

MIT License. See [LICENSE](LICENSE).

---

## 実測ベースライン

同一端末（Pixel 9 Pro XL / Android 17）で状態だけを変えて計測した記録:

- [Verified Boot の3状態](docs/baseline-verified-boot.md) — 純正・lock / 純正・unlock / props偽装ありの比較
- [root化とモジュールの積み増し（Stage C–K）](docs/baseline-root-stages.md) — Magisk root化直後からモジュールを1つずつ追加した9段階の計測

## 関連リンク

このツールは「デジタル地下室」が公開しているOSSの一つです。root化まわりの解説や、作った過程・関連ツールは以下にまとめています。

- note（デジタル地下室・記事目次）: https://note.com/sumaho_lab/n/n96ded41773ed
- BOOTH（デジタル地下室）: https://digital-basement.booth.pm/
- X: https://x.com/dgtl_chika
