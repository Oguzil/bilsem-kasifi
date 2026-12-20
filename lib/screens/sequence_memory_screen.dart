import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

class SequenceMemoryScreen extends StatefulWidget {
  final int grade;
  final void Function(int starsEarned) onEarnStars;

  const SequenceMemoryScreen({
    super.key,
    required this.grade,
    required this.onEarnStars,
  });

  @override
  State<SequenceMemoryScreen> createState() => _SequenceMemoryScreenState();
}

class _SequenceMemoryScreenState extends State<SequenceMemoryScreen> {
  static const List<String> _tokens = [
    '🦊',
    '🧭',
    '🗺️',
    '⭐',
    '💎',
    '🪨',
    '🌿',
    '🔦',
  ];

  static const List<List<String>> _eventSets = [
    [
      '1. Tohum toprağa ekilir',
      '2. Yağmur yağar ve sular',
      '3. Filiz yeşerir',
      '4. Çiçek açar',
    ],
    [
      '1. Harita açılır',
      '2. Pusula ile yön bulunur',
      '3. Patikadan yürünür',
      '4. Hazine sandığı bulunur',
    ],
    [
      '1. Bulutlar toplanır',
      '2. Şimşek çakar',
      '3. Gökkuşağı çıkar',
      '4. Güneş parlar',
    ],
  ];

  int _mode = 0; // 0: Sıra Hafıza, 1: Olay Sıralama
  int _round = 1;
  bool _memorizing = true;
  int _secondsLeft = 4;
  Timer? _timer;

  List<String> _targetOrder = [];
  List<String> _pool = [];
  List<String> _pickedOrder = [];
  String _statusText = 'Sırayı aklında tut!';

  @override
  void initState() {
    super.initState();
    _setupRound();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _setupRound() {
    _timer?.cancel();
    final rng = Random(widget.grade * 97 + _mode * 31 + _round * 13);

    if (_mode == 0) {
      final len = (widget.grade + 2).clamp(3, 5);
      final base = List<String>.from(_tokens)..shuffle(rng);
      _targetOrder = base.take(len).toList();
      _pool = List<String>.from(_targetOrder)..shuffle(rng);
      _pickedOrder = [];
      _memorizing = true;
      _secondsLeft = 4;
      _statusText = 'Sırayı aklında tut!';

      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() {
          if (_secondsLeft > 1) {
            _secondsLeft--;
          } else {
            _memorizing = false;
            _statusText = 'Şimdi soldan sağa aynı sırayla dokun!';
            t.cancel();
          }
        });
      });
    } else {
      final set = List<String>.from(_eventSets[rng.nextInt(_eventSets.length)]);
      _targetOrder = set;
      _pool = List<String>.from(set)..shuffle(rng);
      _pickedOrder = [];
      _memorizing = false;
      _statusText = 'Olayları oluş sırasına göre seç!';
    }
    setState(() {});
  }

  void _onPick(String value) {
    if (_memorizing || _pickedOrder.contains(value)) return;
    setState(() {
      _pickedOrder.add(value);
    });

    if (_pickedOrder.length == _targetOrder.length) {
      final ok = List.generate(
        _targetOrder.length,
        (i) => _pickedOrder[i] == _targetOrder[i],
      ).every((e) => e);

      if (ok) {
        final reward = _mode == 0 ? 15 : 20;
        widget.onEarnStars(reward);
        setState(() => _statusText = 'Harika! Doğru sıraladın (+$reward ⭐)');
      } else {
        setState(() => _statusText = 'Bir adım farklıydı, tekrar deneyelim!');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final completed = _pickedOrder.length == _targetOrder.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '🧠 Sıra Hafıza & Olay Sıralama',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Sıra Hafıza')),
              ButtonSegment(value: 1, label: Text('Olay Sıralama')),
            ],
            selected: {_mode},
            onSelectionChanged: (s) {
              _mode = s.first;
              _round = 1;
              _setupRound();
            },
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFD4A373), width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tur $_round • ${widget.grade}. Sınıf',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    if (_mode == 0 && _memorizing)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '⏱️ $_secondsLeft sn',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _statusText,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2D6A4F),
                  ),
                ),
                const SizedBox(height: 14),
                if (_mode == 0 && _memorizing)
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: List.generate(_targetOrder.length, (i) {
                      return Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4DC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: const Color(0xFFF59E0B), width: 2),
                        ),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(_targetOrder[i],
                                style: const TextStyle(fontSize: 24)),
                            Text('${i + 1}',
                                style: const TextStyle(
                                    fontSize: 10, fontWeight: FontWeight.w900)),
                          ],
                        ),
                      );
                    }),
                  )
                else
                  Column(
                    children: List.generate(_targetOrder.length, (i) {
                      final val =
                          i < _pickedOrder.length ? _pickedOrder[i] : null;
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: val == null
                              ? const Color(0xFFF1F5F9)
                              : const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: val == null
                                ? Colors.black26
                                : const Color(0xFF16A34A),
                          ),
                        ),
                        child: Text(
                          '${i + 1}.${val ?? "?"}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      );
                    }),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!_memorizing) ...[
            const Text(
              'Seçenekler',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            ..._pool.map((item) {
              final used = _pickedOrder.contains(item);
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 14),
                    backgroundColor:
                        used ? Colors.grey.shade200 : Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: used ? null : () => _onPick(item),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      item,
                      style: TextStyle(
                        fontSize: _mode == 0 ? 22 : 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    setState(() => _pickedOrder.clear());
                  },
                  child: const Text('Temizle'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2D6A4F),
                  ),
                  onPressed: () {
                    if (completed) _round++;
                    _setupRound();
                  },
                  child: Text(completed ? 'Yeni Tur →' : 'Yeniden Başlat'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
