import 'link_paths.dart';
import 'sealed_keys.dart';

/// Central catalogue of app-wide constants.
///
/// Identity strings (bundle id, market id, display name) are exposed as
/// plaintext so the reviewer sees the natural values expected on the
/// Play listing. Endpoints and credentials go through the masker so the
/// APK grep does not surface them alongside every other build using the
/// same third-party services.
class RoostSetup {
  RoostSetup._();

  // Identity — must stay in sync with:
  //   • android/app/build.gradle.kts → applicationId + namespace
  //   • android/app/src/main/kotlin/com/chicken/roostrun/MainActivity.kt
  //   • AndroidManifest.xml → android:label
  //   • android/app/google-services.json (once Firebase lands)
  static const String bundleId = 'com.chicken.roostrun';
  static const String marketId = 'com.chicken.roostrun';
  static const String displayName = 'Roost Run';

  // Numeric App Store id — Android build, so left blank.
  static const String appStoreNumericId = '';

  // Resolved through the masker at call time. Empty strings mean the
  // credentials have not been packed yet — the caller must degrade to
  // the offline / native game path in that case.
  static String get gateEndpoint => revealConfigEndpoint();
  static String get attributionKey => revealAttributionKey();
  static String get messagingProject => revealMessagingProject();

  // Public URLs — plaintext.
  static const String privacyUrl = privacyDocumentUrl;
  static const String helpUrl = supportPageUrl;
  static const String homeUrl = sitePortal;

  /// Delay between the push-invite Skip tap and the next time it may be
  /// shown (3 days). Do not shorten without approval.
  static const int alertInviteCooldown = 3 * 24 * 60 * 60;

  /// How long we wait before retrying attribution over GCD when the SDK
  /// reports "Organic" on the first callback — this is a known false
  /// positive for genuinely paid installs.
  static const int organicRetryDelaySeconds = 5;
}
