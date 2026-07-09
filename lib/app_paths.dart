/// Central catalogue of bundled asset paths.
///
/// Every widget references paths through this class — never hardcoded
/// `Image.asset('assets/…')` at the call site. Renaming the assets
/// folder segment then becomes a single-file change.
class AppPaths {
  AppPaths._();

  static const String _root = 'assets';

  // Branding
  static const String gameTitle = '$_root/Game_Name.webp';
  static const String appIcon = '$_root/icon2.png';

  // Loading (shared background)
  static const String verticalLoading = '$_root/Vertical_Loading_Screen.webp';
  static const String horizontalLoading =
      '$_root/Horizontal_Loading_Screen.webp';

  // Gray-mode status screens (grey variants)
  static const String verticalNoWifi =
      '$_root/Vertical_Nowifi_Screen_GREY.webp';
  static const String horizontalNoWifi =
      '$_root/Horizontal_Nowifi_Screen_GREY.webp';
  static const String verticalNotifications =
      '$_root/Vertical_Notifications_Screen_GREY.webp';
  static const String horizontalNotifications =
      '$_root/Horizontal_Notifications_Screen_GREY.webp';

  // Game backgrounds
  static const List<String> playgroundBackdrops = <String>[
    '$_root/background_farm_road.webp',
    '$_root/background_corn_valley.webp',
    '$_root/background_village_path.webp',
  ];

  // Hero / collectibles
  static const String chicken = '$_root/hero_chicken_asset.webp';
  static const String coin = '$_root/collectible_coin_asset.webp';

  // Power-ups
  static const String powerMagnet = '$_root/powerup_magnet_asset.webp';
  static const String powerShield = '$_root/powerup_shield_asset.webp';
  static const String powerSpeed = '$_root/powerup_speed_boost_asset.webp';

  // Obstacles / enemies
  static const String obstacleGate = '$_root/obstacle_gate_asset.webp';
  static const String obstacleCart = '$_root/obstacle_cart_asset.webp';
  static const String obstacleCactus = '$_root/obstacle_cactus_asset.webp';
  static const String enemyGoat = '$_root/enemy_goat_asset.webp';
  static const String enemyTurkey = '$_root/enemy_turkey_asset.webp';

  static const List<String> obstacles = <String>[
    obstacleGate,
    obstacleCart,
    obstacleCactus,
    enemyGoat,
    enemyTurkey,
  ];

  /// Every asset the loading screen should precache before the first
  /// interactive frame.
  static const List<String> warmUp = <String>[
    gameTitle,
    chicken,
    coin,
    powerMagnet,
    powerShield,
    powerSpeed,
    ...playgroundBackdrops,
    ...obstacles,
  ];
}
