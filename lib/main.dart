import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'engine/question_engine.dart';
import 'models/bilsem_models.dart';
import 'screens/avatar_shop_screen.dart';
import 'screens/lesson_screen.dart';
import 'screens/mining_game_screen.dart';
import 'screens/quiz_screen.dart';
import 'screens/solution_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BilsemKasifiApp());
}

class BilsemKasifiApp extends StatelessWidget {
  const BilsemKasifiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BİLSEM Kaşifi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2EC4B6),
        scaffoldBackgroundColor: const Color(0xFFF6F9FC),
      ),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: const TextScaler.linear(1.22)),
          child: child!,
        );
      },
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const int _gameCooldownMs = 3 * 60 * 60 * 1000; // 3 saat
  static const int _gameRequiredQuestions = 40;
  static const String _kWinStart = 'mine3d_window_start_ms';
  static const String _kRemSec = 'mine3d_remaining_sec';
  static const String _kCycleSolved = 'mine3d_cycle_solved';

  int _tab = 0;
  int _grade = 1;
  int _stars = 0;
  int _totalCorrect = 0;
  int _totalAnswered = 0;
  int _totalSeconds = 0;
  bool _soundEnabled = true;

  int _cycleSolved = 0;
  int _cycleWindowStartMs = 0;
  String _activeTestTitle = 'Genel Çalışma';

  String _selectedAvatar = 'mascot';
  String _selectedHat = 'hat_none';
  String _selectedGlasses = 'gl_none';
  String _selectedFrame = 'fr_none';
  Set<String> _unlockedAvatars = {'mascot'};
  Set<String> _unlockedGears = {'hat_none', 'gl_none', 'fr_none'};

  final Map<String, Set<int>> _solvedMap = {};
  final Map<String, int> _catCorrect = {};
  final Map<String, int> _catTotal = {};
  final Map<String, Map<String, dynamic>> _dailyLogs = {};
  List<MistakeRecord> _mistakes = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  String _key(int grade, QuestionCategory cat) => '${grade}_${cat.index}';

  String _todayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  String _formatDateLabel(String dateKey) {
    final today = _todayKey();
    if (dateKey == today) return 'Bugün';
    final yesterdayDt = DateTime.now().subtract(const Duration(days: 1));
    final yKey =
        '${yesterdayDt.year}-${yesterdayDt.month.toString().padLeft(2, '0')}-${yesterdayDt.day.toString().padLeft(2, '0')}';
    if (dateKey == yKey) return 'Dün';
    final parts = dateKey.split('-');
    if (parts.length == 3) return '${parts[2]}.${parts[1]}.${parts[0]}';
    return dateKey;
  }

  Future<void> _syncGameCycle(SharedPreferences p) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    int start = p.getInt(_kWinStart) ?? 0;
    int solved = p.getInt(_kCycleSolved) ?? 0;

    if (start == 0 || (now - start) >= _gameCooldownMs) {
      start = now;
      solved = 0;
      await p.setInt(_kWinStart, start);
      await p.setInt(_kCycleSolved, 0);
      await p.setInt(_kRemSec, 10 * 60);
    }

    _cycleWindowStartMs = start;
    _cycleSolved = solved;
  }

  Future<void> _loadData() async {
    final p = await SharedPreferences.getInstance();
    await _syncGameCycle(p);
    setState(() {
      _grade = p.getInt('grade') ?? 1;
      _stars = p.getInt('stars') ?? 0;
      _totalCorrect = p.getInt('totalCorrect') ?? 0;
      _totalAnswered = p.getInt('totalAnswered') ?? 0;
      _totalSeconds = p.getInt('totalSeconds') ?? 0;
      _soundEnabled = p.getBool('soundEnabled') ?? true;
      _selectedAvatar = p.getString('selectedAvatar') ?? 'mascot';
      _selectedHat = p.getString('selectedHat') ?? 'hat_none';
      _selectedGlasses = p.getString('selectedGlasses') ?? 'gl_none';
      _selectedFrame = p.getString('selectedFrame') ?? 'fr_none';
      _unlockedAvatars = (p.getStringList('unlockedAvatars') ?? ['mascot']).toSet();
      _unlockedGears = (p.getStringList('unlockedGears') ?? ['hat_none', 'gl_none', 'fr_none']).toSet();

      final solvedStr = p.getString('solvedMap');
      if (solvedStr != null) {
        final raw = jsonDecode(solvedStr) as Map<String, dynamic>;
        raw.forEach((k, v) {
          _solvedMap[k] = (v as List).map((e) => e as int).toSet();
        });
      }

      final cCorr = p.getString('catCorrect');
      if (cCorr != null) {
        (jsonDecode(cCorr) as Map<String, dynamic>)
            .forEach((k, v) => _catCorrect[k] = v as int);
      }

      final cTot = p.getString('catTotal');
      if (cTot != null) {
        (jsonDecode(cTot) as Map<String, dynamic>)
            .forEach((k, v) => _catTotal[k] = v as int);
      }

      final dStr = p.getString('dailyLogs');
      if (dStr != null) {
        final raw = jsonDecode(dStr) as Map<String, dynamic>;
        raw.forEach((k, v) {
          _dailyLogs[k] = Map<String, dynamic>.from(v as Map);
        });
      }

      final mStr = p.getString('mistakes');
      if (mStr != null) {
        _mistakes = (jsonDecode(mStr) as List)
            .map((e) => MistakeRecord.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    });
  }

  Future<void> _saveData() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('grade', _grade);
    await p.setInt('stars', _stars);
    await p.setInt('totalCorrect', _totalCorrect);
    await p.setInt('totalAnswered', _totalAnswered);
    await p.setInt('totalSeconds', _totalSeconds);
    await p.setBool('soundEnabled', _soundEnabled);
    await p.setString('selectedAvatar', _selectedAvatar);
    await p.setString('selectedHat', _selectedHat);
    await p.setString('selectedGlasses', _selectedGlasses);
    await p.setString('selectedFrame', _selectedFrame);
    await p.setStringList('unlockedAvatars', _unlockedAvatars.toList());
    await p.setStringList('unlockedGears', _unlockedGears.toList());
    await p.setInt(_kWinStart, _cycleWindowStartMs);
    await p.setInt(_kCycleSolved, _cycleSolved);

    final sEnc = _solvedMap.map((k, v) => MapEntry(k, v.toList()));
    await p.setString('solvedMap', jsonEncode(sEnc));
    await p.setString('catCorrect', jsonEncode(_catCorrect));
    await p.setString('catTotal', jsonEncode(_catTotal));
    await p.setString('dailyLogs', jsonEncode(_dailyLogs));
    await p.setString(
      'mistakes',
      jsonEncode(_mistakes.map((e) => e.toJson()).toList()),
    );
  }

  int _solvedCount(QuestionCategory cat) =>
      _solvedMap[_key(_grade, cat)]?.length ?? 0;

  int _catAccuracy(QuestionCategory cat) {
    final k = _key(_grade, cat);
    final tot = _catTotal[k] ?? 0;
    if (tot == 0) return 0;
    return (((_catCorrect[k] ?? 0) / tot) * 100).round();
  }

  void _earnBonusStars(int amount) {
    setState(() => _stars += amount);
    _saveData();
  }

  void _onAnswered(
    BilsemQuestion q,
    bool isCorrect,
    int chosenIndex,
    int elapsedSec, {
    bool countForGameUnlock = true,
  }) {
    final k = _key(q.grade, q.category);
    final now = DateTime.now().millisecondsSinceEpoch;
    final dayKey = _todayKey();
    bool cycleReset = false;

    setState(() {
      _totalAnswered++;
      _totalSeconds += elapsedSec;
      _catTotal[k] = (_catTotal[k] ?? 0) + 1;
      _solvedMap.putIfAbsent(k, () => <int>{}).add(q.id);

      // Günlük Rapor kaydı
      final dayData = _dailyLogs.putIfAbsent(
        dayKey,
        () => <String, dynamic>{
          'total': 0,
          'correct': 0,
          'seconds': 0,
          'tests': <String, dynamic>{},
        },
      );
      dayData['total'] = (dayData['total'] as int? ?? 0) + 1;
      if (isCorrect) {
        dayData['correct'] = (dayData['correct'] as int? ?? 0) + 1;
      }
      dayData['seconds'] = (dayData['seconds'] as int? ?? 0) + elapsedSec;
      final testsMap = Map<String, dynamic>.from(
        (dayData['tests'] as Map?) ?? <String, dynamic>{},
      );
      testsMap[_activeTestTitle] = (testsMap[_activeTestTitle] as int? ?? 0) + 1;
      dayData['tests'] = testsMap;

      if (countForGameUnlock) {
        if (_cycleWindowStartMs == 0 || (now - _cycleWindowStartMs) >= _gameCooldownMs) {
          _cycleWindowStartMs = now;
          _cycleSolved = 0;
          cycleReset = true;
        }
        _cycleSolved++;
      }

      if (isCorrect) {
        _totalCorrect++;
        _stars += 10;
        _catCorrect[k] = (_catCorrect[k] ?? 0) + 1;
        _mistakes.removeWhere((m) =>
            m.grade == q.grade &&
            m.categoryIndex == q.category.index &&
            m.questionId == q.id);
      } else {
        _mistakes.removeWhere((m) =>
            m.grade == q.grade &&
            m.categoryIndex == q.category.index &&
            m.questionId == q.id);
        _mistakes.insert(
          0,
          MistakeRecord(
            grade: q.grade,
            categoryIndex: q.category.index,
            questionId: q.id,
            chosenIndex: chosenIndex,
          ),
        );
      }
    });

    _saveData();
    if (cycleReset) {
      SharedPreferences.getInstance().then((p) => p.setInt(_kRemSec, 10 * 60));
    }
  }

  void _openShop() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AvatarShopScreen(
          stars: _stars,
          selectedAvatar: _selectedAvatar,
          selectedHat: _selectedHat,
          selectedGlasses: _selectedGlasses,
          selectedFrame: _selectedFrame,
          unlockedAvatars: _unlockedAvatars,
          unlockedGears: _unlockedGears,
          onBuyAvatar: (item) {
            setState(() {
              _stars -= item.price;
              _unlockedAvatars.add(item.id);
              _selectedAvatar = item.id;
            });
            _saveData();
          },
          onSelectAvatar: (id) {
            setState(() => _selectedAvatar = id);
            _saveData();
          },
          onBuyGear: (item) {
            setState(() {
              _stars -= item.price;
              _unlockedGears.add(item.id);
              if (item.slot == GearSlot.hat) _selectedHat = item.id;
              if (item.slot == GearSlot.glasses) _selectedGlasses = item.id;
              if (item.slot == GearSlot.frame) _selectedFrame = item.id;
            });
            _saveData();
          },
          onSelectGear: (slot, id) {
            setState(() {
              if (slot == GearSlot.hat) _selectedHat = id;
              if (slot == GearSlot.glasses) _selectedGlasses = id;
              if (slot == GearSlot.frame) _selectedFrame = id;
            });
            _saveData();
          },
        ),
      ),
    );
  }

  Future<void> _openMiningGame() async {
    _activeTestTitle = '⛏️ 3D Blok Madeni';
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MiningGameScreen(
          grade: _grade,
          soundEnabled: _soundEnabled,
          onAnswered: (q, ok, chosen, sec) =>
              _onAnswered(q, ok, chosen, sec, countForGameUnlock: false),
          onEarnStars: _earnBonusStars,
        ),
      ),
    );
    final p = await SharedPreferences.getInstance();
    await _syncGameCycle(p);
    if (mounted) setState(() {});
  }

  void _startQuiz({
    required String title,
    QuestionCategory? category,
    int count = 10,
    bool isExamMode = false,
  }) {
    _activeTestTitle = title;
    final questions = <BilsemQuestion>[];
    final usedByCat = <int, Set<int>>{};

    for (int i = 0; i < count; i++) {
      final cat = category ??
          QuestionCategory.values[i % QuestionCategory.values.length];
      final k = _key(_grade, cat);
      final solved = _solvedMap[k] ?? const <int>{};
      final excluded = usedByCat.putIfAbsent(cat.index, () => <int>{});
      final qId = QuestionEngine.pickUnsolvedForSlot(
        solvedIds: solved,
        slotIndex: i,
        totalCount: count,
        excludeIds: excluded,
      );
      excluded.add(qId);
      questions.add(
        QuestionEngine.generate(grade: _grade, category: cat, questionId: qId),
      );
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          title: title,
          questions: questions,
          isExamMode: isExamMode,
          soundEnabled: _soundEnabled,
          onAnswered: _onAnswered,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHome(),
      _buildMistakes(),
      _buildBadges(),
      _buildParent(),
    ];

    return Scaffold(
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_rounded),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _mistakes.isNotEmpty,
              label: Text('${_mistakes.length}'),
              child: const Icon(Icons.menu_book_rounded),
            ),
            label: 'Hata Defteri',
          ),
          const NavigationDestination(
            icon: Icon(Icons.emoji_events_rounded),
            label: 'Rozetler',
          ),
          const NavigationDestination(
            icon: Icon(Icons.insights_rounded),
            label: 'Veli Paneli',
          ),
        ],
      ),
    );
  }

  Widget _buildHome() {
    final isWide = MediaQuery.of(context).size.width > 600;
    final gameUnlocked = _cycleSolved >= _gameRequiredQuestions;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2EC4B6), Color(0xFF20A4F3)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: _openShop,
                child: AvatarBadge(
                  avatarId: _selectedAvatar,
                  hatId: _selectedHat,
                  glassesId: _selectedGlasses,
                  frameId: _selectedFrame,
                  size: 64,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('BİLSEM Kaşifi',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text('⭐ $_stars Yıldız  •  $_totalCorrect Doğru',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  _soundEnabled
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_rounded,
                  color: Colors.white,
                ),
                onPressed: () {
                  setState(() => _soundEnabled = !_soundEnabled);
                  _saveData();
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 1, label: Text('1. Sınıf')),
            ButtonSegment(value: 2, label: Text('2. Sınıf')),
            ButtonSegment(value: 3, label: Text('3. Sınıf')),
          ],
          selected: {_grade},
          onSelectionChanged: (s) {
            setState(() => _grade = s.first);
            _saveData();
          },
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _modeBtn(
                '⚡ Günlük Karma',
                const Color(0xFFFF785A),
                () => _startQuiz(title: 'Günlük Karma ($_grade. Sınıf)', count: 9),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _modeBtn(
                '📝 Deneme Sınavı',
                const Color(0xFF7B61FF),
                () => _startQuiz(
                  title: 'Gerçek Deneme Sınavı',
                  count: 15,
                  isExamMode: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _modeBtn(
                gameUnlocked
                    ? '⛏️ Blok Madeni'
                    : '🔒 Maden ($_cycleSolved/$_gameRequiredQuestions)',
                gameUnlocked ? const Color(0xFF0EA5E9) : const Color(0xFF64748B),
                _openMiningGame,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _modeBtn(
                '🛍️ Avatar Pazarı',
                const Color(0xFFF59E0B),
                _openShop,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text('9 BİLSEM Alanı',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: QuestionCategory.values.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: isWide ? 3 : 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: isWide ? 1.35 : 1.05,
          ),
          itemBuilder: (_, i) {
            final cat = QuestionCategory.values[i];
            final solved = _solvedCount(cat);
            return GestureDetector(
              onTap: () => _startQuiz(
                title: '${cat.title} ($_grade. Sınıf)',
                category: cat,
                count: 10,
              ),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cat.bgColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _catIcon(cat),
                        Text('$solved/1000',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: cat.accentColor)),
                      ],
                    ),
                    Text(cat.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w900)),
                    SizedBox(
                      height: 30,
                      child: FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          backgroundColor: Colors.white.withAlpha(200),
                          foregroundColor: cat.accentColor,
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => LessonScreen(
                                category: cat,
                                onStartPractice: () => _startQuiz(
                                  title: '${cat.title} ($_grade. Sınıf)',
                                  category: cat,
                                  count: 10,
                                ),
                              ),
                            ),
                          );
                        },
                        child: const Text('📖 Konu',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildMistakes() {
    if (_mistakes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Image.asset('icon.png', width: 90, height: 90),
              ),
              const SizedBox(height: 14),
              const Text('Hata Defterin Tertemiz! 🎉',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              const Text(
                'Yanlış yaptığın sorular burada toplanır; adım adım çözümüne bakıp tekrar çözebilirsin.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Hata Defteri (${_mistakes.length})',
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            FilledButton.tonal(
              onPressed: () {
                _activeTestTitle = 'Hata Defteri Tekrarı';
                final qs = _mistakes.take(10).map((m) {
                  return QuestionEngine.generate(
                    grade: m.grade,
                    category: QuestionCategory.values[m.categoryIndex],
                    questionId: m.questionId,
                  );
                }).toList();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => QuizScreen(
                      title: 'Yanlışları Tekrar Çöz',
                      questions: qs,
                      soundEnabled: _soundEnabled,
                      onAnswered: _onAnswered,
                    ),
                  ),
                );
              },
              child: const Text('Tümünü Çöz'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._mistakes.map((m) {
          final cat = QuestionCategory.values[m.categoryIndex];
          final q = QuestionEngine.generate(
            grade: m.grade,
            category: cat,
            questionId: m.questionId,
          );
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: cat.bgColor,
                child: _catIcon(cat),
              ),
              title: Text('${cat.title} • ${m.grade}. Sınıf',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(QuestionEngine.levelTag(q.level)),
              trailing: TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SolutionScreen(
                        question: q,
                        chosenIndex: m.chosenIndex,
                      ),
                    ),
                  );
                },
                child: const Text('Çözüm →',
                    style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBadges() {
    final badges = [
      ('🌱 İlk Adım', 'İlk 10 soruyu çöz', _totalAnswered >= 10),
      ('⭐ Yıldız Avcısı', '500 Yıldıza ulaş', _stars >= 500),
      (
        '🧩 Matris Ustası',
        '20 Matris sorusu çöz',
        _solvedCount(QuestionCategory.matrix) >= 20
      ),
      (
        '🧊 Küp Kaşifi',
        '20 Küp Sayma sorusu çöz',
        _solvedCount(QuestionCategory.cubeCounting) >= 20
      ),
      (
        '🔐 Şifre Kırıcı',
        '15 Şifreleme sorusu çöz',
        _solvedCount(QuestionCategory.cipher) >= 15
      ),
      ('👑 BİLSEM Efsanesi', '100 doğru cevaba ulaş', _totalCorrect >= 100),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Kazanılan Rozetler',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        ...badges.map((b) {
          final unlocked = b.$3;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: unlocked ? Colors.white : Colors.grey.shade200,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: unlocked ? const Color(0xFFFFB703) : Colors.transparent,
                width: 2,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  unlocked ? Icons.verified_rounded : Icons.lock_rounded,
                  color: unlocked ? const Color(0xFFFFB703) : Colors.grey,
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.$1,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w900)),
                      Text(b.$2,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black54)),
                    ],
                  ),
                ),
                Text(
                  unlocked ? 'AÇIK' : 'KİLİTLİ',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: unlocked ? const Color(0xFF2ECC71) : Colors.grey,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildParent() {
    final avgSec = _totalAnswered == 0
        ? 0
        : (_totalSeconds / _totalAnswered).round();
    final acc = _totalAnswered == 0
        ? 0
        : ((_totalCorrect / _totalAnswered) * 100).round();

    final todayKey = _todayKey();
    final todayLog = _dailyLogs[todayKey];
    final todayTotal = todayLog?['total'] as int? ?? 0;
    final todayCorrect = todayLog?['correct'] as int? ?? 0;
    final todayAcc =
        todayTotal == 0 ? 0 : ((todayCorrect / todayTotal) * 100).round();
    final todayTests = Map<String, dynamic>.from(
      (todayLog?['tests'] as Map?) ?? <String, dynamic>{},
    );

    final sortedDays = _dailyLogs.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Veli Takip Paneli',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _statCard('Genel Başarı', '%$acc')),
            const SizedBox(width: 10),
            Expanded(child: _statCard('Ort. Süre', '${avgSec} sn')),
            const SizedBox(width: 10),
            Expanded(child: _statCard('Toplam Soru', '$_totalAnswered')),
          ],
        ),
        const SizedBox(height: 14),
        // BUGÜNÜN RAPORU
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF2EC4B6).withAlpha(80), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('📅 Bugünün Raporu',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2FE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$todayTotal Soru • %$todayAcc',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0369A1),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (todayTotal == 0)
                const Text(
                  'Bugün henüz soru çözülmedi.',
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                )
              else ...[
                Text(
                  '✅ $todayCorrect Doğru   •   ❌ ${todayTotal - todayCorrect} Yanlış',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                ...todayTests.entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '• ${e.key}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            '${e.value} soru',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF2EC4B6),
                            ),
                          ),
                        ],
                      ),
                    )),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // GÜN GÜN KARŞILAŞTIRMALI İLERLEME
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('📈 Gün Gün Karşılaştırma',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              if (sortedDays.isEmpty)
                const Text(
                  'Günlük kayıtlar soru çözüldükçe burada karşılaştırmalı olarak görünecek.',
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                )
              else
                ...List.generate(
                  sortedDays.length > 10 ? 10 : sortedDays.length,
                  (idx) {
                    final dKey = sortedDays[idx];
                    final dLog = _dailyLogs[dKey]!;
                    final dTot = dLog['total'] as int? ?? 0;
                    final dCor = dLog['correct'] as int? ?? 0;
                    final dAcc = dTot == 0 ? 0 : ((dCor / dTot) * 100).round();

                    String diffText = '';
                    Color diffColor = Colors.black45;
                    if (idx + 1 < sortedDays.length) {
                      final prevLog = _dailyLogs[sortedDays[idx + 1]]!;
                      final pTot = prevLog['total'] as int? ?? 0;
                      final pCor = prevLog['correct'] as int? ?? 0;
                      final pAcc = pTot == 0 ? 0 : ((pCor / pTot) * 100).round();
                      final diff = dAcc - pAcc;
                      if (diff > 0) {
                        diffText = '▲ +%$diff';
                        diffColor = const Color(0xFF16A34A);
                      } else if (diff < 0) {
                        diffText = '▼ %$diff';
                        diffColor = const Color(0xFFEF4444);
                      } else {
                        diffText = '● Aynı';
                      }
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _formatDateLabel(dKey),
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                              ),
                              Row(
                                children: [
                                  Text(
                                    '$dTot soru • %$dAcc',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                                  ),
                                  if (diffText.isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      diffText,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        color: diffColor,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: (dAcc / 100).clamp(0.05, 1.0),
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(6),
                            backgroundColor: Colors.grey.shade200,
                            valueColor: const AlwaysStoppedAnimation(Color(0xFF20A4F3)),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$_grade. Sınıf Konu Analizi',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              ...QuestionCategory.values.map((cat) {
                final a = _catAccuracy(cat);
                final s = _solvedCount(cat);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(cat.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          Text('%$a ($s soru)',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: (a / 100).clamp(0.05, 1.0),
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(6),
                        valueColor: AlwaysStoppedAnimation(cat.accentColor),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFFF595E),
            side: const BorderSide(color: Color(0xFFFF595E)),
          ),
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('Tüm İlerlemeyi Sıfırla'),
          onPressed: () async {
            final p = await SharedPreferences.getInstance();
            await p.clear();
            setState(() {
              _stars = 0;
              _totalCorrect = 0;
              _totalAnswered = 0;
              _totalSeconds = 0;
              _cycleSolved = 0;
              _cycleWindowStartMs = 0;
              _selectedAvatar = 'mascot';
              _selectedHat = 'hat_none';
              _selectedGlasses = 'gl_none';
              _selectedFrame = 'fr_none';
              _unlockedAvatars = {'mascot'};
              _unlockedGears = {'hat_none', 'gl_none', 'fr_none'};
              _solvedMap.clear();
              _catCorrect.clear();
              _catTotal.clear();
              _dailyLogs.clear();
              _mistakes.clear();
            });
          },
        ),
      ],
    );
  }

  Widget _statCard(String label, String val) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(val,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(fontSize: 11, color: Colors.black54)),
        ],
      ),
    );
  }

  Widget _modeBtn(String title, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
        ),
        alignment: Alignment.center,
        child: Text(title,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 14)),
      ),
    );
  }

  Widget _catIcon(QuestionCategory cat) {
    switch (cat) {
      case QuestionCategory.pattern:
        return Icon(Icons.auto_awesome_mosaic_rounded, color: cat.accentColor);
      case QuestionCategory.matrix:
        return Icon(Icons.grid_view_rounded, color: cat.accentColor);
      case QuestionCategory.oddOneOut:
        return Icon(Icons.star_rounded, color: cat.accentColor);
      case QuestionCategory.numberSeries:
        return Text('123',
            style:
                TextStyle(fontWeight: FontWeight.w900, color: cat.accentColor));
      case QuestionCategory.cubeCounting:
        return Icon(Icons.view_in_ar_rounded, color: cat.accentColor);
      case QuestionCategory.memory:
        return Icon(Icons.visibility_rounded, color: cat.accentColor);
      case QuestionCategory.cipher:
        return Icon(Icons.vpn_key_rounded, color: cat.accentColor);
      case QuestionCategory.symmetry:
        return Icon(Icons.flip_rounded, color: cat.accentColor);
      case QuestionCategory.wholePart:
        return Icon(Icons.extension_rounded, color: cat.accentColor);
    }
  }
}
