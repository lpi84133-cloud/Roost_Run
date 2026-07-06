import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app_assets.dart';
import '../main.dart';
import '../models/skin.dart';

/// ---------------------------------------------------------------------------
/// Roost Run gameplay.
///
/// The chicken hops across a grid of wooden perches. Swipe up / down / left /
/// right to jump to an adjacent free perch. A rising danger keeps creeping up
/// from behind, so you must keep climbing. Collect coins and power-ups
/// (magnet, shield, speed) and avoid gaps, cracked (dangerous) perches and
/// obstacles. Everything runs locally and offline.
/// ---------------------------------------------------------------------------

enum CellType { gap, perch, trap, obstacle }

enum ItemType { none, coin, magnet, shield, speed }

class _Cell {
  _Cell(this.type, {this.obstacleAsset});
  CellType type;
  ItemType item = ItemType.none;
  String? obstacleAsset;
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  static const int cols = 5;
  static const int startRow = 3;

  // Solid header colour: the score/coins/best/pause row - and the status bar
  // area above it - always sit on this flat blue banner instead of the
  // scrolling game scene, so nothing from the playfield ever shows through.
  static const Color _headerColor = Color(0xFF1B6FB3);

  final Random _rng = Random();
  late final Ticker _ticker;

  // Board data, generated lazily row by row.
  final Map<int, List<_Cell>> _board = {};
  int _generatedUpTo = -1;
  int _lastPathCol = cols ~/ 2;
  int _lastPowerupRow = 0;
  int? _lastPruneFloor;

  // Chicken position (logical + smoothed display values).
  int _col = cols ~/ 2;
  int _row = startRow;
  double _colF = (cols ~/ 2).toDouble();
  double _rowF = startRow.toDouble();
  double _cameraRow = startRow.toDouble();
  int _maxRow = startRow;

  // Rising danger.
  double _dangerRow = startRow - 7.0;
  double _dangerSpeed = 0.9;

  // Timing.
  Duration _lastTick = Duration.zero;
  double _time = 0;

  // Power-ups (seconds of game-time remaining).
  double _magnet = 0;
  double _speed = 0;
  bool _shield = false;

  // Run stats.
  int _coins = 0;
  int _score = 0;

  bool _started = false;
  bool _gameOver = false;
  bool _paused = false;

  // Hop squash animation helper (0..1, 1 = just hopped).
  double _hop = 0;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
    _resetGame();
    _ticker = createTicker(_onTick)..start();
  }

  void _resetGame() {
    _board.clear();
    _generatedUpTo = -1;
    _lastPathCol = cols ~/ 2;
    _lastPowerupRow = 0;
    _lastPruneFloor = null;
    _col = cols ~/ 2;
    _row = startRow;
    _colF = _col.toDouble();
    _rowF = _row.toDouble();
    _cameraRow = _row.toDouble();
    _maxRow = startRow;
    _dangerRow = startRow - 7.0;
    _dangerSpeed = 0.9;
    _time = 0;
    _magnet = 0;
    _speed = 0;
    _shield = false;
    _coins = 0;
    _score = 0;
    _started = false;
    _gameOver = false;
    _paused = false;
    _hop = 0;
    _ensureGenerated(startRow + 40);
  }

  // ------------------------------------------------------------------ board
  void _ensureGenerated(int uptoRow) {
    while (_generatedUpTo < uptoRow) {
      _generatedUpTo++;
      _board[_generatedUpTo] = _generateRow(_generatedUpTo);
    }
    // Prune far-away rows below the camera to keep memory bounded. This is a
    // full-map scan, so only do it when the cutoff has actually advanced
    // instead of on every single animation frame (was a real jank source).
    final int cutoff = _cameraRow.floor() - 12;
    if (_lastPruneFloor == null || cutoff > _lastPruneFloor!) {
      _board.removeWhere((key, _) => key < cutoff);
      _lastPruneFloor = cutoff;
    }
  }

  List<_Cell> _generateRow(int r) {
    // Safe starting platform.
    if (r <= startRow) {
      return List.generate(cols, (_) => _Cell(CellType.perch));
    }

    final int prevPath = _lastPathCol;
    int newPath = (prevPath + (_rng.nextInt(3) - 1)).clamp(0, cols - 1);
    _lastPathCol = newPath;

    // Difficulty ramps with progress (0..1).
    final double d = (r / 60.0).clamp(0.0, 1.0);
    final double wPerch = 60 - 22 * d;
    final double wGap = 18 + 6 * d;
    final double wTrap = 6 + 10 * d;
    final double wObstacle = 10 + 6 * d;
    final double total = wPerch + wGap + wTrap + wObstacle;

    final row = <_Cell>[];
    for (int c = 0; c < cols; c++) {
      final bool safe = c == prevPath || c == newPath;
      if (safe) {
        row.add(_Cell(CellType.perch));
        continue;
      }
      final double roll = _rng.nextDouble() * total;
      if (roll < wPerch) {
        row.add(_Cell(CellType.perch));
      } else if (roll < wPerch + wGap) {
        row.add(_Cell(CellType.gap));
      } else if (roll < wPerch + wGap + wTrap) {
        row.add(_Cell(CellType.trap));
      } else {
        row.add(_Cell(
          CellType.obstacle,
          obstacleAsset:
              AppAssets.obstacles[_rng.nextInt(AppAssets.obstacles.length)],
        ));
      }
    }

    _decorateRow(r, row);
    return row;
  }

  void _decorateRow(int r, List<_Cell> row) {
    // Place a spaced-out power-up on a perch.
    if (r - _lastPowerupRow >= 7 && _rng.nextDouble() < 0.45) {
      final perchCols = [
        for (int c = 0; c < cols; c++)
          if (row[c].type == CellType.perch) c
      ];
      if (perchCols.isNotEmpty) {
        final c = perchCols[_rng.nextInt(perchCols.length)];
        const pool = [ItemType.magnet, ItemType.shield, ItemType.speed];
        row[c].item = pool[_rng.nextInt(pool.length)];
        _lastPowerupRow = r;
      }
    }
    // Scatter coins on remaining perches.
    for (int c = 0; c < cols; c++) {
      if (row[c].type == CellType.perch &&
          row[c].item == ItemType.none &&
          _rng.nextDouble() < 0.20) {
        row[c].item = ItemType.coin;
      }
    }
  }

  _Cell? _cellAt(int col, int row) {
    if (col < 0 || col >= cols) return null;
    return _board[row]?[col];
  }

  // ------------------------------------------------------------------ input
  void _handleSwipe(int dCol, int dRow) {
    if (_gameOver || _paused) return;
    _started = true;

    final int targetCol = _col + dCol;
    final int targetRow = _row + dRow;
    final cell = _cellAt(targetCol, targetRow);

    if (cell == null) return; // Off the board horizontally.
    if (cell.type == CellType.gap || cell.type == CellType.obstacle) {
      return; // Blocked - not a free perch.
    }

    if (cell.type == CellType.trap) {
      if (_shield) {
        _shield = false;
        cell.type = CellType.perch; // Shield saves the hop.
      } else {
        _moveTo(targetCol, targetRow);
        _die();
        return;
      }
    }

    _moveTo(targetCol, targetRow);
  }

  void _moveTo(int col, int row) {
    _col = col;
    _row = row;
    _hop = 1;
    if (row > _maxRow) {
      _maxRow = row;
    }
    _collect(col, row);
    _ensureGenerated(_maxRow + 40);
    _recomputeScore();
  }

  void _collect(int col, int row) {
    final cell = _cellAt(col, row);
    if (cell == null) return;
    switch (cell.item) {
      case ItemType.coin:
        _coins++;
        break;
      case ItemType.magnet:
        _magnet = 6;
        break;
      case ItemType.shield:
        _shield = true;
        break;
      case ItemType.speed:
        _speed = 4;
        break;
      case ItemType.none:
        break;
    }
    cell.item = ItemType.none;
  }

  void _recomputeScore() {
    _score = (_maxRow - startRow).clamp(0, 1 << 30) + _coins * 3;
  }

  // ------------------------------------------------------------------ loop
  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    double dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (dt > 0.05) dt = 0.05; // Clamp big frame gaps.

    if (!_gameOver && !_paused && _started) {
      _time += dt;

      // Danger accelerates over time; the speed power-up nearly freezes it.
      _dangerSpeed = min(3.2, 0.9 + _time * 0.03);
      final double effSpeed = _speed > 0 ? _dangerSpeed * 0.12 : _dangerSpeed;
      _dangerRow += effSpeed * dt;

      if (_magnet > 0) {
        _magnet -= dt;
        _magnetPull();
      }
      if (_speed > 0) _speed -= dt;

      // Caught by the rising danger?
      if (_dangerRow >= _row - 0.05) {
        if (_shield) {
          _shield = false;
          _dangerRow = _row - 4.5; // Shield pushes the danger back.
        } else {
          _die();
        }
      }
    }

    // Smooth display values toward logical targets.
    _colF += (_col - _colF) * min(1, dt * 20);
    _rowF += (_row - _rowF) * min(1, dt * 20);
    _cameraRow += (_rowF - _cameraRow) * min(1, dt * 9);
    if (_hop > 0) _hop = max(0, _hop - dt * 6);

    if (mounted) setState(() {});
  }

  void _magnetPull() {
    for (int r = _row - 1; r <= _row + 1; r++) {
      for (int c = _col - 1; c <= _col + 1; c++) {
        final cell = _cellAt(c, r);
        if (cell != null && cell.item == ItemType.coin) {
          cell.item = ItemType.none;
          _coins++;
        }
      }
    }
    _recomputeScore();
  }

  void _die() {
    if (_gameOver) return;
    _gameOver = true;
    _recomputeScore();
    storage.addCoins(_coins);
    storage.setBestScore(_score);
    HapticFeedback.mediumImpact();
  }

  void _restart() {
    setState(_resetGame);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ view
  @override
  Widget build(BuildContext context) {
    final skin = Skin.all[storage.selectedSkin.clamp(0, Skin.all.length - 1)];
    final bgIndex = (_maxRow ~/ 25) % AppAssets.backgrounds.length;

    // Computed from the full device width up front so the background (which
    // now lives behind the header too, edge-to-edge) and the gameplay grid
    // below always agree on the same cell size.
    final double fullWidth = MediaQuery.sizeOf(context).width;
    final double cellSize = fullWidth / cols;

    return Scaffold(
      backgroundColor: const Color(0xFF10202E),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // One continuous, edge-to-edge scene (crossfades smoothly between
          // themes) that runs behind the status bar, the header AND the
          // playfield - nothing carves it into separate disconnected bands.
          RepaintBoundary(
            child: Transform.translate(
              offset: Offset(0, (_cameraRow * cellSize * 0.15) % 200),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 900),
                child: Image.asset(
                  AppAssets.backgrounds[bgIndex],
                  key: ValueKey(bgIndex),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Container(color: Colors.black.withValues(alpha: 0.12)),
          ),

          Column(
            children: [
              // A soft, translucent gradient banner sits ON TOP of the scene
              // above (which stays visible through it) instead of a flat
              // opaque block - reads as one clean picture with a light HUD
              // overlay rather than separate stacked stripes.
              _buildHeader(),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = constraints.biggest;
                      final double cellSize = size.width / cols;
                      final double chickenY = size.height * 0.60;

                      _ensureGenerated(
                          (_cameraRow + size.height / cellSize + 4).ceil());

                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragEnd: (details) {
                          final v = details.primaryVelocity ?? 0;
                          if (v < -80) {
                            _handleSwipe(0, 1); // Swipe up -> move forward.
                          } else if (v > 80) {
                            _handleSwipe(0, -1); // Swipe down -> move back.
                          }
                        },
                        onHorizontalDragEnd: (details) {
                          final v = details.primaryVelocity ?? 0;
                          if (v < -80) {
                            _handleSwipe(-1, 0);
                          } else if (v > 80) {
                            _handleSwipe(1, 0);
                          }
                        },
                        onTap: () => _handleSwipe(0, 1), // Tap = hop forward.
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Perches (flat shapes, no per-frame shaders).
                            RepaintBoundary(
                              child: CustomPaint(
                                painter: _BoardPainter(
                                  board: _board,
                                  cameraRow: _cameraRow,
                                  cellSize: cellSize,
                                  chickenY: chickenY,
                                ),
                              ),
                            ),

                            // Items, obstacles and the chicken.
                            ..._buildSprites(size, cellSize, chickenY, skin),

                            // Rising danger, drawn last so it always fully
                            // and cleanly covers whatever perch/coin/obstacle
                            // used to be there - no half-visible sprites
                            // poking through its edge.
                            RepaintBoundary(
                              child: CustomPaint(
                                painter: _DangerPainter(
                                  cameraRow: _cameraRow,
                                  cellSize: cellSize,
                                  chickenY: chickenY,
                                  dangerRow: _dangerRow,
                                ),
                              ),
                            ),

                            if (!_started && !_gameOver)
                              _buildStartHint(size),
                            if (_gameOver) _buildGameOver(),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSprites(
      Size size, double cellSize, double chickenY, Skin skin) {
    final widgets = <Widget>[];
    final int minRow = (_cameraRow - chickenY / cellSize - 2).floor();
    final int maxRow =
        (_cameraRow + (size.height - chickenY) / cellSize + 2).ceil();

    double cellY(num row) => chickenY - (row - _cameraRow) * cellSize;
    double cellX(num col) => col * cellSize + cellSize / 2;

    for (int r = maxRow; r >= minRow; r--) {
      final rowCells = _board[r];
      if (rowCells == null) continue;
      for (int c = 0; c < cols; c++) {
        final cell = rowCells[c];
        final cx = cellX(c);
        final cy = cellY(r);

        if (cell.type == CellType.obstacle && cell.obstacleAsset != null) {
          widgets.add(_positioned(
            cx,
            cy - cellSize * 0.20,
            cellSize * 0.82,
            Image.asset(cell.obstacleAsset!, fit: BoxFit.contain),
          ));
        }

        if (cell.item != ItemType.none) {
          final asset = switch (cell.item) {
            ItemType.coin => AppAssets.coin,
            ItemType.magnet => AppAssets.powerMagnet,
            ItemType.shield => AppAssets.powerShield,
            ItemType.speed => AppAssets.powerSpeed,
            ItemType.none => AppAssets.coin,
          };
          final double s =
              cell.item == ItemType.coin ? cellSize * 0.48 : cellSize * 0.64;
          widgets.add(_positioned(
            cx,
            cy - cellSize * 0.32,
            s,
            Image.asset(asset, fit: BoxFit.contain),
          ));
        }
      }
    }

    // Chicken (drawn last, on top so it never gets hidden behind anything).
    final double chX = cellX(_colF);
    final double chY = cellY(_rowF) - cellSize * 0.18 - _hop * cellSize * 0.22;
    final double chSize = cellSize * 0.92;
    widgets.add(Positioned(
      left: chX - chSize / 2,
      top: chY - chSize / 2,
      width: chSize,
      height: chSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Flat ground shadow keeps the chicken readable against any
          // background and grounds it visually (cheap - no blur).
          Align(
            alignment: const Alignment(0, 0.86),
            child: Container(
              width: chSize * 0.55,
              height: chSize * 0.14,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(100),
              ),
            ),
          ),
          if (_shield)
            Container(
              width: chSize * 1.18,
              height: chSize * 1.18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: const Color(0xFF64B5F6), width: 3),
                color: const Color(0x3364B5F6),
              ),
            ),
          if (_speed > 0)
            Container(
              width: chSize * 1.22,
              height: chSize * 1.22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: const Color(0xFFFFC107), width: 3),
              ),
            ),
          if (skin.tint == null)
            Image.asset(AppAssets.chicken, fit: BoxFit.contain)
          else
            ColorFiltered(
              colorFilter: ColorFilter.mode(skin.tint!, BlendMode.srcATop),
              child: Image.asset(AppAssets.chicken, fit: BoxFit.contain),
            ),
        ],
      ),
    ));

    return widgets;
  }

  Widget _positioned(double cx, double cy, double s, Widget child) {
    return Positioned(
      left: cx - s / 2,
      top: cy - s / 2,
      width: s,
      height: s,
      child: child,
    );
  }

  // ------------------------------------------------------------------ HUD
  Widget _buildHeader() {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _headerColor.withValues(alpha: 0.60),
                _headerColor.withValues(alpha: 0.32),
                _headerColor.withValues(alpha: 0.0),
              ],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      _hudPill(Icons.stars_rounded, const Color(0xFFFFD54F),
                          'SCORE', '$_score'),
                      const SizedBox(width: 8),
                      _coinPill(),
                      const Spacer(),
                      _hudPill(
                          Icons.emoji_events_rounded,
                          const Color(0xFFFFD54F),
                          'BEST',
                          '${storage.bestScore}'),
                      const SizedBox(width: 8),
                      _iconButton(
                        _paused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                        () => setState(() => _paused = !_paused),
                      ),
                    ],
                  ),
                  _buildPowerBar(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPowerBar() {
    final active = <Widget>[];
    if (_shield) {
      active.add(_powerChip(AppAssets.powerShield, null, const Color(0xFF64B5F6)));
    }
    if (_magnet > 0) {
      active.add(_powerChip(
          AppAssets.powerMagnet, _magnet / 6, const Color(0xFFEF5350)));
    }
    if (_speed > 0) {
      active.add(_powerChip(
          AppAssets.powerSpeed, _speed / 4, const Color(0xFFFFC107)));
    }
    if (active.isEmpty) return const SizedBox(height: 0);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Row(mainAxisSize: MainAxisSize.min, children: active),
      ),
    );
  }

  Widget _powerChip(String asset, double? progress, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(asset, width: 26, height: 26),
          if (progress != null) ...[
            const SizedBox(width: 4),
            SizedBox(
              width: 30,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress.clamp(0, 1),
                  minHeight: 5,
                  backgroundColor: Colors.white24,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _hudPill(IconData icon, Color color, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 6),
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
                      fontSize: 17,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _coinPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(AppAssets.coin, width: 22, height: 22),
          const SizedBox(width: 6),
          Text('$_coins',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _iconButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }

  Widget _buildStartHint(Size size) {
    return IgnorePointer(
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.swipe_rounded, color: Colors.white, size: 46),
              SizedBox(height: 10),
              Text(
                'Swipe to hop between perches',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 4),
              Text(
                'Keep climbing — don\'t get caught!',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGameOver() {
    return Container(
      color: Colors.black.withValues(alpha: 0.65),
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 32),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF1C2E3E),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('GAME OVER',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2)),
              const SizedBox(height: 18),
              _resultRow(Icons.stars_rounded, const Color(0xFFFFD54F), 'Score',
                  '$_score'),
              const SizedBox(height: 8),
              _resultRow(Icons.emoji_events_rounded, const Color(0xFFFFB300),
                  'Best', '${storage.bestScore}'),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(AppAssets.coin, width: 22, height: 22),
                  const SizedBox(width: 8),
                  Text('+$_coins coins',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _restart,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF8F00),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 26),
                  label: const Text('PLAY AGAIN',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.home_rounded),
                  label: const Text('HOME',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultRow(IconData icon, Color color, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 8),
        Text('$label: ',
            style: const TextStyle(color: Colors.white70, fontSize: 16)),
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800)),
      ],
    );
  }
}

/// Paints the wooden perches.
class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.board,
    required this.cameraRow,
    required this.cellSize,
    required this.chickenY,
  });

  final Map<int, List<_Cell>> board;
  final double cameraRow;
  final double cellSize;
  final double chickenY;

  static const int cols = _GameScreenState.cols;

  double _cellY(num row) => chickenY - (row - cameraRow) * cellSize;
  double _cellX(num col) => col * cellSize + cellSize / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final int minRow = (cameraRow - chickenY / cellSize - 2).floor();
    final int maxRow =
        (cameraRow + (size.height - chickenY) / cellSize + 2).ceil();

    final perchW = cellSize * 0.86;
    final perchH = cellSize * 0.40;

    // Flat, reusable paints - built once per frame instead of once per cell
    // (no shaders/gradients), which is both a cleaner flat look and a lot
    // cheaper to rasterize than the previous per-cell gradients + shadows.
    final perchFill = Paint()..color = const Color(0xFFAD7C4F);
    final perchEdge = Paint()..color = const Color(0xFF6E4A2C);
    final trapFill = Paint()..color = const Color(0xFFB33A2E);
    final trapEdge = Paint()..color = const Color(0xFF7A1E16);
    final crackPaint = Paint()
      ..color = const Color(0xFF400000)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    for (int r = maxRow; r >= minRow; r--) {
      final rowCells = board[r];
      if (rowCells == null) continue;
      for (int c = 0; c < cols; c++) {
        final cell = rowCells[c];
        if (cell.type == CellType.gap) continue;

        final cx = _cellX(c);
        final cy = _cellY(r) + cellSize * 0.16;
        final rect = Rect.fromCenter(
          center: Offset(cx, cy),
          width: perchW,
          height: perchH,
        );
        final radius = Radius.circular(perchH * 0.35);
        final rrect = RRect.fromRectAndRadius(rect, radius);
        final bool trap = cell.type == CellType.trap;

        canvas.drawRRect(rrect, trap ? trapFill : perchFill);

        // Simple flat edge strip along the bottom for a touch of depth
        // without a blurred shadow (cheap, minimalist).
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(rect.left, rect.bottom - perchH * 0.22, rect.right,
                rect.bottom),
            Radius.circular(perchH * 0.2),
          ),
          trap ? trapEdge : perchEdge,
        );

        if (trap) {
          canvas.drawLine(Offset(cx - perchW * 0.18, cy - perchH * 0.12),
              Offset(cx + perchW * 0.05, cy + perchH * 0.14), crackPaint);
          canvas.drawLine(Offset(cx + perchW * 0.05, cy + perchH * 0.14),
              Offset(cx + perchW * 0.2, cy - perchH * 0.1), crackPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}

/// Paints the rising danger zone. Kept as its own painter drawn on top of the
/// perches AND all sprites (coins/obstacles/chicken), so it always fully and
/// cleanly covers whatever used to be there instead of leaving half-visible
/// sprite fragments poking out through its edge.
class _DangerPainter extends CustomPainter {
  _DangerPainter({
    required this.cameraRow,
    required this.cellSize,
    required this.chickenY,
    required this.dangerRow,
  });

  final double cameraRow;
  final double cellSize;
  final double chickenY;
  final double dangerRow;

  double _cellY(num row) => chickenY - (row - cameraRow) * cellSize;

  @override
  void paint(Canvas canvas, Size size) {
    final double edgeY = _cellY(dangerRow);
    if (edgeY > size.height) return; // Danger not visible yet.

    final double top = edgeY.clamp(0.0, size.height);
    // Solid, fully opaque fill - deliberately NOT translucent, so it always
    // gives a clean, complete cut instead of ghosting whatever is behind it.
    canvas.drawRect(
      Rect.fromLTRB(0, top, size.width, size.height),
      Paint()..color = const Color(0xFF3D0A0A),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, top - 3, size.width, 5),
      Paint()..color = const Color(0xFFFF7043),
    );
  }

  @override
  bool shouldRepaint(covariant _DangerPainter old) => true;
}
