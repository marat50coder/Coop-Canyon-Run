// ignore_for_file: avoid_print

import 'dart:typed_data';

// Keep this in sync with lib/trailway/core/dust_cipher.dart. If you change the
// salt or the mixing math there, mirror it here and re-run the tool.
const List<int> _gorgeSalt = <int>[
  0x43, 0x6E, 0x79, 0x52, 0x75, 0x6E, 0x5F, 0x32,
  0x36, 0x5E, 0x72, 0x69, 0x64, 0x67, 0x65,
];

int _positionMask(int index) => ((index * 0x1D) + 0x53) & 0xff;

Uint8List _buildDustStream(int length) {
  final box = List<int>.generate(256, (index) => index);
  var mix = 0;
  for (var index = 0; index < box.length; index++) {
    mix = (mix + box[index] + _gorgeSalt[index % _gorgeSalt.length]) & 0xff;
    final hold = box[index];
    box[index] = box[mix];
    box[mix] = hold;
  }
  final out = Uint8List(length);
  var a = 0;
  var b = 0;
  for (var index = 0; index < length; index++) {
    a = (a + 1) & 0xff;
    b = (b + box[a] + (index * 3) + 1) & 0xff;
    final hold = box[a];
    box[a] = box[b];
    box[b] = hold;
    out[index] = box[(box[a] + box[b]) & 0xff];
  }
  return out;
}

List<int> pack(String value) {
  final bytes = Uint8List.fromList(value.codeUnits);
  final stream = _buildDustStream(bytes.length);
  return List<int>.generate(
    bytes.length,
    (index) => (bytes[index] ^ stream[index] ^ _positionMask(index)) & 0xff,
  );
}

String unpack(List<int> encoded) {
  final stream = _buildDustStream(encoded.length);
  return String.fromCharCodes(
    List<int>.generate(
      encoded.length,
      (index) => (encoded[index] ^ stream[index] ^ _positionMask(index)) & 0xff,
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
    'safari': '18.5',
    'safariTail': '604.1',
    'appsFlyerDevKey': 'fMcqbMcrwLZzvKDxsqSqbj',
    'firebaseProjectNumber': '744998540019',
    'oneLinkHost': 'coopcanyonrun.onelink.me',
  };

  for (final entry in values.entries) {
    final encoded = pack(entry.value);
    print('${entry.key}: <int>[${encoded.join(', ')}]');
    if (unpack(encoded) != entry.value) {
      throw StateError('Round-trip failed for ${entry.key}');
    }
  }
  print('VERIFY: all values round-tripped');
}
