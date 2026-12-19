import 'dart:async';
import 'package:flutter/material.dart';
import '../models/bilsem_models.dart';

class LessonScreen extends StatefulWidget {
  final QuestionCategory category;
  final VoidCallback onStartPractice;

  const LessonScreen({
    super.key,
    required this.category,
    required this.onStartPractice,
  });

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  static const int _sceneMs = 3500;
  static const int _tickMs = 100;

  int _step = 0;
  int _elapsedMs = 0;
  bool _playing = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: _tickMs), (_) {
      if (!mounted || !_playing) return;
      setState(() {
        _elapsedMs += _tickMs;
        if (_elapsedMs >= _sceneMs) {
          _elapsedMs = 0;
          _step = (_step + 1) % 4;
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _goStep(int newStep) {
    setState(() {
      _step = newStep % 4;
      if (_step < 0) _step = 3;
      _elapsedMs = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cat = widget.category;
    final data = _lessonData(cat);
    final progress = (_elapsedMs / _sceneMs).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F7FB),
      appBar: AppBar(
        title: Text(cat.title, style: const TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [cat.accentColor.withAlpha(235), cat.accentColor.withAlpha(175)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: cat.accentColor.withAlpha(80),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: List.generate(4, (i) {
                    final val = i < _step ? 1.0 : (i == _step ? progress : 0.0);
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: val,
                            minHeight: 6,
                            backgroundColor: Colors.white30,
                            valueColor: const AlwaysStoppedAnimation(Colors.white),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '🎬 Sahne ${_step + 1} / 4',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      _playing ? 'Oynatılıyor...' : 'Duraklatıldı',
                      style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  height: 175,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  alignment: Alignment.center,
                  child: _buildDemo(cat),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(240),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset('icon.png', width: 46, height: 46),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          child: Text(
                            data.$2[_step],
                            key: ValueKey(_step),
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, height: 1.3),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(backgroundColor: Colors.white24, foregroundColor: Colors.white),
                      icon: const Icon(Icons.skip_previous_rounded, size: 28),
                      onPressed: () => _goStep(_step - 1),
                    ),
                    const SizedBox(width: 12),
                    IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: cat.accentColor),
                      icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 32),
                      onPressed: () => setState(() => _playing = !_playing),
                    ),
                    const SizedBox(width: 12),
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(backgroundColor: Colors.white24, foregroundColor: Colors.white),
                      icon: const Icon(Icons.skip_next_rounded, size: 28),
                      onPressed: () => _goStep(_step + 1),
                    ),
                    const SizedBox(width: 12),
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(backgroundColor: Colors.white24, foregroundColor: Colors.white),
                      icon: const Icon(Icons.replay_rounded, size: 24),
                      onPressed: () {
                        setState(() {
                          _step = 0;
                          _elapsedMs = 0;
                          _playing = true;
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: cat.bgColor, borderRadius: BorderRadius.circular(20)),
            child: Row(
              children: [
                Icon(Icons.tips_and_updates_rounded, color: cat.accentColor, size: 30),
                const SizedBox(width: 10),
                Expanded(child: Text(data.$1, style: const TextStyle(fontWeight: FontWeight.w800, height: 1.3))),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cat.accentColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              icon: const Icon(Icons.rocket_launch_rounded, size: 24),
              label: const Text('Anladım, Teste Başla!', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              onPressed: () {
                Navigator.pop(context);
                widget.onStartPractice();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _box(Widget child, {Color bg = const Color(0xFFF1F5F9), bool active = false, Color border = const Color(0xFF2EC4B6)}) {
    return AnimatedScale(
      duration: const Duration(milliseconds: 350),
      scale: active ? 1.1 : 1.0,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        width: 54,
        height: 54,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: active ? border : Colors.grey.shade300, width: active ? 3.2 : 1.5),
          boxShadow: active ? [BoxShadow(color: border.withAlpha(70), blurRadius: 8, offset: const Offset(0, 4))] : [],
        ),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }

  Widget _buildDemo(QuestionCategory cat) {
    switch (cat) {
      case QuestionCategory.pattern:
        final items = [
          const Icon(Icons.star_rounded, color: Colors.orange, size: 34),
          const Icon(Icons.square_rounded, color: Colors.blue, size: 30),
          const Icon(Icons.star_rounded, color: Colors.orange, size: 34),
          _step == 3
              ? const Icon(Icons.square_rounded, color: Colors.blue, size: 32)
              : const Text('?', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        ];
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(4, (i) => _box(items[i], active: _step == i, border: cat.accentColor)),
        );

      case QuestionCategory.matrix:
        final icons = [Icons.circle, Icons.change_history_rounded, Icons.square_rounded];
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(2, (r) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (c) {
                  final isTarget = r == 1 && c == 2;
                  final showAns = isTarget && _step == 3;
                  return _box(
                    isTarget && !showAns
                        ? const Text('?', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900))
                        : Icon(icons[(r + c) % 3], color: c == 0 ? Colors.red : (c == 1 ? Colors.blue : Colors.green), size: 28),
                    active: (_step == r) || showAns,
                    border: cat.accentColor,
                  );
                }),
              ),
            );
          }),
        );

      case QuestionCategory.oddOneOut:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(4, (i) {
            final isOdd = i == 2;
            return _box(
              Icon(isOdd ? Icons.star_border_rounded : Icons.star_rounded, color: Colors.purple, size: 34),
              active: isOdd && _step >= 2,
              border: Colors.red,
              bg: isOdd && _step >= 2 ? const Color(0xFFFFEBEE) : const Color(0xFFF1F5F9),
            );
          }),
        );

      case QuestionCategory.numberSeries:
        final nums = ['2', '5', '8', _step == 3 ? '11' : '?'];
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (i) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 350),
                    opacity: _step > i ? 1 : 0.15,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Colors.green.shade100, borderRadius: BorderRadius.circular(8)),
                      child: const Text('+3', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.green)),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                4,
                (i) => _box(Text(nums[i], style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)), active: _step == i, border: Colors.green),
              ),
            ),
          ],
        );

      case QuestionCategory.cubeCounting:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _box(const Icon(Icons.view_in_ar_rounded, color: Colors.indigo, size: 30), active: _step >= 2, border: Colors.indigo),
                const SizedBox(height: 6),
                _box(const Icon(Icons.view_in_ar_rounded, color: Colors.indigo, size: 30), active: _step >= 1, border: Colors.indigo),
              ],
            ),
            _box(const Icon(Icons.view_in_ar_rounded, color: Colors.indigo, size: 30), active: _step >= 3, border: Colors.indigo),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(14)),
              child: Text('Toplam: ${_step == 0 ? "?" : _step}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.indigo)),
            ),
          ],
        );

      case QuestionCategory.memory:
        final hidden = _step == 2;
        final icons = [Icons.pets_rounded, Icons.favorite_rounded, Icons.bolt_rounded];
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (i) {
            return _box(
              hidden
                  ? const Text('?', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900))
                  : Icon(icons[i], color: i == 1 ? Colors.pink : Colors.teal, size: 32),
              bg: hidden ? Colors.teal.shade100 : const Color(0xFFF1F5F9),
              active: _step == 3 && i == 1,
              border: Colors.teal,
            );
          }),
        );

      case QuestionCategory.cipher:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.star_rounded, color: Colors.amber, size: 28),
                Text(' = 4    ', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                Icon(Icons.favorite_rounded, color: Colors.red, size: 26),
                Text(' = 7', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _box(_step >= 2 ? const Text('4', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)) : const Icon(Icons.star_rounded, color: Colors.amber, size: 30), active: _step == 2, border: Colors.amber),
                _box(_step >= 3 ? const Text('7', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)) : const Icon(Icons.favorite_rounded, color: Colors.red, size: 28), active: _step == 3, border: Colors.red),
              ],
            ),
          ],
        );

      case QuestionCategory.symmetry:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _box(const Icon(Icons.arrow_forward_rounded, color: Colors.blue, size: 34), active: _step == 1, border: Colors.blue),
            Container(width: 5, height: 85, margin: const EdgeInsets.symmetric(horizontal: 14), decoration: BoxDecoration(color: Colors.orange, borderRadius: BorderRadius.circular(4))),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 400),
              opacity: _step >= 2 ? 1 : 0.15,
              child: _box(const Icon(Icons.arrow_back_rounded, color: Colors.blue, size: 34), active: _step >= 2, border: Colors.orange),
            ),
          ],
        );

      case QuestionCategory.wholePart:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _box(const SizedBox(), bg: Colors.teal),
                _box(const SizedBox(), bg: Colors.amber),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _box(const SizedBox(), bg: Colors.amber),
                AnimatedSlide(
                  duration: const Duration(milliseconds: 500),
                  offset: _step >= 2 ? Offset.zero : const Offset(0.55, 0.3),
                  child: _box(
                    _step >= 2 ? const SizedBox() : const Text('?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                    bg: _step >= 2 ? Colors.teal : Colors.grey.shade200,
                    active: _step >= 2,
                    border: Colors.teal,
                  ),
                ),
              ],
            ),
          ],
        );
    }
  }

  (String, List<String>) _lessonData(QuestionCategory cat) {
    switch (cat) {
      case QuestionCategory.pattern:
        return (
          'Altın Kural: Şekiller belirli bir sırayla tekrar eder. Önce şekle, sonra renge bak!',
          ['1. kutuda Turuncu Yıldız var.', '2. kutuda Mavi Kare geliyor.', '3. kutuda tekrar Turuncu Yıldız!', 'Sıra Mavi Karede! İşte cevap bulundu!'],
        );
      case QuestionCategory.matrix:
        return (
          'Altın Kural: Her satırda tüm şekiller birer kez yer alır. Eksik olanı bul!',
          ['Üst satıra bak: Daire, Üçgen ve Kare var.', 'Alt satırda Daire ve Üçgen var, biri eksik!', 'Her sütunun rengi aynı kalıyor.', 'Eksik olan Yeşil Kare yerine oturdu!'],
        );
      case QuestionCategory.oddOneOut:
        return (
          'Altın Kural: 4 şekilden 3 tanesi aynı özellikte, sadece 1 tanesi kuralı bozar!',
          ['Şekillerin hepsine dedektif gibi bakalım.', 'Üç yıldızın içi tamamen mor dolu.', 'Ama 3. yıldızın içi boş! Kuralı bozan bu!', 'Unutma: Şeklin dönmesi onu farklı yapmaz.'],
        );
      case QuestionCategory.numberSeries:
        return (
          'Altın Kural: Komşu sayılar arasındaki farkı bulmak sırrı hemen çözer!',
          ['2 sayısından 5 sayısına +3 eklenmiş.', '5 sayısından 8 sayısına yine +3 eklenmiş.', 'Harika! Kuralımız hep +3 eklemek.', '8 + 3 = 11 eder! Cevap 11!'],
        );
      case QuestionCategory.cubeCounting:
        return (
          'Altın Kural: Hiçbir küp havada duramaz; altta saklanan destek küplerini mutlaka say!',
          ['Önce en alttaki gizli destek küpünü sayalım: 1.', 'Onun tam üstündeki küpü ekleyelim: 2.', 'Yanındaki tekli küpü de sayalım: 3.', 'Toplam 3 küp var! Çok kolay değil mi?'],
        );
      case QuestionCategory.memory:
        return (
          'Altın Kural: Şekilleri soldan sağa sırayla aklında hikâye gibi tut!',
          ['Pati, Kalp ve Şimşek... Dikkatlice izle!', 'Renklerini ve yerlerini aklına kaydet.', 'Hop! Kartlar kapandı. Ortadaki hangisiydi?', 'Doğru bildin! Ortadaki Pembe Kalpti!'],
        );
      case QuestionCategory.cipher:
        return (
          'Altın Kural: Aynı sembol her zaman aynı rakam demektir!',
          ['İpucumuza bakalım: Yıldız = 4, Kalp = 7.', 'Şimdi şifreli sembolleri sırayla çözelim.', 'Yıldız yerine hemen 4 yazıyoruz.', 'Kalp yerine 7 yazıyoruz: Şifre 47!'],
        );
      case QuestionCategory.symmetry:
        return (
          'Altın Kural: Ortadaki çizgi bir aynadır! Yönler aynada tam tersine döner.',
          ['Soldaki mavi ok sağa doğru bakıyor.', 'Ortadaki turuncu çizgi bizim aynamız.', 'Aynadaki yansıma tam tersi, sola bakar!', 'Renk ve şekil değişmez, sadece yön döner!'],
        );
      case QuestionCategory.wholePart:
        return (
          'Altın Kural: Çapraz ve yan renklere bakarak eksik köşeyi tamamla!',
          ['Üstteki ve yandaki renk sırasına bakalım.', 'Çapraz köşeler hep aynı renkte devam ediyor.', 'Eksik köşeye Turkuaz parça kayarak geliyor!', 'Desenimiz kusursuz tamamlandı!'],
        );
    }
  }
}
