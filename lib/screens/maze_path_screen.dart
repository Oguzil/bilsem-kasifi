import 'dart:math';
import 'package:flutter/material.dart';

class MazePathScreen extends StatefulWidget {
  final int grade;
  final void Function(int starsEarned) onEarnStars;

  const MazePathScreen({
    super.key,
    required this.grade,
    required this.onEarnStars,
  });

  @override
  State<MazePathScreen> createState() => _MazePathScreenState();
}

class _MazePathScreenState extends State<MazePathScreen> {
  static const int _gridSize = 5;

  int _level = 1;
  int _playerR = 0;
  int _playerC = 0;
  int _steps = 0;
  bool _completed = false;
  late Set<String> _walls;
  late List<Point<int>> _visited;

  @override
  void initState() {
    super.initState();
    _buildLevel();
  }

  String _cellKey(int r, int c) => '$r,$c';

  void _buildLevel() {
    final rng = Random(widget.grade * 131 + _level * 29 + 7);
    final blocked = <String>{};

    // Garanti açık ana rota (merdiven benzeri + sapmalar)
    final safePath = <String>{
      '0,0',
      '0,1',
      '1,1',
      '2,1',
      '2,2',
      '2,3',
      '3,3',
      '4,3',
      '4,4',
    };

    final wallCount = (4 + widget.grade + (_level % 3)).clamp(5, 9);
    int guards = 0;
    while (blocked.length < wallCount && guards < 80) {
      guards++;
      final r = rng.nextInt(_gridSize);
      final c = rng.nextInt(_gridSize);
      final key = _cellKey(r, c);
      if (key == '0,0' || key == '4,4' || safePath.contains(key)) continue;
      blocked.add(key);
    }

    _walls = blocked;
    _playerR = 0;
    _playerC = 0;
    _steps = 0;
    _completed = false;
    _visited = [const Point(0, 0)];
    setState(() {});
  }

  void _move(int dr, int dc) {
    if (_completed) return;
    final nr = _playerR + dr;
    final nc = _playerC + dc;
    if (nr < 0 || nr >= _gridSize || nc < 0 || nc >= _gridSize) return;
    if (_walls.contains(_cellKey(nr, nc))) return;

    setState(() {
      _playerR = nr;
      _playerC = nc;
      _steps++;
      final pt = Point(nr, nc);
      if (!_visited.contains(pt)) _visited.add(pt);

      if (nr == _gridSize - 1 && nc == _gridSize - 1) {
        _completed = true;
        final bonus = _steps <= 10 ? 25 : 15;
        widget.onEarnStars(bonus);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '🗺️ Yol Bulma (Labirent)',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4DC),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFD4A373), width: 2),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Parkur $_level • ${widget.grade}. Sınıf',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                Text(
                  'Adım: $_steps',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF2D6A4F),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF1B4332),
                borderRadius: BorderRadius.circular(22),
              ),
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _gridSize * _gridSize,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _gridSize,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                ),
                itemBuilder: (_, idx) {
                  final r = idx ~/ _gridSize;
                  final c = idx % _gridSize;
                  final isWall = _walls.contains(_cellKey(r, c));
                  final isPlayer = r == _playerR && c == _playerC;
                  final isGoal = r == _gridSize - 1 && c == _gridSize - 1;
                  final isVisited = _visited.contains(Point(r, c));

                  Color bg = const Color(0xFFFBF6EC);
                  if (isWall) bg = const Color(0xFF4A2C0F);
                  else if (isVisited) bg = const Color(0xFFD8F3DC);
                  if (isGoal) bg = const Color(0xFFFEF08A);

                  return Container(
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isPlayer
                            ? const Color(0xFF0284C7)
                            : Colors.black12,
                        width: isPlayer ? 3 : 1,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      isPlayer
                          ? '🧭'
                          : (isGoal ? '💎' : (isWall ? '🪨' : '')),
                      style: const TextStyle(fontSize: 22),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_completed) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF16A34A), width: 2),
              ),
              child: Text(
                '🎉 Hazineye ulaştın! (${_steps <= 10 ? "+25 ⭐" : "+15 ⭐"} eklendi)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF15803D),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2D6A4F),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () {
                _level++;
                _buildLevel();
              },
              child: const Text(
                'Sonraki Parkur →',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ] else ...[
            Column(
              children: [
                IconButton.filledTonal(
                  iconSize: 32,
                  onPressed: () => _move(-1, 0),
                  icon: const Icon(Icons.keyboard_arrow_up_rounded),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      iconSize: 32,
                      onPressed: () => _move(0, -1),
                      icon: const Icon(Icons.keyboard_arrow_left_rounded),
                    ),
                    const SizedBox(width: 14),
                    OutlinedButton(
                      onPressed: _buildLevel,
                      child: const Text('Sıfırla'),
                    ),
                    const SizedBox(width: 14),
                    IconButton.filledTonal(
                      iconSize: 32,
                      onPressed: () => _move(0, 1),
                      icon: const Icon(Icons.keyboard_arrow_right_rounded),
                    ),
                  ],
                ),
                IconButton.filledTonal(
                  iconSize: 32,
                  onPressed: () => _move(1, 0),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
