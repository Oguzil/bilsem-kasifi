import 'package:flutter/material.dart';
import '../models/bilsem_models.dart';

class LessonScreen extends StatelessWidget {
  final QuestionCategory category;
  final VoidCallback onStartPractice;

  const LessonScreen({
    super.key,
    required this.category,
    required this.onStartPractice,
  });

  @override
  Widget build(BuildContext context) {
    final data = _lessonData(category);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${category.title} • Konu Anlatımı',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
        ),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: category.bgColor,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset('icon.png', width: 64, height: 64),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    data.$1,
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.35,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            '🎯 Altın Taktikler',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          ...data.$2.asMap().entries.map(
                (entry) => Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: category.accentColor.withAlpha(80),
                      width: 2,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: category.accentColor,
                        child: Text(
                          '${entry.key + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          entry.value,
                          style: const TextStyle(
                            fontSize: 17,
                            height: 1.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 16),
          SizedBox(
            height: 58,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: category.accentColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 28),
              label: const Text(
                'Anladım, Teste Başla!',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
              ),
              onPressed: () {
                Navigator.pop(context);
                onStartPractice();
              },
            ),
          ),
        ],
      ),
    );
  }

  (String, List<String>) _lessonData(QuestionCategory cat) {
    switch (cat) {
      case QuestionCategory.pattern:
        return (
          'Şekiller belirli bir sırayla tekrar eder veya döner. Kuralı bul, sıradaki şekli yakala!',
          [
            'Önce sadece şekillerin sırasına bak (örneğin: Yıldız, Kare, Yıldız, Kare).',
            'Sonra renklerin hangi sırayla değiştiğini kontrol et.',
            'Şeklin ucu her adımda dönüyorsa, saat yönünde mi tersine mi döndüğünü takip et.',
            'İçindeki noktalar artıyor veya azalıyorsa bunu en son kontrol et.',
          ],
        );
      case QuestionCategory.matrix:
        return (
          'Matris bir şekil bulmacasıdır! Hem soldan sağa satırlara hem yukarıdan aşağı sütunlara bak.',
          [
            'Her satırda genellikle aynı şekillerin hepsi birer kez bulunur. Eksik şekli hemen bul!',
            'Her satırdaki renkleri say; son satırda hangi renk eksikse cevap o renktedir.',
            'Şekiller sağa doğru giderken dönüyorsa son kutuda ne tarafa bakacağını hesapla.',
          ],
        );
      case QuestionCategory.oddOneOut:
        return (
          'Dört şekilden üçü aynı kurala uyar, sadece biri kuralı bozar. Dedektif gibi detayları incele!',
          [
            'Şekiller döndürülmüş olabilir; döndürmek şekli farklı yapmaz!',
            'İçinin dolu mu boş mu olduğuna bak.',
            'İçindeki nokta sayılarını tek tek say.',
            'Üç şekil dik dururken biri çapraz (eğik) duruyorsa kuralı bozan odur.',
          ],
        );
      case QuestionCategory.numberSeries:
        return (
          'Sayılar gizli bir merdiven gibi ilerler. Komşu sayılar arasındaki farkı bulmak sırrı çözer!',
          [
            'İki sayı arasındaki farkı bul: Hep aynı sayı mı ekleniyor? (+3, +3 gibi)',
            'Farklar büyüyor olabilir: +1, +2, +3, +4 şeklinde artabilir.',
            'Kural bulamazsan birer atlayarak bak (1., 3., 5. sayılar ayrı bir dizi olabilir).',
          ],
        );
      case QuestionCategory.cubeCounting:
        return (
          'Üst üste dizilmiş küpleri sayarken arkada saklanan destek küplerini asla unutma!',
          [
            'Hiçbir küp havada duramaz; 3. kattaki bir küpün altında mutlaka 2 küp daha vardır.',
            'Kuleleri tek tek yüksekliğine göre sayıp topla.',
            'En arkadaki uzun kulelerden başlayıp öne doğru saymak hata yapmanı önler.',
          ],
        );
      case QuestionCategory.memory:
        return (
          'Şekiller 4 saniye sonra gizlenecek! Aklında küçük bir hikâye kurarak kolayca hatırla.',
          [
            'Şekilleri soldan sağa sırasıyla içinden sesli gibi tekrar et (1: Mavi Yıldız, 2: Sarı Ok...).',
            'Sadece şekle değil, rengine ve ne tarafa baktığına da dikkat et.',
          ],
        );
      case QuestionCategory.cipher:
        return (
          'Her sembol gizli bir rakamı saklar! İlk iki satırdaki ipuçlarından şifreyi çöz.',
          [
            'İlk satırdaki 1. sembol, cevaptaki 1. rakama eşittir.',
            'Aynı sembol her satırda her zaman aynı rakam demektir.',
            'Sorudaki sembollerin altına bulduğun rakamları sırayla yaz ve şıkları karşılaştır.',
          ],
        );
      case QuestionCategory.symmetry:
        return (
          'Kesikli çizgi bir aynadır! Aynaya baktığında sağ elin sol tarafta görünür.',
          [
            'Ayna çizgisine en yakın uç, yansımada da çizgiye en yakın kalır.',
            'Sağa bakan ok aynada sola bakar; yukarı-aşağı yönü ise değişmez.',
            'Şeklin rengi ve nokta sayısı aynada asla değişmez.',
          ],
        );
      case QuestionCategory.wholePart:
        return (
          'Eksik köşeyi tamamlayarak deseni bir bütün haline getir!',
          [
            'Eksik kutunun solundaki parçanın sağ kenarındaki renklere bak.',
            'Eksik kutunun üstündeki parçanın alt kenarındaki renklere bak.',
            'Desen ayna gibi simetrik devam eder; renkleri köşelere göre eşleştir.',
          ],
        );
    }
  }
}
