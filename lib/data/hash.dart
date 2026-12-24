/// A small string hash that gives the same answer on every platform and every
/// run, unlike [String.hashCode]. Used to make demo data and avatars stable.
int stableHash(String input) {
  var h = 7;
  for (final unit in input.codeUnits) {
    h = (h * 31 + unit) & 0x3fffffff;
  }
  h ^= h >> 13;
  h = (h * 23) & 0x3fffffff;
  return h ^ (h >> 11);
}

/// [stableHash] scaled to the range 0 (inclusive) to 1 (exclusive).
double stableUnit(String input) => (stableHash(input) % 100000) / 100000;
