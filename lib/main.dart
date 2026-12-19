import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'engine/question_engine.dart';
import 'models/bilsem_models.dart';
import 'widgets/shape_painter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BilsemKasifiApp());
}

class BilsemKasifiApp extends StatelessWidget {
  const BilsemKasifiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bilsem Kaşifi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFAF8F3),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2EC4B6),
          primary: const Color(0xFF2EC4B6),
          secondary: const Color(0xFFFF785A),
        ),
      ),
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
  int _tabIndex = 0;
  int _selectedGrade = 1;
  int _stars = 0;
  int _streak = 1;
  int _dailySolved = 0;
  int _totalAnswered = 0;
  int _totalCorrect = 0;
  List<int> _weeklyCounts = [2, 5, 3, 6, 4, 7, 3]; // Pzt-Paz
  Map<String, Set<int>> _solvedMap = {};
  Map<String, int> _correctByCat = {};
  Map<String, int> _totalByCat = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  String _key(int grade, QuestionCategory cat) => '${grade}_${cat.index}';

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final rawSolved = prefs.getString('solved_map');
    final parsed = <String, Set<int>>{};
    if (rawSolved != null) {
      (jsonDecode(rawSolved) as Map<String, dynamic>).forEach((k, v) {
        parsed[k] = (v as List).map((e) => e as int).toSet();
      });
    }
    final rawWeekly = prefs.getString('weekly_counts');
    final rawCorrect = prefs.getString('correct_by_cat');
    final rawTotal = prefs.getString('total_by_cat');

    setState(() {
      _selectedGrade = prefs.getInt('selected_grade') ?? 1;
      _stars = prefs.getInt('stars') ?? 0;
      _streak = prefs.getInt('streak') ?? 1;
      _dailySolved = prefs.getInt('daily_solved') ?? 0;
      _totalAnswered = prefs.getInt('total_answered') ?? 0;
      _totalCorrect = prefs.getInt('total_correct') ?? 0;
      _solvedMap = parsed;
      if (rawWeekly != null) {
        _weeklyCounts = (jsonDecode(rawWeekly) as List).map((e) => e as int).toList();
      }
      if (rawCorrect != null) {
        _correctByCat = Map<String, int>.from(jsonDecode(rawCorrect));
      }
      if (rawTotal != null) {
        _totalByCat = Map<String, int>.from(jsonDecode(rawTotal));
      }
    });
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('selected_grade', _selectedGrade);
    await prefs.setInt('stars', _stars);
    await prefs.setInt('streak', _streak);
    await prefs.setInt('daily_solved', _dailySolved);
    await prefs.setInt('total_answered', _totalAnswered);
    await prefs.setInt('total_correct', _totalCorrect);
    await prefs.setString('weekly_counts', jsonEncode(_weeklyCounts));
    await prefs.setString('correct_by_cat', jsonEncode(_correctByCat));
    await prefs.setString('total_by_cat', jsonEncode(_totalByCat));
    await prefs.setString(
      'solved_map',
      jsonEncode(_solvedMap.map((k, v) => MapEntry(k, v.toList()))),
    );
  }

  void _recordAnswer(BilsemQuestion q, bool isCorrect) {
    final k = _key(q.grade, q.category);
    _solvedMap.putIfAbsent(k, () => <int>{}).add(q.id);
    _totalByCat[k] = (_totalByCat[k] ?? 0) + 1;
    if (isCorrect) _correctByCat[k] = (_correctByCat[k] ?? 0) + 1;

    final weekdayIdx = (DateTime.now().weekday - 1).clamp(0, 6);
    setState(() {
      _totalAnswered++;
      _dailySolved = (_dailySolved + 1).clamp(0, 10);
      _weeklyCounts[weekdayIdx] = _weeklyCounts[weekdayIdx] + 1;
      if (isCorrect) {
        _totalCorrect++;
        _stars += 10;
      }
    });
    _saveData();
  }

  int _solvedCount(QuestionCategory cat) =>
      _solvedMap[_key(_selectedGrade, cat)]?.length ?? 0;

  int _catAccuracy(QuestionCategory cat) {
    final k = _key(_selectedGrade, cat);
    final t = _totalByCat[k] ?? 0;
    if (t == 0) return 0;
    return (((_correctByCat[k] ?? 0) / t) * 100).round();
  }

  QuestionCategory _recommendedCategory() {
    QuestionCategory weakest = QuestionCategory.cubeCounting;
    int lowest = 101;
    for (final cat in QuestionCategory.values) {
      final acc = _catAccuracy(cat);
      if (acc < lowest) {
        lowest = acc;
        weakest = cat;
      }
    }
    return weakest;
  }

  Future<void> _startQuiz({
    required String title,
    QuestionCategory? category,
    required int count,
  }) async {
    final cats = category != null ? [category] : QuestionCategory.values;
    final questions = <BilsemQuestion>[];
    final temp = <String, Set<int>>{};

    for (int i = 0; i < count; i++) {
      final c = cats[i % cats.length];
      final k = _key(_selectedGrade, c);
      final used = {...(_solvedMap[k] ?? <int>{}), ...(temp[k] ?? <int>{})};
      final id = QuestionEngine.pickNextUnsolvedId(used);
      temp.putIfAbsent(k, () => <int>{}).add(id);
      questions.add(QuestionEngine.generate(
        grade: _selectedGrade,
        category: c,
        questionId: id,
      ));
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          title: title,
          questions: questions,
          onAnswered: _recordAnswer,
        ),
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildExploreTab(),
      _buildJourneyTab(),
      _buildProgressTab(parentMode: false),
      _buildProgressTab(parentMode: true),
    ];

    return Scaffold(
      body: SafeArea(child: pages[_tabIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFF2EC4B6).withAlpha(45),
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.explore_rounded), label: 'Keşfet'),
          NavigationDestination(icon: Icon(Icons.route_rounded), label: 'Yolculuk'),
          NavigationDestination(icon: Icon(Icons.bar_chart_rounded), label: 'Gelişim'),
          NavigationDestination(icon: Icon(Icons.people_alt_rounded), label: 'Veli'),
        ],
      ),
    );
  }

  // 1. KEŞFET (ANA SAYFA)
  Widget _buildExploreTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor: Color(0xFFFFE5D9),
                child: Text('🦊', style: TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedGrade,
                    items: [1, 2, 3]
                        .map((g) => DropdownMenuItem(
                              value: g,
                              child: Text('$g. Sınıf',
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedGrade = v);
                        _saveData();
                      }
                    },
                  ),
                ),
              ),
              const Spacer(),
              _miniBadge('⭐ $_stars', const Color(0xFFFFF8E1)),
              const SizedBox(width: 8),
              _miniBadge('🔥 $_streak', const Color(0xFFFFEBEE)),
            ],
          ),
          const SizedBox(height: 16),
          // Günlük Görev Kartı
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                colors: [Color(0xFF2EC4B6), Color(0xFF1AA6B7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2EC4B6).withAlpha(80),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(45),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  alignment: Alignment.center,
                  child: const Text('🦊', style: TextStyle(fontSize: 48)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Günlük Görev',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Bugün $_dailySolved / 10 soru çözdün!',
                        style: TextStyle(
                          color: Colors.white.withAlpha(235),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 40,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFFD166),
                            foregroundColor: const Color(0xFF1F2937),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => _startQuiz(
                            title: 'Günlük Görev ($_selectedGrade. Sınıf)',
                            count: 10,
                          ),
                          child: const Text('Başla',
                              style: TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _modePill(
                  '📝 Deneme Sınavı',
                  const Color(0xFFFF785A),
                  () => _startQuiz(
                    title: '$_selectedGrade. Sınıf Deneme Sınavı',
                    count: 20,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _modePill(
                  '🎲 Karışık Test',
                  const Color(0xFF2ECC71),
                  () => _startQuiz(
                    title: 'Karışık 10 Soru',
                    count: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Soru Türleri',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: QuestionCategory.values.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.45,
            ),
            itemBuilder: (_, i) {
              final cat = QuestionCategory.values[i];
              final solved = _solvedCount(cat);
              return GestureDetector(
                onTap: () => _startQuiz(
                  title: '${cat.title} ($_selectedGrade. Sınıf)',
                  category: cat,
                  count: 10,
                ),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(10),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: cat.bgColor,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: _catIcon(cat),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cat.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$solved / 1000',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Colors.grey,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                              value: (solved / 1000).clamp(0.0, 1.0),
                              minHeight: 5,
                              borderRadius: BorderRadius.circular(4),
                              valueColor: AlwaysStoppedAnimation(cat.accentColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // 2. YOLCULUK SEKMESİ
  Widget _buildJourneyTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: QuestionCategory.values.length,
      itemBuilder: (_, i) {
        final cat = QuestionCategory.values[i];
        final solved = _solvedCount(cat);
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: CircleAvatar(
              radius: 26,
              backgroundColor: cat.bgColor,
              child: _catIcon(cat),
            ),
            title: Text('Bölüm ${i + 1}: ${cat.title}',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('$solved / 1000 soru tamamlandı'),
            trailing: FilledButton(
              onPressed: () => _startQuiz(
                title: cat.title,
                category: cat,
                count: 10,
              ),
              child: const Text('Oyna'),
            ),
          ),
        );
      },
    );
  }

  // 3 & 4. GELİŞİM VE VELİ PANELİ
  Widget _buildProgressTab({required bool parentMode}) {
    final days = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    final maxVal = _weeklyCounts.reduce((a, b) => a > b ? a : b).clamp(1, 999);
    final rec = _recommendedCategory();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          parentMode ? 'Veli Raporu ($_selectedGrade. Sınıf)' : 'Gelişim Paneli',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 14),
        // Haftalık Etkinlik Grafiği
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Haftalık Etkinlik',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 16),
              SizedBox(
                height: 110,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(7, (i) {
                    final ratio = _weeklyCounts[i] / maxVal;
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          width: 20,
                          height: (ratio * 78).clamp(8.0, 78.0),
                          decoration: BoxDecoration(
                            color: i.isEven
                                ? const Color(0xFF2EC4B6)
                                : const Color(0xFFFF785A),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(days[i], style: const TextStyle(fontSize: 12)),
                      ],
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Beceri Durumu
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
