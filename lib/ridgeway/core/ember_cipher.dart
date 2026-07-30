import 'dart:typed_data';

/// Additive-obfuscation over an XORShift32 keystream.
///
/// A completely different construction from any RC4 / permutation-table family
/// used by sibling projects: no 256-byte S-box, no KSA/PRGA swap, no XOR
/// combine. The keystream is a 32-bit XORShift seeded via FNV-1a over
/// [_ridgePepper]; the per-byte combine is modular ADD/SUB with an affine
/// position spice. Re-run `dart run tool/encode_ridge_values.dart` after any
/// change to [_ridgePepper] or the mixing math and paste the fresh arrays.
///
/// Round-trip: (plain + pad + spice) − pad − spice ≡ plain (mod 256).
const List<int> _ridgePepper = <int>[
  0x43, // C
  0x72, // r
  0x75, // u
  0x6E, // n
  0x52, // R
  0x69, // i
  0x64, // d
  0x67, // g
  0x65, // e
  0x56, // V
  0x33, // 3
  0x2E, // .
  0x73, // s
  0x74, // t
  0x65, // e
  0x70, // p
];

int _seed() {
  var s = 0x811C9DC5; // FNV-1a 32-bit offset basis
  for (final b in _ridgePepper) {
    s = (s ^ b) & 0xFFFFFFFF;
    s = (s * 0x01000193) & 0xFFFFFFFF; // FNV prime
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

/// Inverse combine used at runtime. Encoding lives in the tool.
String spendEmber(List<int> encoded) {
  if (encoded.isEmpty) return '';
  final pad = _padStream(encoded.length);
  final plain = Uint8List(encoded.length);
  for (var i = 0; i < encoded.length; i++) {
    plain[i] = (encoded[i] - pad[i] - _spice(i)) & 0xff;
  }
  return String.fromCharCodes(plain);
}
