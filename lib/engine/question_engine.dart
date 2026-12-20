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

  static int pickUnsolvedForSlot({
    required Set<int> solvedIds,
    required int slotIndex,
    required int totalCount,
    Set<int>? excludeIds,
    int? categoryAccuracy,
    int categoryTotalAnswered = 0,
  }) {
    final easyCount = (totalCount * 0.40).round();
    final medCount = (totalCount * 0.40).round();

    int start, end;
    if (slotIndex < easyCount) {
      start = 0;
      end = 400;
    } else if (slotIndex < easyCount + medCount) {
      start = 400;
      end = 800;
    } else {
      start = 800;
      end = poolSizePerGroup;
    }

    // Kategori bazlı adaptif kaydırma (en az 5 cevap sonrası devreye girer)
    if (categoryAccuracy != null && categoryTotalAnswered >= 5) {
      if (categoryAccuracy < 55) {
        final lowBand = slotIndex < (totalCount * 0.70).round();
        start = lowBand ? 0 : 400;
        end = lowBand ? 400 : 800;
      } else if (categoryAccuracy >= 85) {
        final midBand = slotIndex < (totalCount * 0.30).round();
        start = midBand ? 400 : 800;
        end = midBand ? 800 : poolSizePerGroup;
      }
    }

    for (int i = start; i < end; i++) {
      if (!solvedIds.contains(i) && !(excludeIds?.contains(i) ?? false)) {
        return i;
      }
    }

    for (int i = 0; i < poolSizePerGroup; i++) {
      if (!solvedIds.contains(i) && !(excludeIds?.contains(i) ?? false)) {
        return i;
      }
    }

    return Random().nextInt(poolSizePerGroup);
  }

  static int _calcLevel(int grade, int qId) {
    if (qId < 200) return 1;
    if (qId < 400) return 2;
    if (qId < 800) return 3;
    if (qId < 900) return 4;
    return 5;
  }

  static String levelTag(int level) {
    switch (level) {
      case 1:
        return '⭐ Seviye 1 (Isınma)';
      case 2:
        return '⚡ Seviye 2 (Kolay-Orta)';
      case 3:
        return '🔥 Seviye 3 (Orta)';
      case 4:
        return '💎 Seviye 4 (Zor)';
      default:
        return '👑 Seviye 5 (BİLSEM Pro)';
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
      case QuestionCategory.topView:
        return _buildTopView(grade, questionId, level, rng);
      case QuestionCategory.balanceScale:
        return _buildBalanceScale(grade, questionId, level, rng);
      case QuestionCategory.analogy:
        return _buildAnalogy(grade, questionId, level, rng);
      case QuestionCategory.rotation:
        return _buildRotation(grade, questionId, level, rng);
      case QuestionCategory.shadow:
        return _buildShadow(grade, questionId, level, rng);
      case QuestionCategory.domino:
        return _buildDomino(grade, questionId, level, rng);
      case QuestionCategory.memory:
        return _buildMemory(grade, questionId, level, rng);
      case QuestionCategory.cipher:
        return _buildCipher(grade, questionId, level, rng);
      case QuestionCategory.symmetry:
        return _buildSymmetry(grade, questionId, level, rng);
      case QuestionCategory.wholePart:
        return _buildWholePart(grade, questionId, level, rng);
    }
  }

  // 1) ŞEKİL ÖRÜNTÜSÜ
  static BilsemQuestion _buildPattern(int grade, int qId, int level, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);
    final sPer = level <= 2 ? 2 : 3;
    final cPer = level == 1 ? 2 : 3;
    final rotStep = level == 1 ? 0 : 2;
    final startRot = rng.nextInt(4) * 2;
    final fixedFilled = level <= 2 ? true : (qId % 2 == 0);

    VisualItem itemAt(int i) => VisualItem(
          shape: shapes[i % sPer],
          color: colors[i % cPer],
          rotationSteps: (startRot + i * rotStep) % 8,
          filled: level >= 4 ? (i % 2 == 0) : fixedFilled,
          count: 1,
        );

    final items = List.generate(5, itemAt)..add(const VisualItem(isMissing: true));
    final answer = itemAt(5);
    final opts = _makeOptions(answer, level, rng, shapes, colors);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.pattern,
      level: level,
      prompt: 'Örüntüye göre ? yerine hangi şekil gelmelidir?',
      gridItems: items,
      gridColumns: 6,
      options: opts.$1,
      correctIndex: opts.$2,
      hint: 'Şekil, renk ve dönme yönünü ayrı ayrı takip et.',
      explanation: 'Şekil her $sPer, renk her $cPer adımda bir tekrar ediyor.',
      solutionSteps: [
        '1. Adım: Şekiller her $sPer adımda bir başa dönüyor.',
        '2. Adım: Renkler her $cPer adımda bir tekrar ediyor.',
        if (rotStep > 0) '3. Adım: Her adımda şekil saat yönünde ${rotStep * 45}° dönüyor.',
      ],
    );
  }

  // 2) MATRİS
  static BilsemQuestion _buildMatrix(int grade, int qId, int level, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);
    final dim = level <= 2 ? 3 : (level <= 4 ? 4 : 5);
    final startRot = rng.nextInt(4) * 2;
    final rotRow = level <= 2 ? 0 : 2;
    final rotCol = 2;

    final grid = <VisualItem>[];
    late VisualItem answer;

    for (int r = 0; r < dim; r++) {
      for (int c = 0; c < dim; c++) {
        final cell = VisualItem(
          shape: shapes[(r + c) % dim],
          color: colors[(r * 2 + c) % dim],
          rotationSteps: (startRot + r * rotRow + c * rotCol) % 8,
          filled: level <= 2 ? true : ((r + c) % 2 == 0),
          count: 1,
        );
        if (r == dim - 1 && c == dim - 1) {
          answer = cell;
          grid.add(const VisualItem(isMissing: true));
        } else {
          grid.add(cell);
        }
      }
    }

    final opts = _makeOptions(answer, level, rng, shapes, colors);
    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.matrix,
      level: level,
      prompt: '$dim×$dim matristeki kuralı çöz ve ? parçasını bul!',
      gridItems: grid,
      gridColumns: dim,
      isMatrixGrid: true,
      options: opts.$1,
      correctIndex: opts.$2,
      hint: 'Her satırda ve sütunda $dim farklı şekil ve renk dengeli dağılıyor.',
      explanation: '$dim×$dim tabloda her satır ve sütunda şekil-renk kayması var.',
      solutionSteps: [
        '1. Adım: Son satırda eksik olan şekli belirle.',
        '2. Adım: Son satırda eksik olan rengi bul.',
        '3. Adım: Dönme açısı her sütunda ${rotCol * 45}° artıyor.',
      ],
    );
  }

  // 3) FARKLI OLAN
  static BilsemQuestion _buildOddOneOut(int grade, int qId, int level, Random rng) {
    final dirs = [ShapeType.arrow, ShapeType.triangle, ShapeType.star, ShapeType.diamond];
    final shape = dirs[qId % dirs.length];
    final color = _palette[qId % _palette.length];
    final baseFilled = qId.isEven;
    final rots = [0, 2, 4, 6]..shuffle(rng);
    final correctIdx = rng.nextInt(4);

    final options = List.generate(4, (i) {
      if (i != correctIdx) {
        return VisualItem(
          shape: shape,
          color: color,
          rotationSteps: level == 1 ? rots[0] : rots[i],
          filled: baseFilled,
          count: 1,
        );
      }
      if (level == 1) {
        return VisualItem(
          shape: dirs[(qId + 1) % dirs.length],
          color: color,
          rotationSteps: rots[0],
          filled: baseFilled,
        );
      } else if (level == 2) {
        return VisualItem(
          shape: shape,
          color: color,
          rotationSteps: rots[i],
          filled: !baseFilled,
        );
      } else {
        return VisualItem(
          shape: shape,
          color: _palette[(qId + 1) % _palette.length],
          rotationSteps: (rots[i] + 2) % 8,
          filled: !baseFilled,
        );
      }
    });

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.oddOneOut,
      level: level,
      prompt: 'Diğer 3 şeklin kuralını bozan farklı şekil hangisi?',
      gridItems: const [],
      gridColumns: 2,
      options: options,
      correctIndex: correctIdx,
      hint: 'Şekiller 90° döndürülmüş olabilir; iç doluluk, renk ve türe bak.',
      explanation: 'Üç şekil aynı özelliklere sahipken seçilen şekil kuralı bozuyor.',
      solutionSteps: [
        '1. Adım: Dört şıkkın şekil, renk ve iç doluluğunu karşılaştır.',
        '2. Adım: Üç şekil aynı özellikte, biri kuralı bozuyor.',
      ],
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
      rule = 'Sırayla +$a eklenip -$b çıkarılıyor.';
    } else if (level == 4) {
      final d1 = (qId % 4) + 3;
      final d2 = (qId % 3) + 2;
      for (int i = 0; i < 6; i++) {
        seq.add(i.isEven ? s + (i ~/ 2) * d1 : (s + 24) - (i ~/ 2) * d2);
      }
      rule = 'Tek sıralar +$d1 artarken çift sıralar -$d2 azalıyor.';
    } else {
      final k = (qId % 3) + 1;
      int v = (qId % 4) + 2;
      for (int i = 0; i < 5; i++) {
        seq.add(v);
        v = v * 2 + (qId.isEven ? k : -k);
      }
      rule = qId.isEven
          ? 'Her sayı 2 ile çarpılıp +$k ekleniyor.'
          : 'Her sayı 2 ile çarpılıp -$k çıkarılıyor.';
    }

    final ans = seq.last;
    final shown = seq.sublist(0, seq.length - 1);
    final grid = shown.map((n) => VisualItem(text: '$n', color: color)).toList()
      ..add(const VisualItem(isMissing: true));
    final wrong = <int>{ans};
    for (final d in ([-2, -1, 1, 2, 3, -3]..shuffle(rng))) {
      if (wrong.length == 4) break;
      if (ans + d > 0) wrong.add(ans + d);
    }
    final optVals = wrong.toList()..shuffle(rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.numberSeries,
      level: level,
      prompt: 'Dizideki kuralı keşfet! ? yerine hangi sayı gelmeli?',
      gridItems: grid,
      gridColumns: grid.length,
      options: optVals.map((v) => VisualItem(text: '$v', color: color)).toList(),
      correctIndex: optVals.indexOf(ans),
      hint: 'Komşu sayılar arasındaki farka bak.',
      explanation: rule,
      solutionSteps: [
        '1. Adım: Verilen sayılar: ${shown.join(', ')}.',
        '2. Adım: Kural: $rule',
        '3. Adım: Son sayıya uygulayınca cevap $ans olur.',
      ],
    );
  }

  // 5) 3D KÜP SAYMA (Görünürlük garantili)
  static BilsemQuestion _buildCubeCounting(int grade, int qId, int level, Random rng) {
    final dim = level <= 2 ? 2 : 3;
    final grid = List.generate(dim, (_) => List.filled(dim, 0));
    int total = 0;

    for (int r = 0; r < dim; r++) {
      for (int c = 0; c < dim; c++) {
        final isFrontEdge = (r == dim - 1 || c == dim - 1);
        final maxAllowed = isFrontEdge ? 2 : 2;
        final h = (r == 0 && c == 0)
            ? (rng.nextInt(2) + 2)
            : (rng.nextDouble() < 0.72 ? rng.nextInt(maxAllowed) + 1 : 0);
        grid[r][c] = h;
        total += h;
      }
    }
    if (total == 0) {
      grid[0][0] = 2;
      total = 2;
    }

    final color = _palette[qId % _palette.length];
    final wrong = <int>{total};
    for (final d in ([-2, -1, 1, 2, 3]..shuffle(rng))) {
      if (wrong.length == 4) break;
      if (total + d >= 1) wrong.add(total + d);
    }
    final optVals = wrong.toList()..shuffle(rng);
    final rowsSummary = List.generate(dim, (r) => 'S${r + 1}: ${grid[r].join("+")}').join(' | ');

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.cubeCounting,
      level: level,
      prompt: 'Görünmeyen destek küpleriyle birlikte toplam kaç küp var?',
      gridItems: [VisualItem(cubeGrid: grid, color: color)],
      gridColumns: 1,
      options: optVals.map((v) => VisualItem(text: '$v', color: color)).toList(),
      correctIndex: optVals.indexOf(total),
      hint: 'Her sütundaki küp tabana kadar iner; ön sıralar arkadakileri tamamen kapatmaz.',
      explanation: 'Sütun yükseklikleri toplamı $total küptür ($rowsSummary).',
      solutionSteps: [
        '1. Adım: Yapıyı satır satır incele: $rowsSummary.',
        '2. Adım: Havada duran küp olmadığı için alttaki destekler de dahildir.',
        '3. Adım: Toplam $total küp vardır.',
      ],
    );
  }

  // 6) ÜSTTEN BAKIŞ (En az 2 hücre farkı olan çeldiriciler)
  static BilsemQuestion _buildTopView(int grade, int qId, int level, Random rng) {
    final dim = level <= 2 ? 2 : 3;
    final grid = List.generate(dim, (_) => List.filled(dim, 0));
    int filledCells = 0;

    for (int r = 0; r < dim; r++) {
      for (int c = 0; c < dim; c++) {
        if (rng.nextDouble() < 0.6) {
          grid[r][c] = rng.nextInt(2) + 1;
          filledCells++;
        }
      }
    }
    if (filledCells < 2) {
      grid[0][0] = 2;
      grid[dim - 1][0] = 1;
      filledCells = 2;
    }

    final color = _palette[qId % _palette.length];
    final ansGrid = List.generate(dim, (r) => List.generate(dim, (c) => grid[r][c] > 0));
    final ansItem = VisualItem(topViewGrid: ansGrid, color: color);

    int diffCount(List<List<bool>> a, List<List<bool>> b) {
      int d = 0;
      for (int r = 0; r < dim; r++) {
        for (int c = 0; c < dim; c++) {
          if (a[r][c] != b[r][c]) d++;
        }
      }
      return d;
    }

    final optMap = <String, VisualItem>{ansItem.signature: ansItem};
    int tries = 0;
    while (optMap.length < 4 && tries < 120) {
      tries++;
      final copy = List.generate(dim, (r) => List<bool>.from(ansGrid[r]));
      final flips = tries < 80 ? 2 : 1;
      for (int f = 0; f < flips; f++) {
        final rr = rng.nextInt(dim);
        final cc = rng.nextInt(dim);
        copy[rr][cc] = !copy[rr][cc];
      }
      final minDiff = tries < 80 ? 2 : 1;
      if (diffCount(copy, ansGrid) >= minDiff) {
        final cand = VisualItem(topViewGrid: copy, color: color);
        optMap[cand.signature] = cand;
      }
    }

    final list = optMap.values.toList()..shuffle(rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.topView,
      level: level,
      prompt: '3D yapıya üstten bakınca hangi karelerde küp vardır? (ÜST kenar yukarıda)',
      gridItems: [VisualItem(cubeGrid: grid, color: color)],
      gridColumns: 1,
      options: list,
      correctIndex: list.indexWhere((e) => e.signature == ansItem.signature),
      hint: 'Yüksekliğe değil, sadece küp bulunan karelerin konumuna odaklan.',
      explanation: 'Dolu kareler küp bulunan sütunları, boş kareler boşlukları gösterir.',
      solutionSteps: [
        '1. Adım: Kulelerin yüksekliğini yok sayıp taban yerleşimini çıkar.',
        '2. Adım: Dolu kare sayısı $filledCells adettir.',
        '3. Adım: ÜST referansına göre konumları birebir eşleşen şıkkı seç.',
      ],
    );
  }

  // 7) TERAZİ & DENGE
  static BilsemQuestion _buildBalanceScale(int grade, int qId, int level, Random rng) {
    const syms = ['🍎', '⭐', '🔷', '🍋', '🍒', '💎'];
    final picked = List<String>.from(syms)..shuffle(rng);
    final a = picked[0];
    final b = picked[1];
    final c = picked[2];

    final wB = level <= 2 ? 2 : (rng.nextInt(2) + 2);
    final wC = wB + (level <= 2 ? 1 : 2);

    String rep(String s, int n) => List.filled(n, s).join('');
    final scale1 = VisualItem(scaleSides: [b, rep(a, wB)]);
    final scale2 = VisualItem(scaleSides: [c, '$b + ${rep(a, wC - wB)}']);
    final scale3 = VisualItem(scaleSides: [c, '?']);

    final ansText = rep(a, wC);
    final wrongSet = <String>{ansText};
    for (final d in ([-2, -1, 1, 2, 3]..shuffle(rng))) {
      if (wrongSet.length == 4) break;
      if (wC + d >= 1 && wC + d <= 7) wrongSet.add(rep(a, wC + d));
    }
    final opts = wrongSet.toList()..shuffle(rng);
    final color = const Color(0xFFD97706);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.balanceScale,
      level: level,
      prompt: 'Teraziler dengededir. Son terazide ? yerine hangisi gelmelidir?',
      gridItems: [scale1, scale2, scale3],
      gridColumns: 1,
      options: opts.map((t) => VisualItem(text: t, color: color)).toList(),
      correctIndex: opts.indexOf(ansText),
      hint: 'İlk terazideki eşitliği ikinci terazide yerine koy!',
      explanation: '1 $b = $wB $a olduğuna göre 1 $c = $wC $a ağırlığındadır.',
      solutionSteps: [
        '1. Adım: İlk teraziden 1 $b = $wB adet $a olduğunu görüyoruz.',
        '2. Adım: İkinci terazide $b yerine $wB adet $a koyarsak toplam $wC adet $a olur.',
        '3. Adım: Yani 1 $c = $ansText dengesini sağlar.',
      ],
    );
  }

  // 8) ANALOJİ
  static BilsemQuestion _buildAnalogy(int grade, int qId, int level, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);

    final s1 = shapes[0], s2 = shapes[1];
    final c1 = colors[0], c2 = colors[1];
    final rot1 = rng.nextInt(4) * 2;
    final rotDelta = 2;
    final toggleFill = level >= 2;

    final itemA = VisualItem(shape: s1, color: c1, rotationSteps: rot1, filled: true);
    final itemB = VisualItem(
      shape: s1,
      color: c2,
      rotationSteps: (rot1 + rotDelta) % 8,
      filled: !toggleFill,
    );

    final itemC = VisualItem(shape: s2, color: c1, rotationSteps: rot1, filled: true);
    final answer = VisualItem(
      shape: s2,
      color: c2,
      rotationSteps: (rot1 + rotDelta) % 8,
      filled: !toggleFill,
    );

    final opts = _makeOptions(answer, level, rng, shapes, colors);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.analogy,
      level: level,
      prompt: 'Üst satırdaki değişim kuralını alt satıra uygula! ? yerine hangisi gelir?',
      gridItems: [
        itemA,
        const VisualItem(text: '➔', color: Color(0xFF9333EA)),
        itemB,
        itemC,
        const VisualItem(text: '➔', color: Color(0xFF9333EA)),
        const VisualItem(isMissing: true),
      ],
      gridColumns: 3,
      options: opts.$1,
      correctIndex: opts.$2,
      hint: 'Üstteki şeklin rengi, içi ve yönü nasıl değiştiyse alttakine de aynısını yap!',
      explanation: 'Aynı dönüşüm kuralı ikinci şekle uygulanır.',
      solutionSteps: [
        '1. Adım: Üst satırda şekil aynı kalıyor, rengi değişiyor ve 90° dönüyor.',
        if (toggleFill) '2. Adım: Şeklin içi dolu iken boş hale geliyor.',
        '3. Adım: Aynı kuralları alt satırdaki şekle uyguladığımızda doğru şık bulunur.',
      ],
    );
  }

  // 9) DÖNDÜRME
  static BilsemQuestion _buildRotation(int grade, int qId, int level, Random rng) {
    final cols = List<Color>.from(_palette)..shuffle(rng);
    final c0 = cols[0], c1 = cols[1], c2 = cols[2], c3 = cols[3];
    final orig = [c0, c1, c2, c3];
    final cw90 = [c2, c0, c3, c1];
    final rot180 = [c3, c2, c1, c0];
    final ccw90 = [c1, c3, c0, c2];

    final is180 = level >= 4 && qId.isOdd;
    final isCcw = level >= 3 && !is180 && qId.isEven;
    final ansCols = is180 ? rot180 : (isCcw ? ccw90 : cw90);
    final dirText = is180
        ? '180° (yarım tur)'
        : (isCcw ? 'saat yönünün tersine 90°' : 'saat yönünde 90°');

    final answer = VisualItem(quadColors: ansCols);
    final list = [
      VisualItem(quadColors: cw90),
      VisualItem(quadColors: rot180),
      VisualItem(quadColors: ccw90),
      VisualItem(quadColors: [c0, c2, c1, c3]),
    ]..shuffle(rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.rotation,
      level: level,
      prompt: 'Bu renkli blok $dirText döndürülürse hangisi gibi görünür?',
      gridItems: [VisualItem(quadColors: orig)],
      gridColumns: 1,
      options: list,
      correctIndex: list.indexWhere((e) => e.signature == answer.signature),
      hint: 'Tek bir köşedeki rengi gözünle takip et!',
      explanation: 'Blok $dirText döndürüldüğünde her köşe yeni konumuna geçer.',
      solutionSteps: [
        '1. Adım: Sol üst köşedeki rengi takip et.',
        '2. Adım: $dirText döndüğünde bu rengin geldiği köşeyi bul.',
        '3. Adım: Diğer köşeleri kontrol ederek doğru şıkkı kesinleştir.',
      ],
    );
  }

  // 10) GÖLGE / SİLUET BULMA
  static BilsemQuestion _buildShadow(int grade, int qId, int level, Random rng) {
    final asym = [ShapeType.arrow, ShapeType.triangle, ShapeType.star, ShapeType.diamond];
    final shape = asym[qId % asym.length];
    final color = _palette[qId % _palette.length];
    final rot = (rng.nextInt(4) * 2) % 8;

    final silhouette = VisualItem(
      shape: shape,
      color: const Color(0xFF1E293B),
      rotationSteps: rot,
      isSilhouette: true,
    );

    final answer = VisualItem(
      shape: shape,
      color: color,
      rotationSteps: rot,
      filled: true,
    );

    final opts = _makeOptions(answer, level, rng, asym, _palette);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.shadow,
      level: level,
      prompt: 'Bu siyah gölge (siluet) aşağıdaki şekillerden hangisine aittir?',
      gridItems: [silhouette],
      gridColumns: 1,
      options: opts.$1,
      correctIndex: opts.$2,
      hint: 'Gölgenin sivri uçlarının hangi yöne baktığına dikkat et!',
      explanation: 'Gölge ile şeklin hem türü hem de duruş açısı birebir aynı olmalıdır.',
      solutionSteps: [
        '1. Adım: Gölgenin hangi şekil olduğunu belirle.',
        '2. Adım: Sivri ucun baktığı açıyı şıklarla karşılaştır.',
        '3. Adım: Birebir örtüşen tek şıkkı işaretle.',
      ],
    );
  }

  // 11) DOMİNO MANTIĞI
  static BilsemQuestion _buildDomino(int grade, int qId, int level, Random rng) {
    final color = const Color(0xFFE11D48);
    final startTop = rng.nextInt(3) + 1;
    final startBot = rng.nextInt(3) + 1;
    final stepTop = 1;
    final stepBot = level <= 2 ? 1 : (qId.isEven ? 1 : -1);

    final items = <VisualItem>[];
    for (int i = 0; i < 3; i++) {
      final t = ((startTop + i * stepTop - 1) % 6) + 1;
      final b = ((startBot + i * stepBot - 1 + 6) % 6) + 1;
      items.add(VisualItem(dominoDots: [t, b], color: color));
    }
    items.add(const VisualItem(isMissing: true));

    final ansTop = ((startTop + 3 * stepTop - 1) % 6) + 1;
    final ansBot = ((startBot + 3 * stepBot - 1 + 6) % 6) + 1;
    final answer = VisualItem(dominoDots: [ansTop, ansBot], color: color);

    final optMap = <String, VisualItem>{answer.signature: answer};
    final cands = [
      VisualItem(dominoDots: [(ansTop % 6) + 1, ansBot], color: color),
      VisualItem(dominoDots: [ansTop, (ansBot % 6) + 1], color: color),
      VisualItem(dominoDots: [ansBot, ansTop], color: color),
      VisualItem(dominoDots: [((ansTop + 1) % 6) + 1, ((ansBot + 1) % 6) + 1], color: color),
    ];
    for (final c in cands) {
      if (optMap.length == 4) break;
      optMap[c.signature] = c;
    }
    final list = optMap.values.toList()..shuffle(rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.domino,
      level: level,
      prompt: 'Domino taşlarındaki kurala göre ? yerine hangi taş gelmelidir?',
      gridItems: items,
      gridColumns: 4,
      options: list,
      correctIndex: list.indexWhere((e) => e.signature == answer.signature),
      hint: 'Üstteki noktaları kendi arasında, alttaki noktaları kendi arasında say!',
      explanation: 'Üst kısım +$stepTop, alt kısım ${stepBot > 0 ? "+$stepBot" : "$stepBot"} değişerek ilerler.',
      solutionSteps: [
        '1. Adım: Üst yarıdaki sıradaki nokta sayısı $ansTop.',
        '2. Adım: Alt yarıdaki sıradaki nokta sayısı $ansBot.',
        '3. Adım: Üstü $ansTop, altı $ansBot olan domino taşı doğru cevaptır.',
      ],
    );
  }

  // 12) GÖRSEL HAFIZA
  static BilsemQuestion _buildMemory(int grade, int qId, int level, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);
    final count = (level + 1).clamp(2, 6);

    final items = List.generate(
      count,
      (i) => VisualItem(
        shape: shapes[i % shapes.length],
        color: colors[i % colors.length],
        rotationSteps: level >= 3 ? (i * 2) % 8 : 0,
        filled: level >= 4 ? i.isEven : true,
        count: 1,
      ),
    );

    final target = rng.nextInt(count);
    final opts = _makeOptions(items[target], level, rng, shapes, colors);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.memory,
      level: level,
      prompt: 'Hafızana al! ${target + 1}. sıradaki şekil hangisiydi?',
      gridItems: items,
      gridColumns: count,
      options: opts.$1,
      correctIndex: opts.$2,
      hint: 'Şekilleri soldan sağa rengi ve yönüyle birlikte aklında kodla.',
      explanation: 'Gösterilen dizide ${target + 1}. sıradaki şekil doğru cevaptı.',
      solutionSteps: [
        '1. Adım: Dizide toplam $count şekil gösterildi.',
        '2. Adım: Soldan sağa ${target + 1}. sıradaki şekil doğru şıkla eşleşir.',
      ],
      isMemoryType: true,
    );
  }

  // 13) ŞİFRELEME
  static BilsemQuestion _buildCipher(int grade, int qId, int level, Random rng) {
    const syms = ['▲', '●', '■', '★', '◆', '⬢'];
    final picked = List<String>.from(syms)..shuffle(rng);
    final digits = [1, 2, 3, 4, 5, 6, 7, 8, 9]..shuffle(rng);
    final len = level <= 2 ? 3 : 4;
    final color = _palette[qId % _palette.length];

    String codeOf(List<int> idxs) => idxs.map((i) => picked[i]).join(' ');
    String numOf(List<int> idxs) => idxs.map((i) => digits[i]).join('');

    final r1 = List.generate(len, (i) => i);
    final r2 = List.generate(len, (i) => (i + 1) % (len + 1));
    final qIdx = List.generate(len, (i) => (len - i) % (len + 1));
    final ansText = numOf(qIdx);

    final wrong = <String>{ansText};
    while (wrong.length < 4) {
      final shuf = List<int>.from(qIdx)..shuffle(rng);
      final cand = numOf(shuf);
      if (cand != ansText) {
        wrong.add(cand);
      } else {
        wrong.add(numOf(List.generate(len, (i) => rng.nextInt(len + 1))));
      }
    }
    final optList = wrong.toList()..shuffle(rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.cipher,
      level: level,
      prompt: 'Sembollerin sayı karşılıklarını bul, ? yerine hangi şifre gelmeli?',
      gridItems: [
        VisualItem(text: '${codeOf(r1)}\n= ${numOf(r1)}', color: color),
        VisualItem(text: '${codeOf(r2)}\n= ${numOf(r2)}', color: color),
        VisualItem(text: '${codeOf(qIdx)}\n= ?', color: const Color(0xFFD97706)),
      ],
      gridColumns: 3,
      options: optList.map((t) => VisualItem(text: t, color: color)).toList(),
      correctIndex: optList.indexOf(ansText),
      hint: 'Her sembol her satırda aynı rakamı temsil eder.',
      explanation: 'Sembollerin rakam karşılıkları birleştirilince $ansText olur.',
      solutionSteps: [
        '1. Adım: İlk iki satırdan sembol-rakam eşleşmelerini çıkar.',
        '2. Adım: ${qIdx.map((i) => '${picked[i]}=${digits[i]}').join(', ')}.',
        '3. Adım: Cevap $ansText çıkar.',
      ],
    );
  }

  // 14) AYNA & SİMETRİ
  static BilsemQuestion _buildSymmetry(int grade, int qId, int level, Random rng) {
    final dirs = [ShapeType.arrow, ShapeType.triangle];
    final shape = dirs[qId % dirs.length];
    final color = _palette[qId % _palette.length];
    final startRot = [1, 2, 3, 5, 6, 7][qId % 6];
    final filled = level <= 2 ? true : qId.isEven;

    final leftItem = VisualItem(
      shape: shape,
      color: color,
      rotationSteps: startRot,
      filled: filled,
      count: 1,
    );

    final answer = VisualItem(
      shape: shape,
      color: color,
      rotationSteps: startRot,
      filled: filled,
      count: 1,
      flipX: true,
    );

    final opts = _makeOptions(answer, level, rng, dirs, _palette, keepMirrorDistractors: true);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.symmetry,
      level: level,
      prompt: 'Şeklin kesikli ayna çizgisindeki yansıması hangisidir?',
      gridItems: [leftItem, const VisualItem(isMirrorLine: true), const VisualItem(isMissing: true)],
      gridColumns: 3,
      options: opts.$1,
      correctIndex: opts.$2,
      hint: 'Aynada sağ ve sol tersine döner, yukarı ve aşağı aynı kalır!',
      explanation: 'Dikey ayna eksenine göre yatay yansıma alındığında sağ-sol yer değiştirir.',
      solutionSteps: [
        '1. Adım: Ayna çizgisine en yakın uç yansımada da en yakın kalır.',
        '2. Adım: Sağ-sol yönleri tersine döner.',
      ],
    );
  }

  // 15) BÜTÜN–PARÇA
  static BilsemQuestion _buildWholePart(int grade, int qId, int level, Random rng) {
    final cols = List<Color>.from(_palette)..shuffle(rng);
    final cA = cols[0], cB = cols[1], cC = cols[2], cD = cols[3];

    final tl = VisualItem(quadColors: [cA, cB, cC, cD]);
    final tr = VisualItem(quadColors: [cB, cA, cD, cC]);
    final bl = VisualItem(quadColors: [cC, cD, cA, cB]);
    final answer = VisualItem(quadColors: [cD, cC, cB, cA]);

    final wrongQuads = [
      VisualItem(quadColors: [cC, cD, cA, cB]),
      VisualItem(quadColors: [cD, cB, cC, cA]),
      VisualItem(quadColors: [cA, cC, cB, cD]),
    ];
    final list = [answer, ...wrongQuads]..shuffle(rng);

    return BilsemQuestion(
      id: qId,
      grade: grade,
      category: QuestionCategory.wholePart,
      level: level,
      prompt: 'Deseni simetrik olarak tamamlayan eksik parça hangisidir?',
      gridItems: [tl, tr, bl, const VisualItem(isMissing: true)],
      gridColumns: 2,
      isMatrixGrid: true,
      options: list,
      correctIndex: list.indexWhere((e) => e.signature == answer.signature),
      hint: 'Eksik parçanın üstündeki ve solundaki kenar renklerinin devamına bak!',
      explanation: 'Desen hem yatay hem dikey eksende simetrik olarak tamamlanır.',
      solutionSteps: [
        '1. Adım: Sol alt parçanın sağ kenarı, eksik parçanın sol kenarıyla eşleşir.',
        '2. Adım: Sağ üst parçanın alt kenarı, eksik parçanın üst kenarıyla eşleşir.',
      ],
    );
  }

  static (List<VisualItem>, int) _makeOptions(
    VisualItem answer,
    int level,
    Random rng,
    List<ShapeType> shapes,
    List<Color> colors, {
    bool keepMirrorDistractors = false,
  }) {
    final map = <String, VisualItem>{answer.signature: answer};
    final misses = [
      if (keepMirrorDistractors)
        VisualItem(
          shape: answer.shape,
          color: answer.color,
          rotationSteps: answer.rotationSteps,
          filled: answer.filled,
          count: 1,
          flipX: !answer.flipX,
        ),
      VisualItem(
        shape: answer.shape,
        color: answer.color,
        rotationSteps: (answer.rotationSteps + 2) % 8,
        filled: answer.filled,
        count: 1,
        flipX: answer.flipX,
      ),
      VisualItem(
        shape: answer.shape,
        color: answer.color,
        rotationSteps: (answer.rotationSteps + 4) % 8,
        filled: answer.filled,
        count: 1,
        flipX: answer.flipX,
      ),
      VisualItem(
        shape: answer.shape,
        color: answer.color,
        rotationSteps: answer.rotationSteps,
        filled: !answer.filled,
        count: 1,
        flipX: answer.flipX,
      ),
      VisualItem(
        shape: answer.shape,
        color: colors.firstWhere((c) => c != answer.color, orElse: () => _palette[0]),
        rotationSteps: answer.rotationSteps,
        filled: answer.filled,
        count: 1,
        flipX: answer.flipX,
      ),
      VisualItem(
        shape: shapes.firstWhere((s) => s != answer.shape, orElse: () => ShapeType.star),
        color: answer.color,
        rotationSteps: answer.rotationSteps,
        filled: answer.filled,
        count: 1,
        flipX: answer.flipX,
      ),
    ];

    misses.shuffle(rng);
    for (final m in misses) {
      if (map.length == 4) break;
      if (m.signature != answer.signature) {
        map[m.signature] = m;
      }
    }

    int fallbackIdx = 0;
    while (map.length < 4 && fallbackIdx < 16) {
      fallbackIdx++;
      final extra = VisualItem(
        shape: shapes[fallbackIdx % shapes.length],
        color: colors[fallbackIdx % colors.length],
        rotationSteps: (answer.rotationSteps + fallbackIdx * 2) % 8,
        filled: fallbackIdx.isEven ? answer.filled : !answer.filled,
        count: 1,
        flipX: answer.flipX,
      );
      map[extra.signature] = extra;
    }

    final list = map.values.toList()..shuffle(rng);
    return (list, list.indexWhere((e) => e.signature == answer.signature));
  }
}
