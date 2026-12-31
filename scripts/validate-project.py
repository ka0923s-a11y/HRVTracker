#!/usr/bin/env python3
"""Repository-level release configuration checks that do not require Xcode."""

import plistlib
import re
import sys
from pathlib import Path
from typing import Optional

ROOT = Path(__file__).resolve().parents[1]
errors = []


def fail(message: str) -> None:
    errors.append(message)


def read_plist(path: str) -> dict:
    file_path = ROOT / path
    if not file_path.exists():
        fail(f"missing {path}")
        return {}
    try:
        return plistlib.loads(file_path.read_bytes())
    except Exception as error:
        fail(f"invalid plist {path}: {error}")
        return {}


project_path = ROOT / "project.yml"
project = project_path.read_text() if project_path.exists() else ""
if not project:
    fail("missing project.yml")

models_path = ROOT / "Sources/HRVTrackerCore/Models.swift"
models = models_path.read_text() if models_path.exists() else ""
app_group_match = re.search(r'appGroupIdentifier\s*=\s*"([^"]+)"', models)
background_match = re.search(r'backgroundRefreshIdentifier\s*=\s*"([^"]+)"', models)
if not app_group_match:
    fail("HRVConstants.appGroupIdentifier is missing")
if not background_match:
    fail("HRVConstants.backgroundRefreshIdentifier is missing")
APP_GROUP = app_group_match.group(1) if app_group_match else ""
BACKGROUND_ID = background_match.group(1) if background_match else ""


def target_block(target: str) -> str:
    match = re.search(rf"^  {re.escape(target)}:\n(.*?)(?=^  \S|\Z)", project, re.MULTILINE | re.DOTALL)
    return match.group(1) if match else ""


def target_setting(target: str, setting: str) -> Optional[str]:
    match = re.search(rf'^\s*{re.escape(setting)}:\s*"?([^"\s]+)"?\s*$', target_block(target), re.MULTILINE)
    return match.group(1) if match else None


for target in [
    "HRVTracker",
    "HRVTrackerWidgets",
    "HRVTrackerWatch",
    "HRVTrackerComplications",
    "HRVTrackerCoreTests",
    "HRVTrackerHealthTests",
]:
    if not re.search(rf"^  {re.escape(target)}:$", project, re.MULTILINE):
        fail(f"project.yml missing target {target}")

for product in ["HRVTrackerCore", "HRVTrackerHealth", "HRVTrackerUI"]:
    if product not in project:
        fail(f"project.yml does not reference package product {product}")

if APP_GROUP and APP_GROUP not in project:
    fail("project.yml app group does not match HRVConstants.appGroupIdentifier")

for path, needs_healthkit in [
    ("Apps/iOS/HRVTracker.entitlements", True),
    ("Apps/watchOS/HRVTrackerWatch.entitlements", True),
    ("Extensions/iOSWidgets/HRVTrackerWidgets.entitlements", True),
    ("Extensions/WatchComplications/HRVTrackerComplications.entitlements", False),
]:
    entitlements = read_plist(path)
    groups = entitlements.get("com.apple.security.application-groups", [])
    if APP_GROUP and APP_GROUP not in groups:
        fail(f"{path} missing app group {APP_GROUP}")
    if needs_healthkit and entitlements.get("com.apple.developer.healthkit") is not True:
        fail(f"{path} missing HealthKit entitlement")
    if not needs_healthkit and "com.apple.developer.healthkit" in entitlements:
        fail(f"{path} unnecessarily requests HealthKit")

ios_info = read_plist("Apps/iOS/Info.plist")
if BACKGROUND_ID not in ios_info.get("BGTaskSchedulerPermittedIdentifiers", []):
    fail("iOS Info.plist missing background refresh identifier")
if "fetch" not in ios_info.get("UIBackgroundModes", []):
    fail("iOS Info.plist missing fetch background mode")
if not ios_info.get("NSHealthShareUsageDescription"):
    fail("iOS Info.plist missing health share usage description")
if ios_info.get("NSHealthUpdateUsageDescription"):
    fail("iOS Info.plist declares health update usage even though iOS authorization is read-only")
registered_schemes = {
    scheme
    for url_type in ios_info.get("CFBundleURLTypes", [])
    for scheme in url_type.get("CFBundleURLSchemes", [])
}
if "hrvtracker" not in registered_schemes:
    fail("iOS Info.plist does not register the hrvtracker URL scheme used by widgets")
for swift_file in (ROOT / "Extensions/iOSWidgets").rglob("*.swift"):
    for line_number, line in enumerate(swift_file.read_text().splitlines(), start=1):
        for scheme in re.findall(r'URL\(string: "([A-Za-z][A-Za-z0-9+.-]*)://', line):
            if scheme not in registered_schemes:
                fail(f"{swift_file.relative_to(ROOT)}:{line_number} uses unregistered URL scheme {scheme}")

widget_views_path = ROOT / "Extensions/iOSWidgets/WidgetViews.swift"
widget_views = widget_views_path.read_text() if widget_views_path.exists() else ""
widget_view_names = [
    "RecoveryWidgetView",
    "BaselineWidgetView",
    "DetailWidgetView",
    "WellnessWidgetView",
    "LockScreenWidgetView",
]
widget_positions = []
for view_name in widget_view_names:
    position = widget_views.find(f"struct {view_name}: View")
    if position < 0:
        fail(f"WidgetViews.swift missing {view_name}")
    else:
        widget_positions.append((position, view_name))
sorted_widget_positions = sorted(widget_positions)
for index, (position, view_name) in enumerate(sorted_widget_positions):
    end = sorted_widget_positions[index + 1][0] if index + 1 < len(sorted_widget_positions) else len(widget_views)
    if ".widgetURL(" not in widget_views[position:end]:
        fail(f"WidgetViews.swift {view_name} does not define a widgetURL deep link")

watch_info = read_plist("Apps/watchOS/Info.plist")
ios_bundle_id = target_setting("HRVTracker", "PRODUCT_BUNDLE_IDENTIFIER")
if not ios_bundle_id:
    fail("project.yml missing iOS product bundle identifier")
elif watch_info.get("WKCompanionAppBundleIdentifier") != ios_bundle_id:
    fail("watchOS companion bundle identifier does not match the iOS app")
if not watch_info.get("NSHealthShareUsageDescription"):
    fail("watchOS Info.plist missing health share usage description")
if not watch_info.get("NSHealthUpdateUsageDescription"):
    fail("watchOS Info.plist missing health update usage description")

for path, info in [("Apps/iOS/Info.plist", ios_info), ("Apps/watchOS/Info.plist", watch_info)]:
    if info.get("ITSAppUsesNonExemptEncryption") is not False:
        fail(f"{path} must explicitly declare ITSAppUsesNonExemptEncryption as false")

marketing_version = re.search(r'^\s*MARKETING_VERSION:\s*"?([0-9]+(?:\.[0-9]+){1,2})"?\s*$', project, re.MULTILINE)
project_version = re.search(r'^\s*CURRENT_PROJECT_VERSION:\s*"?([0-9]+)"?\s*$', project, re.MULTILINE)
if not marketing_version:
    fail("project.yml missing a semantic MARKETING_VERSION")
if not project_version:
    fail("project.yml missing a numeric CURRENT_PROJECT_VERSION")
for path in [
    "Apps/iOS/Info.plist",
    "Apps/watchOS/Info.plist",
    "Extensions/iOSWidgets/Info.plist",
    "Extensions/WatchComplications/Info.plist",
]:
    info = read_plist(path)
    if info.get("CFBundleShortVersionString") != "$(MARKETING_VERSION)":
        fail(f"{path} does not use the shared MARKETING_VERSION")
    if info.get("CFBundleVersion") != "$(CURRENT_PROJECT_VERSION)":
        fail(f"{path} does not use the shared CURRENT_PROJECT_VERSION")

for path in ["Extensions/iOSWidgets/Info.plist", "Extensions/WatchComplications/Info.plist"]:
    extension_info = read_plist(path)
    extension_point = extension_info.get("NSExtension", {}).get("NSExtensionPointIdentifier")
    if extension_point != "com.apple.widgetkit-extension":
        fail(f"{path} does not declare the WidgetKit extension point")
    if extension_info.get("CFBundlePackageType") != "XPC!":
        fail(f"{path} does not use the XPC! extension package type")

for path in [
    "Apps/iOS/PrivacyInfo.xcprivacy",
    "Apps/watchOS/PrivacyInfo.xcprivacy",
    "Extensions/iOSWidgets/PrivacyInfo.xcprivacy",
    "Extensions/WatchComplications/PrivacyInfo.xcprivacy",
]:
    privacy = read_plist(path)
    if privacy.get("NSPrivacyTracking") is not False:
        fail(f"{path} must explicitly disable tracking")
    collected = privacy.get("NSPrivacyCollectedDataTypes", [])
    if not any(item.get("NSPrivacyCollectedDataType") == "NSPrivacyCollectedDataTypeHealth" for item in collected):
        fail(f"{path} does not declare Health data usage")
    accessed_types = privacy.get("NSPrivacyAccessedAPITypes", [])
    user_defaults_entry = next(
        (item for item in accessed_types if item.get("NSPrivacyAccessedAPIType") == "NSPrivacyAccessedAPICategoryUserDefaults"),
        None
    )
    if user_defaults_entry is None:
        fail(f"{path} does not declare UserDefaults required-reason API usage")
    elif not user_defaults_entry.get("NSPrivacyAccessedAPITypeReasons"):
        fail(f"{path} does not declare UserDefaults required reasons")

for path in [
    "Apps/iOS/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png",
    "Apps/watchOS/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png",
]:
    icon = ROOT / path
    if not icon.exists():
        fail(f"missing {path}")
        continue
    data = icon.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        fail(f"{path} is not a PNG")
    elif len(data) < 26 or int.from_bytes(data[16:20], "big") != 1024 or int.from_bytes(data[20:24], "big") != 1024:
        fail(f"{path} is not 1024x1024")


# Swift package product dependencies must cover every direct module import in each target.
# This catches Xcode-only integration mistakes that Linux SwiftPM cannot typecheck.
target_sources = {
    "HRVTracker": "Apps/iOS",
    "HRVTrackerWidgets": "Extensions/iOSWidgets",
    "HRVTrackerWatch": "Apps/watchOS",
    "HRVTrackerComplications": "Extensions/WatchComplications",
    "HRVTrackerCoreTests": "Tests/HRVTrackerCoreTests",
    "HRVTrackerHealthTests": "Tests/HRVTrackerHealthTests",
}
for target, source_dir in target_sources.items():
    imported_products = set()
    for swift_file in (ROOT / source_dir).rglob("*.swift"):
        imported_products.update(re.findall(r"\bimport\s+(HRVTracker(?:Core|Health|UI))\b", swift_file.read_text()))
    block = target_block(target)
    for product in sorted(imported_products):
        if f"product: {product}" not in block:
            fail(f"{target} imports {product} but project.yml does not depend on that package product")

dashboard_source = (ROOT / "Apps/iOS/Views/DashboardView.swift").read_text()
if ".refreshable" not in dashboard_source:
    fail("Dashboard must keep pull-to-refresh available")
if "disableDemoDataAndConnect" not in dashboard_source:
    fail("Demo dashboard must keep a direct path back to real HealthKit data")

for path in (ROOT / "Apps/iOS").rglob("*.swift"):
    lines = path.read_text().splitlines()
    for index, line in enumerate(lines):
        if "ContentUnavailableView(" not in line:
            continue
        closing_index = next((candidate for candidate in range(index + 1, min(len(lines), index + 20)) if lines[candidate].strip() == ")"), None)
        if closing_index is None:
            continue
        modifier = next((lines[candidate].strip() for candidate in range(closing_index + 1, min(len(lines), closing_index + 4)) if lines[candidate].strip()), "")
        if modifier.startswith(".frame(height:"):
            fail(f"ContentUnavailableView must use minHeight rather than fixed height for Dynamic Type: {path}")

ios_source_text = "\n".join(path.read_text() for path in (ROOT / "Apps/iOS").rglob("*.swift"))
if "forKey: HRVAppCommand.mainTabSelectionKey" in ios_source_text or "forKey: DeepLinkRouter.mainTabSelectionKey" in ios_source_text:
    fail("iOS must request tab navigation through DeepLinkRouter.requestTab instead of writing mainTabSelection directly")

# Memory-constrained widget, complication, Watch, and background-refresh surfaces must not
# decode measurement-level samples they never display.
for source_dir in ["Extensions", "Apps/watchOS"]:
    for swift_file in (ROOT / source_dir).rglob("*.swift"):
        text = swift_file.read_text()
        if "SnapshotStore().load()" in text or "snapshotStore.load()" in text:
            fail(f"{swift_file.relative_to(ROOT)} must use loadDisplaySnapshot instead of decoding measurement-level samples")
background_refresh_source = (ROOT / "Apps/iOS/Services/BackgroundRefreshManager.swift").read_text()
if "SnapshotStore().load()" in background_refresh_source:
    fail("BackgroundRefreshManager must use loadDisplaySnapshot for fallback comparisons")

# Regression guard for the file export API: notification privacy options must not be
# passed into export creation, which only accepts snapshot/isDemoData.
for swift_file in (ROOT / "Apps/iOS").rglob("*.swift"):
    for line_number, line in enumerate(swift_file.read_text().splitlines(), start=1):
        if "ExportService.csvFile" in line and "includeMetrics:" in line:
            fail(f"{swift_file.relative_to(ROOT)}:{line_number} passes includeMetrics to csvFile")
        if "ExportService.markdownReportFile" in line and "includeMetrics:" in line:
            fail(f"{swift_file.relative_to(ROOT)}:{line_number} passes includeMetrics to markdownReportFile")

# Health export import is the supported no-account fallback for sideloaded builds.
# Keep the streaming parser, user-facing import path, and regression tests together.
health_export_parser_path = ROOT / "Sources/HRVTrackerCore/HealthExportParser.swift"
health_export_parser = health_export_parser_path.read_text() if health_export_parser_path.exists() else ""
for required in ["HKQuantityTypeIdentifierHeartRateVariabilitySDNN", "HKCategoryTypeIdentifierSleepAnalysis", "HKCategoryTypeIdentifierMindfulSession", "XMLParserDelegate", "healthExportImportedAt"]:
    if required not in health_export_parser:
        fail(f"HealthExportParser missing {required}")
settings_view_path = ROOT / "Apps/iOS/Views/SettingsView.swift"
settings_view = settings_view_path.read_text() if settings_view_path.exists() else ""
for required in ["fileImporter", "export.xmlを取り込む", "importHealthExport(from: url)"]:
    if required not in settings_view:
        fail(f"SettingsView missing health export import path: {required}")
health_export_tests_path = ROOT / "Tests/HRVTrackerCoreTests/HealthExportParserTests.swift"
if not health_export_tests_path.exists():
    fail("missing HealthExportParser regression tests")

# Notification permission should stay minimal: the app does not set or clear icon badges,
# so it must not ask users for badge authorization.
notification_manager_path = ROOT / "Apps/iOS/Services/NotificationManager.swift"
notification_manager = notification_manager_path.read_text() if notification_manager_path.exists() else ""
if ".badge" in notification_manager:
    fail("NotificationManager requests unused badge authorization")

# HealthKit write access is only needed for watchOS mindful-session recording. iOS must
# remain read-only even though both platforms share HealthKitService.
health_service_path = ROOT / "Sources/HRVTrackerHealth/HealthKitService.swift"
health_service = health_service_path.read_text() if health_service_path.exists() else ""
authorization_match = re.search(r"public func requestAuthorization\(\) async throws -> Bool \{(.*?)\n    \}\n\n    public func fetchHRVSamples", health_service, re.DOTALL)
if not authorization_match:
    fail("HealthKitService.requestAuthorization could not be inspected for permission minimization")
elif "#if os(watchOS)" not in authorization_match.group(1) or "let shareTypes = Set<HKSampleType>()" not in authorization_match.group(1):
    fail("HealthKitService does not keep iOS HealthKit authorization read-only")

# Demo data is an in-app preview and must never be written to the real HealthKit cache,
# widget snapshot store, or recurring notification pipeline.
app_view_model_path = ROOT / "Apps/iOS/Services/AppViewModel.swift"
app_view_model = app_view_model_path.read_text() if app_view_model_path.exists() else ""
apply_match = re.search(r"func apply\(_ refreshed: HRVSnapshot, isDemoData: Bool = false\) \{(.*?)\n    \}\n\n    func useDemoData", app_view_model, re.DOTALL)
if not apply_match:
    fail("AppViewModel.apply could not be inspected for demo cache isolation")
elif "guard !isDemoData else { return }" not in apply_match.group(1):
    fail("AppViewModel.apply can write demo snapshots to the real cache")
use_demo_match = re.search(r"func useDemoData\(\) \{(.*?)\n    \}\n\n    func clearCachedData", app_view_model, re.DOTALL)
if not use_demo_match:
    fail("AppViewModel.useDemoData could not be inspected for cache isolation")
elif "snapshotStore.save" in use_demo_match.group(1):
    fail("AppViewModel.useDemoData writes demo data to the real cache")

# Regression guard for the premium design system: app/extension card surfaces should
# use premiumCard/compactCard rather than one-off translucent white or primary fills.
for source_dir in ["Apps", "Extensions"]:
    for swift_file in (ROOT / source_dir).rglob("*.swift"):
        for line_number, line in enumerate(swift_file.read_text().splitlines(), start=1):
            if re.search(r"\.background\(Color\.(white|primary)\.opacity", line):
                fail(f"{swift_file.relative_to(ROOT)}:{line_number} uses a one-off translucent card background")

# SwiftUI bodies are ViewBuilder closures. Local constants are valid, but an explicit
# leading return is a common Xcode-only compile failure that Linux swiftc -parse misses.
for source_dir in ["Apps", "Extensions"]:
    for swift_file in (ROOT / source_dir).rglob("*.swift"):
        lines = swift_file.read_text().splitlines()
        for index, line in enumerate(lines):
            if re.search(r"\bvar\s+body:\s*some\s+View\s*\{", line):
                for lookahead in range(index + 1, min(index + 9, len(lines))):
                    if re.match(r"\s*return\s+", lines[lookahead]):
                        fail(f"{swift_file.relative_to(ROOT)}:{lookahead + 1} uses explicit return in a SwiftUI body")

# GitHub Actions are limited to the explicitly requested, manually triggered unsigned IPA build.
# Automatic push/pull_request workflows would make every change depend on hosted runner state.
workflow_dir = ROOT / ".github/workflows"
ipa_workflow = workflow_dir / "ipa-build.yml"
if not ipa_workflow.exists():
    fail("missing manually triggered unsigned IPA workflow .github/workflows/ipa-build.yml")
else:
    workflow_text = ipa_workflow.read_text()
    if not re.search(r"(?m)^on:\s*$", workflow_text) or not re.search(r"(?m)^  workflow_dispatch:\s*$", workflow_text):
        fail("ipa-build.yml must use workflow_dispatch as its only trigger")
    for trigger in ["push", "pull_request", "schedule", "workflow_call"]:
        if re.search(rf"(?m)^  {re.escape(trigger)}:", workflow_text):
            fail(f"ipa-build.yml must not use automatic trigger {trigger}")
    if "macos-" not in workflow_text or "build-unsigned-ipa.sh" not in workflow_text or "upload-artifact" not in workflow_text:
        fail("ipa-build.yml does not contain the expected macOS unsigned IPA artifact steps")
unsigned_ipa_script = ROOT / "scripts/build-unsigned-ipa.sh"
if not unsigned_ipa_script.exists():
    fail("missing scripts/build-unsigned-ipa.sh")
else:
    script_text = unsigned_ipa_script.read_text()
    for required in ["xcodebuild", "archive", "CODE_SIGNING_ALLOWED=NO", "CODE_SIGNING_REQUIRED=NO", "Payload", "HRVTracker-unsigned.ipa", "--entitlements", "--sign -", "com.apple.developer.healthkit"]:
        if required not in script_text:
            fail(f"build-unsigned-ipa.sh missing {required}")
for workflow_file in workflow_dir.glob("*.yml"):
    if workflow_file.name != "ipa-build.yml":
        fail(f"unexpected additional GitHub Actions workflow {workflow_file.relative_to(ROOT)}")
for workflow_file in workflow_dir.glob("*.yaml"):
    fail(f"unexpected additional GitHub Actions workflow {workflow_file.relative_to(ROOT)}")

if errors:
    for error in errors:
        print(f"error: {error}")
    sys.exit(1)

print("project validation passed")
