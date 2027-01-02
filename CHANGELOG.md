# Changelog

このプロジェクトの主な変更を記録します。
形式は [Keep a Changelog](https://keepachangelog.com/ja/1.1.0/) に準拠します。

## [Unreleased]

- セクション3（主要プロパティ）に1項目を追加：adbウォッチドッグの有効化プロパティ (persist.adb.watchdog) のチェック。キー名と意味は AOSP platform/packages/modules/adb の daemon/adb_watchdog.cpp（android-16.0.0_r3、実ファイル取得）で確認：33行目で kAdbWatchdogProperty = "persist.adb.watchdog" が定義され、41行目のコメントに「プロパティで有効化され、接続中のクライアントが無い時にウォッチドッグが動く」とあり、72〜73行目の UpdateWatchdog() が GetBoolProperty でこのプロパティを読み、有効時はクライアント不在でブートローダーへの再起動アラームを張る。前回の persist.adb.tls_server.enable と同じく adbd 側の永続有効化プロパティを見る項目として採用した。チェック対象としては既存カバーなしを grep 0件で確認（rootdiag.sh／READMEの表／テスト／モック）。分類は値 "1"=検出あり／それ以外（未設定・"0"）=なし。`getprop` で読み取る。モック＋シナリオAAEで検証。

- セクション3（主要プロパティ）に1項目を追加：Wi-Fi経由adbのTLSサーバー有効化プロパティ (persist.adb.tls_server.enable) のチェック。キー名と意味は AOSP platform/packages/modules/adb の daemon/adb_wifi.cpp（実ファイル取得）で確認：147行目で kWifiEnabledProp = "persist.adb.tls_server.enable" が定義され、152〜168行目の start_wifi_enabled_observer がこのプロパティが "1" になるのを待って enable_wifi_debugging() を呼び、"0" で disable_wifi_debugging() を呼ぶ（152行目のコメントに API 37 以前はこのプロパティで ADB Wi-Fi TLS サーバーを制御する旨あり）。前回の service.adb.tls.port（実際に待ち受けている時だけ立つポート表示）と対になる、有効化の設定そのものを見る項目として採用した。チェック対象としては既存カバーなしを grep 0件で確認（rootdiag.sh／READMEの表／テスト／モック）。分類は値 "1"=検出あり／それ以外（未設定・"0"）=なし。`getprop` で読み取る。モック＋シナリオAADで検証。

- セクション3（主要プロパティ）に1項目を追加：Wi-Fi経由adbのTLS待ち受けポート (service.adb.tls.port) のチェック。キー名と意味は AOSP platform/packages/modules/adb の daemon/adb_wifi.cpp（android-16.0.0_r3、実ファイル取得）で確認：147行目で Wi-Fiデバッグの切り替えプロパティ kWifiEnabledProp = "persist.adb.tls_server.enable" が定義され、176〜179行目の adbd_send_tls_server_port が TLS サーバーのポートを service.adb.tls.port へ書き込み、enable_wifi_debugging が TlsServer の起動成功後にこれを呼ぶため、このプロパティは Wi-Fi 経由の adb TLS サーバーが実際に待ち受けている時だけ立つ。既存の service.adb.tcp.port（平文TCP）とは別に、暗号化された無線adbの待ち受けを直接見る項目として採用した。チェック対象としては既存カバーなしを grep 0件で確認（rootdiag.sh／READMEの表／テスト／モック）。分類は service.adb.tcp.port と同じ：未設定=なし／正のポート番号=検出あり／それ以外=情報表示。`getprop` で読み取る。モック＋シナリオAACで検証。

- セクション3（主要プロパティ）に1項目を追加：実際に適用されているUSB状態 (sys.usb.state) の adb 含有チェック。キー名と意味は AOSP platform/frameworks/base の services/usb/java/com/android/server/usb/UsbDeviceManager.java（android-16.0.0_r3、実ファイル取得）で確認：sys.usb.state は1883行目で USB_STATE_PROPERTY として定義され、1880〜1882行目のコメントに「現在のUSBの実際の状態を保持する非永続プロパティ」とあり、1907／1913行目で設定済み機能が実際に適用されているかの判定に読まれ、waitForState は2015行目で「状態遷移は sys.usb.state が新しい設定にセットされた時に完了する」と読む。前回AAAの sys.usb.config（要求された設定）とは別に、実際に効いている状態を直接見る項目として採用した。チェック対象としては既存カバーなしを grep 0件で確認（rootdiag.sh／READMEの表／テスト／モック）。値はカンマ区切りのUSB機能リストで、adb トークンを含む=検出あり／含まない=なし。`getprop` で読み取る。モック＋シナリオAABで検証。

- セクション3（主要プロパティ）に2項目を追加：永続的なUSB設定 (persist.sys.usb.config) と現在のUSB設定 (sys.usb.config) の adb 含有チェック。キー名と意味は AOSP platform/frameworks/base の services/usb/java/com/android/server/usb/UsbDeviceManager.java（android-16.0.0_r3、実ファイル取得）で確認：persist.sys.usb.config は660行目で USB_PERSISTENT_CONFIG_PROPERTY として定義され、656〜659行目のコメントに「adbが有効かどうかを保持する永続プロパティ」とあり、setAdbEnabled は有効化時に846行目で値 "adb" を、無効化時に848行目で空文字を書き込む。sys.usb.config は1878行目で USB_CONFIG_PROPERTY として定義され、1875〜1877行目のコメントに「現在のUSB設定を保持する非永続プロパティ」とあり、1904行目で現在の機能として読み取られ、2030行目で setUsbConfig が書き込む。いずれも値はカンマ区切りのUSB機能リストで、チェック対象としては既存カバーなしを grep 0件で確認（rootdiag.sh／READMEの表／テスト／モック）。adb トークンを含む=検出あり／含まない=なしでチェックとして成立するため採用した。`getprop` で読み取る。モック＋シナリオAAAで検証。

- セクション3（主要プロパティ）に2項目を追加：adbのroot権限保持要求 (service.adb.root) とカスタム待ち受けアドレス (service.adb.listen_addrs)。キー名と意味は AOSP platform/packages/modules/adb の daemon/main.cpp（android-16.0.0_r3、実ファイル取得）で確認：service.adb.root は84行目で読み取られ値が1の時にデバッグ可能ビルドで権限を落とさず保持し、0は明示的に権限を落とす。service.adb.listen_addrs は273行目で読み取られ、空でなければ302行目でカンマ分割したアドレス群で待ち受け、空の場合だけ service.adb.tcp.port／persist.adb.tcp.port の経路へ進む。チェック対象としては既存カバーなしを grep 0件で確認（rootdiag.sh／READMEの表／テスト／モック）。service.adb.root は未設定または0=なし／1=検出あり／それ以外=情報表示、service.adb.listen_addrs は未設定=なし／非空=検出ありでチェックとして成立するため採用した。`getprop` で読み取る。モック＋シナリオZZで検証。

- セクション3（主要プロパティ）に1項目を追加：永続的なTCP経由のadb待ち受けポート (persist.adb.tcp.port)。キー名と意味は AOSP platform/packages/modules/adb の daemon/main.cpp（android-16.0.0_r3、android.googlesource.com から実ファイル取得）で確認：service.adb.tcp.port が空の場合に persist.adb.tcp.port へフォールバックして読み取られ、パースしたポートが正の値の時だけ TCP と VSOCK で待ち受ける。persist. 接頭辞のとおり再起動後も残るため、service.adb.tcp.port が未設定でもこの値だけで再起動後のTCP adb待ち受けが有効になりうる。チェック対象としては既存カバーなしを grep 0件で確認（rootdiag.sh／READMEの表／テスト／モック。CHANGELOG内のフォールバック説明文への言及のみ既存）。未設定=なし／正のポート番号=検出あり／それ以外=情報表示でチェックとして成立するため採用した。`getprop` で読み取る。モック＋シナリオYYで検証。

- セクション3（主要プロパティ）に2項目を追加：adb認証の有効化 (ro.adb.secure) とTCP経由のadb待ち受けポート (service.adb.tcp.port)。Settings の String 定数系が実質枯渇したため、別系列として getprop で読めるシステムプロパティを棚卸しして採用した。キー名はいずれも AOSP platform/packages/modules/adb の daemon/main.cpp（android-16.0.0_r3、android.googlesource.com から実ファイル取得）で確認：ro.adb.secure は231行目で GetBoolProperty により読み取られ、adb認証を要求するかの判定に使われる（230行目のコメントに userdebug/eng またはアンロック済み端末では認証なしを許可する旨）。service.adb.tcp.port は275行目で GetProperty により読み取られ（空なら277行目で persist.adb.tcp.port へフォールバック）、289行目のコメント「service.adb.tcp.port プロパティで指定された TCP と VSOCK ポートで待ち受ける」のとおり、正のポート番号の時だけ TCP 待ち受けが有効になる。既存カバーなしを grep 0件で確認（rootdiag.sh／README／CHANGELOG／テスト／モック）。ro.adb.secure は 1=なし／0=検出あり、service.adb.tcp.port は未設定=なし／正のポート番号=検出あり／それ以外=情報表示でチェックとして成立するため採用した。`getprop` で読み取る。モック＋シナリオYXで検証。

- セクション5（開発者向け設定）に1項目を追加：ウェアラブルのサンライトブースト (com.android.server.display.HBM_SETTING_KEY、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、13187〜13188行目、所属クラス Secure は7132行目開始）で実ファイル確認。@hideのみ・非Deprecatedで、Javadoc に「ウェアラブル端末のサンライトブースト（高輝度モード）の切り替え。有効な値は '0'（無効）または '1'（有効）」と明記されている。再評価の経緯：YNセッションの棚卸しでは本定数を「値定数／proprietary等」に分類して見送っていたが、EM_VALUE（YRで再評価して採用）と同型であり、追加で裏取りしたところ SettingsProvider 側（frameworks/base packages/SettingsProvider の SecureSettings バックアップ対象一覧と SecureSettingsValidators の BOOLEAN_VALIDATOR 登録。gh code search で 2027-01-02 に確認）がこの文字列自体を Secure の設定キーとして扱っているため実キーとして採用した。対照的に ACCESSIBILITY_SHORTCUT_TARGET_MAGNIFICATION_CONTROLLER は別設定の値リストへ入る「値」であるため引き続き対象外。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。値の有無パターン（未設定／値が保存されている）でチェックとして成立するため採用した。`settings get secure` で読み取る。モック＋シナリオYWで検証。

- セクション5（開発者向け設定）に3項目を追加：ウェアラブルのステムボタン3の種別 (STEM_3_TYPE、Settings.Global.Wearable)、ウェアラブルのステムボタン3のデータ (STEM_3_DATA、Settings.Global.Wearable)、ウェアラブルのステムボタン3のデフォルトデータ (STEM_3_DEFAULT_DATA、Settings.Global.Wearable)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、20470行目／20473行目／20476行目、所属クラス Global は13726行目開始・内包クラス Wearable は20265行目開始、直前に「// Stem button settings.」のコメント）で実ファイル確認。いずれも @hideのみ（@Readable）・非Deprecated・@removedなしの実キーで、STEM_1_*（YS／YU）／STEM_2_*（YT／YU）と同系列で、これで STEM 系9件は全てカバー完了。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。値の有無パターン（未設定／値が保存されている）でチェックとして成立するため採用した。`settings get global` で読み取る（Wearable 系の既存先例 clockwork_*／STEM_1_*／STEM_2_* と同じ経路）。モック＋シナリオYVで検証。

- セクション5（開発者向け設定）に2項目を追加：ウェアラブルのステムボタン1のデフォルトデータ (STEM_1_DEFAULT_DATA、Settings.Global.Wearable) とウェアラブルのステムボタン2のデフォルトデータ (STEM_2_DEFAULT_DATA、Settings.Global.Wearable)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、20458行目／20467行目、所属クラス Global は13726行目開始・内包クラス Wearable は20265行目開始、直前に「// Stem button settings.」のコメント）で実ファイル確認。いずれも @hideのみ（@Readable）・非Deprecated・@removedなしの実キーで、STEM_1_*（YS）／STEM_2_*（YT）と同系列。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。値の有無パターン（未設定／値が保存されている）でチェックとして成立するため採用した。`settings get global` で読み取る（Wearable 系の既存先例 clockwork_*／STEM_1_*／STEM_2_* と同じ経路）。モック＋シナリオYUで検証。残りの STEM 系未カバーは STEM_3_TYPE／STEM_3_DATA／STEM_3_DEFAULT_DATA の3件。

- セクション5（開発者向け設定）に2項目を追加：ウェアラブルのステムボタン2の種別 (STEM_2_TYPE、Settings.Global.Wearable) とウェアラブルのステムボタン2のデータ (STEM_2_DATA、Settings.Global.Wearable)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、20461行目／20464行目、所属クラス Global は13726行目開始・内包クラス Wearable は20265行目開始、直前に「// Stem button settings.」のコメント）で実ファイル確認。いずれも @hideのみ（@Readable）・非Deprecated・@removedなしの実キーで、STEM_1_*（YSで採用）と同系列。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。値の種別は STEM_1 と同じく @IntDef の整数コード（-1=不明／0=アプリ起動／1=連絡先起動、同ファイル20480〜20484行目の STEM_TYPE_* 定数）。値の有無パターン（未設定／値が保存されている）でチェックとして成立するため採用した。`settings get global` で読み取る（Wearable 系の既存先例 clockwork_*／STEM_1_* と同じ経路）。モック＋シナリオYTで検証。残りの STEM 系未カバーは STEM_1_DEFAULT_DATA／STEM_2_DEFAULT_DATA／STEM_3_TYPE／STEM_3_DATA／STEM_3_DEFAULT_DATA の5件。

- セクション5（開発者向け設定）に2項目を追加：ウェアラブルのステムボタン1の種別 (STEM_1_TYPE、Settings.Global.Wearable) とウェアラブルのステムボタン1のデータ (STEM_1_DATA、Settings.Global.Wearable)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、20452行目／20455行目、所属クラス Global は13726行目開始・内包クラス Wearable は20265行目開始、直前に「// Stem button settings.」のコメント）で実ファイル確認。いずれも @hideのみ・非Deprecated・@removedなしの実キー。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。なお過去の棚卸しでは STEM 系をサブパラメータに分類していたが、APPOP_HISTORY_*（「APPOP_HISTORY_PARAMETERS のパラメータ」と明記）と違い親設定への従属を示す記述がなく、各キーが独立に読み取れる実キーのため、EM_VALUE の再評価（YR）の先例に倣い実キーとして採用した。Global／System の String 定数を機械抽出して残候補を精査した結果、残りは Deprecated・@removed・接頭辞定数・値定数（SIP_ALWAYS 等）・サブパラメータ（APPOP_HISTORY_*）のみで、実キー候補は本2件が最後だった。値の有無パターン（未設定／値が保存されている）でチェックとして成立するため採用した。`settings get global` で読み取る（Wearable 系の既存先例 clockwork_* と同じ経路）。モック＋シナリオYSで検証。

- セクション5（開発者向け設定）に1項目を追加：EM値 (em_value、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、9690〜9691行目、所属クラス Secure は7132行目開始）で実ファイル確認。@hideのみ・非Deprecatedで、Javadoc に「Setting that holds EM_VALUE (proprietary)」（プロプライエタリなEM値を保持する設定）と明記されている。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。値の有無パターン（未設定／値が保存されている）でチェックとして成立するため採用した。`settings get secure` で読み取る。モック＋シナリオYRで検証。

- セクション5（開発者向け設定）に2項目を追加：画面左下コーナーのアクション (action_corner_bottom_left_action、Settings.Secure) と画面右下コーナーのアクション (action_corner_bottom_right_action、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、13371〜13372行目／13378〜13379行目、所属クラス Secure は7132行目開始）で実ファイル確認。いずれも @hideのみ・非Deprecated・@removedなしの実キーで、Javadoc に「ディスプレイの左下／右下コーナーに設定された Action Corner 種別」と明記されている。値は @IntDef ActionCornerActionType の整数コード（0=NONE／1=HOME／2=OVERVIEW／3=NOTIFICATIONS／4=QUICK_SETTINGS）であり、値の有無パターン（未設定／整数コードが保存されている）でチェックとして成立するため採用した。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。これで ACTION_CORNER_*_ACTION 4件（top_left／top_right／bottom_left／bottom_right）を全て採用し、この系列の残りはなくなった。`settings get secure` で読み取る。モック＋シナリオYQで検証。

- セクション5（開発者向け設定）に2項目を追加：画面左上コーナーのアクション (action_corner_top_left_action、Settings.Secure) と画面右上コーナーのアクション (action_corner_top_right_action、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、13357〜13358行目／13364〜13365行目、所属クラス Secure は7132行目開始）で実ファイル確認。いずれも @hideのみ・非Deprecated・@removedなしの実キーで、Javadoc に「ディスプレイの左上／右上コーナーに設定された Action Corner 種別」と明記されている。前回記録の「値がアクション文字列」という前提は誤りで、実際の値は @IntDef ActionCornerActionType の整数コード（13328〜13336行目：0=NONE／1=HOME／2=OVERVIEW／3=NOTIFICATIONS／4=QUICK_SETTINGS）であり、値の有無パターン（未設定／整数コードが保存されている）でチェックとして成立するため採用した。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。これで ACTION_CORNER_*_ACTION 4件のうち2件を採用し、残りは左下 (action_corner_bottom_left_action) と右下 (action_corner_bottom_right_action) の2件となった。`settings get secure` で読み取る。モック＋シナリオYPで検証。

- セクション5（開発者向け設定）に2項目を追加：AppFunctionエージェント許可リストの有効化 (app_function_agent_allowlist_enabled、Settings.Secure) とWiMAXネットワーク利用可能通知 (wimax_networks_available_notification_on、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、8857行目／15379行目、所属クラス Secure は7132行目開始・Global は13726行目開始）で実ファイル確認。いずれも @hideのみ・非Deprecated・@removedなしの実キーで、前者は Javadoc に「AppFunction agent の allowlist を有効にするかどうか（0=Off／1=Enabled が既定）」、後者は「利用可能なネットワークをユーザーへ通知するかどうか」の系譜のキーと明記されている。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。これで前回棚卸しの残りの実キー候補6件のうち2件を採用し、残りは ACTION_CORNER_*_ACTION 4件（値定数 ACTION_CORNER_ACTION_* と対になるコーナー別アクションキー）のみとなった。値の有無パターン（未設定／値が保存されている）で実装し、前者は `settings get secure`、後者は `settings get global` で読み取る。モック＋シナリオYOで検証。

- セクション5（開発者向け設定）に2項目を追加：グランサブルハブのワイヤレス充電時のみ開始 (glanceable_hub_restrict_to_writeless_charging、Settings.Secure) とスクリーンセーバーのワイヤレス充電時のみ開始 (screensaver_restrict_to_writeless_charging、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、10891行目／10966行目、所属クラス Secure は7132行目開始）で実ファイル確認。いずれも @hideのみ・非Deprecated・@removedなしの実キーで、Javadoc に「ワイヤレス充電中のみ開始するかどうか」と明記されている。値文字列の "writeless" は AOSP 側の綴りそのままで、修正すると実キーと一致しなくなるため原文どおり採用した。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック）。System／Global／Secure（Wearable含む）の String 定数1,317件を多行宣言も含めて機械抽出すると未使用は42件で、内訳は Deprecated 10件・@removed 1件・接頭辞専用5件（kernel_logs_for_ 等）・サブパラメータ11件（STEM_1〜3系9件＋APPOP_HISTORY_* 2件）・Extra系3件（AMBIENT_CONTEXT_*_EXTRA_KEY、EXTRA_AUTOMATIC_POWER_SAVE_MODE）・値定数／proprietary等4件（RADIO_WIMAX、EM_VALUE、HBM_SETTING_KEY、ACCESSIBILITY_SHORTCUT_TARGET_MAGNIFICATION_CONTROLLER）・今回採用2件・残りの実キー候補6件（APP_FUNCTION_AGENT_ALLOWLIST_ENABLED、ACTION_CORNER_*_ACTION 4件、WIMAX_NETWORKS_AVAILABLE_NOTIFICATION_ON）。値の有無パターン（未設定／値が保存されている）で実装し、`settings get secure` で読み取る。モック＋シナリオYNで検証。

- セクション5（開発者向け設定）に2項目を追加：ウェアラブルの位置情報タイムゾーン検出の有効設定 (clockwork_location_time_zone_detection_enabled、Settings.Global.Wearable) とGTalkサービス状態の表示 (SHOW_GTALK_SERVICE_STATUS、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、20381行目／5907行目）で実ファイル確認し、所属クラスはクラス開始行（Wearable 20265行目、System 4219行目）で確認。前者は @hideのみ・非Deprecatedで、Javadoc に位置情報タイムゾーン検出のユーザー有効設定（int、0=無効・1=有効）と明記された実キーで、Wearable の既存キー（gesture_hint_period_days 等）と同じく `settings get global` で読み取る。後者は @Readableのみ・非Deprecated・@removedなしの実キーで、定数名そのものがキー名（値も同名文字列）であり、`settings get system` で読み取る。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック。前者は完全一致0件、後者も完全一致0件）。System／Global（Wearable含む）の未使用キーを多行宣言も含めて機械抽出し、接頭辞専用（dropbox: 等）・値定数（RADIO_WIMAX、SIP_ADDRESS_ONLY 等）・Deprecated・@removed・サブパラメータ（APPOP_HISTORY_* 等）・既存キーと実質重複（screenshot_enabled は assist_screenshot_enabled でカバー済み）を除外して選定した。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYMで検証。

- セクション5（開発者向け設定）に2項目を追加：ネイティブBinder統計 (native_binder_stats、Settings.Global) とジェスチャーヒントの表示間隔日数 (gesture_hint_period_days、Settings.Global.Wearable)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、19925行目／21303行目）で実ファイル確認し、所属クラスはクラス開始行（Global 13726行目、Wearable 20265行目）で確認。いずれも @hideのみ・非Deprecated・@Readable注釈なし。前者は Javadoc に Native binder stats settings（カンマ区切りのキー・値リスト）と明記された実キーで、YI実施時の残候補から選定。後者は Javadoc にジェスチャーヒントのセッション間隔（日数、0=常時表示・-1=表示しない）と明記された実キーで、Wearable の既存キー（gesture_primary_action_user_preference 等）と同じく `settings get global` で読み取る。既存カバーなしを grep 0件で確認（rootdiag.sh／README／テスト／モック。CHANGELOG の YI 項目に候補として言及のみ）。System／Secure／Global（Wearable・Config 含む）の未使用キーは多行宣言も含めて機械抽出し、接頭辞専用・値定数・Deprecated・@removed・サブパラメータ・Bookmarks 等の別テーブル列名を除外して選定した。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYLで検証。

- セクション5（開発者向け設定）に2項目を追加：外部ストレージ読み取り強制のデフォルト値 (read_external_storage_enforced_default、Settings.Global) とグローバルアクションダイアログの消去タイムアウト (global_actions_timeout_ms、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、16339〜16340行目／20258〜20259行目）で実ファイル確認し、所属クラスはクラス開始行（Global 13726行目）で確認。前者は @hide＋@Readable・非Deprecated、後者は @hideのみ・非Deprecated・@Readable注釈なしで、Javadoc に Global Actions Dialog の消去タイムアウト（OLED焼き付き回避）と明記された実キー。既存カバーなしを grep 0件で確認。Global キーは `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYKで検証。

- セクション5（開発者向け設定）に2項目を追加：無線バグ検出のRILウェイクロックタイムアウト回数しきい値 (radio_bug_wakelock_timeout_count_threshold、Settings.Global) と無線バグ検出のRILシステムエラー回数しきい値 (radio_bug_system_error_count_threshold、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、16506〜16507行目／16516〜16517行目）で実ファイル確認し、所属クラスはクラス開始行（Global 13726行目）で確認。いずれも @hide＋@Readable・非Deprecatedで、Javadoc に count threshold と明記された実キー。既存カバーなしを grep 0件で確認（既存の enable_radio_bug_detection は別キー）。Global キーは `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYJで検証。

- セクション5（開発者向け設定）に2項目を追加：CVダイナミックモードの有効化 (cv_dynamic_enabled、Settings.System) とCVの推奨強度 (cv_preferred_intensity、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、6604〜6605行目／6613行目）で実ファイル確認し、所属クラスはクラス開始行（System 4219行目、次のクラス Secure は7132行目開始）で確認。いずれも @hide のみ・非Deprecated（@Readable 注釈なし）。ダイナミックモードは boolean（0/1）、推奨強度は integer（0〜10）で値の意味が Javadoc に明記された実キー。既存カバーなしを grep 0件で確認（既存の cv_enabled は別キー）。System キーは `settings get system` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYIで検証。なお System／Global 範囲（Wearable 除く）の未使用キーは多行宣言も含めて機械抽出し、接頭辞専用・値定数・Deprecated・@removed・サブパラメータを除外して選定した（残候補は radio_bug 系しきい値・native_binder_stats 等わずか）。

- セクション5（開発者向け設定）に2項目を追加：ジェスチャー入力振動の強さ (gesture_input_vibration_intensity、Settings.System) と電源ボタン長押し動作の復元済みフラグ (power_button_long_press_restored、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、5575〜5576行目／18821〜18822行目）で実ファイル確認し、所属クラスはクラス開始行（System 4219行目、次のクラス Secure は7132行目開始／Global 13726行目開始）で確認。いずれも @hide のみ・非Deprecated（@Readable 注釈なし）。ジェスチャー入力振動は値の意味（0=オフ、1=弱、2=中、3=強）が Javadoc に明記され、復元済みフラグは int（0/1）で電源ボタン長押し動作の設定が復元済みかを示す実キー。既存カバーなしを grep 0件で確認。System キーは `settings get system`、Global キーは `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYHで検証。なお Secure の未使用キーは前回で実質枯渇したため、今回は System／Global 範囲（Wearable 除く）を機械抽出し、接頭辞専用・値定数・Deprecated・@removed を除外して選定した。

- セクション5（開発者向け設定）に1項目を追加：3ボタン式ナビゲーションバーのボタン順序 (nav_bar_order、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、12690行目）で実ファイル確認し、所属クラスはクラス開始行（Secure 7132行目、次のクラス Global は13726行目開始）で確認。@hide・非Deprecated（@Readable 注釈なし）。既存カバーなしを grep 0件で確認。Secure キーの先例どおり `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYGで検証。なお同クラス範囲の未使用キーは機械抽出で残り2件のみ（本キーと、接頭辞専用の suggested.completed_category. で実キーとして不適なもの）だった。

- セクション5（開発者向け設定）に2項目を追加：パックテーマ機能の有効化 (pack_theme_feature_enabled、Settings.Secure) とおすすめテーマ機能の有効化 (suggested_theme_feature_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、8831〜8832行目／8844〜8845行目）で実ファイル確認し、所属クラスはクラス開始行（Secure 7132行目、次のクラス Global は13726行目開始）で確認。いずれも @hide・非Deprecated（@Readable 注釈なし）。既存カバーなしを grep 0件で確認。Secure キーの先例どおり `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYFで検証。

- セクション5（開発者向け設定）に2項目を追加：テキストカーソルの点滅間隔 (accessibility_text_cursor_blink_interval_ms、Settings.Secure) とデフォルトディスプレイのトポロジへの含有 (include_default_display_in_topology、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、9682〜9683行目／10393〜10394行目）で実ファイル確認し、所属クラスはクラス開始行（Secure 7132行目、次のクラス Global は13726行目開始）で確認。いずれも @hide・非Deprecated（@Readable 注釈なし）。既存カバーなしを grep 0件で確認。Secure キーの先例どおり `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYEで検証。

- セクション5（開発者向け設定）に2項目を追加：低照度時の表示動作 (low_light_display_behavior、Settings.Secure) と低照度時の表示動作の有効化 (low_light_display_behavior_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、10942〜10943行目／10950〜10951行目）で実ファイル確認し、所属クラスはクラス開始行（Secure 7132行目、次のクラス Global は13726行目開始）で確認。いずれも @hide・非Deprecated（@Readable 注釈なし）。既存カバーなしを grep 0件で確認。Secure キーの先例どおり `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYDで検証。

- セクション5（開発者向け設定）に1項目を追加：マウスキーの主キー使用 (accessibility_mouse_keys_use_primary_keys、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、13154〜13155行目）で実ファイル確認し、所属クラスはクラス開始行（Secure 7132行目、次のクラス Global は13726行目開始）で確認。@hide・非Deprecated（@Readable 注釈なし）。既存カバーなしを grep 0件で確認。Secure キーの先例どおり `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYCで検証。

- セクション5（開発者向け設定）に2項目を追加：HDR輝度の有効化 (hdr_brightness_enabled、Settings.Secure) とHDR輝度のブーストレベル (hdr_brightness_boost_level、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、9697〜9698行目／9706〜9707行目）で実ファイル確認し、所属クラスはクラス開始行（Secure 7132行目、次のクラス Global は13726行目開始）で確認。いずれも @hide・非Deprecated（@Readable 注釈なし）。既存カバーなしを grep 0件で確認。Secure キーの先例どおり `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYBで検証。

- セクション5（開発者向け設定）に2項目を追加：マウスキーの加速 (accessibility_mouse_keys_acceleration、Settings.Secure) とマウスキーの最大速度 (accessibility_mouse_keys_max_speed、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、13138〜13139行目／13146〜13147行目）で実ファイル確認し、所属クラスはクラス開始行（Secure 7132行目）で確認。いずれも @hide・非Deprecated（@Readable 注釈なし）。既存カバーなしを grep 0件で確認（既存の accessibility_mouse_keys_enabled は別キー）。Secure キーの先例どおり `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオYAで検証。

- セクション5（開発者向け設定）に2項目を追加：拡大鏡のキーボードフォーカス追従 (accessibility_magnification_follow_keyboard_enabled、Settings.Secure) とナビゲーションバーとキーボードの拡大表示 (accessibility_magnification_magnify_nav_and_ime、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r3、12940〜12941行目／12964〜12965行目）で実ファイル確認し、所属クラスはクラス開始行（Secure 7132行目）で確認。いずれも @hide・非Deprecated（@Readable 注釈なし）。この2キーは android-16.0.0_r1 には存在せず r3 で追加されたもの。既存カバーなしを grep 0件で確認。Secure キーの先例どおり `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXZで検証。

- セクション5（開発者向け設定）に2項目を追加：電話切替リクエストの発生元 (phone_switching_request_source、Settings.Global) とWearのシステムステータストレイ構成 (wear_system_status_tray_configuration、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、20748〜20749行目／20914〜20915行目）で実ファイル確認し、所属クラスはクラス開始行（Global 13340行目、入れ子クラス Wearable 19837行目）で確認。いずれも Global の入れ子クラス Wearable 側で、@hide・非Deprecated（@Readable 注釈なし＝XX と同先例の扱い）。既存カバーなしを grep 0件で確認。Wearable キーの先例どおり `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXYで検証。

- セクション5（開発者向け設定）に2項目を追加：プライマリジェスチャー入力アクションのユーザー設定 (gesture_primary_action_user_preference、Settings.Global) と却下ジェスチャー入力アクションのユーザー設定 (gesture_dismiss_action_user_preference、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、20849〜20850行目／20858〜20859行目）で実ファイル確認し、所属クラスはクラス開始行（Global 13340行目、入れ子クラス Wearable 19837行目）で確認。いずれも Global の入れ子クラス Wearable 側で、@hide・非Deprecated（@Readable 注釈なし＝XU の managed_provisioning_defer_provisioning_to_role_holder と同先例の扱い）。既存カバーなしを grep 0件で確認。Wearable キーの先例どおり `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXXで検証。

- セクション5（開発者向け設定）に2項目を追加：Wi-Fi要件チェックのバイパス期限 (alt_bypass_wifi_requirement_time_millis、Settings.Global) と電源ボタン二度押しジェスチャーの動作 (double_tap_power_button_gesture、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、19982〜19983行目／11295〜11296行目）で実ファイル確認し、所属クラスはクラス開始行（Global 13340行目、入れ子クラス Wearable 19837行目／Secure 7011行目）で確認。前者は Global の入れ子クラス Wearable 側、後者は Secure 側。いずれも @hide・@Readable・非Deprecated。既存カバーなしを grep 0件で確認（double_tap_power_button_gesture は既存の double_tap_power_button_gesture_enabled とは別キーで、末尾スペース付きの完全一致で確認）。前者は `settings get global`（Wearable キーの先例と同じ）、後者は `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXWで検証。

- セクション5（開発者向け設定）に2項目を追加：ペアリング済みデバイスからの位置情報取得 (obtain_paired_device_location、Settings.Global) とコンパニオンスマホのPlayストア利用可否 (phone_play_store_availability、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、19876〜19877行目／19884〜19885行目）で実ファイル確認し、所属クラスはクラス開始行（Global 13340行目、入れ子クラス Wearable 19837行目）で確認。いずれも Global の入れ子クラス Wearable 側・@hide・@Readable・非Deprecated。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る（Wearable キーの先例と同じ）。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXVで検証。

- セクション5（開発者向け設定）に2項目を追加：アクセシビリティ有効化のグローバルジェスチャー (enable_accessibility_global_gesture_enabled、Settings.Global) と管理対象プロビジョニングのロールホルダーへの委譲 (managed_provisioning_defer_provisioning_to_role_holder、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、13397〜13398行目／19798〜19799行目）で実ファイル確認し、所属クラスはクラス開始行（Global 13340行目）で確認。前者は @hide・@Readable・非Deprecated、後者は @hide・非Deprecated（r1 では @Readable 注釈なし。XS の cv_enabled と同じ扱い）。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXUで検証。

- セクション5（開発者向け設定）に2項目を追加：省電力モードの提案パラメータ (low_power_mode_suggestion_params、Settings.Global) と通知ブロックヘルパーの表示比上限 (blocking_helper_dismiss_to_view_ratio、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、17309〜17310行目／19280〜19281行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXTで検証。

- セクション5（開発者向け設定）に2項目を追加：CVの有効化 (cv_enabled、Settings.System) とTime Onlyモードの定数 (time_only_mode_constants、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、6491〜6492行目／16756〜16757行目）で実ファイル確認し、いずれも @hide・非Deprecated（後者は @Readable も付与）、所属クラスはクラス開始行（System 4143行目／Global 13340行目）で確認。既存カバーなしを grep 0件で確認。前者は `settings get system`、後者は `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXSで検証。

- セクション5（開発者向け設定）に2項目を追加：強化通話ブロックのデバッグ有効化 (debug.enable_enhanced_calling、Settings.System) とPeople Spaceの会話タイプ (people_space_conversation_type、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、5944〜5945行目／19709〜19710行目）で実ファイル確認し、いずれも @hide・非Deprecated（前者は @Readable も付与）、所属クラスはクラス開始行（System 4143行目／Global 13340行目）で確認。既存カバーなしを grep 0件で確認。前者は `settings get system`、後者は `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXRで検証。

- セクション5（開発者向け設定）に2項目を追加：入力ゲインインデックス設定 (input_gain_index_settings、Settings.System) とリバース充電の自動有効化 (settings_key_reverse_charging_auto_turn_on、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、5573行目／13709〜13710行目）で実ファイル確認し、いずれも @hide・非Deprecated（前者は @Readable も付与）、所属クラスはクラス開始行（System 4143行目／Global 13340行目）で確認。既存カバーなしを grep 0件で確認。前者は `settings get system`、後者は `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXQで検証。

- セクション5（開発者向け設定）に2項目を追加：マウスポインターの加速 (mouse_pointer_acceleration_enabled、Settings.System) とシステムサーバーのウォッチドッグタイムアウト (system_server_watchdog_timeout_ms、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、6376〜6377行目／19790〜19791行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（System 4143行目／Global 13340行目）で確認。既存カバーなしを grep 0件で確認。前者は `settings get system`、後者は `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXPで検証。

- セクション5（開発者向け設定）に2項目を追加：バッテリー充電状態の強制レベル (battery_charging_state_enforce_level、Settings.Global) とテキスト分類アクションモデルのパラメータ (text_classifier_action_model_params、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、19642〜19643行目／19651〜19652行目）で実ファイル確認し、いずれも @hide・非Deprecated（後者は @Readable も付与）、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXOで検証。

- セクション5（開発者向け設定）に2項目を追加：アプリ操作履歴のパラメータ (appop_history_parameters、Settings.Global) と権限の自動取り消しパラメータ (auto_revoke_parameters、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、19593〜19594行目／19611〜19612行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXNで検証。

- セクション5（開発者向け設定）に2項目を追加：着信モード連動でアラームをミュートするユーザー選択 (mute_alarm_stream_with_ringer_mode_user_preference、Settings.Global) とジェスチャー復帰後の電源ボタン抑制遅延 (power_button_suppression_delay_after_gesture_wake、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、15509〜15510行目／19665〜19666行目）で実ファイル確認し、前者は @hide・非Deprecated、後者は @hide・@Readable・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXMで検証。

- セクション5（開発者向け設定）に2項目を追加：アプリと通知の画面共有保護の無効化 (disable_screen_share_protections_for_apps_and_notifications、Settings.Global) と信頼できないリスナーへのOTP通知の秘匿 (redact_otp_notifications_from_untrusted_listeners、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、19163〜19164行目／19830〜19831行目）で実ファイル確認し、前者は @hide・@Readable・非Deprecated、後者は @hide・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXLで検証。

- セクション5（開発者向け設定）に2項目を追加：デスクトップ体験機能の上書き (override_desktop_experience_features、Settings.Global) と外部ディスプレイ接続時の表示シェードポリシー (shade_display_awareness、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、14004〜14005行目／14055〜14056行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXKで検証。

- セクション5（開発者向け設定）に2項目を追加：接続済みアプリの許可パッケージ一覧 (connected_apps_allowed_packages、Settings.Global) と接続済みアプリの拒否パッケージ一覧 (connected_apps_disallowed_packages、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、17729〜17730行目／17740〜17741行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXJで検証。

- セクション5（開発者向け設定）に2項目を追加：補聴デバイスのローカル通知データ (hearing_device_local_notification、Settings.Global) と緊急ジェスチャーUIの固定表示の最大時間 (emergency_gesture_sticky_ui_max_duration_millis、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、18563〜18564行目／16943〜16944行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXIで検証。

- セクション5（開発者向け設定）に2項目を追加：補聴デバイスのローカル環境音量 (hearing_device_local_ambient_volume、Settings.Global) とバックアップエージェントのタイムアウトパラメータ (backup_agent_timeout_parameters、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、18545〜18546行目／19462〜19463行目）で実ファイル確認し、いずれも @hide・非Deprecated（後者は @Readable も付与）、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXHで検証。

- セクション5（開発者向け設定）に2項目を追加：非デバッグ可能ビルドの強制フラグ (force_non_debuggable_final_build_for_compat、Settings.Global) とキャリアアプリ導入通知の非表示時間 (install_carrier_app_notification_sleep_millis、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、18345〜18346行目／19354〜19355行目）で実ファイル確認し、いずれも @hide・非Deprecated（後者は @SystemApi・@Readable も付与）、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXGで検証。

- セクション5（開発者向け設定）に2項目を追加：未使用の静的共有ライブラリのキャッシュ最小期間 (unused_static_shared_lib_min_cache_period、Settings.Global) とストレージ設定キャッシュの更新しきい値 (storage_settings_clobber_threshold、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、18090〜18091行目／18220〜18221行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXFで検証。

- セクション5（開発者向け設定）に2項目を追加：アンインストール済みインスタントアプリのキャッシュ最小期間 (uninstalled_instant_app_min_cache_period、Settings.Global) とアンインストール済みインスタントアプリのキャッシュ最大期間 (uninstalled_instant_app_max_cache_period、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、18070〜18071行目／18080〜18081行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXEで検証。

- セクション5（開発者向け設定）に2項目を追加：インストール済みインスタントアプリのキャッシュ最小期間 (installed_instant_app_min_cache_period、Settings.Global) とインストール済みインスタントアプリのキャッシュ最大期間 (installed_instant_app_max_cache_period、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、18050〜18051行目／18060〜18061行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXDで検証。

- セクション5（開発者向け設定）に2項目を追加：キャッシュ用ストレージ予約割合 (sys_storage_cache_percentage、Settings.Global) と同期の最大再試行遅延 (sync_max_retry_delay_in_seconds、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、15732〜15733行目／15742〜15743行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXCで検証。

- セクション5（開発者向け設定）に2項目を追加：電源ボタン長押し動作の上書き (power_button_long_press、Settings.Global) と PSSプロファイリングの強制有効化 (force_enable_pss_profiling、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、18426〜18427行目／16205〜16206行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認（power_button_long_press は末尾の引用符まで含めた完全一致で確認し、既存の power_button_long_press_duration_ms／power_button_very_long_press／power_button_triple_press とは別キー）。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXBで検証。

- セクション5（開発者向け設定）に2項目を追加：音声トリガー検出サービスの操作タイムアウト (sound_trigger_detection_service_op_timeout、Settings.Global) と 1日あたりの音声トリガー検出サービス操作上限 (max_sound_trigger_detection_service_ops_per_day、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、18364〜18365行目／18374〜18375行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、所属クラスはクラス開始行（Global 13340行目）で確認。既存カバーなしを grep 0件で確認（複数行対応の抽出で Global 未カバーキー70件を確認し、値定数・Extra系・Deprecated・接頭辞断片・入れ子クラス分を除いて選定）。いずれも `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオXAで検証。

- セクション5（開発者向け設定）に2項目を追加：キーボードジェスチャーのユーザー補助対象 (accessibility_key_gesture_targets、Settings.Secure) と 互換UI教育の表示状態 (compat_ui_education_showing、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、8880〜8881行目／13043〜13044行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認（複数行対応の抽出で Secure 未カバーキー9件を確認し、値定数・Extra系・Deprecated・proprietary を除いて選定）。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWZで検証。

- セクション5（開発者向け設定）に2項目を追加：Wi-Fi接続時のOTP通知の秘匿 (redact_otp_on_wifi、Settings.Secure) と OTP通知秘匿のロック時間 (otp_redaction_lock_time、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、13178〜13179行目／13186〜13187行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認（複数行対応の抽出で Secure 未カバーキー9件から選定）。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWYで検証。

- セクション5（開発者向け設定）に2項目を追加：生体認証必須要件の充足状態 (mandatory_biometrics_requirements_satisfied、Settings.Secure) と 適応型認証の制限ロック無効化 (disable_adaptive_auth_limit_lock、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、11567〜11568行目／13130〜13131行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認（複数行対応の抽出で Secure 未カバーキー14件から選定）。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWXで検証。

- セクション5（開発者向け設定）に2項目を追加：グランサブルハブの開始タイミング (when_to_start_glanceable_hub、Settings.Secure) と ヒンジ角度リッドイベント (hinge_angle_lidevent_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、10675〜10676行目／13076〜13077行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認（複数行対応の抽出で Secure 未カバーキー16件から選定）。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWWで検証。

- セクション5（開発者向け設定）に2項目を追加：スクリーンセーバーの姿勢時起動 (screensaver_activate_on_postured、Settings.Secure) と 電源ボタン二度押しジェスチャー (double_tap_power_button_gesture_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、10599〜10600行目／11285〜11286行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認（複数行対応の抽出で Secure 未カバーキー16件から選定）。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWVで検証。

- セクション5（開発者向け設定）に2項目を追加：常時表示の壁紙 (doze_always_on_wallpaper_enabled、Settings.Secure) と ロック画面通知の最小化 (lock_screen_notification_minimalism、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、10315〜10316行目／11102〜11103行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認（定義が2行に分かれるため複数行対応の抽出で Secure 未カバーキーを選定）。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWUで検証。

- セクション5（開発者向け設定）に2項目を追加：検索のコンテンツフィルタ (search_content_filters_enabled、Settings.Secure) と 高コントラスト文字の矩形プロンプト状態 (accessibility_hct_rect_prompt_status、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、8686〜8687行目／9056〜9057行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認（Secure 未カバーキーの機械抽出で残26件から選定）。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWTで検証。

- セクション5（開発者向け設定）に2項目を追加：画面拡大のカーソル追従モード (accessibility_magnification_cursor_following_mode、Settings.Secure) と ブラウザのコンテンツフィルタ (browser_content_filters_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、12599〜12600行目／8672〜8673行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認（Secure 未カバーキーの機械抽出で残22件から選定）。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWSで検証。

- セクション5（開発者向け設定）に2項目を追加：アダプティブ接続のWi-Fiスコアラー (adaptive_connectivity_wifi_enabled、Settings.Secure) と アダプティブ接続のモバイルネットワーク (adaptive_connectivity_mobile_network_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、12837〜12838行目／12845〜12846行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWRで検証。

- セクション5（開発者向け設定）に2項目を追加：自動クリックの微小なカーソル移動の無視 (accessibility_autoclick_ignore_minor_cursor_movement、Settings.Secure) と 自動クリックの左クリックへの復帰 (accessibility_autoclick_revert_to_left_click、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、9381行目／9403行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWQで検証。

- セクション5（開発者向け設定）に2項目を追加：アプリでの指紋認証 (fingerptint_app_enabled、Settings.Secure) と アプリでの顔認証 (face_app_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、11541行目／11555行目）で実ファイル確認し、いずれも @hide・@Readable、所属クラスはクラス開始行（Secure 7011行目）で確認。fingerptint_app_enabled は AOSP 側の値の綴り（fingerptint）をそのまま使用。既存カバーなしを grep 0件で確認。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWPで検証。

- セクション5（開発者向け設定）に2項目を追加：キーロック画面での指紋認証 (fingerprint_keyguard_enabled、Settings.Secure) と キーロック画面での顔認証 (face_keyguard_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、11534行目／11548行目）で実ファイル確認し、いずれも @hide・@Readable、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWOで検証。

- セクション5（開発者向け設定）に2項目を追加：自動クリックのカーソル領域サイズ (accessibility_autoclick_cursor_area_size、Settings.Secure) と 自動クリックパネルの位置 (accessibility_autoclick_panel_position、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、9370〜9371行目／9392〜9393行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWNで検証。

- セクション5（開発者向け設定）に2項目を追加：画面オフ時の指紋ロック解除 (screen_off_udfps_enabled、Settings.Secure) と タイムゾーン変更通知 (time_zone_notifications、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、11472行目／13617行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（Secure 7011行目／Global 13340行目）で確認。既存カバーなしを grep 0件で確認。前者は `settings get secure`、後者は `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWMで検証。

- セクション5（開発者向け設定）に2項目を追加：優先地域 (preferred_region、Settings.System) と 内蔵ディスプレイのミラーリング (mirror_built_in_display、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、6464行目／10186行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（System 4143行目／Secure 7011行目）で確認。既存カバーなしを grep 0件で確認。前者は `settings get system`、後者は `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWLで検証。

- セクション5（開発者向け設定）に2項目を追加：タッチパッドの3本指タップカスタマイズ (touchpad_three_finger_tap_customization、Settings.System) と タッチパッドの加速 (touchpad_acceleration_enabled、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、6309〜6310行目／6337〜6338行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（System 4143行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get system` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWKで検証。

- セクション5（開発者向け設定）に2項目を追加：タッチパッド入力の可視化 (touchpad_visualizer、Settings.System) と タッチパッドのシステムジェスチャー (touchpad_system_gestures、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、6055行目／6327行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（System 4143行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get system` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWJで検証。

- セクション5（開発者向け設定）に2項目を追加：マウスのスクロール加速 (mouse_scrolling_acceleration、Settings.System) と マウスのスクロール速度 (mouse_scrolling_speed、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、6367行目／6390行目）で実ファイル確認し、いずれも @hide、所属クラスはクラス開始行（System 4143行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get system` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWIで検証。

- セクション5（開発者向け設定）に2項目を追加：マウスの主ボタン入れ替え (mouse_swap_primary_button、Settings.System) と ポインターの輪郭スタイル (pointer_stroke_style、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、6356〜6357行目／6408行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（System 4143行目）で確認。既存カバーなしを grep 0件で確認。いずれも `settings get system` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWHで検証。

- セクション5（開発者向け設定）に2項目を追加：ダブルタップでスリープ (double_tap_to_sleep、Settings.Secure) と マウスの垂直スクロール反転 (mouse_reverse_vertical_scrolling、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、11225行目／6346〜6347行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 7011行目／System 4143行目）で確認。既存カバーなしを grep 0件で確認。Secure キーは `settings get secure`、System キーは `settings get system` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWGで検証。

- セクション5（開発者向け設定）に2項目を追加：物理キーボードのキーリピート (key_repeat_enabled、Settings.Secure) と デュアルシェード (dual_shade、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、9440行目／11128行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 7011行目）で確認。既存カバーなしを grep 0件で確認。Secure キーのため `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWFで検証。

- セクション5（開発者向け設定）に2項目を追加：生体認証の必須化 (mandatory_biometrics、Settings.Secure) と 高度な保護のUSBデータ保護 (aapm_usb_data_protection、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-16.0.0_r1、11561行目／13331行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 7011行目）で確認。android-15.0.0_r1 の Settings.java には存在しない Android 16 の新規キーで、既存カバーなしを grep 0件で確認。Secure キーのため `settings get secure` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWEで検証。

- セクション5（開発者向け設定）に2項目を追加：マルチSIMスロット有効化のタイムアウト (enable_multi_slot_timeout_millis、Settings.Global) と データストール回復の有効アクション一覧 (dsrm_enabled_actions、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、17567〜17568行目／13630行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Global 12732行目）で確認、既存カバーなしを grep 0件で確認。Global キーのため `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWDで検証。

- セクション5（開発者向け設定）に2項目を追加：eUICCスロット切替のタイムアウト (euicc_switch_slot_timeout_millis、Settings.Global) と eUICC不可視プロファイル削除のタイムアウト (euicc_removing_invisible_profiles_timeout_millis、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、17558〜17559行目／17539〜17540行目）で実ファイル確認し、いずれも @hide・非Deprecated（後者は @Readable も付与）、所属クラスはクラス開始行（Global 12732行目）で確認、既存カバーなしを grep 0件で確認。Global キーのため `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWCで検証。

- セクション5（開発者向け設定）に2項目を追加：データストール回復のアクション時間 (dsrm_duration_millis、Settings.Global) と eUICC初期化のタイムアウト (euicc_factory_reset_timeout_millis、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、13620行目／17549〜17550行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Global 12732行目）で確認、既存カバーなしを grep 0件で確認。Global キーのため `settings get global` で読み取る。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWBで検証。

- セクション5（開発者向け設定）に2項目を追加：Wearユーザー補助ジェスチャーのOOBE中設定 (wear_accessibility_gesture_enabled_during_oobe、Settings.System) と アシストハンドルの学習イベント回数 (reminder_exp_learning_event_count、Settings.Secure、定数名は ASSIST_HANDLES_LEARNING_EVENT_COUNT)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、4791〜4792行目／12343〜12344行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（System 4010行目／Secure 6743行目）で確認、既存カバーなしを grep 0件で確認。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオWAで検証。

- セクション5（開発者向け設定）に2項目を追加：Bluetooth LEブロードキャストのフォールバック有効デバイスアドレス (bluetooth_le_broadcast_fallback_active_device_address、Settings.Secure) と アシストハンドルの学習経過時間 (reminder_exp_learning_time_elapsed、Settings.Secure、定数名は ASSIST_HANDLES_LEARNING_TIME_ELAPSED_MILLIS)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、7500〜7501行目／12335〜12336行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 6743行目）で確認、既存カバーなしを grep 0件で確認。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVZで検証。

- セクション5（開発者向け設定）に2項目を追加：ユーザー補助ジェスチャの対象 (accessibility_gesture_targets、Settings.Secure) と オンデバイス推論のアンバインドタイムアウト (on_device_inference_unbind_timeout_ms、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、8561〜8562行目／11234〜11235行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 6743行目）で確認、既存カバーなしを grep 0件で確認。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVYで検証。

- セクション5（開発者向け設定）に2項目を追加：プライマリGAIAアカウント削除の許可 (allow_primary_gaia_account_removal_for_tests、Settings.Secure) と オンデバイスインテリジェンスのアイドルタイムアウト (on_device_intelligence_idle_timeout_ms、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、10693〜10694行目／11224〜11225行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 6743行目）で確認、既存カバーなしを grep 0件で確認。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVXで検証。

- セクション5（開発者向け設定）に2項目を追加：緊急熱アラートの無効化 (emergency_thermal_alert_disabled、Settings.Secure) と オンデバイスインテリジェンスのアンバインドタイムアウト (on_device_intelligence_unbind_timeout_ms、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、11742〜11743行目／11215〜11216行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 6743行目）で確認、既存カバーなしを grep 0件で確認。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVWで検証。

- セクション5（開発者向け設定）に2項目を追加：音量安全機能としてのCSD (audio_safe_csd_as_a_feature_enabled、Settings.Secure) と Visual Queryのユーザー補助検出 (visual_query_accessibility_detection_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、10643〜10644行目／11205〜11206行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 6743行目）で確認、既存カバーなしを grep 0件で確認。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVVで検証。

- セクション5（開発者向け設定）に2項目を追加：Bluetooth LEブロードキャストの互換性改善 (bluetooth_le_broadcast_improve_compatibility、Settings.Secure) と 全エントリポイントからの検索起動 (search_all_entrypoints_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、7492〜7493行目／11197〜11198行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 6743行目）で確認、既存カバーなしを Settings.java の全文字列定数の未使用スキャン（grep 0件）で確認。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVUで検証。

- セクション5（開発者向け設定）に2項目を追加：顔仮想センサーの有効状態 (biometric_face_virtual_enabled、Settings.Secure) と 従来型ロック解除インテントでのアクティブアンロック起動 (active_unlock_on_unlock_intent_legacy、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、11031〜11032行目／11072〜11073行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 6743行目）で確認、既存カバーなしを grep 0件で確認。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVTで検証。

- セクション5（開発者向け設定）に2項目を追加：指紋仮想センサーの有効状態 (biometric_fingerprint_virtual_enabled、Settings.Secure) と アラームストリームの着信音連動ミュート (mute_alarm_stream_with_ringer_mode、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、11023〜11024行目／14847〜14848行目）で実ファイル確認し、いずれも @hide・非Deprecated、所属クラスはクラス開始行（Secure 6743行目／Global 12732行目）で確認、既存カバーなしを grep 0件で確認。値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVSで検証。

- セクション5（開発者向け設定）に2項目を追加：ステム主ボタンの三度押し動作の上書き (stem_primary_button_triple_press、Settings.Global) と ステム主ボタンの長押し動作の上書き (stem_primary_button_long_press、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、17830〜17831行目／17839〜17840行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。いずれも定数名と値が複数行に分かれる定義のため従来の1行抽出の未使用キー走査では漏れていたもの。値そのものが意味を持つキーで、値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVRで検証（シナリオVQの続き）。

- セクション5（開発者向け設定）に2項目を追加：ステム主ボタンの短押し動作の上書き (stem_primary_button_short_press、Settings.Global) と ステム主ボタンの二度押し動作の上書き (stem_primary_button_double_press、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、17812〜17813行目／17821〜17822行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。いずれも定数名と値が複数行に分かれる定義のため従来の1行抽出の未使用キー走査では漏れていたもの。値そのものが意味を持つキーで、値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVQで検証（シナリオVPの続き）。

- セクション5（開発者向け設定）に2項目を追加：自動モード時の画面の明るさ (screen_brightness_for_als、Settings.System) と ウェアラブル端末のランチャーUIモード (wear_launcher_ui_mode、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、5920行目／20160行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。いずれも値そのものが意味を持つキー（screen_brightness_for_als は 1=明るい／2=通常／3=暗いの種別）で、値の有無パターン（未設定／値が保存されている）で実装し、モック＋シナリオVPで検証（シナリオVOの続き）。

- セクション5（開発者向け設定）に2項目を追加：一貫した通知ブロック体験の有効状態 (consistent_notification_blocking_enabled、Settings.Global) と ウォッチフェイス編集のタッチ長押しの有効状態 (gesture_touch_and_hold_watchface_enabled、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、20185〜20186行目／19496〜19497行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。いずれも有効状態を示すキーで 1／0／取得不可パターンで実装し、モック＋シナリオVOで検証（シナリオVNの続き）。

- セクション5（開発者向け設定）に2項目を追加：Wear電源異常サービスの有効状態 (wear_power_anomaly_service_enabled、Settings.Global) と 手首検出による自動ロックの有効状態 (wear_wrist_detection_auto_locking_enabled、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、20167〜20168行目／20176〜20177行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。いずれも有効状態を示すキーで 1／0／取得不可パターンで実装し、モック＋シナリオVNで検証（シナリオVMの続き）。

- セクション5（開発者向け設定）に2項目を追加：コンテキスト画面タイムアウトの有効状態 (contextual_screen_timeout_enabled、Settings.Secure) と 画面拡大の端到達ハプティクスの有効状態 (accessibility_display_magnification_edge_haptic_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、12511〜12512行目／12527〜12528行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。いずれも有効状態を示すキーで 1／0／取得不可パターンで実装し、モック＋シナリオVMで検証（シナリオVLの続き）。

- セクション5（開発者向け設定）に2項目を追加：色覚補正の彩度レベル (accessibility_display_daltonizer_saturation_level、Settings.Secure) と どこでもピンチで拡大の有効状態 (accessibility_pinch_to_zoom_anywhere_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、9047〜9048行目／12150〜12151行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。accessibility_display_daltonizer_saturation_level は色覚補正の彩度レベル（0〜10）で値の有無パターン、accessibility_pinch_to_zoom_anywhere_enabled はウィンドウのどこでもピンチで拡大できる機能の有効状態で 1／0／取得不可パターンで実装し、モック＋シナリオVLで検証（シナリオVKの続き）。

- セクション5（開発者向け設定）に2項目を追加：Even Dimmer（さらに暗く）の有効状態 (even_dimmer_activated、Settings.Secure) と Even Dimmer（さらに暗く）の最低輝度 (even_dimmer_min_nits、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、9164〜9165行目／9173〜9174行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。even_dimmer_activated は明るさスライダーをディスプレイの通常の下限よりさらに下げられる機能の有効状態で既存の reduce_bright_colors_activated と同じ 1／0／取得不可パターン、even_dimmer_min_nits は画面の明るさをどこまで下げられるか（ニト単位）の下限で値の有無パターンで実装し、モック＋シナリオVKで検証（シナリオVJの続き）。

- セクション5（開発者向け設定）に2項目を追加：通知クールダウンの画面ロック解除中は振動のみへの制限 (notification_cooldown_vibrate_unlocked、Settings.System) と補聴器への通知音ルーティング (hearing_aid_notification_routing、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、5594〜5595行目／7552〜7553行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。notification_cooldown_vibrate_unlocked は画面のロック解除中は通知の注意効果を振動のみに制限するか（1=有効／0=無効）の状態で値の有無パターン、hearing_aid_notification_routing は通知音を補聴器／端末スピーカーのどちらへ流すか（0=既定／1=補聴器／2=端末スピーカー）の設定で既存の補聴器ルーティング系と同じ既定以外パターンで実装し、モック＋シナリオVJで検証（シナリオVIの続き）。

- セクション5（開発者向け設定）に2項目を追加：通知クールダウンの有効状態 (notification_cooldown_enabled、Settings.System) と通知クールダウンの全通知への適用 (notification_cooldown_all、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、5573行目／5584行目）で実ファイル確認し、いずれも System クラス・@hide・非Deprecated、既存カバーなしを grep 0件で確認。notification_cooldown_enabled は通知の注意効果（音・振動・点滅）のクールダウンタイマーの有効状態（1=有効／0=無効）、notification_cooldown_all はクールダウンを全通知へ適用するか（1=全通知／0=会話のみ）の状態で、いずれも値の有無パターンで実装し、モック＋シナリオVIで検証（シナリオVHの続き）。

- セクション5（開発者向け設定）に2項目を追加：ポインターのスケール (pointer_scale、Settings.System) とポインターの塗りつぶしスタイル (pointer_fill_style、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、6110行目／6165行目）で実ファイル確認し、いずれも System クラス・@hide・非Deprecated、既存カバーなしを grep 0件で確認。pointer_scale はポインターのサイズの拡大率（float）、pointer_fill_style はポインターアイコンの塗りつぶしスタイル（PointerIconVectorStyleFill 定数）で、いずれも値の有無パターンで実装し、モック＋シナリオVHで検証（シナリオVGの続き）。

- セクション5（開発者向け設定）に2項目を追加：WearのTTSプリウォーム (wear_tts_prewarm_enabled、Settings.System) とロータリー入力の画面表示 (show_rotary_input、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、4802行目／5907行目）で実ファイル確認し、いずれも System クラス・@hide・非Deprecated、既存カバーなしを grep 0件で確認。wear_tts_prewarm_enabled は TTSプリウォームが有効かどうか（1/0）、show_rotary_input はロータリー入力を画面に表示するかどうか（0=no／1=yes）で、いずれも値の有無パターンで実装し、モック＋シナリオVGで検証（シナリオVFの続き）。

- セクション5（開発者向け設定）に2項目を追加：Wearのアクティブアンロック時の振動 (wear_vibrate_for_active_unlock、Settings.Global) と自動就寝モード (auto_bedtime_mode、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、19991行目／20193行目）で実ファイル確認し、いずれも Global の入れ子クラス Wearable 側・@hide・非Deprecated、既存カバーなしを grep 0件で確認。wear_vibrate_for_active_unlock は Wear でアクティブアンロック時に振動させるかどうか、auto_bedtime_mode は自動就寝モードが有効かどうかで、いずれも値の有無パターンで実装し、モック＋シナリオVFで検証（シナリオVEの続き）。

- セクション5（開発者向け設定）に2項目を追加：端末アイドル制御の定数 (device_idle_constants、Settings.Global) とWearのモード中データ維持投票 (wear_connectivity_keep_data_on、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、15618行目／19710行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。device_idle_constants は Doze 等の端末アイドル制御の定数（key=value リスト形式）、wear_connectivity_keep_data_on は Wear で各モード中にデータ通信を有効化するかどうかの投票値で、いずれも値の有無パターンで実装し、モック＋シナリオVEで検証（シナリオVDの続き）。

- セクション5（開発者向け設定）に2項目を追加：電源ボタン三度押し動作の上書き (power_button_triple_press、Settings.Global) と修復モードの有効状態 (repair_mode_active、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、17774行目／19180行目）で実ファイル確認し、いずれも Global クラス・@hide・非Deprecated、既存カバーなしを grep 0件で確認。power_button_triple_press は電源ボタンの三度押し動作（config_triplePressOnPowerBehavior）の上書き値、repair_mode_active は修復モードが有効かどうか（1=true／0=false）で、いずれも値の有無パターンで実装し、モック＋シナリオVDで検証（シナリオVCの続き）。なお従来の power_button_short_press／power_button_double_press は Secure で実装されているが、AOSP では同じ Global クラスのキーであり、本2項目は Global で実装した（既存分の扱いは別途要確認）。

- セクション5（開発者向け設定）に2項目を追加：デバイス固有のフォントスケール (device_font_scale、Settings.System) と折りたたみ時のロック動作 (fold_lock_behavior_setting、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、5022行目／5104行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、既存カバーなしを grep 0件で確認。device_font_scale はデバイス固有のデフォルトフォント倍率（float）、fold_lock_behavior_setting は折りたたみ端末を折りたたんだ時のロック動作で、いずれも値の有無パターンで実装し、モック＋シナリオVCで検証（シナリオVBの続き）。

- セクション5（開発者向け設定）に2項目を追加：キーボードの振動フィードバック (keyboard_vibration_enabled、Settings.System) とタッチパッドのタップドラッグ (touchpad_tap_dragging、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、5340行目／6146行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。いずれも boolean（1 or 0）の有効状態で、値の有無パターンで実装し、モック＋シナリオVBで検証（シナリオVAの続き）。

- セクション5（開発者向け設定）に2項目を追加：V→Uダウングレード復元の許可リスト (v_to_u_restore_allowlist、Settings.Secure) とV→Uダウングレード復元の拒否リスト (v_to_u_restore_denylist、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、12695行目／12704行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。いずれも OS ダウングレード時の復元可否を決めるシステムコンポーネントのパッケージ名リスト（カンマ区切り）で、値の有無パターンで実装し、モック＋シナリオVAで検証（シナリオUZの続き）。これで Settings.Secure の未使用キーは接頭辞キー（suggested.completed_category.）のみとなった。

- セクション5（開発者向け設定）に2項目を追加：オーディオデバイスのインベントリ (audio_device_inventory、Settings.Secure) とDND既定許可の移行フラグ (dnd_settings_migrated、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、10637行目／12535行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。audio_device_inventory は接続されたオーディオデバイスの内部インベントリ、dnd_settings_migrated はサイレントモードの既定許可パッケージが更新済みかを示すフラグで、いずれも値の有無パターンで実装し、モック＋シナリオUZで検証（シナリオUYの続き）。

- セクション5（開発者向け設定）に2項目を追加：仮想デバイス用デフォルト入力メソッド (default_device_input_method、Settings.Secure) とクイック設定のアクセシビリティ対象 (accessibility_qs_targets、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、7652行目／8573行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。default_device_input_method は仮想デバイス固有の入力メソッドがデフォルトに設定された際の通常デフォルトの一時保存先、accessibility_qs_targets はクイック設定タイルで切り替えるアクセシビリティ対象のリストで、いずれも値の有無パターンで実装し、モック＋シナリオUYで検証（シナリオUXの続き）。

- セクション5（開発者向け設定）に2項目を追加：電源ボタン短押し動作の上書き (power_button_short_press、Settings.Secure) と電源ボタン二度押し動作の上書き (power_button_double_press、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、17758行目／17766行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。power_button_short_press は内部の config_shortPressOnPowerBehavior を上書きする値、power_button_double_press は config_doublePressOnPowerBehavior を上書きする値（いずれも PhoneWindowManager が使用）で、いずれも値の有無パターンで実装し、モック＋シナリオUXで検証（シナリオUWの続き）。

- セクション5（開発者向け設定）に2項目を追加：Bluetooth LEブロードキャスト名 (bluetooth_le_broadcast_name、Settings.Secure) とノートタスクの既定プロファイル (default_note_task_profile、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、7466行目／8067行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。bluetooth_le_broadcast_name は LocalBluetoothLeBroadcast がブロードキャスト名を保存するキー、default_note_task_profile はノートタスクボタン用ショートカットの既定ユーザープロファイルで、いずれも値の有無パターンで実装し、モック＋シナリオUWで検証（シナリオUVの続き）。

- セクション5（開発者向け設定）に2項目を追加：音量ダイアログの消去タイムアウト (volume_dialog_dismiss_timeout、Settings.Secure) とナビゲーションモードの復元値 (navigation_mode_restore、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、11687行目／11898行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。volume_dialog_dismiss_timeout は音量ダイアログが自動で消えるまでの時間（ミリ秒）、navigation_mode_restore は復元用のナビゲーションモード値で、いずれも値の有無パターンで実装し、モック＋シナリオUVで検証（シナリオUUの続き）。

- セクション5（開発者向け設定）に2項目を追加：ハブモードチュートリアルの状態 (hub_mode_tutorial_state、Settings.Secure) とコンテクスチュアル検索パッケージ (contextual_search_package、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、10396行目／12723行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。hub_mode_tutorial_state はハブモードチュートリアルの進行状態、contextual_search_package はコンテクスチュアル検索プロバイダのパッケージ名で、いずれも値の有無パターンで実装し、モック＋シナリオUUで検証（シナリオUTの続き）。

- セクション5（開発者向け設定）に2項目を追加：プライベートスペースのエントリーポイント非表示 (hide_privatespace_entry_point、Settings.Secure) とグランサブルハブ (glanceable_hub_enabled、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、12542行目／10263行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。hide_privatespace_entry_point はすべてのアプリ一覧でプライベートスペースのエントリーポイントを隠すかどうか、glanceable_hub_enabled はグランサブルハブの有効状態で、いずれも値の有無パターンで実装し、モック＋シナリオUTで検証（シナリオUSの続き）。

- セクション5（開発者向け設定）に2項目を追加：画面解像度モード (screen_resolution_mode、Settings.Secure) とカメラ拡張機能のソフトウェアフォールバック (camera_extensions_fallback、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、11298行目／12062行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、既存カバーなしを grep 0件で確認。screen_resolution_mode は DisplayManager がバックアップ／復元するユーザーの選択した画面解像度モード、camera_extensions_fallback はカメラ拡張機能のソフトウェアフォールバックの有効状態で、いずれも値の有無パターンで実装し、モック＋シナリオUSで検証（シナリオURの続き）。

- セクション5（開発者向け設定）に2項目を追加：スタイラスポインターアイコン (stylus_pointer_icon_enabled、Settings.Secure) と充電最適化モード (charge_optimization_mode、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、12593行目／12713行目）で実ファイル確認し、いずれも @hide・非Deprecated（stylus_pointer_icon_enabled は @Readable も付与）、既存カバーなしを grep 0件で確認。stylus_pointer_icon_enabled はスタイラスのポインターアイコン表示の有効状態、charge_optimization_mode は適用される充電最適化モード（0〜10、0は最適化なし）で、いずれも値の有無パターンで実装し、モック＋シナリオURで検証（シナリオUQの続き）。

- セクション5（開発者向け設定）に2項目を追加：キーリピート開始までの時間 (key_repeat_timeout、Settings.Secure) とキーリピート間隔 (key_repeat_delay、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、9103行目／9109行目）で実ファイル確認し、いずれも @hide・非Deprecated（定数名は KEY_REPEAT_TIMEOUT_MS／KEY_REPEAT_DELAY_MS で、保存される値文字列は _ms を含まない点も原典どおり）、既存カバーなしを grep 0件で確認。key_repeat_timeout は物理キーボードのキーを長押ししてからリピート入力が始まるまでの時間ミリ秒、key_repeat_delay はその連続入力の間隔ミリ秒で、いずれも値の有無パターンで実装し、モック＋シナリオUQで検証（シナリオUPの続き）。

- セクション5（開発者向け設定）に2項目を追加：セキュアウィンドウの無効化 (disable_secure_windows、Settings.Secure) とプライベートスペースの自動ロック (private_space_auto_lock、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-15.0.0_r1、12553行目／12583行目）で実ファイル確認し、いずれも @hide・非Deprecated、android-14.0.0_r1 には無い Android 15 の新規キーで、既存カバーなしを grep 0件で確認。disable_secure_windows はデバッグ可能ビルドでのみ有効で、非ゼロでは全ウィンドウが非セキュア扱いになり FLAG_SECURE 付きウィンドウの内容がスクリーンショットや録画に写る設定、private_space_auto_lock はプライベートスペースの自動ロック方式（0:端末ロック時／1:無操作時／2:端末再起動後）で、いずれも値の有無パターンで実装し、モック＋シナリオUPで検証（シナリオUOの続き）。なお android-14.0.0_r1 の Settings.System／Secure／Global の未使用キーは接頭辞・値定数・Deprecated・@removed のみとなり枯渇したため、今回から android-15.0.0_r1 を原典に切り替えた。

- セクション5（開発者向け設定）に2項目を追加：アクティブアンロックのキーガード強制解除ウェイク理由 (active_unlock_wakeups_to_force_dismiss_keyguard、Settings.Secure) と自動入力ユーザーデータのフィールド分類ID最大数 (autofill_user_data_max_field_classification_size、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、10380〜10381行目／7262〜7263行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認（autofill 側は定数名に IDS を含むが保存される値文字列には ids が含まれない点も原典どおり）。active_unlock_wakeups_to_force_dismiss_keyguard はアクティブアンロック成功時にキーガードを強制解除するウェイクアップ理由のパイプ区切りリスト、autofill_user_data_max_field_classification_size は自動入力のユーザーデータが返すフィールド分類IDの最大数で、いずれも値の有無パターンで実装し、モック＋シナリオUOで検証（シナリオUNの続き）。

- セクション5（開発者向け設定）に2項目を追加：アクティブアンロックのアンロックインテント対象生体認証種別 (active_unlock_on_unlock_intent_when_biometric_enrolled、Settings.Secure) とアクティブアンロックのアンロックインテント扱いウェイク理由 (active_unlock_wakeups_considered_unlock_intents、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、10358〜10359行目／10369〜10370行目）で実ファイル確認し、いずれも複数行定義・@hide・非Deprecated、既存カバーなしを grep 0件で確認。active_unlock_on_unlock_intent_when_biometric_enrolled は単独で登録された場合にアンロックインテントでアクティブアンロックを要求する生体認証種別のパイプ区切りリスト、active_unlock_wakeups_considered_unlock_intents はアンロックインテントとして扱うウェイクアップ理由のパイプ区切りリストで、いずれも値の有無パターンで実装し、モック＋シナリオUNで検証（シナリオUMの続き）。

- セクション5（開発者向け設定）に2項目を追加：アクティブアンロックの顔認証取得情報コード (active_unlock_on_face_acquire_info、Settings.Secure) とバックアップローカルトランスポートのパラメータ (backup_local_transport_parameters、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、10346〜10347行目／10867〜10868行目）で実ファイル確認し、いずれも複数行定義・@hide・非Deprecated、既存カバーなしを grep 0件で確認。active_unlock_on_face_acquire_info は生体認証失敗として扱う顔認証の取得情報コードのパイプ区切りリスト、backup_local_transport_parameters はローカルバックアップトランスポート向けのパラメータ文字列で、いずれも値の有無パターンで実装し、モック＋シナリオUMで検証（シナリオULの続き）。

- セクション5（開発者向け設定）に2項目を追加：緊急ジェスチャーUIの最終起動時刻 (emergency_gesture_ui_last_started_millis、Settings.Secure) とアクティブアンロックの顔認証エラーコード (active_unlock_on_face_errors、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、10104〜10105行目／10335〜10336行目）で実ファイル確認し、いずれも複数行定義・@hide・非Deprecated、既存カバーなしを grep 0件で確認。emergency_gesture_ui_last_started_millis は緊急ジェスチャーUIが最後に起動した時刻ミリ秒、active_unlock_on_face_errors は生体認証失敗として扱う顔認証エラーコードのパイプ区切りリストで、いずれも値の有無パターンで実装し、モック＋シナリオULで検証（シナリオUKの続き）。

- セクション5（開発者向け設定）に2項目を追加：HDMI CECメニュー言語の拒否リスト (hdmi_cec_set_menu_language_denylist、Settings.Secure) とデータ復旧試行の最小間隔 (min_duration_between_recovery_steps、Settings.Global)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、11589〜11590行目／14193〜14194行目）で実ファイル確認し、いずれも複数行定義・@hide・非Deprecated、既存カバーなしを grep 0件で確認。hdmi_cec_set_menu_language_denylist は communal_mode_trusted_networks（11580行目、カバー済み）の直後に定義される兄弟キーで、CECのメニュー言語設定確認ダイアログで拒否されたシステム言語のリスト。min_duration_between_recovery_steps はモバイルデータの復旧試行の間隔の下限ミリ秒で、いずれも値の有無パターンで実装し、モック＋シナリオUKで検証（シナリオUJの続き）。

- セクション5（開発者向け設定）に2項目を追加：Wearユーザー補助ジェスチャー (wear_accessibility_gesture_enabled、Settings.System) とコミューナルモードの信頼済みネットワーク (communal_mode_trusted_networks、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4417行目／11580行目）で実ファイル確認し、いずれも複数行定義・@hide・非Deprecated、既存カバーなしを grep 0件で確認。communal_mode_enabled はカバー済みで、その信頼済みネットワークの兄弟キーが欠けていた。wear_accessibility_gesture_enabled はWear向けにユーザー補助を切り替えるトリプルプレスジェスチャーの有効設定、communal_mode_trusted_networks は接続時にコミューナルモードを安全に有効化できるWi-FiネットワークのSSID一覧で、いずれも値の有無パターンで実装し、モック＋シナリオUJで検証（シナリオUIの続き）。

- セクション5（開発者向け設定）に2項目を追加：画面フラッシュ通知の色 (screen_flash_notification_color_global、Settings.System) とウィンドウ向きリスナーのログ (window_orientation_listener_log、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5749行目／5475行目）で実ファイル確認し、いずれも複数行定義・非Deprecated、既存カバーなしを grep 0件で確認。screen_flash_notification はカバー済みで、その色キーが欠けていた。screen_flash_notification_color_global は画面フラッシュ通知の色を32ビットカラー値で表す設定、window_orientation_listener_log はウィンドウの向きリスナーの生の向きデータをログ記録する設定で、いずれも値の有無パターンで実装し、モック＋シナリオUIで検証（シナリオUHの続き）。

- セクション5（開発者向け設定）に2項目を追加：ディスプレイの色モードのベンダーヒント (display_color_mode_vendor_hint、Settings.System) とユーザー補助向け画面回転ロックトグルの非表示 (hide_rotation_lock_toggle_for_accessibility、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4680行目／5333行目）で実ファイル確認し、いずれも複数行定義・非Deprecated・PRIVATE_SETTINGS登録あり、既存カバーなしを grep 0件で確認。display_color_mode はカバー済みで、表示系のうちこの2件が欠けていた。display_color_mode_vendor_hint は復元されたベンダー色モードの互換性判断に使うヒント、hide_rotation_lock_toggle_for_accessibility はユーザー補助のために画面回転ロックのトグルを非表示にする設定で、いずれも値の有無パターンで実装し、モック＋シナリオUHで検証（シナリオUGの続き）。

- セクション5（開発者向け設定）に2項目を追加：通知済みの非ユーザー補助カテゴリサービス (notified_non_accessibility_category_services、Settings.Secure) とタッチ探索を許可されたユーザー補助サービス (touch_exploration_granted_accessibility_services、Settings.Secure)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、7998行目／8008行目）で実ファイル確認し、いずれも @Readable・非Deprecated で既存カバーなしを grep 0件で確認。enabled_accessibility_services はカバー済みで、その隣に定義されたユーザー補助サービス関連の2件だけが欠けていた。notified_non_accessibility_category_services は非ユーザー補助カテゴリとして通知されたユーザー補助サービスの一覧、touch_exploration_granted_accessibility_services は端末をタッチ探索モードにする許可をユーザーが与えたユーザー補助サービスの一覧で、いずれも値の有無パターンで実装し、モック＋シナリオUGで検証（シナリオUFの続き）。

- セクション5（開発者向け設定）に2項目を追加：Wi-Fi静的DNS1 (wifi_static_dns1、Settings.System) とWi-Fi静的DNS2 (wifi_static_dns2、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4557行目／4568行目）で実ファイル確認し、いずれも既存カバーなしを grep 0件で確認。wifi_static_ip／wifi_static_gateway／wifi_static_netmask はカバー済み（シナリオTT／UE）で、静的IPファミリーのうち DNS の2件だけが欠けていた。wifi_static_dns1 は静的IP使用時のプライマリDNSサーバー、wifi_static_dns2 はセカンダリDNSサーバーのIPアドレスで、いずれも値の有無パターンで実装し、モック＋シナリオUFで検証（シナリオUEの続き）。

- セクション5（開発者向け設定）に2項目を追加：Wi-Fi静的ゲートウェイ (wifi_static_gateway、Settings.System) とWi-Fi静的ネットマスク (wifi_static_netmask、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4535行目／4546行目）で実ファイル確認し、いずれも @Readable で既存カバーなしを grep 0件で確認。wifi_static_ip／wifi_static_dns1／dns2 は既にカバー済み（シナリオTT）で同じ @Deprecated の兄弟キーのうち、ゲートウェイとネットマスクだけが欠けていた。wifi_static_gateway は静的IP使用時のゲートウェイのIPアドレス、wifi_static_netmask は静的IP使用時のネットマスクで、いずれも値の有無パターンで実装し、モック＋シナリオUEで検証（シナリオUDの続き）。

- セクション5（開発者向け設定）に2項目を追加：Bluetooth発見可能性 (bluetooth_discoverability、Settings.System) とBluetooth発見可能性タイムアウト (bluetooth_discoverability_timeout、Settings.System)。Settings.Global／Secure／System の未使用候補を複数行定義も拾う走査で再精査し（Global 73件／Secure 21件／System 19件）、Deprecated・接頭辞・値定数・STEM系・内部パラメータ塊・内部状態系・キャッシュ期間系を除いた中から、意味のある2件を選定した。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4579行目／4588行目）で実ファイル確認し、いずれも複数行定義・@Readable・非Deprecated・PUBLIC_SETTINGS登録あり、既存カバーなしを grep 0件で確認。bluetooth_discoverability は他のBluetooth機器からこの端末を発見・接続できるかを示す値（2=発見・接続可／1=接続のみ／0=いずれも不可）、bluetooth_discoverability_timeout はBluetoothが発見可能な状態を維持する秒数で、いずれも値の有無パターンで実装し、モック＋シナリオUDで検証（シナリオUCの続き）。

- セクション5（開発者向け設定）に2項目を追加：戻るジェスチャーの左側インセット倍率 (back_gesture_inset_scale_left、Settings.Secure) と戻るジェスチャーの右側インセット倍率 (back_gesture_inset_scale_right、Settings.Secure)。Settings.Global／Secure／System の未使用候補を複数行定義も拾う走査で再精査し（Global 55件／Secure 23件／System 18件）、Deprecated・接頭辞・値定数・STEM系・内部パラメータ塊・タイムアウト系・しきい値系・内部状態系を除いた中から、意味のある2件を選定した。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、11072行目／11080行目）で実ファイル確認し、いずれも複数行定義・@hide・@Readable・非Deprecated、既存カバーなしを grep 0件で確認。back_gesture_inset_scale_left は画面左端の戻るジェスチャー判定範囲の倍率、back_gesture_inset_scale_right は画面右端の同倍率で、いずれも値の有無パターンで実装し、モック＋シナリオUCで検証（シナリオUBの続き）。

- セクション5（開発者向け設定）に2項目を追加：Bluetoothスヌープログ既定モード (bluetooth_btsnoop_default_mode、Settings.Global) と無線バグ検出の有効化 (enable_radio_bug_detection、Settings.Global)。Settings.Global／Secure／System の未使用候補を複数行定義も拾う走査で再精査し（Global 73件／Secure 23件／System 19件）、Deprecated・接頭辞・値定数・STEM系・内部パラメータ塊・タイムアウト系・しきい値系と「No longer used」と明記されたキーを除いた中から、意味のある2件を選定した。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、14336行目／14393行目）で実ファイル確認し、いずれも複数行定義・@hide・@Readable・非Deprecated、既存カバーなしを grep 0件で確認。bluetooth_btsnoop_default_mode はBluetoothスヌープログの既定モード、enable_radio_bug_detection は無線バグ検出の有効／無効で、いずれも値の有無パターンで実装し、モック＋シナリオUBで検証（シナリオUAの続き）。

- セクション5（開発者向け設定）に2項目を追加：NR NSA画面オフ時トラッキングモード (nr_nsa_tracking_screen_off_mode、Settings.Global) とSQLite互換WALフラグ (sqlite_compatibility_wal_flags、Settings.Global)。Settings.Global の未使用候補を複数行定義も拾う走査で精査し、Deprecated・接頭辞・値定数・STEM系・内部パラメータ塊・タイムアウト系パラメータを除いた中から、意味のある2件を選定した。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、17854行目／17470行目）で実ファイル確認し、いずれも複数行定義・@hide・@Readable・非Deprecated、既存カバーなしを grep 0件で確認。nr_nsa_tracking_screen_off_mode は画面オフ時の5G NSAトラッキング表示モード（0=オフ／1=拡張／2=常時オン）、sqlite_compatibility_wal_flags はSQLite互換WALモード関連フラグで、いずれも値の有無パターンで実装し、モック＋シナリオUAで検証（シナリオTZの続き）。

- セクション5（開発者向け設定）に2項目を追加：キャッシュクォータ計算 (enable_cache_quota_calculation、Settings.Global) と削除ヘルパーのしきい値なしトグル (enable_deletion_helper_no_threshold_toggle、Settings.Global)。Settings.System／Secure の単純な未使用キーがほぼ枯渇したため Settings.Global へ移行し、複数行定義も拾う走査で得た未使用候補（接頭辞・値定数・STEM系・内部パラメータ塊が大半）の中から、ストレージ関連の意味のあるトグル2件を選定した。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、17378行目／17386行目）で実ファイル確認し、いずれも @hide・@Readable・非Deprecated、既存カバーなしを grep 0件で確認。いずれも値の有無パターンで実装し、モック＋シナリオTZで検証（シナリオTYの続き）。

- セクション5（開発者向け設定）に2項目を追加：位置情報の粗い精度 (locationCoarseAccuracy、Settings.Secure) とシステムの位置情報アクセス表示 (locationShowSystemOps、Settings.Secure)。Settings.System の未使用キーは残り10件が全て @Deprecated／@removed／値定数のため対象外となり、Settings.Secure の未使用キー（接頭辞を除き実質この2件のみ）へ移行した。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、7658行目／7664行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認。いずれも値の有無パターンで実装し、モック＋シナリオTYで検証（シナリオTXの続き）。

- セクション5（開発者向け設定）に2項目を追加：ウェアラブルのBluetooth設定 (cw_bt_settings_pref、Settings.System) と未読通知ドットインジケーター (unread_notification_dot_indicator、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5962行目／5971-5972行目）で実ファイル確認し、いずれも @hide・非Deprecated、既存カバーなしを grep 0件で確認（unread_notification_dot_indicator は定義が2行に分かれるため単一行の未使用キー走査では拾えず、個別に確認した）。いずれも値の有無パターンで実装し、モック＋シナリオTXで検証（シナリオTWの続き）。

- セクション5（開発者向け設定）に2項目を追加：サイレント時のバイブレーション (vibrate_in_silent、Settings.System) とメディアコントロールの自動起動 (auto_launch_media_controls、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5072行目／5981行目）で実ファイル確認し、いずれも非Deprecated、既存カバーなしを grep 0件で確認（未使用キー13件から選定。Deprecated の wifi_static_* 等と、値定数・接尾辞のキーは除外）。vibrate_in_silent は @Readable、auto_launch_media_controls は @hide。いずれも値の有無パターンで実装し、モック＋シナリオTWで検証（シナリオTVの続き）。

- セクション5（開発者向け設定）に2項目を追加：アラーム音キャッシュ (alarm_alert_cache、Settings.System) とメディアボタンレシーバー (media_button_receiver、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5180行目／5190行目）で実ファイル確認し、いずれも @Readable・非Deprecated、既存カバーなしを grep 0件で確認（未使用キー15件から選定）。いずれも値の有無パターンで実装し、モック＋シナリオTVで検証（シナリオTUの続き）。

- セクション5（開発者向け設定）に2項目を追加：着信音キャッシュ (ringtone_cache、Settings.System) と通知音キャッシュ (notification_sound_cache、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5134行目／5157行目）で実ファイル確認し、いずれも @Readable・非Deprecated、既存カバーなしを grep 0件で確認（未使用キー17件から選定。wifi_static_gateway 等の静的IP残りキーは @Deprecated のため不採用）。いずれも値の有無パターンで実装し、モック＋シナリオTUで検証（シナリオTTの続き）。

- セクション5（開発者向け設定）に2項目を追加：Wi-Fi静的IPの使用 (wifi_use_static_ip、Settings.System) とWi-Fi静的IPアドレス (wifi_static_ip、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4513行目／4524行目）で実ファイル確認し、既存カバーなしを grep 0件で確認（未使用キー19件から選定）。いずれも値の有無パターンで実装し、モック＋シナリオTTで検証（シナリオTSの続き）。

- セクション5（開発者向け設定）に2項目を追加：ロック画面の無効化 (lockscreen.disabled、Settings.System) とロケール設定 (locale_preferences、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5507行目／5719行目）で実ファイル確認し、既存カバーなしを grep 0件で確認（未使用キー21件のうち Deprecated 群は除外）。いずれも値の有無パターンで実装し、モック＋シナリオTSで検証（シナリオTRの続き）。

- セクション5（開発者向け設定）に2項目を追加：触覚フィードバックの強さ (haptic_feedback_intensity、Settings.System) とハードウェア触覚フィードバックの強さ (hardware_haptic_feedback_intensity、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4915行目／4933行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれも振動の強さ（0=オフ／1=弱／2=中／3=強）で、値の有無パターンで実装し、モック＋シナリオTRで検証（シナリオTQの続き）。

- セクション5（開発者向け設定）に2項目を追加：通知振動の強さ (notification_vibration_intensity、Settings.System) と着信振動の強さ (ring_vibration_intensity、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4879行目／4897行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれも振動の強さ（0=オフ／1=弱／2=中／3=強）で、値の有無パターンで実装し、モック＋シナリオTQで検証（シナリオTPの続き）。

- セクション5（開発者向け設定）に2項目を追加：アラーム振動の強さ (alarm_vibration_intensity、Settings.System) とメディア振動の強さ (media_vibration_intensity、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4841行目／4861行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。alarm_vibration_intensity はアラーム振動の強さ（0=オフ／1=弱／2=中／3=強）、media_vibration_intensity はメディア再生に伴う振動の強さで、値の有無パターンで実装し、モック＋シナリオTPで検証（シナリオTOの続き）。

- セクション5（開発者向け設定）に2項目を追加：拡張設定モード (advanced_settings、Settings.System) と複数オーディオフォーカス (multi_audio_focus_enabled、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4402行目／5697行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。advanced_settings は拡張設定モードの有効・無効、multi_audio_focus_enabled は複数の音声再生を同時に扱う設定で、値の有無パターンで実装し、モック＋シナリオTOで検証（シナリオTNの続き）。

- セクション5（開発者向け設定）に2項目を追加：セットアップウィザード実行済み (setup_wizard_has_run、Settings.System) とWi-Fi通話の利用タイミング (when_to_make_wifi_calls、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5270行目／5954行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。setup_wizard_has_run はセットアップウィザードの実行有無、when_to_make_wifi_calls はWi-Fi通話を使うタイミングで、値の有無パターンで実装し、モック＋シナリオTNで検証（シナリオTMの続き）。

- セクション5（開発者向け設定）に2項目を追加：システムロケール (system_locales、Settings.System) とSIP通話オプション (sip_call_options、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4640行目／5587行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。system_locales はシステムロケールのシリアライズ値、sip_call_options はSIP通話の発信方法（SIP_ALWAYS／SIP_ADDRESS_ONLY）で、値の有無パターンで実装し、モック＋シナリオTMで検証（シナリオTLの続き）。

- セクション5（開発者向け設定）に2項目を追加：DTMFトーン種別 (dtmf_tone_type、Settings.System) と通知音量の着信音量連動 (notifications_use_ring_volume、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5377行目／5055行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。dtmf_tone_type はダイヤル時のDTMFトーン種別（0=通常／1=長め、CDMA向け）、notifications_use_ring_volume は通知音量を着信音量に連動させるかどうかで、値の有無パターンで実装し、モック＋シナリオTLで検証（シナリオTKの続き）。

- セクション5（開発者向け設定）に2項目を追加：ミュート対象ストリーム (mute_streams_affected、Settings.System) と入力デバイスへのバイブレーション転送 (vibrate_input_devices、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4794行目／4825行目）で実ファイル確認し、既存カバーなし（system／global／secure 全名前空間）を grep 0件で確認。mute_streams_affected はミュート時に影響を受けるストリーム種別のビット値、vibrate_input_devices はシステムバイブレータを振動対応の入力デバイスへ転送するかどうか（1 = 転送する）で、値の有無パターンで実装し、モック＋シナリオTKで検証（シナリオTJの続き）。

- セクション5（開発者向け設定）に2項目を追加：バイブレーション設定 (vibrate_on、Settings.System) とSIP着信受信 (sip_receive_calls、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4801行目／5578行目）で実ファイル確認し、既存カバーなし（system／global／secure 全名前空間）を grep 0件で確認。vibrate_on はイベント種別ごとのバイブレーション有効状態、sip_receive_calls はSIP着信を受けるかどうか（1 = 受ける／0 = 受けない）で、値の有無パターンで実装し、モック＋シナリオTJで検証（シナリオTIの続き）。なお候補の wifi_use_static_ip／vibrate_in_silent は非推奨（@Deprecated／Not used anymore）のため不採用。

- セクション5（開発者向け設定）に2項目を追加：通知ライト点滅 (notification_light_pulse、Settings.System) と電池残量パーセント表示 (status_bar_show_battery_percent、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5435行目／5688行目）で実ファイル確認し、既存カバーなし（system／global／secure 全名前空間）を grep 0件で確認。notification_light_pulse は通知待ち時のLED繰り返し点滅（1／0）、status_bar_show_battery_percent はステータスバーの電池残量パーセント表示（1 = 表示／0 = 非表示）で、値の有無パターンで実装し、モック＋シナリオTIで検証（シナリオTHの続き）。なお当初候補の dtmf_tone_when_dialing は値が既存カバーの dtmf_tone と同一のため不採用。

- セクション5（開発者向け設定）に2項目を追加：パスワード表示 (show_password、Settings.System) とWeb候補表示 (show_web_suggestions、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5215行目／5426行目）で実ファイル確認し、既存カバーなし（system／global／secure 全名前空間）を grep 0件で確認。show_password はテキストエディタのパスワード文字表示（1 = On／0 = Off）、show_web_suggestions は Web 候補表示の設定値で、値の有無パターンで実装し、モック＋シナリオTHで検証（シナリオTGの続き）。なお当初候補の pointer_location／show_touches は Settings.Global 側で既存カバー済みのため不採用。

- セクション5（開発者向け設定）に2項目を追加：自動大文字化 (auto_caps、Settings.System) と自動句読点 (auto_punctuate、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5202行目／5209行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれもテキストエディタ向けの設定値（auto_caps は文頭の自動大文字化、auto_punctuate はスペース2回を「. 」へ変換する機能で、いずれも 1 = On／0 = Off）で、既存カバーの auto_replace（自動置換）と同系統。値の有無パターンで実装し、モック＋シナリオTGで検証（シナリオTFの続き）。

- セクション5（開発者向け設定）に2項目を追加：終話ボタン動作 (end_button_behavior、Settings.System) と着信音モード対象ストリーム (mode_ringer_streams_affected、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4377行目／4786行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。候補だった dtmf_tone_when_dialing は値が既存カバーの dtmf_tone と同一のため不採用。いずれも値の有無パターンで実装し、モック＋シナリオTFで検証（シナリオTEの続き）。

- セクション5（開発者向け設定）に2項目を追加：マスターモノラル (master_mono、Settings.System) とマスターバランス (master_balance、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5029行目／5037行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれも AudioManager のマスター音声設定値を保持するキーで、値の有無パターンで実装し、モック＋シナリオTEで検証（シナリオTDの続き）。

- セクション5（開発者向け設定）に2項目を追加：アシスタント音量 (volume_assistant、Settings.System) とマスター音量 (volume_master、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5012行目／5020行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれも AudioManager 内部用の音量値を保持するキーで、値の有無パターンで実装し、モック＋シナリオTDで検証（シナリオTCの続き）。

- セクション5（開発者向け設定）に2項目を追加：Bluetoothヘッドセット音量 (volume_bluetooth_sco、Settings.System) とユーザー補助音量 (volume_a11y、Settings.System。定数名は VOLUME_ACCESSIBILITY)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4997行目／5005行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれも AudioManager 内部用の音量値を保持するキーで、値の有無パターンで実装し、モック＋シナリオTCで検証（シナリオTBの続き）。

- セクション5（開発者向け設定）に2項目を追加：着信音量 (volume_ring、Settings.System) とシステム音量 (volume_system、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4943行目／4952行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれも AudioManager 内部用の音量値（@removed、API 2以降は直接使われない）を保持するキーで、値の有無パターンで実装し、モック＋シナリオTBで検証（シナリオTAの続き）。

- セクション5（開発者向け設定）に2項目を追加：補聴器 (hearing_aid、Settings.System) とTTYモード (tty_mode、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5386行目／5399行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれもアクセシビリティ関連の設定値（補聴器の有効状態は真偽値、TTYモードは 0=OFF／1=FULL／2=VCO／3=HCO）を保持するキーで、値の有無パターンで実装し、モック＋シナリオTAで検証（シナリオSZの続き）。

- セクション5（開発者向け設定）に2項目を追加：音楽音量 (volume_music、Settings.System) と通話音量 (volume_voice、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4970行目／4961行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれも内部的に使われる音量値（変更しても実際の音量は変わらない旨が AOSP コメントに明記）を保持するキーで、値の有無パターンで実装し、モック＋シナリオSZで検証（シナリオSYの続き）。

- セクション5（開発者向け設定）に2項目を追加：アラーム音量 (volume_alarm、Settings.System) と通知音量 (volume_notification、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4979行目／4988行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれも内部的に使われる音量値（変更しても実際の音量は変わらない旨が AOSP コメントに明記）を保持するキーで、値の有無パターンで実装し、モック＋シナリオSYで検証（シナリオSXの続き）。

- セクション5（開発者向け設定）に2項目を追加：着信音 (ringtone、Settings.System) と自動置換 (auto_replace、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5120行目／5196行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。ringtone は着信音のURI文字列、auto_replace はテキストエディタの自動置換の有効状態（1 = On／0 = Off）を保持するキーで、値の有無パターンで実装し、モック＋シナリオSXで検証（シナリオSWの続き）。

- セクション5（開発者向け設定）に2項目を追加：通知音 (notification_sound、Settings.System) とアラーム音 (alarm_alert、Settings.System)。キー名は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5145行目／5168行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。いずれも音のURI文字列を保持するキーで、値の有無パターンで実装し、モック＋シナリオSWで検証（シナリオSVの続き）。

- セクション5（開発者向け設定）に2項目を追加：カメラフラッシュ通知 (camera_flash_notification、Settings.System) と画面フラッシュ通知 (screen_flash_notification、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5729行目／5739行目、いずれも 0 = Off／1 = On）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSVで検証（シナリオSUの続き）。

- セクション5（開発者向け設定）に2項目を追加：画面の明るさ（小数値） (screen_brightness_float、Settings.System) と自動明るさ調整 (screen_auto_brightness_adj、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4725行目／4740行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSUで検証（シナリオSTの続き）。

- セクション5（開発者向け設定）に2項目を追加：画面の減光 (dim_screen、Settings.System) とディスプレイの色モード (display_color_mode、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4666行目／4673行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSTで検証（シナリオSSの続き）。

- セクション5（開発者向け設定）に2項目を追加：着信時バイブレーション (vibrate_when_ringing、Settings.System) とDTMFトーン (dtmf_tone、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5352行目／5368行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSSで検証（シナリオSRの続き）。

- セクション5（開発者向け設定）に2項目を追加：フォントスケール (font_scale、Settings.System) と日付形式 (date_format、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4628行目／5260行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSRで検証（シナリオSQの続き）。

- セクション5（開発者向け設定）に2項目を追加：アプリ固定 (lock_to_app_enabled、Settings.System) とイースターエッグモード (egg_mode、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5669行目／5679行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック（既存の `get system` 分岐へ2キーを追加）＋シナリオSQで検証（シナリオSPの続き）。

- セクション5（開発者向け設定）に2項目を追加：タッチパッドのタップでクリック (touchpad_tap_to_click、Settings.System) とタッチパッドの右クリックゾーン (touchpad_right_click_zone、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5652行目／5662行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック（既存の `get system` 分岐へ2キーを追加）＋シナリオSPで検証（シナリオSOの続き）。

- セクション5（開発者向け設定）に2項目を追加：タッチパッドのポインター速度 (touchpad_pointer_speed、Settings.System) とタッチパッドのナチュラルスクロールの有効状態 (touchpad_natural_scrolling、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5634行目／5645行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック（既存の `get system` 分岐へ2キーを追加）＋シナリオSOで検証（シナリオSNの続き）。

- セクション5（開発者向け設定）に2項目を追加：キー押下表示の有効状態 (show_key_presses、Settings.System) とポインター速度 (pointer_speed、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5463行目／5624行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック（既存の `get system` 分岐へ2キーを追加）＋シナリオSNで検証（シナリオSMの続き）。

- セクション5（開発者向け設定）に2項目を追加：触覚フィードバックの有効状態 (haptic_feedback_enabled、Settings.System) とロック画面の音の有効状態 (lockscreen_sounds_enabled、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5418行目／5500行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック（既存の `get system` 分岐へ2キーを追加）＋シナリオSMで検証（シナリオSLの続き）。

- セクション5（開発者向け設定）に2項目を追加：音効果の有効状態 (sound_effects_enabled、Settings.System) と時刻表示形式 (time_12_24、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、5406行目／5253行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック（既存の `get system` 分岐へ2キーを追加）＋シナリオSLで検証（シナリオSKの続き）。

- セクション5（開発者向け設定）に2項目を追加：画面の明るさモード (screen_brightness_mode、Settings.System) と既定の画面回転 (user_rotation、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4731行目／5318行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック（既存の `get system` 分岐へ2キーを追加）＋シナリオSKで検証（シナリオSJの続き）。

- セクション5（開発者向け設定）に2項目を追加：画面の明るさ (screen_brightness、Settings.System) と加速度センサーによる画面回転 (accelerometer_rotation、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、4718行目／5307行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック（既存の `get system` 分岐へ2キーを追加）＋シナリオSJで検証（シナリオSIの続き）。

- セクション5（開発者向け設定）に2項目を追加：テザリング設定の状態 (tethered_config_state、Settings.Global) と画面消灯までの時間 (screen_off_timeout、Settings.System)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18832行目／4712行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。screen_off_timeout は本ツール初の Settings.System 名前空間のチェックで、モック settings にも `get system` 分岐を追加。値の有無パターンで実装し、モック＋シナリオSIで検証（シナリオSHの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：アクティビティ自動再開のアンビエント上限時間 (wear_activity_auto_resume_timeout_ms) とWear OSデータ移行の状態 (upgrade_data_migration_status)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18460行目／18677行目、Settings.Global.Wearable）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSHで検証（シナリオSGの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：ユーザー補助バイブレーションウォッチの有効状態 (a11y_vibration_watch_enabled) とユーザー補助バイブレーションの種別 (a11y_vibration_watch_type)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18594行目／18604行目、Settings.Global.Wearable）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSGで検証（シナリオSFの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：現在のウォッチフェイスの分解可能性 (current_watchface_decomposable) とユーザー補助のバイブレーション速度 (vibration_speed)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18284行目／18631行目、Settings.Global.Wearable）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSFで検証（シナリオSEの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：Wear OSシステムUIのパッケージ名 (clockwork_sysui_package) と長押しでアシスタントを起動するWear OS設定 (clockwork_long_press_to_assistant_enabled)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18531行目／18548行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSEで検証（シナリオSDの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：Wear OSシステムUIのメインアクティビティ (clockwork_sysui_main_activity) とRTLスワイプで閉じる開発者設定 (rtl_swipe_to_dismiss_enabled_dev)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18538行目／18825行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSDで検証（シナリオSCの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：電源＋音量アップのキーチョード上書き (key_chord_power_volume_up) と権限レビュー通知の状態 (review_permissions_notification_state)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、16692行目／17978行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSCで検証（シナリオSBの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：アンビエント低ビットモード（開発者向け） (ambient_low_bit_enabled_dev) とHFPクライアント設定 (user_hfp_client_setting)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18242行目／18340行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSBで検証（シナリオSAの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：体から離れた時のミュート (obtain_mute_when_off_body) とサイドボタンの有無 (side_button)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18181行目／18193行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオSAで検証（シナリオRZの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：NITZ信号の復元保持時間 (nitz_network_disconnect_retention) とWebViewデータ削減プロキシキー (webview_data_reduction_proxy_key)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、12773行目／13165行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRZで検証（シナリオRYの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：Google Mail表記への切替 (use_google_mail) と片手モード時のキーガード表示側 (one_handed_keyguard_side)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、13151行目／16726行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRYで検証（シナリオRXの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：バッテリーセーバーモード (battery_saver_mode) と充電サウンドの有効状態 (wear_charging_sounds_enabled)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18428行目／18578行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRXで検証（シナリオRWの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：電話切替の状態 (phone_switching_status) と電話切替のサポート状態 (phone_switching_supported)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18738行目／18859行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRWで検証（シナリオRVの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：カスタム前景色 (custom_foreground_color) とカスタム背景色 (custom_background_color)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18727行目／18733行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRVで検証（シナリオRUの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：充電中のアンビエントモードのタイムアウト（分） (ambient_plugged_timeout_min) と手首の向きモード (wear_wrist_orientation_mode)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18302行目／18493行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRUで検証（シナリオRTの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：OEMセットアップのバージョン (oem_setup_version) とOEMセットアップ完了状態 (oem_setup_completed_status)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18383行目／18389行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRTで検証（シナリオRSの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：メディアコントロールUIパッケージ名 (wear_media_controls_package) とメディアセッションパッケージ名 (wear_media_sessions_package)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18866行目／18873行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRSで検証（シナリオRRの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：コンパニオン端末名 (companion_bt_name) とコンパニオンアプリ名 (wear_companion_app_name)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18334行目／18364行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRRで検証（シナリオRQの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：コンパニオンのBLEロール (companion_ble_role) とコンパニオン端末のOSバージョン (wear_companion_os_version)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18322行目／18354行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRQで検証（シナリオRPの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：Wearのシステム機能 (system_capabilities) とペアリング先デバイスのOS種別 (paired_device_os_type)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18205行目／18308行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRPで検証（シナリオROの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：Android Wearのシステムエディション (android_wear_system_edition) とWearプラットフォームのMR番号 (wear_platform_mr_number)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18211行目／18217行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオROで検証（シナリオRNの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：Wear OSのバージョン文字列 (wear_os_version_string) とAndroid Wearのシステムバージョン (android_wear_version)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18187行目／18199行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRNで検証（シナリオRMの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：ウォッチのホーム準備状態 (clockwork_home_ready) とウォッチの24時間表示設定 (clockwork_24hr_time)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、16646行目／18093行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRMで検証（シナリオRLの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：ウォッチの自動時刻設定 (clockwork_auto_time) とウォッチの自動タイムゾーン設定 (clockwork_auto_time_zone)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18060行目／18077行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRLで検証（シナリオRKの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：アンビエント表示の有効状態 (ambient_enabled) とモバイル信号検出の設定 (mobile_signal_detector)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18230行目／18223行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRKで検証（シナリオRJの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：統合位置情報の有効状態 (combined_location_enable) と最後に要求された通話転送アクション (last_call_forward_action)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18485行目／18139行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRJで検証（シナリオRIの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：システムユーザーロック時のユーザー切替許可 (allow_user_switching_when_system_user_locked) とタッチを覆う不透明度の上限 (maximum_obscuring_opacity_for_touch)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、16360行目／17910行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRIで検証（シナリオRHの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：ジェスチャー機能の有効状態 (master_gestures_enabled) とアンゲイズの有効状態 (ungaze_enabled)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18411行目／18417行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRHで検証（シナリオRGの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：ウェットモードの有効状態 (wet_mode_on) とRSBウェイク機能の有効状態 (rsb_wake_enabled)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18560行目／18566行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRGで検証（シナリオRFの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：ロック画面の状態 (lock_screen_state) と画面ロック解除音の有効状態 (screen_unlock_sound_enabled)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18503行目／18572行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRFで検証（シナリオREの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：既定のバイブレーションパターン (default_vibration) と全言語サポート (enable_all_languages)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18014行目／18371行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオREで検証（シナリオRDの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：画面焼き付き保護 (burn_in_protection) とクールダウンモード (cooldown_mode_on)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18475行目／18554行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRDで検証（シナリオRCの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：ハードおやすみモード (bedtime_hard_mode) とGMSチェックインのタイムアウト (gms_checkin_timeout_min)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、18278行目／17996行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRCで検証（シナリオRBの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：オープンWi-Fi接続アプリ (use_open_wifi_package) とWi-Fi省電力モードまでの時間 (wifi_power_save)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、13500行目／18111行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRBで検証（シナリオRAの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：支払いトークンの有無 (has_pay_tokens) とスマートリプライの有効状態 (smart_replies_enabled)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、17990行目付近／18008行目付近）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオRAで検証（シナリオQZの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：通知内スマート提案のフラグ (smart_suggestions_in_notifications_flags) とおやすみモード (bedtime_mode)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、17565行目／18273行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオQZで検証（シナリオQYの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：通知スヌーズの選択肢 (notification_snooze_options) と通知内スマートリプライのフラグ (smart_replies_in_notifications_flags)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、17407行目／17547行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオQYで検証（シナリオQXの続き）。

- セクション5（開発者向け設定）に Settings.Global の2項目を追加：放電サイクル記録の放電時間しきい値 (battery_discharge_duration_threshold) と充電状態更新の遅延 (battery_charging_state_update_delay)。キー名・意味は AOSP frameworks/base の Settings.java（android-14.0.0_r1、13856-13857行目／17807-17808行目）で実ファイル確認し、既存カバーなしを grep 0件で確認。値の有無パターンで実装し、モック＋シナリオQXで検証。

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
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - PDPウォッチドッグのエラーポーリング間隔（`settings get global pdp_watchdog_error_poll_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - PDPウォッチドッグのトリガーパケット数（`settings get global pdp_watchdog_trigger_packet_count`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオCZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - PDPウォッチドッグのエラーポーリング回数（`settings get global pdp_watchdog_error_poll_count`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - PDPウォッチドッグの最大PDPリセット失敗回数（`settings get global pdp_watchdog_max_pdp_reset_fail_count`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオDAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - プリペイドデータサービスのURL（`settings get global setup_prepaid_data_service_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - プリペイド検出の対象URL（`settings get global setup_prepaid_detection_target_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオDBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - プリペイド検出のリダイレクト先ホスト（`settings get global setup_prepaid_detection_redir_host`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - TCPの初期受信ウィンドウ（`settings get global tcp_default_init_rwnd`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオDCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - キャプティブポータルのユーザーエージェント（`settings get global captive_portal_user_agent`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - グローバルHTTPプロキシのホスト（`settings get global global_http_proxy_host`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオDDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - グローバルHTTPプロキシのポート（`settings get global global_http_proxy_port`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - グローバルHTTPプロキシの除外リスト（`settings get global global_http_proxy_exclusion_list`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオDEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - グローバルプロキシのPAC URL（`settings get global global_proxy_pac_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15651行目。定数名は GLOBAL_HTTP_PROXY_PAC で値が "global_proxy_pac_url"）
  - キャプティブポータルのその他のフォールバックURL（`settings get global captive_portal_other_fallback_urls`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、15517行目）
  - モックテストにシナリオDFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - キャプティブポータルのフォールバックプローブ仕様（`settings get global captive_portal_fallback_probe_specs`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15526行目）
  - プライベートDNSのデフォルトモード（`settings get global private_dns_default_mode`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、15699行目）
  - モックテストにシナリオDGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 起動回数（`settings get global boot_count`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Android API リファレンスの Settings.Global で BOOT_COUNT の値 "boot_count" を確認）
  - 端末名（`settings get global device_name`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、DEVICE_NAME の値 "device_name"）
  - モックテストにシナリオDHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク優先設定（`settings get global network_preference`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、NETWORK_PREFERENCE は14050行目）
  - テザリングDUN APN（`settings get global tether_dun_apn`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、TETHER_DUN_APN は14428行目）
  - モックテストにシナリオDIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fi P2P端末名（`settings get global wifi_p2p_device_name`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、WIFI_P2P_DEVICE_NAME は15078行目）
  - WebViewプロバイダ（`settings get global webview_provider`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、WEBVIEW_PROVIDER は14512行目）
  - モックテストにシナリオDJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 優先ネットワークモード（`settings get global preferred_network_mode`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、PREFERRED_NETWORK_MODE は16616行目）
  - プロセス表示（`settings get global show_processes`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、SHOW_PROCESSES は16804行目）
  - モックテストにシナリオDKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - eUICCのプロビジョニング（`settings get global euicc_provisioned`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、EUICC_PROVISIONED は13617行目）
  - バックグラウンドデータの既定制限（`settings get global default_restrict_background_data`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、DEFAULT_RESTRICT_BACKGROUND_DATA は13539行目）
  - モックテストにシナリオDLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 非表示APIポリシー（`settings get global hidden_api_policy`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、HIDDEN_API_POLICY は17997行目）
  - 非表示APIの免除リスト（`settings get global hidden_api_blacklist_exemptions`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、HIDDEN_API_BLACKLIST_EXEMPTIONS は17984行目）
  - モックテストにシナリオDMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - パッケージ検証のタイムアウト（`settings get global verifier_timeout`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、PACKAGE_VERIFIER_TIMEOUT は14215行目）
  - パッケージ検証の既定応答（`settings get global verifier_default_response`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、PACKAGE_VERIFIER_DEFAULT_RESPONSE は14232行目）
  - モックテストにシナリオDNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ストリーミング検証のタイムアウト（`settings get global streaming_verifier_timeout`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、PACKAGE_STREAMING_VERIFIER_TIMEOUT は14220行目）
  - パッケージ検証設定の表示（`settings get global verifier_setting_visible`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、PACKAGE_VERIFIER_SETTING_VISIBLE は14241行目）
  - モックテストにシナリオDOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - WebViewのマルチプロセス描画（`settings get global webview_multiprocess`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、WEBVIEW_MULTIPROCESS は14520行目）
  - ADB接続の許可時間（`settings get global adb_allowed_connection_time`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、ADB_ALLOWED_CONNECTION_TIME は16484行目）
  - モックテストにシナリオDPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - IMEのアニメーション表示（`settings get global fancy_ime_animations`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、FANCY_IME_ANIMATIONS は16533行目）
  - HDRの変換タイプの強制（`settings get global hdr_force_conversion_type`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、HDR_FORCE_CONVERSION_TYPE は17537行目）
  - モックテストにシナリオDQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 互換モード（`settings get global compatibility_mode`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、COMPATIBILITY_MODE は16542行目）
  - 緊急トーン（`settings get global emergency_tone`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、EMERGENCY_TONE は16552行目）
  - モックテストにシナリオDRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 緊急ジェスチャーの電源ボタンクールダウン期間（`settings get global emergency_gesture_power_button_cooldown_period_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、EMERGENCY_GESTURE_POWER_BUTTON_COOLDOWN_PERIOD_MS は16578行目）
  - 緊急ジェスチャーのタップ検出最小時間（`settings get global emergency_gesture_tap_detection_min_time_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、EMERGENCY_GESTURE_TAP_DETECTION_MIN_TIME_MS は16586行目）
  - モックテストにシナリオDSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - システムサーバーの自動ヒープダンプ（`settings get global enable_automatic_system_server_heap_dumps`）：有効（1）の場合はシステムサーバーのヒープダンプが自動で有効化される開発者向け設定として「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。ENABLE_AUTOMATIC_SYSTEM_SERVER_HEAP_DUMPS、「Whether to enable automatic system server heap dumps. 1 means enable, 0 means disable.」と記載されている）
  - バッテリーセーバーの発動レベル（`settings get global low_power_trigger_level`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、LOW_POWER_MODE_TRIGGER_LEVEL。キー文字列は low_power_trigger_level）
  - モックテストにシナリオDTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - BLEスキャンのバランス間隔（`settings get global ble_scan_balanced_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。BLE_SCAN_BALANCED_INTERVAL_MS、「The length in milliseconds of a BLE scan interval in a balanced scan mode.」と記載されている）
  - Wi-Fi supplicantのスキャン間隔（`settings get global wifi_supplicant_scan_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、WIFI_SUPPLICANT_SCAN_INTERVAL_MS。「The interval in milliseconds to scan as used by the wifi supplicant」と記載されている）
  - モックテストにシナリオDUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - BLEスキャンの低電力間隔（`settings get global ble_scan_low_power_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。BLE_SCAN_LOW_POWER_INTERVAL_MS は14909〜14910行目、「The length in milliseconds of a BLE scan interval in a low power scan mode.」と記載されている）
  - BLEスキャンの低電力ウィンドウ（`settings get global ble_scan_low_power_window_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、BLE_SCAN_LOW_POWER_WINDOW_MS は14881行目）
  - モックテストにシナリオDVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - BLEスキャンのバランスウィンドウ（`settings get global ble_scan_balanced_window_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。BLE_SCAN_BALANCED_WINDOW_MS は14890行目）
  - BLEスキャンの低遅延ウィンドウ（`settings get global ble_scan_low_latency_window_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、BLE_SCAN_LOW_LATENCY_WINDOW_MS は14899〜14900行目）
  - モックテストにシナリオDWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - BLEスキャンの低遅延間隔（`settings get global ble_scan_low_latency_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。BLE_SCAN_LOW_LATENCY_INTERVAL_MS は14929〜14930行目）
  - BLEスキャンのバックグラウンドモード（`settings get global ble_scan_background_mode`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、BLE_SCAN_BACKGROUND_MODE は14939行目）
  - モックテストにシナリオDXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - P2P接続時のWi-Fiスキャン間隔（`settings get global wifi_scan_interval_p2p_connected_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。WIFI_SCAN_INTERVAL_WHEN_P2P_CONNECTED_MS は14970〜14971行目、実際のキー文字列は wifi_scan_interval_p2p_connected_ms）
  - 一時ネットワークの圏外タイムアウト（`settings get global wifi_ephemeral_out_of_range_timeout_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、WIFI_EPHEMERAL_OUT_OF_RANGE_TIMEOUT_MS は15090〜15091行目）
  - モックテストにシナリオDYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiからモバイルへの遷移ウェークロックタイムアウト（`settings get global wifi_mobile_data_transition_wakelock_timeout_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。WIFI_MOBILE_DATA_TRANSITION_WAKELOCK_TIMEOUT_MS は15043〜15044行目）
  - データストールの非積極検出遅延（`settings get global data_stall_alarm_non_aggressive_delay_in_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、DATA_STALL_ALARM_NON_AGGRESSIVE_DELAY_IN_MS は15099〜15100行目）
  - モックテストにシナリオDZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - データストールの積極検出遅延（`settings get global data_stall_alarm_aggressive_delay_in_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。DATA_STALL_ALARM_AGGRESSIVE_DELAY_IN_MS は15108〜15109行目）
  - プロビジョニングAPNアラーム遅延（`settings get global provisioning_apn_alarm_delay_in_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、PROVISIONING_APN_ALARM_DELAY_IN_MS は15116〜15117行目）
  - モックテストにシナリオEAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiフレームワークスキャン間隔（`settings get global wifi_framework_scan_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。WIFI_FRAMEWORK_SCAN_INTERVAL_MS は14674〜14675行目）
  - Wi-Fiアイドル時間（`settings get global wifi_idle_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、WIFI_IDLE_MS は14684行目）
  - モックテストにシナリオEBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiネットワーク利用可能通知の繰り返し遅延（`settings get global wifi_networks_available_repeat_delay`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。WIFI_NETWORKS_AVAILABLE_REPEAT_DELAY は14657行目）
  - 保持するオープンネットワーク数（`settings get global wifi_num_open_networks_kept`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、WIFI_NUM_OPEN_NETWORKS_KEPT は14693行目）
  - モックテストにシナリオECを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク切替通知の1日上限（`settings get global network_switch_notification_daily_limit`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。NETWORK_SWITCH_NOTIFICATION_DAILY_LIMIT は14527行目）
  - ネットワーク切替通知の間隔制限（`settings get global network_switch_notification_rate_limit_millis`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、NETWORK_SWITCH_NOTIFICATION_RATE_LIMIT_MILLIS は14535行目）
  - モックテストにシナリオEDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 従量制ネットワークのマルチパス設定（`settings get global network_metered_multipath_preference`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。NETWORK_METERED_MULTIPATH_PREFERENCE は14560行目）
  - マルチパスの1日既定クォータ（`settings get global network_default_daily_multipath_quota_bytes`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、NETWORK_DEFAULT_DAILY_MULTIPATH_QUOTA_BYTES は14570行目）
  - モックテストにシナリオEEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - NITZ更新の差分しきい値（`settings get global nitz_update_diff`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。NITZ_UPDATE_DIFF は14079行目）
  - NITZ更新の間隔しきい値（`settings get global nitz_update_spacing`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、NITZ_UPDATE_SPACING は14090行目）
  - モックテストにシナリオEFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - GPRS登録チェック間隔（`settings get global gprs_register_check_period_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。GPRS_REGISTER_CHECK_PERIOD_MS は28809行目）
  - WTF致命的扱い（`settings get global wtf_is_fatal`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、WTF_IS_FATAL は28824行目）
  - モックテストにシナリオEGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 接続メトリクスバッファサイズ（`settings get global connectivity_metrics_buffer_size`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。CONNECTIVITY_METRICS_BUFFER_SIZE は13953行目）
  - 接続サンプリング間隔（`settings get global connectivity_sampling_interval_in_seconds`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、CONNECTIVITY_SAMPLING_INTERVAL_IN_SECONDS は15415行目）
  - モックテストにシナリオEHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 位置情報のバックグラウンドスロットル間隔（`settings get global location_background_throttle_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。LOCATION_BACKGROUND_THROTTLE_INTERVAL_MS）
  - 位置情報の近接アラートスロットル間隔（`settings get global location_background_throttle_proximity_alert_interval_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、LOCATION_BACKGROUND_THROTTLE_PROXIMITY_ALERT_INTERVAL_MS）
  - モックテストにシナリオEIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 接続変更遅延（`settings get global connectivity_change_delay`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。CONNECTIVITY_CHANGE_DELAY は15405行目）
  - PAC変更遅延（`settings get global pac_change_delay`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、PAC_CHANGE_DELAY は15425行目）
  - モックテストにシナリオEJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiサスペンド最適化（`settings get global wifi_suspend_optimizations_enabled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - ネットワーク推奨リクエストタイムアウト（`settings get global network_recommendation_request_timeout_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオEKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-Fiバウンス遅延の上書き（`settings get global wifi_bounce_delay_override_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、WIFI_BOUNCE_DELAY_OVERRIDE_MS は17273行目）
  - GNSS衛星ブロックリスト（`settings get global gnss_satellite_blocklist`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、GNSS_SATELLITE_BLOCKLIST は19136行目）
  - モックテストにシナリオELを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Bluetooth無効化プロファイル（`settings get global bluetooth_disabled_profiles`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、BLUETOOTH_DISABLED_PROFILES は13194行目）
  - ストレージベンチマーク間隔（`settings get global storage_benchmark_interval`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、STORAGE_BENCHMARK_INTERVAL は14143行目）
  - モックテストにシナリオEMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワークスコアラーアプリ（`settings get global network_scorer_app`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、NETWORK_SCORER_APP は14059行目）
  - 推奨ネットワーク評価キャッシュ有効期限（`settings get global recommended_network_evaluator_cache_expiry_ms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、RECOMMENDED_NETWORK_EVALUATOR_CACHE_EXPIRY_MS は14849行目）
  - モックテストにシナリオENを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - カスタムバグレポートハンドラアプリ（`settings get global custom_bugreport_handler_app`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、CUSTOM_BUGREPORT_HANDLER_APP は13441行目）
  - カスタムバグレポートハンドラユーザー（`settings get global custom_bugreport_handler_user`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、CUSTOM_BUGREPORT_HANDLER_USER は13452行目）
  - モックテストにシナリオEOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - デスクトップモード機能の上書き（`settings get global override_desktop_mode_features`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、DEVELOPMENT_OVERRIDE_DESKTOP_MODE_FEATURES は13676行目）
  - WindowManager表示設定ファイルのパス（`settings get global wm_display_settings_path`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、DEVELOPMENT_WM_DISPLAY_SETTINGS_PATH は13718行目）
  - モックテストにシナリオEPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - モバイル回線でのダウンロード上限（`settings get global download_manager_max_bytes_over_mobile`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、DOWNLOAD_MAX_BYTES_OVER_MOBILE は13805行目）
  - モバイル回線でのダウンロード推奨上限（`settings get global download_manager_recommended_max_bytes_over_mobile`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、DOWNLOAD_RECOMMENDED_MAX_BYTES_OVER_MOBILE は13815行目）
  - モックテストにシナリオEQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワーク推奨パッケージ（`settings get global network_recommendations_package`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、NETWORK_RECOMMENDATIONS_PACKAGE は14823行目）
  - GNSS HAL位置リクエスト期間（`settings get global gnss_hal_location_request_duration_millis`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、GNSS_HAL_LOCATION_REQUEST_DURATION_MILLIS は19148行目）
  - モックテストにシナリオERを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - GNSS生測定のフルトラッキング（`settings get global enable_gnss_raw_meas_full_tracking`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、ENABLE_GNSS_RAW_MEAS_FULL_TRACKING は18990行目）
  - 静止時の位置情報スロットル（`settings get global location_enable_stationary_throttle`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、LOCATION_ENABLE_STATIONARY_THROTTLE は13875行目）
  - モックテストにシナリオESを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - DeviceConfig同期の無効化（`settings get global device_config_sync_disabled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、DEVICE_CONFIG_SYNC_DISABLED は17371行目）
  - キャッシュ済みアプリのフリーザー（`settings get global cached_apps_freezer`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、CACHED_APPS_FREEZER_ENABLED は19034行目。定数名は CACHED_APPS_FREEZER_ENABLED で値が "cached_apps_freezer"）
  - モックテストにシナリオETを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ADB増分インストールの既定（`settings get global enable_adb_incremental_install_default`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）で Settings.Global のキー名を確認、ENABLE_ADB_INCREMENTAL_INSTALL_DEFAULT は31450行目）
  - 連鎖バッテリー帰属（`settings get global chained_battery_attribution_enabled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、CHAINED_BATTERY_ATTRIBUTION_ENABLED は31425行目）
  - モックテストにシナリオEUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - アクティビティ開始ログ（`settings get global activity_starts_logging_enabled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）で Settings.Global のキー名を確認、ACTIVITY_STARTS_LOGGING_ENABLED は14468行目）
  - フォアグラウンドサービス開始ログ（`settings get global foreground_service_starts_logging_enabled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、FOREGROUND_SERVICE_STARTS_LOGGING_ENABLED は14478行目）
  - モックテストにシナリオEVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 蓋の動作（`settings get global lid_behavior`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、LID_BEHAVIOR）
  - 一時アプリのクッキー上限（`settings get global ephemeral_cookie_max_size_bytes`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、EPHEMERAL_COOKIE_MAX_SIZE_BYTES）
  - モックテストにシナリオEWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 一時アプリ機能（`settings get global enable_ephemeral_feature`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、ENABLE_EPHEMERAL_FEATURE）
  - 一時アプリのdexopt（`settings get global instant_app_dexopt_enabled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、INSTANT_APP_DEXOPT_ENABLED）
  - モックテストにシナリオEXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 通知バブル（`settings get global notification_bubbles`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、NOTIFICATION_BUBBLES は13040行目）
  - Bluetoothデバイス種別（`settings get global bluetooth_class_of_device`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、BLUETOOTH_CLASS_OF_DEVICE は13184行目）
  - モックテストにシナリオEYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Dropboxの保持期間（`settings get global dropbox_age_seconds`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、DROPBOX_AGE_SECONDS は15240行目）
  - Dropboxの最大ファイル数（`settings get global dropbox_max_files`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、DROPBOX_MAX_FILES は15249行目）
  - モックテストにシナリオEZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Dropboxのクォータ容量（`settings get global dropbox_quota_kb`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、DROPBOX_QUOTA_KB は15258行目）
  - Dropboxのクォータ割合（`settings get global dropbox_quota_percent`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、DROPBOX_QUOTA_PERCENT は15267行目）
  - モックテストにシナリオFAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Dropboxの予約割合（`settings get global dropbox_reserve_percent`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、DROPBOX_RESERVE_PERCENT は15276行目）
  - 空き容量ログ間隔（`settings get global sys_free_storage_log_interval`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、SYS_FREE_STORAGE_LOG_INTERVAL は15329行目）
  - モックテストにシナリオFBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 空き容量変化の報告しきい値（`settings get global disk_free_change_reporting_threshold`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - ストレージ不足判定の割合（`settings get global sys_storage_threshold_percentage`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオFCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ストレージ不足判定の上限バイト数（`settings get global sys_storage_threshold_max_bytes`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - ストレージ満杯判定のバイト数（`settings get global sys_storage_full_threshold_bytes`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオFDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - UID別CPU電力計測（`settings get global sys_uidcpupower`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - システムトレースデーモン（`settings get global sys_traced`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオFEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - FPS低減係数（`settings get global fps_divisor`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - ディスプレイパネル低電力モード（`settings get global display_panel_lpm`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオFFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ピークリフレッシュレート（`settings get global peak_refresh_rate`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - 最小リフレッシュレート（`settings get global min_refresh_rate`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオFGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 温度警告の表示（`settings get global show_temperature_warning`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、17350行目）
  - USB温度アラームの表示（`settings get global show_usb_temperature_alarm`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、17357行目）
  - モックテストにシナリオFHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - VR用BLASTアダプターの使用（`settings get global use_blast_adapter_vr`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、12402行目）
  - TARE開発者オプションの表示（`settings get global show_tare_developer_options`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、14965行目）
  - モックテストにシナリオFIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 位置情報バックグラウンドスロットルの許可リスト（`settings get global location_background_throttle_package_whitelist`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、12549行目）
  - 位置情報設定を無視できる許可リスト（`settings get global location_ignore_settings_package_whitelist`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、12561行目）
  - モックテストにシナリオFJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - クラッシュダイアログのミュートオプション表示（`settings get global show_mute_in_crash_dialog`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、17590行目）
  - 非表示ランチャーアイコンアプリの表示（`settings get global show_hidden_icon_apps_enabled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、15060行目。定数名 SHOW_HIDDEN_LAUNCHER_ICON_APPS_ENABLED の実キー名）
  - モックテストにシナリオFKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 着信音モード（`settings get global mode_ringer`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認。公式APIリファレンスでも定数値 "mode_ringer" を確認）
  - セキュアFRPモード（`settings get global secure_frp_mode`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上。定数値 "secure_frp_mode" を確認）
  - モックテストにシナリオFLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 低電力モードのスティッキー（`settings get global low_power_sticky`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15449行目）
  - 自動節電モード（`settings get global automatic_power_save_mode`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、15494行目）
  - モックテストにシナリオFMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 低電力モード起動レベルの上限（`settings get global low_power_trigger_level_max`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15577行目）
  - 低電力スタンバイ（`settings get global low_power_standby_enabled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、17933行目）
  - モックテストにシナリオFNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - メンテナンス中の低電力スタンバイ（`settings get global low_power_standby_active_during_maintenance`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、17945行目）
  - バッテリーセーバー定数（`settings get global battery_saver_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、14545行目）
  - モックテストにシナリオFOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワークスコアリングのプロビジョニング状態（`settings get global network_scoring_provisioned`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16152行目）
  - 電源ボタン長押しの動作上書き（`settings get global power_button_very_long_press`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、16683行目）
  - モックテストにシナリオFPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 復号時のパスワード要求（`settings get global require_password_to_decrypt`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、16169行目）
  - セーフブートの禁止（`settings get global safe_boot_disallowed`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、16380行目）
  - モックテストにシナリオFQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 低電力スティッキーの自動無効化レベル（`settings get global low_power_sticky_auto_disable_level`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15459行目）
  - 低電力スティッキーの自動無効化（`settings get global low_power_sticky_auto_disable_enabled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、15469行目）
  - モックテストにシナリオFRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 動的省電力の無効化しきい値（`settings get global dynamic_power_savings_disable_threshold`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、15505行目）
  - 低電力モードのリマインダー（`settings get global low_power_mode_reminder_enabled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、15593行目）
  - モックテストにシナリオFSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - バッテリーセーバーの端末固有定数（`settings get global battery_saver_device_specific_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、14563行目）
  - バッテリーのヒント定数（`settings get global battery_tip_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、14593行目）
  - モックテストにシナリオFTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 低バッテリー音（`settings get global low_battery_sound`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、13360行目）
  - 低バッテリー音のタイムアウト（`settings get global low_battery_sound_timeout`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、17263行目）
  - モックテストにシナリオFUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ロック音（`settings get global lock_sound`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、12041行目）
  - ロック解除音（`settings get global unlock_sound`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、12048行目）
  - モックテストにシナリオFVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 信頼音（`settings get global trusted_sound`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、12056行目）
  - ワイヤレス充電開始音（`settings get global wireless_charging_started_sound`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、12077行目）
  - モックテストにシナリオFWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 充電開始音（`settings get global charging_started_sound`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認、12085行目）
  - カードック音（`settings get global car_dock_sound`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、11999行目）
  - モックテストにシナリオFXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - デスクドック音（`settings get global desk_dock_sound`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名を確認）
  - デスクドック解除音（`settings get global desk_undock_sound`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上）
  - モックテストにシナリオFYを追加
- シェル版のセクション5（開発者向け設定）に1項目を追加
  - カードック解除音（`settings get global car_undock_sound`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名 CAR_UNDOCK_SOUND を確認。カードック音 car_dock_sound の対で、従来は未対応だった）
  - モックテストにシナリオFZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - サイレントモード移行前の着信音レベル（`settings get global zen_mode_ringer_level`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名 ZEN_MODE_RINGER_LEVEL を確認、16028行目）
  - サイレントモード設定のETag（`settings get global zen_mode_config_etag`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、ZEN_MODE_CONFIG_ETAG、16037行目）
  - モックテストにシナリオGAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - サイレントモードの継続時間（`settings get global zen_duration`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名 ZEN_DURATION を確認、17444行目）
  - ユーザーが優先するリフレッシュレート（`settings get global user_preferred_refresh_rate`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、USER_PREFERRED_REFRESH_RATE、17485行目）
  - モックテストにシナリオGBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - スタイラスの使用履歴（`settings get global stylus_ever_used`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名 STYLUS_EVER_USED を確認、17975行目）
  - 自動入力のログレベル（`settings get global autofill_logging_level`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、AUTOFILL_LOGGING_LEVEL、17949行目）
  - モックテストにシナリオGCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 自動入力のパーティション上限（`settings get global autofill_max_partitions_size`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）で Settings.Global のキー名 AUTOFILL_MAX_PARTITIONS_SIZE を確認、16557行目）
  - 自動入力の表示データセット上限（`settings get global autofill_max_visible_datasets`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、AUTOFILL_MAX_VISIBLE_DATASETS、16566行目）
  - モックテストにシナリオGDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 自動入力の互換モード許可パッケージ（`settings get global autofill_compat_mode_allowed_packages`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java で Settings.Global のキー名 AUTOFILL_COMPAT_MODE_ALLOWED_PACKAGES を確認）
  - 署名済み設定のバージョン（`settings get global signed_config_version`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、SIGNED_CONFIG_VERSION）
  - モックテストにシナリオGEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - CDMAセルブロードキャストSMS（`settings get global cdma_cell_broadcast_sms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）で Settings.Global のキー名 CDMA_CELL_BROADCAST_SMS を確認、12207行目）
  - CDMA加入モード（`settings get global subscription_mode`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、CDMA_SUBSCRIPTION_MODE、12225行目）
  - モックテストにシナリオGFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - CDMAローミングモード（`settings get global roaming_settings`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）で Settings.Global のキー名 CDMA_ROAMING_MODE を確認、12217行目）
  - MDC初期接続の最大リトライ回数（`settings get global mdc_initial_max_retry`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、MDC_INITIAL_MAX_RETRY、12277行目）
  - モックテストにシナリオGGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ネットワークウォッチリストの最終レポート時刻（`settings get global network_watchlist_last_report_time`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（e/os ミラー）で Settings.Global のキー名 NETWORK_WATCHLIST_LAST_REPORT_TIME を確認）
  - Wi-Fiスループットのバッジしきい値（`settings get global wifi_badging_thresholds`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、WIFI_BADGING_THRESHOLDS）
  - モックテストにシナリオGHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Wi-FiディスプレイのWPS設定（`settings get global wifi_display_wps_config`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）で Settings.Global のキー名 WIFI_DISPLAY_WPS_CONFIG を確認、13286行目）
  - Wi-Fi移行の完了状態（`settings get global wifi_migration_completed`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、WIFI_MIGRATION_COMPLETED、13421行目）
  - モックテストにシナリオGIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - eSIMの既定SM-DP+サーバー（`settings get global default_sm_dp_plus`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java の Settings.Global のキー名 DEFAULT_SM_DP_PLUS を実ファイルで確認）
  - eUICC UIを表示する国コード一覧（`settings get global euicc_supported_countries`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、EUICC_SUPPORTED_COUNTRIES）
  - モックテストにシナリオGJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - eUICC UIを表示しない国コード一覧（`settings get global euicc_unsupported_countries`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java の Settings.Global のキー名 EUICC_UNSUPPORTED_COUNTRIES を実ファイルで確認、12345行目）
  - キャリアアプリの許可リスト（`settings get global carrier_app_whitelist`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、CARRIER_APP_WHITELIST、13127行目）
  - モックテストにシナリオGKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - マルチSIM音声通話の既定回線（`settings get global multi_sim_voice_call`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java の Settings.Global のキー名 MULTI_SIM_VOICE_CALL_SUBSCRIPTION を実ファイルで確認、17205行目）
  - マルチSIM SMSの既定回線（`settings get global multi_sim_sms`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、MULTI_SIM_SMS_SUBSCRIPTION、17228行目）
  - モックテストにシナリオGLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - マルチSIMデータ通信の既定回線（`settings get global multi_sim_data_call`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java の Settings.Global のキー名 MULTI_SIM_DATA_CALL_SUBSCRIPTION を実ファイルで確認、17221行目）
  - マルチSIM音声通話の確認表示（`settings get global multi_sim_voice_prompt`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、MULTI_SIM_VOICE_PROMPT、17214行目）
  - モックテストにシナリオGMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 完全接続への遷移後の接続イベント消費時間（`settings get global inet_condition_debounce_up_delay`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）の Settings.Global のキー名 INET_CONDITION_DEBOUNCE_UP_DELAY を実ファイルで確認、27077行目）
  - 部分接続への遷移後の接続イベント消費時間（`settings get global inet_condition_debounce_down_delay`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、INET_CONDITION_DEBOUNCE_DOWN_DELAY、27096行目）
  - モックテストにシナリオGNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 証明書ピニング更新コンテンツURL（`settings get global cert_pin_content_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー名 CERT_PIN_UPDATE_CONTENT_URL を実ファイルで確認、15791行目）
  - 証明書ピニング更新メタデータURL（`settings get global cert_pin_metadata_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、CERT_PIN_UPDATE_METADATA_URL、15798行目）
  - モックテストにシナリオGOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - タイムゾーン情報更新コンテンツURL（`settings get global tzinfo_content_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー名 TZINFO_UPDATE_CONTENT_URL を実ファイルで確認、15733行目）
  - タイムゾーン情報更新メタデータURL（`settings get global tzinfo_metadata_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、TZINFO_UPDATE_METADATA_URL、15740行目）
  - モックテストにシナリオGPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - SELinux更新コンテンツURL（`settings get global selinux_content_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）の Settings.Global のキー名 SELINUX_UPDATE_CONTENT_URL を実ファイルで確認、15747行目）
  - SELinux更新メタデータURL（`settings get global selinux_metadata_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、SELINUX_UPDATE_METADATA_URL、15754行目）
  - モックテストにシナリオGQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - SMS短縮コード更新コンテンツURL（`settings get global sms_short_codes_content_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）の Settings.Global のキー名 SMS_SHORT_CODES_UPDATE_CONTENT_URL を実ファイルで確認、15761行目）
  - SMS短縮コード更新メタデータURL（`settings get global sms_short_codes_metadata_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、SMS_SHORT_CODES_UPDATE_METADATA_URL、15769行目）
  - モックテストにシナリオGRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - APNデータベース更新コンテンツURL（`settings get global apn_db_content_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）の Settings.Global のキー名 APN_DB_UPDATE_CONTENT_URL を実ファイルで確認、15777行目）
  - APNデータベース更新メタデータURL（`settings get global apn_db_metadata_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、APN_DB_UPDATE_METADATA_URL、15784行目）
  - モックテストにシナリオGSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 言語識別更新コンテンツURL（`settings get global lang_id_content_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）の Settings.Global のキー名 LANG_ID_UPDATE_CONTENT_URL を実ファイルで確認、15821行目）
  - 言語識別更新メタデータURL（`settings get global lang_id_metadata_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、LANG_ID_UPDATE_METADATA_URL、15828行目）
  - モックテストにシナリオGTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - Intent Firewall更新コンテンツURL（`settings get global intent_firewall_content_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）の Settings.Global のキー名 INTENT_FIREWALL_UPDATE_CONTENT_URL を実ファイルで確認、15805行目）
  - Intent Firewall更新メタデータURL（`settings get global intent_firewall_metadata_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、INTENT_FIREWALL_UPDATE_METADATA_URL、15813行目）
  - モックテストにシナリオGUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - スマート選択更新コンテンツURL（`settings get global smart_selection_content_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）の Settings.Global のキー名 SMART_SELECTION_UPDATE_CONTENT_URL を実ファイルで確認、15835行目）
  - スマート選択更新メタデータURL（`settings get global smart_selection_metadata_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、SMART_SELECTION_UPDATE_METADATA_URL、15843行目）
  - モックテストにシナリオGVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 会話アクション更新コンテンツURL（`settings get global conversation_actions_content_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）の Settings.Global のキー名 CONVERSATION_ACTIONS_UPDATE_CONTENT_URL を実ファイルで確認、15851行目）
  - 会話アクション更新メタデータURL（`settings get global conversation_actions_metadata_url`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、CONVERSATION_ACTIONS_UPDATE_METADATA_URL、15859行目）
  - モックテストにシナリオGWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - SELinux強制状態（`settings get global selinux_status`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android14-release）の Settings.Global のキー名 SELINUX_STATUS を実ファイルで確認、15867行目。1=enforcing／0=permissive）
  - ユーザーが無効化したHDRフォーマット（`settings get global user_disabled_hdr_formats`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、USER_DISABLED_HDR_FORMATS、15961行目）
  - モックテストにシナリオGXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ウィンドウポリシー制御（`settings get global policy_control`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー名 POLICY_CONTROL を実ファイルで確認、15905行目）
  - ユーザーが無効化したHDRフォーマットの許可（`settings get global are_user_disabled_hdr_formats_allowed`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、ARE_USER_DISABLED_HDR_FORMATS_ALLOWED、15980行目。1=無効化したフォーマットもアプリへ報告／0=報告しない）
  - モックテストにシナリオGYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ブロックされたスライス（`settings get global blocked_slices`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー名 BLOCKED_SLICES を実ファイルで確認、15924行目）
  - HDR変換モード（`settings get global hdr_conversion_mode`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、HDR_CONVERSION_MODE、16119行目）
  - モックテストにシナリオGZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - ユーザーが優先する解像度の高さ（`settings get global user_preferred_resolution_height`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー名 USER_PREFERRED_RESOLUTION_HEIGHT を実ファイルで確認、16095行目）
  - ユーザーが優先する解像度の幅（`settings get global user_preferred_resolution_width`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、USER_PREFERRED_RESOLUTION_WIDTH、16106行目）
  - モックテストにシナリオHAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - エンコードサラウンド出力（`settings get global encoded_surround_output`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー名 ENCODED_SURROUND_OUTPUT を実ファイルで確認、15687行目）
  - エンコードサラウンド出力の有効フォーマット（`settings get global encoded_surround_output_enabled_formats`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、ENCODED_SURROUND_OUTPUT_ENABLED_FORMATS、15699行目）
  - モックテストにシナリオHBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 安全音量の状態（`settings get global audio_safe_volume_state`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー名 AUDIO_SAFE_VOLUME_STATE を実ファイルで確認、15707行目）
  - 安全聴取の現在CSD値（`settings get global audio_safe_csd_current_value`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、AUDIO_SAFE_CSD_CURRENT_VALUE、15714行目）
  - モックテストにシナリオHCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 安全聴取の次回CSD警告（`settings get global audio_safe_csd_next_warning`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー AUDIO_SAFE_CSD_NEXT_WARNING を実ファイルで確認、15720行目）
  - 安全聴取のCSD線量記録（`settings get global audio_safe_csd_dose_records`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、AUDIO_SAFE_CSD_DOSE_RECORDS、15726行目）
  - モックテストにシナリオHDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 位置情報アクセス確認の間隔（`settings get global location_access_check_interval_millis`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー LOCATION_ACCESS_CHECK_INTERVAL_MILLIS を実ファイルで確認、10958行目）
  - 位置情報アクセス確認の遅延（`settings get global location_access_check_delay_millis`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、LOCATION_ACCESS_CHECK_DELAY_MILLIS、10976行目）
  - モックテストにシナリオHEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 設定のPSD API使用（`settings get global settings_use_psd_api`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー SETTINGS_USE_PSD_API を実ファイルで確認、12823行目）
  - 設定の外部プロバイダAPI使用（`settings get global settings_use_external_provider_api`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、SETTINGS_USE_EXTERNAL_PROVIDER_API、12830行目）
  - モックテストにシナリオHFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - アプリ整合性検証のタイムアウト（`settings get global app_integrity_verification_timeout`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー APP_INTEGRITY_VERIFICATION_TIMEOUT を実ファイルで確認、12889行目）
  - ルールプロバイダの整合性検証（`settings get global verify_integrity_for_rule_provider`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、INTEGRITY_CHECK_INCLUDES_RULE_PROVIDER、12922行目）
  - モックテストにシナリオHGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - デバイスプロビジョニング時のモバイルデータ（`settings get global device_provisioning_mobile_data`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー DEVICE_PROVISIONING_MOBILE_DATA_ENABLED を実ファイルで確認、12473行目）
  - クイック設定のメディア表示（`settings get global qs_media_controls`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、SHOW_MEDIA_ON_QUICK_SETTINGS、12522行目）
  - モックテストにシナリオHHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 異常検出設定（`settings get global anomaly_config`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー ANOMALY_CONFIG を実ファイルで確認、14635行目）
  - 異常検出設定のバージョン（`settings get global anomaly_config_version`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、ANOMALY_CONFIG_VERSION、14627行目）
  - モックテストにシナリオHIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - アクティビティマネージャ定数（`settings get global activity_manager_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー ACTIVITY_MANAGER_CONSTANTS を実ファイルで確認、14459行目）
  - アプリ操作定数（`settings get global app_ops_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、APP_OPS_CONSTANTS、14509行目）
  - モックテストにシナリオHJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 電源管理定数（`settings get global power_manager_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー POWER_MANAGER_CONSTANTS を実ファイルで確認、14741行目）
  - ショートカット管理定数（`settings get global shortcut_manager_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、SHORTCUT_MANAGER_CONSTANTS、14767行目）
  - モックテストにシナリオHKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - テキスト分類定数（`settings get global text_classifier_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー TEXT_CLASSIFIER_CONSTANTS を実ファイルで確認、14822行目）
  - バッテリー統計定数（`settings get global battery_stats_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、BATTERY_STATS_CONSTANTS、14847行目）
  - モックテストにシナリオHLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 同期管理定数（`settings get global sync_manager_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー SYNC_MANAGER_CONSTANTS を実ファイルで確認、14858行目）
  - フォアグラウンドブロードキャスト定数（`settings get global bcast_fg_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、BROADCAST_FG_CONSTANTS、14878行目）
  - モックテストにシナリオHMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - バックグラウンドブロードキャスト定数（`settings get global bcast_bg_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー BROADCAST_BG_CONSTANTS を実ファイルで確認、14889行目）
  - オフロードブロードキャスト定数（`settings get global bcast_offload_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、BROADCAST_OFFLOAD_CONSTANTS、14900行目）
  - モックテストにシナリオHNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - TAREアラーム管理定数（`settings get global tare_alarm_manager_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー TARE_ALARM_MANAGER_CONSTANTS を実ファイルで確認、14974行目）
  - TAREジョブスケジューラ定数（`settings get global tare_job_scheduler_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、TARE_JOB_SCHEDULER_CONSTANTS、14983行目）
  - モックテストにシナリオHOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - アプリバインディング定数（`settings get global app_binding_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー APP_BINDING_CONSTANTS を実ファイルで確認、14486行目）
  - 異常検出定数（`settings get global anomaly_detection_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、ANOMALY_DETECTION_CONSTANTS、14619行目）
  - モックテストにシナリオHPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加
  - 常時表示定数（`settings get global always_on_display_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）の Settings.Global のキー ALWAYS_ON_DISPLAY_CONSTANTS を実ファイルで確認、14655行目）
  - デバイスポリシー定数（`settings get global device_policy_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（同上、DEVICE_POLICY_CONSTANTS、14785行目）
  - モックテストにシナリオHQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - モックロケーションの許可（`settings get secure mock_location`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ALLOW_MOCK_LOCATION を実ファイルで確認、6928行目。現行では使われなくなった設定である旨も表示に明記）
  - 提供元不明アプリのインストール許可（`settings get secure install_non_market_apps`）：許可（1）の場合は「検出あり」に分類し、不許可（0）の場合は「検出なし」（同上、INSTALL_NON_MARKET_APPS、7536行目）
  - モックテストにシナリオHRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 有効なユーザー補助サービス（`settings get secure enabled_accessibility_services`）：値がある場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ENABLED_ACCESSIBILITY_SERVICES を実ファイルで確認、7989行目）
  - 有効な通知リスナー（`settings get secure enabled_notification_listeners`）：値がある場合は「検出あり」に分類し、未設定の場合は「検出なし」（同上、ENABLED_NOTIFICATION_LISTENERS、9841行目）
  - モックテストにシナリオHSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 既定の入力方法（`settings get secure default_input_method`）：値がある場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP の Settings.java（android-14.0.0_r1）で Settings.Secure のキー DEFAULT_INPUT_METHOD を実ファイルで確認、7112行目）
  - 有効な入力方法（`settings get secure enabled_input_methods`）：値がある場合は「検出あり」に分類し、未設定の場合は「検出なし」（同上、ENABLED_INPUT_METHODS、7456行目）
  - モックテストにシナリオHTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 音声対話サービス（`settings get secure voice_interaction_service`）：値がある場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP の CTS ソース RecognitionServiceMicIndicatorTest.java で Settings.Secure のキー VOICE_INTERACTION_SERVICE = "voice_interaction_service" を確認）
  - 音声認識サービス（`settings get secure voice_recognition_service`）：値がある場合は「検出あり」に分類し、未設定の場合は「検出なし」（同上、VOICE_RECOGNITION_SERVICE = "voice_recognition_service"）
  - モックテストにシナリオHUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 自動入力サービス（`settings get secure autofill_service`）：値がある場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）7203行目で Settings.Secure のキー AUTOFILL_SERVICE = "autofill_service" を確認）
  - 選択中のスペルチェッカー（`settings get secure selected_spell_checker`）：値がある場合は「検出あり」に分類し、未設定の場合は「検出なし」（同9149行目、SELECTED_SPELL_CHECKER = "selected_spell_checker"）
  - モックテストにシナリオHVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ユーザー補助の有効状態（`settings get secure accessibility_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）7896行目で Settings.Secure のキー ACCESSIBILITY_ENABLED = "accessibility_enabled" を確認）
  - タッチ探索の有効状態（`settings get secure touch_exploration_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同7983行目、TOUCH_EXPLORATION_ENABLED = "touch_exploration_enabled"）
  - モックテストにシナリオHWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 画面拡大の有効状態（`settings get secure accessibility_display_magnification_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）8180行目で Settings.Secure のキー ACCESSIBILITY_DISPLAY_MAGNIFICATION_ENABLED = "accessibility_display_magnification_enabled" を確認）
  - 色反転の有効状態（`settings get secure accessibility_display_inversion_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同8394行目、ACCESSIBILITY_DISPLAY_INVERSION_ENABLED = "accessibility_display_inversion_enabled"）
  - モックテストにシナリオHXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 高コントラスト文字の有効状態（`settings get secure high_text_contrast_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）8159行目で Settings.Secure のキー ACCESSIBILITY_HIGH_TEXT_CONTRAST_ENABLED = "high_text_contrast_enabled" を確認）
  - 字幕表示の有効状態（`settings get secure accessibility_captioning_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同8275行目、ACCESSIBILITY_CAPTIONING_ENABLED = "accessibility_captioning_enabled"）
  - モックテストにシナリオHYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 色覚補正の有効状態（`settings get secure accessibility_display_daltonizer_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）8414行目で Settings.Secure のキー ACCESSIBILITY_DISPLAY_DALTONIZER_ENABLED = "accessibility_display_daltonizer_enabled" を確認）
  - 自動クリックの有効状態（`settings get secure accessibility_autoclick_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同8442行目、ACCESSIBILITY_AUTOCLICK_ENABLED = "accessibility_autoclick_enabled"）
  - モックテストにシナリオHZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 大きなポインターアイコンの有効状態（`settings get secure accessibility_large_pointer_icon`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）8464行目で Settings.Secure のキー ACCESSIBILITY_LARGE_POINTER_ICON = "accessibility_large_pointer_icon" を確認。0=false／1=true の明記あり）
  - ナビゲーションバー画面拡大の有効状態（`settings get secure accessibility_display_magnification_navbar_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同8196行目、ACCESSIBILITY_DISPLAY_MAGNIFICATION_NAVBAR_ENABLED = "accessibility_display_magnification_navbar_enabled"）
  - モックテストにシナリオIAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 画面拡大の常時オンの有効状態（`settings get secure accessibility_magnification_always_on_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）11277行目で Settings.Secure のキー ACCESSIBILITY_MAGNIFICATION_ALWAYS_ON_ENABLED = "accessibility_magnification_always_on_enabled" を確認）
  - 画面拡大の入力追従の有効状態（`settings get secure accessibility_magnification_follow_typing_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同11284行目、ACCESSIBILITY_MAGNIFICATION_FOLLOW_TYPING_ENABLED = "accessibility_magnification_follow_typing_enabled"）
  - モックテストにシナリオIBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 画面拡大ジョイスティックの有効状態（`settings get secure accessibility_magnification_joystick_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）11291行目で Settings.Secure のキー ACCESSIBILITY_MAGNIFICATION_JOYSTICK_ENABLED = "accessibility_magnification_joystick_enabled" を確認）
  - フローティングメニューのフェードの有効状態（`settings get secure accessibility_floating_menu_fade_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同11389行目、ACCESSIBILITY_FLOATING_MENU_FADE_ENABLED = "accessibility_floating_menu_fade_enabled"）
  - モックテストにシナリオICを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ウィンドウ画面拡大プロンプト表示の有効状態（`settings get secure accessibility_show_window_magnification_prompt`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）11314行目で Settings.Secure のキー ACCESSIBILITY_SHOW_WINDOW_MAGNIFICATION_PROMPT = "accessibility_show_window_magnification_prompt" を確認）
  - フローティングメニュー移行ツールチップ表示の有効状態（`settings get secure accessibility_floating_menu_migration_tooltip_prompt`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同11410行目、ACCESSIBILITY_FLOATING_MENU_MIGRATION_TOOLTIP_PROMPT = "accessibility_floating_menu_migration_tooltip_prompt"）
  - モックテストにシナリオIDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面でのユーザー補助ショートカットの有効状態（`settings get secure accessibility_shortcut_on_lock_screen`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）7910行目で Settings.Secure のキー ACCESSIBILITY_SHORTCUT_ON_LOCK_SCREEN = "accessibility_shortcut_on_lock_screen" を確認）
  - ユーザー補助ショートカットダイアログの表示済み状態（`settings get secure accessibility_shortcut_dialog_shown`）：表示済み（1）の場合は「検出あり」に分類し、未表示（0）の場合は「検出なし」（同7918行目、ACCESSIBILITY_SHORTCUT_DIALOG_SHOWN = "accessibility_shortcut_dialog_shown"）
  - モックテストにシナリオIEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ユーザー補助ショートカットダイアログのタイムアウト制限スキップ状態（`settings get secure skip_accessibility_shortcut_dialog_timeout_restriction`）：スキップ（1）の場合は「検出あり」に分類し、スキップしない（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）7928行目で Settings.Secure のキー SKIP_ACCESSIBILITY_SHORTCUT_DIALOG_TIMEOUT_RESTRICTION = "skip_accessibility_shortcut_dialog_timeout_restriction" を確認）
  - 高コントラストテキストの有効状態（`settings get secure high_text_contrast_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同8159行目、ACCESSIBILITY_HIGH_TEXT_CONTRAST_ENABLED = "high_text_contrast_enabled"）
  - モックテストにシナリオIFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ユーザー補助ショートカットの対象サービス（`settings get secure accessibility_shortcut_target_service`）：設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）7944行目で Settings.Secure のキー ACCESSIBILITY_SHORTCUT_TARGET_SERVICE = "accessibility_shortcut_target_service" を確認）
  - ユーザー補助ボタンの対象（`settings get secure accessibility_button_targets`）：設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同7967行目、ACCESSIBILITY_BUTTON_TARGETS = "accessibility_button_targets"）
  - モックテストにシナリオIGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ウィンドウ画面拡大の斜めスクロール許可状態（`settings get secure accessibility_allow_diagonal_scrolling`）：許可（1）の場合は「検出あり」に分類し、許可しない（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）8230行目で Settings.Secure のキー ACCESSIBILITY_ALLOW_DIAGONAL_SCROLLING = "accessibility_allow_diagonal_scrolling" を確認）
  - フォントスケーリングの変更済み状態（`settings get secure accessibility_font_scaling_has_been_changed`）：変更済み（1）の場合は「検出あり」に分類し、未変更（0）の場合は「検出なし」（同8403行目、ACCESSIBILITY_FONT_SCALING_HAS_BEEN_CHANGED = "accessibility_font_scaling_has_been_changed"）
  - モックテストにシナリオIHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 物理キーボード接続時のIME表示状態（`settings get secure show_ime_with_hard_keyboard`）：表示（1）の場合は「検出あり」に分類し、表示しない（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）7475行目で Settings.Secure のキー SHOW_IME_WITH_HARD_KEYBOARD = "show_ime_with_hard_keyboard" を確認）
  - スタイラスボタンの有効状態（`settings get secure stylus_buttons_enabled`）：設定あり（1）の場合は「検出あり」に分類し、設定なし（0）の場合は「検出なし」（同7486行目、STYLUS_BUTTONS_ENABLED = "stylus_buttons_enabled"）
  - モックテストにシナリオIIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - スタイラス手書き入力の有効状態（`settings get secure stylus_handwriting_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）7162行目で Settings.Secure のキー STYLUS_HANDWRITING_ENABLED = "stylus_handwriting_enabled" を確認）
  - ダブルタップで画面を起こす設定（`settings get secure double_tap_to_wake`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同10053行目、DOUBLE_TAP_TO_WAKE = "double_tap_to_wake"）
  - モックテストにシナリオIJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ウェイクジェスチャーの有効状態（`settings get secure wake_gesture_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）9301行目で Settings.Secure のキー WAKE_GESTURE_ENABLED = "wake_gesture_enabled" を確認）
  - ドーズ（Doze）の有効状態（`settings get secure doze_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同9309行目、DOZE_ENABLED = "doze_enabled"）
  - モックテストにシナリオIKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - スクリーンセーバーの有効状態（`settings get secure screensaver_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー SCREENSAVER_ENABLED = "screensaver_enabled" を確認）
  - ドック接続時のスクリーンセーバー自動起動（`settings get secure screensaver_activate_on_dock`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 SCREENSAVER_ACTIVATE_ON_DOCK = "screensaver_activate_on_dock"）
  - モックテストにシナリオILを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - スリープ時のスクリーンセーバー自動起動（`settings get secure screensaver_activate_on_sleep`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー SCREENSAVER_ACTIVATE_ON_SLEEP = "screensaver_activate_on_sleep" を確認）
  - アシストジェスチャーの有効状態（`settings get secure assist_gesture_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 ASSIST_GESTURE_ENABLED = "assist_gesture_enabled"）
  - モックテストにシナリオIMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 片手モードの有効状態（`settings get secure one_handed_mode_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java 9488行目で Settings.Secure のキー ONE_HANDED_MODE_ENABLED = "one_handed_mode_enabled" を確認）
  - 通知履歴の有効状態（`settings get secure notification_history_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同10776行目、NOTIFICATION_HISTORY_ENABLED = "notification_history_enabled"。値1=有効／0=無効の明記あり）
  - モックテストにシナリオINを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - バックアップの有効状態（`settings get secure backup_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java 8884行目で Settings.Secure のキー BACKUP_ENABLED = "backup_enabled" を確認。int 0=無効／1=有効の明記あり）
  - スペルチェッカーの有効状態（`settings get secure spell_checker_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同9171行目、SPELL_CHECKER_ENABLED = "spell_checker_enabled"）
  - モックテストにシナリオIOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 充電音の有効状態（`settings get secure charging_sounds_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java 8061行目で Settings.Secure のキー CHARGING_SOUNDS_ENABLED = "charging_sounds_enabled" を確認）
  - 充電バイブレーションの有効状態（`settings get secure charging_vibration_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同8068行目、CHARGING_VIBRATION_ENABLED = "charging_vibration_enabled"）
  - モックテストにシナリオIPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - アダプティブスリープの有効状態（`settings get secure adaptive_sleep`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java 6873行目で Settings.Secure のキー ADAPTIVE_SLEEP = "adaptive_sleep" を確認）
  - 電源メニューのバグレポート表示（`settings get secure bugreport_in_power_menu`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同6896行目、BUGREPORT_IN_POWER_MENU = "bugreport_in_power_menu"）
  - モックテストにシナリオIQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - オンデバイス字幕の有効状態（`settings get secure odi_captions_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java 7036行目で Settings.Secure のキー ODI_CAPTIONS_ENABLED = "odi_captions_enabled" を確認）
  - グローバルアクションパネルの有効状態（`settings get secure global_actions_panel_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同8023行目、GLOBAL_ACTIONS_PANEL_ENABLED = "global_actions_panel_enabled"）
  - モックテストにシナリオIRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 緊急ジェスチャーの有効状態（`settings get secure emergency_gesture_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java 10082行目で Settings.Secure のキー EMERGENCY_GESTURE_ENABLED = "emergency_gesture_enabled" を確認）
  - 緊急ジェスチャー音の有効状態（`settings get secure emergency_gesture_sound_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同10089行目、EMERGENCY_GESTURE_SOUND_ENABLED = "emergency_gesture_sound_enabled"）
  - モックテストにシナリオISを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - カメラリフトトリガーの有効状態（`settings get secure camera_lift_trigger_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java 10134行目で Settings.Secure のキー CAMERA_LIFT_TRIGGER_ENABLED = "camera_lift_trigger_enabled" を確認）
  - 顔認証のロック画面での有効状態（`settings get secure face_unlock_keyguard_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同10165行目、FACE_UNLOCK_KEYGUARD_ENABLED = "face_unlock_keyguard_enabled"）
  - モックテストにシナリオITを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面での通知表示（`settings get secure lock_screen_show_notifications`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java 9937行目で Settings.Secure のキー LOCK_SCREEN_SHOW_NOTIFICATIONS = "lock_screen_show_notifications" を確認）
  - ロック画面でのプライベート通知表示の許可（`settings get secure lock_screen_allow_private_notifications`）：許可（1）の場合は「検出あり」に分類し、不許可（0）の場合は「検出なし」（同7785行目、LOCK_SCREEN_ALLOW_PRIVATE_NOTIFICATIONS = "lock_screen_allow_private_notifications"）
  - モックテストにシナリオIUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面でのQRコードスキャナー表示（`settings get secure lock_screen_show_qr_code_scanner`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java 10732行目で Settings.Secure のキー LOCK_SCREEN_SHOW_QR_CODE_SCANNER = "lock_screen_show_qr_code_scanner" を確認）
  - ロック画面でのウォレット表示（`settings get secure lockscreen_show_wallet`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同10701行目、LOCKSCREEN_SHOW_WALLET = "lockscreen_show_wallet"）
  - モックテストにシナリオIVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面でのサイレント通知表示（`settings get secure lock_screen_show_silent_notifications`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java 9948行目で Settings.Secure のキー LOCK_SCREEN_SHOW_SILENT_NOTIFICATIONS = "lock_screen_show_silent_notifications" を確認）
  - ロック画面での簡易ホームコントロールの認証なし使用（`settings get secure lockscreen_allow_trivial_controls`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同10693行目、LOCKSCREEN_ALLOW_TRIVIAL_CONTROLS = "lockscreen_allow_trivial_controls"）
  - モックテストにシナリオIWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面でのホームコントロール表示（`settings get secure lockscreen_show_controls`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー LOCKSCREEN_SHOW_CONTROLS = "lockscreen_show_controls" を確認）
  - ロック中の電源メニューコンテンツ表示（`settings get secure power_menu_locked_show_content`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 POWER_MENU_LOCKED_SHOW_CONTENT = "power_menu_locked_show_content"）
  - モックテストにシナリオIXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 常時表示（アンビエント表示）の有効状態（`settings get secure doze_always_on`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー DOZE_ALWAYS_ON = "doze_always_on" を確認）
  - ハッシュジェスチャーの使用履歴（`settings get secure hush_gesture_used`）：使用済み（1）の場合は「検出あり」に分類し、未使用（0）の場合は「検出なし」（同 HUSH_GESTURE_USED = "hush_gesture_used"、BOOLEAN_VALIDATOR）
  - モックテストにシナリオIYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 持ち上げ時のドーズ表示（`settings get secure doze_pulse_on_pick_up`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー DOZE_PICK_UP_GESTURE = "doze_pulse_on_pick_up" を確認、9327行目）
  - タップジェスチャーでのドーズ表示（`settings get secure doze_tap_gesture`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 DOZE_TAP_SCREEN_GESTURE = "doze_tap_gesture"、9348行目）
  - モックテストにシナリオIZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ダブルタップでのドーズ表示（`settings get secure doze_pulse_on_double_tap`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）で Settings.Secure のキー DOZE_DOUBLE_TAP_GESTURE = "doze_pulse_on_double_tap" を確認、9341行目）
  - 画面を起こすジェスチャーでのドーズ表示（`settings get secure doze_wake_screen_gesture`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 DOZE_WAKE_LOCK_SCREEN_GESTURE = "doze_wake_screen_gesture"、9355行目）
  - モックテストにシナリオJAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 長押しでのドーズ表示（`settings get secure doze_pulse_on_long_press`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）で Settings.Secure のキー DOZE_PULSE_ON_LONG_PRESS = "doze_pulse_on_long_press" を確認、9334行目）
  - 画面表示を起こすジェスチャーでのドーズ表示（`settings get secure doze_wake_display_gesture`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 DOZE_WAKE_DISPLAY_GESTURE = "doze_wake_display_gesture"、9363行目）
  - モックテストにシナリオJBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - クイックピックアップでのドーズ表示（`settings get secure doze_quick_pickup_gesture`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー DOZE_QUICK_PICKUP_GESTURE = "doze_quick_pickup_gesture" を確認、9370行目）
  - 通知バッジ表示（`settings get secure notification_badging`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 NOTIFICATION_BADGING = "notification_badging"、値は boolean（1 or 0）の明記あり、10766行目）
  - モックテストにシナリオJCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - サイレンスジェスチャー（`settings get secure silence_gesture`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）で Settings.Secure のキー SILENCE_GESTURE = "silence_gesture" を確認、9412行目）
  - カメラのダブルツイスト切り替え（`settings get secure camera_double_twist_to_flip_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 CAMERA_DOUBLE_TWIST_TO_FLIP_ENABLED = "camera_double_twist_to_flip_enabled"、10124行目）
  - モックテストにシナリオJDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - コンテンツキャプチャ（`settings get secure content_capture_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）で Settings.Secure のキー CONTENT_CAPTURE_ENABLED = "content_capture_enabled" を確認、7306行目、型は int で 0=無効／1=有効の明記あり）
  - 通知バブル表示（`settings get secure notification_bubbles`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 NOTIFICATION_BUBBLES = "notification_bubbles"、10798行目、値は boolean（1 or 0）の明記あり）
  - モックテストにシナリオJEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 通話中通知（`settings get secure in_call_notification_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android14-release）で Settings.Secure のキー IN_CALL_NOTIFICATION_ENABLED = "in_call_notification_enabled" を確認、8118行目、値は boolean（1 or 0）の明記あり）
  - 通知スヌーズ表示（`settings get secure show_notification_snooze`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 SHOW_NOTIFICATION_SNOOZE = "show_notification_snooze"、9969行目、型は int で 0=false／1=true の明記あり）
  - モックテストにシナリオJFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - トラックパッドの戻るジェスチャー（`settings get secure trackpad_gesture_back_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（aosp-mirror main）で Settings.Secure のキー TRACKPAD_GESTURE_BACK_ENABLED = "trackpad_gesture_back_enabled" を確認、12173行目、型は int で 0=false／1=true の明記あり）
  - トラックパッドのホームジェスチャー（`settings get secure trackpad_gesture_home_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 TRACKPAD_GESTURE_HOME_ENABLED = "trackpad_gesture_home_enabled"、12181行目、型は int で 0=false／1=true の明記あり）
  - モックテストにシナリオJGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - トラックパッドの概要ジェスチャー（`settings get secure trackpad_gesture_overview_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（aosp-mirror main）で Settings.Secure のキー TRACKPAD_GESTURE_OVERVIEW_ENABLED = "trackpad_gesture_overview_enabled" を確認、12189行目、型は int で 0=false／1=true の明記あり）
  - トラックパッドの通知ジェスチャー（`settings get secure trackpad_gesture_notification_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 TRACKPAD_GESTURE_NOTIFICATION_ENABLED = "trackpad_gesture_notification_enabled"、12197行目、型は int で 0=false／1=true の明記あり）
  - モックテストにシナリオJHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - アシストへの画面コンテキスト送信（`settings get secure assist_structure_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（aosp-mirror main）で Settings.Secure のキー ASSIST_STRUCTURE_ENABLED = "assist_structure_enabled" を確認、10660行目）
  - アシストへのスクリーンショット送信（`settings get secure assist_screenshot_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 ASSIST_SCREENSHOT_ENABLED = "assist_screenshot_enabled"、10669行目）
  - モックテストにシナリオJIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - アシストへの画面送信の開示表示（`settings get secure assist_disclosure_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ASSIST_DISCLOSURE_ENABLED = "assist_disclosure_enabled" を確認、9775行目）
  - 拡張音声プライバシー（`settings get secure enhanced_voice_privacy_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 ENHANCED_VOICE_PRIVACY_ENABLED = "enhanced_voice_privacy_enabled"、8856行目）
  - モックテストにシナリオJJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - アシストジェスチャーによるアラート消音（`settings get secure assist_gesture_silence_alerts_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ASSIST_GESTURE_SILENCE_ALERTS_ENABLED = "assist_gesture_silence_alerts_enabled" を確認、10405行目）
  - アシストジェスチャーによる画面復帰（`settings get secure assist_gesture_wake_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 ASSIST_GESTURE_WAKE_ENABLED = "assist_gesture_wake_enabled"、10414行目）
  - モックテストにシナリオJKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - アシストのタッチジェスチャー（`settings get secure assist_touch_gesture_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ASSIST_TOUCH_GESTURE_ENABLED = "assist_touch_gesture_enabled" を確認、10433行目）
  - ホームボタン長押しによるアシスト起動（`settings get secure assist_long_press_home_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 ASSIST_LONG_PRESS_HOME_ENABLED = "assist_long_press_home_enabled"、10441行目）
  - モックテストにシナリオJLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ドーズ抑制（`settings get secure suppress_doze`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー SUPPRESS_DOZE = "suppress_doze" を確認、9377行目）
  - アシストジェスチャーの遅延セットアップ完了（`settings get secure assist_gesture_setup_complete`）：完了（1）の場合は「検出あり」に分類し、未完了（0）の場合は「検出なし」（同 ASSIST_GESTURE_SETUP_COMPLETE = "assist_gesture_setup_complete"、型は int で 0=false／1=true の明記あり、10426行目）
  - モックテストにシナリオJMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 信頼喪失時の画面ロック（`settings get secure lock_screen_when_trust_lost`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー LOCK_SCREEN_WHEN_TRUST_LOST = "lock_screen_when_trust_lost" を確認、10456行目）
  - ディスプレイのホワイトバランス（`settings get secure display_white_balance_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 DISPLAY_WHITE_BALANCE_ENABLED = "display_white_balance_enabled"、10512行目）
  - モックテストにシナリオJNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - カメラ起動ジェスチャーの無効化（`settings get secure camera_gesture_disabled`）：無効化（1）の場合は「検出あり」に分類し、無効化されていない（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー CAMERA_GESTURE_DISABLED = "camera_gesture_disabled" を確認、10075行目）
  - Aware機能の有効状態（`settings get secure aware_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 AWARE_ENABLED = "aware_enabled"、11184行目）
  - モックテストにシナリオJOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Awareロックの有効状態（`settings get secure aware_lock_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー AWARE_LOCK_ENABLED = "aware_lock_enabled" を確認、11191行目）
  - タップジェスチャーの有効状態（`settings get secure tap_gesture`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 TAP_GESTURE = "tap_gesture"、11198行目）
  - モックテストにシナリオJPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - フラッシュライトの有効状態（`settings get secure flashlight_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー FLASHLIGHT_ENABLED = "flashlight_enabled" を確認、10158行目）
  - 生体認証のキーガード利用（`settings get secure biometric_keyguard_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 BIOMETRIC_KEYGUARD_ENABLED = "biometric_keyguard_enabled"、10298行目）
  - モックテストにシナリオJQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 空間オーディオの有効状態（`settings get secure spatial_audio_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー SPATIAL_AUDIO_ENABLED = "spatial_audio_enabled" を確認、9926行目、Type int で 0=disabled／1=enabled の明記あり）
  - TTYモードの有効状態（`settings get secure tty_mode_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 TTY_MODE_ENABLED = "tty_mode_enabled"、8865行目、0=disabled／1=enabled の明記あり）
  - モックテストにシナリオJRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - アプリ向け顔認証の有効状態（`settings get secure face_unlock_app_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー FACE_UNLOCK_APP_ENABLED = "face_unlock_app_enabled" を確認、10207行目、アプリ（BiometricPrompt）向けに顔認証を許可するかどうかの明記あり）
  - アプリ向け生体認証の有効状態（`settings get secure biometric_app_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 BIOMETRIC_APP_ENABLED = "biometric_app_enabled"、10305行目、アプリ（BiometricPrompt）向けに生体認証を許可するかどうかの明記あり）
  - モックテストにシナリオJSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - UI翻訳の有効状態（`settings get secure ui_translation_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー UI_TRANSLATION_ENABLED = "ui_translation_enabled" を確認、9520行目）
  - コミューナルモードの有効状態（`settings get secure communal_mode_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 COMMUNAL_MODE_ENABLED = "communal_mode_enabled"、11572行目、この端末でコミューナルモードを許可するかどうかの明記あり）
  - モックテストにシナリオJTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - サイド指紋センサーの高性能認証の有効状態（`settings get secure sfps_performant_auth_enabled_v2`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー SFPS_PERFORMANT_AUTH_ENABLED = "sfps_performant_auth_enabled_v2" を確認、10275行目、SFPS端末で高性能認証設定を有効にするかどうかの明記あり）
  - 生体認証仮想センサーの有効状態（`settings get secure biometric_virtual_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 BIOMETRIC_VIRTUAL_ENABLED = "biometric_virtual_enabled"、10291行目、仮想センサーが有効かどうかの明記あり）
  - モックテストにシナリオJUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - バックアップの自動復元の有効状態（`settings get secure backup_auto_restore`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー BACKUP_AUTO_RESTORE = "backup_auto_restore" を確認、8894行目、Type int（0 = disabled, 1 = enabled）でインストール時にアプリデータをバックアップから自動復元するかどうかの明記あり）
  - バックアップスケジューリングの有効状態（`settings get secure backup_scheduling_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 BACKUP_SCHEDULING_ENABLED = "backup_scheduling_enabled"、8900行目、フレームワークのバックアップスケジューリングが有効かどうかの明記あり）
  - モックテストにシナリオJVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - インスタントアプリの有効状態（`settings get secure instant_apps_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー INSTANT_APPS_ENABLED = "instant_apps_enabled" を確認、10725行目、WebアクションAPIが有効かどうかの明記あり）
  - ロック画面の天気表示の有効状態（`settings get secure lockscreen_weather_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 LOCK_SCREEN_WEATHER_ENABLED = "lockscreen_weather_enabled"、11627行目、ロック画面の天気が有効かどうかの明記あり）
  - モックテストにシナリオJWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 回転提案表示の有効状態（`settings get secure show_rotation_suggestions`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー SHOW_ROTATION_SUGGESTIONS = "show_rotation_suggestions" を確認、9787行目、回転ロック中にSystem UIへ回転提案を送るかどうかの明記あり）
  - 初回ヒント省略の有効状態（`settings get secure skip_first_use_hints`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 SKIP_FIRST_USE_HINTS = "skip_first_use_hints"、9909行目、0=ヒント表示／1=ヒント省略の明記あり）
  - モックテストにシナリオJXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面でのリモート入力許可状態（`settings get secure lock_screen_allow_remote_input`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー LOCK_SCREEN_ALLOW_REMOTE_INPUT = "lock_screen_allow_remote_input" を確認、7794行目、ロック解除なしに通知へリモート入力できるかどうかの明記あり）
  - スクリーンセーバーでのホームコントロール表示の有効状態（`settings get secure screensaver_home_controls_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 SCREENSAVER_HOME_CONTROLS_ENABLED = "screensaver_home_controls_enabled"、9617行目、スクリーンセーバー上にホームコントロールを表示するかどうかの明記あり）
  - モックテストにシナリオJYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面でのメディアコントロール表示の有効状態（`settings get secure media_controls_lock_screen`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー MEDIA_CONTROLS_LOCK_SCREEN = "media_controls_lock_screen" を確認、11222行目、ロック画面にメディアコントロールを表示するかどうかの明記あり）
  - 通知の右から左へのスワイプ消去の有効状態（`settings get secure notification_dismiss_rtl`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 NOTIFICATION_DISMISS_RTL = "notification_dismiss_rtl"、10807行目、通知が右から左へのスワイプで消去されるかどうかの明記あり）
  - モックテストにシナリオJZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - カメラベース自動回転の有効状態（`settings get secure camera_autorotate`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー CAMERA_AUTOROTATE = "camera_autorotate" を確認、カメラベースの自動回転が有効かどうかを示すキーの明記あり）
  - アダプティブ充電の有効状態（`settings get secure adaptive_charging_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 ADAPTIVE_CHARGING_ENABLED = "adaptive_charging_enabled"、Type: int（0=false／1=true）の明記あり）
  - モックテストにシナリオKAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ユーザーセットアップ完了状態（`settings get secure user_setup_complete`）：完了（1）の場合は「検出あり」に分類し、未完了（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー USER_SETUP_COMPLETE = "user_setup_complete" を確認、7349行目、Type: int（0=false／1=true）の明記あり）
  - ナイトモード（夜間モード）表示の有効状態（`settings get secure night_display_activated`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 NIGHT_DISPLAY_ACTIVATED = "night_display_activated"、10463行目、Night display が現在有効かどうかを示す明記あり）
  - モックテストにシナリオKBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 電源ボタン2回押しによるカメラ起動ジェスチャーの無効化状態（`settings get secure camera_double_tap_power_gesture_disabled`）：無効化（1）の場合は「検出あり」に分類し、有効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー CAMERA_DOUBLE_TAP_POWER_GESTURE_DISABLED = "camera_double_tap_power_gesture_disabled" を確認、19285行目、画面オフ時に電源ボタンを2回押すカメラ起動ジェスチャーを無効化すべきかどうかの明記あり）
  - 顔認証によるキーガード解除の有効状態（`settings get secure face_unlock_dismisses_keyguard`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 FACE_UNLOCK_DISMISSES_KEYGUARD = "face_unlock_dismisses_keyguard"、19394行目、顔認証がキーガードを解除するかどうかの明記あり）
  - モックテストにシナリオKCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 明るさ低減（Reduce Bright Colors）の有効状態（`settings get secure reduce_bright_colors_activated`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー REDUCE_BRIGHT_COLORS_ACTIVATED = "reduce_bright_colors_activated" を確認、8510行目、Reduce Bright Colors（色調整による明るさ低減）が有効かどうかの明記あり）
  - 明るさ低減（Reduce Bright Colors）の再起動後も維持する設定（`settings get secure reduce_bright_colors_persist_across_reboots`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 REDUCE_BRIGHT_COLORS_PERSIST_ACROSS_REBOOTS = "reduce_bright_colors_persist_across_reboots"、8527行目、再起動後も維持すべきかどうかの明記あり）
  - モックテストにシナリオKDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面の2行時計表示の有効状態（`settings get secure lockscreen_use_double_line_clock`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー LOCKSCREEN_USE_DOUBLE_LINE_CLOCK = "lockscreen_use_double_line_clock" を確認、10708行目、ロック画面で2行時計を使うかどうかの明記あり）
  - ステータスバーのバイブレーションアイコン表示の有効状態（`settings get secure status_bar_show_vibrate_icon`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 STATUS_BAR_SHOW_VIBRATE_ICON = "status_bar_show_vibrate_icon"、10716行目、ステータスバーにバイブレーションアイコンを表示するかどうかの明記あり）
  - モックテストにシナリオKEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - TVユーザーセットアップ完了の状態（`settings get secure tv_user_setup_complete`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー TV_USER_SETUP_COMPLETE = "tv_user_setup_complete" を確認、7416行目、セットアップウィザードで現在のユーザーが設定済みかどうか（0 = false, 1 = true）の明記あり）
  - アプリ固定終了時のキーガードロックの有効状態（`settings get secure lock_to_app_exit_locked`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 LOCK_TO_APP_EXIT_LOCKED = "lock_to_app_exit_locked"、7680行目、アプリ固定を終了するとキーガードをロックするかどうかの明記あり）
  - モックテストにシナリオKFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - トラックパッドのクイック切替ジェスチャーの有効状態（`settings get secure trackpad_gesture_quick_switch_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー TRACKPAD_GESTURE_QUICK_SWITCH_ENABLED = "trackpad_gesture_quick_switch_enabled" を確認、11123行目、型 int で 0 = false／1 = true の明記あり）
  - ナビゲーションバーのキッズモードの有効状態（`settings get secure nav_bar_kids_mode`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 NAV_BAR_KIDS_MODE = "nav_bar_kids_mode"、11054行目、端末がキッズナビゲーションモードかどうか、型 int で 0 = false／1 = true の明記あり）
  - モックテストにシナリオKGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 物理キーボードのスティッキーキーの有効状態（`settings get secure accessibility_sticky_keys`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー ACCESSIBILITY_STICKY_KEYS = "accessibility_sticky_keys" を確認、boolean 値でスティッキキー機能の有効／無効を表す明記あり）
  - 物理キーボードのマウスキーの有効状態（`settings get secure accessibility_mouse_keys_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」（同 ACCESSIBILITY_MOUSE_KEYS_ENABLED = "accessibility_mouse_keys_enabled"、有効時は物理キーボードのキーでマウスポインタを操作できる明記あり）
  - モックテストにシナリオKHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 物理キーボードのバウンスキーの有効状態（`settings get secure accessibility_bounce_keys`）：0以外の値（閾値ミリ秒）の場合は「検出あり」に分類し、0の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー ACCESSIBILITY_BOUNCE_KEYS = "accessibility_bounce_keys" を確認、0以外の値で同じキーの再押下を閾値時間内は無視する明記あり）
  - 物理キーボードのスローキーの有効状態（`settings get secure accessibility_slow_keys`）：0以外の値（閾値ミリ秒）の場合は「検出あり」に分類し、0の場合は「検出なし」（同 ACCESSIBILITY_SLOW_KEYS = "accessibility_slow_keys"、0以外の値でキーを閾値時間押し続ける必要がある明記あり）
  - モックテストにシナリオKIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - インタラクティブUIの推奨タイムアウト（`settings get secure accessibility_interactive_ui_timeout_ms`）：0以外の値（ミリ秒）の場合は「検出あり」に分類し、0の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー ACCESSIBILITY_INTERACTIVE_UI_TIMEOUT_MS = "accessibility_interactive_ui_timeout_ms" を確認、操作が必要なコントロールの推奨タイムアウト（ミリ秒）の明記あり）
  - 非インタラクティブUIの推奨タイムアウト（`settings get secure accessibility_non_interactive_ui_timeout_ms`）：0以外の値（ミリ秒）の場合は「検出あり」に分類し、0の場合は「検出なし」（同 ACCESSIBILITY_NON_INTERACTIVE_UI_TIMEOUT_MS = "accessibility_non_interactive_ui_timeout_ms"、操作が不要なコントロールの推奨タイムアウト（ミリ秒）の明記あり）
  - モックテストにシナリオKJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 画面拡大のモード（`settings get secure accessibility_magnification_mode`）：0以外の値の場合は「検出あり」に分類し、0の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー ACCESSIBILITY_MAGNIFICATION_MODE = "accessibility_magnification_mode" を確認、値 1=全画面／2=ウィンドウ／3=両方の明記あり）
  - 画面拡大の対応範囲（`settings get secure accessibility_magnification_capability`）：0以外の値の場合は「検出あり」に分類し、0の場合は「検出なし」（同 ACCESSIBILITY_MAGNIFICATION_CAPABILITY = "accessibility_magnification_capability"、対応する拡大モードの明記あり）
  - モックテストにシナリオKKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 画面拡大の2本指トリプルタップ起動（`settings get secure accessibility_magnification_two_finger_triple_tap_enabled`）：1の場合は「検出あり」に分類し、0の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー ACCESSIBILITY_MAGNIFICATION_TWO_FINGER_TRIPLE_TAP_ENABLED = "accessibility_magnification_two_finger_triple_tap_enabled" を確認、システム全体の2本指トリプルタップジェスチャーで画面拡大が有効かどうかの明記あり）
  - 画面拡大の1本指パンニング（`settings get secure accessibility_single_finger_panning_enabled`）：1の場合は「検出あり」に分類し、0の場合は「検出なし」（同 ACCESSIBILITY_SINGLE_FINGER_PANNING_ENABLED = "accessibility_single_finger_panning_enabled"、1本指ジェスチャーでパンニングできるかどうかの明記あり）
  - モックテストにシナリオKLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 長押しタイムアウト（`settings get secure long_press_timeout`）：既定値400ミリ秒から変更されている場合は「検出あり」に分類し、400の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー LONG_PRESS_TIMEOUT = "long_press_timeout" を確認、長押しと判定されるまでの時間ミリ秒の明記あり）
  - 色補正の種類（`settings get secure accessibility_display_daltonizer`）：-1以外の場合は「検出あり」に分類し、-1の場合は「検出なし」（同 ACCESSIBILITY_DISPLAY_DALTONIZER = "accessibility_display_daltonizer"、色空間調整の種類を指定する整数で -1=無効の明記あり）
  - モックテストにシナリオKMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 色の強制反転（`settings get secure accessibility_force_invert_color_enabled`）：1の場合は「検出あり」に分類し、0の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー ACCESSIBILITY_FORCE_INVERT_COLOR_ENABLED = "accessibility_force_invert_color_enabled" を確認、ダークテーマ非対応アプリの色を強制反転する旨の明記あり）
  - パスワードの読み上げ（`settings get secure accessibility_speak_password`）：1の場合は「検出あり」に分類し、0の場合は「検出なし」（同 ACCESSIBILITY_SPEAK_PASSWORD = "accessibility_speak_password"、ユーザー補助モードでパスワードを読み上げるかどうかの明記あり）
  - モックテストにシナリオKNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - フローティングメニューのサイズ（`settings get secure accessibility_floating_menu_size`）：1（大）の場合は「検出あり」に分類し、0（小）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ACCESSIBILITY_FLOATING_MENU_SIZE = "accessibility_floating_menu_size" を確認、0=小／1=大の明記あり）
  - フローティングメニューのアイコン種別（`settings get secure accessibility_floating_menu_icon_type`）：1（半円）の場合は「検出あり」に分類し、0（全円）の場合は「検出なし」（同 ACCESSIBILITY_FLOATING_MENU_ICON_TYPE = "accessibility_floating_menu_icon_type"、0=全円／1=半円の明記あり）
  - モックテストにシナリオKOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 通話中の電源ボタンの動作（`settings get secure incall_power_button_behavior`）：2（電源ボタンで通話を終了）の場合は「検出あり」に分類し、1（画面オフ）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー INCALL_POWER_BUTTON_BEHAVIOR = "incall_power_button_behavior" を確認。PhoneWindowManager が Settings.Secure から読むキー）
  - ロックパターンの可視性（`settings get secure lock_pattern_visible_pattern`）：1（入力したパターンが見える）の場合は「検出あり」に分類し、0（見えない）の場合は「検出なし」（同 LOCK_PATTERN_VISIBLE = "lock_pattern_visible_pattern"、Android Developers の Settings.Secure リファレンスで 0/1 の記載を確認）
  - モックテストにシナリオKPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 通話中の戻るボタンの動作（`settings get secure incall_back_button_behavior`）：1（戻るボタンで通話を終了）の場合は「検出あり」に分類し、0（通常の動作）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー INCALL_BACK_BUTTON_BEHAVIOR = "incall_back_button_behavior" と値の定義 0=NONE／1=HANGUP を確認）
  - 下端スワイプで通知を開く（`settings get secure swipe_bottom_to_notification_enabled`）：1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」（同 SWIPE_BOTTOM_TO_NOTIFICATION_ENABLED = "swipe_bottom_to_notification_enabled" を確認。ユーザー設定として下端スワイプで通知シェードを開くかどうかのキー）
  - モックテストにシナリオKQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ゲームダッシュボードの常時表示（`settings get secure game_dashboard_always_on`）：1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー GAME_DASHBOARD_ALWAYS_ON = "game_dashboard_always_on" を確認）
  - 顔認証の再登録（`settings get secure face_unlock_re_enroll`）：1（再登録が必要）の場合は「検出あり」に分類し、0（再登録不要）の場合は「検出なし」（同 FACE_UNLOCK_RE_ENROLL = "face_unlock_re_enroll" と値の定義 0=再登録不要／1=再登録が必要を確認）
  - モックテストにシナリオKRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 音量ボタン長押しの消音ジェスチャー（`settings get secure volume_hush_gesture`）：1（バイブレーション）または2（ミュート）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー VOLUME_HUSH_GESTURE = "volume_hush_gesture"（10886行目）と値の定義 0=OFF／1=VIBRATE／2=MUTE を確認）
  - 運転中のBluetooth自動オン（`settings get secure bluetooth_on_while_driving`）：1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」（同 BLUETOOTH_ON_WHILE_DRIVING = "bluetooth_on_while_driving"（10876行目）を確認）
  - モックテストにシナリオKSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロックパターンの振動フィードバック（`settings get secure lock_pattern_tactile_feedback_enabled`）：1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」（Android Developers の Settings.Secure リファレンスで LOCK_PATTERN_TACTILE_FEEDBACK_ENABLED = "lock_pattern_tactile_feedback_enabled"（0 = false／1 = true）を確認）
  - クリップボードアクセス通知（`settings get secure clipboard_show_access_notifications`）：0（通知を表示しない）の場合は「検出あり」に分類し、1（表示する）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー CLIPBOARD_SHOW_ACCESS_NOTIFICATIONS = "clipboard_show_access_notifications"（Whether to show clipboard access notifications）を確認）
  - モックテストにシナリオKTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ライブキャプションボタンの音量UI表示（`settings get secure odi_captions_volume_ui_enabled`）：1（表示する）の場合は「検出あり」に分類し、0（表示しない）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー ODI_CAPTIONS_VOLUME_UI_ENABLED = "odi_captions_volume_ui_enabled"（Setting to indicate live caption button show or hide in the volume rocker）を確認）
  - USBオーディオ自動ルーティング無効（`settings get secure usb_audio_automatic_routing_disabled`）：1（自動ルーティング無効）の場合は「検出あり」に分類し、0（有効）の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー USB_AUDIO_AUTOMATIC_ROUTING_DISABLED = "usb_audio_automatic_routing_disabled"（値は boolean（1 or 0）で 1 は自動ルーティング無効の明記あり）を確認）
  - モックテストにシナリオKUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 常時接続VPNのロックダウン（`settings get secure always_on_vpn_lockdown`）：1（VPN外の接続をブロック）の場合は「検出あり」に分類し、0（許可）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ALWAYS_ON_VPN_LOCKDOWN = "always_on_vpn_lockdown"（Whether to block networking outside of VPN connections while always-on is set）を確認）
  - RTT通話モード（`settings get secure rtt_calling_mode`）：1（ON）の場合は「検出あり」に分類し、0（OFF）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー RTT_CALLING_MODE = "rtt_calling_mode"（User-selected RTT mode、Boolean value、0 = OFF／1 = ON）を確認）
  - モックテストにシナリオKVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ナビゲーションバーの常時表示（`settings get secure nav_bar_force_visible`）：1（没入モードでも常時表示）の場合は「検出あり」に分類し、0（強制表示しない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー NAV_BAR_FORCE_VISIBLE = "nav_bar_force_visible"（Indicates whether the nav bar is forced to always be visible, even in immersive mode、Type: int (0 for false, 1 for true)、11046行目）を確認）
  - フォントの太さ調整（`settings get secure font_weight_adjustment`）：0以外の値（太字表示では300）の場合は「検出あり」に分類し、0（調整なし）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー FONT_WEIGHT_ADJUSTMENT = "font_weight_adjustment"（The adjustment in font weight. This is used to draw text in bold、8140行目）を確認）
  - モックテストにシナリオKWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 顔認証の常時確認要求（`settings get secure face_unlock_always_require_confirmation`）：1（顔認証のたびにユーザー確認が常に必要）の場合は「検出あり」に分類し、0（常時確認を要求しない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー FACE_UNLOCK_ALWAYS_REQUIRE_CONFIRMATION = "face_unlock_always_require_confirmation"（Whether or not face unlock always requires user confirmation、10217行目）を確認）
  - 顔認証登録時の多様なポーズ要求（`settings get secure face_unlock_diversity_required`）：1（登録時に多様なポーズのセットを要求）の場合は「検出あり」に分類し、0（要求しない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー FACE_UNLOCK_DIVERSITY_REQUIRED = "face_unlock_diversity_required"（Whether or not face unlock requires a diverse set of poses during enrollment、10198行目）を確認）
  - モックテストにシナリオKXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - スクリーンセーバーのコンプリケーション表示（`settings get secure screensaver_complications_enabled`）：1（スクリーンセーバー上にコンプリケーションを表示）の場合は「検出あり」に分類し、0（表示しない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー SCREENSAVER_COMPLICATIONS_ENABLED = "screensaver_complications_enabled"（Whether complications are enabled to be shown over the screensaver by the user、9609行目）を確認）
  - 自動ストレージマネージャー（`settings get secure automatic_storage_manager_enabled`）：1（自動ストレージマネージャーが有効で実行される）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー AUTOMATIC_STORAGE_MANAGER_ENABLED = "automatic_storage_manager_enabled"（Whether or not the automatic storage manager is enabled and should run on the device、10593行目）を確認）
  - モックテストにシナリオKYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ユーザー補助の音声説明トラックの既定選択（`settings get secure enabled_accessibility_audio_description_by_default`）：1（音声説明付きトラックを既定で選択）の場合は「検出あり」に分類し、0（既定では選択しない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ENABLED_ACCESSIBILITY_AUDIO_DESCRIPTION_BY_DEFAULT = "enabled_accessibility_audio_description_by_default"（Whether select sound track with audio description by default、15091行目）を確認）
  - グローバルアクションパネルの切替可否（`settings get secure global_actions_panel_available`）：1（設定でグローバルアクションパネルを切り替えられる）の場合は「検出あり」に分類し、0（切り替えられない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー GLOBAL_ACTIONS_PANEL_AVAILABLE = "global_actions_panel_available"（Whether the Global Actions Panel can be toggled on or off in Settings、15333行目）を確認）
  - モックテストにシナリオKZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面で確認済み通知の抑制（`settings get secure lock_screen_show_only_unseen_notifications`）：1（確認済みの通知をロック画面に表示しない）の場合は「検出あり」に分類し、2（表示する）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー LOCK_SCREEN_SHOW_ONLY_UNSEEN_NOTIFICATIONS = "lock_screen_show_only_unseen_notifications"（Type: int (0 for unset, 1 for true, 2 for false)、9958行目）を確認）
  - メディアコントロールの再開（`settings get secure qs_media_resumption`）：1（クイック設定でメディアコントロールが再開される）の場合は「検出あり」に分類し、0（再開されない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー MEDIA_CONTROLS_RESUME = "qs_media_resumption"（Whether or not to enable media resumption、11215行目）を確認）
  - モックテストにシナリオLAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - USBマスストレージ有効時の通知表示（`settings get secure mount_ums_notify_enabled`）：1（UMS有効時に通知が表示される）の場合は「検出あり」に分類し、0（表示されない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー MOUNT_UMS_NOTIFY_ENABLED = "mount_ums_notify_enabled"（Whether or not a notification is displayed while UMS is enabled. (0 = false, 1 = true)、9103行目）を確認）
  - おやすみモード切替時のアップグレード通知表示（`settings get secure show_zen_upgrade_notification`）：1（サイレントモードのオン／オフ時にアップグレード通知が表示される）の場合は「検出あり」に分類し、0（表示されない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー SHOW_ZEN_UPGRADE_NOTIFICATION = "show_zen_upgrade_notification"（If nonzero, will show the zen upgrade notification when the user toggles DND on/off、8088行目）を確認）
  - モックテストにシナリオLBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - USBマスストレージの自動開始（`settings get secure mount_ums_autostart`）：1（UMSホスト検出時にUMSが自動開始される）の場合は「検出あり」に分類し、0（自動開始されない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー MOUNT_UMS_AUTOSTART = "mount_ums_autostart"（Whether or not UMS auto-starts on UMS host detection. (0 = false, 1 = true)、9089行目）を確認）
  - USBマスストレージのホスト検出時通知表示（`settings get secure mount_ums_prompt`）：1（UMSホスト検出時に通知が表示される）の場合は「検出あり」に分類し、0（表示されない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー MOUNT_UMS_PROMPT = "mount_ums_prompt"（Whether or not a notification is displayed on UMS host detection. (0 = false, 1 = true)、9096行目）を確認）
  - モックテストにシナリオLCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ストレージマウント時の通知音再生（`settings get secure mount_play_not_snd`）：1（ストレージのマウント／アンマウント時に通知音が再生される）の場合は「検出あり」に分類し、0（再生されない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー MOUNT_PLAY_NOTIFICATION_SND = "mount_play_not_snd"（Whether or not alert sounds are played on StorageManagerService events. (0 = false, 1 = true)、9082行目）を確認）
  - ウェイク時のアクティブアンロック起動（`settings get secure active_unlock_on_wake`）：1（画面復帰時にアクティブアンロックが起動する）の場合は「検出あり」に分類し、0（起動しない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ACTIVE_UNLOCK_ON_WAKE = "active_unlock_on_wake"（Whether or not active unlock triggers on wake.、10311行目）を確認）
  - モックテストにシナリオLDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - おやすみモード設定サジェストの表示（`settings get secure show_zen_settings_suggestion`）：1（おやすみモードの更新設定サジェストが表示される）の場合は「検出あり」に分類し、0（表示されない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー SHOW_ZEN_SETTINGS_SUGGESTION = "show_zen_settings_suggestion"（If nonzero, will show the zen update settings suggestion.、8095行目）を確認）
  - おやすみモード設定の未更新状態（`settings get secure zen_settings_updated`）：1（おやすみモード設定が新しい変更を反映していない）の場合は「検出あり」に分類し、0（反映している）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ZEN_SETTINGS_UPDATED = "zen_settings_updated"（If nonzero, zen has not been updated to reflect new changes.、8102行目）を確認）
  - モックテストにシナリオLEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - おやすみモード設定サジェストの表示済み状態（`settings get secure zen_settings_suggestion_viewed`）：1（おやすみモード設定サジェストがユーザーに表示済み）の場合は「検出あり」に分類し、0（未表示）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー ZEN_SETTINGS_SUGGESTION_VIEWED = "zen_settings_suggestion_viewed"（If nonzero, zen setting suggestion has been viewed by user、8109行目）を確認）
  - グローバルアクションパネルのデバッグモード（`settings get secure global_actions_panel_debug_enabled`）：1（デバッグモードが有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー GLOBAL_ACTIONS_PANEL_DEBUG_ENABLED = "global_actions_panel_debug_enabled"（Enables debug mode for the Global Actions Panel.、8037行目）を確認）
  - モックテストにシナリオLFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 初回クラッシュダイアログ表示の開発者オプション（`settings get secure show_first_crash_dialog_dev_option`）：1（フォアグラウンドプロセスのクラッシュ時にダイアログを表示）の場合は「検出あり」に分類し、0（表示しない）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー SHOW_FIRST_CRASH_DIALOG_DEV_OPTION = "show_first_crash_dialog_dev_option"（If nonzero, crashes in foreground processes will bring up a dialog、9126行目）を確認）
  - 生体認証のデバッグモード（`settings get secure biometric_debug_enabled`）：1（デバッグが有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー BIOMETRIC_DEBUG_ENABLED = "biometric_debug_enabled"（Whether or not debugging is enabled、10282行目）を確認）
  - モックテストにシナリオLGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ウェア向けTalkBackの有効状態（`settings get secure wear_talkback_enabled`）：1（TalkBackサービスが有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー WEAR_TALKBACK_ENABLED = "wear_talkback_enabled"（Is talkback service enabled or not. 0 == no, 1 == yes、8016行目）を確認）
  - バックアップのプロビジョニング完了状態（`settings get secure backup_provisioned`）：1（完全にプロビジョニング済み）の場合は「検出あり」に分類し、0（未プロビジョニング）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー BACKUP_PROVISIONED = "backup_provisioned"（Indicates whether settings backup has been fully provisioned. Type: int ( 0 = unprovisioned, 1 = fully provisioned )、8909行目）を確認）
  - モックテストにシナリオLHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - トラストエージェントの初期化完了状態（`settings get secure trust_agents_initialized`）：1（初期化済み）の場合は「検出あり」に分類し、0（未初期化）の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー TRUST_AGENTS_INITIALIZED = "trust_agents_initialized"（Set to 1 by the system after trust agents have been initialized、14952行目付近）を確認）
  - 既知トラストエージェント一覧の初期化完了状態（`settings get secure known_trust_agents_initialized`）：1（初期化済み）の場合は「検出あり」に分類し、0（未初期化）の場合は「検出なし」（同ファイルで Settings.Secure のキー KNOWN_TRUST_AGENTS_INITIALIZED = "known_trust_agents_initialized"（Set to 1 by the system after the list of known trust agents have been initialized、14965行目付近）を確認）
  - モックテストにシナリオLIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - スリープタイムアウト（`settings get secure sleep_timeout`）：-1（無効）の場合は「検出なし」に分類し、それ以外の値（ミリ秒）が設定されている場合は「検出あり」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー SLEEP_TIMEOUT = "sleep_timeout"（The timeout in milliseconds before the device fully goes to sleep after a period of inactivity. Use -1 to disable this timeout、10031行目）を確認）
  - 画面消灯後のロックまでの時間（`settings get secure lock_screen_lock_after_timeout`）：0（遅延なし）の場合は「検出なし」に分類し、それ以外の値（ミリ秒）が設定されている場合は「検出あり」（同ファイルで Settings.Secure のキー LOCK_SCREEN_LOCK_AFTER_TIMEOUT = "lock_screen_lock_after_timeout"（This preference allows the device to be locked given time after screen goes off、7725行目）を確認）
  - モックテストにシナリオLJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 画面拡大のスケール（`settings get secure accessibility_display_magnification_scale`）：1（既定の倍率）の場合は「検出なし」に分類し、それ以外の値が設定されている場合は「検出あり」（AOSP frameworks/base の Settings.java で Settings.Secure のキー ACCESSIBILITY_DISPLAY_MAGNIFICATION_SCALE = "accessibility_display_magnification_scale"（Setting that specifies what the display magnification scale is）を確認）
  - 画面拡大の自動更新（`settings get secure accessibility_display_magnification_auto_update`）：1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」（同ファイルで Settings.Secure のキー ACCESSIBILITY_DISPLAY_MAGNIFICATION_AUTO_UPDATE = "accessibility_display_magnification_auto_update" を確認）
  - モックテストにシナリオLKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面のカスタム時計フェイス（`settings get secure lock_screen_custom_clock_face`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー LOCK_SCREEN_CUSTOM_CLOCK_FACE = "lock_screen_custom_clock_face"（Indicates which clock face to show on lock screen and AOD）を確認）
  - ドック時の時計フェイス（`settings get secure docked_clock_face`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイルで Settings.Secure のキー DOCKED_CLOCK_FACE = "docked_clock_face"（Indicates which clock face to show on lock screen and AOD while docked）を確認）
  - モックテストにシナリオLLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面の所有者情報表示（`settings get secure lock_screen_owner_info_enabled`）：値1の場合は「検出あり」に分類し、値0の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー LOCK_SCREEN_OWNER_INFO_ENABLED = "lock_screen_owner_info_enabled"（This preference enables showing the owner info on LockScreen、型は int）を確認）
  - スクリーンセーバーのコンポーネント（`settings get secure screensaver_components`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイルで Settings.Secure のキー SCREENSAVER_COMPONENTS = "screensaver_components"（The user's chosen screensaver components）を確認）
  - モックテストにシナリオLMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - メディアスキップジェスチャー（`settings get secure skip_gesture`）：値1の場合は「検出あり」に分類し、値0の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー SKIP_GESTURE = "skip_gesture"（Gesture that skips media）を確認）
  - 電源メニューのロックダウン表示（`settings get secure lockdown_in_power_menu`）：値1の場合は「検出あり」に分類し、値0の場合は「検出なし」（同ファイルで Settings.Secure のキー LOCKDOWN_IN_POWER_MENU = "lockdown_in_power_menu"（Whether the Lockdown button should be shown in the power menu）を確認）
  - モックテストにシナリオLNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - スクリーンセーバーの既定コンポーネント（`settings get secure screensaver_default_component`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー SCREENSAVER_DEFAULT_COMPONENT = "screensaver_default_component"（If screensavers are enabled, the default screensaver component）を確認）
  - バックアップトランスポート（`settings get secure backup_transport`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイルで Settings.Secure のキー BACKUP_TRANSPORT = "backup_transport"（Component of the transport to use for backup/restore）を確認）
  - モックテストにシナリオLOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 有効なVRリスナー（`settings get secure enabled_vr_listeners`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー ENABLED_VR_LISTENERS = "enabled_vr_listeners"（Names of the service components that the current user has explicitly allowed to be a VR mode listener, separated by ':'）を確認）
  - アシスタント（`settings get secure assistant`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイルで Settings.Secure のキー ASSISTANT = "assistant" を確認。セキュア設定ダンプでも assistant=＜コンポーネント名＞ の形で現れることを確認）
  - モックテストにシナリオLPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 有効な印刷サービス（`settings get secure enabled_print_services`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1、8540行目）で Settings.Secure のキー ENABLED_PRINT_SERVICES = "enabled_print_services"（List of the enabled print services）を確認）
  - 選択中の入力方法サブタイプ（`settings get secure selected_input_method_subtype`）：値が -1 以外の場合は「検出あり」に分類し、-1／未設定の場合は「検出なし」（同ファイル7119行目で Settings.Secure のキー SELECTED_INPUT_METHOD_SUBTYPE = "selected_input_method_subtype"（Setting to record the input method subtype used by default, holding the ID of the desired method）を確認）
  - モックテストにシナリオLQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 入力方法サブタイプの履歴（`settings get secure input_methods_subtype_history`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1、7142行目）で Settings.Secure のキー INPUT_METHODS_SUBTYPE_HISTORY = "input_methods_subtype_history"（Setting to record the history of input method subtype, holding the pair of ID of IME and its last used subtype）を確認）
  - 選択中のスペルチェッカーサブタイプ（`settings get secure selected_spell_checker_subtype`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイル9162行目付近で Settings.Secure のキー SELECTED_SPELL_CHECKER_SUBTYPE = "selected_spell_checker_subtype"（SpellCheckerSubtype#hashCode() of the selected subtype of the selected spell checker service）を確認）
  - モックテストにシナリオLRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - NFC決済の既定コンポーネント（`settings get secure nfc_payment_default_component`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1、9703行目）で Settings.Secure のキー NFC_PAYMENT_DEFAULT_COMPONENT = "nfc_payment_default_component"（The default NFC payment component）を確認）
  - 没入モードの確認（`settings get secure immersive_mode_confirmations`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイル9876行目で Settings.Secure のキー IMMERSIVE_MODE_CONFIRMATIONS = "immersive_mode_confirmations" を確認）
  - モックテストにシナリオLSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 資格情報サービス（`settings get secure credential_service`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1、7188行目）で Settings.Secure のキー CREDENTIAL_SERVICE = "credential_service"（The currently selected credential service(s) flattened ComponentName）を確認）
  - ロック画面の所有者情報（`settings get secure lock_screen_owner_info`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイル7735行目で Settings.Secure のキー LOCK_SCREEN_OWNER_INFO = "lock_screen_owner_info"（This preference contains the string that shows for owner info on LockScreen）を確認）
  - モックテストにシナリオLTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 既定のSMSアプリ（`settings get secure sms_default_application`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1、9718行目）で Settings.Secure のキー SMS_DEFAULT_APPLICATION = "sms_default_application"（Specifies the package name currently configured to be the primary sms application）を確認）
  - 既定のダイヤラーアプリ（`settings get secure dialer_default_application`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイル9726行目で Settings.Secure のキー DIALER_DEFAULT_APPLICATION = "dialer_default_application"（Specifies the package name currently configured to be the default dialer application）を確認）
  - モックテストにシナリオLUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 既定の通話スクリーニングアプリ（`settings get secure call_screening_default_component`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1、9734行目）で Settings.Secure のキー CALL_SCREENING_DEFAULT_COMPONENT = "call_screening_default_component"（Specifies the component name currently configured to be the default call screening application）を確認）
  - 緊急アシスタンスアプリ（`settings get secure emergency_assistance_application`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイル9745行目で Settings.Secure のキー EMERGENCY_ASSISTANCE_APPLICATION = "emergency_assistance_application"（Specifies the package name currently configured to be the emergency assistance application）を確認）
  - モックテストにシナリオLVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 印刷サービス検索URI（`settings get secure print_service_search_uri`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1、9884行目）で Settings.Secure のキー PRINT_SERVICE_SEARCH_URI = "print_service_search_uri"（This is the query URI for finding a print service to install）を確認）
  - 決済サービス検索URI（`settings get secure payment_service_search_uri`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイル9892行目で Settings.Secure のキー PAYMENT_SERVICE_SEARCH_URI = "payment_service_search_uri"（This is the query URI for finding a NFC payment service to install）を確認）
  - モックテストにシナリオLWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 自動入力サービス検索URI（`settings get secure autofill_service_search_uri`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1、9900行目）で Settings.Secure のキー AUTOFILL_SERVICE_SEARCH_URI = "autofill_service_search_uri"（This is the query URI for finding a auto fill service to install）を確認）
  - 通知ポリシーアクセス許可パッケージ（`settings get secure enabled_notification_policy_access_packages`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイル9853〜9854行目で Settings.Secure のキー ENABLED_NOTIFICATION_POLICY_ACCESS_PACKAGES = "enabled_notification_policy_access_packages"（Read only list of the packages that the current user has explicitly allowed to manage do not disturb, separated by ':'）を確認）
  - モックテストにシナリオLXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - NFC決済のフォアグラウンド優先（`settings get secure nfc_payment_foreground`）：値1の場合は「検出あり」に分類し、それ以外の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー NFC_PAYMENT_FOREGROUND = "nfc_payment_foreground"（Whether NFC payment is handled by the foreground application or a default）を確認）
  - キーガードスライスURI（`settings get secure keyguard_slice_uri`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイルで Settings.Secure のキー KEYGUARD_SLICE_URI = "keyguard_slice_uri"（Uri of the slice that's presented on the keyguard）を確認）
  - モックテストにシナリオLYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 会話ストリップ表示（`settings get secure people_strip`）：値1の場合は「検出あり」に分類し、それ以外の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1、11205行目）で Settings.Secure のキー PEOPLE_STRIP = "people_strip"（Controls whether the people strip is enabled）を確認）
  - ニアバイシェアリングスライスURI（`settings get secure nearby_sharing_slice_uri`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイル11140行目で Settings.Secure のキー NEARBY_SHARING_SLICE_URI = "nearby_sharing_slice_uri"（Nearby Sharing Slice URI for the SliceProvider to read Nearby Sharing scan results and then draw the UI）を確認）
  - モックテストにシナリオLZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 主要な資格情報サービス（`settings get secure credential_service_primary`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1、7195行目）で Settings.Secure のキー CREDENTIAL_SERVICE_PRIMARY = "credential_service_primary"（The currently selected primary credential service flattened ComponentName）を確認）
  - 常時接続VPNアプリ（`settings get secure always_on_vpn_app`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイル7502行目で Settings.Secure のキー ALWAYS_ON_VPN_APP = "always_on_vpn_app"（Package designated as always-on VPN provider）を確認）
  - モックテストにシナリオMAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - クイック設定タイルの並び（`settings get secure sysui_qs_tiles`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー QS_TILES = "sysui_qs_tiles"（Holds comma separated list of ordering of QS tiles）を確認）
  - 自動追加済みクイック設定タイル（`settings get secure qs_auto_tiles`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイルで Settings.Secure のキー QS_AUTO_ADDED_TILES = "qs_auto_tiles"（Comma separated list of QS tiles that have been auto-added already）を確認）
  - モックテストにシナリオMBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ステータスバーアイコンのブラックリスト（`settings get secure icon_blacklist`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java で Settings.Secure のキー ICON_BLACKLIST = "icon_blacklist"（System UI Tuner でステータスバーから非表示にするアイコンのカンマ区切り一覧）を確認）
  - 有効な通知アシスタント（`settings get secure enabled_notification_assistant`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイルで Settings.Secure のキー ENABLED_NOTIFICATION_ASSISTANT = "enabled_notification_assistant"（全通知の参照と支援をユーザーが明示的に許可したサービスコンポーネントの一覧）を確認）
  - モックテストにシナリオMCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 無効化されたシステム入力メソッド（`settings get secure disabled_system_input_methods`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（AOSP frameworks/base の Settings.java（android-14.0.0_r1）で Settings.Secure のキー DISABLED_SYSTEM_INPUT_METHODS = "disabled_system_input_methods"（無効化されたシステム入力メソッドIDの「:」区切り一覧、7465行目）を確認）
  - 有効なTTSプラグイン（`settings get secure tts_enabled_plugins`）：値が設定されている場合は「検出あり」に分類し、未設定の場合は「検出なし」（同ファイルで Settings.Secure のキー TTS_ENABLED_PLUGINS = "tts_enabled_plugins"（有効なプラグインパッケージのスペース区切り一覧、8649行目）を確認）
  - モックテストにシナリオMDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - TTSの既定ピッチ（`settings get secure tts_default_pitch`）：既定値（100）以外の場合は変更ありとして「検出あり」に分類し、既定値・未設定の場合は「検出なし」（Settings.Secure のキー TTS_DEFAULT_PITCH = "tts_default_pitch" を TextToSpeechSettings の Settings.Secure.getInt 参照で確認、既定値は TextToSpeech.Engine.DEFAULT_PITCH = 100）
  - TTSの既定速度（`settings get secure tts_default_rate`）：既定値（100）以外の場合は変更ありとして「検出あり」に分類し、既定値・未設定の場合は「検出なし」（同 TTS_DEFAULT_RATE = "tts_default_rate"、既定値は TextToSpeech.Engine.DEFAULT_RATE = 100）
  - モックテストにシナリオMEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 位置情報によるタイムゾーン検出（`settings get secure location_time_zone_detection_enabled`）：値が1の場合は「検出あり」に分類し、それ以外（0・未設定）の場合は「検出なし」（Settings.Secure のキー LOCATION_TIME_ZONE_DETECTION_ENABLED = "location_time_zone_detection_enabled" を AOSP frameworks/base の Settings.java（android-14.0.0_r1）7648行目で確認）
  - トラストエージェントのロック延長（`settings get secure trust_agents_extend_unlock`）：値が1の場合は「検出あり」に分類し、それ以外（0・未設定）の場合は「検出なし」（同 TRUST_AGENTS_EXTEND_UNLOCK = "trust_agents_extend_unlock"、10449行目・Trust Agents が extend unlock モードかどうかを制御する旨を確認）
  - モックテストにシナリオMFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 片手モードの起動状態（`settings get secure one_handed_mode_activated`）：値が1の場合は「検出あり」に分類し、それ以外（0・未設定）の場合は「検出なし」（Settings.Secure のキー ONE_HANDED_MODE_ACTIVATED = "one_handed_mode_activated" を AOSP frameworks/base の Settings.java（android-14.0.0_r1）9482行目で確認、片手モードが現在起動中かどうかを制御する旨の記載あり）
  - 片手モードをアプリタップで終了（`settings get secure taps_app_to_exit`）：値が1の場合は「検出あり」に分類し、それ以外（0・未設定）の場合は「検出なし」（同 TAPS_APP_TO_EXIT = "taps_app_to_exit"、9500行目・ユーザーがアプリをタップして片手モードを終了するための設定である旨を確認）
  - モックテストにシナリオMGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 夜間表示の自動モード（`settings get secure night_display_auto_mode`）：値が1（カスタム時刻）または2（日没連動）の場合は「検出あり」に分類し、それ以外（0・未設定）の場合は「検出なし」（Settings.Secure のキー NIGHT_DISPLAY_AUTO_MODE = "night_display_auto_mode" を AOSP frameworks/base の Settings.java（android-14.0.0_r1）10470行目で確認、夜間表示を自動で有効化／無効化するかどうかを制御する旨の記載あり）
  - メディアコントロールのレコメンド表示（`settings get secure qs_media_recommend`）：値が1の場合は「検出あり」に分類し、それ以外（0・未設定）の場合は「検出なし」（同 MEDIA_CONTROLS_RECOMMENDATION = "qs_media_recommend"、11228行目・メディアコントロールに文脈に応じた提案を表示できるかどうかを制御する旨を確認）
  - モックテストにシナリオMHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - UIナイトモード（`settings get secure ui_night_mode`）：値が2（夜間モードオン）の場合は「検出あり」に分類し、それ以外（0・1・未設定）の場合は「検出なし」（Settings.Secure のキー UI_NIGHT_MODE = "ui_night_mode" を AOSP frameworks/base の Settings.java（android-14.0.0_r1）9529行目で確認、ユーザーが選択した現在の夜間モードである旨の記載あり）
  - 親プロファイル音の同期（`settings get secure sync_parent_sounds`）：値が1の場合は「検出あり」に分類し、それ以外（0・未設定）の場合は「検出なし」（同 SYNC_PARENT_SOUNDS = "sync_parent_sounds"、9868行目・管理プロファイルの着信音を親プロファイルから同期するか（0=同期しない／1=同期する）の記載を確認）
  - モックテストにシナリオMIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - マルチプレスのタイムアウト（`settings get secure multi_press_timeout`）：値が既定値（300ミリ秒）以外に設定されている場合は「検出あり」に分類し、既定値・未設定の場合は「検出なし」（Settings.Secure のキー MULTI_PRESS_TIMEOUT = "multi_press_timeout" を AOSP frameworks/base の Settings.java で確認、最初のタップを離してから2回目のタップを押すまでの間隔（ミリ秒）の記載あり。ViewConfiguration の既定値 DEFAULT_MULTI_PRESS_TIMEOUT=300 と併せて照合）
  - システムナビゲーションキーの有効化（`settings get secure system_navigation_keys_enabled`）：値が1の場合は「検出あり」に分類し、それ以外（0・未設定）の場合は「検出なし」（同 SYSTEM_NAVIGATION_KEYS_ENABLED = "system_navigation_keys_enabled" を確認、PhoneWindowManager が値1を有効として読み取る実装と併せて照合）
  - モックテストにシナリオMJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 色のコントラストレベル（`settings get secure contrast_level`）：値が既定値（0）以外に設定されている場合は「検出あり」に分類し、既定値・未設定の場合は「検出なし」（Settings.Secure のキー CONTRAST_LEVEL = "contrast_level" を AOSP frameworks/base の Settings.java で確認、色のコントラストを -1〜1 の float で表す記載あり）
  - 最小限のポストプロセッシングの許可（`settings get secure minimal_post_processing_allowed`）：値が0の場合は「検出あり」に分類し、それ以外（1・未設定）の場合は「検出なし」（同 MINIMAL_POST_PROCESSING_ALLOWED = "minimal_post_processing_allowed" を確認、0=不許可／1=許可が既定の動作である旨の記載と併せて照合）
  - モックテストにシナリオMKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 補聴器への着信音ルーティング（`settings get secure hearing_aid_ringtone_routing`）：値が1（補聴器へ）または2（端末スピーカーへ）の場合は「検出あり」に分類し、既定値（0）・未設定の場合は「検出なし」（Settings.Secure のキー HEARING_AID_RINGTONE_ROUTING = "hearing_aid_ringtone_routing" を AOSP frameworks/base の Settings.java で確認、0=既定／1=補聴器へ／2=端末スピーカーへ、の記載あり）
  - 補聴器への通話ルーティング（`settings get secure hearing_aid_call_routing`）：値が1（補聴器へ）または2（端末スピーカーへ）の場合は「検出あり」に分類し、既定値（0）・未設定の場合は「検出なし」（同 HEARING_AID_CALL_ROUTING = "hearing_aid_call_routing" を確認、着信音版と同じ値の意味の記載と併せて照合）
  - モックテストにシナリオMLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - システムナビゲーションモード（`settings get secure navigation_mode`）：値が1（2ボタン）または2（ジェスチャー）の場合は「検出あり」に分類し、既定値（0＝3ボタン）・未設定の場合は「検出なし」（Settings.Secure のキー NAVIGATION_MODE = "navigation_mode" を AOSP frameworks/base の Settings.java で確認、0=3ボタン／1=2ボタン／2=完全ジェスチャー、の記載あり）
  - クイック設定の明るさスライダー表示（`settings get secure qs_show_brightness`）：値が0（非表示）の場合は「検出あり」に分類し、1・未設定（表示が既定）の場合は「検出なし」（SystemUI の QSPanel.java の QS_SHOW_BRIGHTNESS = "qs_show_brightness" を確認、値は TunerService 経由で Secure から読まれ、null または 0 以外でスライダー表示・0で非表示、の実装あり）
  - モックテストにシナリオMMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 補聴器へのメディア音ルーティング（`settings get secure hearing_aid_media_routing`）：値が1（補聴器へ）または2（端末スピーカーへ）の場合は「検出あり」に分類し、既定値（0）・未設定の場合は「検出なし」（Settings.Secure のキー HEARING_AID_MEDIA_ROUTING = "hearing_aid_media_routing" を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認、0=既定／1=補聴器へ／2=端末スピーカーへ、の記載あり）
  - 補聴器へのシステム音ルーティング（`settings get secure hearing_aid_system_sounds_routing`）：値が1（補聴器へ）または2（端末スピーカーへ）の場合は「検出あり」に分類し、既定値（0）・未設定の場合は「検出なし」（同 HEARING_AID_SYSTEM_SOUNDS_ROUTING = "hearing_aid_system_sounds_routing" を確認、メディア音版と同じ値の意味の記載あり）
  - モックテストにシナリオMNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - インストール時の圧縮ブロック解放（`settings get secure release_compress_blocks_on_install`）：値が1（有効）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（Settings.Secure のキー RELEASE_COMPRESS_BLOCKS_ON_INSTALL = "release_compress_blocks_on_install" を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7441行目）で確認、Type: int (0 for false, 1 for true) の記載あり）
  - プロビジョニング中のDPCダウンロード（`settings get secure managed_provisioning_dpc_downloaded`）：値が1（ダウンロード済み）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（同 MANAGED_PROVISIONING_DPC_DOWNLOADED = "managed_provisioning_dpc_downloaded" を確認、7324行目、Type: int (0 for false, 1 for true) の記載あり）
  - モックテストにシナリオMOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - バックグラウンドプロファイルの保持（`settings get secure keep_profile_in_background`）：値が1（有効）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（Settings.Secure のキー KEEP_PROFILE_IN_BACKGROUND = "keep_profile_in_background" を AOSP frameworks/base の Settings.java（android-14.0.0_r1、15084行目）で確認、Type: int (0 for false, 1 for true) の記載あり）
  - 小売デモモード（`settings get secure device_demo_mode`）：値が1（有効）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（同 DEVICE_DEMO_MODE = "device_demo_mode" を確認、16392行目、Type: int (0 for false, 1 for true) の記載あり）
  - モックテストにシナリオMPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロックパターンの自動ロック（`settings get secure lock_pattern_autolock`）：値が1（有効）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（Settings.Secure のキー LOCK_PATTERN_ENABLED = "lock_pattern_autolock" を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7691行目）で確認、Whether autolock is enabled (0 = false, 1 = true) の記載あり。KeyguardManager への移行で @Deprecated だがキー自体は現行ファイルに定義あり）
  - クロスプロファイルカレンダーの共有（`settings get secure cross_profile_calendar_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（同 CROSS_PROFILE_CALENDAR_ENABLED = "cross_profile_calendar_enabled" を確認、10584行目、Whether parent profile can access remote calendar data in managed profile の記載あり）
  - モックテストにシナリオMQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - バッテリーセーバー警告の確認済み（`settings get secure low_power_warning_acknowledged`）：値が1（確認済み）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（Settings.Secure のキー LOW_POWER_WARNING_ACKNOWLEDGED = "low_power_warning_acknowledged" を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10913行目）で確認、Whether the "first time battery saver warning" dialog needs to be shown (0: default) or not (1) の記載あり）
  - 自動バッテリーセーバー提案の抑制（`settings get secure suppress_auto_battery_saver_suggestion`）：値が1（抑制済み）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（同 SUPPRESS_AUTO_BATTERY_SAVER_SUGGESTION = "suppress_auto_battery_saver_suggestion" を確認、10931行目、0 (default) has not been suppressed / 1 it has been suppressed の記載あり）
  - モックテストにシナリオMRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - アプリ権限の自動取り消しの無効化（`settings get secure auto_revoke_disabled`）：値が1（無効化）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（Settings.Secure のキー AUTO_REVOKE_DISABLED = "auto_revoke_disabled" を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10995行目）で確認、Whether or not the system Auto Revoke feature is disabled の記載あり）
  - 通知アシスタント設定の未更新状態（`settings get secure nas_settings_updated`）：値が1（未更新）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（同 NAS_SETTINGS_UPDATED = "nas_settings_updated" を確認、11475行目、If nonzero, nas has not been updated to reflect new changes の記載あり）
  - モックテストにシナリオMSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ナイトモードのシステム上書きオン（`settings get secure ui_night_mode_override_on`）：値が1（上書きオン）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（Settings.Secure のキー UI_NIGHT_MODE_OVERRIDE_ON = "ui_night_mode_override_on" を AOSP frameworks/base の Settings.java（android-14.0.0_r1、9547行目）で確認、The current night mode that has been overridden to turn on by the system の記載あり）
  - ナイトモードのシステム上書きオフ（`settings get secure ui_night_mode_override_off`）：値が1（上書きオフ）の場合は「検出あり」に分類し、0・未設定の場合は「検出なし」（同 UI_NIGHT_MODE_OVERRIDE_OFF = "ui_night_mode_override_off" を確認、9562行目、The current night mode that has been overridden to turn off by the system の記載あり）
  - モックテストにシナリオMTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - People Space表示（`settings get global show_people_space`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー SHOW_PEOPLE_SPACE = "show_people_space" を AOSP frameworks/base の Settings.java で確認、Whether to show People Space／0: Disabled (default)／1: Enabled の記載あり）
  - 新しい通知の破棄表示（`settings get global show_new_notif_dismiss`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 SHOW_NEW_NOTIF_DISMISS = "show_new_notif_dismiss" を確認、Whether to show new notification dismissal／0: Disabled／1: Enabled の記載あり）
  - モックテストにシナリオMUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - 通知フィードバック表示（`settings get global notification_feedback_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー NOTIFICATION_FEEDBACK_ENABLED = "notification_feedback_enabled" を AOSP frameworks/base の Settings.java で確認、The value 1 - enable, 0 - disable の記載あり）
  - SMS送信時の回線選択表示（`settings get global multi_sim_sms_prompt`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 MULTI_SIM_SMS_PROMPT = "multi_sim_sms_prompt" を確認、Used to provide option to user to select subscription during send SMS／The value 1 - enable, 0 - disable の記載あり）
  - モックテストにシナリオMVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - モデムスタックの有効状態（`settings get global modem_stack_enabled_for_slot`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー MODEM_STACK_ENABLED_FOR_SLOT = "modem_stack_enabled_for_slot" を AOSP frameworks/base の Settings.java（android14-release、17262行目）で確認、Whether corresponding logical modem is enabled for a physical slot／The value 1 - enable, 0 - disable の記載あり）
  - 新しい連絡先アグリゲーター（`settings get global new_contact_aggregator`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 NEW_CONTACT_AGGREGATOR = "new_contact_aggregator" を確認、17270行目、Whether to enable new contacts aggregator or not／The value 1 - enable, 0 - disable の記載あり）
  - モックテストにシナリオMWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - セルの有効状態（`settings get global cell_on`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー CELL_ON = "cell_on" を AOSP frameworks/base の Settings.java（android14-release、17321行目）で確認、Whether cell is enabled/disabled の記載あり）
  - LTEサービスの強制状態（`settings get global lte_service_forced`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 LTE_SERVICE_FORCED = "lte_service_forced" を確認、16259行目、Type: int (0 for false, 1 for true) の記載あり）
  - モックテストにシナリオMXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - ZRAMの有効状態（`settings get global zram_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー ZRAM_ENABLED = "zram_enabled" を AOSP frameworks/base の Settings.java（android14-release、17514行目）で確認、The value "1" enables zram; "0" disables it の記載あり）
  - 連絡先データベースのWALモード（`settings get global contacts_database_wal_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 CONTACTS_DATABASE_WAL_ENABLED = "contacts_database_wal_enabled" を確認、16423行目、Flag to toggle journal mode WAL on or off for the contacts database の記載あり）
  - モックテストにシナリオMYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - ホットワード検出の有効状態（`settings get global hotword_detection_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー HOTWORD_DETECTION_ENABLED = "hotword_detection_enabled" を AOSP frameworks/base の Settings.java（android14-release、18002行目）で確認、If hotword detection should be enabled の記載あり）
  - ダイナミックカラーテーマの有効状態（`settings get global dynamic_color_theme_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 DYNAMIC_COLOR_THEME_ENABLED = "dynamic_color_theme_enabled" を確認、18586行目、Whether dynamic color theming (e.g. Material You) is enabled の記載あり）
  - モックテストにシナリオMZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - 視線外しスリープの有効状態（`settings get global ungaze_sleep_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー UNGAZE_SLEEP_ENABLED = "ungaze_sleep_enabled" を AOSP frameworks/base の Settings.java（android14-release、15042行目）で確認、Type: int (0 for false, 1 for true) の記載あり）
  - 新規アプリインストール通知の有効状態（`settings get global show_new_app_installed_notification_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 SHOW_NEW_APP_INSTALLED_NOTIFICATION_ENABLED = "show_new_app_installed_notification_enabled" を確認、15070行目、Type: int (0 for false, 1 for true) の記載あり）
  - モックテストにシナリオNAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - 明示的ユーザー操作オーディオ受信の有効状態（`settings get global receive_explicit_user_interaction_audio_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー RECEIVE_EXPLICIT_USER_INTERACTION_AUDIO_ENABLED = "receive_explicit_user_interaction_audio_enabled" を AOSP frameworks/base の Settings.java（android14-release、16704行目）で確認、Type: int (0 to disable, 1 to enable) の記載あり）
  - キャリアアプリインストール通知の常駐状態（`settings get global install_carrier_app_notification_persistent`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 INSTALL_CARRIER_APP_NOTIFICATION_PERSISTENT = "install_carrier_app_notification_persistent" を確認、17492行目、The value is a boolean (1 or 0) の記載あり）
  - モックテストにシナリオNBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - 制限付きネットワークモード（`settings get global restricted_networking_mode`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー RESTRICTED_NETWORKING_MODE = "restricted_networking_mode" を AOSP frameworks/base の Settings.java（android14-release、17922行目）で確認、Values are: 0: disabled / 1: enabled の記載あり）
  - ナイトモード強制自動モードの利用可否（`settings get global night_display_forced_auto_mode_available`）：値が1（利用可能）の場合は「検出あり」に分類し、0（利用不可）の場合は「検出なし」、取得できない場合は「未確認」（同 NIGHT_DISPLAY_FORCED_AUTO_MODE_AVAILABLE = "night_display_forced_auto_mode_available" を確認、12740行目、0 = unavailable, 1 = available の記載あり）
  - モックテストにシナリオNCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 位置情報モード（`settings get secure location_mode`）：値が1（センサーのみ）／2（バッテリー節約）／3（高精度）の場合は「検出あり」に分類し、0（オフ）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー LOCATION_MODE = "location_mode" と値定数 LOCATION_MODE_OFF=0／SENSORS_ONLY=1／BATTERY_SAVING=2／HIGH_ACCURACY=3 を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - 強制ディスプレイ密度（`settings get secure display_density_forced`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー DISPLAY_DENSITY_FORCED = "display_density_forced" が WindowManagerService.setForcedDisplayDensity() の保存値で、未設定時は実密度を使う旨を同 Settings.java で確認）
  - モックテストにシナリオNLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - コンテンツフレームレート一致（`settings get secure match_content_frame_rate`）：値が2（常に切り替え）の場合は「検出あり」に分類し、0（切り替えなし）／1（シームレス時のみ切り替え）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー MATCH_CONTENT_FRAME_RATE = "match_content_frame_rate" と値定数 MATCH_CONTENT_FRAMERATE_NEVER=0／SEAMLESSS_ONLY=1／ALWAYS=2 を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - ダークモードダイアログ表示済み（`settings get secure dark_mode_dialog_seen`）：値が1（表示済み）の場合は「検出あり」に分類し、0（未表示）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー DARK_MODE_DIALOG_SEEN = "dark_mode_dialog_seen" がダークモード初回切り替え時のダイアログ表示済みかを示す Boolean である旨を同 Settings.java で確認）
  - モックテストにシナリオNMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - セットアップのパーソナライズ状態（`settings get secure user_setup_personalization_state`）：値が10（完了）の場合は「検出あり」に分類し、0（未開始）／1（開始済み）／2（一時停止）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー USER_SETUP_PERSONALIZATION_STATE = "user_setup_personalization_state" と値定数 USER_SETUP_PERSONALIZATION_NOT_STARTED=0／STARTED=1／PAUSED=2／COMPLETE=10 を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - 位置情報モードの変更元（`settings get secure location_changer`）：値が1（システム設定）／2（クイック設定）の場合は「検出あり」に分類し、0（不明）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー LOCATION_CHANGER = "location_changer" が位置情報モードを変更するアプリ／モジュールを示し、値定数 LOCATION_CHANGER_UNKNOWN=0／SYSTEM_SETTINGS=1／QUICK_SETTINGS=2 である旨を同 Settings.java で確認）
  - モックテストにシナリオNNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 管理対象プロファイルの連絡先のリモート検索（`settings get secure managed_profile_contact_remote_search`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー MANAGED_PROFILE_CONTACT_REMOTE_SEARCH = "managed_profile_contact_remote_search" が親ユーザーが管理対象プロファイルの連絡先へリモートアクセスできるかどうかを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - ポリシーによる自動ストレージマネージャーの無効化（`settings get secure automatic_storage_manager_turned_off_by_policy`）：値が1（ポリシーで無効化されたことがある）の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー AUTOMATIC_STORAGE_MANAGER_TURNED_OFF_BY_POLICY = "automatic_storage_manager_turned_off_by_policy" が自動ストレージマネージャーがポリシーで無効化されたかどうかを示す旨を同 Settings.java で確認）
  - モックテストにシナリオNOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ユーザー補助ボタンのモード（`settings get secure accessibility_button_mode`）：値が1（フローティング表示）または2（ジェスチャー）の場合は「検出あり」に分類し、0（ナビゲーションバー表示）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー ACCESSIBILITY_BUTTON_MODE = "accessibility_button_mode" の値の意味を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - 回転提案の承認回数（`settings get secure num_rotation_suggestions_accepted`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー NUM_ROTATION_SUGGESTIONS_ACCEPTED = "num_rotation_suggestions_accepted" が回転提案を承認した回数を示す旨を同 Settings.java で確認）
  - モックテストにシナリオNPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ペアレンタルコントロールの有効状態（`settings get secure parental_control_enabled`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー PARENTAL_CONTROL_ENABLED = "parental_control_enabled" を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - 着信音トグルの手動操作回数（`settings get secure manual_ringer_toggle_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー MANUAL_RINGER_TOGGLE_COUNT = "manual_ringer_toggle_count" が着信音トグルを手動でクリックした回数を示す旨を同 Settings.java で確認）
  - モックテストにシナリオNQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - メディアスキップジェスチャーの成功回数（`settings get secure skip_gesture_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SKIP_GESTURE_COUNT = "skip_gesture_count" が成功したジェスチャーの回数を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - メディアスキップの非ジェスチャー操作回数（`settings get secure skip_touch_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SKIP_TOUCH_COUNT = "skip_touch_count" がジェスチャー以外の操作の回数を示す旨を同 Settings.java で確認）
  - モックテストにシナリオNRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - アラーム消音ジェスチャーの成功回数（`settings get secure silence_alarms_gesture_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SILENCE_ALARMS_GESTURE_COUNT = "silence_alarms_gesture_count" が成功したアラーム消音ジェスチャーの回数を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - タイマー消音ジェスチャーの成功回数（`settings get secure silence_timer_gesture_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SILENCE_TIMER_GESTURE_COUNT = "silence_timer_gesture_count" が成功したタイマー消音ジェスチャーの回数を示す旨を同 Settings.java で確認）
  - モックテストにシナリオNSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 通話消音ジェスチャーの成功回数（`settings get secure silence_call_gesture_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SILENCE_CALL_GESTURE_COUNT = "silence_call_gesture_count" が成功した通話消音ジェスチャーの回数を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - アラーム消音の非ジェスチャー操作回数（`settings get secure silence_alarms_touch_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SILENCE_ALARMS_TOUCH_COUNT = "silence_alarms_touch_count" が非ジェスチャー操作の回数を示す旨を同 Settings.java で確認）
  - モックテストにシナリオNTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - タイマー消音の非ジェスチャー操作回数（`settings get secure silence_timer_touch_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SILENCE_TIMER_TOUCH_COUNT = "silence_timer_touch_count" が非ジェスチャー操作の回数を示す旨を AOSP frameworks/base の Settings.java で確認）
  - 通話消音の非ジェスチャー操作回数（`settings get secure silence_call_touch_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SILENCE_CALL_TOUCH_COUNT = "silence_call_touch_count" が非ジェスチャー操作の回数を示す旨を同 Settings.java で確認）
  - モックテストにシナリオNUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Awareタップ一時停止ジェスチャーの成功回数（`settings get secure aware_tap_pause_gesture_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー AWARE_TAP_PAUSE_GESTURE_COUNT = "aware_tap_pause_gesture_count" がメディアを一時停止するMotion Senseタップジェスチャーの成功回数を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - Awareタップ一時停止のタッチ操作回数（`settings get secure aware_tap_pause_touch_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー AWARE_TAP_PAUSE_TOUCH_COUNT = "aware_tap_pause_touch_count" がジェスチャーで代用できた場面でのタッチ操作によるメディア一時停止の回数を示す旨を同 Settings.java で確認）
  - モックテストにシナリオNVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - メディアスキップジェスチャーの方向（`settings get secure skip_gesture_direction`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SKIP_DIRECTION = "skip_gesture_direction" がメディアを進めるスキップジェスチャーの方向を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - 片手モードチュートリアルの表示回数（`settings get secure one_handed_tutorial_show_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー ONE_HANDED_TUTORIAL_SHOW_COUNT = "one_handed_tutorial_show_count" が片手モードチュートリアルの表示回数を示す旨を同 Settings.java で確認）
  - モックテストにシナリオNWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 片手モードのタイムアウト（`settings get secure one_handed_mode_timeout`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー ONE_HANDED_MODE_TIMEOUT = "one_handed_mode_timeout" が片手モードのタイムアウトのユーザー設定を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - バッテリーセーバーの手動有効化回数（`settings get secure low_power_manual_activation_count`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー LOW_POWER_MANUAL_ACTIVATION_COUNT = "low_power_manual_activation_count" がバッテリーセーバーを手動で有効化した回数を示す旨を同 Settings.java で確認）
  - モックテストにシナリオNXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 自動ストレージマネージャーのクリア済みバイト数（`settings get secure automatic_storage_manager_bytes_cleared`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー AUTOMATIC_STORAGE_MANAGER_BYTES_CLEARED = "automatic_storage_manager_bytes_cleared" が自動ストレージマネージャーのクリア済みバイト数を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - 自動ストレージマネージャーの最終実行時刻（`settings get secure automatic_storage_manager_last_run`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー AUTOMATIC_STORAGE_MANAGER_LAST_RUN = "automatic_storage_manager_last_run" が自動ストレージマネージャーの最終実行時刻を示す旨を同 Settings.java で確認）
  - モックテストにシナリオNYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック解除インテントでのアクティブアンロック起動（`settings get secure active_unlock_on_unlock_intent`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー ACTIVE_UNLOCK_ON_UNLOCK_INTENT = "active_unlock_on_unlock_intent" がロック解除インテントでアクティブアンロックが起動するかを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - 生体認証失敗時のアクティブアンロック起動（`settings get secure active_unlock_on_biometric_fail`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー ACTIVE_UNLOCK_ON_BIOMETRIC_FAIL = "active_unlock_on_biometric_fail" が生体認証の失敗時にアクティブアンロックが起動するかを示す旨を同 Settings.java で確認）
  - モックテストにシナリオNZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - バイパス時のメディア自動表示（`settings get secure show_media_when_bypassing`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SHOW_MEDIA_WHEN_BYPASSING = "show_media_when_bypassing" がバイパス時にメディアが自動表示されるかを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - 顔認証の注意要求（`settings get secure face_unlock_attention_required`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー FACE_UNLOCK_ATTENTION_REQUIRED = "face_unlock_attention_required" が顔認証に注意を要求するかを示す旨を同 Settings.java で確認）
  - モックテストにシナリオOAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - クイックコントロールの有効状態（`settings get secure controls_enabled`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー CONTROLS_ENABLED = "controls_enabled" がクイックコントロールの有効状態を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認。AOSP 側では Quick Settings への移行により非推奨とされているキーである旨も併記）
  - TVアプリの非システム入力使用（`settings get secure tv_app_uses_non_system_inputs`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー TV_APP_USES_NON_SYSTEM_INPUTS = "tv_app_uses_non_system_inputs" が TV アプリによる非システム入力の使用可否を示す旨を同 Settings.java で確認）
  - モックテストにシナリオOBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 安全でない音量確認後の再生時間（`settings get secure unsafe_volume_music_active_ms`）：値が1以上の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー UNSAFE_VOLUME_MUSIC_ACTIVE_MS = "unsafe_volume_music_active_ms" が安全でない音量レベルを確認した後の再生時間を保存する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - 夜間表示のカスタム終了時刻（`settings get secure night_display_custom_end_time`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー NIGHT_DISPLAY_CUSTOM_END_TIME = "night_display_custom_end_time" が夜間表示を終了するカスタム時刻（深夜0時からのミリ秒）を示す旨を同 Settings.java で確認）
  - モックテストにシナリオOCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 夜間表示のカスタム開始時刻（`settings get secure night_display_custom_start_time`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー NIGHT_DISPLAY_CUSTOM_START_TIME = "night_display_custom_start_time" が夜間表示を開始するカスタム時刻（深夜0時からのミリ秒）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - ダークテーマのカスタム開始時刻（`settings get secure dark_theme_custom_start_time`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー DARK_THEME_CUSTOM_START_TIME = "dark_theme_custom_start_time" がダークテーマを開始するカスタム時刻（深夜0時からのミリ秒）を示す旨を同 Settings.java で確認）
  - モックテストにシナリオODを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ダークテーマのカスタム終了時刻（`settings get secure dark_theme_custom_end_time`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー DARK_THEME_CUSTOM_END_TIME = "dark_theme_custom_end_time" がダークテーマを終了するカスタム時刻（深夜0時からのミリ秒）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1）で確認）
  - 自動入力のフィールド分類対応（`settings get secure autofill_field_classification`）：値が1（対応）の場合は「検出あり」に分類し、0（未対応）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー AUTOFILL_FEATURE_FIELD_CLASSIFICATION = "autofill_field_classification" が自動入力のフィールド分類に対応するかを示す Boolean である旨を同 Settings.java で確認）
  - モックテストにシナリオOEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ナイトモードのカスタム種別（`settings get secure ui_night_mode_custom_type`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー UI_NIGHT_MODE_CUSTOM_TYPE = "ui_night_mode_custom_type" がユーザーが選択したナイトモードのカスタム種別を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、9538行目）で確認）
  - アテンティブタイムアウト（`settings get secure attentive_timeout`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー ATTENTIVE_TIMEOUT = "attentive_timeout" がユーザー無操作によるスリープまでのタイムアウト（ミリ秒、-1で無効）を示す旨を同 Settings.java（10046行目）で確認）
  - モックテストにシナリオOFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Bluetoothアドレス（`settings get secure bluetooth_address`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー BLUETOOTH_ADDRESS = "bluetooth_address" が Bluetooth Manager がアダプタアドレスを保存する用途である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、6946行目）で確認）
  - Bluetoothアドレスの有効状態（`settings get secure bluetooth_addr_valid`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー BLUETOOTH_ADDR_VALID = "bluetooth_addr_valid" がアダプタアドレスが有効かどうかを保存する用途である旨を同 Settings.java（6955行目）で確認）
  - モックテストにシナリオOGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Bluetooth名（`settings get secure bluetooth_name`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー BLUETOOTH_NAME = "bluetooth_name" が Bluetooth Manager がアダプタ名を保存する用途である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、6937行目）で確認）
  - Bluetooth LEブロードキャストコード（`settings get secure bluetooth_le_broadcast_code`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー BLUETOOTH_LE_BROADCAST_CODE = "bluetooth_le_broadcast_code" が LocalBluetoothLeBroadcast がブロードキャストコードを保存する用途である旨を同 Settings.java（6968行目）で確認）
  - モックテストにシナリオOHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - TTSの既定エンジン（`settings get secure tts_default_synth`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー TTS_DEFAULT_SYNTH = "tts_default_synth" が既定のテキスト読み上げエンジンである旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8592行目）で確認）
  - TTSの既定ロケール（`settings get secure tts_default_locale`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー TTS_DEFAULT_LOCALE = "tts_default_locale" がエンジン別の既定TTSロケールをカンマ区切りで保存する用途である旨を同 Settings.java（8643行目）で確認）
  - モックテストにシナリオOIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - TTSの既定言語（`settings get secure tts_default_lang`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー TTS_DEFAULT_LANG = "tts_default_lang" が既定のテキスト読み上げ言語である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8604行目）で確認。ICS以降は非推奨で TTS_DEFAULT_LOCALE に置き換えられたが、保存済みの値は残存設定として検出対象にする）
  - TTSの既定国（`settings get secure tts_default_country`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（8616行目）で確認）
  - モックテストにシナリオOJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - TTSの既定バリアント（`settings get secure tts_default_variant`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー TTS_DEFAULT_VARIANT = "tts_default_variant" が既定のテキスト読み上げロケールのバリアントである旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8628行目）で確認。ICS以降は非推奨で TTS_DEFAULT_LOCALE に置き換えられたが、保存済みの値は残存設定として検出対象にする）
  - TTSの既定設定の使用（`settings get secure tts_use_defaults`）：1の場合は「検出あり」、0の場合は「検出なし」、取得できない場合は「未確認」に分類（同 Settings.java（8574行目）で確認。アプリの設定によらず既定のテキスト読み上げ設定を常に使うかどうかを示す。ICS以降は値が尊重されなくなったが、保存済みの値は残存設定として検出対象にする）
  - モックテストにシナリオOKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ペアレンタルコントロールの最終更新（`settings get secure parental_control_last_update`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー PARENTAL_CONTROL_LAST_UPDATE = "parental_control_last_update" がペアレンタルコントロールの最終更新である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7863行目）で確認。現在はサポートされていないキーだが、保存済みの値は残存設定として検出対象にする）
  - ペアレンタルコントロールのリダイレクトURL（`settings get secure parental_control_redirect_url`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（7869行目）で確認。現在はサポートされていないキーだが、保存済みの値は残存設定として検出対象にする）
  - モックテストにシナリオOLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Wi-FiウォッチドッグのAP数（`settings get secure wifi_watchdog_ap_count`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー WIFI_WATCHDOG_AP_COUNT = "wifi_watchdog_ap_count" がウォッチドッグの監視対象とするためのアクセスポイント数である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8699行目）で確認。現在は使用されていないキーだが、保存済みの値は残存設定として検出対象にする）
  - ナイトモードの最終計算結果（`settings get secure ui_night_mode_last_computed`）：1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（同 Settings.java（9553行目）で確認。前回電源オン時に最後に計算されたナイトモードの真偽値）
  - モックテストにシナリオOMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Bluetooth LEブロードキャストの番組情報（`settings get secure bluetooth_le_broadcast_program_info`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー BLUETOOTH_LE_BROADCAST_PROGRAM_INFO = "bluetooth_le_broadcast_program_info" が LocalBluetoothLeBroadcast のブロードキャスト番組情報の保存先である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、6961行目）で確認）
  - 自動ストレージマネージャーの保持日数（`settings get secure automatic_storage_manager_days_to_retain`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（10602行目）で確認。自動ストレージマネージャーが端末上に情報を保持する日数で、既定値は90日）
  - モックテストにシナリオONを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - カスタムバグレポートハンドラアプリ（`settings get secure custom_bugreport_handler_app`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー CUSTOM_BUGREPORT_HANDLER_APP = "custom_bugreport_handler_app" がカスタムバグレポートハンドラアプリのパッケージ名である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、6903行目）で確認。電源メニューのショートプレスでのみ使われる。なお同キーは Settings.Global 側でも別途チェック済みで、本項目は Secure 側の保存値を対象とする）
  - Bluetooth LEブロードキャストのアプリソース名（`settings get secure bluetooth_le_broadcast_app_source_name`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（6974行目）で確認。定数名と値が2行に分かれて定義され、LocalBluetoothLeBroadcast がアプリソース名の保存に使う）
  - モックテストにシナリオOOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 夜間表示の色温度（`settings get secure night_display_color_temperature`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー NIGHT_DISPLAY_COLOR_TEMPERATURE = "night_display_color_temperature" が夜間表示の色温度（ケルビン）である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10477行目）で確認。定数名と値が2行に分かれて定義される）
  - 夜間表示の最終有効化時刻（`settings get secure night_display_last_activated_time`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（10504行目）で確認。定数名と値が2行に分かれて定義され、夜間表示が最後に有効化された日時（LocalDateTime の文字列表現、レガシーケースではエポックミリ秒）を保持し、再起動やユーザー切替後に現在の有効状態を適用するか判断するために使う）
  - モックテストにシナリオOPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 字幕のロケール（`settings get secure accessibility_captioning_locale`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー ACCESSIBILITY_CAPTIONING_LOCALE = "accessibility_captioning_locale" が字幕の言語をロケール文字列（例：en_US）で指定する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8286行目）で確認。定数名と値が2行に分かれて定義される）
  - 字幕の書体（`settings get secure accessibility_captioning_typeface`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（8378行目）で確認。定数名と値が2行に分かれて定義され、字幕の書体（DEFAULT／MONOSPACE／SANS_SERIF／SERIF のいずれか）を保持する）
  - モックテストにシナリオOQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 字幕のプリセット（`settings get secure accessibility_captioning_preset`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー ACCESSIBILITY_CAPTIONING_PRESET = "accessibility_captioning_preset" が字幕のプリセットスタイル（PRESET_CUSTOM または CaptionStyle.PRESETS の有効なインデックス）を整数で指定する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8301行目）で確認。定数名と値が2行に分かれて定義される）
  - 字幕のフォントスケール（`settings get secure accessibility_captioning_font_scale`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（8387行目）で確認。定数名と値が2行に分かれて定義され、字幕のフォントスケーリングを浮動小数点数で保持する）
  - モックテストにシナリオORを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 字幕の背景色（`settings get secure accessibility_captioning_background_color`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー ACCESSIBILITY_CAPTIONING_BACKGROUND_COLOR = "accessibility_captioning_background_color" が字幕の背景色をパックされた32ビット色の整数で指定する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8312行目）で確認。定数名と値が2行に分かれて定義される）
  - 字幕の前景色（`settings get secure accessibility_captioning_foreground_color`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（8323行目）で確認。定数名と値が2行に分かれて定義され、字幕の前景色をパックされた32ビット色の整数で保持する）
  - モックテストにシナリオOSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 字幕の縁色（`settings get secure accessibility_captioning_edge_color`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー ACCESSIBILITY_CAPTIONING_EDGE_COLOR = "accessibility_captioning_edge_color" が字幕の縁色をパックされた32ビット色の整数で指定する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8350行目）で確認。定数名と値が2行に分かれて定義される）
  - 字幕のウィンドウ色（`settings get secure accessibility_captioning_window_color`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（8361行目）で確認。定数名と値が2行に分かれて定義され、字幕のウィンドウ色をパックされた32ビット色の整数で保持する）
  - モックテストにシナリオOTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 字幕の縁タイプ（`settings get secure accessibility_captioning_edge_type`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー ACCESSIBILITY_CAPTIONING_EDGE_TYPE = "accessibility_captioning_edge_type" が字幕の縁タイプ（なし／輪郭／ドロップシャドウ）を指定する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8338行目）で確認。定数名と値が2行に分かれて定義される）
  - 自動クリックの遅延（`settings get secure accessibility_autoclick_delay`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（8453行目）で確認。自動クリック有効時にポインタが静止してからクリックするまでの遅延ミリ秒を指定する）
  - モックテストにシナリオOUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ソフトキーボードのモード（`settings get secure accessibility_soft_keyboard_mode`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー ACCESSIBILITY_SOFT_KEYBOARD_MODE = "accessibility_soft_keyboard_mode" がソフトキーボードのモード（既定／非表示）を指定する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8241行目）で確認。定数名と値が2行に分かれて定義される）
  - フローティングメニューの不透明度（`settings get secure accessibility_floating_menu_opacity`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（11398行目）で確認。ユーザー補助フローティングメニューのフェードアウト効果の不透明度（0.0=透明〜1.0=不透明）を保持する）
  - モックテストにシナリオOVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 明るさ低減の強度レベル（`settings get secure reduce_bright_colors_level`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー REDUCE_BRIGHT_COLORS_LEVEL = "reduce_bright_colors_level" が明るさ低減の強度レベル（0〜100）を指定する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8519行目）で確認。定数名と値が2行に分かれて定義される）
  - 入力方法セレクタの表示状態（`settings get secure input_method_selector_visibility`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（7149行目）で確認。入力方法セレクタの表示状態を記録する）
  - モックテストにシナリオOWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - アシストジェスチャーの感度（`settings get secure assist_gesture_sensitivity`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー ASSIST_GESTURE_SENSITIVITY = "assist_gesture_sensitivity" がアシストジェスチャーの感度調整である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10397行目）で確認）
  - VRモード時の表示動作（`settings get secure vr_display_mode`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（10533行目）で確認。VRモード時の表示動作（低持続モード／オフ）を記録する）
  - モックテストにシナリオOXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Wi-Fiウォッチドッグのping回数（`settings get secure wifi_watchdog_ping_count`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー WIFI_WATCHDOG_PING_COUNT = "wifi_watchdog_ping_count" がアクセスポイントの接続品質を判定するためのping回数である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8773行目）で確認。非推奨化され現在は使われていないが、保存済みの値は残存設定として検出対象とする）
  - Wi-Fiウォッチドッグのpingタイムアウト（`settings get secure wifi_watchdog_ping_timeout_ms`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（8789行目）で確認。pingごとのタイムアウト（ミリ秒）を記録する。同じく非推奨だが保存済みの値は残存設定として検出対象とする）
  - モックテストにシナリオOYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Wi-Fiウォッチドッグの最大APチェック数（`settings get secure wifi_watchdog_max_ap_checks`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー WIFI_WATCHDOG_MAX_AP_CHECKS = "wifi_watchdog_max_ap_checks" がネットワークごとにテストを試みるアクセスポイントの最大数である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8750行目）で確認。非推奨化され現在は使われていないが、保存済みの値は残存設定として検出対象とする）
  - Wi-Fiウォッチドッグのping間隔（`settings get secure wifi_watchdog_ping_delay_ms`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（8781行目）で確認。ping同士の間隔（ミリ秒）を記録する。同じく非推奨だが保存済みの値は残存設定として検出対象とする）
  - モックテストにシナリオOZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 懐中電灯の利用可否（`settings get secure flashlight_available`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー FLASHLIGHT_AVAILABLE = "flashlight_available" がカメラのトーチモードである懐中電灯の利用可否を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10150行目）で確認）
  - 緊急ジェスチャーUIの表示状態（`settings get secure emergency_gesture_ui_showing`）：表示中（1）の場合は「検出あり」に分類し、非表示（0）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー EMERGENCY_GESTURE_UI_SHOWING = "emergency_gesture_ui_showing" が緊急ジェスチャーUIの表示中かどうかを示す旨を同 Settings.java（10097行目）で確認）
  - モックテストにシナリオPAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - QRコードスキャナー設定の表示（`settings get secure show_qr_code_scanner_setting`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SHOW_QR_CODE_SCANNER_SETTING = "show_qr_code_scanner_setting" がロック画面のQRコードスキャナー入口を有効化する設定の表示可否を示し、null以外の値があれば有効化が必要である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10741行目）で確認）
  - 電源ボタン長押しの判定時間（`settings get secure power_button_long_press_duration_ms`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（同 Settings.java（16672行目）で確認。電源ボタンの長押しと判定されるまでの時間（ミリ秒）の内部設定値の上書きを記録する）
  - モックテストにシナリオPBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Wi-Fiウォッチドッグのバックグラウンドチェック（`settings get secure wifi_watchdog_background_check_enabled`）：有効（1）の場合は「検出あり」に分類し、無効（0）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー WIFI_WATCHDOG_BACKGROUND_CHECK_ENABLED = "wifi_watchdog_background_check_enabled" が、良好なアクセスポイントへ接続済みと判断した後もWi-Fiウォッチドッグのバックグラウンドチェックを行うかどうかを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8717行目）で確認。非推奨化され現在は使われていないが、保存済みの値は残存設定として検出対象とする）
  - タスクバーの説明表示状態（`settings get secure launcher_taskbar_education_showing`）：表示中（1）の場合は「検出あり」に分類し、非表示（0）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー LAUNCHER_TASKBAR_EDUCATION_SHOWING = "launcher_taskbar_education_showing" がタスクバーの使い方の説明が表示されようとしている、または表示されている状態かどうかを示し、真の場合は1、そうでない場合は0または未設定である旨を同 Settings.java（11602行目）で確認）
  - モックテストにシナリオPCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Wi-Fiウォッチドッグのバックグラウンドチェック間隔（`settings get secure wifi_watchdog_background_check_delay_ms`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー WIFI_WATCHDOG_BACKGROUND_CHECK_DELAY_MS = "wifi_watchdog_background_check_delay_ms" がバックグラウンドチェックの間隔を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8707行目）で確認。非推奨化され現在は使われていないが、保存済みの値は残存設定として検出対象とする）
  - Wi-Fiウォッチドッグのバックグラウンドpingタイムアウト（`settings get secure wifi_watchdog_background_check_timeout_ms`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー WIFI_WATCHDOG_BACKGROUND_CHECK_TIMEOUT_MS = "wifi_watchdog_background_check_timeout_ms" がバックグラウンドpingのタイムアウトを示す旨を同 Settings.java（8726行目）で確認。非推奨化され現在は使われていないが、保存済みの値は残存設定として検出対象とする）
  - モックテストにシナリオPDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Wi-Fiウォッチドッグの許容パケットロス率（`settings get secure wifi_watchdog_acceptable_packet_loss_percentage`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー WIFI_WATCHDOG_ACCEPTABLE_PACKET_LOSS_PERCENTAGE = "wifi_watchdog_acceptable_packet_loss_percentage" が別APへの切替を試みる前の許容パケットロス率（0〜100）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8689行目）で確認。非推奨化され現在は使われていないが、保存済みの値は残存設定として検出対象とする）
  - Wi-Fiウォッチドッグの初期無視ping回数（`settings get secure wifi_watchdog_initial_ignored_ping_count`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー WIFI_WATCHDOG_INITIAL_IGNORED_PING_COUNT = "wifi_watchdog_initial_ignored_ping_count" が失敗しても無視できる初期pingの回数を示す旨を同 Settings.java（8739行目）で確認。非推奨化され現在は使われていないが、保存済みの値は残存設定として検出対象とする）
  - モックテストにシナリオPEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - Wi-Fiウォッチドッグの監視対象リスト（`settings get secure wifi_watchdog_watch_list`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー WIFI_WATCHDOG_WATCH_LIST = "wifi_watchdog_watch_list" がウォッチドッグを有効にするSSIDのカンマ区切りリストを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8765行目）で確認。非推奨化され現在は使われていないが、保存済みの値は残存設定として検出対象とする）
  - 接続解放PendingIntentの保持時間（`settings get secure connectivity_release_pending_intent_delay_ms`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー CONNECTIVITY_RELEASE_PENDING_INTENT_DELAY_MS = "connectivity_release_pending_intent_delay_ms" がPendingIntentベースのリクエストを保持する時間（ミリ秒）を示す旨を同 Settings.java（8814行目）で確認）
  - モックテストにシナリオPFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ブラウザの位置情報を既定で許可するオリジン（`settings get secure allowed_geolocation_origins`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー ALLOWED_GEOLOCATION_ORIGINS = "allowed_geolocation_origins" がブラウザが位置情報を既定で許可するオリジンのスペース区切りリストを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8835行目）で確認）
  - 優先TTYモード（`settings get secure preferred_tty_mode`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー PREFERRED_TTY_MODE = "preferred_tty_mode" がTTYモードの優先設定（0=オフ／1=Full／2=HCO／3=VCO）を示す旨を同 Settings.java（8846行目）で確認）
  - モックテストにシナリオPGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面のアプリウィジェットID（`settings get secure lock_screen_appwidget_ids`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー LOCK_SCREEN_APPWIDGET_IDS = "lock_screen_appwidget_ids" がユーザーがロック画面に選択したアプリウィジェットのID一覧（カンマ区切り）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7743行目）で確認）
  - 無効化された印刷サービス（`settings get secure disabled_print_services`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー DISABLED_PRINT_SERVICES = "disabled_print_services" が無効化された印刷サービスの一覧を示す旨を同 Settings.java（8550行目）で確認）
  - モックテストにシナリオPHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 非表示のTV入力（`settings get secure tv_input_hidden_inputs`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー TV_INPUT_HIDDEN_INPUTS = "tv_input_hidden_inputs" が現在非表示にされているTV入力のID一覧を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、9978行目）で確認）
  - TV入力のカスタムラベル（`settings get secure tv_input_custom_labels`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー TV_INPUT_CUSTOM_LABELS = "tv_input_custom_labels" がTV入力IDとカスタム名のペア一覧を示す旨を同 Settings.java（9987行目）で確認）
  - モックテストにシナリオPIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 側面指紋のキガード電源ウィンドウ（`settings get secure fingerprint_side_fps_kg_power_window`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー FINGERPRINT_SIDE_FPS_KG_POWER_WINDOW = "fingerprint_side_fps_kg_power_window" が側面指紋センサーで認証成功後にキガードへ送るまで電源ボタンを待つ時間（ミリ秒）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10238行目）で確認）
  - 側面指紋の生体認証プロンプト電源ウィンドウ（`settings get secure fingerprint_side_fps_bp_power_window`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー FINGERPRINT_SIDE_FPS_BP_POWER_WINDOW = "fingerprint_side_fps_bp_power_window" が側面指紋センサーで認証成功後に生体認証プロンプトへ送るまで電源ボタンを待つ時間（ミリ秒）を示す旨を同 Settings.java（10247行目）で確認）
  - モックテストにシナリオPJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 側面指紋の登録タップウィンドウ（`settings get secure fingerprint_side_fps_enroll_tap_window`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー FINGERPRINT_SIDE_FPS_ENROLL_TAP_WINDOW = "fingerprint_side_fps_enroll_tap_window" が側面指紋センサーの登録中に指のタップが電源ダイアログを閉じるまで電源ボタンを待つ時間（ミリ秒）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10257行目）で確認）
  - 側面指紋の認証ダウンタイム（`settings get secure fingerprint_side_fps_auth_downtime`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー FINGERPRINT_SIDE_FPS_AUTH_DOWNTIME = "fingerprint_side_fps_auth_downtime" が側面指紋センサーで電源イベント後に後続の認証を無視する時間（ミリ秒）を示す旨を同 Settings.java（10266行目）で確認）
  - モックテストにシナリオPKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - グローバル検索のプロモート対象ソース数（`settings get secure search_num_promoted_sources`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_NUM_PROMOTED_SOURCES = "search_num_promoted_sources" がグローバル検索で優先表示されるソースの数を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8958行目）で確認）
  - グローバル検索の最大表示結果数（`settings get secure search_max_results_to_display`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_MAX_RESULTS_TO_DISPLAY = "search_max_results_to_display" がグローバル検索が返す候補の最大数を示す旨を同 Settings.java（8964行目）で確認）
  - モックテストにシナリオPLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - グローバル検索のソース別最大結果数（`settings get secure search_max_results_per_source`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_MAX_RESULTS_PER_SOURCE = "search_max_results_per_source" がグローバル検索が各非Web検索ソースへ要求する候補の最大数を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8970行目）で確認）
  - グローバル検索のWeb検索結果上書き上限数（`settings get secure search_web_results_override_limit`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_WEB_RESULTS_OVERRIDE_LIMIT = "search_web_results_override_limit" がグローバル検索がWeb検索ソースへ要求する候補数を示す旨を同 Settings.java（8976行目）で確認）
  - モックテストにシナリオPMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - グローバル検索のプロモートソース応答待機期限（`settings get secure search_promoted_source_deadline_millis`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_PROMOTED_SOURCE_DEADLINE_MILLIS = "search_promoted_source_deadline_millis" がグローバル検索がプロモートソースからの候補を待ってから他の全ソースへ進むまでの時間（ミリ秒）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8984行目）で確認）
  - グローバル検索の検索候補クエリ中止タイムアウト（`settings get secure search_source_timeout_millis`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_SOURCE_TIMEOUT_MILLIS = "search_source_timeout_millis" がグローバル検索が検索候補クエリを中止するまでの時間（ミリ秒）を示す旨を同 Settings.java（8991行目）で確認）
  - モックテストにシナリオPNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - グローバル検索の前回結果表示の最大時間（`settings get secure search_prefill_millis`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_PREFILL_MILLIS = "search_prefill_millis" がグローバル検索が新しいクエリを受け取った後に前回の結果を表示する最大時間（ミリ秒）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8998行目）で確認）
  - グローバル検索のショートカット用ログデータの最大保持期間（`settings get secure search_max_stat_age_millis`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_MAX_STAT_AGE_MILLIS = "search_max_stat_age_millis" がグローバル検索のショートカットに使うログデータの最大経過時間（ミリ秒）を示す旨を同 Settings.java（9004行目）で確認）
  - モックテストにシナリオPOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - グローバル検索のソースランキング用ログデータの最大保持期間（`settings get secure search_max_source_event_age_millis`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_MAX_SOURCE_EVENT_AGE_MILLIS = "search_max_source_event_age_millis" がグローバル検索のソースランキングに使うログデータの最大経過時間（ミリ秒）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、9010-9011行目）で確認）
  - グローバル検索のソースランキングに必要な最小表示回数（`settings get secure search_min_impressions_for_source_ranking`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_MIN_IMPRESSIONS_FOR_SOURCE_RANKING = "search_min_impressions_for_source_ranking" がグローバル検索でソースをランキングするために必要な最小表示回数を示す旨を同 Settings.java（9017-9018行目）で確認）
  - モックテストにシナリオPPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - グローバル検索のソースランキングに必要な最小クリック数（`settings get secure search_min_clicks_for_source_ranking`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_MIN_CLICKS_FOR_SOURCE_RANKING = "search_min_clicks_for_source_ranking" がグローバル検索でソースをランキングするために必要な最小クリック数を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、9024-9025行目）で確認）
  - グローバル検索で表示するショートカットの最大数（`settings get secure search_max_shortcuts_returned`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_MAX_SHORTCUTS_RETURNED = "search_max_shortcuts_returned" がグローバル検索で表示するショートカットの最大数を示す旨を同 Settings.java（9031行目）で確認）
  - モックテストにシナリオPQを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - グローバル検索の候補クエリ用スレッドプールのコアサイズ（`settings get secure search_query_thread_core_pool_size`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_QUERY_THREAD_CORE_POOL_SIZE = "search_query_thread_core_pool_size" がグローバル検索の候補クエリ用スレッドプールのコアサイズを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、9037-9038行目）で確認）
  - グローバル検索の候補クエリ用スレッドプールの最大サイズ（`settings get secure search_query_thread_max_pool_size`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_QUERY_THREAD_MAX_POOL_SIZE = "search_query_thread_max_pool_size" がグローバル検索の候補クエリ用スレッドプールの最大サイズを示す旨を同 Settings.java（9044-9045行目）で確認）
  - モックテストにシナリオPRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - グローバル検索のショートカット更新用スレッドプールのコアサイズ（`settings get secure search_shortcut_refresh_core_pool_size`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_SHORTCUT_REFRESH_CORE_POOL_SIZE = "search_shortcut_refresh_core_pool_size" がグローバル検索のショートカット更新用スレッドプールのコアサイズを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、9051-9052行目）で確認）
  - グローバル検索のショートカット更新用スレッドプールの最大サイズ（`settings get secure search_shortcut_refresh_max_pool_size`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_SHORTCUT_REFRESH_MAX_POOL_SIZE = "search_shortcut_refresh_max_pool_size" がグローバル検索のショートカット更新用スレッドプールの最大サイズを示す旨を同 Settings.java（9058-9059行目）で確認）
  - モックテストにシナリオPSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - グローバル検索のスレッドプールの余剰スレッド保持時間（`settings get secure search_thread_keepalive_seconds`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_THREAD_KEEPALIVE_SECONDS = "search_thread_keepalive_seconds" がグローバル検索のスレッドプールの余剰スレッドが終了前に待つ最大時間を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、9066-9067行目）で確認）
  - グローバル検索のソース別同時候補クエリ上限（`settings get secure search_per_source_concurrent_query_limit`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_PER_SOURCE_CONCURRENT_QUERY_LIMIT = "search_per_source_concurrent_query_limit" が各ソースへの同時候補クエリの最大数を示す旨を同 Settings.java（9073-9074行目）で確認）
  - モックテストにシナリオPTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - セットアップウィザードの最終表示バージョン（`settings get secure last_setup_shown`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー LAST_SETUP_SHOWN = "last_setup_shown" がセットアップウィザードが最後に表示されたバージョンを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、8927行目）で確認）
  - ユーザーが選択したグローバル検索プロバイダ（`settings get secure search_global_search_activity`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー SEARCH_GLOBAL_SEARCH_ACTIVITY = "search_global_search_activity" がユーザーが選択したグローバル検索プロバイダを平坦化されたコンポーネント名で示す旨を同 Settings.java（8950-8951行目）で確認）
  - モックテストにシナリオPUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面のフォールバックアプリウィジェットID（`settings get secure lock_screen_fallback_appwidget_id`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー LOCK_SCREEN_FALLBACK_APPWIDGET_ID = "lock_screen_fallback_appwidget_id" がアプリウィジェットが無効化されている時にロック画面に表示されるアプリウィジェットのIDを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7752-7753行目）で確認）
  - 復元するロック画面アプリウィジェットのインデックス（`settings get secure lock_screen_sticky_appwidget`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー LOCK_SCREEN_STICKY_APPWIDGET = "lock_screen_sticky_appwidget" が復元するロック画面アプリウィジェットのインデックス（なければ -1）を示す旨を同 Settings.java（7761-7762行目）で確認）
  - モックテストにシナリオPVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ロック画面の通知非表示に関する注意表示の必要状態（`settings get secure show_note_about_notification_hiding`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SHOW_NOTE_ABOUT_NOTIFICATION_HIDING = "show_note_about_notification_hiding" がロック画面の通知ポリシーに関する案内をユーザーが見る必要があるかをシステムが記録する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7819-7820行目）で確認）
  - 端末の状態ごとの画面回転ロック設定（`settings get secure device_state_rotation_lock`）：値が設定されている場合は「検出あり」に分類し、空・nullの場合は「検出なし」（Settings.Secure のキー DEVICE_STATE_ROTATION_LOCK = "device_state_rotation_lock" が端末の姿勢ごとの画面回転ロック設定を直列化されたマップとして保持する旨を同 Settings.java（11564-11565行目）で確認）
  - モックテストにシナリオPWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - アダプティブ接続（ネットワーク自動切替）の有効状態（`settings get secure adaptive_connectivity_enabled`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー ADAPTIVE_CONNECTIVITY_ENABLED = "adaptive_connectivity_enabled" がアダプティブ接続オプションの有効可否である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、11418行目）で確認）
  - サイレントモード（おやすみモード）の手動有効化の継続時間（`settings get secure zen_duration`）：値が設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（Settings.Secure のキー ZEN_DURATION = "zen_duration" について、0は無期限、正の値はその分数だけ継続、負の値は都度ダイアログで指定する旨を同 Settings.java（8078行目）で確認）
  - モックテストにシナリオPXを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 提供元不明アプリのインストール既定値の反転フラグ（`settings get secure unknown_sources_default_reversed`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー UNKNOWN_SOURCES_DEFAULT_REVERSED = "unknown_sources_default_reversed" が、提供元不明アプリのインストール可否（INSTALL_NON_MARKET_APPS）の既定値が OTA で反転したことを DevicePolicyManagerService へ伝えるフラグである旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7548-7549行目）で確認）
  - 端末の Android ID（`settings get secure android_id`）：値が設定されている場合は「検出あり」に分類し、取得できない場合は「未確認」（Settings.Secure のキー ANDROID_ID = "android_id" が、Android 8.0以降ではアプリ署名キー・ユーザー・端末の組み合わせごとに固有の64ビット16進文字列である旨を同 Settings.java（7086行目）で確認）
  - モックテストにシナリオPYを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 制限付きセキュアFRPモード（`settings get secure secure_frp_mode`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー SECURE_FRP_MODE = "secure_frp_mode" が、端末がFRP（端末リセット保護）の制限モード下にあるかを示す int（0=false／1=true）である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7338行目）で確認。Global へ移行済みの deprecated エイリアス）
  - アクセシビリティモードでのパスワード読み上げ（`settings get secure speak_password`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー ACCESSIBILITY_SPEAK_PASSWORD = "speak_password" が、アクセシビリティモードでパスワードを読み上げるかどうかである旨を同 Settings.java（8151行目）で確認）
  - モックテストにシナリオPZを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 端末ポリシー管理ロール資格のバイパス許可（`settings get secure bypass_device_policy_management_role_qualifications`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー BYPASS_DEVICE_POLICY_MANAGEMENT_ROLE_QUALIFICATIONS が、端末ポリシー管理ロールの資格要件のバイパスが許可されているか（0=false／1=true）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、12447行目）で確認）
  - 非DPMロール保持者への仕事用プロファイル電話機能の許可（`settings get secure allow_work_profile_telephony_for_non_dpm_role_holders`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー ALLOW_WORK_PROFILE_TELEPHONY_FOR_NON_DPM_ROLE_HOLDERS が、端末ポリシー管理ロール保持者以外への仕事用プロファイル電話機能の有効可否（0=false／1=true）を示す旨を同 Settings.java（12458行目）で確認）
  - モックテストにシナリオQAを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - お気に入り会話のバブル化（`settings get secure bubble_important_conversations`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー BUBBLE_IMPORTANT_CONVERSATIONS が、お気に入りに登録された会話をバブル表示するか（1=有効／0=無効）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10785行目）で確認）
  - 追加バッテリーセーバー警告の確認済み状態（`settings get secure extra_low_power_warning_acknowledged`）：値が1の場合は「検出あり」に分類し、0の場合は「検出なし」、取得できない場合は「未確認」（Settings.Secure のキー EXTRA_LOW_POWER_WARNING_ACKNOWLEDGED が、追加のバッテリーセーバー警告ダイアログの表示が必要か（0=表示が必要（既定）／1=不要）を示す旨を同 Settings.java（10922行目）で確認）
  - モックテストにシナリオQBを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - テーマカスタマイズのオーバーレイパッケージ指定（`settings get secure theme_customization_overlay_packages`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー THEME_CUSTOMIZATION_OVERLAY_PACKAGES が、テーマカスタマイズの仕様（JSON）を保持する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、11037行目）で確認）
  - ニアバイシェアリングの提供コンポーネント（`settings get secure nearby_sharing_component`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー NEARBY_SHARING_COMPONENT が、近接共有サービスの現在の提供コンポーネントを示す旨を同 Settings.java（11133行目）で確認。既存の nearby_sharing_slice_uri とは別のキー）
  - モックテストにシナリオQCを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - ユーザー補助ボタンの対象コンポーネント（`settings get secure accessibility_button_target_component`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー ACCESSIBILITY_BUTTON_TARGET_COMPONENT が、ナビゲーションバーのユーザー補助ボタンで切り替えるユーザー補助サービス／機能（フラット化された ComponentName またはクラス名）を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7954行目）で確認。既存の accessibility_button_targets とは別のキー）
  - Fast Pair保存済みデバイスページの提供コンポーネント（`settings get secure nearby_fast_pair_settings_devices_component`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー NEARBY_FAST_PAIR_SETTINGS_DEVICES_COMPONENT が、Fast Pair保存済みデバイスページの現在の提供コンポーネントを示す旨を同 Settings.java（11148行目）で確認）
  - モックテストにシナリオQDを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 設定アプリのクラス名（`settings get secure settings_classname`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー SETTINGS_CLASSNAME が、すべてのアプリ画面から設定をクリックした時に起動する設定アプリのクラス名を示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7878行目）で確認）
  - アンビエントコンテキスト同意要求コンポーネント（`settings get secure ambient_context_consent_component`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー AMBIENT_CONTEXT_CONSENT_COMPONENT が、アンビエントコンテキストの同意要求を行うコンポーネントの現在の提供元を示す旨を同 Settings.java（11157行目）で確認）
  - モックテストにシナリオQEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 既定の音声入力方法（`settings get secure default_voice_input_method`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー DEFAULT_VOICE_INPUT_METHOD が、既定の音声入力方法（音声IME）のIDを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7134行目）で確認。既存の default_input_method とは別のキー）
  - CMASメッセージ配信先の追加パッケージ（`settings get secure cmas_additional_broadcast_pkg`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー CMAS_ADDITIONAL_BROADCAST_PKG が、CMASメッセージを配信する追加のパッケージ名を示す旨を同 Settings.java（10756行目）で確認）
  - モックテストにシナリオQFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 有効な位置情報プロバイダー（`settings get secure location_providers_allowed`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー LOCATION_PROVIDERS_ALLOWED が、有効な位置情報プロバイダーのカンマ区切りリストを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7562行目）で確認）
  - ロギングID（`settings get secure logging_id`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー LOGGING_ID が、ロギング用の疑似匿名識別子（16進文字列の64ビット値）を示す旨を同 Settings.java（7845行目）で確認）
  - モックテストにシナリオQGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 常時接続VPNロックダウンの許可リスト（`settings get secure always_on_vpn_lockdown_whitelist`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー ALWAYS_ON_VPN_LOCKDOWN_WHITELIST が、VPNロックダウンモード時にネットワークアクセスが許可されたパッケージのカンマ区切りリストを示す旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7521行目）で確認）
  - フル復元前にデータを消去するパッケージ（`settings get secure packages_to_clear_data_before_full_restore`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー PACKAGES_TO_CLEAR_DATA_BEFORE_FULL_RESTORE が、フル復元前にデータを無条件に消去するパッケージのリスト（文字列型）を示す旨を同 Settings.java（10940行目）で確認）
  - モックテストにシナリオQHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 自動入力ユーザーデータの最大カテゴリ数（`settings get secure autofill_user_data_max_category_count`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー AUTOFILL_USER_DATA_MAX_CATEGORY_COUNT が、自動入力（Autofill）の UserData#getMaxCategoryCount() が返す値を定義する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7273行目）で確認）
  - 自動入力ユーザーデータの最大値長（`settings get secure autofill_user_data_max_value_length`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー AUTOFILL_USER_DATA_MAX_VALUE_LENGTH が、UserData#getMaxValueLength() が返す値を定義する旨を同 Settings.java（7283行目）で確認）
  - モックテストにシナリオQIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 自動入力ユーザーデータの最大ユーザーデータサイズ（`settings get secure autofill_user_data_max_user_data_size`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー AUTOFILL_USER_DATA_MAX_USER_DATA_SIZE が、自動入力（Autofill）の UserData#getMaxUserDataSize() が返す値を定義する旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7251行目）で確認）
  - 自動入力ユーザーデータの最小値長（`settings get secure autofill_user_data_min_value_length`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー AUTOFILL_USER_DATA_MIN_VALUE_LENGTH が、UserData#getMinValueLength() が返す値を定義する旨を同 Settings.java（7293行目）で確認）
  - モックテストにシナリオQJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - 生体認証（弱）のフラグ（`settings get secure lock_biometric_weak_flags`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー LOCK_BIOMETRIC_WEAK_FLAGS が「A flag containing settings used for biometric weak」である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、7672行目）で確認）
  - ドック設定の状態（`settings get secure dock_setup_state`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー DOCK_SETUP_STATE が「Defines the user's current state of dock setup」である旨を同 Settings.java（9696行目）で確認）
  - モックテストにシナリオQKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - キャリアアプリ処理済みSDKバージョン（`settings get secure carrier_apps_handled`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー CARRIER_APPS_HANDLED が「The latest SDK version that CarrierAppUtils#disableCarrierAppsUntilPrivileged has been executed for」である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10567行目）で確認）
  - バックアップマネージャーの定数（`settings get secure backup_manager_constants`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー BACKUP_MANAGER_CONSTANTS がバックアップマネージャー向けのキー／値の定数（Type: string）である旨を同 Settings.java（10849行目）で確認）
  - モックテストにシナリオQLを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Secure）
  - デバイスのペアリング状態（`settings get secure device_paired`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー DEVICE_PAIRED が「Has this pairable device been paired or upgraded from a previously paired system」である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、10749行目）で確認）
  - ドックユーザへの切替タイムアウト（`settings get secure timeout_to_dock_user`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Secure のキー TIMEOUT_TO_DOCK_USER がドック接続時に非ドックユーザからドックユーザへ切り替わるまでのタイムアウト（ミリ秒）である旨を同 Settings.java（10821行目）で確認。これで Settings.Secure の文字列定数（238件）は全てカバー済みになった）
  - モックテストにシナリオQMを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - Binder呼び出し統計（`settings get global binder_calls_stats`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー BINDER_CALLS_STATS が Binder 呼び出し統計の収集を制御するカンマ区切りの設定文字列（enabled／detailed_tracking／stack_tracking／sampling_interval 等）である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、17689行目）で確認）
  - Looper統計（`settings get global looper_stats`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー LOOPER_STATS が Looper メッセージ統計の収集を制御する同形式の設定文字列である旨を同 Settings.java（17703行目）で確認。Settings.Secure は前回で全カバー完了したため、今回から Settings.Global の未使用キー（401件中93件が未使用）から選定）
  - モックテストにシナリオQNを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - 設定データベースのダウングレード理由（`settings get global database_downgrade_reason`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー DATABASE_DOWNGRADE_REASON が「設定データベースがダウングレードされた理由。トラブルシューティング専用で、値自体を解釈すべきでない」旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、16403行目）で確認。当初候補の DEVICE_DEMO_MODE は Secure 側に既存チェック（`settings get secure device_demo_mode`）があり重複するため差し替え）
  - 設定データベース作成時のビルドID（`settings get global database_creation_buildid`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー DATABASE_CREATION_BUILDID が「設定データベースが最初に作成された（または欠落により再作成された）時点のビルドID」である旨を同 Settings.java（16414行目）で確認。Settings.Global の未使用キー（rootdiag.sh全体との照合で75件が未使用）から選定）
  - モックテストにシナリオQOを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - グローバルHTTPプロキシ設定（`settings get global set_global_http_proxy`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー SET_GLOBAL_HTTP_PROXY が「ユーザーがグローバルHTTPプロキシと除外リストを指定できるUI設定を有効化する」旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、14290行目）で確認）
  - キャリアアプリ名一覧（`settings get global carrier_app_names`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー CARRIER_APP_NAMES が「パッケージ名からアプリ名への対応表（値は packageName1:appName1;packageName2:appName2;... 形式）」である旨を同 Settings.java（13138行目）で確認。Settings.Global の未使用キー75件から選定）
  - モックテストにシナリオQPを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - セットアップのスキップ状態（`settings get global setup_skipped`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー SETUP_SKIPPED が「セットアップがスキップされたかどうか」である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、18125行目）で確認）
  - 初期設定で選択したロケール（`settings get global setup_locale`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー SETUP_LOCALE が「ユーザーが起動時に選択したロケール（言語タグ形式）」である旨を同 Settings.java（18377行目）で確認。Settings.Global の未使用キー84件から選定）
  - モックテストにシナリオQRを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - バッテリー放電サイクルの記録しきい値（`settings get global battery_discharge_threshold`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー BATTERY_DISCHARGE_THRESHOLD が放電サイクル情報を記録する電池残量しきい値である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、13861行目）で確認）
  - 高温警告の表示温度（`settings get global warning_temperature`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー WARNING_TEMPERATURE が「高温警告通知を表示する温度」である旨を同 Settings.java（17364行目）で確認。Settings.Global の未使用キー82件から選定）
  - モックテストにシナリオQSを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - 通知エンキューの上限レート（`settings get global max_notification_enqueue_rate`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー MAX_NOTIFICATION_ENQUEUE_RATE が通知のエンキューが許可される最大レート（Hz、float）である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、17304行目）で確認）
  - 高度なバッテリー使用量（`settings get global advanced_battery_usage_amount`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー ADVANCED_BATTERY_USAGE_AMOUNT が高度なバッテリー使用量（値は0〜100）である旨を同 Settings.java（17839行目）で確認。Settings.Global の未使用キー80件から選定）
  - モックテストにシナリオQTを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - 通知ブロックヘルパーの連続却下上限（`settings get global blocking_helper_streak_limit`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー BLOCKING_HELPER_STREAK_LIMIT が通知ブロックヘルパー表示判定の一つである連続却下の最長ストリーク（0より大きい整数）である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、17442行目）で確認）
  - カーネルCPUスレッド統計（`settings get global kernel_cpu_thread_reader`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー KERNEL_CPU_THREAD_READER がスレッド別CPU使用統計の収集設定（num_buckets／collected_uids／minimum_total_cpu_usage_millis）である旨を同 Settings.java（17718行目）で確認。Settings.Global の未使用キー75件から選定）
  - モックテストにシナリオQUを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - アプリ時間制限の使用ソース（`settings get global app_time_limit_usage_source`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー APP_TIME_LIMIT_USAGE_SOURCE がアプリ時間制限の使用ソース（0=未指定／1=タスクルートアプリ／2=現在のアプリ）である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、14712行目）で確認）
  - 物理スロットで有効なサブスクリプション（`settings get global enabled_subscription_for_slot`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー ENABLED_SUBSCRIPTION_FOR_SLOT が物理スロットで有効なサブスクリプションである旨を同 Settings.java（17254行目）で確認。Settings.Global の未使用キー76件から選定）
  - モックテストにシナリオQVを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - 平均放電時間（`settings get global average_time_to_discharge`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー AVERAGE_TIME_TO_DISCHARGE が過去の放電率に基づくバッテリーの平均放電時間（long値）である旨を AOSP frameworks/base の Settings.java（android-14.0.0_r1、15555行目）で確認）
  - ネットワーク位置情報への同意（`settings get global network_location_opt_in`）：値が設定されている場合は「検出あり」に分類し、未設定（空／null）の場合は「検出なし」（Settings.Global のキー NETWORK_LOCATION_OPT_IN がネットワーク位置情報プロバイダ（NLP）へのユーザー同意の有無である旨を同 Settings.java（18721行目）で確認。Settings.Global の未使用キー62件から選定）
  - モックテストにシナリオQWを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - Awareの許可（`settings get global aware_allowed`）：値が1（許可）の場合は「検出あり」に分類し、0（不許可）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー AWARE_ALLOWED = "aware_allowed" を AOSP の GlobalSettingsValidators（android-34）で BOOLEAN_VALIDATOR として登録されていることを確認）
  - TAREの有効状態（`settings get global enable_tare`）：値が1または2（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー ENABLE_TARE = "enable_tare" を AOSP の GlobalSettingsValidators（android-34）で DiscreteValueValidator {"0","1","2"} として登録されていることを確認）
  - モックテストにシナリオNKを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - アンビエント低ビット（`settings get global ambient_low_bit_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー AMBIENT_LOW_BIT_ENABLED = "ambient_low_bit_enabled" を AOSP frameworks/base の Settings.java（android14-release、18296行目）で確認、Whether the ambient low bit mode is enabled の記載あり）
  - Wear自動再開タイムアウトのユーザー設定（`settings get global wear_activity_auto_resume_timeout_set_by_user`）：値が1（設定済み）の場合は「検出あり」に分類し、0（未設定）の場合は「検出なし」、取得できない場合は「未確認」（同 WEAR_ACTIVITY_AUTO_RESUME_TIMEOUT_SET_BY_USER = "wear_activity_auto_resume_timeout_set_by_user" を確認、18468行目、1 for true, 0 for false の記載あり）
  - モックテストにシナリオNJを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - アンビエント傾けブライト（`settings get global ambient_tilt_to_bright`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー AMBIENT_TILT_TO_BRIGHT = "ambient_tilt_to_bright" を AOSP frameworks/base の Settings.java（android14-release、18254行目）で確認、Whether ambient tilt to bright is enabled の記載あり）
  - ドック時アンビエント強制（`settings get global ambient_force_when_docked`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 AMBIENT_FORCE_WHEN_DOCKED = "ambient_force_when_docked" を確認、18290行目、Whether to force ambient when docked の記載あり）
  - モックテストにシナリオNIを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - アンビエント傾けウェイク（`settings get global ambient_tilt_to_wake`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー AMBIENT_TILT_TO_WAKE = "ambient_tilt_to_wake" を AOSP frameworks/base の Settings.java（android14-release、18236行目）で確認、Whether ambient tilt to wake is enabled の記載あり）
  - アンビエントタッチウェイク（`settings get global ambient_touch_to_wake`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 AMBIENT_TOUCH_TO_WAKE = "ambient_touch_to_wake" を確認、18248行目、Whether ambient touch to wake is enabled の記載あり）
  - モックテストにシナリオNHを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - 自動Wi-Fi（`settings get global auto_wifi`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー AUTO_WIFI = "auto_wifi" を AOSP frameworks/base の Settings.java（android14-release、18099行目）で確認、Whether the auto wifi toggle setting is enabled の記載と AUTO_WIFI_ENABLED = 1／AUTO_WIFI_DISABLED = 0 の定義あり）
  - 充電中の常時表示無効化（`settings get global disable_aod_while_plugged`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 DISABLE_AOD_WHILE_PLUGGED = "disable_aod_while_plugged" を確認、18712行目、Whether to disable AOD while plugged (0 = false, 1 = true) の記載あり）
  - モックテストにシナリオNGを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - バグレポート（`settings get global bug_report`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー BUG_REPORT = "bug_report" を AOSP frameworks/base の Settings.java（android14-release、18042行目）で確認、Whether the bug report is enabled の記載と BUG_REPORT_ENABLED = 1／BUG_REPORT_DISABLED = 0 の定義あり）
  - スマートイルミネート（`settings get global smart_illuminate_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 SMART_ILLUMINATE_ENABLED = "smart_illuminate_enabled" を確認、18054行目、The enabled/disabled state of the SmartIlluminate の記載あり）
  - モックテストにシナリオNFを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - プロキシ切断時のWi-Fiオン（`settings get global wifi_on_when_proxy_disconnected`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー WIFI_ON_WHEN_PROXY_DISCONNECTED = "wifi_on_when_proxy_disconnected" を AOSP frameworks/base の Settings.java（android14-release、15013行目）で確認、Type: int (0 for false, 1 for true) Default: 1 の記載あり）
  - 設定プロバイダの旧バージョン復元スキップ上書き（`settings get global override_settings_provider_restore_any_version`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 OVERRIDE_SETTINGS_PROVIDER_RESTORE_ANY_VERSION = "override_settings_provider_restore_any_version" を確認、16491行目、If set to 1, SettingsProvider's restoreAnyVersion attribute will be ignored の記載あり）
  - モックテストにシナリオNEを追加
- シェル版のセクション5（開発者向け設定）に2項目を追加（Settings.Global）
  - ネイティブフラグヘルスチェック（`settings get global native_flags_health_check_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（Settings.Global のキー NATIVE_FLAGS_HEALTH_CHECK_ENABLED = "native_flags_health_check_enabled" を AOSP frameworks/base の Settings.java（android14-release、17726行目）で確認、The value "1" enables native flags health check; otherwise it's disabled の記載あり）
  - 位置情報設定から権限へのリンク（`settings get global location_settings_link_to_permissions_enabled`）：値が1（有効）の場合は「検出あり」に分類し、0（無効）の場合は「検出なし」、取得できない場合は「未確認」（同 LOCATION_SETTINGS_LINK_TO_PERMISSIONS_ENABLED = "location_settings_link_to_permissions_enabled" を確認、16431行目、Set to 0 to disable の記載あり）
  - モックテストにシナリオNDを追加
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
