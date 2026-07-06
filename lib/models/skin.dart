import 'package:flutter/material.dart';

/// A chicken skin. Because the game ships a single hero sprite, skins are
/// expressed as a subtle colour tint blended over the chicken plus a themed
/// accent colour used for its glow. Skins are unlocked by spending coins.
class Skin {
  const Skin({
    required this.name,
    required this.price,
    required this.tint,
    required this.accent,
  });

  final String name;
  final int price;

  /// Colour blended over the sprite. `null` = original look.
  final Color? tint;

  /// Accent colour used for the selection glow / UI.
  final Color accent;

  static const List<Skin> all = <Skin>[
    Skin(name: 'Classic', price: 0, tint: null, accent: Color(0xFF4FC3F7)),
    Skin(
      name: 'Sunset',
      price: 150,
      tint: Color(0x55FF7043),
      accent: Color(0xFFFF7043),
    ),
    Skin(
      name: 'Minty',
      price: 300,
      tint: Color(0x5526C6DA),
      accent: Color(0xFF26C6DA),
    ),
    Skin(
      name: 'Royal',
      price: 500,
      tint: Color(0x667E57C2),
      accent: Color(0xFF7E57C2),
    ),
    Skin(
      name: 'Golden',
      price: 800,
      tint: Color(0x66FFC107),
      accent: Color(0xFFFFC107),
    ),
    Skin(
      name: 'Rosy',
      price: 1200,
      tint: Color(0x66EC407A),
      accent: Color(0xFFEC407A),
    ),
  ];
}
