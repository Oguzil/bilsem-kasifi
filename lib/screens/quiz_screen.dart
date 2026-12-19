import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../engine/question_engine.dart';
import '../models/bilsem_models.dart';
import '../widgets/shape_painter.dart';
import 'solution_screen.dart';

class QuizScreen extends StatefulWidget {
  final String title;
  final List<BilsemQuestion> questions;
  final bool isExamMode;
  final bool soundEnabled;
  final void Function(
    BilsemQuestion q,
    bool isCorrect,
    int chosenIndex,
    int elapsedSeconds,
  ) onAnswered;

  const QuizScreen({
    super.key,
    required this.title,
    required this.questions,
    this.isExamMode = false,
    this.soundEnabled = true,
    required this.onAnswered,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  int _correct = 0;
  int? _selected;
  int _seconds = 0;
  int _questionStartSec = 0;
  late int _remainingSec;
  bool _hideMemory = false;
  Timer? _clockTimer;
  Timer? _memoryTimer;
  late AnimationController _confettiCtrl;
  final List<(BilsemQuestion, int)> _wrongList = [];

  @override
  void initState() {
    super.initState();
    _remainingSec = widget.questions.length * 45;
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _seconds++;
        if (widget.isExamMode && _remainingSec > 0) {
          _remainingSec--;
          if (_remainingSec == 0) _showResultDialog();
        }
      });
    });
    _prepareMemory();
  }

  void _prepareMemory() {
    _memoryTimer?.cancel();
    if (widget.questions[_index].isMemoryType) {
      _hideMemory = false;
      _memoryTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _hideMemory = true);
      });
    } else {
      _hideMemory = false;
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _memoryTimer?.cancel();
    _confettiCtrl.dispose();
    super.dispose();
  }

  String _fmt(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final r = (s % 60).toString().padLeft(2, '0');
    return '$m:$r';
  }

  void _pick(int i) {
    if (_selected != null) return;
    final q = widget.questions[_index];
    final ok = i == q.correctIndex;
    final spent = (_seconds - _questionStartSec).clamp(1, 300);

    if (ok) {
      _correct++;
    } else {
      _wrongList.add((q, i));
    }
    widget.onAnswered(q, ok, i, spent);

    if (widget.isExamMode) {
      if (widget.soundEnabled) SystemSound.play(SystemSoundType.click);
      _next();
      return;
    }

    if (ok) {
      _confettiCtrl.forward(from: 0);
      if (widget.soundEnabled) SystemSound.play(SystemSoundType.click);
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.heavyImpact();
    }
    setState(() => _selected = i);
  }

  void _next() {
    if (_index + 1 >= widget.questions.length) {
      _showResultDialog();
      return;
    }
    setState(() {
      _index++;
      _selected = null;
      _questionStartSec = _seconds;
    });
    _prepareMemory();
  }

  void _showResultDialog() {
    _clockTimer?.cancel();
    final total = widget.questions.length;
    final pct = ((_correct / total) * 100).round();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset('icon.png', width: 42, height: 42),
            ),
            const SizedBox(width: 10),
            Text(widget.isExamMode ? 'Sınav Karnesi' : 'Harikasın!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Doğru: $_correct / $total (%$pct)',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            Text('Yanlış: ${_wrongList.length}  •  Süre: ${_fmt(_seconds)}'),
            Text('Kazanılan Yıldız: +${_correct * 10} ⭐',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: Color(0xFFD97706))),
            if (_wrongList.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Yanlış Soruların Çözümünü İncele:',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List.generate(
                  _wrongList.length,
                  (idx) => ActionChip(
                    label: Text('Soru ${idx + 1} Çözümü'),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SolutionScreen(
                            question: _wrongList[idx].$1,
                            chosenIndex: _wrongList[idx].$2,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Ana Sayfaya Dön'),
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final q = widget.questions[_index];
    final letters = ['A', 'B', 'C', 'D'];
    final maxW = MediaQuery.of(context).size.width;
    final isWrongSelected = _selected != null && _selected != q.correctIndex;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        backgroundColor: Colors.transparent,
        actions: [
          if (!widget.isExamMode)
            IconButton(
              icon: const Icon(Icons.lightbulb_rounded, color: Color(0xFFFFB703)),
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('💡 İpucu: ${q.hint}')),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              label: Text(
                widget.isExamMode ? '⏳ ${_fmt(_remainingSec)}' : '⏱ ${_fmt(_seconds)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(QuestionEngine.levelTag(q.level),
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800)),
                    Text('${_index + 1} / ${widget.questions.length}',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: (_index + 1) / widget.questions.length,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 12),
                // Soru Alanı
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    children: [
                      Text(q.prompt,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w900)),
                      if (q.gridItems.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        if (_hideMemory)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Text('🙈 Şekiller gizlendi! Doğru şıkkı seç.',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                          )
                        else
                          _buildQuestionVisual(q, maxW),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Şıklar
                Expanded(
                  child: GridView.builder(
                    itemCount: q.options.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: maxW > 600 ? 2.1 : 1.35,
                    ),
                    itemBuilder: (_, i) {
                      final isRight = i == q.correctIndex;
                      final isSel = _selected == i;
                      Color border = const Color(0xFFE5E7EB);
                      Color bg = Colors.white;
                      if (_selected != null && !widget.isExamMode) {
                        if (isRight) {
                          border = const Color(0xFF2ECC71);
                          bg = const Color(0xFFE8F8F0);
                        } else if (isSel) {
                          border = const Color(0xFFFF595E);
                          bg = const Color(0xFFFFEBEE);
                        }
                      }
                      return GestureDetector(
                        onTap: () => _pick(i),
                        child: Container(
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: border, width: 2.4),
                          ),
                          child: Stack(
                            children: [
                              Positioned(
                                top: 8,
                                left: 10,
                                child: Text(letters[i],
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w900)),
                              ),
                              Center(
                                  child: VisualItemWidget(
                                      item: q.options[i], size: 60)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // Alt Aksiyon Çubuğu
                if (_selected != null && !widget.isExamMode)
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset('icon.png', width: 46, height: 46),
                      ),
                      const SizedBox(width: 8),
                      if (isWrongSelected)
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                    color: Color(0xFF2D8CFF), width: 2),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                              ),
                              icon: const Icon(Icons.menu_book_rounded),
                              label: const Text('Çözümü Gör',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w900)),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => SolutionScreen(
                                      question: q,
                                      chosenIndex: _selected,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      if (isWrongSelected) const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFF785A),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16)),
                            ),
                            onPressed: _next,
                            child: Text(
                              _index + 1 >= widget.questions.length
                                  ? 'Sonucu Gör'
                                  : 'Sonraki →',
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          ConfettiBurst(animation: _confettiCtrl),
        ],
      ),
    );
  }

  Widget _buildQuestionVisual(BilsemQuestion q, double maxW) {
    if (q.isMatrixGrid) {
      final boxSize = min(maxW - 64, q.gridColumns >= 5 ? 270.0 : 230.0);
      final cellSize = (boxSize / q.gridColumns) - 10;
      return SizedBox(
        width: boxSize,
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: q.gridItems.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: q.gridColumns,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
          ),
          itemBuilder: (_, i) => Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            alignment: Alignment.center,
            child: VisualItemWidget(item: q.gridItems[i], size: cellSize),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: q.gridItems
          .map((item) => VisualItemWidget(
                item: item,
                size: item.cubeGrid != null
                    ? 135
                    : (q.category == QuestionCategory.cipher
                        ? 86
                        : (q.gridColumns >= 5 ? 48 : 60)),
              ))
          .toList(),
    );
  }
}
