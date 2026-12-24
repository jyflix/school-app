/// A hash of a string that is the same on every run, every phone and the web,
/// where whole numbers are only exact up to 53 bits.
int stableHash(String input) {
  var h = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    h = _times(h ^ unit, 0x01000193);
  }
  // Stirred once more, so that ids such as `stu-145` and `stu-146` end up far
  // apart and not next to each other.
  h = _times(h ^ (h >> 16), 0x85ebca6b);
  h = _times(h ^ (h >> 13), 0xc2b2ae35);
  return (h ^ (h >> 16)) & 0x3fffffff;
}

/// The low 32 bits of a product.
int _times(int a, int b) =>
    ((a & 0xffff) * b + ((((a >> 16) * b) & 0xffff) << 16)) & 0xffffffff;

/// [stableHash] scaled to the range 0 (inclusive) to 1 (exclusive).
double stableUnit(String input) => (stableHash(input) % 100000) / 100000;
