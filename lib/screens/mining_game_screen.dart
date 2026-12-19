import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../engine/question_engine.dart';
import '../models/bilsem_models.dart';
import 'quiz_screen.dart';

enum _BlockType { grass, dirt, stone, deepStone, gold, diamond }

class _MineBlock {
  _BlockType type;
  int hp;
  bool broken;

  _MineBlock({required this.type, required this.hp, this.broken = false});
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
  static const int _cols = 5;
  static const int _rows = 6;
  final Random _rng = Random();

  int _depth = 1;
  int _sessionStars = 0;
  int _diamondsFound = 0;
  late List<_MineBlock> _blocks;

  @override
  void initState() {
    super.initState();
    _generateMine();
  }

  void _generateMine() {
    _diamondsFound = 0;
    _blocks = List.generate(_cols * _rows, (i) {
      final r = i ~/ _cols;
      if (r == 0) return _MineBlock(type: _BlockType.grass, hp: 1);
      if (r <= 2) return _MineBlock(type: _BlockType.dirt, hp: 1);
      if (r <= 4) return _MineBlock(type: _BlockType.stone, hp: 2);
      return _MineBlock(type: _BlockType.deepStone, hp: 2);
    });

    final candidates = List<int>.generate(_cols * (_rows - 1), (i) => i + _cols);
    candidates.shuffle(_rng);

    for (int i = 0; i < 3; i++) {
      _blocks[candidates[i]] = _MineBlock(type: _BlockType.diamond, hp: 1);
    }
    for (int i = 3; i < 7; i++) {
      _blocks[candidates[i]] = _MineBlock(type: _BlockType.gold, hp: 1);
    }
  }

  bool _isReachable(int idx) {
    if (_blocks[idx].broken) return false;
    final r = idx ~/ _cols;
    final c = idx % _cols;
    if (r == 0) return true;
    if (r > 0 && _blocks[(r - 1) * _cols + c].broken) return true;
    if (r < _rows - 1 && _blocks[(r + 1) * _cols + c].broken) return true;
    if (c > 0 && _blocks[r * _cols + (c - 1)].broken) return true;
    if (c < _cols - 1 && _blocks[r * _cols + (c + 1)].broken) return true;
    return false;
  }

  Future<void> _tapBlock(int idx) async {
    final b = _blocks[idx];
    if (b.broken) return;

    if (!_isReachable(idx)) {
      HapticFeedback.selectionClick();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 900),
          content: Text('⛏️ Önce komşu veya üstteki blokları kaz!'),
        ),
      );
      return;
    }

    if (widget.soundEnabled) SystemSound.play(SystemSoundType.click);
    HapticFeedback.mediumImpact();

    if (b.hp > 1) {
      setState(() => b.hp--);
      return;
    }

    if (b.type == _BlockType.diamond) {
      await _openDiamondQuestion(idx);
      return;
    }

    setState(() {
      b.broken = true;
      if (b.type == _BlockType.gold) {
        _sessionStars += 5;
        widget.onEarnStars(5);
      }
    });

    if (b.type == _BlockType.gold) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 1100),
          content: Text('🪙 Altın Cevheri! +5 ⭐ kazandın!'),
        ),
      );
    }
  }

  Future<void> _openDiamondQuestion(int idx) async {
    final cat = QuestionCategory.values[_rng.nextInt(QuestionCategory.values.length)];
    final qId = _rng.nextInt(QuestionEngine.poolSizePerGroup);
    final q = QuestionEngine.generate(grade: widget.grade, category: cat, questionId: qId);

    bool answeredCorrect = false;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          title: '💎 Elmas Blok Sorusu',
          questions: [q],
          soundEnabled: widget.soundEnabled,
          onAnswered: (qq, ok, chosen, sec) {
            answeredCorrect = ok;
            widget.onAnswered(qq, ok, chosen, sec);
          },
        ),
      ),
    );

    if (!mounted) return;

    setState(() {
      _blocks[idx].broken = true;
      _diamondsFound++;
      if (answeredCorrect) {
        _sessionStars += 20;
        widget.onEarnStars(20);
      }
    });

    if (answeredCorrect) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('💎 Elmas Bloğu Kırıldı! +20 ⭐ Bonus!')),
      );
    }

    if (_diamondsFound >= 3) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text('🏆 Kat $_depth Temizlendi!'),
          content: const Text('Tüm 3 Elmas Soru Bloğunu buldun! Daha derin bir madene inmeye hazır mısın?'),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  _depth++;
                  _generateMine();
                });
              },
              child: Text('Kat ${_depth + 1}\'e İn ⛏️'),
            ),
          ],
        ),
      );
    }
  }

  Color _blockColor(_BlockType t, bool reachable) {
    if (!reachable) return const Color(0xFF334155);
    switch (t) {
      case _BlockType.grass:
        return const Color(0xFF4CAF50);
      case _BlockType.dirt:
        return const Color(0xFF8D6E63);
      case _BlockType.stone:
        return const Color(0xFF78909C);
      case _BlockType.deepStone:
        return const Color(0xFF455A64);
      case _BlockType.gold:
        return const Color(0xFFF59E0B);
      case _BlockType.diamond:
        return const Color(0xFF06B6D4);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E293B),
      appBar: AppBar(
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        title: Text('⛏️ Blok Madeni • Kat $_depth', style: const TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              backgroundColor: const Color(0xFFFEF3C7),
              label: Text('⭐ +$_sessionStars', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFD97706))),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Blokları kaz, 💎 Elmas Soru Bloklarını bul ve soruları çöz!',
                      style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: const Color(0xFF06B6D4), borderRadius: BorderRadius.circular(12)),
                    child: Text('💎 $_diamondsFound / 3', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: GridView.builder(
                itemCount: _blocks.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _cols,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                ),
                itemBuilder: (_, i) {
                  final b = _blocks[i];
                  if (b.broken) {
                    return Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    );
                  }

                  final reach = _isReachable(i);
                  final color = _blockColor(b.type, reach);

                  return GestureDetector(
                    onTap: () => _tapBlock(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: reach ? Colors.white38 : Colors.black26,
                          width: reach ? 2.5 : 1.5,
                        ),
                        boxShadow: reach
                            ? [BoxShadow(color: color.withAlpha(110), blurRadius: 6, offset: const Offset(0, 3))]
                            : [],
                      ),
                      alignment: Alignment.center,
                      child: !reach
                          ? const Icon(Icons.lock_outline_rounded, color: Colors.white24, size: 18)
                          : (b.type == _BlockType.diamond
                              ? const Text('💎', style: TextStyle(fontSize: 26))
                              : b.type == _BlockType.gold
                                  ? const Text('🪙', style: TextStyle(fontSize: 24))
                                  : (b.hp == 1 && (b.type == _BlockType.stone || b.type == _BlockType.deepStone)
                                      ? const Text('💥', style: TextStyle(fontSize: 20))
                                      : const SizedBox())),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
