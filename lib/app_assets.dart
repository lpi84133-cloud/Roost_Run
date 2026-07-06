/// Central place for every bundled asset path used across the game.
class AppAssets {
  AppAssets._();

  static const String _dir = 'assets';

  // Branding / loading.
  static const String gameName = '$_dir/Game_Name.webp';
  static const String verticalLoading = '$_dir/Vertical_Loading_Screen.webp';
  static const String horizontalLoading =
      '$_dir/Horizontal_Loading_Screen.webp';
  static const String icon = '$_dir/Icon.png';

  // Backgrounds.
  static const List<String> backgrounds = <String>[
    '$_dir/background_farm_road.webp',
    '$_dir/background_corn_valley.webp',
    '$_dir/background_village_path.webp',
  ];

  // Hero.
  static const String chicken = '$_dir/hero_chicken_asset.webp';

  // Collectibles.
  static const String coin = '$_dir/collectible_coin_asset.webp';

  // Power-ups.
  static const String powerMagnet = '$_dir/powerup_magnet_asset.webp';
  static const String powerShield = '$_dir/powerup_shield_asset.webp';
  static const String powerSpeed = '$_dir/powerup_speed_boost_asset.webp';

  // Obstacles / enemies.
  static const String obstacleGate = '$_dir/obstacle_gate_asset.webp';
  static const String obstacleCart = '$_dir/obstacle_cart_asset.webp';
  static const String obstacleCactus = '$_dir/obstacle_cactus_asset.webp';
  static const String enemyGoat = '$_dir/enemy_goat_asset.webp';
  static const String enemyTurkey = '$_dir/enemy_turkey_asset.webp';

  static const List<String> obstacles = <String>[
    obstacleGate,
    obstacleCart,
    obstacleCactus,
    enemyGoat,
    enemyTurkey,
  ];
}
