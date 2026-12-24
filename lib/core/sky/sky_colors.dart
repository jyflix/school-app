import 'package:material_ui/material_ui.dart';

/// The colours of the sky at one moment of the school day.
///
/// `t` runs from 0 at the first bell to 1 at the last. Before 0 and after 1 the
/// sky darkens into night.
@immutable
class SkyColors {
  const SkyColors({
    required this.bands,
    required this.sun,
    required this.cloud,
    required this.ink,
    required this.night,
  });

  /// Rings around the sun, from the innermost out. The last fills the sky.
  final List<Color> bands;
  final Color sun;
  final Color cloud;

  /// Text and marks drawn on the sky.
  final Color ink;

  /// 0 by day, 1 when the stars are out.
  final double night;

  Brightness get brightness =>
      ink.computeLuminance() > .5 ? Brightness.dark : Brightness.light;

  static const _dayInk = Color(0xFF101319);
  static const _nightInk = Color(0xFFFFFFFF);

  // Position in the day, then five bands, the sun and the clouds. Pink turns to
  // blue by way of lilac: going straight there passes through grey.
  static const _light = <(double, List<int>)>[
    (
      -.12,
      [
        0xFF7484C4,
        0xFF5061A6,
        0xFF35447F,
        0xFF222E60,
        0xFF151D42,
        0xFFF6F1DC,
        0xFF46558F,
      ],
    ),
    (
      -.05,
      [
        0xFFF3CDBB,
        0xFFC98AA0,
        0xFF93659C,
        0xFF6A5694,
        0xFF4A4A88,
        0xFFFF8F4A,
        0xFFA58AB4,
      ],
    ),
    (
      -.03,
      [
        0xFFFFDDB6,
        0xFFFFB9A0,
        0xFFE99AA6,
        0xFFB78DC6,
        0xFF8C8ED0,
        0xFFFF954C,
        0xFFF0CFD2,
      ],
    ),
    (
      0,
      [
        0xFFFFE7B8,
        0xFFFFC9A3,
        0xFFF7A1A0,
        0xFFBE94C9,
        0xFF8089D2,
        0xFFFF9A4D,
        0xFFFFE3D6,
      ],
    ),
    (
      .04,
      [
        0xFFFFEDBC,
        0xFFFFD6A8,
        0xFFFDB5A8,
        0xFFCDA0DC,
        0xFF8398E0,
        0xFFFFA545,
        0xFFFFE8DC,
      ],
    ),
    (
      .07,
      [
        0xFFFFF1C0,
        0xFFFFE2B4,
        0xFFF3C4E4,
        0xFFA9B6F4,
        0xFF6DA6EE,
        0xFFFFB03E,
        0xFFFFF0E6,
      ],
    ),
    (
      .1,
      [
        0xFFFFF3C4,
        0xFFFFEFC9,
        0xFFCBE3FF,
        0xFF8DC9FC,
        0xFF52A8F1,
        0xFFFFBB3C,
        0xFFFFFAF2,
      ],
    ),
    (
      .15,
      [
        0xFFFFF3C4,
        0xFFD5F0FF,
        0xFFA6DDFF,
        0xFF6FC3FB,
        0xFF3EA2F0,
        0xFFFFC93C,
        0xFFFFFFFF,
      ],
    ),
    (
      .5,
      [
        0xFFFFF8D6,
        0xFFBFE9FF,
        0xFF7FD0FF,
        0xFF3BAEF5,
        0xFF2A95EA,
        0xFFFFC93C,
        0xFFFFFFFF,
      ],
    ),
    (
      .66,
      [
        0xFFFFF0B8,
        0xFFCDEBF7,
        0xFF93D2F0,
        0xFF56B1E6,
        0xFF3C97DC,
        0xFFFFC02E,
        0xFFFFFFFF,
      ],
    ),
    (
      .71,
      [
        0xFFFFEEB2,
        0xFFFFEFC8,
        0xFFCFC4F2,
        0xFF90AAEA,
        0xFF5E96DE,
        0xFFFFB92E,
        0xFFFFF8F2,
      ],
    ),
    (
      .76,
      [
        0xFFFFEBAE,
        0xFFFFD9A6,
        0xFFF9B9A2,
        0xFFC99BC4,
        0xFF858DD4,
        0xFFFFB02E,
        0xFFFFEFE2,
      ],
    ),
    (
      .895,
      [
        0xFFFFE6A0,
        0xFFFFC670,
        0xFFFF9F5E,
        0xFFF38770,
        0xFFDC7F96,
        0xFFFF8F2E,
        0xFFFFDCC2,
      ],
    ),
    (
      .915,
      [
        0xFFFFDC96,
        0xFFFFAE72,
        0xFFD96C68,
        0xFFA04E83,
        0xFF744993,
        0xFFFF8530,
        0xFFF3B3B0,
      ],
    ),
    (
      1,
      [
        0xFFFFC489,
        0xFFF58B7C,
        0xFFB95A8B,
        0xFF7A4A9E,
        0xFF3F3B8C,
        0xFFFF7A4A,
        0xFFD58BB0,
      ],
    ),
    (
      1.12,
      [
        0xFF7484C4,
        0xFF5061A6,
        0xFF35447F,
        0xFF222E60,
        0xFF151D42,
        0xFFF6F1DC,
        0xFF46558F,
      ],
    ),
  ];

  // The same day after dark: bright skies would glare, so these are deep.
  static const _dark = <(double, List<int>)>[
    (
      -.12,
      [
        0xFF56649F,
        0xFF35417A,
        0xFF27315F,
        0xFF1B2347,
        0xFF111732,
        0xFFF6F1DC,
        0xFF35406F,
      ],
    ),
    (
      0,
      [
        0xFFA06A52,
        0xFF7E4C5C,
        0xFF5D3C63,
        0xFF41335F,
        0xFF292A52,
        0xFFFF9A4D,
        0xFF6A4B66,
      ],
    ),
    (
      .05,
      [
        0xFFA8744E,
        0xFF84506A,
        0xFF5F4578,
        0xFF3F3D75,
        0xFF27305F,
        0xFFFFA545,
        0xFF6A4F78,
      ],
    ),
    (
      .085,
      [
        0xFF8F74A0,
        0xFF6A5E9C,
        0xFF4A5594,
        0xFF304B82,
        0xFF1E3A68,
        0xFFFFB03E,
        0xFF5F6494,
      ],
    ),
    (
      .115,
      [
        0xFF6683B8,
        0xFF4A69A6,
        0xFF345894,
        0xFF25497C,
        0xFF183761,
        0xFFFFBB3C,
        0xFF5577A2,
      ],
    ),
    (
      .15,
      [
        0xFF4C8DB8,
        0xFF2F70A3,
        0xFF23598A,
        0xFF1A4570,
        0xFF133457,
        0xFFFFC93C,
        0xFF4E82A8,
      ],
    ),
    (
      .5,
      [
        0xFF4C95C6,
        0xFF2D76AE,
        0xFF206095,
        0xFF174B7A,
        0xFF103A62,
        0xFFFFC93C,
        0xFF4B86B0,
      ],
    ),
    (
      .66,
      [
        0xFF5A8CAE,
        0xFF3A7099,
        0xFF2A5A82,
        0xFF1E476C,
        0xFF153758,
        0xFFFFC02E,
        0xFF517F9F,
      ],
    ),
    (
      .71,
      [
        0xFF8A7AA0,
        0xFF6A6090,
        0xFF4E5080,
        0xFF374370,
        0xFF21345B,
        0xFFFFB92E,
        0xFF646B98,
      ],
    ),
    (
      .76,
      [
        0xFFA67B45,
        0xFF8A5E50,
        0xFF6B4862,
        0xFF493A66,
        0xFF2C2F5A,
        0xFFFFB02E,
        0xFF6E5570,
      ],
    ),
    (
      .88,
      [
        0xFFB57A34,
        0xFFA05A3A,
        0xFF824246,
        0xFF5E3350,
        0xFF3A2A50,
        0xFFFF8F2E,
        0xFF7E4B52,
      ],
    ),
    (
      1,
      [
        0xFFA86040,
        0xFF82414A,
        0xFF5E3057,
        0xFF3E2756,
        0xFF262147,
        0xFFFF7A4A,
        0xFF5F3E5F,
      ],
    ),
    (
      1.12,
      [
        0xFF56649F,
        0xFF35417A,
        0xFF27315F,
        0xFF1B2347,
        0xFF111732,
        0xFFF6F1DC,
        0xFF35406F,
      ],
    ),
  ];

  static SkyColors at(double t, {bool dark = false}) {
    final keys = dark ? _dark : _light;
    final v = t.clamp(keys.first.$1, keys.last.$1);
    var i = 0;
    while (i < keys.length - 2 && v > keys[i + 1].$1) {
      i++;
    }
    final (from, a) = keys[i];
    final (to, b) = keys[i + 1];
    final f = (v - from) / (to - from);
    Color mix(int n) => Color.lerp(Color(a[n]), Color(b[n]), f)!;

    return SkyColors(
      bands: [for (var n = 0; n < 5; n++) mix(n)],
      sun: mix(5),
      cloud: mix(6),
      // Halfway between black and white nothing is readable, so this flips.
      ink: dark || v < -.0425 || v > .907 ? _nightInk : _dayInk,
      night: v > 1
          ? ((v - 1) / .1).clamp(0.0, 1.0)
          : ((-v - .02) / .08).clamp(0.0, 1.0),
    );
  }
}
