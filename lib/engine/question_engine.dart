import 'dart:math';
import 'package:flutter/material.dart';
import '../models/bilsem_models.dart';

class QuestionEngine {
  static const int poolSizePerGroup = 1000;

  static const List<Color> _palette = [
    Color(0xFF2D8CFF), // Parlak Mavi
    Color(0xFFFFB703), // Güneş Sarısı
    Color(0xFFFF595E), // Mercan Kırmızı
    Color(0xFF2ECC71), // Nane Yeşili
    Color(0xFF7B61FF), // Mor
    Color(0xFFFF9F1C), // Turuncu
    Color(0xFF00B4D8), // Turkuaz
  ];

  static int pickNextUnsolvedId(Set<int> solvedIds) {
    for (int i = 0; i < poolSizePerGroup; i++) {
      if (!solvedIds.contains(i)) return i;
    }
    return Random().nextInt(poolSizePerGroup);
  }

  static BilsemQuestion generate({
    required int grade,
    required QuestionCategory category,
    required int questionId,
  }) {
    final seed = grade * 1000003 + category.index * 10007 + questionId * 37 + 19;
    final rng = Random(seed);

    switch (category) {
      case QuestionCategory.pattern:
        return _buildPattern(grade, questionId, rng);
      case QuestionCategory.matrix:
        return _buildMatrix(grade, questionId, rng);
      case QuestionCategory.oddOneOut:
        return _buildOddOneOut(grade, questionId, rng);
      case QuestionCategory.numberSeries:
        return _buildNumberSeries(grade, questionId, rng);
      case QuestionCategory.cubeCounting:
        return _buildCubeCounting(grade, questionId, rng);
      case QuestionCategory.memory:
        return _buildMemory(grade, questionId, rng);
    }
  }

  // 1) ŞEKİL ÖRÜNTÜSÜ
  static BilsemQuestion _buildPattern(int grade, int qId, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);
    final period = grade == 1 ? 2 : (grade == 2 ? (qId.isEven ? 2 : 3) : 3);
    final rotateStep = grade == 1 ? 0 : (grade == 2 ? (qId % 2) : ((qId % 3) + 1));

    final items = <VisualItem>[];
    for (int i = 0; i < 5; i++) {
      final idx = i % period;
      items.add(VisualItem(
        shape: shapes[idx],
        color: colors[grade == 1 ? idx : (i % (period + 1))],
        rotationSteps: (i * rotateStep) % 8,
        filled: grade == 3 ? i.isEven : true,
        count: grade == 3 ? ((i % 3) + 1) : 1,
      ));
    }

    final answer = VisualItem(
      shape: shapes[5 % period],
      color: colors[grade == 1 ? (5 % period) : (5 % (period + 1))],
      rotationSteps: (5 * rotateStep) % 8,
      filled: grade == 3 ? false : true,
      count: grade == 3 ? ((5 % 3) + 1) : 1,
    );

    items.add(const VisualItem(isMissing: true));
    final options = _makeVisualOptions(answer, rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.pattern,
      prompt: 'Örüntüye göre ? yerine hangi şekil gelmelidir?',
      gridItems: items,
      gridColumns: 6,
      options: options.$1,
      correctIndex: options.$2,
      hint: 'İlk $period şeklin nasıl tekrar ettiğine dikkat et!',
      explanation: 'Şekiller ve renkler her $period adımda bir düzenli tekrar ediyor.',
    );
  }

  // 2) MATRİS
  static BilsemQuestion _buildMatrix(int grade, int qId, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);
    final dim = grade == 1 ? 2 : 3;

    final grid = <VisualItem>[];
    late VisualItem answer;

    for (int r = 0; r < dim; r++) {
      for (int c = 0; c < dim; c++) {
        final shapeIdx = (r + c) % dim;
        final colorIdx = grade == 1 ? r : (r + c * 2) % dim;
        final cell = VisualItem(
          shape: shapes[shapeIdx],
          color: colors[colorIdx],
          rotationSteps: grade == 3 ? ((r * 2 + c * 2) % 8) : 0,
          filled: grade == 3 ? ((r + c).isEven) : true,
          count: grade == 3 ? ((c % 3) + 1) : 1,
        );

        if (r == dim - 1 && c == dim - 1) {
          answer = cell;
          grid.add(const VisualItem(isMissing: true));
        } else {
          grid.add(cell);
        }
      }
    }

    final options = _makeVisualOptions(answer, rng);
    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.matrix,
      prompt: 'Tablodaki eksik şekli bul!',
      gridItems: grid,
      gridColumns: dim,
      options: options.$1,
      correctIndex: options.$2,
      hint: 'Her satırda ve sütunda hangi şeklin eksik olduğuna bak.',
      explanation: 'Tabloda her satır ve sütunda şekil-renk kuralı dengeli dağılıyor.',
    );
  }

  // 3) FARKLI OLAN
  static BilsemQuestion _buildOddOneOut(int grade, int qId, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);

    final common = VisualItem(
      shape: shapes[0],
      color: colors[0],
      rotationSteps: (qId % 4) * 2,
      filled: qId.isEven,
      count: grade == 1 ? 1 : ((qId % 3) + 1),
    );

    final odd = grade == 1
        ? VisualItem(shape: shapes[1], color: colors[1], filled: common.filled)
        : grade == 2
            ? VisualItem(
                shape: shapes[0],
                color: colors[0],
                rotationSteps: (common.rotationSteps + 2) % 8,
                filled: !common.filled,
                count: common.count,
              )
            : VisualItem(
                shape: shapes[0],
                color: colors[0],
                rotationSteps: (common.rotationSteps + 1) % 8,
                filled: common.filled,
                count: (common.count % 4) + 1,
              );

    final correctIndex = rng.nextInt(4);
    final options = List<VisualItem>.generate(
      4,
      (i) => i == correctIndex ? odd : common,
    );

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.oddOneOut,
      prompt: 'Diğer 3 şekilden farklı olan hangisi?',
      gridItems: const [],
      gridColumns: 2,
      options: options,
      correctIndex: correctIndex,
      hint: 'Şekillerin yönünü, rengini ve içindeki noktaları karşılaştır.',
      explanation: 'Üç şekil birebir aynıyken seçilen şekil diğerlerinden farklı.',
    );
  }

  // 4) SAYI DİZİLERİ
  static BilsemQuestion _buildNumberSeries(int grade, int qId, Random rng) {
    final color = _palette[qId % _palette.length];
    final start = (qId % 14) + 1;
    final seq = <int>[];
    String ruleText;

    if (grade == 1) {
      final step = (qId % 4) + 1;
      for (int i = 0; i < 5; i++) seq.add(start + i * step);
      ruleText = 'Sayılar her adımda $step artıyor.';
    } else if (grade == 2) {
      if (qId.isEven) {
        final step = (qId % 5) + 3;
        for (int i = 0; i < 5; i++) seq.add(start + i * step);
        ruleText = 'Her adımda +$step ekleniyor.';
      } else {
        int val = start;
        for (int i = 0; i < 5; i++) {
          seq.add(val);
          val += (i + 1);
        }
        ruleText = 'Artış miktarı her adımda 1 büyüyor (+1, +2, +3, +4).';
      }
    } else {
      final a = (qId % 5) + 4;
      final b = (qId % 3) + 1;
      int val = start + 10;
      for (int i = 0; i < 5; i++) {
        seq.add(val);
        val += i.isEven ? a : -b;
      }
      ruleText = 'Kural sırayla +$a ve -$b şeklinde ilerliyor.';
    }

    final answerVal = seq.last;
    final grid = seq
        .sublist(0, 4)
        .map((n) => VisualItem(text: '$n', color: color))
        .toList()
      ..add(const VisualItem(isMissing: true));

    final wrongSet = <int>{answerVal};
    final deltas = [-3, -2, -1, 1, 2, 3, 4]..shuffle(rng);
    for (final d in deltas) {
      if (wrongSet.length == 4) break;
      if (answerVal + d > 0) wrongSet.add(answerVal + d);
    }

    final optionVals = wrongSet.toList()..shuffle(rng);
    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.numberSeries,
      prompt: 'Kuralı keşfet! ? yerine hangi sayı gelmeli?',
      gridItems: grid,
      gridColumns: 5,
      options: optionVals.map((v) => VisualItem(text: '$v', color: color)).toList(),
      correctIndex: optionVals.indexOf(answerVal),
      hint: 'Komşu iki sayı arasındaki farka bak.',
      explanation: ruleText,
    );
  }

  // 5) KÜP SAYMA (3D İZOMETRİK)
  static BilsemQuestion _buildCubeCounting(int grade, int qId, Random rng) {
    final dim = grade == 1 ? 2 : 3;
    final maxH = grade == 1 ? 2 : (grade == 2 ? 3 : 4);
    final grid = List.generate(dim, (_) => List.filled(dim, 0));

    int total = 0;
    for (int r = 0; r < dim; r++) {
      for (int c = 0; c < dim; c++) {
        final h = (r == 0 && c == 0)
            ? rng.nextInt(maxH) + 1
            : rng.nextInt(maxH + 1);
        grid[r][c] = h;
        total += h;
      }
    }
    if (total < 3) {
      grid[0][0] = 2;
      grid[0][1] = 1;
      total = grid.expand((e) => e).reduce((a, b) => a + b);
    }

    final color = _palette[qId % _palette.length];
    final wrongSet = <int>{total};
    final deltas = [-2, -1, 1, 2, 3]..shuffle(rng);
    for (final d in deltas) {
      if (wrongSet.length == 4) break;
      if (total + d > 1) wrongSet.add(total + d);
    }
    final optionVals = wrongSet.toList()..shuffle(rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.cubeCounting,
      prompt: 'Bu yapıda toplam kaç tane küp vardır?',
      gridItems: [VisualItem(cubeGrid: grid, color: color)],
      gridColumns: 1,
      options: optionVals.map((v) => VisualItem(text: '$v', color: color)).toList(),
      correctIndex: optionVals.indexOf(total),
      hint: 'Önce en alttaki gizli küpleri, sonra üst üste duran kuleleri say!',
      explanation: 'Altta görünmeyen destek küpleriyle birlikte toplam $total küp var.',
    );
  }

  // 6) GÖRSEL HAFIZA
  static BilsemQuestion _buildMemory(int grade, int qId, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);
    final itemCount = grade == 1 ? 2 : (grade == 2 ? 3 : 4);

    final items = List.generate(
      itemCount,
      (i) => VisualItem(
        shape: shapes[i],
        color: colors[i],
        rotationSteps: grade == 3 ? (i * 2) : 0,
        count: grade == 3 ? (i + 1) : 1,
      ),
    );

    final targetIndex = rng.nextInt(itemCount);
    final options = _makeVisualOptions(items[targetIndex], rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.memory,
      prompt: 'İyi bak! ${targetIndex + 1}. sıradaki şekil hangisiydi?',
      gridItems: items,
      gridColumns: itemCount,
      options: options.$1,
      correctIndex: options.$2,
      hint: 'Şekilleri soldan sağa sırayla aklında tut.',
      explanation: '${targetIndex + 1}. sıradaki şekil doğru cevaptı.',
      isMemoryType: true,
    );
  }

  static (List<VisualItem>, int) _makeVisualOptions(VisualItem answer, Random rng) {
    final map = <String, VisualItem>{answer.signature: answer};
    int guard = 0;
    while (map.length < 4 && guard < 100) {
      guard++;
      final c = VisualItem(
        shape: ShapeType.values[rng.nextInt(ShapeType.values.length)],
        color: _palette[rng.nextInt(_palette.length)],
        rotationSteps: rng.nextInt(8),
        filled: rng.nextBool(),
        count: rng.nextInt(3) + 1,
      );
      map[c.signature] = c;
    }
    final list = map.values.toList()..shuffle(rng);
    return (list, list.indexWhere((e) => e.signature == answer.signature));
  }
}
a
