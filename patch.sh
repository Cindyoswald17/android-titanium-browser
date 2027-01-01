#!/bin/bash

mkdir -p chrome/android/java/res_titanium_base
cp $SCRIPT_DIR/res/drawable/themed_app_icon.xml chrome/android/java/res_titanium_base/drawable/themed_app_icon.xml
for icon in $(find chrome/android/java/res_titanium_base -type f -name '*.png'); do convert $icon -fill '#6D28D9' -tint 36 $icon && $SCRIPT_DIR/res/icon.sh $icon; done
sed -i 's|<application |<application android:extractNativeLibs="false" |' chrome/android/java/AndroidManifest.xml
sed -i 's|<data android:mimeType="message/rfc822"/>|<data android:mimeType="message/rfc822"/><data android:mimeType="application/pdf"/>|' chrome/android/java/AndroidManifest.xml
sed -i '/com.google.ar.core.min_apk_version/d' third_party/arcore-android-sdk-client/AndroidManifest_basesplit.xml
# sed -i 's|Google LLC|jqssun, Google LLC|' chrome/browser/ui/android/strings/android_chrome_strings.grd

cp -r $SCRIPT_DIR/extensions/dist titanium/
cp $SCRIPT_DIR/extensions/stage_bundled_extensions.inc titanium/dist/
sed -i 's|"//chrome/android/webapk/libs/runtime_library:runtime_library_assets",|&"//titanium/dist:extension_assets",|' chrome/android/BUILD.gn
sed -i 's|if (!base::PathService::Get(base::DIR_MODULE, \&cur)) {|if (!base::PathService::Get(chrome::DIR_USER_DATA, \&cur)) {|' chrome/common/chrome_paths.cc
# GERAL-FIX 30 Des 2026: staging bundled extension DINYALAKAN lagi
# (paritas upstream Titanium). Isolasi 28 Des dimatikan untuk dugaan
# deadlock splash, tetapi akar crash terbukti PreferenceKeyRegistries
# asserts (logcat 29 Des), bukan ekstensi. Catatan jujur: bundled.json
# di CI saat ini kosong {} sehingga staging ini no-op untuk ekstensi
# bawaan; ekstensi manual seperti OKX tidak lewat jalur ini. Yang
# dipulihkan adalah paritas kode upstream persis Titanium ori yang
# popup ekstensinya jalan di Vivo Y18 yang sama.
sed -i 's|#include "extensions/buildflags/buildflags.h"|&\n#include "titanium/dist/stage_bundled_extensions.inc"|' chrome/browser/extensions/external_pref_loader.cc
sed -i 's|ReadStandaloneExtensionPrefFiles(prefs);|&StageBundledExtensions(base_path_id_, base_path_, prefs);|' chrome/browser/extensions/external_pref_loader.cc
sed -i 's|if (extension.location() == mojom::ManifestLocation::kCommandLine) {|if (extension.location() == mojom::ManifestLocation::kExternalPref) return false;\n&|' chrome/browser/extensions/extension_safety_check_utils.cc

sed -i '/android_apk_or_module_srcjar_deps_common/{n;s|if (!_omit_dex) {|if (_is_base_module \&\& !_omit_dex) {|}' build/config/android/rules.gni
sed -i '/safelyRemovePreference(prefFragment/d' titanium/chromium_src/chrome/browser/language/android/java/src/org/chromium/chrome/browser/language/settings/LanguageSettingsExt.java # language
sed -i '/safelyRemovePreference($/{N;/PREF_JAVASCRIPT_OPTIMIZER/d}' titanium/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/privacy/settings/PrivacySettingsExt.java # optimizer
sed -i 's|if (!Intent\.ACTION_VIEW\.equals(intent\.getAction())) {|if (!Intent.ACTION_VIEW.equals(intent.getAction()) \|\| !android.webkit.URLUtil.isNetworkUrl(IntentHandler.getUrlFromIntent(intent))) {|' titanium/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/LaunchIntentDispatcherHooks.java # scheme guard
sed -i 's|if (urlFromIntent == null) {|if (!android.webkit.URLUtil.isNetworkUrl(urlFromIntent)) {|' titanium/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/LaunchIntentDispatcherHooks.java # scheme guard
sed -i 's|static void maybeModifyCustomTabIntents(Intent intent) {|& if (!android.webkit.URLUtil.isNetworkUrl(IntentHandler.getUrlFromIntent(intent))) { return; }|' titanium/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/LaunchIntentDispatcherHooks.java # scheme guard
sed -i 's|readBoolean(getSettingsPreferenceKey(moduleType), true)|readBoolean(getSettingsPreferenceKey(moduleType), !HomeModulesUtils.belongsToEducationalTipModule(moduleType))|' chrome/browser/magic_stack/android/java/src/org/chromium/chrome/browser/magic_stack/HomeModulesConfigManager.java # ntp
sed -i 's|private static boolean verifyPackage(Context ctx, String pkgName, byte\[\] sha256CertDigestBytes) {|& if (true) return false; |' titanium/android_config/parser/java/src/app/titanium/config/TitaniumConfParser.java # config parser
sed -i 's|static boolean isSupported() {|& if (android.os.Build.VERSION.SDK_INT < 31) return false;|;s|LocationManager locationManager, LocationListener listener) {|& if (android.os.Build.VERSION.SDK_INT < 31) return false;|' titanium/chromium_src/services/downstream/device/geolocation/android/java/src/org/chromium/device/geolocation/CoarseLocationRequests.java # api
sed -i '/private static boolean isLocalNetworkAccessPermissionRequired() {/{n;s|return true;|return Build.VERSION.SDK_INT >= 37;|}' components/permissions/android/java/src/org/chromium/components/permissions/PermissionUtil.java # api

# sed -i 's|int ExpirationMilestoneForFlag(const char\* flag) {|int ExpirationMilestoneForFlag(const char* flag) { if ((true)) return -1;|' chrome/browser/unexpire_flags.cc
for flag in "align-wakeups" "android-bottom-bar" "cct-open-in-browser-button-if-allowed-by-embedder" "darken-websites-checkbox-in-themes-setting" "enable-accessibility-sequential-focus" "enforce-incognito-isolation" "inline-pdf-v2" "lock-controls-on-tablets-v2" "offline-auto-fetch" "use-fullscreen-insets-api"; do
    sed -i "/\"name\": \"$flag\"/,/}/ s/\"expiry_milestone\": [0-9]\+/\"expiry_milestone\": -1/" chrome/browser/flag-metadata.json
done
sed -i 's|newFlag(OmniboxFeatureList.OMNIBOX_SITE_SEARCH, FeatureState.ENABLED_IN_TEST);|newFlag(OmniboxFeatureList.OMNIBOX_SITE_SEARCH, FeatureState.ENABLED_IN_PROD);|' components/omnibox/common/android/java/src/org/chromium/components/omnibox/OmniboxFeatures.java # search
sed -i 's|BASE_FEATURE(kOmniboxSiteSearch, DISABLED);|BASE_FEATURE(kOmniboxSiteSearch, ENABLED);|' components/omnibox/common/omnibox_features.cc # search

sed -i '/#if BUILDFLAG(IS_DESKTOP_ANDROID)/{
a\
feature_overrides.EnableFeature(chrome::android::kSubmenusInAppMenu);\
feature_overrides.EnableFeature(features::kAndroidDevToolsFrontend);\
feature_overrides.EnableFeature(kAndroidMediaPicker);\
feature_overrides.EnableFeature(features::kUserMediaScreenCapturing);\
feature_overrides.EnableFeature(media::kAndroidEnableBackgroundMediaCapturing);\
feature_overrides.EnableFeature(media::kAutoPictureInPictureAndroid);\
feature_overrides.EnableFeature(chrome::android::kLoadAllTabsAtStartup);\
feature_overrides.EnableFeature(chrome::android::kChromeNativeUrlOverriding);\
feature_overrides.EnableFeature(download::features::kEnableDownloadSaveAsContextMenu);\
#if 0
d}
/#include "components\/autofill\/core\/common\/autofill_features.h"/a#include "components/download/public/common/download_features.h"' chrome/browser/chrome_browser_field_trials.cc
sed -i '/{"load-all-tabs-at-startup",/,/},/d' chrome/browser/about_flags.cc
# GERAL-FIX 30 Des 2026: switch disable-vulkan DICABUT (paritas
# upstream Titanium). Isolasi 28 Des untuk dugaan hang GPU splash;
# akar crash terbukti PreferenceKeyRegistries asserts, bukan GPU.
# Gejala 30 Des: OKX terpasang+tersemat+terdeteksi dApp, tetapi popup
# wallet tidak pernah tampil (ketuk ikon diam, connect mentok spinner).
# Popup ekstensi adalah WebContents di AnchoredPopupWindow fullscreen
# (patch ext: fullscreen resize 100000x100000); surface popup adalah
# satu-satunya jalur render yang berbeda dari browsing biasa yang
# normal, dan disable-vulkan adalah satu-satunya perbedaan GPU dari
# Titanium ori yang popup-nya jalan di perangkat sama. Hipotesis
# terkuat yang bisa diuji satu build: pulihkan Vulkan upstream.

# accessibility
sed -i 's|ChromeAccessibilityUtil.get().isAccessibilityEnabled()|org.chromium.ui.accessibility.AccessibilityState.isComplexUserInteractionServiceEnabled() \|\| org.chromium.ui.accessibility.AccessibilityState.isTouchExplorationEnabled()|' chrome/android/java/src/org/chromium/chrome/browser/tab/TabStateBrowserControlsVisibilityDelegate.java
sed -i 's|AccessibilityState.isPerformGesturesEnabled()|(AccessibilityState.isComplexUserInteractionServiceEnabled() \|\| AccessibilityState.isTouchExplorationEnabled())|' chrome/browser/ui/messages/android/java/src/org/chromium/chrome/browser/ui/messages/snackbar/SnackbarManager.java

# task
# sed -i '0,/modelList.add(buildSettingsItem());/s//modelList.add(mMoreToolsItemBuilder.buildTaskManagerItem());modelList.add(mMoreToolsItemBuilder.buildDevToolsItem());&/' chrome/android/java/src/org/chromium/chrome/browser/tabbed_mode/TabbedAppMenuPropertiesDelegate.java
sed -i '/BASE_FEATURE(kTaskManagerClank,/,/);/ s/base::FEATURE_DISABLED_BY_DEFAULT/base::FEATURE_ENABLED_BY_DEFAULT/' chrome/browser/task_manager/common/task_manager_features.cc
sed -i 's|^\( *\)super.onCreate(savedInstanceState);$|\1org.chromium.chrome.browser.init.ChromeBrowserInitializer.getInstance().handleSynchronousStartup();\n&|' chrome/browser/task_manager/internal/android/java/src/org/chromium/chrome/browser/task_manager/ui/TaskManagerActivity.java

# dev
if version_lt "$VERSION" "156.0.8060.0"; then
sed -i 's|!DeviceFormFactor.isNonMultiDisplayContextOnTablet(mContext)|(false \&\& &)|' chrome/android/java/src/org/chromium/chrome/browser/tabbed_mode/MoreToolsItemBuilder.java
sed -i 's|boolean shouldShowDeveloperMenu() {|boolean shouldShowDeveloperMenu() { if (true) return DevToolsWindowAndroid.isDevToolsAllowedFor(getProfile(), mItemDelegate.getWebContents());|' chrome/android/java/src/org/chromium/chrome/browser/contextmenu/ChromeContextMenuPopulator.java
else
sed -i 's|DeviceFormFactor.isNonMultiDisplayContextOnTablet(context)|(true \|\| &)|' chrome/browser/devtools/android/java/src/org/chromium/chrome/browser/devtools/DevToolsWindowAndroid.java
fi
sed -i 's|TabUtils.isUsingDesktopUserAgent(mItemDelegate.getWebContents())|(true \|\| TabUtils.isUsingDesktopUserAgent(mItemDelegate.getWebContents()))|' chrome/android/java/src/org/chromium/chrome/browser/contextmenu/ChromeContextMenuPopulator.java

# dev: incognito
sed -i 's|intent.putExtra(DevToolsActivity.WEB_CONTENTS_KEY, webContents);|&intent.putExtra("org.chromium.chrome.browser.devtools.DevTools.Incognito", webContents.isIncognito());|' chrome/android/java/src/org/chromium/chrome/browser/devtools/DevToolsActivity.java
sed -i 's|TabModel tabModel = getTabModelSelector().getModel(false);|TabModel tabModel = getTabModelSelector().getModel(getIntentDataProvider().isOffTheRecord());|' chrome/android/java/src/org/chromium/chrome/browser/devtools/DevToolsActivity.java
sed -i 's|import org.chromium.chrome.browser.flags.ActivityType;|&\nimport org.chromium.chrome.browser.flags.CustomTabProfileType;|' chrome/android/java/src/org/chromium/chrome/browser/devtools/DevToolsIntentDataProvider.java
sed -i '/^public class DevToolsIntentDataProvider extends BrowserServicesIntentDataProvider {$/a\ @Override public @CustomTabProfileType int getCustomTabMode() { return mIntent.getBooleanExtra("org.chromium.chrome.browser.devtools.DevTools.Incognito", false) ? CustomTabProfileType.INCOGNITO : CustomTabProfileType.REGULAR; }' chrome/android/java/src/org/chromium/chrome/browser/devtools/DevToolsIntentDataProvider.java
sed -i 's|case CustomTabProfileType.INCOGNITO:|& if (getIntentDataProvider().getActivityType() == ActivityType.DEV_TOOLS) return null;|' chrome/android/java/src/org/chromium/chrome/browser/customtabs/BaseCustomTabActivity.java

# dev: viewport
sed -i 's|<meta charset="utf-8">|&\n<meta name="viewport" content="width=device-width">|' third_party/devtools-frontend/src/front_end/entrypoint_template.html
sed -i '$a@media (max-width: 600px) { .settings-window-title, .tabbed-pane-header-tab-title { display: none; } .tabbed-pane-shadow.vertical-tab-layout .tabbed-pane-header-tabs { width: auto; } }' third_party/devtools-frontend/src/front_end/panels/settings/settingsScreen.css
sed -i 's|document_->GetSettings() ? |document_->GetSettings() \&\& !document_->IsViewSource() ? |' third_party/blink/renderer/core/css/resolver/viewport_style_resolver.cc
sed -i 's|kViewSourceLineWrappingEnabled, false|kViewSourceLineWrappingEnabled, true|' chrome/browser/prefs/browser_prefs.cc

# playback
sed -i 's|#if BUILDFLAG(IS_ANDROID)|#if 0|' content/public/renderer/render_frame_media_playback_options.cc

# ext: viewport
sed -i 's|<meta name="color-scheme" content="light dark">|&\n<meta name="viewport" content="width=device-width">|' chrome/browser/resources/extensions/extensions.html
sed -i 's|--extensions-card-width: 400px;|--extensions-card-width: 96%;|' chrome/browser/resources/extensions/item_list.css # card width
sed -i 's|--cr-toolbar-field-width: 680px;|--cr-toolbar-field-width: 96%;|' chrome/browser/resources/extensions/shared_vars.css # page content
sed -i 's|padding: 24px 60px 64px;|padding: 24px 0 64px;|' chrome/browser/resources/extensions/item_list.css # content wrapper
sed -i 's|touch-action: none;|touch-action: pan-y;|' chrome/browser/resources/extensions/toggle_row.css # scroll

# ext: mv2
sed -i 's|uncompiled_sources_ = \[|&\n  "browser_action.json",\n  "page_action.json",|' chrome/common/extensions/api/api_sources.gni
sed -i 's/api::webstore_private::MV2DeprecationStatus::kHardDisable)));/api::webstore_private::MV2DeprecationStatus::kNone)));/' extensions/browser/api/webstore_private/webstore_private_api.cc
sed -i 's/bool g_allow_mv2_for_testing = false;/bool g_allow_mv2_for_testing = true;/' extensions/browser/manifest_v2_handler.cc

# ext: off store
sed -i '/^bool OffStoreInstallAllowedByPrefs(/a\if (const auto\& o = item.GetRequestInitiator(); o \&\& o->scheme() == "chrome-extension") return true; for (const char* d : {"addons.opera.com", "operacdn.com", "microsoftedge.microsoft.com", "edge.microsoft.com", "delivery.mp.microsoft.com"}) if (item.GetURL().DomainIs(d) || item.GetReferrerUrl().DomainIs(d)) return true;' chrome/browser/download/download_crx_util.cc
# sed -i 's/bool g_allow_offstore_install_for_testing = false;/bool g_allow_offstore_install_for_testing = true;/' chrome/browser/download/download_crx_util.cc
sed -i 's|public static void maybeDefaultEnableWindowSetting(Activity activity, Profile profile) {$|&WebsitePreferenceBridge.setContentSettingCustomScope(profile, ContentSettingsType.REQUEST_DESKTOP_SITE, "[*.]chromewebstore.google.com", SITE_WILDCARD, ContentSetting.ALLOW);|' chrome/browser/ui/android/desktop_site/java/src/org/chromium/chrome/browser/desktop_site/DesktopSiteUtils.java # desktop

# ext: toolbar
sed -i '/<ViewStub/{N;N;N;N;N;N; /optional_button_stub/a\
        <ViewStub\
            android:id="@+id/extensions_toolbar_container_stub"\
            android:inflatedId="@+id/extensions_toolbar_container"\
            android:layout_width="wrap_content"\
            android:layout_height="?attr/toolbarButtonHeight"\
            android:layout_marginVertical="?attr/toolbarButtonMarginVertical" />
}' chrome/browser/ui/android/toolbar/java/res/layout/toolbar_phone.xml
sed -i 's|(ToolbarTablet) mToolbarLayout,|mToolbarLayout,|' chrome/android/java/src/org/chromium/chrome/browser/toolbar/ToolbarManager.java
sed -i '/\/\/ Draw the signin button if visible./i\        { View extContainer = findViewById(R.id.extensions_toolbar_container); if (extContainer != null \&\& extContainer.getVisibility() != View.GONE \&\& extContainer.getWidth() != 0) { canvas.save(); ViewUtils.translateCanvasToView(mToolbarButtonsContainer, extContainer, canvas); extContainer.draw(canvas); canvas.restore(); } }' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/top/ToolbarPhone.java

# ext: popup
sed -i '/public class RecyclerViewDelegate {$/a\public View getContainerView() { return mContainer; }' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionListCoordinator.java
sed -i '/private void showPopupOnAnchor() {/,/private void closePopup() {/ s|if (buttonView == null) {|if (false) {|' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionListMediator.java # scoped to showPopupOnAnchor
sed -i 's|buttonView.setIsPressed(true);|if (buttonView != null) buttonView.setIsPressed(true);|' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionListMediator.java
sed -i '/[[:space:]]mWindowAndroid,/!b;n;s|[[:space:]]buttonView,|buttonView != null ? buttonView : mRecyclerViewDelegate.getContainerView(),|' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionListMediator.java # set popup anchor
sed -i 's|new ViewRectProvider(anchorView)|& { @Override public boolean onPreDraw() { return org.chromium.ui.base.SelectFileDialog.isSelectingFile(mPopupWindowAndroid) \|\| super.onPreDraw(); } }|;s|occlusionTrackingAllowed= \*/ true) {$|& @Override public void requestPermissions(String[] permissions, org.chromium.ui.permissions.PermissionCallback callback) { windowAndroid.requestPermissions(permissions, callback); }|' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionPopup.java # file import

# ext: fullscreen
sed -i 's|#include "base/android/jni_string.h"|&\n#include "ui/base/device_form_factor.h"|' chrome/browser/ui/android/extensions/extension_action_popup_contents.cc
sed -i 's|render_frame_host->GetView()->EnableAutoResize(kMinSize, kMaxSize);|if (ui::GetDeviceFormFactor() == ui::DEVICE_FORM_FACTOR_PHONE) return;\n&|' chrome/browser/ui/android/extensions/extension_action_popup_contents.cc
sed -i '/^void ExtensionActionPopupContents::OnLoaded() {$/,/^}$/ s|^}$|if (ui::GetDeviceFormFactor() == ui::DEVICE_FORM_FACTOR_PHONE) Java_ExtensionActionPopupContents_resizeDueToAutoResize(AttachCurrentThread(), java_object_, 100000, 100000);\n}|' chrome/browser/ui/android/extensions/extension_action_popup_contents.cc
sed -i 's|mPopupWindowAndroid =$|{ View decor = activity.getWindow().getDecorView(); android.util.DisplayMetrics dm = activity.getResources().getDisplayMetrics(); webContents.setSize(Math.max(decor.getWidth(), dm.widthPixels), Math.max(decor.getHeight(), dm.heightPixels)); android.util.Log.i("GERAL-POPUP", "popup webcontents size set"); }\n&|' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionPopup.java # GERAL 30 Des: decor bisa 0 saat konstruksi -> popup tak terlihat; pakai display metrics + log diagnostik

# ext: pin
sed -i '/Pref.PIN_EXTENSIONS_MENU_BUTTON, this::updateMenuButtonPinState);$/a\if (!mPrefService.getBoolean(Pref.PIN_EXTENSIONS_MENU_BUTTON)) { mContainer.findViewById(R.id.extensions_menu_button).setVisibility(View.GONE); }' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionsToolbarCoordinatorImpl.java
sed -i '/"ExtensionsToolbarCoordinatorImpl.requestLayoutWithViewUtils()");$/a\if (!isMenuButtonPinned()) { mContainer.findViewById(R.id.extensions_menu_button).setVisibility(View.GONE); }' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionsToolbarCoordinatorImpl.java

# ext: incognito
sed -i 's|if (!context->IsOffTheRecord()) {|if (true) {|' extensions/browser/process_manager.cc
sed -i 's|public static boolean shouldOpenIncognitoAsWindow() {|public static boolean shouldOpenIncognitoAsWindow() { if (true) return true;|' chrome/browser/incognito/android/java/src/org/chromium/chrome/browser/incognito/IncognitoUtils.java

# ext: priority
sed -i 's|private @ChildProcessImportance int mEffectiveImportance;$|&private final boolean mIsExtensionProcess;|' content/public/android/java/src/org/chromium/content/browser/ChildProcessLauncherHelperImpl.java
sed -i 's|^ *if (!ApplicationStatus.isInitialized()) return;$|mIsExtensionProcess = Arrays.asList(commandLine).contains("--extension-process"); if (mIsExtensionProcess) mEffectiveImportance = ChildProcessImportance.IMPORTANT;&|' content/public/android/java/src/org/chromium/content/browser/ChildProcessLauncherHelperImpl.java
sed -i 's|@ChildProcessImportance int importance) {$|&if (mIsExtensionProcess) importance = ChildProcessImportance.IMPORTANT;|' content/public/android/java/src/org/chromium/content/browser/ChildProcessLauncherHelperImpl.java

# ext: process
sed -i '/^void ExtensionService::OnExtensionHostRenderProcessGone($/,/^}$/ s|^}$|content::RenderProcessHost* process = extension_host->render_process_host(); if (process \&\& base::TimeTicks::Now() - process->GetProcessLaunchedTime() < base::Minutes(1)) return; base::SingleThreadTaskRunner::GetCurrentDefault()->PostDelayedTask(FROM_HERE, base::BindOnce([](base::WeakPtr<ExtensionService> service, const ExtensionId\& id) { if (service \&\& !g_browser_process->IsShuttingDown() \&\& service->registry_->terminated_extensions().Contains(id)) service->extension_registrar_->ReloadExtensionWithQuietFailure(id); }, weak_ptr_factory_.GetWeakPtr(), extension_host->extension_id()), base::Seconds(3));}|' chrome/browser/extensions/extension_service.cc

# ext: settings
sed -i 's|"platforms": \["win", "mac"\]|"platforms": ["win", "mac", "desktop_android"]|' chrome/common/extensions/api/_manifest_features.json
sed -i '/^#if !BUILDFLAG(IS_ANDROID)$/{N;/extensions are only available on desktop/s|^#if !BUILDFLAG(IS_ANDROID)|#if 1|}' extensions/renderer/dispatcher.cc
sed -i 's|assert(enable_extensions)|assert(enable_extensions_core)|;s|"//chrome/browser/extensions/api/search",|&"//chrome/browser/extensions/api/settings_overrides",|;s|extensions::SessionsAPI::GetFactoryInstance();|&extensions::SettingsOverridesAPI::GetFactoryInstance();|;/#include "chrome\/browser\/extensions\/api\/sessions\/sessions_api.h"/a#include "chrome/browser/extensions/api/settings_overrides/settings_overrides_api.h"' chrome/browser/extensions/api/settings_overrides/BUILD.gn chrome/browser/extensions/api/BUILD.gn chrome/browser/extensions/api/api_browser_context_keyed_service_factories.cc # search

# ext: dialog
sed -i 's|.with(ModalDialogProperties.FILTER_TOUCH_FOR_SECURITY, true)|.with(ModalDialogProperties.FILTER_TOUCH_FOR_SECURITY, false)|' chrome/browser/ui/android/extensions/java/src/org/chromium/chrome/browser/ui/extensions/ExtensionInstallDialogBridge.java

# ext: locale
sed -i 's|while (!(locale_path = locales.Next()).empty()) {|&if (locale_path.IsContentUri()) { locale_path = path.Append(locales.GetInfo().GetName()); }|' extensions/common/manifest_handlers/default_locale_handler.cc
sed -i 's|while (!(locale_folder = locales.Next()).empty()) {|&if (locale_folder.IsContentUri()) { locale_folder = locale_path.Append(locales.GetInfo().GetName()); }|' extensions/common/extension_l10n_util.cc
sed -i '/extension_l10n_util::ValidateExtensionLocales($/,/error) &&$/{s|extension_l10n_util::ValidateExtensionLocales(|(extension_path_.IsVirtualDocumentPath() \|\| &|;s|error) &&|error)) \&\&|}' extensions/browser/unpacked_installer.cc

# ext: ntp
sed -i 's|if (isTabNtp \&\& !currentTab.isNativePage() \&\& !isTabWebUiNtp) {|if (isTabNtp \&\& !currentTab.isNativePage() \&\& !isTabWebUiNtp \&\& !UrlOverrideUtils.isNtpOverrideEnabled()) {|;s|HomeSurfaceTracker mHomeSurfaceTracker;|HomeSurfaceTracker mHomeSurfaceTracker = new HomeSurfaceTracker();|' chrome/android/java/src/org/chromium/chrome/browser/ChromeTabbedActivity.java
sed -i 's|params.setIsRendererInitiated(true);|if (!UrlUtilities.isNtpUrl(tabToRestore.url)) { &|;s|params.setInitiatorOrigin(Origin.createOpaqueOrigin());|& }|' chrome/android/java/src/org/chromium/chrome/browser/tabmodel/TabPersistentStoreImpl.java

# ext: app
sed -i 's|^  "app": {$|&\n    "platforms": ["chromeos", "linux", "mac", "win"],|' chrome/common/extensions/api/_api_features.json

# desktop: omnibox
sed -i 's/is_desktop_android = !!BUILDFLAG(IS_DESKTOP_ANDROID);/is_desktop_android = false;/' components/omnibox/browser/zero_suggest_verbatim_match_provider.cc
sed -i 's/is_android_mobile = is_android_any \&\& !is_android_desktop;/is_android_mobile = is_android_any \&\& is_android_desktop;/' components/omnibox/browser/autocomplete_result.cc
# sed -i 's|OmniboxCapabilities.hasDesktopExperience(context)|true|g' chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/FuseboxSessionState.java

# desktop: menu
sed -i 's|if (!IncognitoUtils.shouldOpenIncognitoAsWindow() \|\| is|if (!shouldShowNewIncognitoWindow() \|\| is|' chrome/android/java/src/org/chromium/chrome/browser/tabbed_mode/TabbedAppMenuPropertiesDelegate.java
sed -i 's|if (!separateIncognitoWindow \|\| is|if (!shouldShowNewIncognitoWindow() \|\| is|' chrome/android/java/src/org/chromium/chrome/browser/tabbed_mode/TabbedAppMenuPropertiesDelegate.java
sed -i 's|<item type="id" name="manage_all_windows_menu_id" />|&<item type="id" name="incognito_toggle_menu_id" />|' chrome/android/java/res/values/ids.xml # regular
sed -i 's|^\( *\)if (MultiWindowUtils.shouldShowManageWindowsMenu())|\1if (isIncognito \&\& MultiWindowUtils.isMultiInstanceApi31Enabled()) modelList.add(new ListItem(AppMenuHandler.AppMenuItemType.STANDARD, AppMenuItemUtils.buildModelForStandardMenuItem(mContext, getAppMenuItemTheme(), R.id.incognito_toggle_menu_id, R.string.accessibility_tabstrip_btn_incognito_toggle_incognito, R.drawable.ic_open_in_browser, false)));\n&|' chrome/android/java/src/org/chromium/chrome/browser/tabbed_mode/TabbedAppMenuPropertiesDelegate.java # regular
sed -i 's|if (id == R.id.manage_all_windows_menu_id) {|if (id == R.id.incognito_toggle_menu_id) { int w = MultiWindowUtils.getLastAccessedWindowIdExcludingSelf(mInstanceId, PersistedInstanceType.REGULAR); if (w != INVALID_WINDOW_ID) openWindow(w, NewWindowAppSource.WINDOW_MANAGER); else openNewWindow(false); return true; } &|' chrome/android/java/src/org/chromium/chrome/browser/multiwindow/MultiInstanceManagerApi31.java # regular

# crbug.com/406136787: load unpacked
sed -i 's|ResolveResult current = queryDocument(tree, rootUri, null);|if ("com.android.externalstorage.documents".equals(mAuthority) \&\& mRelativePath.length > 0) { String rel = String.join("/", mRelativePath); ResolveResult fast = queryDocument(tree, DocumentsContract.buildDocumentUriUsingTree(tree, mTreeId.endsWith(":") ? mTreeId + rel : mTreeId + "/" + rel), null); if (fast.status == FileError.FILE_OK) return fast; }\n&|' base/android/java/src/org/chromium/base/VirtualDocumentPath.java

# crbug.com/445475304: incognito back
sed -i 's|private void onTabChanged(@Nullable Tab tab) {|private void onTabChanged(@Nullable Tab tab) { if (tab != null \&\& tab.isIncognitoBranded()) { mSystemBackPressSupplier.set(true); return; }|' chrome/browser/back_press/android/java/src/org/chromium/chrome/browser/back_press/MinimizeAppAndCloseTabBackPressHandler.java

# crbug.com/431004500: incognito uaf
sed -i '/for (int i = 0; i < tab_list->GetTabCount(); ++i) {/i if (!tab_list) { continue; }' chrome/browser/extensions/api/tabs/tabs_api.cc

# crbug.com/40274462: incognito uaf
sed -i '/CONTENT_EXPORT static WebContents\* FromRenderFrameHost(RenderFrameHost\* rfh);/a\CONTENT_EXPORT static bool HasLiveWebContentsForBrowserContext(BrowserContext* browser_context);' content/public/browser/web_contents.h
sed -i '/^WebContentsImpl::WebContentsImpl(BrowserContext\* browser_context)/i\ bool WebContents::HasLiveWebContentsForBrowserContext(BrowserContext* browser_context) { for (WebContentsImpl* web_contents : WebContentsImpl::GetAllWebContents()) { if (web_contents->GetBrowserContext() == browser_context) { return true; } } return false; }' content/browser/web_contents/web_contents_impl.cc
sed -i '/#include "content\/public\/browser\/render_process_host.h"/a#include "content/public/browser/web_contents.h"' chrome/browser/profiles/profile_destroyer.cc
sed -i '/^void ProfileDestroyer::DestroyOTRProfileWhenAppropriateWithTimeout($/,/MaybeSendDestroyedNotification/{/  profile->MaybeSendDestroyedNotification();/i\
if (content::WebContents::HasLiveWebContentsForBrowserContext(profile)) { return; }
}' chrome/browser/profiles/profile_destroyer.cc

# crbug.com/444024982: api 31
sed -i 's/|| mSupportedProfileType == SupportedProfileType.REGULAR) {/|| mSupportedProfileType == SupportedProfileType.REGULAR || mSupportedProfileType == SupportedProfileType.MIXED) {/' chrome/android/java/src/org/chromium/chrome/browser/ChromeTabbedActivity.java
sed -i 's/|| mSupportedProfileType == SupportedProfileType.OFF_THE_RECORD) {/|| mSupportedProfileType == SupportedProfileType.OFF_THE_RECORD || mSupportedProfileType == SupportedProfileType.MIXED) {/' chrome/android/java/src/org/chromium/chrome/browser/ChromeTabbedActivity.java

export PATCHED=1

# ============================================================
# GERAL-ASSERT 31 Des 2026 (diagnosis build 22): semua blok
# GERAL di bawah FAIL-FAST. Pola tidak cocok / total 0 / file
# target hilang = exit 1 sebelum compile, bukan APK salah
# terbit yang membakar kuota Geral 410 MB. set -e TIDAK
# dinyalakan global karena patch.sh di-source build.sh dan
# sed upstream Titanium di atas punya semantik sendiri;
# sebagai gantinya tiap heredoc Python diakhiri
# '|| geral_fail ...' dan tiap total wajib di-assert di
# dalam Python (sys.exit(1) bila di bawah ambang).
# ============================================================
geral_fail() {
  echo "GERAL-ASSERT GAGAL: $1 -- berhenti sebelum compile, jangan install APK dari run ini"
  echo "::error title=GERAL-ASSERT GAGAL::$1"
  exit 1
}
# Audit 2 Jan 2027 (run #34): anotasi generik "blok X gagal"
# memaksa buka log untuk tahu assert mana. Semua heredoc Python
# GERAL lewat wrapper ini: output tetap dicetak utuh, dan bila
# rc != 0 baris GERAL-ASSERT/traceback pertama diangkat jadi
# anotasi ::error spesifik yang terbaca tanpa login log.
geral_run_py() {
  local out rc detail
  out=$(python3 - "$@" 2>&1); rc=$?
  printf '%s\n' "$out"
  if [ "$rc" -ne 0 ]; then
    # Run #35: grep pertama hanya mengangkat baris "Traceback
    # (most recent call last):" yang tidak menyebut akar.
    # Prioritas: baris GERAL-ASSERT, lalu baris exception
    # terakhir (NameError: ...), lalu baris non-kosong terakhir.
    detail=$(printf '%s\n' "$out" | grep -m1 -E 'GERAL-ASSERT GAGAL|GERAL-CRASH-UPSTREAM GAGAL|GERAL-FIX GAGAL' || true)
    if [ -z "$detail" ]; then
      detail=$(printf '%s\n' "$out" | grep -E '^[A-Za-z_.]*(Error|Exception|Interrupt|Exit)(:|$)' | tail -n 1 || true)
    fi
    if [ -z "$detail" ]; then
      detail=$(printf '%s\n' "$out" | grep -v '^[[:space:]]*$' | tail -n 1 || true)
    fi
    detail=$(printf '%s' "$detail" | cut -c1-500 | sed 's/%/%25/g; s/\r/%0D/g')
    [ -n "$detail" ] && echo "::error title=GERAL-ASSERT GAGAL::$detail"
  fi
  return $rc
}

# GERAL-OVERLAY label+tema (30 Des 2026: nama final pilihan Geral
# "Jakarta Society Browser", UI ungu dominan + tulisan nama di
# halaman awal; package tetap com.geral.browser, internal Titanium)
# Label tampil Jakarta Society Browser (internal tetap Titanium)
for f in $(grep -rl '>Titanium<\|>Geral Browser<' chrome/android/java/res* 2>/dev/null); do
  sed -i 's/>Titanium</>Jakarta Society Browser</g; s/>Geral Browser</>Jakarta Society Browser</g' "$f" || true
done
GERAL_LABEL_N=$(grep -rl 'Jakarta Society Browser' chrome/android/java/res* 2>/dev/null | wc -l)
echo "GERAL-UI label Jakarta Society Browser: $GERAL_LABEL_N file res"
[ "$GERAL_LABEL_N" -ge 1 ] || geral_fail "label Jakarta Society Browser tidak ada di res (total $GERAL_LABEL_N)"
# Aksen tema: palet Contoh 2 pilihan Geral 30 Des 2026 (gradasi
# violet-magenta, aksen cyan, glassmorphism) dibuat sedikit lebih
# gelap sesuai permintaannya "Ini bagus warnanya bisa buat sedikit
# gelap": violet dalam #6D28D9, magenta gelap #A21CAF, cyan
# #06B6D4, violet muda #C084FC mengganti biru Google di values.
for f in $(grep -rl '#1A73E8\|#4285F4\|#8AB4F8\|#A8C7FA' chrome/android/java/res*/values* components/browser_ui/styles/android/java/res*/values* 2>/dev/null); do
  sed -i 's/#1A73E8/#6D28D9/g; s/#4285F4/#A21CAF/g; s/#8AB4F8/#06B6D4/g; s/#A8C7FA/#C084FC/g' "$f" || true
done
# Surface ungu sangat gelap (Contoh 2 digelapkan) mengganti abu
# gelap Google di file values
for f in $(grep -rl '#202124\|#292A2D\|#303134' chrome/android/java/res*/values* components/browser_ui/styles/android/java/res*/values* 2>/dev/null); do
  sed -i 's/#202124/#12081F/g; s/#292A2D/#1B1030/g; s/#303134/#2A1B47/g' "$f" || true
done
# Matikan dynamic color Material You (warna wallpaper cokelat di
# Vivo Y18 menimpa tema ungu).
# Bukti run #23 + #25 dry-run (31 Des 2026): definisi
# kDynamicColorAndroid TIDAK ADA SAMA SEKALI di
# chrome/browser/flags/android/chrome_feature_list.cc checkout
# Titanium/Vanadium 159 (pre-state definisi 0 enabled 0 disabled
# 0) -- bukan "sudah disabled patch upstream" seperti dugaan
# perbaikan run #23. Upstream Chromium sekarang menjalankan
# dynamic color tanpa feature C++ itu: docs/ui/android/
# dynamic_colors.md menyebut ChromeBaseAppCompatActivity.
# applyThemeOverlays() memanggil DynamicColors.
# applyToActivityIfAvailable() langsung, dan choke point-nya
# shouldApplyDynamicColors() di Java. Blok UI 31Des di bawah
# yang meng-assert jalur Java itu (gate dipaksa false, semua
# panggilan DynamicColors dinetralkan, sisa 0, fail-fast).
# Blok ini tetap jujur dua arah:
# - Definisi feature dicari di SEMUA file feature-list kandidat
#   (chrome flags .cc/.h, ui/android, browser_ui styles).
#   Ketemu -> wajib berakhir FEATURE_DISABLED_BY_DEFAULT,
#   enabled tersisa = gagal.
# - Tidak ketemu di mana pun -> ketiadaan itu hanya lolos bila
#   gate Java shouldApplyDynamicColors terbukti ada di checkout
#   (jalur penggantinya nyata dan di-assert blok 31Des).
#   Definisi tidak ada DAN gate Java tidak ada = gagal, karena
#   berarti kita tidak tahu dynamic color dikendalikan dari mana.
geral_run_py <<'GERAL_PY'
import pathlib, re, sys
candidates = [
    "chrome/browser/flags/android/chrome_feature_list.cc",
    "chrome/browser/flags/android/chrome_feature_list.h",
    "ui/android/ui_feature_list.cc",
    "ui/android/ui_feature_list.h",
    "components/browser_ui/styles/android/browser_ui_style_features.cc",
    "components/browser_ui/styles/android/browser_ui_style_features.h",
]
# Definisi persis, bukan entri array kFeaturesExposedToJava.
pat = re.compile(
    r"(kDynamicColor(?:Buttons)?Android\s*\{\s*"
    r"\"DynamicColor(?:Buttons)?Android\"\s*,\s*base::)"
    r"FEATURE_(ENABLED|DISABLED)_BY_DEFAULT")
decl = re.compile(r"extern const base::Feature kDynamicColor(?:Buttons)?Android\s*;")
searched = []
post_enabled = post_disabled = declarations = 0
for name in candidates:
    p = pathlib.Path(name)
    if not p.exists():
        print("GERAL-UI dynamic color kandidat tidak ada:", name)
        continue
    searched.append(name)
    t = p.read_text(errors="ignore")
    found = pat.findall(t)
    declarations += len(decl.findall(t))
    pre_e = sum(1 for _, s in found if s == "ENABLED")
    pre_d = sum(1 for _, s in found if s == "DISABLED")
    print("GERAL-UI dynamic color pre-state: definisi", len(found),
          "enabled", pre_e, "sudah disabled", pre_d, "di", p)
    t2, _ = pat.subn(r"\1FEATURE_DISABLED_BY_DEFAULT", t)
    if t2 != t:
        p.write_text(t2)
        t = t2
    post = pat.findall(t)
    post_enabled += sum(1 for _, s in post if s == "ENABLED")
    post_disabled += sum(1 for _, s in post if s == "DISABLED")
print("GERAL-UI dynamic color post-state: file dicari", len(searched),
      "definisi disabled", post_disabled, "enabled tersisa", post_enabled,
      "deklarasi header", declarations)
print("GERAL-UI dynamic color total:", post_disabled)
if post_enabled:
    print("GERAL-ASSERT GAGAL: definisi dynamic color masih enabled")
    sys.exit(1)
if post_disabled >= 1:
    sys.exit(0)
# Definisi tidak ada di semua kandidat: wajib buktikan gate Java.
gate_files = [str(p) for p in pathlib.Path("chrome/android/java").rglob(
    "ChromeBaseAppCompatActivity.java")
    if "shouldApplyDynamicColors" in p.read_text(errors="ignore")]
print("GERAL-UI dynamic color definisi C++ tidak ada; gate Java "
      "shouldApplyDynamicColors ditemukan di:", gate_files)
if gate_files:
    print("GERAL-UI dynamic color dikendalikan gate Java, "
          "di-assert blok UI 31Des di bawah")
    sys.exit(0)
print("GERAL-ASSERT GAGAL: definisi C++ tidak ada dan gate Java "
      "shouldApplyDynamicColors tidak ditemukan")
sys.exit(1)
GERAL_PY
[ $? -eq 0 ] || geral_fail "blok dynamic color pertama gagal (lihat traceback GERAL di log)"
# Tulisan nama di halaman awal: judul tab baru + hint kotak cari NTP.
# Bukti run #26 dry-run (31 Des 2026): blok lama mencari
# strings.xml bernama new_tab_page_title/search_box_hint dan
# totalnya 0. Di checkout Chromium string Android TIDAK ada di
# strings.xml sumber -- strings.xml itu hasil generate GRIT saat
# build. Sumbernya file .grd/.grdp: judul NTP yang dipakai
# NewTabPage.java adalah R.string.new_tab_title, definisinya
# message IDS_NEW_TAB_TITLE di components/
# new_or_sad_tab_strings.grdp; hint kotak cari NTP yang dipakai
# SearchBoxViewBinder.java adalah R.string.omnibox_empty_hint,
# definisinya message IDS_OMNIBOX_EMPTY_HINT di .grd string
# Android (java_strings_grd menurunkan nama R.string dari nama
# message IDS_*). Jadi yang diedit isi <message> di .grd/.grdp,
# dengan strings.xml sebagai fallback bila fork menyediakannya.
# Mengubah teks sumber juga mengubah id terjemahan GRIT, jadi
# terjemahan xtb lama tidak menimpa teks baru ini di locale id.
# Assert per target, bukan total gabungan: judul wajib >=1 DAN
# hint wajib >=1, supaya satu yang kena tidak menutupi yang 0.
geral_run_py <<'GERAL_PY'
import pathlib, re, sys
# (label, nama message GRD, nama string.xml fallback, nilai baru)
targets = [
    ("judul NTP", "IDS_NEW_TAB_TITLE",
     ["new_tab_title", "new_tab_page_title"], "Jakarta Society Browser"),
    ("hint cari NTP", "IDS_OMNIBOX_EMPTY_HINT",
     ["omnibox_empty_hint", "search_box_hint", "ntp_search_box_hint"],
     "Cari atau ketik alamat"),
]
counts = {label: 0 for label, _, _, _ in targets}
for root in ["chrome", "components"]:
    base = pathlib.Path(root)
    if not base.exists():
        continue
    files = [p for pat in ("*.grd", "*.grdp", "strings.xml")
             for p in base.rglob(pat)]
    for p in files:
        t = p.read_text(errors="ignore")
        orig = t
        for label, grd_name, xml_names, val in targets:
            if p.suffix in (".grd", ".grdp"):
                # Isi message tanpa placeholder <ph>: ganti teksnya saja,
                # atribut name/desc utuh. Message ber-<ph> tidak disentuh
                # karena [^<]* berhenti di tag pertama.
                t, n = re.subn(
                    r'(<message\s+name="' + grd_name + r'"[^>]*>)[^<]*(</message>)',
                    r"\g<1>" + val + r"\g<2>", t)
            else:
                n = 0
                for xml_name in xml_names:
                    t, n1 = re.subn(
                        r'(<string\s+name="' + xml_name + r'"[^>]*>)[^<]*(</string>)',
                        r"\g<1>" + val + r"\g<2>", t)
                    n += n1
            if n:
                counts[label] += n
                print("GERAL-UI string", label, "diganti:", n, "di", p)
        if t != orig:
            p.write_text(t)
total = sum(counts.values())
print("GERAL-UI string halaman awal Jakarta Society Browser:", total,
      "string diganti", counts)
missing = [label for label, n in counts.items() if n < 1]
if missing:
    print("GERAL-ASSERT GAGAL: string halaman awal tidak ditemukan:",
          ", ".join(missing),
          "(cek nama message GRD di checkout 159)")
    sys.exit(1)
GERAL_PY
[ $? -eq 0 ] || geral_fail "blok string halaman awal gagal (lihat traceback GERAL di log)"
# Pastikan bundled extensions dist ada walau kosong
mkdir -p titanium/dist
[ -f titanium/dist/BUILD.gn ] || cp $SCRIPT_DIR/extensions/BUILD.gn titanium/dist/BUILD.gn
[ -f titanium/dist/bundled.json ] || echo '{}' > titanium/dist/bundled.json
[ -f titanium/dist/stage_bundled_extensions.inc ] || cp $SCRIPT_DIR/extensions/stage_bundled_extensions.inc titanium/dist/

# GERAL-FIX 29 Des 2026: crash startup PreferenceKeyRegistries NPE.
# Logcat Vivo Y18 (bugreport 29 Des 20:25 WIB): FATAL EXCEPTION
# ChromeTabbedActivity -> AsyncInitializationActivity.onCreate ->
# ProcessInitializationHandler.initializePreNativeLibraryLoad ->
# KnownPreferenceKeyRegistries.initializeKnownRegistries:
# NullPointerException bac.a() on null (registry null di set terpakai,
# kemungkinan dari patch Vanadium/Titanium SharedPreferencesManager
# untuk key close_tabs_on_exit/open_links_in_incognito). Validasi ini
# hanya jalan bila BuildConfig.ENABLE_ASSERTS, yang default-nya
# dcheck_always_on || !is_official_build; build official Titanium
# mematikannya, build non-official Geral menyalakannya. args.gn sudah
# enable_java_asserts=false; blok ini lapis kedua yang terarah:
# kedua method validasi jadi no-op persis perilaku build official.
# Null-check saja TIDAK cukup: sesudahnya assert false:message tetap
# melempar AssertionError selama asserts menyala.
GERAL_KPR=base/android/java/src/org/chromium/base/shared_preferences/KnownPreferenceKeyRegistries.java
sed -i -E 's|(public static void onRegistryUsed\([^)]*\) \{)|\1 if (true) return; // GERAL-FIX|' "$GERAL_KPR"
sed -i -E 's|(public static void initializeKnownRegistries\([^)]*\) \{)|\1 if (true) return; // GERAL-FIX|' "$GERAL_KPR"
if [ "$(grep -c 'GERAL-FIX' "$GERAL_KPR" 2>/dev/null)" -lt 2 ]; then
  echo "GERAL-FIX GAGAL: pola KnownPreferenceKeyRegistries tidak ditemukan, berhenti sebelum compile agar tidak menghasilkan APK crash lagi"
  exit 1
fi
echo "GERAL-FIX PreferenceKeyRegistries validation dimatikan (no-op, sama build official)"

# GERAL-FIX 30 Des 2026: verifikasi fail-fast jalur popup ekstensi.
# Sed upstream yang diam-diam tidak cocok menghasilkan APK yang
# popup-nya tidak pernah tampil tanpa error apa pun (gejala OKX
# 30 Des). Berhenti sebelum compile bila marker patch popup/staging
# tidak ada, atau disable-vulkan masih tersisa.
GERAL_POPUP_OK=1
grep -q 'getContainerView' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionListCoordinator.java || GERAL_POPUP_OK=0
grep -q 'getContainerView()' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionListMediator.java || GERAL_POPUP_OK=0
grep -q 'extensions_toolbar_container_stub' chrome/browser/ui/android/toolbar/java/res/layout/toolbar_phone.xml || GERAL_POPUP_OK=0
grep -q 'StageBundledExtensions(base_path_id_, base_path_, prefs)' chrome/browser/extensions/external_pref_loader.cc || GERAL_POPUP_OK=0
grep -q 'stage_bundled_extensions.inc' chrome/browser/extensions/external_pref_loader.cc || GERAL_POPUP_OK=0
if grep -q 'disable-vulkan' chrome/browser/chrome_browser_field_trials.cc; then GERAL_POPUP_OK=0; fi
if [ "$GERAL_POPUP_OK" -ne 1 ]; then
  echo "GERAL-FIX GAGAL: marker popup ekstensi/staging tidak lengkap atau disable-vulkan masih ada, berhenti sebelum compile"
  exit 1
fi
echo "GERAL-FIX jalur popup ekstensi terverifikasi: anchor fallback + toolbar container + staging aktif + Vulkan upstream"

# ============================================================
# GERAL-FIX 30 Des 2026 malam: hasil tes Geral build run #20
# (suffix 1798616675) di Vivo Y18, 6 masalah:
# 1 UI tidak berubah (NTP lavender terang, bukan ungu gelap
#   Contoh 2) 2 popup ekstensi OKX tetap tidak tampil
# 3 konektor Muse via relay tidak ada 4 pencarian DuckDuckGo,
#   tidak bisa browsing langsung 5 browsing agak berat
# 6 CAPTCHA tidak muncul.
# Diagnosis UI: patch warna sebelumnya hanya mengganti surface
# GELAP (#202124 dkk di values-night) dan aksen; HP Geral mode
# terang, jadi NTP memakai baseline terang + aksen violet muda
# = lavender. Obatnya bukan mengganti warna terang (kontras
# teks rusak), melainkan default tema GELAP + warna diperluas.
# ============================================================
geral_run_py <<'GERAL_PY'
import pathlib, re

# 1a. Default tema gelap: NightModeUtils.getThemeSetting()
# membaca ChromePreferenceKeys.UI_THEME_SETTING dengan default
# ThemeType.SYSTEM_DEFAULT. Instalasi bersih (uninstall wajib
# karena signature berganti) belum punya pref, jadi default
# ini yang menentukan tampilan pertama: paksa DARK.
total = 0
for p in pathlib.Path("chrome/browser/ui/android/night_mode").rglob("NightModeUtils.java"):
    t = p.read_text(errors="ignore"); orig = t
    t, n = re.subn(r"(getThemeSetting\(\)[^}]*?)ThemeType\.SYSTEM_DEFAULT",
                   r"\1ThemeType.DARK", t, flags=re.S)
    if t != orig:
        p.write_text(t)
    # Post-state: sudah DARK dari patch upstream juga lolos,
    # yang wajib adalah default akhirnya DARK, bukan jumlah flip.
    seg = re.search(r"getThemeSetting\(\)[^}]*", t, flags=re.S)
    dark = bool(seg and "ThemeType.DARK" in seg.group(0) and "ThemeType.SYSTEM_DEFAULT" not in seg.group(0))
    total += 1 if dark else 0
    print("GERAL-UI default tema gelap: flip", n, "post-state DARK", dark, "di", p)
print("GERAL-UI default tema gelap total:", total)
GERAL_FAILS = []
if total < 1: GERAL_FAILS.append("default tema gelap post-state bukan DARK")

# 1b. Dynamic color: perluas pencarian file feature list.
# Pola definisi-anchored sama blok pertama (run #25: definisi
# memang tidak ada di checkout 159; blok pertama meng-assert
# ketiadaan + gate Java, di sini hitungan post-state saja).
total = 0
pat_dc = re.compile(
    r"(kDynamicColor(?:Buttons)?Android\s*\{\s*"
    r"\"DynamicColor(?:Buttons)?Android\"\s*,\s*base::)"
    r"FEATURE_(ENABLED|DISABLED)_BY_DEFAULT")
for p in [pathlib.Path("chrome/browser/flags/android/chrome_feature_list.cc"),
          pathlib.Path("ui/android/ui_feature_list.cc"),
          pathlib.Path("components/browser_ui/styles/android/browser_ui_style_features.cc")]:
    if not p.exists():
        continue
    t = p.read_text(errors="ignore")
    t2, _ = pat_dc.subn(r"\1FEATURE_DISABLED_BY_DEFAULT", t)
    if t2 != t:
        p.write_text(t2)
        t = t2
    n = sum(1 for _, s in pat_dc.findall(t) if s == "DISABLED")
    total += n
    print("GERAL-UI dynamic color disabled post-state:", n, "di", p)
print("GERAL-UI dynamic color total (perluasan post-state; blok pertama sudah assert post-state):", total)

# 4. Mesin pencari default Google: Vanadium/Titanium mengganti
# fallback prepopulated ke duckduckgo.id di
# GetPrepopulatedFallbackSearch (upstream google.id). Kembalikan
# google.id agar omnibox langsung mencari ke Google; DuckDuckGo
# tetap tersedia di daftar pilihan Settings > Search engine.
p = pathlib.Path("components/search_engines/template_url_prepopulate_data.cc")
if p.exists():
    t = p.read_text(errors="ignore")
    # Flip HANYA di segmen GetPrepopulatedFallbackSearch: file ini
    # juga memuat definisi mesin DuckDuckGo sendiri, mengganti
    # semua duckduckgo.id di file akan merusak entri pilihannya.
    n = 0
    ok = False
    for m in re.finditer(r"GetPrepopulatedFallbackSearch", t):
        seg = t[m.start():m.start() + 2000]
        end = seg.find("\n}\n")
        if end >= 0:
            seg = seg[:end]
        if "duckduckgo.id" in seg or "google.id" in seg:
            seg2, n = re.subn(r"\bduckduckgo\.id\b", "google.id", seg)
            if n:
                t = t[:m.start()] + seg2 + t[m.start() + len(seg):]
                p.write_text(t)
            ok = "google.id" in seg2 and "duckduckgo.id" not in seg2
            break
    print("GERAL-SEARCH default Google: flip", n,
          "post-state fallback google.id", ok)
    if not ok: GERAL_FAILS.append("search fallback bukan google.id")
else:
    print("GERAL-SEARCH file prepopulate tidak ada")
    GERAL_FAILS.append("file template_url_prepopulate_data.cc tidak ada")

# 6. CAPTCHA tidak muncul: Vanadium memblokir cookie pihak
# ketiga secara default; challenge Cloudflare/Turnstile/
# hCaptcha butuh cookie pihak ketiga + storage iframe
# challenge, jadi widget kosong/spinner. Kembalikan default
# Chromium (izinkan di tab biasa). Bukan bypass CAPTCHA:
# challenge tetap harus dijawab Geral.
# Run #27 membuktikan registrasi boolean lama
# RegisterBooleanPref(kBlockThirdPartyCookies, ...) sudah
# TIDAK ADA di checkout 159 (post-state [] di cookie_settings.cc,
# policy_handler, unittest; nama konstantanya tinggal untuk
# migrasi/baca). Default modern ada di registrasi integer
# prefs::kCookieControlsMode di CookieSettings::RegisterProfilePrefs
# (cookie_settings.cc): upstream kIncognitoOnly (blokir hanya
# incognito) atau kOff, patch Vanadium/Debian menggesernya ke
# CookieControlsMode::kBlockThirdParty. Itu yang diflip balik
# ke kIncognitoOnly, hanya di dalam segmen registrasi itu
# (kBlockThirdParty di tempat lain, mis. perbandingan migrasi
# di factory, tidak disentuh). Boolean lama tetap diflip bila
# masih ada di fork lain. Assert post-state: segmen registrasi
# kCookieControlsMode ditemukan dan berakhir kIncognitoOnly/
# kOff tanpa kBlockThirdParty; boolean bila ada wajib false.
total = 0
for root in ["chrome/browser/prefs", "components/content_settings/core/browser",
             "chrome/browser/content_settings"]:
    for p in pathlib.Path(root).rglob("*.cc"):
        if "unittest" in p.name or "test" in p.name:
            continue
        t = p.read_text(errors="ignore")
        if "kCookieControlsMode" not in t and \
           "kBlockThirdPartyCookies" not in t:
            continue
        orig = t
        # Boolean lama (bila masih terdaftar di fork ini).
        t, nb = re.subn(
            r"(RegisterBooleanPref\(\s*(?:prefs::)?kBlockThirdPartyCookies\s*,\s*)true\b",
            r"\1false", t)
        post_bool = re.findall(
            r"RegisterBooleanPref\(\s*(?:prefs::)?kBlockThirdPartyCookies\s*,\s*(true|false)\b",
            t)
        # Segmen registrasi kCookieControlsMode sampai SYNCABLE_PREF).
        seg_pat = re.compile(
            r"RegisterIntegerPref\(\s*(?:prefs::)?kCookieControlsMode\b"
            r".*?SYNCABLE_PREF\s*\)", re.S)
        nm = [0]
        def _flip_seg(m):
            s2, k = re.subn(r"CookieControlsMode::kBlockThirdParty\b",
                            "CookieControlsMode::kIncognitoOnly", m.group(0))
            nm[0] += k
            return s2
        t = seg_pat.sub(_flip_seg, t)
        segs = seg_pat.findall(t)
        mode_ok = bool(segs) and all(
            ("kIncognitoOnly" in s or "CookieControlsMode::kOff" in s)
            and "CookieControlsMode::kBlockThirdParty" not in s
            for s in segs)
        bool_ok = all(v == "false" for v in post_bool)
        if t != orig:
            p.write_text(t)
        ok = mode_ok and bool_ok
        total += 1 if ok else 0
        print("GERAL-CAPTCHA cookie pihak ketiga: flip mode", nm[0],
              "flip boolean", nb, "segmen kCookieControlsMode", len(segs),
              "mode_ok", mode_ok, "post-state boolean", post_bool, "di", p)
        if segs and not mode_ok:
            for s in segs:
                print("GERAL-CAPTCHA segmen registrasi:", " ".join(s.split())[:300])
print("GERAL-CAPTCHA total:", total)
if total < 1: GERAL_FAILS.append("captcha cookie post-state bukan izinkan (registrasi kCookieControlsMode tidak ditemukan/masih kBlockThirdParty)")

# 5. LoadAllTabsAtStartup TIDAK dicabut lagi (koreksi 31 Des 2026):
# riset upstream membuktikan trio kLoadAllTabsAtStartup +
# kWebContentsDiscard + kLazyBrowserInterfaceBroker adalah invariant
# desktop-Android agar GetContents() non-null untuk tab restore;
# mencabutnya demi performa mengembalikan crash TabsEventRouter.
# Blok GERAL-CRASH-UPSTREAM di bawah memastikan trio aktif.
print("GERAL-PERF LoadAllTabsAtStartup dipertahankan (invariant anti-crash, bukan perf)")
if GERAL_FAILS:
    print("GERAL-ASSERT GAGAL blok 30Des malam:", "; ".join(GERAL_FAILS))
    import sys; sys.exit(1)
GERAL_PY
[ $? -eq 0 ] || geral_fail "blok 30Des malam tema/search/captcha gagal (lihat traceback GERAL di log)"

# 1c. Warna diperluas. Bukti run #29 dry-run (1 Jan 2027):
# assert ungu gagal karena dua kesalahan pola lama:
# (a) hex sumber yang dicari (#1A73E8 dkk) sudah tidak dipakai
#     palet Chromium 159 -- baseline_primary_40 sekarang
#     #0B57D0, 80 #A8C7FA, 50 #1B6EF3 di
#     ui/android/java/res/values/color_palette.xml, dan file
#     res lain hanya mereferensi @color/baseline_*/material_*;
# (b) assert grep hanya mencari di chrome/android + browser_ui
#     styles, tidak termasuk ui/android tempat palet tinggal,
#     jadi recolor yang kena pun tidak terlihat assert.
# Perbaikan jujur: recolor BERDASARKAN NAMA warna di
# color_palette.xml (sumber kebenaran palet UI), assert
# post-state per nama wajib, bukan sekadar hex ada di suatu
# tempat. Hex sed lama dipertahankan sebagai pelengkap.
for f in $(grep -rl '#1A73E8\|#8AB4F8\|#A8C7FA\|#202124\|#292A2D\|#303134\|#131314\|#1E1F20' chrome/browser/ui/android/*/java/res*/values* ui/android/java/res*/values* components/browser_ui/styles/android/java/res*/values* chrome/android/java/res*/values* 2>/dev/null); do
  sed -i 's/#1A73E8/#6D28D9/g; s/#8AB4F8/#06B6D4/g; s/#A8C7FA/#C084FC/g; s/#202124/#12081F/g; s/#292A2D/#1B1030/g; s/#303134/#2A1B47/g; s/#131314/#12081F/g; s/#1E1F20/#1B1030/g' "$f" || true
done
geral_run_py <<'GERAL_PY'
import pathlib, re, sys
p = pathlib.Path("ui/android/java/res/values/color_palette.xml")
if not p.exists():
    print("GERAL-ASSERT GAGAL: color_palette.xml tidak ada di ui/android/java/res/values")
    sys.exit(1)
t = p.read_text(errors="ignore")
# Palet Contoh 2 digelapkan per tone: primary violet,
# secondary magenta, surface gm3 ungu sangat gelap.
palette = {
    "baseline_primary_10": "#2E1065", "baseline_primary_20": "#4C1D95",
    "baseline_primary_30": "#581C87", "baseline_primary_40": "#6D28D9",
    "baseline_primary_50": "#7C3AED", "baseline_primary_60": "#8B5CF6",
    "baseline_primary_70": "#A78BFA", "baseline_primary_80": "#C084FC",
    "baseline_primary_90": "#E9D5FF", "baseline_primary_95": "#F3E8FF",
    "baseline_secondary_20": "#4A044E", "baseline_secondary_25": "#701A75",
    "baseline_secondary_30": "#86198F", "baseline_secondary_35": "#A21CAF",
    "baseline_secondary_40": "#A21CAF", "baseline_secondary_50": "#C026D3",
    "baseline_secondary_60": "#D946EF", "baseline_secondary_70": "#E879F9",
    "baseline_secondary_80": "#F0ABFC", "baseline_secondary_90": "#FAE8FF",
    "baseline_secondary_95": "#FDF4FF",
    "gm3_baseline_surface_tint_light": "#7C3AED",
    "gm3_baseline_surface_tint_dark": "#E9D5FF",
    "gm3_baseline_surface_dark": "#12081F",
    "gm3_baseline_surface_container_dark": "#1B1030",
    "gm3_baseline_surface_container_low_dark": "#160B26",
    "gm3_baseline_surface_container_high_dark": "#241543",
    "gm3_baseline_surface_container_highest_dark": "#2A1B47",
    "gm3_baseline_surface_bright_dark": "#33205A",
}
counts = {}
for name, hexv in palette.items():
    t, n = re.subn(
        r'(<color\s+name="' + re.escape(name) + r'"[^>]*>)\s*#[0-9A-Fa-f]{6,8}\s*(</color>)',
        r"\g<1>" + hexv + r"\g<2>", t)
    counts[name] = n
# Varian alpha primary: pertahankan byte alpha, ganti RGB-nya.
for tone, hexv in (("40", "6D28D9"), ("80", "C084FC")):
    t, n = re.subn(
        r'(<color\s+name="baseline_primary_' + tone +
        r'_alpha_\d+"[^>]*>)\s*#([0-9A-Fa-f]{2})[0-9A-Fa-f]{6}\s*(</color>)',
        r"\g<1>#\g<2>" + hexv + r"\g<3>", t)
    counts[f"baseline_primary_{tone}_alpha_*"] = n
p.write_text(t)
total = sum(counts.values())
print("GERAL-UI recolor color_palette.xml per nama total:", total,
      {k: v for k, v in counts.items() if v})
# Assert post-state per nama yang dipakai tema UI: definisi
# harus persis ungu Contoh 2 sesudah patch.
fails = []
for name in ("baseline_primary_40", "baseline_primary_80",
             "baseline_primary_30", "baseline_primary_50"):
    m = re.search(r'<color\s+name="' + name + r'"[^>]*>\s*(#[0-9A-Fa-f]{6,8})\s*</color>', t)
    got = m.group(1).upper() if m else None
    print("GERAL-UI post-state", name, "=", got)
    if got != palette[name]:
        fails.append(f"{name} post-state {got} != {palette[name]}")
if total < 10:
    fails.append(f"recolor color_palette total {total} < 10 (nama warna berubah di checkout?)")
if fails:
    print("GERAL-ASSERT GAGAL recolor ungu:", "; ".join(fails))
    sys.exit(1)
print("GERAL-UI assert ungu lolos: baseline_primary_40 #6D28D9 di color_palette.xml")
GERAL_PY
[ $? -eq 0 ] || geral_fail "recolor ungu color_palette.xml gagal (lihat log GERAL-UI di atas)"
echo "GERAL-UI warna ungu Contoh 2 diperluas ke res ui/browser_ui/toolbar"
grep -rqi "#6D28D9" ui/android/java/res/values/color_palette.xml chrome/android/java/res* components/browser_ui/styles/android/java/res* 2>/dev/null || geral_fail "ungu #6D28D9 tidak ditemukan di res sesudah recolor"

# 2. Popup ekstensi: log diagnostik di jalur tampil popup.
# Catatan jujur: popup OKX sudah tidak terpicu di Titanium ori
# sejak 24 Des (komentar Nerds Bridge), dan Vulkan dipulihkan
# di run #20 tidak menyembuhkan, jadi ini bukan regresi fork.
# Perbaikan build ini: ukuran WebContents tidak lagi bisa 0
# (display metrics, di blok ext: fullscreen di atas) + log
# GERAL-POPUP agar logcat/bugreport berikutnya menunjukkan
# apakah showPopupOnAnchor terpanggil dan anchor-nya apa.
sed -i 's|private void showPopupOnAnchor() {|& android.util.Log.i("GERAL-POPUP", "showPopupOnAnchor called");|' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionListMediator.java
GERAL_POPUP_LOG_N=$(grep -c 'GERAL-POPUP' chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionListMediator.java chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/extensions/ExtensionActionPopup.java 2>/dev/null | awk -F: '{s+=$2} END {print s+0}')
echo "GERAL-POPUP log diagnostik: $GERAL_POPUP_LOG_N titik"
[ "$GERAL_POPUP_LOG_N" -ge 2 ] || geral_fail "log GERAL-POPUP kurang dari 2 titik (total $GERAL_POPUP_LOG_N)"

# 2b. Popup OKX SW Status 3 (kErrorStartWorkerFailed): patch
# LOGGING saja, bukan perilaku. Baris error kedua + log
# DidStartWorkerFail belum ada di tangan; tanpa itu patch
# perilaku = tebak. Marker GERAL-SW di jalur registrasi/start
# SW ekstensi agar bugreport berikutnya menyebut titik gagal.
geral_run_py <<'GERAL_PY'
import pathlib, re, sys
total = 0
for cand in ["extensions/browser/service_worker_task_queue.cc",
             "extensions/browser/service_worker/service_worker_task_queue.cc"]:
    p = pathlib.Path(cand)
    if not p.exists():
        continue
    t = p.read_text(errors="ignore")
    # Signature upstream multi-baris, mis. DidStartWorkerFail(
    # const SequencedContextId& context_id, base::Time start_time,
    # content::StatusCodeResponse status) { -- [^)]* lama sebenarnya
    # menjangkau newline, tapi berhenti di kurung pertama di dalam
    # parameter bila ada. Pola sekarang menambatkan ke kurung tutup
    # yang diikuti kurung kurawal buka di akhir signature.
    # DidRegisterServiceWorker terpanggil juga saat sukses:
    # log ERROR hanya bila status bukan sukses (audit 2 Jan 2027,
    # log tanpa syarat mengotori logcat dan menyesatkan diagnosis).
    t2, n = re.subn(r"(^(?:void|bool) ServiceWorkerTaskQueue::DidRegisterServiceWorker\b.*?\)\s*\{)",
                    r'\1 if (!IsWorkerRegistrationSuccess(status_code)) LOG(ERROR) << "GERAL-SW service worker registration failed"; // GERAL-SW',
                    t, flags=re.S | re.M)
    t2, n2 = re.subn(r"(^(?:void|bool) ServiceWorkerTaskQueue::DidStartWorkerFail\b.*?\)\s*\{)",
                    r'\1 LOG(ERROR) << "GERAL-SW service worker start failed"; // GERAL-SW',
                    t2, flags=re.S | re.M)
    n += n2
    if t2 != t:
        p.write_text(t2); total += n
        print("GERAL-SW log ditanam:", n, "di", cand)
print("GERAL-SW total:", total)
if total < 1:
    print("GERAL-ASSERT GAGAL: jalur DidStartWorkerFail/DidRegisterServiceWorker tidak ditemukan di checkout 159")
    sys.exit(1)
GERAL_PY
[ $? -eq 0 ] || geral_fail "blok GERAL-SW logging gagal"

# 3. Konektor Muse via relay: Nerds Bridge dibundel bawaan.
# Akar masalah: extensions/dist tidak pernah ada di repo,
# bundled.json hasil fallback {} kosong, jadi tidak ada
# ekstensi bawaan sama sekali. Sekarang patch.sh mem-pack
# extensions/nerds-bridge-src jadi CRX3 (kunci RSA dibuat saat
# build, ID ekstensi berubah tiap build; instalasi memang
# selalu bersih karena signature APK berganti), menulis entri
# external_crx ke titanium/dist/bundled.json dan mendaftarkan
# asetnya di BUILD.gn persis pola extensions/bundle.py
# upstream. StageBundledExtensions memasangnya saat pertama
# jalan; pairing relay tetap tindakan Geral di popup ekstensi.
mkdir -p titanium/dist
[ -f titanium/dist/BUILD.gn ] || cp $SCRIPT_DIR/extensions/BUILD.gn titanium/dist/BUILD.gn
[ -f titanium/dist/bundled.json ] || echo '{}' > titanium/dist/bundled.json
geral_run_py "$SCRIPT_DIR/extensions/nerds-bridge-src" titanium/dist <<'GERAL_PY'
import hashlib, io, json, os, struct, subprocess, sys, tempfile, zipfile
src, dist = sys.argv[1], sys.argv[2]
buf = io.BytesIO()
with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk(src):
        dirs.sort()
        for fn in sorted(files):
            full = os.path.join(root, fn)
            z.write(full, os.path.relpath(full, src))
zip_bytes = buf.getvalue()
version = json.loads(zipfile.ZipFile(io.BytesIO(zip_bytes)).read("manifest.json"))["version"]
with tempfile.TemporaryDirectory() as td:
    key = os.path.join(td, "key.pem")
    subprocess.run(["openssl", "genrsa", "-out", key, "2048"], check=True, capture_output=True)
    pub = subprocess.run(["openssl", "rsa", "-in", key, "-pubout", "-outform", "DER"],
                         check=True, capture_output=True).stdout
    crx_id = hashlib.sha256(pub).digest()[:16]
    def field(num, data):
        out = b""; tag = (num << 3) | 2
        while True:
            b = tag & 0x7F; tag >>= 7
            out += bytes([b | (0x80 if tag else 0)])
            if not tag: break
        n = len(data)
        while True:
            b = n & 0x7F; n >>= 7
            out += bytes([b | (0x80 if n else 0)])
            if not n: break
        return out + data
    signed = field(1, crx_id)
    to_sign = b"CRX3 SignedData\x00" + struct.pack("<I", len(signed)) + signed + zip_bytes
    sig = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key],
                         input=to_sign, check=True, capture_output=True).stdout
    header = field(2, field(1, pub) + field(2, sig)) + field(10000, signed)
    crx = b"Cr24" + struct.pack("<II", 3, len(header)) + header + zip_bytes
ext_id = "".join(chr(97 + n) for b in crx_id for n in (b >> 4, b & 15))
open(os.path.join(dist, "nerds-bridge.crx"), "wb").write(crx)
idx_path = os.path.join(dist, "bundled.json")
idx = json.load(open(idx_path)) if os.path.exists(idx_path) else {}
idx = {k: v for k, v in idx.items() if v.get("external_crx") != "nerds-bridge.crx"}
idx[ext_id] = {"external_crx": "nerds-bridge.crx", "external_version": version}
open(idx_path, "w").write(json.dumps(idx, indent=2) + "\n")
build_path = os.path.join(dist, "BUILD.gn")
build = open(build_path).read()
for line, entry in [("renaming_sources = [", "nerds-bridge.crx"),
                    ("renaming_destinations = [", "extensions/nerds-bridge.crx")]:
    if line not in build:
        print("GERAL-ASSERT GAGAL bridge: BUILD.gn tanpa", line); sys.exit(1)
    head, rest = build.split(line, 1)
    body, tail = rest.split("  ]", 1)
    if f'"{entry}",' not in body:
        body += f'    "{entry}",\n'
    build = head + line + body + "  ]" + tail
open(build_path, "w").write(build)
print("GERAL-BRIDGE Nerds Bridge dibundel: id", ext_id, "versi", version, "byte", len(crx))
assert len(crx) > 1000 and crx[:4] == b"Cr24", "CRX3 tidak valid"
GERAL_PY
[ $? -eq 0 ] || geral_fail "blok GERAL-BRIDGE pack CRX gagal (lihat traceback GERAL di log)"
[ -s titanium/dist/nerds-bridge.crx ] || geral_fail "titanium/dist/nerds-bridge.crx kosong/tidak ada"
grep -q 'nerds-bridge.crx' titanium/dist/bundled.json || geral_fail "bundled.json tidak memuat entri nerds-bridge.crx"
grep -q 'extensions/nerds-bridge.crx' titanium/dist/BUILD.gn || geral_fail "BUILD.gn tidak mendaftarkan extensions/nerds-bridge.crx"
echo "GERAL-BRIDGE assert lolos: crx + bundled.json + BUILD.gn"

# ============================================================
# GERAL-FIX 31 Des 2026: tes Geral run #21 (suffix 1798644837)
# UI gelap sudah jalan (default DARK terbukti) tetapi ungu
# Contoh 2 tidak tampil: screenshot sampel bg #202125, tombol
# #89B4F8 = palet dynamic Material You wallpaper, bukan
# baseline. Akar: Android 12+ memakai res values-v31 yang
# isinya referensi @color/material_dynamic_* (bukan hex, jadi
# sed hex tidak pernah menyentuhnya) + DynamicColors Java
# menimpa atribut tema saat runtime; mematikan feature C++
# saja tidak cukup. Obat: (a) tulis ulang referensi
# material_dynamic_* di semua values-v31 colors.xml jadi hex
# ungu Contoh 2 per tone, (b) netralkan panggilan
# DynamicColors.applyToActivityIfAvailable di Java,
# (c) perluas hex baseline gm3 yang belum tercakup.
# Semua fail-soft dengan hitungan log GERAL-UI.
# ============================================================
geral_run_py <<'GERAL_PY'
import pathlib, re
tone = {0:"#12081F",4:"#12081F",6:"#160B26",10:"#1B1030",12:"#1B1030",
        17:"#241543",20:"#2A1B47",22:"#2A1B47",24:"#33205A",30:"#3B2566",
        40:"#6D28D9",50:"#7C3AED",60:"#8B5CF6",70:"#A78BFA",80:"#C084FC",
        90:"#E9D5FF",95:"#F3E8FF",98:"#FAF5FF",99:"#FDFBFF",100:"#FFFFFF"}
# Run #35 (2 Jan 2027): loop values-v31 ini TERHAPUS tidak
# sengaja saat scanner DynamicColors disisipkan di 17bca3e,
# menyisakan GERAL_V31_TOTAL tak terdefinisi -> NameError
# traceback di blok ini dan material_dynamic_ tidak pernah
# ditulis ulang. Dipulihkan persis dari 7a62045 (yang lolos
# blok ini di run #34) + fallback nama tanpa tone.
total = 0
for root in ["chrome/android/java","chrome/browser/ui/android",
             "components/browser_ui","ui/android/java"]:
    if not pathlib.Path(root).exists():
        continue
    for p in pathlib.Path(root).rglob("values-v31/colors.xml"):
        t = p.read_text(errors="ignore"); orig = t
        def repl(m):
            return tone.get(int(m.group(1)), "#6D28D9")
        t, n = re.subn(r"@(?:android:)?color/material_dynamic_\w+?(\d+)\b", repl, t)
        t, n2 = re.subn(r"@(?:android:)?color/material_dynamic_\w+\b",
                        "#6D28D9", t)
        n += n2
        if t != orig:
            p.write_text(t); total += n
            print("GERAL-UI dynamic v31 ditulis ulang ungu:", n, "di", p)
print("GERAL-UI dynamic v31 total:", total)
GERAL_V31_TOTAL = total
total = 0
# Audit 2 Jan 2027: regex lama DynamicColors.*?\); (DOTALL)
# berbahaya dua arah: berhenti di ); pertama di dalam argumen
# lambda/nested, dan menghapus RHS bila wrapContextIfAvailable
# dipakai sebagai assignment (x = /*komentar*/ -> compile
# error). Scanner kurung seimbang di bawah: panggilan statement
# -> komentar+;, wrapContextIfAvailable sebagai ekspresi ->
# argumen pertamanya (context tanpa dynamic color), varian
# apply* sebagai ekspresi -> catat gagal, jangan tebak.
def neutralize_dynamic(t, path):
    pat = re.compile(r"(?:DynamicColors\s*\.\s*(applyToActivit\w*|wrapContextIfAvailable)|\w+\.(applyDynamicColorToActivity))\s*\(")
    out = []
    pos = 0
    count = 0
    bad = []
    def scan_balanced(s, i):
        # i = indeks '(' pembuka; kembalikan indeks ')' pasangannya
        # atau -1. String/char/komentar/text-block dilewati agar
        # kurung di dalamnya tidak mengacaukan hitungan.
        depth = 0
        while i < len(s):
            c = s[i]
            if s.startswith('"""', i):
                j = s.find('"""', i + 3)
                if j < 0: return -1
                i = j + 3; continue
            if s.startswith("//", i):
                j = s.find("\n", i)
                i = len(s) if j < 0 else j; continue
            if s.startswith("/*", i):
                j = s.find("*/", i + 2)
                if j < 0: return -1
                i = j + 2; continue
            if c in "\"'":
                q = c; i += 1
                while i < len(s):
                    if s[i] == "\\": i += 1
                    elif s[i] == q: break
                    i += 1
                i += 1; continue
            if c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
                if depth == 0:
                    return i
            i += 1
        return -1
    def first_arg(args):
        # Argumen pertama pada koma level-atas saja: panggilan
        # bersarang wrapContextIfAvailable(getContext(a, b))
        # tidak boleh terpotong di koma dalam.
        depth = 0; i = 0
        while i < len(args):
            c = args[i]
            if c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
            elif c == "," and depth == 0:
                return args[:i].strip()
            i += 1
        return args.strip()
    while True:
        m = pat.search(t, pos)
        if not m:
            out.append(t[pos:])
            break
        method = m.group(1) or m.group(2)
        i = scan_balanced(t, m.end() - 1)
        if i < 0:
            bad.append(f"{path}: kurung DynamicColors tidak seimbang")
            out.append(t[pos:])
            break
        args = t[m.end():i]
        before = t[:m.start()].rstrip()
        # Statement: sesudah { ; } : ) (if/for tanpa kurung
        # kurawal) atau kata else/do/return. Bukan statement:
        # sesudah = ? -> (assignment/ternary/lambda) -- varian
        # apply* di sana dicatat gagal, tidak ditebak.
        pure_stmt = (before == "" or before[-1] in "{;}:)"
                     or re.search(r"\b(else|do)$", before))
        stmt = pure_stmt or re.search(r"\breturn$", before)
        after = t[i + 1:i + 2]
        out.append(t[pos:m.start()])
        # wrapContextIfAvailable mengembalikan Context: sebagai
        # ekspresi (return/assignment) wajib diganti argumen
        # pertamanya, BUKAN komentar (return /* */; tidak
        # compile di method non-void). Sebagai statement murni
        # hasilnya dibuang, komentar+; yang benar (argumen
        # telanjang bukan statement Java yang sah).
        if pure_stmt and after == ";":
            out.append("/* GERAL-UI dynamic color dimatikan */;")
            pos = i + 2
            count += 1
        elif method == "wrapContextIfAvailable":
            out.append(first_arg(args))
            pos = i + 1
            count += 1
        elif stmt and after == ";":
            out.append("/* GERAL-UI dynamic color dimatikan */;")
            pos = i + 2
            count += 1
        else:
            bad.append(f"{path}: {method} sebagai ekspresi, tidak dinetralkan")
            out.append(t[m.start():i + 1])
            pos = i + 1
    return "".join(out), count, bad
GERAL_DYN_BAD = []
for root in ["chrome/android/java","chrome/browser/ui/android",
             "components/browser_ui","ui/android/java",
             "chrome/browser/android","chrome/browser/ntp_customization"]:
    if not pathlib.Path(root).exists():
        continue
    for p in pathlib.Path(root).rglob("*.java"):
        t = p.read_text(errors="ignore")
        if "DynamicColors." not in t and "applyDynamicColorToActivity" not in t:
            continue
        t2, n, bad = neutralize_dynamic(t, p)
        GERAL_DYN_BAD += bad
        if t2 != t:
            p.write_text(t2); total += n
            print("GERAL-UI DynamicColors Java dinetralkan:", n, "di", p)
print("GERAL-UI DynamicColors Java total:", total)
if GERAL_DYN_BAD:
    print("GERAL-ASSERT GAGAL DynamicColors:", "; ".join(GERAL_DYN_BAD))
    import sys; sys.exit(1)
# Choke point resmi upstream: ChromeBaseAppCompatActivity
# shouldApplyDynamicColors() (incognito melewatinya). Paksa false.
gate = 0
for p in pathlib.Path("chrome/android/java").rglob("ChromeBaseAppCompatActivity.java"):
    t = p.read_text(errors="ignore")
    t2, n = re.subn(r"(boolean\s+shouldApplyDynamicColors\s*\(\s*\)\s*\{)"
                    r"(?!\s*if \(true\) return false; // GERAL-UI)",
                    r"\1 if (true) return false; // GERAL-UI", t)
    if n == 0 and "shouldApplyDynamicColors" in t and \
       "if (true) return false; // GERAL-UI" in t:
        n = 1  # sudah terpasang dari run patch sebelumnya
    if t2 != t:
        p.write_text(t2)
    gate += n
print("GERAL-UI shouldApplyDynamicColors dipaksa false:", gate)
# dynamicColorThemeOverlay: hitung saja dulu. Mengarahkan ke overlay
# ungu statis butuh definisi style terverifikasi di checkout 159;
# patch buta berisiko gagal link resource. Angka ini wajib dibaca
# dari log dry-run sebelum build penuh.
overlay = 0
for root in ["components/browser_ui", "chrome/android/java", "ui/android/java"]:
    if not pathlib.Path(root).exists():
        continue
    for p in pathlib.Path(root).rglob("themes.xml"):
        overlay += p.read_text(errors="ignore").count("dynamicColorThemeOverlay")
print("GERAL-UI dynamicColorThemeOverlay ditemukan (informasional, belum diarahkan):", overlay)
GERAL_FAILS = []
if gate < 1:
    GERAL_FAILS.append("shouldApplyDynamicColors gate total 0 (verifikasi nama di checkout 159)")
if total < 1:
    GERAL_FAILS.append("DynamicColors Java total 0 (panggilan ada di akar/library lain, cari di checkout asli)")

extra = {"#1B1B1B":"#160B26","#282A2C":"#241543","#333537":"#2A1B47",
         "#37393B":"#33205A","#D1E1FF":"#E9D5FF","#A8C7FA":"#C084FC",
         "#8AB4F8":"#C084FC","#202124":"#12081F","#292A2D":"#1B1030",
         "#303134":"#2A1B47","#131314":"#12081F","#1E1F20":"#1B1030"}
total = 0
for root in ["chrome/android/java","chrome/browser/ui/android",
             "components/browser_ui","ui/android/java"]:
    # color_palette.xml ikut: palet gm3/baseline tinggal di sana,
    # bukan colors.xml (akar kegagalan assert ungu run #29).
    for p in list(pathlib.Path(root).rglob("values*/colors.xml")) + \
             list(pathlib.Path(root).rglob("values*/color_palette.xml")):
        t = p.read_text(errors="ignore"); orig = t
        for old, new in extra.items():
            t, n = re.subn(re.escape(old), new, t, flags=re.I)
            total += n
        if t != orig:
            p.write_text(t)
print("GERAL-UI hex baseline gm3 diperluas total (informasional):", total)
if GERAL_V31_TOTAL < 1: GERAL_FAILS.append("dynamic v31 total 0")
# Post-state: tidak ada material_dynamic_ tersisa di values-v31 akar dicari
left = 0
for root in ["chrome/android/java","chrome/browser/ui/android",
             "components/browser_ui","ui/android/java"]:
    if not pathlib.Path(root).exists(): continue
    for fp in pathlib.Path(root).rglob("values-v31/colors.xml"):
        left += fp.read_text(errors="ignore").count("material_dynamic_")
print("GERAL-UI material_dynamic_ tersisa di values-v31:", left)
if left: GERAL_FAILS.append(f"material_dynamic_ tersisa {left} di values-v31")
# Post-state: tidak ada panggilan DynamicColors tersisa di akar dicari
left = 0
for root in ["chrome/android/java","chrome/browser/ui/android",
             "components/browser_ui","ui/android/java",
             "chrome/browser/android","chrome/browser/ntp_customization"]:
    if not pathlib.Path(root).exists(): continue
    for fp in pathlib.Path(root).rglob("*.java"):
        txt = fp.read_text(errors="ignore")
        left += len(re.findall(
            r"DynamicColors\s*\.\s*(?:applyToActivit\w*|wrapContextIfAvailable)\s*\("
            r"|\w+\.applyDynamicColorToActivity\s*\(",
            txt))
print("GERAL-UI panggilan DynamicColors tersisa:", left)
if left: GERAL_FAILS.append(f"panggilan DynamicColors tersisa {left}")
if GERAL_FAILS:
    print("GERAL-ASSERT GAGAL blok UI 31Des:", "; ".join(GERAL_FAILS))
    import sys; sys.exit(1)
GERAL_PY
[ $? -eq 0 ] || geral_fail "blok UI 31Des dynamic color gagal (lihat traceback GERAL di log)"

# ============================================================
# GERAL-CRASH-UPSTREAM 31 Des 2026: akar crash tab restore.
# Kontrak TabInterface::GetContents() BOLEH null di Android
# untuk tab belum dimuat; upstream desktop-Android
# mengaktifkan trio kLoadAllTabsAtStartup +
# kWebContentsDiscard + kLazyBrowserInterfaceBroker agar
# tab restore langsung unfreeze rendererless dan punya
# WebContents sebelum konsumen ekstensi melihatnya. Guard
# router saja terbukti memindahkan crash SIGABRT->SIGSEGV
# (build 22). Blok ini: trio tepat 1x di titik anchor aktif
# (di luar #if 0), CachedFlag Java default true (run
# pertama/install bersih), kDesktopAndroidBackgroundTabLoading
# TIDAK ikut (itu yang memuat halaman background di HP).
# ============================================================
geral_run_py <<'GERAL_PY'
import pathlib, re, sys
fails = []
p = pathlib.Path("chrome/browser/chrome_browser_field_trials.cc")
if not p.exists():
    print("GERAL-ASSERT GAGAL crash-upstream: chrome_browser_field_trials.cc tidak ada"); sys.exit(1)
t = p.read_text(errors="ignore")
trio = ["features::kWebContentsDiscard",
        "features::kLazyBrowserInterfaceBroker",
        "chrome::android::kLoadAllTabsAtStartup"]
# Audit run #34 (2 Jan 2027): assert lama menghitung teks mentah,
# jadi EnableFeature kDesktopAndroidBackgroundTabLoading ASLI
# Chromium yang sudah dimatikan sed Titanium di dalam #if 0 tetap
# terhitung "ikut ter-enable" dan blok gagal walau kode aktif
# benar. Hitungan sekarang hanya atas baris AKTIF untuk build
# Android phone: #if 0 dan IS_DESKTOP_ANDROID = mati,
# IS_ANDROID = hidup, kondisi lain dianggap hidup (konservatif:
# duplikat di cabang tak dikenal tetap tertangkap).
def active_lines(text):
    stack = []  # (parent_active, branch_active, seen_true)
    out = []
    for line in text.splitlines():
        s = line.strip()
        m = re.match(r"#\s*(if|ifdef|ifndef|elif|else|endif)\b(.*)", s)
        if m:
            kind, cond = m.group(1), m.group(2)
            parent = all(b for _, b, _ in stack)
            if kind in ("if", "ifdef", "ifndef"):
                if re.fullmatch(r"\s*0\s*", cond):
                    val = False
                elif "IS_DESKTOP_ANDROID" in cond:
                    val = False
                elif kind == "ifndef":
                    val = True
                else:
                    val = True
                stack.append((parent, parent and val, val))
            elif kind == "elif" and stack:
                par, _, seen = stack[-1]
                val = (not seen) and not re.fullmatch(r"\s*0\s*", cond) \
                    and "IS_DESKTOP_ANDROID" not in cond
                stack[-1] = (par, par and val, seen or val)
            elif kind == "else" and stack:
                par, _, seen = stack[-1]
                stack[-1] = (par, par and not seen, True)
            elif kind == "endif" and stack:
                stack.pop()
            continue
        if all(b for _, b, _ in stack):
            out.append(line)
    return "\n".join(out)
# Hapus semua baris enable trio (aktif maupun mati) agar tidak
# ada duplikat, lalu sisipkan tepat 1x sesudah anchor AKTIF
# pertama hasil sed Titanium (sebelum #if 0-nya).
for feat in trio:
    t, n = re.subn(r".*EnableFeature\(" + re.escape(feat) + r"\).*(?:\n|$)", "", t)
    print("GERAL-CRASH-UPSTREAM baris lama dihapus", feat, ":", n)
anchor = "feature_overrides.EnableFeature(chrome::android::kChromeNativeUrlOverriding);"
if anchor not in active_lines(t):
    fails.append("anchor kChromeNativeUrlOverriding tidak ada di kode aktif (sed upstream tidak kena)")
else:
    ins = anchor + "\n" + "\n".join(
        f"feature_overrides.EnableFeature({f}); // GERAL-CRASH-UPSTREAM" for f in trio)
    t = t.replace(anchor, ins, 1)
p.write_text(t)
act = active_lines(t)
for feat in trio:
    n = act.count(f"EnableFeature({feat})")
    print("GERAL-CRASH-UPSTREAM aktif", feat, ":", n)
    if n != 1: fails.append(f"{feat} aktif count {n} != 1")
if re.search(r"EnableFeature\([^)]*kDesktopAndroidBackgroundTabLoading", act):
    fails.append("kDesktopAndroidBackgroundTabLoading AKTIF ter-enable (dilarang di HP)")
else:
    print("GERAL-CRASH-UPSTREAM kDesktopAndroidBackgroundTabLoading tidak aktif (di #if 0 upstream, benar)")
# CachedFlag Java: pola persis checkout 159 adalah
# /* defaultValue= */ false lalu /* defaultValueInTests= */ true.
# Regex lama (defaultValue\s*=\s*false) tidak pernah cocok karena
# ada */ di tengah, dan post-state \btrue\b selalu lolos oleh
# defaultValueInTests walau default asli masih false. Sekarang
# flip + assert hanya pada defaultValue persis.
cands = list(pathlib.Path("chrome/browser/flags").rglob("ChromeFeatureList.java"))
done = 0
for fp in cands:
    txt = fp.read_text(errors="ignore")
    m = re.search(r"sLoadAllTabsAtStartup\s*=\s*newCachedFlag\(", txt)
    if not m: continue
    seg = txt[m.start():m.start()+400]
    seg2, n = re.subn(r"(defaultValue=\s*\*/\s*)false", r"\g<1>true", seg, count=1)
    if n:
        fp.write_text(txt[:m.start()] + seg2 + txt[m.start()+400:])
        seg = seg2
    if re.search(r"defaultValue=\s*\*/\s*true", seg):
        done += 1
        print("GERAL-CRASH-UPSTREAM CachedFlag sLoadAllTabsAtStartup defaultValue true di", fp)
    else:
        print("GERAL-CRASH-UPSTREAM CachedFlag segmen:", " ".join(seg.split())[:200])
print("GERAL-CRASH-UPSTREAM CachedFlag total:", done)
if done != 1: fails.append(f"CachedFlag sLoadAllTabsAtStartup defaultValue post-state total {done} != 1")
if fails:
    print("GERAL-ASSERT GAGAL crash-upstream:", "; ".join(fails)); sys.exit(1)
print("GERAL-CRASH-UPSTREAM assert lolos: trio aktif 1x + CachedFlag defaultValue true")
GERAL_PY
[ $? -eq 0 ] || geral_fail "blok crash-upstream gagal"

# ============================================================
# GERAL-CRASH 31 Des 2026: bugreport Geral 01:41 WIB, run #21
# suffix 1798644837 crash-loop 7x 01:39:09-01:40:56 WIB.
# Tombstone: SIGABRT main thread, abort
# tabs_event_router.cc:430 Check failed: contents.
# Itu OnTabAdded: tab->GetContents() null untuk tab Android
# yang WebContents-nya belum terwujud (restore lazy/frozen
# sesudah proses dibunuh), lalu CHECK upstream abort.
# Bukan Java asserts PreferenceKeyRegistries lama, bukan LMK
# (lmkd tidak membunuh proses browser foreground), bukan
# ANR. Patch f7168d2 (Material You) tidak menyentuh jalur
# ini, jadi build-nya saja tidak menyembuhkan crash.
# Obat: guard null menggantikan CHECK di semua handler
# tab router; tab tanpa contents dilewati tracking-nya
# (tabs.query tetap jalan lewat TabList), bukan abort.
# ============================================================
geral_run_py <<'GERAL_PY'
import pathlib, re, sys
p = pathlib.Path("chrome/browser/extensions/api/tabs/tabs_event_router.cc")
if not p.exists():
    print("GERAL-ASSERT GAGAL tabs_event_router: file tidak ada"); sys.exit(1)
t = p.read_text(errors="ignore")
# Audit 2 Jan 2027 terhadap source 159 asli: pola lama hanya
# CHECK(x); persis, sehingga lolos dari assert padahal tetap
# abort/deref null: CHECK(contents, NotFatalUntil::M161) di
# DispatchTabUpdatedEvent, CHECK(data.web_contents, ...) di
# OnZoomChanged, CHECK(tab) di ctor TabEntry (di luar segment
# void), dan deref tanpa CHECK di DispatchTabCreatedEvent +
# OnWebContentsReplaced. Semua ditutup di sini.
CHECK_RE = r"\bCHECK\((contents|web_contents|tab_contents|tab|data\.web_contents)(?:\s*,[^)]*)?\);"
orig_total = len(re.findall(CHECK_RE, t))
print("GERAL-CRASH CHECK null-able asli total:", orig_total)
total = 0
parts = re.split(r"(?=(?:void TabsEventRouter::|TabsEventRouter::TabEntry::TabEntry))", t)
for i, seg in enumerate(parts):
    if seg.startswith("TabsEventRouter::TabEntry::TabEntry"):
        # Ctor tidak bisa return: subscription hanya bila tab ada.
        seg, n = re.subn(r"\bCHECK\(tab\);",
                         "if (!tab) return; // GERAL-CRASH tab lazy", seg)
        # return di ctor = keluar ctor, subscription dilewati. Sah.
    elif seg.startswith("void TabsEventRouter::UpdateTabIndices"):
        seg, n = re.subn(r"\bCHECK\(web_contents(?:\s*,[^)]*)?\);",
                         "if (!web_contents) continue; // GERAL-CRASH tab lazy", seg)
    elif seg.startswith("void TabsEventRouter::OnHighlightedTabsChanged"):
        seg, n = re.subn(r"\bCHECK\(web_contents(?:\s*,[^)]*)?\);",
                         "if (!web_contents) continue; // GERAL-CRASH tab lazy", seg)
        # Semua tab lazy -> profile tetap null, CHECK(profile) abort.
        seg, n6 = re.subn(r"\bCHECK\(profile\);",
                          "if (!profile) return; // GERAL-CRASH tab lazy", seg)
        n += n6
    elif seg.startswith("void TabsEventRouter::"):
        seg, n = re.subn(CHECK_RE,
                         r"if (!\1) return; // GERAL-CRASH tab lazy", seg)
        if seg.startswith("void TabsEventRouter::FaviconUrlUpdated") and "GERAL-CRASH" not in seg:
            seg, n5 = re.subn(r"(void TabsEventRouter::FaviconUrlUpdated\([^)]*\) \{)",
                              r"\1 if (!contents) return; // GERAL-CRASH", seg)
            n += n5
        if seg.startswith("void TabsEventRouter::DispatchTabCreatedEvent") and "GERAL-CRASH" not in seg:
            seg, n5 = re.subn(r"(void TabsEventRouter::DispatchTabCreatedEvent\([^)]*\) \{)",
                              r"\1 if (!contents) return; // GERAL-CRASH", seg, flags=re.S)
            n += n5
        if seg.startswith("void TabsEventRouter::OnWebContentsReplaced") and "GERAL-CRASH" not in seg:
            seg, n5 = re.subn(r"(void TabsEventRouter::OnWebContentsReplaced\(.*?\) \{)",
                              r"\1 if (!tab || !old_contents || !new_contents) return; // GERAL-CRASH",
                              seg, flags=re.S)
            n += n5
    else:
        n = 0
    parts[i] = seg
    total += n
final = "".join(parts)
p.write_text(final)
print("GERAL-CRASH tabs_event_router guard null total:", total)
fails = []
left = re.findall(CHECK_RE, final)
if left:
    fails.append(f"CHECK null-able tersisa {left} di tabs_event_router.cc")
if total < orig_total:
    fails.append(f"guard total {total} < CHECK asli {orig_total}")
for fn in ["OnTabAdded", "DispatchTabUpdatedEvent", "DispatchTabCreatedEvent",
           "OnWebContentsReplaced", "OnZoomChanged", "FaviconUrlUpdated"]:
    seg = [s for s in re.split(r"(?=void TabsEventRouter::)", final)
           if s.startswith("void TabsEventRouter::" + fn)]
    if not seg:
        fails.append(f"handler {fn} tidak ada di file")
    elif "GERAL-CRASH" not in seg[0]:
        fails.append(f"handler {fn} tanpa guard GERAL-CRASH")
    else:
        print("GERAL-CRASH handler", fn, ": guard ada")
if fails:
    print("GERAL-ASSERT GAGAL tabs_event_router:", "; ".join(fails)); sys.exit(1)
print("GERAL-CRASH assert lolos: semua CHECK null-able terganti guard")
GERAL_PY
[ $? -eq 0 ] || geral_fail "blok GERAL-CRASH tabs_event_router gagal (lihat traceback GERAL di log)"
