import '../core/ember_cipher.dart';

/// Central config for the gray flow. Every sensitive string is stored as an
/// obfuscated byte array (see [spendEmber]) — never plaintext. Arrays are
/// produced by `dart run tool/encode_ridge_values.dart`; re-run it after any
/// change to the cipher pepper and paste the fresh arrays here.
///
/// The gray gate stays disabled (white game only) until [endpoint],
/// [appsFlyerKey] and [firebaseProjectNumber] are all non-empty.
abstract final class RidgeConfig {
  // ── App identity ──────────────────────────────────────────────────────
  static const String appTitle = 'Coop Canyon Run';
  static const String bundleId = 'com.coopcanyon.rungame';

  /// iOS App Store numeric id — used for AppsFlyer GCD + config `store_id`.
  static const String iosStoreId = '6792517590';

  static const int pushSnoozeSeconds = 259200; // 3 days
  static const int organicRecheckSeconds = 6;

  // ── Encoded secrets (from tool/encode_ridge_values.dart) ──────────────
  // config endpoint — https://coopcanyonrunn.com/config.php
  static const List<int> _endpoint = <int>[
    31, 44, 231, 191, 174, 136, 94, 133, 246, 167, 210, 69, 220, 246, 216, 11,
    52, 121, 168, 187, 158, 146, 137, 227, 60, 111, 140, 129, 150, 151, 83, 213,
    216, 186, 58, 148, 242,
  ];
  // privacy policy URL
  static const List<int> _privacy = <int>[
    31, 44, 231, 191, 174, 136, 94, 133, 246, 167, 210, 69, 220, 246, 216, 11,
    52, 121, 168, 187, 158, 146, 137, 227, 60, 111, 140, 142, 153, 146, 99, 205,
    212, 5, 247, 156, 241, 235, 254, 91, 239, 105, 45, 30, 148, 27,
  ];
  // support URL
  static const List<int> _support = <int>[
    31, 44, 231, 191, 174, 136, 94, 133, 246, 167, 210, 69, 220, 246, 216, 11,
    52, 121, 168, 187, 158, 146, 137, 227, 60, 111, 140, 145, 156, 153, 93, 219,
    227, 0, 248, 148, 246, 236, 1,
  ];
  // AppsFlyer GCD base — https://gcdsdk.appsflyer.com/install_data/v5.0/
  static const List<int> _gcd = <int>[
    31, 44, 231, 191, 174, 136, 94, 133, 250, 155, 199, 72, 221, 0, 152, 243,
    53, 123, 169, 172, 156, 157, 192, 242, 251, 101, 204, 139, 86, 146, 91, 223,
    229, 237, 54, 152, 225, 227, 246, 108, 215, 106, 59, 223, 85, 223, 43,
  ];
  // AppsFlyer Dev Key
  static const List<int> _appsFlyerKey = <int>[
    29, 5, 214, 192, 157, 155, 146, 200, 10, 132, 189, 79, 239, 224, 174, 10,
    56, 124, 137, 183, 146, 142,
  ];
  // Firebase project number (GCM_SENDER_ID)
  static const List<int> _firebaseProject = <int>[
    238, 236, 167, 136, 116, 134, 100, 138, 195, 104, 148, 14,
  ];
  // OneLink host — OPTIONAL, never part of the gate-enable check.
  static const List<int> _oneLinkHost = <int>[
    26, 39, 226, 191, 158, 175, 157, 207, 2, 166, 213, 74, 231, 195, 217, 0,
    42, 119, 159, 180, 155, 82, 200, 229,
  ];

  // User-Agent version fragments (vary per project).
  static const List<int> _webkit = <int>[237, 232, 168, 125, 108, 124, 96, 139];
  static const List<int> _safari = <int>[232, 240, 161, 133];
  static const List<int> _safariTail = <int>[237, 232, 167, 125, 108];

  static String get endpoint => spendEmber(_endpoint);
  static String get privacyUrl => spendEmber(_privacy);
  static String get supportUrl => spendEmber(_support);
  static String get gcdBase => spendEmber(_gcd);
  static String get webKitVersion => spendEmber(_webkit);
  static String get safariVersion => spendEmber(_safari);
  static String get safariTail => spendEmber(_safariTail);
  static String get appsFlyerKey => spendEmber(_appsFlyerKey);
  static String get firebaseProjectNumber => spendEmber(_firebaseProject);
  static String get oneLinkHost => spendEmber(_oneLinkHost);

  static String get storeToken => 'id$iosStoreId';

  /// Gate requires config endpoint + AppsFlyer key + Firebase project number.
  /// Never add optional fields (e.g. OneLink) here — a missing optional value
  /// would silently disable the whole gray flow.
  static bool get grayCredentialsReady =>
      endpoint.isNotEmpty &&
      appsFlyerKey.isNotEmpty &&
      firebaseProjectNumber.isNotEmpty;
}
