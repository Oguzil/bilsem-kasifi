import 'dart:math';
import 'package:flutter/material.dart';
import '../engine/question_engine.dart';
import '../models/bilsem_models.dart';
import '../widgets/shape_painter.dart';

class SolutionScreen extends StatelessWidget {
  final BilsemQuestion question;
  final int? chosenIndex;

  const SolutionScreen({
    super.key,
    required this.question,
    this.chosenIndex,
  });

  @override
  Widget build(BuildContext context) {
    final letters = ['A', 'B', 'C', 'D'];
    final maxW = MediaQuery.of(context).size.width;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Adım Adım Çözüm',
            style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Başlık ve Seviye
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset('icon.png', width: 44, height: 44, fit: BoxFit.cover),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(question.category.title,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w900)),
                    Text(QuestionEngine.levelTag(question.level),
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.black54)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Soru Kartı
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Text(question.prompt,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
                if (question.gridItems.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildVisual(maxW),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Senin Cevabın vs Doğru Cevap
          Row(
            children: [
              if (chosenIndex != null && chosenIndex != question.correctIndex)
                Expanded(
                  child: _answerCard(
                    title: 'Senin Cevabın (${letters[chosenIndex!]})',
                    item: question.options[chosenIndex!],
                    borderColor: const Color(0xFFFF595E),
                    bgColor: const Color(0xFFFFEBEE),
                  ),
                ),
              if (chosenIndex != null && chosenIndex != question.correctIndex)
                const SizedBox(width: 12),
              Expanded(
                child: _answerCard(
                  title: 'Doğru Cevap (${letters[question.correctIndex]})',
                  item: question.options[question.correctIndex],
                  borderColor: const Color(0xFF2ECC71),
                  bgColor: const Color(0xFFE8F8F0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Adım Adım Anlatım
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('💡 Nasıl Çözülür?',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                ...question.solutionSteps.map(
                  (step) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_rounded,
                            size: 18, color: Color(0xFF2EC4B6)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(step,
                              style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.35,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2EC4B6),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text('Anladım, Devam Et',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisual(double maxW) {
    if (question.isMatrixGrid) {
      final boxSize = min(maxW - 72, 240.0);
      final cellSize = (boxSize / question.gridColumns) - 10;
      return SizedBox(
        width: boxSize,
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: question.gridItems.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: question.gridColumns,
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
            child: VisualItemWidget(item: question.gridItems[i], size: cellSize),
          ),
        ),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: question.gridItems
          .map((item) => VisualItemWidget(
                item: item,
                size: item.cubeGrid != null ? 130 : 50,
              ))
          .toList(),
    );
  }

  Widget _answerCard({
    required String title,
    required VisualItem item,
    required Color borderColor,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 2),
      ),
      child: Column(
        children: [
          Text(title,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          VisualItemWidget(item: item, size: 58),
        ],
      ),
    );
  }
}
