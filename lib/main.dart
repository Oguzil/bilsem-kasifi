import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'engine/question_engine.dart';
import 'models/bilsem_models.dart';
import 'screens/avatar_shop_screen.dart';
import 'screens/lesson_screen.dart';
import 'screens/maze_path_screen.dart';
import 'screens/mining_game_screen.dart';
import 'screens/quiz_screen.dart';
import 'screens/sequence_memory_screen.dart';
import 'screens/solution_screen.dart';
import 'screens/treasure_map_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BilsemIncisiApp());
}

class BilsemIncisiApp extends StatelessWidget {
  const BilsemIncisiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bilsem İncisi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0A7E8C),
        scaffoldBackgroundColor: const Color(0xFF061B2B),
      ),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: const TextScaler.linear(1.04)),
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
  static const int _gameCooldownMs = 3 * 60 * 60 * 1000;
  static const int _gameRequiredQuestions = 40;
  static const String _kWinStart = 'mine3d_window_start_ms';
  static const String _kRemSec = 'mine3d_remaining_sec';
  static const String _kCycleSolved = 'mine3d_cycle_solved';

  static const String _bannerAsset = 'assets/ui/ocean_banner.png';
  static const String _pearlKarmaAsset = 'assets/ui/pearl_karma_bg.png';
  static const String _reefMapAsset = 'assets/ui/reef_map_bg.png';

  int _tab = 0;
  int _grade = 1;
  int _stars = 0;
  int _totalCorrect = 0;
  int _totalAnswered = 0;
  int _totalSeconds = 0;
  bool _soundEnabled = true;

  String _playerName = '';
  String _playerGender = ''; // 'girl' | 'boy'
  String? _speechBubble;
  bool _onboardingShown = false;

  int _cycleSolved = 0;
  int _cycleWindowStartMs = 0;
  String _activeTestTitle = 'Derinlik Çalışması';
  int _sessionAnswered = 0;
  int _sessionCorrect = 0;

  String _selectedAvatar = 'mascot';
  String _selectedHat = 'hat_none';
  String _selectedGlasses = 'gl_none';
  String _selectedFrame = 'fr_none';
  Set<String> _unlockedAvatars = {'mascot'};
  Set<String> _unlockedGears = {'hat_none', 'gl_none', 'fr_none'};
  Set<String> _claimedMapRewards = {};
  String _lastDailyChestDate = '';
  String _lastDiscoverDate = '';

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

  String get _displayName =>
      _playerName.trim().isEmpty ? 'Kaşif' : _playerName.trim();

  String _key(int grade, QuestionCategory cat) => '${grade}_${cat.index}';

  String _todayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  (String, String, QuestionCategory) _todayDiscoverCard() {
    const cards = [
      (
        'Mercan Satır-Sütun Eleme',
        'Matris sorularında önce satırda eksik şekli, sonra sütunda eksik rengi bulursan süreden kazanırsın.',
        QuestionCategory.matrix,
      ),
      (
        'Batık Küp Haritası',
        'Küp saymada kulelerin yüksekliğini karıştırmamak için her sütunu zihninde tabana indir.',
        QuestionCategory.cubeCounting,
      ),
      (
        'Su Yüzeyi Yansıması',
        'Simetride aynaya en yakın uç yansımada da en yakın kalır; yukarı-aşağı yönü değişmez.',
        QuestionCategory.symmetry,
      ),
      (
        'İnci Terazisi Kuralı',
        'Terazi sorularında ilk eşitliği ikinci terazideki sembolün yerine yazarak tek bilinmeyene in.',
        QuestionCategory.balanceScale,
      ),
      (
        'İki Akıntı Şeridi',
        'Domino dizilerinde üst ve alt noktaları tek bir taş gibi değil, iki ayrı örüntü gibi oku.',
        QuestionCategory.domino,
      ),
      (
        'Dalga Farkı',
        'Sayı dizilerinde artış sabit değilse farkların dizisine (+1, +2, +3...) bak.',
        QuestionCategory.numberSeries,
      ),
    ];
    final now = DateTime.now();
    final daySeed = now.year * 372 + now.month * 31 + now.day;
    return cards[daySeed % cards.length];
  }

  int get _streakDays {
    if (_dailyLogs.isEmpty) return 0;
    int streak = 0;
    DateTime cursor = DateTime.now();
    for (int i = 0; i < 365; i++) {
      final k =
          '${cursor.year}-${cursor.month.toString().padLeft(2, '0')}-${cursor.day.toString().padLeft(2, '0')}';
      if (_dailyLogs.containsKey(k)) {
        streak++;
        cursor = cursor.subtract(const Duration(days: 1));
      } else if (i == 0) {
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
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
      _playerName = p.getString('playerName') ?? '';
      _playerGender = p.getString('playerGender') ?? '';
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
      _unlockedAvatars =
          (p.getStringList('unlockedAvatars') ?? ['mascot']).toSet();
      _unlockedGears =
          (p.getStringList('unlockedGears') ?? ['hat_none', 'gl_none', 'fr_none'])
              .toSet();
      _claimedMapRewards =
          (p.getStringList('claimedMapRewards') ?? []).toSet();
      _lastDailyChestDate = p.getString('lastDailyChestDate') ?? '';
      _lastDiscoverDate = p.getString('lastDiscoverDate') ?? '';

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

    if (_playerName.trim().isEmpty || _playerGender.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_onboardingShown) {
          _openOnboardingDialog();
        }
      });
    } else {
      setState(() {
        _speechBubble = 'Hazırsan $_displayName, yeni bir inci dalışına çıkalım!';
      });
    }
  }

  Future<void> _saveData() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('playerName', _playerName);
    await p.setString('playerGender', _playerGender);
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
    await p.setStringList('claimedMapRewards', _claimedMapRewards.toList());
    await p.setString('lastDailyChestDate', _lastDailyChestDate);
    await p.setString('lastDiscoverDate', _lastDiscoverDate);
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

  Future<void> _openOnboardingDialog() async {
    _onboardingShown = true;
    final controller = TextEditingController(text: _playerName);
    String tempGender = _playerGender.isEmpty ? 'girl' : _playerGender;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF0A2E44),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            '🦪 Bilsem İncisi\'ne Hoş Geldin',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sana nasıl seslenelim ve resifte hangi avatarlar görünsün?',
                style: TextStyle(color: Color(0xFFBAE6FD), fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'İsmin (ör. Derin, Ege)',
                  hintStyle: const TextStyle(color: Colors.white54),
                  filled: true,
                  fillColor: const Color(0xFF061B2B),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('👧 Kız'),
                      selected: tempGender == 'girl',
                      onSelected: (_) => setModalState(() => tempGender = 'girl'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('👦 Erkek'),
                      selected: tempGender == 'boy',
                      onSelected: (_) => setModalState(() => tempGender = 'boy'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () {
                final name = controller.text.trim();
                setState(() {
                  _playerName = name.isEmpty ? 'Kaşif' : name;
                  _playerGender = tempGender;
                  if (_selectedAvatar == 'mascot') {
                    _selectedAvatar = tempGender == 'boy'
                        ? 'boy_deep_diver'
                        : 'girl_pearl_diver';
                    _unlockedAvatars.add(_selectedAvatar);
                  }
                  _speechBubble =
                      'Hoş geldin $_displayName! İnciler seni bekliyor.';
                });
                _saveData();
                Navigator.pop(ctx);
              },
              child: const Text('Dalışa Başla'),
            ),
          ],
        ),
      ),
    );
  }

  int _solvedCount(QuestionCategory cat) =>
      _solvedMap[_key(_grade, cat)]?.length ?? 0;

  int _totalSolvedAcrossGrades(QuestionCategory cat) {
    int sum = 0;
    for (int g = 1; g <= 3; g++) {
      sum += _solvedMap[_key(g, cat)]?.length ?? 0;
    }
    return sum;
  }

  int _catAccuracy(QuestionCategory cat) {
    final k = _key(_grade, cat);
    final tot = _catTotal[k] ?? 0;
    if (tot == 0) return 0;
    return (((_catCorrect[k] ?? 0) / tot) * 100).round();
  }

  List<(String, String, List<QuestionCategory>, Color)> _cognitiveAxes() {
    return [
      (
        'Algı & Görsel Ayrım',
        'Örüntü, fark ve siluet seçimi',
        const [
          QuestionCategory.pattern,
          QuestionCategory.oddOneOut,
          QuestionCategory.shadow,
        ],
        const Color(0xFF38BDF8),
      ),
      (
        'Akıl Yürütme & İlişki',
        'Matris, analoji, terazi ve domino',
        const [
          QuestionCategory.matrix,
          QuestionCategory.analogy,
          QuestionCategory.balanceScale,
          QuestionCategory.domino,
        ],
        const Color(0xFF2DD4BF),
      ),
      (
        'Uzamsal & Döndürme',
        'Küp, üstten bakış, döndürme, simetri',
        const [
          QuestionCategory.cubeCounting,
          QuestionCategory.topView,
          QuestionCategory.rotation,
          QuestionCategory.symmetry,
          QuestionCategory.wholePart,
        ],
        const Color(0xFF60A5FA),
      ),
      (
        'Bellek & Dikkat',
        'Görsel sıra ve konum hatırlama',
        const [QuestionCategory.memory],
        const Color(0xFFF59E0B),
      ),
      (
        'Sayısal & Kodlama',
        'Sayı dizileri ve sembol şifreleme',
        const [QuestionCategory.numberSeries, QuestionCategory.cipher],
        const Color(0xFF34D399),
      ),
    ];
  }

  (int accuracy, int total) _axisStats(List<QuestionCategory> cats) {
    int correct = 0;
    int total = 0;
    for (final c in cats) {
      final k = _key(_grade, c);
      correct += _catCorrect[k] ?? 0;
      total += _catTotal[k] ?? 0;
    }
    if (total == 0) return (0, 0);
    return (((correct / total) * 100).round(), total);
  }

  void _earnBonusStars(int amount) {
    setState(() {
      _stars += amount;
      _speechBubble = 'Harika $_displayName! +$amount İnci daha topladın.';
    });
    _saveData();
  }

  void _claimIslandReward(String rewardId, int amount) {
    if (_claimedMapRewards.contains(rewardId)) return;
    setState(() {
      _claimedMapRewards.add(rewardId);
      _stars += amount;
      _speechBubble = 'Resif sandığı açıldı $_displayName! +$amount İnci!';
    });
    _saveData();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '🦪 Resif hazinesi açıldı! +$amount İnci kazandın!',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
    );
  }

  void _claimDailyChest() {
    final today = _todayKey();
    if (_lastDailyChestDate == today) return;
    setState(() {
      _lastDailyChestDate = today;
      _stars += 50;
      _speechBubble = 'Günlük sandık senin $_displayName! +50 İnci!';
    });
    _saveData();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          '🦪 Günlük İstiridye Sandığı açıldı! +50 İnci kazandın!',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
    );
  }

  void _claimDiscoverBonus() {
    final today = _todayKey();
    if (_lastDiscoverDate == today) return;
    setState(() {
      _lastDiscoverDate = today;
      _stars += 25;
      _speechBubble = 'Keşfet incisi cepte $_displayName! +25 İnci!';
    });
    _saveData();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          '🫧 Günlük Keşfet incisi toplandı! +25 İnci kazandın!',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
    );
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
      _sessionAnswered++;
      _totalSeconds += elapsedSec;
      _catTotal[k] = (_catTotal[k] ?? 0) + 1;
      _solvedMap.putIfAbsent(k, () => <int>{}).add(q.id);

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
        if (_cycleWindowStartMs == 0 ||
            (now - _cycleWindowStartMs) >= _gameCooldownMs) {
          _cycleWindowStartMs = now;
          _cycleSolved = 0;
          cycleReset = true;
        }
        _cycleSolved++;
      }

      if (isCorrect) {
        _totalCorrect++;
        _sessionCorrect++;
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

  void _updateSpeechAfterQuiz() {
    if (_sessionAnswered == 0) return;
    final ratio = _sessionCorrect / _sessionAnswered;
    final msg = ratio >= 0.85
        ? 'Aferin inci $_displayName, bu sınavda mükemmeldin!'
        : ratio >= 0.6
            ? 'Güzel dalıştı $_displayName, inciler birikiyor!'
            : 'Harika çabaydı $_displayName, Hata Defteri\'ne bir göz atalım.';
    setState(() => _speechBubble = msg);
  }

  void _openShop() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AvatarShopScreen(
          stars: _stars,
          playerGender: _playerGender,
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
    _activeTestTitle = '⛏️ Derinlik Madeni';
    _sessionAnswered = 0;
    _sessionCorrect = 0;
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
    _updateSpeechAfterQuiz();
    final p = await SharedPreferences.getInstance();
    await _syncGameCycle(p);
    if (mounted) setState(() {});
  }

  Future<void> _startQuiz({
    required String title,
    QuestionCategory? category,
    int count = 10,
    bool isExamMode = false,
  }) async {
    _activeTestTitle = title;
    _sessionAnswered = 0;
    _sessionCorrect = 0;
    final questions = <BilsemQuestion>[];
    final usedByCat = <int, Set<int>>{};

    for (int i = 0; i < count; i++) {
      final cat = category ??
          QuestionCategory.values[i % QuestionCategory.values.length];
      final k = _key(_grade, cat);
      final solved = _solvedMap[k] ?? const <int>{};
      final excluded = usedByCat.putIfAbsent(cat.index, () => <int>{});
      final catAcc = _catAccuracy(cat);
      final catTot = _catTotal[k] ?? 0;
      final qId = QuestionEngine.pickUnsolvedForSlot(
        solvedIds: solved,
        slotIndex: i,
        totalCount: count,
        excludeIds: excluded,
        categoryAccuracy: catAcc,
        categoryTotalAnswered: catTot,
      );
      excluded.add(qId);
      questions.add(
        QuestionEngine.generate(grade: _grade, category: cat, questionId: qId),
      );
    }

    await Navigator.push(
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
    _updateSpeechAfterQuiz();
  }

  Widget _oceanBackdrop({
    required String assetPath,
    required List<Color> gradientColors,
    int seed = 7,
  }) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              assetPath,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: gradientColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
            CustomPaint(painter: _OceanBubblesPainter(seed: seed)),
          ],
        ),
      ),
    );
  }

  Widget _buildMapTab() {
    final todayKey = _todayKey();
    final todayLog = _dailyLogs[todayKey];
    final todayTotal = todayLog?['total'] as int? ?? 0;
    final todayCorrect = todayLog?['correct'] as int? ?? 0;
    final discover = _todayDiscoverCard();
    final discoverClaimed = _lastDiscoverDate == todayKey;

    return Stack(
      children: [
        _oceanBackdrop(
          assetPath: _reefMapAsset,
          gradientColors: [
            const Color(0xFF061B2B).withAlpha(220),
            const Color(0xFF0D4F66).withAlpha(205),
            const Color(0xFF0A2E42).withAlpha(235),
          ],
          seed: 19,
        ),
        Column(
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF103E56), Color(0xFF155E75)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFF67E8F9).withAlpha(140),
                  width: 1.6,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '🫧 Günlük İnci Keşfi',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFE0F7FA),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDE68A).withAlpha(36),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: const Color(0xFFFDE68A).withAlpha(120)),
                        ),
                        child: Text(
                          discover.$3.title,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFFEF08A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${discover.$1}: ${discover.$2}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFCCFBF1),
                      height: 1.32,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                const Color(0xFFF5F3FF).withAlpha(235),
                            foregroundColor: const Color(0xFF0F172A),
                          ),
                          onPressed:
                              discoverClaimed ? null : _claimDiscoverBonus,
                          child: Text(
                            discoverClaimed
                                ? 'İnci Alındı ✓'
                                : '🫧 +25 İnci Al',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0EA5E9),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _startQuiz(
                            title: 'Keşfet: ${discover.$3.title}',
                            category: discover.$3,
                            count: 5,
                          ),
                          child: const Text(
                            '5 Soru Dalışı',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFF0C3547).withAlpha(220),
                        foregroundColor: const Color(0xFFE0F2FE),
                        side: BorderSide(
                            color: const Color(0xFF38BDF8).withAlpha(150)),
                      ),
                      icon: const Text('🧠'),
                      label: const Text(
                        'Sıra Hafıza',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w900),
                      ),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SequenceMemoryScreen(
                            grade: _grade,
                            onEarnStars: _earnBonusStars,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFF093B3A).withAlpha(220),
                        foregroundColor: const Color(0xFFCCFBF1),
                        side: BorderSide(
                            color: const Color(0xFF2DD4BF).withAlpha(150)),
                      ),
                      icon: const Text('🪸'),
                      label: const Text(
                        'Resif Labirenti',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w900),
                      ),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MazePathScreen(
                            grade: _grade,
                            onEarnStars: _earnBonusStars,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TreasureMapScreen(
                grade: _grade,
                stars: _stars,
                streakDays: _streakDays,
                totalAnswered: _totalAnswered,
                todayTotal: todayTotal,
                todayCorrect: todayCorrect,
                solvedCountOf: _totalSolvedAcrossGrades,
                claimedRewards: _claimedMapRewards,
                dailyChestClaimed: _lastDailyChestDate == todayKey,
                onClaimIslandReward: _claimIslandReward,
                onClaimDailyChest: _claimDailyChest,
                onStartIslandQuiz: (title, cat, count) => _startQuiz(
                  title: title,
                  category: cat,
                  count: count,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHome(),
      _buildMapTab(),
      _buildMistakes(),
      _buildBadges(),
      _buildParent(),
    ];

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF051826),
                    Color(0xFF0A2E44),
                    Color(0xFF071E2E),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          SafeArea(child: pages[_tab]),
        ],
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0E3B52), Color(0xFF092536)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFF67E8F9).withAlpha(110),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(110),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: NavigationBar(
            height: 62,
            backgroundColor: Colors.transparent,
            indicatorColor: const Color(0xFF22D3EE).withAlpha(55),
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.waves_rounded, color: Color(0xFF7DD3FC)),
                selectedIcon:
                    Icon(Icons.waves_rounded, color: Color(0xFFFDE68A)),
                label: 'Dalış',
              ),
              const NavigationDestination(
                icon: Icon(Icons.scuba_diving_rounded, color: Color(0xFF7DD3FC)),
                selectedIcon:
                    Icon(Icons.scuba_diving_rounded, color: Color(0xFFFDE68A)),
                label: 'Resif',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: _mistakes.isNotEmpty,
                  label: Text('${_mistakes.length}'),
                  child: const Icon(Icons.menu_book_rounded,
                      color: Color(0xFF7DD3FC)),
                ),
                selectedIcon: Badge(
                  isLabelVisible: _mistakes.isNotEmpty,
                  label: Text('${_mistakes.length}'),
                  child: const Icon(Icons.menu_book_rounded,
                      color: Color(0xFFFDE68A)),
                ),
                label: 'Hatalar',
              ),
              const NavigationDestination(
                icon: Icon(Icons.auto_awesome_rounded, color: Color(0xFF7DD3FC)),
                selectedIcon: Icon(Icons.auto_awesome_rounded,
                    color: Color(0xFFFDE68A)),
                label: 'İnciler',
              ),
              const NavigationDestination(
                icon: Icon(Icons.insights_rounded, color: Color(0xFF7DD3FC)),
                selectedIcon:
                    Icon(Icons.insights_rounded, color: Color(0xFFFDE68A)),
                label: 'Veli',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHome() {
    final isWide = MediaQuery.of(context).size.width > 600;
    final gameUnlocked = _cycleSolved >= _gameRequiredQuestions;
    final explorerLevel = (_totalCorrect ~/ 25) + 1;
    final levelProgress = ((_totalCorrect % 25) / 25).clamp(0.06, 1.0);
    final streak = _streakDays;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: const Color(0xFF67E8F9).withAlpha(120),
                width: 1.5,
              ),
            ),
            child: Stack(
              children: [
                _oceanBackdrop(
                  assetPath: _bannerAsset,
                  gradientColors: [
                    const Color(0xFF0B4F6C).withAlpha(235),
                    const Color(0xFF0E7490).withAlpha(215),
                    const Color(0xFF062C43).withAlpha(240),
                  ],
                  seed: 11,
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _pearlPill('🫧 $_stars İnci', const Color(0xFFF0F9FF),
                              const Color(0xFF075985)),
                          const SizedBox(width: 6),
                          _pearlPill('🔥 $streak Gün', const Color(0xFFFFFBEB),
                              const Color(0xFFB45309)),
                          const Spacer(),
                          _pearlPill('🦪 Sv. $explorerLevel',
                              const Color(0xFFCCFBF1), const Color(0xFF0F766E)),
                          const SizedBox(width: 5),
                          InkWell(
                            onTap: () {
                              setState(() => _soundEnabled = !_soundEnabled);
                              _saveData();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(28),
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: Colors.white.withAlpha(60)),
                              ),
                              child: Icon(
                                _soundEnabled
                                    ? Icons.volume_up_rounded
                                    : Icons.volume_off_rounded,
                                color: Colors.white,
                                size: 17,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: _openShop,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF67E8F9).withAlpha(70),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                              child: AvatarBadge(
                                avatarId: _selectedAvatar,
                                hatId: _selectedHat,
                                glassesId: _selectedGlasses,
                                frameId: _selectedFrame,
                                size: 62,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '🦪 Bilsem İncisi • $_displayName',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFF8FAFC),
                                    fontSize: 18.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _playerGender == 'boy'
                                          ? 'Erkek Dalgıç • Sv. $explorerLevel'
                                          : 'Kız Dalgıç • Sv. $explorerLevel',
                                      style: const TextStyle(
                                        color: Color(0xFFBAE6FD),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${_totalCorrect % 25}/25 İnci',
                                      style: const TextStyle(
                                        color: Color(0xFFFDE68A),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: LinearProgressIndicator(
                                    value: levelProgress,
                                    minHeight: 8,
                                    backgroundColor:
                                        Colors.black.withAlpha(75),
                                    valueColor: const AlwaysStoppedAnimation(
                                        Color(0xFFFDE68A)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (_speechBubble != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withAlpha(65),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: const Color(0xFFFDE68A).withAlpha(90)),
                          ),
                          child: Row(
                            children: [
                              const Text('💬', style: TextStyle(fontSize: 14)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _speechBubble!,
                                  style: const TextStyle(
                                    color: Color(0xFFFEF9C3),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFF0B2C40),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0xFF38BDF8).withAlpha(80)),
          ),
          child: Row(
            children: [1, 2, 3].map((g) {
              final active = _grade == g;
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() => _grade = g);
                    _saveData();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      gradient: active
                          ? const LinearGradient(
                              colors: [Color(0xFF22D3EE), Color(0xFF0284C7)],
                            )
                          : null,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$g. Sınıf',
                      style: TextStyle(
                        color: active
                            ? const Color(0xFF041C2C)
                            : const Color(0xFF94A3B8),
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: const Color(0xFFFDE68A).withAlpha(135),
                width: 1.5,
              ),
            ),
            child: Stack(
              children: [
                _oceanBackdrop(
                  assetPath: _pearlKarmaAsset,
                  gradientColors: [
                    const Color(0xFF134E6F).withAlpha(235),
                    const Color(0xFF0F766E).withAlpha(210),
                  ],
                  seed: 29,
                ),
                Padding(
                  padding: const EdgeInsets.all(13),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => setState(() => _tab = 1),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFF8FAFC), Color(0xFFBAE6FD)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF67E8F9).withAlpha(85),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child:
                              const Text('🦪', style: TextStyle(fontSize: 27)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'GÜNLÜK İNCİ KARMASI',
                              style: TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              '$_grade. Sınıf • 9 Soruluk Resif Dalışı',
                              style: const TextStyle(
                                color: Color(0xFFE0F2FE),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => _startQuiz(
                          title: 'Günlük İnci Karması ($_grade. Sınıf)',
                          count: 9,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: const Border(
                              bottom: BorderSide(
                                  color: Color(0xFF0369A1), width: 3.5),
                            ),
                          ),
                          child: const Text(
                            'Dal! 🫧',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _deepActionCard(
                icon: '🐚',
                title: 'Deneme\nSınavı',
                subtitle: '15 Soru',
                topColor: const Color(0xFF0284C7),
                bottomColor: const Color(0xFF075985),
                onTap: () => _startQuiz(
                  title: 'Gerçek Deneme Sınavı',
                  count: 15,
                  isExamMode: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _deepActionCard(
                icon: gameUnlocked ? '⛏️' : '🔒',
                title: 'Derinlik\nMadeni',
                subtitle: gameUnlocked
                    ? 'AÇIK • 10dk'
                    : '$_cycleSolved/$_gameRequiredQuestions Soru',
                topColor: gameUnlocked
                    ? const Color(0xFF0D9488)
                    : const Color(0xFF334155),
                bottomColor: gameUnlocked
                    ? const Color(0xFF115E59)
                    : const Color(0xFF1E293B),
                onTap: _openMiningGame,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _deepActionCard(
                icon: '🫧',
                title: 'İnci\nPazarı',
                subtitle: '$_stars İnci',
                topColor: const Color(0xFFD97706),
                bottomColor: const Color(0xFF92400E),
                onTap: _openShop,
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        const Center(
          child: Text(
            '✨ 15 RESİF MACERASI ✨',
            style: TextStyle(
              color: Color(0xFFBAE6FD),
              fontSize: 15,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.7,
            ),
          ),
        ),
        const SizedBox(height: 9),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: QuestionCategory.values.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: isWide ? 3 : 2,
            crossAxisSpacing: 9,
            mainAxisSpacing: 9,
            childAspectRatio: isWide ? 1.25 : 1.06,
          ),
          itemBuilder: (_, i) {
            final cat = QuestionCategory.values[i];
            final solved = _solvedCount(cat);
            final prog = (solved / 1000).clamp(0.04, 1.0);
            final baseColor = cat.accentColor;
            final deepBorder = Color.lerp(baseColor, Colors.black, 0.35)!;

            return GestureDetector(
              onTap: () => _startQuiz(
                title: '${cat.title} ($_grade. Sınıf)',
                category: cat,
                count: 10,
              ),
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color.lerp(baseColor, const Color(0xFF061B2B), 0.25)!,
                      Color.lerp(baseColor, const Color(0xFF04131E), 0.45)!,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(21),
                  border: Border.all(
                    color: Colors.white.withAlpha(45),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: deepBorder.withAlpha(110),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(235),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: _catIcon(cat),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withAlpha(85),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$solved/1000',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFE0F2FE),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      cat.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: prog,
                            minHeight: 6,
                            backgroundColor: Colors.black.withAlpha(90),
                            valueColor: const AlwaysStoppedAnimation(
                                Color(0xFFFDE68A)),
                          ),
                        ),
                        const SizedBox(height: 5),
                        SizedBox(
                          height: 26,
                          child: FilledButton.tonal(
                            style: FilledButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 9),
                              backgroundColor: Colors.white.withAlpha(220),
                              foregroundColor: const Color(0xFF062C43),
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
                            child: const Text(
                              '📖 Rehber',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ],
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

  Widget _pearlPill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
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

  Widget _deepActionCard({
    required String icon,
    required String title,
    required String subtitle,
    required Color topColor,
    required Color bottomColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 98,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [topColor, bottomColor],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: Colors.white.withAlpha(55)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(85),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(icon, style: const TextStyle(fontSize: 21)),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 11.5,
                height: 1.1,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(80),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFFDE68A),
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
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
              const Text(
                'Resif Defterin Tertemiz! 🫧',
                style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Colors.white),
              ),
              const SizedBox(height: 6),
              const Text(
                'Yanlış yaptığın sorular burada toplanır; adım adım çözümüne bakıp tekrar çözebilirsin.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFFBAE6FD)),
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
            Text(
              'Hata Defteri (${_mistakes.length})',
              style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: Colors.white),
            ),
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
            color: const Color(0xFF0E354B),
            margin: const EdgeInsets.only(bottom: 10),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: cat.bgColor,
                child: _catIcon(cat),
              ),
              title: Text(
                '${cat.title} • ${m.grade}. Sınıf',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: Colors.white),
              ),
              subtitle: Text(
                QuestionEngine.levelTag(q.level),
                style: const TextStyle(color: Color(0xFFBAE6FD)),
              ),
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
                child: const Text(
                  'Çözüm →',
                  style: TextStyle(
                      fontWeight: FontWeight.w900, color: Color(0xFFFDE68A)),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBadges() {
    final badges = [
      ('🫧 İlk Dalış', 'İlk 10 soruyu çöz', _totalAnswered >= 10),
      ('🦪 İnci Avcısı', '500 İnciye ulaş', _stars >= 500),
      (
        '🧩 Mercan Ustası',
        '20 Matris sorusu çöz',
        _solvedCount(QuestionCategory.matrix) >= 20
      ),
      (
        '🧊 Batık Küp Kaşifi',
        '20 Küp Sayma sorusu çöz',
        _solvedCount(QuestionCategory.cubeCounting) >= 20
      ),
      (
        '🔐 Derin Şifreci',
        '15 Şifreleme sorusu çöz',
        _solvedCount(QuestionCategory.cipher) >= 15
      ),
      ('👑 Bilsem İncisi', '100 doğru cevaba ulaş', _totalCorrect >= 100),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          '🦪 İnci Koleksiyonu',
          style: TextStyle(
              fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white),
        ),
        const SizedBox(height: 12),
        ...badges.map((b) {
          final unlocked = b.$3;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: unlocked
                  ? const Color(0xFF0F3B52)
                  : const Color(0xFF081D2B),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: unlocked
                    ? const Color(0xFFFDE68A)
                    : Colors.white.withAlpha(25),
                width: unlocked ? 1.8 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  unlocked ? Icons.verified_rounded : Icons.lock_rounded,
                  color: unlocked ? const Color(0xFFFDE68A) : Colors.white38,
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.$1,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: Colors.white),
                      ),
                      Text(
                        b.$2,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFFBAE6FD)),
                      ),
                    ],
                  ),
                ),
                Text(
                  unlocked ? 'AÇIK' : 'KİLİTLİ',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color:
                        unlocked ? const Color(0xFF34D399) : Colors.white38,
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

    final axes = _cognitiveAxes();
    final evaluatedAxes = axes
        .map((a) => (axis: a, stats: _axisStats(a.$3)))
        .where((e) => e.stats.$2 > 0)
        .toList()
      ..sort((a, b) => a.stats.$1.compareTo(b.stats.$1));
    final focusAxes = evaluatedAxes.take(2).map((e) => e.axis.$1).toList();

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
        const Text(
          'Veli Takip Paneli',
          style: TextStyle(
              fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white),
        ),
        const SizedBox(height: 12),
        _panelCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dalgıç: $_displayName',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 14),
                    ),
                    Text(
                      _playerGender == 'boy'
                          ? 'Profil: Erkek Avatarlar'
                          : 'Profil: Kız Avatarlar',
                      style: const TextStyle(
                          color: Color(0xFFBAE6FD), fontSize: 12),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () {
                  _onboardingShown = false;
                  _openOnboardingDialog();
                },
                child: const Text('İsim / Seçim'),
              ),
            ],
          ),
        ),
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
        _panelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '🧠 5 Bilişsel Eksen ($_grade. Sınıf)',
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                focusAxes.isEmpty
                    ? 'Odak önerisi için henüz yeterli soru çözülmedi.'
                    : 'Öncelikli odak: ${focusAxes.join(' ve ')}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFFDE68A),
                ),
              ),
              const SizedBox(height: 12),
              ...axes.map((a) {
                final stats = _axisStats(a.$3);
                final aAcc = stats.$1;
                final aTot = stats.$2;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            a.$1,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: Colors.white),
                          ),
                          Text(
                            aTot == 0 ? 'Veri yok' : '%$aAcc ($aTot soru)',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFBAE6FD)),
                          ),
                        ],
                      ),
                      Text(
                        a.$2,
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF94A3B8)),
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: aTot == 0 ? 0.03 : (aAcc / 100).clamp(0.05, 1.0),
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(6),
                        backgroundColor: Colors.black.withAlpha(80),
                        valueColor: AlwaysStoppedAnimation(a.$4),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _panelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '📅 Bugünün Raporu',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF34D399).withAlpha(40),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$todayTotal Soru • %$todayAcc',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF6EE7B7),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (todayTotal == 0)
                const Text(
                  'Bugün henüz soru çözülmedi.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                )
              else ...[
                Text(
                  '✅ $todayCorrect Doğru   •   ❌ ${todayTotal - todayCorrect} Yanlış',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white),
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
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFE0F2FE)),
                            ),
                          ),
                          Text(
                            '${e.value} soru',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF67E8F9),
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
        _panelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '📈 Gün Gün Karşılaştırma',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white),
              ),
              const SizedBox(height: 10),
              if (sortedDays.isEmpty)
                const Text(
                  'Günlük kayıtlar soru çözüldükçe burada karşılaştırmalı olarak görünecek.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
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
                    Color diffColor = const Color(0xFF94A3B8);
                    if (idx + 1 < sortedDays.length) {
                      final prevLog = _dailyLogs[sortedDays[idx + 1]]!;
                      final pTot = prevLog['total'] as int? ?? 0;
                      final pCor = prevLog['correct'] as int? ?? 0;
                      final pAcc =
                          pTot == 0 ? 0 : ((pCor / pTot) * 100).round();
                      final diff = dAcc - pAcc;
                      if (diff > 0) {
                        diffText = '▲ +%$diff';
                        diffColor = const Color(0xFF34D399);
                      } else if (diff < 0) {
                        diffText = '▼ %$diff';
                        diffColor = const Color(0xFFF87171);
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
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: Colors.white),
                              ),
                              Row(
                                children: [
                                  Text(
                                    '$dTot soru • %$dAcc',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFFBAE6FD)),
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
                            backgroundColor: Colors.black.withAlpha(80),
                            valueColor: const AlwaysStoppedAnimation(
                                Color(0xFF22D3EE)),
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
        _panelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$_grade. Sınıf Konu Analizi',
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white),
              ),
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
                          Text(
                            cat.title,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Colors.white),
                          ),
                          Text(
                            '%$a ($s soru)',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFBAE6FD)),
                          ),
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
            foregroundColor: const Color(0xFFF87171),
            side: const BorderSide(color: Color(0xFFF87171)),
          ),
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('Tüm İlerlemeyi Sıfırla'),
          onPressed: () async {
            final p = await SharedPreferences.getInstance();
            await p.clear();
            setState(() {
              _playerName = '';
              _playerGender = '';
              _speechBubble = null;
              _onboardingShown = false;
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
              _claimedMapRewards.clear();
              _lastDailyChestDate = '';
              _lastDiscoverDate = '';
              _solvedMap.clear();
              _catCorrect.clear();
              _catTotal.clear();
              _dailyLogs.clear();
              _mistakes.clear();
            });
            _openOnboardingDialog();
          },
        ),
      ],
    );
  }

  Widget _panelCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0E354B).withAlpha(225),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF67E8F9).withAlpha(70)),
      ),
      child: child,
    );
  }

  Widget _statCard(String label, String val) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0E354B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF67E8F9).withAlpha(75)),
      ),
      child: Column(
        children: [
          Text(
            val,
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFFBAE6FD)),
          ),
        ],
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
      case QuestionCategory.topView:
        return Icon(Icons.grid_on_rounded, color: cat.accentColor);
      case QuestionCategory.balanceScale:
        return Icon(Icons.balance_rounded, color: cat.accentColor);
      case QuestionCategory.analogy:
        return Icon(Icons.compare_arrows_rounded, color: cat.accentColor);
      case QuestionCategory.rotation:
        return Icon(Icons.rotate_right_rounded, color: cat.accentColor);
      case QuestionCategory.shadow:
        return Icon(Icons.contrast_rounded, color: cat.accentColor);
      case QuestionCategory.domino:
        return Icon(Icons.casino_rounded, color: cat.accentColor);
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

class _OceanBubblesPainter extends CustomPainter {
  final int seed;
  const _OceanBubblesPainter({required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final rng = Random(seed);
    final bubblePaint = Paint()
      ..color = Colors.white.withAlpha(24)
      ..style = PaintingStyle.fill;
    final rimPaint = Paint()
      ..color = const Color(0xFF67E8F9).withAlpha(48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    for (int i = 0; i < 14; i++) {
      final dx = rng.nextDouble() * size.width;
      final dy = rng.nextDouble() * size.height;
      final r = 2.5 + rng.nextDouble() * 8.5;
      canvas.drawCircle(Offset(dx, dy), r, bubblePaint);
      canvas.drawCircle(Offset(dx, dy), r, rimPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OceanBubblesPainter oldDelegate) =>
      oldDelegate.seed != seed;
}
