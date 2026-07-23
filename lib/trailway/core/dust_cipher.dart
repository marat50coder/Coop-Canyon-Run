import 'dart:typed_data';

/// Position-keyed XOR cipher over an RC4-style keystream.
///
/// This is intentionally NOT the same construction used by sibling apps —
/// the combine step is an XOR (not additive), the keystream salt and the
/// position mask are unique to Coop Canyon Run. Regenerate every encoded
/// byte array with `dart run tool/encode_canyon_values.dart` after touching
/// [_gorgeSalt] or the mixing math.
const List<int> _gorgeSalt = <int>[
  0x43, // C
  0x6E, // n
  0x79, // y
  0x52, // R
  0x75, // u
  0x6E, // n
  0x5F, // _
  0x32, // 2
  0x36, // 6
  0x5E, // ^
  0x72, // r
  0x69, // i
  0x64, // d
  0x67, // g
  0x65, // e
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

String revealDust(List<int> encoded) {
  if (encoded.isEmpty) return '';
  final stream = _buildDustStream(encoded.length);
  final plain = Uint8List(encoded.length);
  for (var index = 0; index < encoded.length; index++) {
    plain[index] = (encoded[index] ^ stream[index] ^ _positionMask(index)) & 0xff;
  }
  return String.fromCharCodes(plain);
}
