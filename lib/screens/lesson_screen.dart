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
  int _step = 0;
  bool _playing = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startLoop();
  }

  void _startLoop() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 1400), (_) {
      if (!mounted || !_playing) return;
      setState(() => _step = (_step + 1) % 4);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cat = widget.category;
    final data = _lessonData(cat);

    return Scaffold(
      appBar: AppBar(
        title: Text(cat.title, style: const TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: Icon(_playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, color: cat.accentColor, size: 32),
            onPressed: () => setState(() => _playing = !_playing),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: cat.accentColor.withAlpha(110), width: 2.5),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('🎬 Canlı Örnek', style: TextStyle(fontWeight: FontWeight.w900, color: cat.accentColor)),
                    Row(
                      children: List.generate(
                        4,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.only(left: 5),
                          width: _step == i ? 18 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _step == i ? cat.accentColor : Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(height: 130, child: Center(child: _buildDemo(cat))),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    data.$2[_step % data.$2.length],
                    key: ValueKey(_step),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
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
                ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset('icon.png', width: 52, height: 52)),
                const SizedBox(width: 12),
                Expanded(child: Text(data.$1, style: const TextStyle(fontWeight: FontWeight.w800, height: 1.3))),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('🎯 Altın Taktikler', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          ...data.$2.asMap().entries.map((e) {
            final active = _step % data.$2.length == e.key;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: active ? cat.bgColor : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: active ? cat.accentColor : Colors.grey.shade200, width: 2),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: cat.accentColor,
                    child: Text('${e.key + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w700))),
                ],
              ),
            );
          }),
          const SizedBox(height: 12),
          SizedBox(
            height: 54,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cat.accentColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 28),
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
    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      width: 48,
      height: 48,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: active ? border : Colors.transparent, width: 3),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
  Widget _buildDemo(QuestionCategory cat) {
    switch (cat) {
      case QuestionCategory.pattern:
        final items = [
          const Icon(Icons.star_rounded, color: Colors.orange, size: 30),
          const Icon(Icons.square_rounded, color: Colors.blue, size: 28),
          const Icon(Icons.star_rounded, color: Colors.orange, size: 30),
          _step == 3
              ? const Icon(Icons.square_rounded, color: Colors.blue, size: 30)
              : const Text('?', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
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
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (c) {
                  final isTarget = r == 1 && c == 2;
                  final showAns = isTarget && _step == 3;
                  return _box(
                    isTarget && !showAns
                        ? const Text('?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900))
                        : Icon(icons[(r + c) % 3], color: c == 0 ? Colors.red : (c == 1 ? Colors.blue : Colors.green), size: 26),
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
            return AnimatedScale(
              duration: const Duration(milliseconds: 350),
              scale: isOdd && _step >= 2 ? 1.18 : 1.0,
              child: _box(
                Icon(isOdd ? Icons.star_border_rounded : Icons.star_rounded, color: Colors.purple, size: 30),
                active: isOdd && _step >= 2,
                border: Colors.red,
                bg: isOdd && _step >= 2 ? const Color(0xFFFFEBEE) : const Color(0xFFF1F5F9),
              ),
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
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    opacity: _step > i ? 1 : 0.2,
                    child: const Text('+3', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.green)),
                  ),
                );
              }),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                4,
                (i) => _box(Text(nums[i], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)), active: _step == i, border: Colors.green),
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
                _box(const Icon(Icons.view_in_ar_rounded, color: Colors.indigo), active: _step >= 2, border: Colors.indigo),
                const SizedBox(height: 4),
                _box(const Icon(Icons.view_in_ar_rounded, color: Colors.indigo), active: _step >= 1, border: Colors.indigo),
              ],
            ),
            _box(const Icon(Icons.view_in_ar_rounded, color: Colors.indigo), active: _step >= 3, border: Colors.indigo),
            const SizedBox(width: 10),
            Text('Toplam: ${_step == 0 ? "?" : _step}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.indigo)),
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
                  ? const Text('?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900))
                  : Icon(icons[i], color: i == 1 ? Colors.pink : Colors.teal, size: 28),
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
                Icon(Icons.star_rounded, color: Colors.amber, size: 26),
                Text(' = 4    ', style: TextStyle(fontWeight: FontWeight.w900)),
                Icon(Icons.favorite_rounded, color: Colors.red, size: 24),
                Text(' = 7', style: TextStyle(fontWeight: FontWeight.w900)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _box(_step >= 2 ? const Text('4', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)) : const Icon(Icons.star_rounded, color: Colors.amber), active: _step == 2, border: Colors.amber),
                _box(_step >= 3 ? const Text('7', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)) : const Icon(Icons.favorite_rounded, color: Colors.red), active: _step == 3, border: Colors.red),
              ],
            ),
          ],
        );

      case QuestionCategory.symmetry:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _box(const Icon(Icons.arrow_forward_rounded, color: Colors.blue, size: 30), active: _step == 1, border: Colors.blue),
            Container(width: 4, height: 70, margin: const EdgeInsets.symmetric(horizontal: 12), color: Colors.orange),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 350),
              opacity: _step >= 2 ? 1 : 0.15,
              child: _box(const Icon(Icons.arrow_back_rounded, color: Colors.blue, size: 30), active: _step >= 2, border: Colors.orange),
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
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _box(const SizedBox(), bg: Colors.amber),
                AnimatedSlide(
                  duration: const Duration(milliseconds: 450),
                  offset: _step >= 2 ? Offset.zero : const Offset(0.5, 0.3),
                  child: _box(
                    _step >= 2 ? const SizedBox() : const Text('?', style: TextStyle(fontWeight: FontWeight.w900)),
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
          'Şekiller belirli bir sırayla tekrar eder. Kuralı bul, sıradaki şekli yakala!',
          ['Önce şekil sırasına bak: Yıldız, Kare, Yıldız...', 'Renklerin sırasını kontrol et.', 'Dönüş yönü varsa saat yönünü takip et.', 'Sıradaki şekil kutuya yerleşir!'],
        );
      case QuestionCategory.matrix:
        return (
          'Matris bir bulmacadır! Satır ve sütunlara bakarak eksik parçayı bul.',
          ['1. satırdaki tüm şekilleri incele.', '2. satırda hangi şekil eksikse onu bul.', 'Renklerin dizilişini kontrol et.', 'Eksik parça köşeye yerleşir!'],
        );
      case QuestionCategory.oddOneOut:
        return (
          'Dört şekilden üçü aynı kurala uyar, sadece biri farklıdır!',
          ['Şekillerin hepsini tek tek incele.', 'İçi dolu mu boş mu kontrol et.', 'Farklı olan şekli hemen yakala!', 'Döndürmek şekli farklı yapmaz.'],
        );
      case QuestionCategory.numberSeries:
        return (
          'Sayılar gizli bir merdiven gibi ilerler. Aradaki farkı bul!',
          ['2 ile 5 arasındaki fark +3.', '5 ile 8 arasındaki fark da +3.', 'Kuralı bulduk: Hep 3 ekleniyor!', '8 + 3 = 11 eder!'],
        );
      case QuestionCategory.cubeCounting:
        return (
          'Üst üste dizilmiş küpleri sayarken altta saklanan küpleri unutma!',
          ['Önce en alttaki gizli destek küpünü say (1).', 'Üstündeki küpü ekle (2).', 'Yanındaki küpü de ekle (3).', 'Hiçbir küp havada duramaz!'],
        );
      case QuestionCategory.memory:
        return (
          'Şekiller kısa süre sonra gizlenecek! Sırayla aklında tut.',
          ['Şekilleri soldan sağa dikkatlice izle.', 'Renklerini ve yerlerini aklında tut.', 'Kartlar kapandı! Ortadaki hangisiydi?', 'Doğru şekli hafızandan bul!'],
        );
      case QuestionCategory.cipher:
        return (
          'Her sembol gizli bir rakamı saklar! İpuçlarından şifreyi çöz.',
          ['Yıldız = 4, Kalp = 7 ipucuna bak.', 'Sorudaki sembolleri sırayla eşleştir.', 'Yıldız yerine 4 yazılır.', 'Kalp yerine 7 yazılır: Cevap 47!'],
        );
      case QuestionCategory.symmetry:
        return (
          'Ortadaki çizgi bir aynadır! Şeklin tam ters yansımasını bul.',
          ['Soldaki şeklin yönüne dikkat et.', 'Ortadaki turuncu çizgi aynadır.', 'Sağa bakan ok aynada sola bakar!', 'Renkler aynada asla değişmez.'],
        );
      case QuestionCategory.wholePart:
        return (
          'Eksik köşeyi tamamlayarak deseni bir bütün haline getir!',
          ['Üstteki ve yandaki renklere bak.', 'Çapraz köşeler aynı renkte devam eder.', 'Eksik parça kayarak yerine oturur.', 'Desen tamamlandı!'],
        );
    }
  }
}
