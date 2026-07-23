import '../core/dust_cipher.dart';

/// Central config for the gray flow. Every sensitive string is stored as an
/// obfuscated byte array (see [revealDust]) — never plaintext. Arrays are
/// produced by `dart run tool/encode_canyon_values.dart`; re-run it after any
/// change to the cipher salt and paste the fresh arrays here.
///
/// The gray gate stays disabled (white game only) until [endpoint],
/// [appsFlyerKey] and [firebaseProjectNumber] are all non-empty.
abstract final class CanyonConfig {
  // ── App identity ──────────────────────────────────────────────────────
  static const String appTitle = 'Coop Canyon Run';
  static const String bundleId = 'com.coopcanyon.rungame';

  /// iOS App Store numeric id — used for AppsFlyer GCD + config `store_id`.
  static const String iosStoreId = '6792517590';

  static const int pushSnoozeSeconds = 259200; // 3 days
  static const int organicRecheckSeconds = 6;

  // ── Encoded secrets (from tool/encode_canyon_values.dart) ─────────────
  // config endpoint — https://coopcanyonrunn.com/config.php
  static const List<int> _endpoint = <int>[
    71, 46, 92, 56, 20, 237, 213, 191, 177, 224, 99, 19, 212, 247, 253, 68,
    155, 31, 200, 204, 20, 29, 243, 146, 95, 223, 218, 153, 223, 214, 141, 33,
    123, 68, 225, 83, 140,
  ];
  // privacy policy URL
  static const List<int> _privacy = <int>[
    71, 46, 92, 56, 20, 237, 213, 191, 177, 224, 99, 19, 212, 247, 253, 68,
    155, 31, 200, 204, 20, 29, 243, 146, 95, 223, 218, 138, 194, 209, 157, 41,
    127, 19, 188, 75, 147, 63, 238, 104, 168, 56, 8, 152, 111, 142,
  ];
  // support URL
  static const List<int> _support = <int>[
    71, 46, 92, 56, 20, 237, 213, 191, 177, 224, 99, 19, 212, 247, 253, 68,
    155, 31, 200, 204, 20, 29, 243, 146, 95, 223, 218, 137, 197, 200, 155, 39,
    110, 30, 191, 83, 136, 62, 235,
  ];
  // AppsFlyer GCD base — https://gcdsdk.appsflyer.com/install_data/v5.0/
  static const List<int> _gcd = <int>[
    71, 46, 92, 56, 20, 237, 213, 191, 181, 236, 104, 16, 211, 253, 189, 92,
    132, 1, 201, 223, 22, 10, 184, 131, 30, 209, 154, 151, 159, 209, 133, 59,
    104, 11, 253, 87, 163, 55, 230, 127, 176, 57, 22, 217, 44, 210, 248,
  ];
  // AppsFlyer Dev Key
  static const List<int> _appsFlyerKey = <int>[
    73, 23, 75, 57, 5, 154, 153, 226, 165, 195, 86, 25, 193, 221, 215, 69,
    135, 0, 233, 200, 24, 25,
  ];
  // Firebase project number (GCM_SENDER_ID)
  static const List<int> _firebaseProject = <int>[
    24, 110, 28, 113, 94, 239, 207, 164, 226, 191, 61, 90,
  ];
  // OneLink host — OPTIONAL, never part of the gate-enable check.
  static const List<int> _oneLinkHost = <int>[
    76, 53, 71, 56, 4, 182, 148, 233, 189, 225, 126, 22, 217, 184, 252, 83,
    145, 29, 211, 215, 17, 93, 176, 148,
  ];

  // User-Agent version fragments (vary per project).
  static const List<int> _webkit = <int>[25, 106, 29, 102, 86, 249, 203, 165];
  static const List<int> _safari = <int>[30, 98, 6, 125];
  static const List<int> _safariTail = <int>[25, 106, 28, 102, 86];

  static String get endpoint => revealDust(_endpoint);
  static String get privacyUrl => revealDust(_privacy);
  static String get supportUrl => revealDust(_support);
  static String get gcdBase => revealDust(_gcd);
  static String get webKitVersion => revealDust(_webkit);
  static String get safariVersion => revealDust(_safari);
  static String get safariTail => revealDust(_safariTail);
  static String get appsFlyerKey => revealDust(_appsFlyerKey);
  static String get firebaseProjectNumber => revealDust(_firebaseProject);
  static String get oneLinkHost => revealDust(_oneLinkHost);

  static String get storeToken => 'id$iosStoreId';

  /// Gate requires config endpoint + AppsFlyer key + Firebase project number.
  /// Never add optional fields (e.g. OneLink) here — a missing optional value
  /// would silently disable the whole gray flow.
  static bool get grayCredentialsReady =>
      endpoint.isNotEmpty &&
      appsFlyerKey.isNotEmpty &&
      firebaseProjectNumber.isNotEmpty;
}
