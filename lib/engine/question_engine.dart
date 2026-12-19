import 'dart:math';
import 'package:flutter/material.dart';
import '../models/bilsem_models.dart';

class QuestionEngine {
  static const int poolSizePerGroup = 1000;

  static const List<Color> _palette = [
    Color(0xFF2D8CFF),
    Color(0xFFFFB703),
    Color(0xFFFF595E),
    Color(0xFF2ECC71),
    Color(0xFF7B61FF),
    Color(0xFFFF9F1C),
    Color(0xFF00B4D8),
  ];

  static int pickNextUnsolvedId(Set<int> solvedIds) {
    for (int i = 0; i < poolSizePerGroup; i++) {
      if (!solvedIds.contains(i)) return i;
    }
    return Random().nextInt(poolSizePerGroup);
  }

  /// Çözülen soru sırasına ve sınıfa göre 1..5 arası dinamik zorluk seviyesi
  static int _calcLevel(int grade, int qId) {
    int base;
    if (qId < 10) {
      base = 1;
    } else if (qId < 25) {
      base = 2;
    } else if (qId < 50) {
      base = 3;
    } else if (qId < 100) {
      base = 4;
    } else {
      base = 5;
    }
    // 2. ve 3. sınıflar bir tık daha zor başlar
    return (base + (grade - 1)).clamp(1, 5);
  }

  static String _levelTag(int level) {
    switch (level) {
      case 1:
        return '⭐ Seviye 1 (Isınma)';
      case 2:
        return '⚡ Seviye 2 (Orta)';
      case 3:
        return '🔥 Seviye 3 (Zor)';
      case 4:
        return '💎 Seviye 4 (BİLSEM Pro)';
      default:
        return '👑 Seviye 5 (Efsane)';
    }
  }

  static BilsemQuestion generate({
    required int grade,
    required QuestionCategory category,
    required int questionId,
  }) {
    final level = _calcLevel(grade, questionId);
    final seed = grade * 1000003 + category.index * 10007 + questionId * 71 + 31;
    final rng = Random(seed);

    switch (category) {
      case QuestionCategory.pattern:
        return _buildPattern(grade, questionId, level, rng);
      case QuestionCategory.matrix:
        return _buildMatrix(grade, questionId, level, rng);
      case QuestionCategory.oddOneOut:
        return _buildOddOneOut(grade, questionId, level, rng);
      case QuestionCategory.numberSeries:
        return _buildNumberSeries(grade, questionId, level, rng);
      case QuestionCategory.cubeCounting:
        return _buildCubeCounting(grade, questionId, level, rng);
      case QuestionCategory.memory:
        return _buildMemory(grade, questionId, level, rng);
    }
  }

  // 1) ŞEKİL ÖRÜNTÜSÜ (Seviye arttıkça eşzamanlı kural sayısı 5'e çıkar)
  static BilsemQuestion _buildPattern(int grade, int qId, int level, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);

    final shapePeriod = level <= 2 ? 2 : (level <= 4 ? 3 : 4);
    final colorPeriod = level == 1 ? 2 : (level <= 3 ? 3 : (qId.isEven ? 4 : 3));
    final rotStep = level == 1 ? 0 : (level == 2 ? 2 : (level == 3 ? 1 : (qId.isEven ? 3 : 5)));
    final startRot = rng.nextInt(8);

    VisualItem itemAt(int i) => VisualItem(
          shape: shapes[i % shapePeriod],
          color: colors[i % colorPeriod],
          rotationSteps: (startRot + i * rotStep) % 8,
          filled: level >= 3 ? (i % (level == 5 ? 3 : 2) == 0) : true,
          count: level >= 4 ? ((i % 4) + 1) : (level == 3 ? ((i % 2) + 1) : 1),
        );

    final items = List.generate(5, itemAt)..add(const VisualItem(isMissing: true));
    final answer = itemAt(5);
    final options = _makeUltraHardOptions(answer, level, rng, shapes, colors);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.pattern,
      prompt: '${_levelTag(level)}\nÖrüntüye göre ? yerine hangisi gelmeli?',
      gridItems: items,
      gridColumns: 6,
      options: options.$1,
      correctIndex: options.$2,
      hint: 'Şekil, renk, dönme açısı, doluluk ve nokta sayısını ayrı ayrı takip et!',
      explanation: 'Şekil her $shapePeriod, renk her$colorPeriod adımda tekrar ediyor; açı ve detaylar düzenli değişiyor.',
    );
  }

  // 2) MATRİS (Seviye 4-5'te 5 değişkenli gerçek BİLSEM matrisi)
  static BilsemQuestion _buildMatrix(int grade, int qId, int level, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);
    final dim = level == 1 ? 2 : 3;
    final startRot = rng.nextInt(8);
    final rotRowStep = level <= 2 ? 0 : (level == 3 ? 2 : 1);
    final rotColStep = level <= 2 ? 2 : (level == 4 ? 2 : 3);

    final grid = <VisualItem>[];
    late VisualItem answer;

    for (int r = 0; r < dim; r++) {
      for (int c = 0; c < dim; c++) {
                final sIdx = (r + c) % dim;
        final cIdx = level >= 4 ? (r * 2 + c) % dim : (r + c * 2) % dim;
        final rot = (startRot + r * rotRowStep + c * rotColStep) % 8;
        final filled = level <= 2 ? true : ((r + c) % 2 == 0);
        final count = level >= 5
            ? ((r * 2 + c) % 4) + 1
            : (level >= 3 ? (c % 3) + 1 : 1);

        final cell = VisualItem(
          shape: shapes[sIdx],
          color: colors[cIdx],
          rotationSteps: rot,
          filled: filled,
          count: count,
        );

        if (r == dim - 1 && c == dim - 1) {
          answer = cell;
          grid.add(const VisualItem(isMissing: true));
        } else {
          grid.add(cell);
        }
      }
    }

    final options = _makeUltraHardOptions(answer, level, rng, shapes, colors);
    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.matrix,
      prompt: '${_levelTag(level)}\nMatristeki kuralları çöz ve ? parçasını bul!',
      gridItems: grid,
      gridColumns: dim,
      options: options.$1,
      correctIndex: options.$2,
      hint: 'Satır ve sütunlarda şekil, renk, dönme ve nokta sayısındaki kaymayı incele.',
      explanation: 'Her satır ve sütunda şekil-renk dengesiyle birlikte dönme ve nokta kuralı işliyor.',
    );
  }

  // 3) FARKLI OLAN
  static BilsemQuestion _buildOddOneOut(int grade, int qId, int level, Random rng) {
    final directional = [ShapeType.arrow, ShapeType.triangle, ShapeType.star, ShapeType.diamond];
    final shape = directional[qId % directional.length];
    final color = _palette[qId % _palette.length];
    final baseFilled = qId.isEven;
    final baseCount = (qId % 3) + 2;
    final rots = [0, 2, 4, 6]..shuffle(rng);
    final correctIdx = rng.nextInt(4);

    final options = List.generate(4, (i) {
      if (i != correctIdx) {
        return VisualItem(
          shape: shape,
          color: color,
          rotationSteps: level == 1 ? rots[0] : rots[i],
          filled: baseFilled,
          count: level <= 2 ? 1 : baseCount,
        );
      }
      if (level == 1) {
        return VisualItem(
          shape: directional[(qId + 1) % directional.length],
          color: color,
          rotationSteps: rots[0],
          filled: baseFilled,
          count: 1,
        );
      } else if (level == 2) {
        return VisualItem(
          shape: shape,
          color: color,
          rotationSteps: rots[i],
          filled: !baseFilled,
          count: 1,
        );
      } else if (level == 3) {
        return VisualItem(
          shape: shape,
          color: color,
          rotationSteps: (rots[i] + 1) % 8,
          filled: baseFilled,
          count: baseCount,
        );
      } else {
        return VisualItem(
          shape: shape,
          color: color,
          rotationSteps: level == 5 ? (rots[i] + 1) % 8 : rots[i],
          filled: baseFilled,
          count: (baseCount % 4) + 1,
        );
      }
    });

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.oddOneOut,
      prompt: '${_levelTag(level)}\nDiğer 3 şeklin kuralını bozan hangisi?',
      gridItems: const [],
      gridColumns: 2,
      options: options,
      correctIndex: correctIdx,
      hint: 'Şekiller 90° döndürülmüş olabilir; nokta sayısına ve 45° eğikliğe dikkat et!',
      explanation: 'Üç şekil aynı kurala uyarken seçilen şekil açı veya iç detay açısından kuralı bozuyor.',
    );
  }
  // 4) SAYI DİZİLERİ
  static BilsemQuestion _buildNumberSeries(int grade, int qId, int level, Random rng) {
    final color = _palette[qId % _palette.length];
    final s = (qId % 11) + 2;
    final seq = <int>[];
    String rule;

    if (level == 1) {
      final step = (qId % 4) + 2;
      for (int i = 0; i < 5; i++) seq.add(s + i * step);
      rule = 'Sayılar her adımda +$step artıyor.';
    } else if (level == 2) {
      int v = s;
      for (int i = 0; i < 6; i++) {
        seq.add(v);
        v += (i + 1);
      }
      rule = 'Artış miktarı her adımda 1 büyüyor (+1, +2, +3, +4, +5).';
    } else if (level == 3) {
      final a = (qId % 4) + 4;
      final b = (qId % 3) + 1;
      int v = s + 6;
      for (int i = 0; i < 6; i++) {
        seq.add(v);
        v += i.isEven ? a : -b;
      }
      rule = 'Kural sırayla +$a ve -$b şeklinde ilerliyor.';
    } else if (level == 4) {
      if (qId.isEven) {
        final d1 = (qId % 4) + 3;
        final d2 = (qId % 3) + 2;
        for (int i = 0; i < 6; i++) {
          seq.add(i.isEven ? s + (i ~/ 2) * d1 : (s + 24) - (i ~/ 2) * d2);
        }
        rule = 'Tek sıradakiler +$d1 artarken, çift sıradakiler -$d2 azalıyor.';
      } else {
        final a = (qId % 4) + 2;
        final b = (qId % 4) + 3;
        seq.addAll([a, b, a + b, a + 2 * b, 2 * a + 3 * b, 3 * a + 5 * b]);
        rule = 'Her sayı kendinden önceki iki sayının toplamı.';
      }
    } else {
      if (qId % 3 == 0) {
        final k = (qId % 3) + 1;
        int v = (qId % 4) + 2;
        for (int i = 0; i < 5; i++) {
          seq.add(v);
          v = v * 2 + (qId.isEven ? k : -k);
        }
        rule = qId.isEven ? 'Her sayı 2 ile çarpılıp +$k ekleniyor.' : 'Her sayı 2 ile çarpılıp -$k çıkarılıyor.';
      } else if (qId % 3 == 1) {
        int v = s;
        for (int i = 0; i < 5; i++) {
          seq.add(v);
          v += (i + 1) * (i + 1);
        }
        rule = 'Farklar sırasıyla 1, 4, 9, 16 (sayıların kareleri) şeklinde artıyor.';
      } else {
        int v = s;
        for (int i = 0; i < 6; i++) {
          seq.add(v);
          v += (i + 1) * 2;
        }
        rule = 'Farklar ikişer artıyor (+2, +4, +6, +8, +10).';
      }
    }

    final answerVal = seq.last;
    final shown = seq.sublist(0, seq.length - 1);
    final grid = shown.map((n) => VisualItem(text: '$n', color: color)).toList()
      ..add(const VisualItem(isMissing: true));

    final wrongSet = <int>{answerVal};
    final deltas = [-2, -1, 1, 2, 3, -3]..shuffle(rng);
    for (final d in deltas) {
      if (wrongSet.length == 4) break;
      if (answerVal + d > 0) wrongSet.add(answerVal + d);
    }
    final optionVals = wrongSet.toList()..shuffle(rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.numberSeries,
      prompt: '${_levelTag(level)}\nSayı dizisindeki kuralı bul! ? kaç olmalı?',
      gridItems: grid,
      gridColumns: grid.length,
      options: optionVals.map((v) => VisualItem(text: '$v', color: color)).toList(),
      correctIndex: optionVals.indexOf(answerVal),
      hint: 'Yan yana farkları ve birer atlayarak oluşan dizileri kontrol et!',
      explanation: rule,
    );
  }

  // 5) 3D KÜP SAYMA
  static BilsemQuestion _buildCubeCounting(int grade, int qId, int level, Random rng) {
    final dim = level <= 2 ? 2 : (level <= 4 ? 3 : 4);
    final maxH = (level + 1).clamp(2, 5);
    final grid = List.generate(dim, (_) => List.filled(dim, 0));

    int total = 0;
    for (int r = 0; r < dim; r++) {
      for (int c = 0; c < dim; c++) {
        final backBonus = (r == 0 || c == 0) && level >= 3 ? 1 : 0;
        final h = (r == 0 && c == 0)
            ? (rng.nextInt(maxH - 1) + 2)
            : rng.nextInt((maxH + backBonus).clamp(2, 5));
        grid[r][c] = h;
        total += h;
      }
    }

    final color = _palette[qId % _palette.length];
    final wrongSet = <int>{total};
    final deltas = [-2, -1, 1, 2]..shuffle(rng);
    for (final d in deltas) {
      if (wrongSet.length == 4) break;
      if (total + d > 1) wrongSet.add(total + d);
    }
    final optionVals = wrongSet.toList()..shuffle(rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.cubeCounting,
      prompt: '${_levelTag(level)}\nGörünmeyen destek küpleriyle toplam kaç küp var?',
      gridItems: [VisualItem(cubeGrid: grid, color: color)],
      gridColumns: 1,
      options: optionVals.map((v) => VisualItem(text: '$v', color: color)).toList(),
      correctIndex: optionVals.indexOf(total),
      hint: 'En arkadaki yüksek kulelerin altında gizlenen küpleri sütun sütun say!',
      explanation: 'Tüm katlar ve gizli destek küpleri sayıldığında toplam $total küp vardır.',
    );
  }

  // 6) GÖRSEL HAFIZA
  static BilsemQuestion _buildMemory(int grade, int qId, int level, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);
    final itemCount = (level + 1).clamp(2, 6);

    final items = List.generate(
      itemCount,
      (i) => VisualItem(
        shape: shapes[i % shapes.length],
        color: colors[i % colors.length],
        rotationSteps: level >= 3 ? (i * 2) % 8 : 0,
        filled: level >= 4 ? i.isEven : true,
        count: level == 5 ? ((i % 3) + 1) : 1,
      ),
    );

    final targetIndex = rng.nextInt(itemCount);
    final answer = items[targetIndex];
    final options = _makeUltraHardOptions(answer, level, rng, shapes, colors);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.memory,
      prompt: '${_levelTag(level)}\nHafızana al! ${targetIndex + 1}. sıradaki şekil hangisiydi?',
      gridItems: items,
      gridColumns: itemCount,
      options: options.$1,
      correctIndex: options.$2,
      hint: 'Şekilleri renk, yön ve sırasıyla birlikte aklında kodla!',
      explanation: 'Gösterilen dizide ${targetIndex + 1}. sıradaki şekil doğru cevaptı.',
      isMemoryType: true,
    );
  }

  static (List<VisualItem>, int) _makeUltraHardOptions(
    VisualItem answer,
    int level,
    Random rng,
    List<ShapeType> shapes,
    List<Color> colors,
  ) {
    final map = <String, VisualItem>{answer.signature: answer};

    final nearMisses = [
      VisualItem(
        shape: answer.shape,
        color: answer.color,
        rotationSteps: (answer.rotationSteps + (level >= 4 ? 1 : 2)) % 8,
        filled: answer.filled,
        count: answer.count,
      ),
      VisualItem(
        shape: answer.shape,
        color: answer.color,
        rotationSteps: answer.rotationSteps,
        filled: !answer.filled,
        count: answer.count,
      ),
      VisualItem(
        shape: answer.shape,
        color: answer.color,
        rotationSteps: answer.rotationSteps,
        filled: answer.filled,
        count: (answer.count % 4) + 1,
      ),
      VisualItem(
        shape: answer.shape,
        color: colors.firstWhere((c) => c != answer.color, orElse: () => _palette[0]),
        rotationSteps: answer.rotationSteps,
        filled: answer.filled,
        count: answer.count,
      ),
      VisualItem(
        shape: shapes.firstWhere((s) => s != answer.shape, orElse: () => ShapeType.star),
        color: answer.color,
        rotationSteps: answer.rotationSteps,
        filled: answer.filled,
        count: answer.count,
      ),
    ];

    if (level <= 2) nearMisses.shuffle(rng);

    for (final m in nearMisses) {
      if (map.length == 4) break;
      map[m.signature] = m;
    }

    final list = map.values.toList()..shuffle(rng);
    return (list, list.indexWhere((e) => e.signature == answer.signature));
  }
}
