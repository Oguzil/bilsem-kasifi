import 'dart:math';
import 'package:flutter/material.dart';
import '../models/bilsem_models.dart';

class _IslandDef {
  final String id;
  final int number;
  final String name;
  final String emoji;
  final String missionText;
  final int rewardStars;
  final Color landColor;
  final Color borderColor;
  final QuestionCategory? category;
  final int reqTotal;
  final int reqCategory;
  final int reqStreak;

  const _IslandDef({
    required this.id,
    required this.number,
    required this.name,
    required this.emoji,
    required this.missionText,
    required this.rewardStars,
    required this.landColor,
    required this.borderColor,
    this.category,
    required this.reqTotal,
    this.reqCategory = 0,
    this.reqStreak = 0,
  });
}

class TreasureMapScreen extends StatelessWidget {
  final int grade;
  final int stars;
  final int streakDays;
  final int totalAnswered;
  final int todayTotal;
  final int todayCorrect;
  final int Function(QuestionCategory cat) solvedCountOf;
  final Set<String> claimedRewards;
  final bool dailyChestClaimed;
  final void Function(String rewardId, int amount) onClaimIslandReward;
  final VoidCallback onClaimDailyChest;
  final void Function(String title, QuestionCategory? category, int count)
      onStartIslandQuiz;

  const TreasureMapScreen({
    super.key,
    required this.grade,
    required this.stars,
    required this.streakDays,
    required this.totalAnswered,
    required this.todayTotal,
    required this.todayCorrect,
    required this.solvedCountOf,
    required this.claimedRewards,
    required this.dailyChestClaimed,
    required this.onClaimIslandReward,
    required this.onClaimDailyChest,
    required this.onStartIslandQuiz,
  });

  static const List<_IslandDef> _islands = [
    _IslandDef(
      id: 'island_1',
      number: 1,
      name: 'Başlangıç Koyu',
      emoji: '🌴',
      missionText: 'Toplam 10 soru çöz',
      rewardStars: 30,
      landColor: Color(0xFF4ADE80),
      borderColor: Color(0xFF15803D),
      category: null,
      reqTotal: 10,
    ),
    _IslandDef(
      id: 'island_2',
      number: 2,
      name: 'Örüntü Ormanı',
      emoji: '🌲',
      missionText: '25 soru + 10 Örüntü çöz',
      rewardStars: 50,
      landColor: Color(0xFF2DD4BF),
      borderColor: Color(0xFF0F766E),
      category: QuestionCategory.pattern,
      reqTotal: 25,
      reqCategory: 10,
    ),
    _IslandDef(
      id: 'island_3',
      number: 3,
      name: 'Küp Buzulu',
      emoji: '🧊',
      missionText: '50 soru + 10 Küp Sayma',
      rewardStars: 75,
      landColor: Color(0xFF60A5FA),
      borderColor: Color(0xFF1D4ED8),
      category: QuestionCategory.cubeCounting,
      reqTotal: 50,
      reqCategory: 10,
    ),
    _IslandDef(
      id: 'island_4',
      number: 4,
      name: 'Şifre Çölü',
      emoji: '🏜️',
      missionText: '80 soru + 10 Şifreleme',
      rewardStars: 100,
      landColor: Color(0xFFFBBF24),
      borderColor: Color(0xFFB45309),
      category: QuestionCategory.cipher,
      reqTotal: 80,
      reqCategory: 10,
    ),
    _IslandDef(
      id: 'island_5',
      number: 5,
      name: 'Hafıza Yanardağı',
      emoji: '🌋',
      missionText: '120 soru + 10 Görsel Hafıza',
      rewardStars: 150,
      landColor: Color(0xFFFB7185),
      borderColor: Color(0xFFBE123C),
      category: QuestionCategory.memory,
      reqTotal: 120,
      reqCategory: 10,
    ),
    _IslandDef(
      id: 'island_6',
      number: 6,
      name: 'Efsane BİLSEM Adası',
      emoji: '👑',
      missionText: '200 soru + 3 Günlük Seri',
      rewardStars: 300,
      landColor: Color(0xFFA78BFA),
      borderColor: Color(0xFF6D28D9),
      category: null,
      reqTotal: 200,
      reqStreak: 3,
    ),
  ];

  bool _isCompleted(_IslandDef isl) {
    if (totalAnswered < isl.reqTotal) return false;
    if (isl.category != null && solvedCountOf(isl.category!) < isl.reqCategory) {
      return false;
    }
    if (isl.reqStreak > 0 && streakDays < isl.reqStreak) return false;
    return true;
  }

  double _islandProgress(_IslandDef isl) {
    final pTotal = (totalAnswered / isl.reqTotal).clamp(0.0, 1.0);
    if (isl.category != null && isl.reqCategory > 0) {
      final pCat = (solvedCountOf(isl.category!) / isl.reqCategory).clamp(0.0, 1.0);
      return (pTotal + pCat) / 2;
    }
    if (isl.reqStreak > 0) {
      final pStr = (streakDays / isl.reqStreak).clamp(0.0, 1.0);
      return (pTotal + pStr) / 2;
    }
    return pTotal;
  }

  @override
  Widget build(BuildContext context) {
    final q1Done = todayTotal >= 10;
    final q2Done = todayTotal >= 20;
    final q3Done = todayCorrect >= 10;
    final doneDailyCount = (q1Done ? 1 : 0) + (q2Done ? 1 : 0) + (q3Done ? 1 : 0);
    final allDailyDone = doneDailyCount == 3;

    // Sıradaki aktif adayı belirle
    int activeIndex = _islands.length - 1;
    for (int i = 0; i < _islands.length; i++) {
      if (!_isCompleted(_islands[i])) {
        activeIndex = i;
        break;
      }
    }

    // Haritada 6. ada en üstte, 1. ada en altta görünsün
    final reversedIslands = _islands.reversed.toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // ÜST BAŞLIK
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0E7490), Color(0xFF0284C7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: const Border(
              bottom: BorderSide(color: Color(0xFF0C4A6E), width: 5),
            ),
          ),
          child: Row(
            children: [
              const Text('🧭', style: TextStyle(fontSize: 28)),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'HAZİNE HARİTASI',
                  style: TextStyle(
                    color: Color(0xFFFFF8E7),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              _pill('⭐ $stars', const Color(0xFFFEF3C7), const Color(0xFFB45309)),
              const SizedBox(width: 6),
              _pill('🔥 $streakDays Gün', const Color(0xFFFFEDD5), const Color(0xFFC2410C)),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // GÜNLÜK GÖREVLER & HAZİNE SANDIĞI
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF4DC),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFD4A373), width: 2.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFB08968).withAlpha(45),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '🎯 Günlük Görevler',
                    style: TextStyle(
                      color: Color(0xFF7F4F24),
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '$doneDailyCount / 3 Tamamlandı',
                    style: const TextStyle(
                      color: Color(0xFF9C6644),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _dailyQuestTile(
                      '10 Soru Çöz',
                      '${min(todayTotal, 10)}/10',
                      q1Done,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _dailyQuestTile(
                      '20 Soru Çöz',
                      '${min(todayTotal, 20)}/20',
                      q2Done,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _dailyQuestTile(
                      '10 Doğru Yap',
                      '${min(todayCorrect, 10)}/10',
                      q3Done,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: (doneDailyCount / 3).clamp(0.06, 1.0),
                        minHeight: 12,
                        backgroundColor: const Color(0xFFE6D5B8),
                        valueColor: const AlwaysStoppedAnimation(Color(0xFFF59E0B)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: (allDailyDone && !dailyChestClaimed)
                        ? onClaimDailyChest
                        : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: dailyChestClaimed
                            ? const Color(0xFFDCFCE7)
                            : (allDailyDone
                                ? const Color(0xFFF59E0B)
                                : const Color(0xFFE6D5B8)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border(
                          bottom: BorderSide(
                            color: dailyChestClaimed
                                ? const Color(0xFF16A34A)
                                : (allDailyDone
                                    ? const Color(0xFFB45309)
                                    : const Color(0xFFB08968)),
                            width: 3,
                          ),
                        ),
                      ),
                      child: Text(
                        dailyChestClaimed
                            ? '✅ Alındı'
                            : (allDailyDone ? '🎁 +50 ⭐ Al!' : '🔒 Sandık'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: dailyChestClaimed
                              ? const Color(0xFF15803D)
                              : (allDailyDone
                                  ? const Color(0xFF451A03)
                                  : const Color(0xFF7F4F24)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // OKYANUS & 6 ADA HARİTASI
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF38BDF8),
                Color(0xFF0EA5E9),
                Color(0xFF0284C7),
                Color(0xFF0369A1),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFFD4A373), width: 4),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0C4A6E).withAlpha(65),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Okyanus dalgaları ve kesikli hazine yolu
              Positioned.fill(
                child: CustomPaint(
                  painter: _OceanPathPainter(count: reversedIslands.length),
                ),
              ),
              Column(
                children: List.generate(reversedIslands.length, (revIdx) {
                  final isl = reversedIslands[revIdx];
                  final origIdx = _islands.length - 1 - revIdx;
                  final completed = _isCompleted(isl);
                  final isCurrent = origIdx == activeIndex && !completed;
                  final unlocked = completed || isCurrent || origIdx < activeIndex;
                  final claimed = claimedRewards.contains(isl.id);
                  final alignRight = revIdx.isOdd;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Align(
                      alignment:
                          alignRight ? Alignment.centerRight : Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: 0.84,
                        child: _buildIslandCard(
                          context: context,
                          isl: isl,
                          unlocked: unlocked,
                          completed: completed,
                          isCurrent: isCurrent,
                          claimed: claimed,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildIslandCard({
    required BuildContext context,
    required _IslandDef isl,
    required bool unlocked,
    required bool completed,
    required bool isCurrent,
    required bool claimed,
  }) {
    final prog = _islandProgress(isl);
    final bgColor = unlocked ? const Color(0xFFFFFBF2) : const Color(0xFFE2E8F0);
    final borderCol = isCurrent
        ? const Color(0xFFF59E0B)
        : (completed ? const Color(0xFF16A34A) : const Color(0xFF94A3B8));

    return GestureDetector(
      onTap: unlocked
          ? () {
              if (completed && !claimed) {
                onClaimIslandReward(isl.id, isl.rewardStars);
              } else {
                onStartIslandQuiz(
                  '${isl.emoji} ${isl.name} ($grade. Sınıf)',
                  isl.category,
                  10,
                );
              }
            }
          : () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  duration: const Duration(milliseconds: 1400),
                  content: Text(
                    '🔒 Önceki adaları tamamlayarak ${isl.name} bölgesini aç!',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              );
            },
      child: Opacity(
        opacity: unlocked ? 1.0 : 0.72,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borderCol, width: isCurrent ? 3 : 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(45),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              // Ada ikonu
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: unlocked ? isl.landColor : const Color(0xFFCBD5E1),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: unlocked ? isl.borderColor : const Color(0xFF64748B),
                    width: 3,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  unlocked ? isl.emoji : '🔒',
                  style: const TextStyle(fontSize: 26),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${isl.number}.${isl.name}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        if (isCurrent)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF08A),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFF59E0B)),
                            ),
                            child: const Text(
                              '🧭 BURADASIN',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isl.missionText,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: prog.clamp(0.04, 1.0),
                        minHeight: 7,
                        backgroundColor: Colors.black12,
                        valueColor: AlwaysStoppedAnimation(
                          completed ? const Color(0xFF16A34A) : isl.borderColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '+${isl.rewardStars} ⭐ Ödül',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFD97706),
                          ),
                        ),
                        if (completed && !claimed)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF16A34A),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Text(
                              '🎁 Ödülü Al!',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          )
                        else if (completed && claimed)
                          const Text(
                            '✅ TAMAMLANDI',
                            style: TextStyle(
                              color: Color(0xFF16A34A),
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          )
                        else if (unlocked)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: isl.borderColor,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Text(
                              'Keşfet →',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          )
                        else
                          const Text(
                            '🔒 Kilitli',
                            style: TextStyle(
                              color: Colors.black45,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dailyQuestTile(String title, String val, bool done) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFDCFCE7) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: done ? const Color(0xFF16A34A) : const Color(0xFFE6D5B8),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Text(
            done ? '✅' : '🎯',
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: Color(0xFF451A03),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            val,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: done ? const Color(0xFF15803D) : const Color(0xFFD97706),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _OceanPathPainter extends CustomPainter {
  final int count;
  _OceanPathPainter({required this.count});

  @override
  void paint(Canvas canvas, Size size) {
    // Yumuşak okyanus dalgaları
    final wavePaint = Paint()
      ..color = Colors.white.withAlpha(35)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (double y = 30; y < size.height; y += 90) {
      final path = Path()
        ..moveTo(16, y)
        ..quadraticBezierTo(36, y - 8, 56, y)
        ..quadraticBezierTo(76, y + 8, 96, y);
      canvas.drawPath(path, wavePaint);

      final path2 = Path()
        ..moveTo(size.width - 106, y + 40)
        ..quadraticBezierTo(size.width - 86, y + 32, size.width - 66, y + 40)
        ..quadraticBezierTo(size.width - 46, y + 48, size.width - 26, y + 40);
      canvas.drawPath(path2, wavePaint);
    }

    // Adaları bağlayan kesikli hazine yolu
    if (count < 2) return;
    final stepY = size.height / count;
    final dashPaint = Paint()
      ..color = const Color(0xFFFEF3C7).withAlpha(200)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < count - 1; i++) {
      final x1 = i.isEven ? size.width * 0.32 : size.width * 0.68;
      final y1 = stepY * i + stepY * 0.5;
      final x2 = (i + 1).isEven ? size.width * 0.32 : size.width * 0.68;
      final y2 = stepY * (i + 1) + stepY * 0.5;

      const segments = 9;
      for (int s = 0; s < segments; s += 2) {
        final t1 = s / segments;
        final t2 = min(1.0, (s + 1) / segments);
        final p1 = Offset(x1 + (x2 - x1) * t1, y1 + (y2 - y1) * t1);
        final p2 = Offset(x1 + (x2 - x1) * t2, y1 + (y2 - y1) * t2);
        canvas.drawLine(p1, p2, dashPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OceanPathPainter oldDelegate) =>
      oldDelegate.count != count;
}
