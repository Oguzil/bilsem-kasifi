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

  /// Testteki soru sırasına göre kolaydan zora (%40 Kolay, %40 Orta, %20 Zor)
  /// daha önce çözülmemiş bir soru ID'si seçer.
  static int pickUnsolvedForSlot({
    required Set<int> solvedIds,
    required int slotIndex,
    required int totalCount,
    Set<int>? excludeIds,
  }) {
    final easyCount = (totalCount * 0.40).round();
    final medCount = (totalCount * 0.40).round();

    int start, end;
    if (slotIndex < easyCount) {
      start = 0;
      end = 400; // %40 Kolay (Seviye 1-2)
    } else if (slotIndex < easyCount + medCount) {
      start = 400;
      end = 800; // %40 Orta (Seviye 3)
    } else {
      start = 800;
      end = poolSizePerGroup; // %20 Zor (Seviye 4-5)
    }

    for (int i = start; i < end; i++) {
      if (!solvedIds.contains(i) && !(excludeIds?.contains(i) ?? false)) {
        return i;
      }
    }

    // Seçilen bant tamamen bittiyse havuzdaki diğer çözülmemiş sorulardan al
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
    final sPer = level <= 2 ? 2 : (level <= 4 ? 3 : 4);
    final cPer = level == 1 ? 2 : (level <= 3 ? 3 : 4);
    final rotStep = level == 1 ? 0 : (level == 2 ? 2 : (level == 3 ? 1 : 3));
    final startRot = rng.nextInt(8);

    VisualItem itemAt(int i) => VisualItem(
          shape: shapes[i % sPer],
          color: colors[i % cPer],
          rotationSteps: (startRot + i * rotStep) % 8,
          filled: level >= 3 ? (i % 2 == 0) : true,
          count: level >= 4 ? ((i % 4) + 1) : 1,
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
        '1. Adım: Şekiller her $sPer adımda bir başa dönüyor; 6. sıradaki şekil 1 + (5 % $sPer). şekille aynı.',
        '2. Adım: Renkler her $cPer adımda bir tekrar ediyor.',
        if (rotStep > 0) '3. Adım: Her adımda şekil saat yönünde ${rotStep * 45}° dönüyor.',
        if (level >= 3) '4. Adım: Doluluk ve nokta sayısı sırayla değişerek doğru şıkkı veriyor.',
      ],
    );
  }

  // 2) MATRİS (Seviye 1-2: 3x3, Seviye 3-4: 4x4, Seviye 5: 5x5)
  static BilsemQuestion _buildMatrix(int grade, int qId, int level, Random rng) {
    final shapes = List<ShapeType>.from(ShapeType.values)..shuffle(rng);
    final colors = List<Color>.from(_palette)..shuffle(rng);
    final dim = level <= 2 ? 3 : (level <= 4 ? 4 : 5);
    final startRot = rng.nextInt(8);
    final rotRow = level <= 2 ? 0 : 2;
    final rotCol = level <= 2 ? 2 : 1;

    final grid = <VisualItem>[];
    late VisualItem answer;

    for (int r = 0; r < dim; r++) {
      for (int c = 0; c < dim; c++) {
        final cell = VisualItem(
          shape: shapes[(r + c) % dim],
          color: colors[(r * 2 + c) % dim],
          rotationSteps: (startRot + r * rotRow + c * rotCol) % 8,
          filled: level <= 2 ? true : ((r + c) % 2 == 0),
          count: level >= 4 ? ((c % 4) + 1) : 1,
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
        '1. Adım: Son satıra bak; diğer satırlarda bulunan $dim şekilden eksik olanı belirle.',
        '2. Adım: Son satırda eksik olan rengi bul.',
        '3. Adım: Soldan sağa her sütunda dönme açısı ${rotCol * 45}° artıyor.',
        if (level >= 3) '4. Adım: Doluluk ve nokta kuralını uygulayınca tek doğru şık kalıyor.',
      ],
    );
  }

  // 3) FARKLI OLAN
  static BilsemQuestion _buildOddOneOut(int grade, int qId, int level, Random rng) {
    final dirs = [ShapeType.arrow, ShapeType.triangle, ShapeType.star, ShapeType.diamond];
    final shape = dirs[qId % dirs.length];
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
      level: level,
      prompt: 'Diğer 3 şeklin kuralını bozan farklı şekil hangisi?',
      gridItems: const [],
      gridColumns: 2,
      options: options,
      correctIndex: correctIdx,
      hint: 'Şekiller 90° döndürülmüş olabilir; iç doluluk, açı ve nokta sayısına bak.',
      explanation: 'Üç şekil aynı özelliklere sahipken seçilen şekil kuralı bozuyor.',
      solutionSteps: [
        '1. Adım: Dört şıkkın şekil, renk ve iç doluluğunu karşılaştır.',
        '2. Adım: Üç şekil sadece 90° döndürülmüş aynı şekildir.',
        '3. Adım: Doğru şıkta doluluk, 45° eğiklik veya nokta sayısı diğer üçünden farklıdır.',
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
      rule = 'Tek sıralar +$d1 artarken çift sıralar -$d2 azalıyor (ikili dizi).';
    } else {
      final k = (qId % 3) + 1;
      int v = (qId % 4) + 2;
      for (int i = 0; i < 5; i++) {
        seq.add(v);
        v = v * 2 + (qId.isEven ? k : -k);
      }
      rule = qId.isEven ? 'Her sayı 2 ile çarpılıp +$k ekleniyor.' : 'Her sayı 2 ile çarpılıp -$k çıkarılıyor.';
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
      hint: 'Komşu sayılar arasındaki farka ve birer atlayarak oluşan dizilere bak.',
      explanation: rule,
      solutionSteps: [
        '1. Adım: Verilen sayılar: ${shown.join(', ')}.',
        '2. Adım: Kural: $rule',
        '3. Adım: Kuralı son sayıya (${shown.last}) uyguladığımızda cevap $ans olur.',
      ],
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
        final h = (r == 0 && c == 0) ? (rng.nextInt(maxH - 1) + 2) : rng.nextInt(maxH + 1);
        grid[r][c] = h;
        total += h;
      }
    }

    final color = _palette[qId % _palette.length];
    final wrong = <int>{total};
    for (final d in ([-2, -1, 1, 2]..shuffle(rng))) {
      if (wrong.length == 4) break;
      if (total + d > 1) wrong.add(total + d);
    }
    final optVals = wrong.toList()..shuffle(rng);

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
      hint: 'Yüksek kulelerin altında gizlenen destek küplerini unutma!',
      explanation: 'Tüm sütunların yükseklikleri toplandığında $total küp çıkar.',
      solutionSteps: [
        '1. Adım: Yapıyı yukarıdan bakıyormuş gibi sütun sütun say.',
        '2. Adım: Havada duran küp olamayacağı için her kulenin altında tabana kadar küp vardır.',
        '3. Adım: Tüm sütunlardaki küplerin toplamı $total adettir.',
      ],
    );
  }

  // 6) GÖRSEL HAFIZA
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
        count: level == 5 ? ((i % 3) + 1) : 1,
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
        '2. Adım: Soldan sağa sayıldığında ${target + 1}. sıradaki şeklin rengi, türü ve yönü doğru şıkla eşleşir.',
      ],
      isMemoryType: true,
    );
  }

  // 7) ŞİFRELEME (KODLAMA)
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
      explanation: 'Sembollerin rakam karşılıklarını yerine koyduğumuzda şifre $ansText olur.',
      solutionSteps: [
        '1. Adım: İlk iki satırdaki sembol-rakam eşleşmelerini çıkar.',
        '2. Adım: ${qIdx.map((i) => '${picked[i]}=${digits[i]}').join(', ')}.',
        '3. Adım: Rakamları sırayla birleştirince cevap $ansText çıkar.',
      ],
    );
  }

  // 8) AYNA & SİMETRİ
  static BilsemQuestion _buildSymmetry(int grade, int qId, int level, Random rng) {
    final dirs = [ShapeType.arrow, ShapeType.triangle, ShapeType.star];
    final shape = dirs[qId % dirs.length];
    final color = _palette[qId % _palette.length];
    final startRot = [1, 2, 3, 5, 6, 7][qId % 6];
    final filled = level <= 2 ? true : qId.isEven;
    final count = level >= 4 ? ((qId % 3) + 2) : 1;

    final leftItem = VisualItem(
      shape: shape,
      color: color,
      rotationSteps: startRot,
      filled: filled,
      count: count,
    );

    final answer = VisualItem(
      shape: shape,
      color: color,
      rotationSteps: startRot,
      filled: filled,
      count: count,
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
        '1. Adım: Dikey ayna çizgisine en yakın uç, yansımada da çizgiye en yakın kalır.',
        '2. Adım: Şeklin sağa bakan kısmı sola, sola bakan kısmı sağa döner.',
        '3. Adım: Renk, doluluk ve nokta sayısı değişmeden doğru yansıma bulunur.',
      ],
    );
  }

  // 9) BÜTÜN–PARÇA (2x2 RENKLİ KARO TAMAMLAMA)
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
        '1. Adım: Sol alt parçanın sağ kenarındaki renkler, eksik parçanın sol kenarıyla eşleşir.',
        '2. Adım: Sağ üst parçanın alt kenarındaki renkler, eksik parçanın üst kenarıyla eşleşir.',
        '3. Adım: 4 rengi köşelere doğru yerleştirdiğimizde tek doğru parça ortaya çıkar.',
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
          count: answer.count,
          flipX: !answer.flipX,
        ),
      VisualItem(
        shape: answer.shape,
        color: answer.color,
        rotationSteps: (answer.rotationSteps + (level >= 4 ? 1 : 2)) % 8,
        filled: answer.filled,
        count: answer.count,
        flipX: answer.flipX,
      ),
      VisualItem(
        shape: answer.shape,
        color: answer.color,
        rotationSteps: answer.rotationSteps,
        filled: !answer.filled,
        count: answer.count,
        flipX: answer.flipX,
      ),
      VisualItem(
        shape: answer.shape,
        color: answer.color,
        rotationSteps: answer.rotationSteps,
        filled: answer.filled,
        count: (answer.count % 4) + 1,
        flipX: answer.flipX,
      ),
      VisualItem(
        shape: answer.shape,
        color: colors.firstWhere((c) => c != answer.color, orElse: () => _palette[0]),
        rotationSteps: answer.rotationSteps,
        filled: answer.filled,
        count: answer.count,
        flipX: answer.flipX,
      ),
      VisualItem(
        shape: shapes.firstWhere((s) => s != answer.shape, orElse: () => ShapeType.star),
        color: answer.color,
        rotationSteps: answer.rotationSteps,
        filled: answer.filled,
        count: answer.count,
        flipX: answer.flipX,
      ),
    ];

    if (level <= 2) misses.shuffle(rng);
    for (final m in misses) {
      if (map.length == 4) break;
      map[m.signature] = m;
    }
    final list = map.values.toList()..shuffle(rng);
    return (list, list.indexWhere((e) => e.signature == answer.signature));
  }
}
