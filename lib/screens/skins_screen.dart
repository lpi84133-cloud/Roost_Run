import 'dart:ui';

import 'package:flutter/material.dart';

import '../app_assets.dart';
import '../main.dart';
import '../models/skin.dart';

class SkinsScreen extends StatefulWidget {
  const SkinsScreen({super.key});

  @override
  State<SkinsScreen> createState() => _SkinsScreenState();
}

class _SkinsScreenState extends State<SkinsScreen> {
  void _onTap(int index) {
    final skin = Skin.all[index];
    final unlocked = storage.unlockedSkins.contains(index);

    if (unlocked) {
      storage.setSelectedSkin(index);
      setState(() {});
      return;
    }

    if (storage.coins >= skin.price) {
      storage.spendCoins(skin.price);
      storage.unlockSkin(index);
      storage.setSelectedSkin(index);
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${skin.name} unlocked!')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Not enough coins for ${skin.name}.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = storage.unlockedSkins;
    final selected = storage.selectedSkin;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AppAssets.backgrounds[1], fit: BoxFit.cover),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
            child: Container(color: Colors.black.withValues(alpha: 0.45)),
          ),
          SafeArea(
            child: Column(
              children: [
                _header(),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 0.82,
                    ),
                    itemCount: Skin.all.length,
                    itemBuilder: (context, index) {
                      return _SkinCard(
                        skin: Skin.all[index],
                        unlocked: unlocked.contains(index),
                        selected: selected == index,
                        affordable: storage.coins >= Skin.all[index].price,
                        onTap: () => _onTap(index),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const Text(
            'SKINS',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(AppAssets.coin, width: 20, height: 20),
                const SizedBox(width: 6),
                Text(
                  '${storage.coins}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SkinCard extends StatelessWidget {
  const _SkinCard({
    required this.skin,
    required this.unlocked,
    required this.selected,
    required this.affordable,
    required this.onTap,
  });

  final Skin skin;
  final bool unlocked;
  final bool selected;
  final bool affordable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? skin.accent : Colors.white24,
            width: selected ? 3 : 1.5,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: skin.accent.withValues(alpha: 0.6),
                    blurRadius: 16,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Text(
              skin.name,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (skin.tint == null)
                    Image.asset(AppAssets.chicken, fit: BoxFit.contain)
                  else
                    ColorFiltered(
                      colorFilter:
                          ColorFilter.mode(skin.tint!, BlendMode.srcATop),
                      child: Image.asset(
                        AppAssets.chicken,
                        fit: BoxFit.contain,
                      ),
                    ),
                  if (!unlocked)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(10),
                      child: const Icon(Icons.lock_rounded,
                          color: Colors.white, size: 32),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12, top: 4),
              child: _statusChip(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip() {
    if (selected) {
      return _chip('SELECTED', skin.accent, Icons.check_rounded);
    }
    if (unlocked) {
      return _chip('SELECT', Colors.white24, Icons.touch_app_rounded);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: affordable
            ? const Color(0xFFFF8F00)
            : Colors.black.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(AppAssets.coin, width: 16, height: 16),
          const SizedBox(width: 4),
          Text(
            '${skin.price}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(text,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 12)),
        ],
      ),
    );
  }
}
