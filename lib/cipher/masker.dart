import 'dart:typed_data';

// Keystream string hider.
//
// Encoded byte lists in `setup/sealed_keys.dart` are XOR-scrambled with a
// per-install keystream that depends on the phrase and length constants
// below. Both this file and `tool/pack_secrets.dart` must agree on those
// two constants; changing either invalidates every packed array.
//
// Design notes:
//   * FNV-1a 32-bit seeds an xorshift32 keystream generator so the byte
//     table is deterministic but unrelated to the phrase's ASCII form.
//   * The extra `^ (i & 0xFF)` positional xor prevents identical
//     plaintext bytes from producing identical ciphertext at different
//     offsets — a simple frequency scan against the stored arrays would
//     otherwise leak the plaintext structure.
//
// [FINGERPRINT] Both constants below are project-unique and must never
// be copied from another shipped project. If they are ever changed,
// `dart run tool/pack_secrets.dart` must be re-run and its output pasted
// into `setup/sealed_keys.dart`.

const String _phrase = 'r00st#RunF1re_Chick';
const int _tableSize = 32;

Uint8List _brewKeystream() {
  int hash = 0x811C9DC5;
  for (final int codeUnit in _phrase.codeUnits) {
    hash = (hash ^ codeUnit) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }

  int register = hash == 0 ? 0x9E3779B9 : hash;
  final Uint8List table = Uint8List(_tableSize);
  for (int i = 0; i < _tableSize; i++) {
    register ^= (register << 13) & 0xFFFFFFFF;
    register ^= register >> 17;
    register ^= (register << 5) & 0xFFFFFFFF;
    register &= 0xFFFFFFFF;
    table[i] = (register >> 16) & 0xFF;
  }
  return table;
}

final Uint8List _table = _brewKeystream();

/// Reverses one masked byte list back into its original ASCII string.
/// Empty input returns "" so the template compiles before the packer
/// has been run for the first time.
String unmask(List<int> packed) {
  if (packed.isEmpty) return '';
  final Uint8List raw = Uint8List(packed.length);
  for (int i = 0; i < packed.length; i++) {
    raw[i] = (packed[i] ^ _table[i % _tableSize] ^ (i & 0xFF)) & 0xFF;
  }
  return String.fromCharCodes(raw);
}
