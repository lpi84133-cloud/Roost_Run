import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_assets.dart';
import '../main.dart';
import 'game_screen.dart';
import 'skins_screen.dart';
import 'web_page_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    // Everything from the menu onward is played in portrait.
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
  }

  Future<void> _openGame() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const GameScreen()),
    );
    if (mounted) setState(() {}); // Refresh coins / best score on return.
  }

  Future<void> _openSkins() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SkinsScreen()),
    );
    if (mounted) setState(() {});
  }

  void _openWeb(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WebPageScreen(title: title, url: url)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AppAssets.backgrounds[2], fit: BoxFit.cover),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
            child: Container(color: Colors.black.withValues(alpha: 0.35)),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  _statsBar(),
                  const Spacer(flex: 2),
                  Image.asset(AppAssets.gameName, fit: BoxFit.contain),
                  const SizedBox(height: 8),
                  Image.asset(AppAssets.chicken, height: 150),
                  const Spacer(flex: 2),
                  _MenuButton(
                    label: 'PLAY',
                    icon: Icons.play_arrow_rounded,
                    color: const Color(0xFFFF8F00),
                    onTap: _openGame,
                    big: true,
                  ),
                  const SizedBox(height: 16),
                  _MenuButton(
                    label: 'SKINS',
                    icon: Icons.checkroom_rounded,
                    color: const Color(0xFF29B6F6),
                    onTap: _openSkins,
                  ),
                  const Spacer(flex: 1),
                  _footerLinks(),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statsBar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _StatPill(
          icon: Icons.emoji_events_rounded,
          iconColor: const Color(0xFFFFD54F),
          label: 'BEST',
          value: '${storage.bestScore}',
        ),
        const SizedBox(width: 12),
        _StatPill(
          asset: AppAssets.coin,
          label: 'COINS',
          value: '${storage.coins}',
        ),
      ],
    );
  }

  Widget _footerLinks() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TextButton.icon(
          onPressed: () => _openWeb(
            'Privacy Policy',
            'https://roostrun.com/privacy-policy.html',
          ),
          icon: const Icon(Icons.privacy_tip_outlined,
              size: 18, color: Colors.white),
          label: const Text('Privacy Policy',
              style: TextStyle(color: Colors.white)),
        ),
        Container(
          width: 1,
          height: 18,
          color: Colors.white54,
          margin: const EdgeInsets.symmetric(horizontal: 4),
        ),
        TextButton.icon(
          onPressed: () =>
              _openWeb('Support', 'https://roostrun.com/support.html'),
          icon: const Icon(Icons.support_agent_rounded,
              size: 18, color: Colors.white),
          label: const Text('Support', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    this.icon,
    this.asset,
    this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData? icon;
  final String? asset;
  final Color? iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (asset != null)
            Image.asset(asset!, width: 22, height: 22)
          else
            Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label,
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w600)),
              Text(value,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.big = false,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: big ? 68 : 56,
      child: ElevatedButton.icon(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        icon: Icon(icon, size: big ? 34 : 26),
        label: Text(
          label,
          style: TextStyle(
            fontSize: big ? 26 : 20,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
      ),
    );
  }
}
