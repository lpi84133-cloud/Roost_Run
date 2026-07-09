// ignore_for_file: avoid_print
//
// Secret packer.
//
// Encodes the plaintext values below into byte lists that mirror what
// `lib/cipher/masker.dart` expects. Paste the output into
// `lib/setup/sealed_keys.dart`.
//
// ⚠️ Always run via `dart run` (native 64-bit ints). PowerShell foreach
// loops overflow at 32 bits and would corrupt byte values.
//
// The phrase and table size constants must remain identical to those in
// `lib/cipher/masker.dart`.

const String phrase = 'r00st#RunF1re_Chick';
const int tableSize = 32;

List<int> buildTable() {
  int hash = 0x811C9DC5;
  for (final int codeUnit in phrase.codeUnits) {
    hash = (hash ^ codeUnit) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int register = hash == 0 ? 0x9E3779B9 : hash;
  final List<int> table = List<int>.filled(tableSize, 0);
  for (int i = 0; i < tableSize; i++) {
    register ^= (register << 13) & 0xFFFFFFFF;
    register ^= register >> 17;
    register ^= (register << 5) & 0xFFFFFFFF;
    register &= 0xFFFFFFFF;
    table[i] = (register >> 16) & 0xFF;
  }
  return table;
}

final List<int> table = buildTable();

List<int> mask(String value) {
  final List<int> raw = value.codeUnits;
  final List<int> out = List<int>.filled(raw.length, 0);
  for (int i = 0; i < raw.length; i++) {
    out[i] = (raw[i] ^ table[i % tableSize] ^ (i & 0xFF)) & 0xFF;
  }
  return out;
}

void report(String label, String value) {
  if (value.isEmpty) {
    print('// $label — (empty, populate before shipping)');
    print('const <int>[];\n');
    return;
  }
  final List<int> packed = mask(value);
  print('// $label  <= "$value"');
  print('const <int>[${packed.join(', ')}],\n');
}

void main() {
  // Fill these in with real values once the manager delivers them, then
  // paste the printed arrays into lib/setup/sealed_keys.dart.
  const String configEndpoint = 'https://roostrun.com/config.php';
  const String gcdBase = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';

  // Randomised Chrome build/patch — kept unique per project.
  // Format: 149.0.<build>.<patch>; build in 7500–7900, patch in 10–250.
  const String chromeVersion = '149.0.7683.94';
  const String webkitVersion = '537.36';

  const String attributionKey = 'FsnCLhZqHNZcj5ZchtsHZB';
  const String messagingProject = '7670074391';

  print('=== Roost Run pack_secrets ===\n');
  report('sealedConfigEndpoint', configEndpoint);
  report('sealedGcdBase', gcdBase);
  report('sealedChromeVersion', chromeVersion);
  report('sealedWebkitVersion', webkitVersion);
  report('sealedAttributionKey', attributionKey);
  report('sealedMessagingProject', messagingProject);
}
