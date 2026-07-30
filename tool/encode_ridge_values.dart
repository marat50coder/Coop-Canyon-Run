// ignore_for_file: avoid_print

import 'dart:typed_data';

// Keep this in sync with lib/ridgeway/core/ember_cipher.dart. If you change
// [_ridgePepper] or the mixing math there, mirror the change here and re-run
// the tool.
const List<int> _ridgePepper = <int>[
  0x43, 0x72, 0x75, 0x6E, 0x52, 0x69, 0x64, 0x67,
  0x65, 0x56, 0x33, 0x2E, 0x73, 0x74, 0x65, 0x70,
];

int _seed() {
  var s = 0x811C9DC5;
  for (final b in _ridgePepper) {
    s = (s ^ b) & 0xFFFFFFFF;
    s = (s * 0x01000193) & 0xFFFFFFFF;
  }
  return s == 0 ? 0xA1B2C3D4 : s;
}

int _spin(int s) {
  s ^= (s << 13) & 0xFFFFFFFF;
  s &= 0xFFFFFFFF;
  s ^= (s >> 17);
  s ^= (s << 5) & 0xFFFFFFFF;
  return s & 0xFFFFFFFF;
}

int _spice(int index) => ((index * 0x2F) + 0x11) & 0xff;

Uint8List _padStream(int length) {
  final out = Uint8List(length);
  var state = _seed();
  var word = 0;
  for (var i = 0; i < length; i++) {
    if ((i & 3) == 0) {
      state = _spin(state);
      word = state;
    }
    out[i] = (word >> ((i & 3) * 8)) & 0xff;
  }
  return out;
}

List<int> seal(String value) {
  final bytes = Uint8List.fromList(value.codeUnits);
  final pad = _padStream(bytes.length);
  return List<int>.generate(
    bytes.length,
    (i) => (bytes[i] + pad[i] + _spice(i)) & 0xff,
  );
}

String peel(List<int> encoded) {
  final pad = _padStream(encoded.length);
  return String.fromCharCodes(
    List<int>.generate(
      encoded.length,
      (i) => (encoded[i] - pad[i] - _spice(i)) & 0xff,
    ),
  );
}

void main() {
  const values = <String, String>{
    'config': 'https://coopcanyonrunn.com/config.php',
    'privacy': 'https://coopcanyonrunn.com/privacy-policy.html',
    'support': 'https://coopcanyonrunn.com/support.html',
    'gcd': 'https://gcdsdk.appsflyer.com/install_data/v5.0/',
    'webkit': '605.1.15',
    'safari': '18.6',
    'safariTail': '604.1',
    'appsFlyerDevKey': 'fMcqbMcrwLZzvKDxsqSqbj',
    'firebaseProjectNumber': '744998540019',
    'oneLinkHost': 'coopcanyonrun.onelink.me',
  };

  for (final entry in values.entries) {
    final encoded = seal(entry.value);
    print('${entry.key}: <int>[${encoded.join(', ')}]');
    if (peel(encoded) != entry.value) {
      throw StateError('Round-trip failed for ${entry.key}');
    }
  }
  print('VERIFY: all values round-tripped');
}
