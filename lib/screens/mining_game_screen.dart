import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../engine/question_engine.dart';
import '../models/bilsem_models.dart';
import 'quiz_screen.dart';

enum _BType { air, grass, dirt, stone, wood, leaves, gold, diamond, bedrock }

class _Cell {
  _BType type;
  int hp;
  int maxHp;

  _Cell(this.type, this.hp) : maxHp = hp;
}

class MiningGameScreen extends StatefulWidget {
  final int grade;
  final bool soundEnabled;
  final void Function(
    BilsemQuestion q,
    bool isCorrect,
    int chosenIndex,
    int elapsedSeconds,
  ) onAnswered;
  final void Function(int bonusStars) onEarnStars;

  const MiningGameScreen({
    super.key,
    required this.grade,
    required this.soundEnabled,
    required this.onAnswered,
    required this.onEarnStars,
  });

  @override
  State<MiningGameScreen> createState() => _MiningGameScreenState();
}

class _MiningGameScreenState extends State<MiningGameScreen> {
  static const int _w = 30;
  static const int _h = 22;
  static const double _tile = 44.0;

  final Random _rng = Random();
  late List<List<_Cell>> _grid;

  // Oyuncu fiziği (blok koordinatlarında)
  double _px = 14.0;
  double _py = 3.0;
  double _vx = 0.0;
  double _vy = 0.0;
  bool _onGround = false;
  bool _facingRight = true;
  double _walkAnim = 0.0;

  // Kontroller
  bool _leftHeld = false;
  bool _rightHeld = false;
  bool _paused = false;

  // Oyun durumu
  int _worldLevel = 1;
  int _sessionStars = 0;
  int _diamondsFound = 0;
  final int _totalDiamonds = 5;

  // Envanter (0: Kazma, 1: Toprak, 2: Taş, 3: Odun)
  int _selectedSlot = 0;
  int _invDirt = 0;
  int _invStone = 0;
  int _invWood = 0;

  // Kamera
  double _camX = 0;
  double _camY = 0;
  Size _viewSize = const Size(400, 500);

  Timer? _loop;

  @override
  void initState() {
    super.initState();
    _generateWorld();
    _loop = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
  }

  @override
  void dispose() {
    _loop?.cancel();
    super.dispose();
  }

  void _generateWorld() {
    _diamondsFound = 0;
    _grid = List.generate(_h, (_) => List.generate(_w, (_) => _Cell(_BType.air, 0)));

    final surface = List<int>.filled(_w, 6);
    int cur = 6;
    for (int x = 0; x < _w; x++) {
      if (x > 2 && x < _w - 2 && _rng.nextDouble() < 0.35) {
        cur = (cur + (_rng.nextBool() ? 1 : -1)).clamp(5, 8);
      }
      surface[x] = cur;
    }

    for (int x = 0; x < _w; x++) {
      final sy = surface[x];
      for (int y = sy; y < _h; y++) {
        if (y == _h - 1) {
          _grid[y][x] = _Cell(_BType.bedrock, 999);
        } else if (y == sy) {
          _grid[y][x] = _Cell(_BType.grass, 1);
        } else if (y <= sy + 2) {
          _grid[y][x] = _Cell(_BType.dirt, 1);
        } else {
          final isGold = _rng.nextDouble() < 0.08;
          _grid[y][x] = isGold ? _Cell(_BType.gold, 2) : _Cell(_BType.stone, 2);
        }
      }
    }

    // Ağaçlar
    for (int x = 3; x < _w - 3; x += 6) {
      final sy = surface[x];
      if (sy >= 5) {
        _grid[sy - 1][x] = _Cell(_BType.wood, 1);
        _grid[sy - 2][x] = _Cell(_BType.wood, 1);
        _grid[sy - 3][x] = _Cell(_BType.wood, 1);
        for (int lx = x - 1; lx <= x + 1; lx++) {
          _grid[sy - 3][lx] = _Cell(_BType.leaves, 1);
          _grid[sy - 4][lx] = _Cell(_BType.leaves, 1);
        }
      }
    }

    // 5 adet gizli Elmas Soru Bloğu yerleştir
    int placed = 0;
    while (placed < _totalDiamonds) {
      final rx = 2 + _rng.nextInt(_w - 4);
      final ry = surface[rx] + 3 + _rng.nextInt(_h - surface[rx] - 5);
      if (_grid[ry][rx].type == _BType.stone || _grid[ry][rx].type == _BType.gold) {
        _grid[ry][rx] = _Cell(_BType.diamond, 2);
        placed++;
      }
    }

    _px = (_w / 2).floorToDouble();
    _py = (surface[_px.toInt()] - 2).toDouble();
    _vx = 0;
    _vy = 0;
  }

  bool _isSolid(int x, int y) {
    if (x < 0 || x >= _w || y < 0 || y >= _h) return true;
    final t = _grid[y][x].type;
    return t != _BType.air && t != _BType.wood && t != _BType.leaves;
  }

  void _tick() {
    if (_paused || !mounted) return;

    const pw = 0.62;
    const ph = 1.65;

    if (_leftHeld && !_rightHeld) {
      _vx = -0.13;
      _facingRight = false;
      _walkAnim += 0.25;
    } else if (_rightHeld && !_leftHeld) {
      _vx = 0.13;
      _facingRight = true;
      _walkAnim += 0.25;
    } else {
      _vx = 0;
    }

    // Yatay hareket + çarpışma
    double nx = _px + _vx;
    if (_vx > 0) {
      final rightCol = (nx + pw).floor();
      if (_isSolid(rightCol, _py.floor()) ||
          _isSolid(rightCol, (_py + ph * 0.5).floor()) ||
          _isSolid(rightCol, (_py + ph - 0.05).floor())) {
        nx = rightCol - pw - 0.001;
      }
    } else if (_vx < 0) {
      final leftCol = nx.floor();
      if (_isSolid(leftCol, _py.floor()) ||
          _isSolid(leftCol, (_py + ph * 0.5).floor()) ||
          _isSolid(leftCol, (_py + ph - 0.05).floor())) {
        nx = leftCol + 1.001;
      }
    }
    _px = nx.clamp(0.1, _w - pw - 0.1);

    // Dikey hareket + yerçekimi
    _vy = (_vy + 0.022).clamp(-0.45, 0.45);
    double ny = _py + _vy;
    _onGround = false;

    if (_vy > 0) {
      final botRow = (ny + ph).floor();
      if (_isSolid(_px.floor(), botRow) || _isSolid((_px + pw).floor(), botRow)) {
        ny = botRow - ph - 0.001;
        _vy = 0;
        _onGround = true;
      }
    } else if (_vy < 0) {
      final topRow = ny.floor();
      if (_isSolid(_px.floor(), topRow) || _isSolid((_px + pw).floor(), topRow)) {
        ny = topRow + 1.001;
        _vy = 0;
      }
    }
    _py = ny.clamp(0.0, _h - ph - 0.1);

    // Kamera takibi
    final targetCamX = (_px + pw / 2) * _tile - _viewSize.width / 2;
    final targetCamY = (_py + ph / 2) * _tile - _viewSize.height / 2;
    final maxCamX = max(0.0, _w * _tile - _viewSize.width);
    final maxCamY = max(0.0, _h * _tile - _viewSize.height);
    _camX = targetCamX.clamp(0.0, maxCamX);
    _camY = targetCamY.clamp(0.0, maxCamY);

    setState(() {});
  }

  void _jump() {
    if (_onGround) {
      _vy = -0.35;
      _onGround = false;
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _handleTap(Offset localPos) async {
    final tx = ((localPos.dx + _camX) / _tile).floor();
    final ty = ((localPos.dy + _camY) / _tile).floor();
    if (tx < 0 || tx >= _w || ty < 0 || ty >= _h) return;

    // Ulaşma mesafesi (Minecraft gibi karakterin etrafı)
    final dist = sqrt(pow((tx + 0.5) - (_px + 0.31), 2) + pow((ty + 0.5) - (_py + 0.8), 2));
    if (dist > 3.8) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 700),
          content: Text('⛏️ O blok çok uzakta, biraz daha yaklaş!'),
        ),
      );
      return;
    }

    final cell = _grid[ty][tx];

    // Blok koyma modu
    if (_selectedSlot > 0) {
      if (cell.type != _BType.air) return;
      // Oyuncunun üstüne blok koyma
      final overlapsPlayer =
          tx + 1 > _px && tx < _px + 0.62 && ty + 1 > _py && ty < _py + 1.65;
      if (overlapsPlayer) return;

      if (_selectedSlot == 1 && _invDirt > 0) {
        setState(() {
          _grid[ty][tx] = _Cell(_BType.dirt, 1);
          _invDirt--;
        });
        HapticFeedback.lightImpact();
      } else if (_selectedSlot == 2 && _invStone > 0) {
        setState(() {
          _grid[ty][tx] = _Cell(_BType.stone, 2);
          _invStone--;
        });
        HapticFeedback.lightImpact();
      } else if (_selectedSlot == 3 && _invWood > 0) {
        setState(() {
          _grid[ty][tx] = _Cell(_BType.wood, 1);
          _invWood--;
        });
        HapticFeedback.lightImpact();
      }
      return;
    }

    // Kazma modu
    if (cell.type == _BType.air || cell.type == _BType.bedrock) return;
    HapticFeedback.mediumImpact();

    if (cell.hp > 1) {
      setState(() => cell.hp--);
      return;
    }

    if (cell.type == _BType.diamond) {
      await _openDiamondQuiz(tx, ty);
      return;
    }

    setState(() {
      if (cell.type == _BType.grass || cell.type == _BType.dirt) _invDirt++;
      if (cell.type == _BType.stone) _invStone++;
      if (cell.type == _BType.wood) _invWood++;
      if (cell.type == _BType.gold) {
        _sessionStars += 5;
        widget.onEarnStars(5);
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            duration: Duration(milliseconds: 900),
            content: Text('🪙 Altın Cevheri! +5 ⭐ kazandın!'),
          ),
        );
      }
      _grid[ty][tx] = _Cell(_BType.air, 0);
    });
  }

  Future<void> _openDiamondQuiz(int tx, int ty) async {
    _paused = true;
    _leftHeld = false;
    _rightHeld = false;

    final cat = QuestionCategory.values[_rng.nextInt(QuestionCategory.values.length)];
    final qId = _rng.nextInt(QuestionEngine.poolSizePerGroup);
    final q = QuestionEngine.generate(grade: widget.grade, category: cat, questionId: qId);

    bool okAns = false;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          title: '💎 Elmas Blok Sorusu',
          questions: [q],
          soundEnabled: widget.soundEnabled,
          onAnswered: (qq, ok, chosen, sec) {
            okAns = ok;
            widget.onAnswered(qq, ok, chosen, sec);
          },
        ),
      ),
    );

    if (!mounted) return;
    _paused = false;

    setState(() {
      _grid[ty][tx] = _Cell(_BType.air, 0);
      _diamondsFound++;
      if (okAns) {
        _sessionStars += 25;
        widget.onEarnStars(25);
      }
    });

    if (okAns) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('💎 Elmas Bloğu Kırıldı! +25 ⭐ Bonus!')),
      );
    }

    if (_diamondsFound >= _totalDiamonds) {
      _paused = true;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text('🏆 Dünya $_worldLevel Tamamlandı!'),
          content: const Text('Tüm Elmas Soru Bloklarını buldun! Yeni bir dünyaya geçmeye hazır mısın?'),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  _worldLevel++;
                  _generateWorld();
                  _paused = false;
                });
              },
              child: Text('Dünya ${_worldLevel + 1}\'e Geç ⛏️'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Stack(
          children: [
            // Oyun Dünyası
            LayoutBuilder(
              builder: (_, constraints) {
                _viewSize = Size(constraints.maxWidth, constraints.maxHeight);
                return GestureDetector(
                  onTapUp: (d) => _handleTap(d.localPosition),
                  child: CustomPaint(
                    size: _viewSize,
                    painter: _MinecraftPainter(
                      grid: _grid,
                      tile: _tile,
                      camX: _camX,
                      camY: _camY,
                      px: _px,
                      py: _py,
                      facingRight: _facingRight,
                      walkAnim: _walkAnim,
                    ),
                  ),
                );
              },
            ),

            // Üst Bilgi Barı
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      '🌍 Dünya $_worldLevel  •  💎 $_diamondsFound/$_totalDiamonds',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      '⭐ +$_sessionStars',
                      style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.w900, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),

            // Alt Envanter (Hotbar)
            Positioned(
              bottom: 14,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withAlpha(165),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white24, width: 2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _hotbarSlot(0, '⛏️', null),
                      _hotbarSlot(1, '🟫', _invDirt),
                      _hotbarSlot(2, '🪨', _invStone),
                      _hotbarSlot(3, '🪵', _invWood),
                    ],
                  ),
                ),
              ),
            ),

            // Sol / Sağ Yürüme Tuşları
            Positioned(
              bottom: 84,
              left: 16,
              child: Row(
                children: [
                  _holdBtn(
                    Icons.arrow_back_rounded,
                    (down) => _leftHeld = down,
                  ),
                  const SizedBox(width: 12),
                  _holdBtn(
                    Icons.arrow_forward_rounded,
                    (down) => _rightHeld = down,
                  ),
                ],
              ),
            ),

            // Zıplama Tuşu
            Positioned(
              bottom: 84,
              right: 16,
              child: GestureDetector(
                onTapDown: (_) => _jump(),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.black.withAlpha(135),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white54, width: 2.5),
                  ),
                  child: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 34),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _holdBtn(IconData icon, void Function(bool down) onChange) {
    return Listener(
      onPointerDown: (_) => onChange(true),
      onPointerUp: (_) => onChange(false),
      onPointerCancel: (_) => onChange(false),
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: Colors.black.withAlpha(135),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white54, width: 2.5),
        ),
        child: Icon(icon, color: Colors.white, size: 32),
      ),
    );
  }

  Widget _hotbarSlot(int idx, String icon, int? count) {
    final sel = _selectedSlot == idx;
    return GestureDetector(
      onTap: () => setState(() => _selectedSlot = idx),
      child: Container(
        width: 48,
        height: 48,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: sel ? Colors.white30 : Colors.white10,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: sel ? Colors.amber : Colors.white24, width: sel ? 3 : 1.5),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 22)),
            if (count != null)
              Positioned(
                right: 3,
                bottom: 1,
                child: Text(
                  '$count',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MinecraftPainter extends CustomPainter {
  final List<List<_Cell>> grid;
  final double tile, camX, camY, px, py, walkAnim;
  final bool facingRight;

  _MinecraftPainter({
    required this.grid,
    required this.tile,
    required this.camX,
    required this.camY,
    required this.px,
    required this.py,
    required this.facingRight,
    required this.walkAnim,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Gökyüzü
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF38BDF8), Color(0xFFBAE6FD)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), skyPaint);

    // Kare Güneş ve Bulutlar
    canvas.drawRect(const Rect.fromLTWH(40, 60, 48, 48), Paint()..color = const Color(0xFFFDE047));
    final cloudPaint = Paint()..color = Colors.white.withAlpha(210);
    canvas.drawRect(Rect.fromLTWH(160 - (camX * 0.2) % 300, 75, 80, 24), cloudPaint);
    canvas.drawRect(Rect.fromLTWH(340 - (camX * 0.15) % 400, 105, 95, 22), cloudPaint);

    final startCol = max(0, (camX / tile).floor());
    final endCol = min(grid[0].length - 1, ((camX + size.width) / tile).ceil());
    final startRow = max(0, (camY / tile).floor());
    final endRow = min(grid.length - 1, ((camY + size.height) / tile).ceil());

    final borderPaint = Paint()
      ..color = Colors.black.withAlpha(35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (int y = startRow; y <= endRow; y++) {
      for (int x = startCol; x <= endCol; x++) {
        final cell = grid[y][x];
        if (cell.type == _BType.air) continue;

        final r = Rect.fromLTWH(x * tile - camX, y * tile - camY, tile, tile);
        _drawBlock(canvas, r, cell, borderPaint);
      }
    }

    // Piksel Karakter (Steve / Kaşif)
    _drawPlayer(canvas);
  }

  void _drawBlock(Canvas canvas, Rect r, _Cell cell, Paint border) {
    switch (cell.type) {
      case _BType.grass:
        canvas.drawRect(r, Paint()..color = const Color(0xFF8B5A2B));
        canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.32),
            Paint()..color = const Color(0xFF22C55E));
        break;
      case _BType.dirt:
        canvas.drawRect(r, Paint()..color = const Color(0xFF8B5A2B));
        canvas.drawRect(Rect.fromLTWH(r.left + 8, r.top + 10, 6, 6), Paint()..color = const Color(0xFF6B4226));
        canvas.drawRect(Rect.fromLTWH(r.left + 26, r.top + 24, 7, 7), Paint()..color = const Color(0xFF6B4226));
        break;
      case _BType.stone:
        canvas.drawRect(r, Paint()..color = const Color(0xFF64748B));
        canvas.drawRect(Rect.fromLTWH(r.left + 6, r.top + 8, 12, 6), Paint()..color = const Color(0xFF475569));
        canvas.drawRect(Rect.fromLTWH(r.left + 22, r.top + 26, 12, 6), Paint()..color = const Color(0xFF94A3B8));
        break;
      case _BType.wood:
        canvas.drawRect(r, Paint()..color = const Color(0xFF78350F));
        canvas.drawRect(Rect.fromLTWH(r.left + 10, r.top, 6, r.height), Paint()..color = const Color(0xFF92400E));
        break;
      case _BType.leaves:
        canvas.drawRect(r, Paint()..color = const Color(0xFF15803D));
        canvas.drawRect(Rect.fromLTWH(r.left + 6, r.top + 6, 10, 10), Paint()..color = const Color(0xFF22C55E));
        break;
      case _BType.gold:
        canvas.drawRect(r, Paint()..color = const Color(0xFF64748B));
        final gp = Paint()..color = const Color(0xFFFACC15);
        canvas.drawRect(Rect.fromLTWH(r.left + 8, r.top + 8, 9, 9), gp);
        canvas.drawRect(Rect.fromLTWH(r.left + 24, r.top + 22, 10, 9), gp);
        break;
      case _BType.diamond:
        canvas.drawRect(r, Paint()..color = const Color(0xFF475569));
        final dp = Paint()..color = const Color(0xFF22D3EE);
        canvas.drawRect(Rect.fromLTWH(r.left + 7, r.top + 9, 10, 10), dp);
        canvas.drawRect(Rect.fromLTWH(r.left + 24, r.top + 12, 8, 8), dp);
        canvas.drawRect(Rect.fromLTWH(r.left + 16, r.top + 26, 10, 9), dp);
        break;
      case _BType.bedrock:
        canvas.drawRect(r, Paint()..color = const Color(0xFF1E293B));
        canvas.drawRect(Rect.fromLTWH(r.left + 6, r.top + 6, 12, 12), Paint()..color = const Color(0xFF0F172A));
        break;
      case _BType.air:
        break;
    }

    // Hasar çatlağı
    if (cell.hp < cell.maxHp) {
      final crack = Paint()
        ..color = Colors.black87
        ..strokeWidth = 2.2;
      canvas.drawLine(r.topLeft + const Offset(8, 8), r.center, crack);
      canvas.drawLine(r.center, r.bottomRight - const Offset(10, 6), crack);
    }

    canvas.drawRect(r, border);
  }

  void _drawPlayer(Canvas canvas) {
    final sx = px * tile - camX;
    final sy = py * tile - camY;
    final pw = 0.62 * tile;
    final ph = 1.65 * tile;
    final swing = sin(walkAnim) * 4;

    // Bacaklar
    final legPaint = Paint()..color = const Color(0xFF1D4ED8);
    canvas.drawRect(Rect.fromLTWH(sx + 3, sy + ph * 0.62 + swing, pw * 0.4, ph * 0.36), legPaint);
    canvas.drawRect(Rect.fromLTWH(sx + pw * 0.52, sy + ph * 0.62 - swing, pw * 0.4, ph * 0.36), legPaint);

    // Gövde (Turkuaz tişört)
    canvas.drawRect(Rect.fromLTWH(sx + 2, sy + ph * 0.3, pw - 4, ph * 0.35),
        Paint()..color = const Color(0xFF06B6D4));

    // Kafa
    final head = Rect.fromLTWH(sx, sy, pw, ph * 0.32);
    canvas.drawRect(head, Paint()..color = const Color(0xFFFDBA74));
    // Saç
    canvas.drawRect(Rect.fromLTWH(head.left, head.top, head.width, head.height * 0.32),
        Paint()..color = const Color(0xFF78350F));
    // Göz
    final eyeX = facingRight ? head.right - 8 : head.left + 4;
    canvas.drawRect(Rect.fromLTWH(eyeX, head.top + head.height * 0.48, 4, 4),
        Paint()..color = Colors.black);
  }

  @override
  bool shouldRepaint(covariant _MinecraftPainter old) => true;
}
