import 'package:flutter/material.dart';

enum GearSlot { hat, glasses, frame }

class AvatarItem {
  final String id;
  final String name;
  final String gender; // 'girl' | 'boy'
  final int price;
  final String badgeEmoji;

  const AvatarItem({
    required this.id,
    required this.name,
    required this.gender,
    required this.price,
    required this.badgeEmoji,
  });

  String get assetPath => 'assets/avatars/$id.png';
}

class GearItem {
  final String id;
  final String name;
  final GearSlot slot;
  final int price;
  final String emoji;

  const GearItem({
    required this.id,
    required this.name,
    required this.slot,
    required this.price,
    required this.emoji,
  });
}

class AvatarShopCatalog {
  static const List<AvatarItem> girlAvatars = [
    AvatarItem(id: 'girl_pearl_diver', name: 'İnci Dalgıcı', gender: 'girl', price: 0, badgeEmoji: '🦪'),
    AvatarItem(id: 'girl_coral_princess', name: 'Mercan Prensesi', gender: 'girl', price: 100, badgeEmoji: '🪸'),
    AvatarItem(id: 'girl_shell_keeper', name: 'Sedef Muhafızı', gender: 'girl', price: 120, badgeEmoji: '🐚'),
    AvatarItem(id: 'girl_lagoon_fairy', name: 'Lagün Perisi', gender: 'girl', price: 150, badgeEmoji: '🫧'),
    AvatarItem(id: 'girl_jelly_glow', name: 'Denizanası Işığı', gender: 'girl', price: 180, badgeEmoji: '🎐'),
    AvatarItem(id: 'girl_seahorse_rider', name: 'Denizatlı Kaşif', gender: 'girl', price: 200, badgeEmoji: '🌊'),
    AvatarItem(id: 'girl_wave_surfer', name: 'Dalga Sörfçüsü', gender: 'girl', price: 220, badgeEmoji: '🏄‍♀️'),
    AvatarItem(id: 'girl_starfish_gem', name: 'Denizyıldızı', gender: 'girl', price: 250, badgeEmoji: '⭐'),
    AvatarItem(id: 'girl_mermaid_scholar', name: 'Resif Bilgini', gender: 'girl', price: 280, badgeEmoji: '📚'),
    AvatarItem(id: 'girl_aqua_captain', name: 'Aqua Kaptan', gender: 'girl', price: 320, badgeEmoji: '⚓'),
    AvatarItem(id: 'girl_moon_pearl', name: 'Ay İncisi', gender: 'girl', price: 360, badgeEmoji: '🌙'),
    AvatarItem(id: 'girl_reef_guardian', name: 'Resif Koruyucusu', gender: 'girl', price: 400, badgeEmoji: '👑'),
  ];

  static const List<AvatarItem> boyAvatars = [
    AvatarItem(id: 'boy_deep_diver', name: 'Derin Dalgıç', gender: 'boy', price: 0, badgeEmoji: '🤿'),
    AvatarItem(id: 'boy_bathysphere_pilot', name: 'Batiskaf Pilotu', gender: 'boy', price: 100, badgeEmoji: '🛸'),
    AvatarItem(id: 'boy_trident_scout', name: 'Üç Dişli İzci', gender: 'boy', price: 120, badgeEmoji: '🔱'),
    AvatarItem(id: 'boy_manta_rider', name: 'Vatoz Sürücüsü', gender: 'boy', price: 150, badgeEmoji: '🌊'),
    AvatarItem(id: 'boy_anchor_captain', name: 'Çapa Kaptan', gender: 'boy', price: 180, badgeEmoji: '⚓'),
    AvatarItem(id: 'boy_sonar_tech', name: 'Sonar Kaşifi', gender: 'boy', price: 200, badgeEmoji: '📡'),
    AvatarItem(id: 'boy_shark_fin', name: 'Mavi Köpekbalığı', gender: 'boy', price: 220, badgeEmoji: '🦈'),
    AvatarItem(id: 'boy_reef_ranger', name: 'Resif Korucusu', gender: 'boy', price: 250, badgeEmoji: '🧭'),
    AvatarItem(id: 'boy_pearl_hunter', name: 'İnci Avcısı', gender: 'boy', price: 280, badgeEmoji: '🦪'),
    AvatarItem(id: 'boy_abyss_watcher', name: 'Uçurum Gözcüsü', gender: 'boy', price: 320, badgeEmoji: '🔦'),
    AvatarItem(id: 'boy_compass_sailor', name: 'Pusula Denizcisi', gender: 'boy', price: 360, badgeEmoji: '🗺️'),
    AvatarItem(id: 'boy_leviathan_ace', name: 'Derinlik Ustası', gender: 'boy', price: 400, badgeEmoji: '👑'),
  ];

  static List<AvatarItem> allAvatars() => [...girlAvatars, ...boyAvatars];

  static AvatarItem? findById(String id) {
    for (final item in allAvatars()) {
      if (item.id == id) return item;
    }
    return null;
  }

  static const List<GearItem> gears = [
    GearItem(id: 'hat_none', name: 'Başlıksız', slot: GearSlot.hat, price: 0, emoji: '—'),
    GearItem(id: 'hat_coral', name: 'Mercan Tacı', slot: GearSlot.hat, price: 80, emoji: '🪸'),
    GearItem(id: 'hat_captain', name: 'Kaptan Şapkası', slot: GearSlot.hat, price: 140, emoji: '🧢'),
    GearItem(id: 'gl_none', name: 'Gözlüksüz', slot: GearSlot.glasses, price: 0, emoji: '—'),
    GearItem(id: 'gl_sonar', name: 'Sonar Gözlük', slot: GearSlot.glasses, price: 90, emoji: '🥽'),
    GearItem(id: 'gl_pearl', name: 'İnci Çerçeve', slot: GearSlot.glasses, price: 150, emoji: '🕶️'),
    GearItem(id: 'fr_none', name: 'Çerçevesiz', slot: GearSlot.frame, price: 0, emoji: '—'),
    GearItem(id: 'fr_foam', name: 'Köpük Halka', slot: GearSlot.frame, price: 110, emoji: '🫧'),
    GearItem(id: 'fr_gold', name: 'Altın Sedef', slot: GearSlot.frame, price: 220, emoji: '✨'),
  ];
}

class AvatarBadge extends StatelessWidget {
  final String avatarId;
  final String hatId;
  final String glassesId;
  final String frameId;
  final double size;

  const AvatarBadge({
    super.key,
    required this.avatarId,
    required this.hatId,
    required this.glassesId,
    required this.frameId,
    this.size = 64,
  });

  @override
  Widget build(BuildContext context) {
    final item = AvatarShopCatalog.findById(avatarId);
    final assetPath = item?.assetPath ?? 'assets/avatars/$avatarId.png';
    final fallbackEmoji = item?.badgeEmoji ?? '🦪';
    final hasFrame = frameId != 'fr_none';
    final hatGear = AvatarShopCatalog.gears.firstWhere(
      (g) => g.id == hatId,
      orElse: () => AvatarShopCatalog.gears.first,
    );
    final glassesGear = AvatarShopCatalog.gears.firstWhere(
      (g) => g.id == glassesId,
      orElse: () => AvatarShopCatalog.gears.first,
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFF22D3EE), Color(0xFF075985)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: hasFrame
              ? const Color(0xFFFDE68A)
              : const Color(0xFF67E8F9),
          width: hasFrame ? 3 : 2,
        ),
      ),
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              assetPath,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Center(
                child: Text(
                  fallbackEmoji,
                  style: TextStyle(fontSize: size * 0.45),
                ),
              ),
            ),
            if (hatId != 'hat_none')
              Positioned(
                top: 1,
                right: 2,
                child: Text(hatGear.emoji, style: TextStyle(fontSize: size * 0.24)),
              ),
            if (glassesId != 'gl_none')
              Positioned(
                bottom: 1,
                left: 2,
                child: Text(glassesGear.emoji, style: TextStyle(fontSize: size * 0.22)),
              ),
          ],
        ),
      ),
    );
  }
}

class AvatarShopScreen extends StatefulWidget {
  final int stars;
  final String playerGender; // 'girl' | 'boy' | ''
  final String selectedAvatar;
  final String selectedHat;
  final String selectedGlasses;
  final String selectedFrame;
  final Set<String> unlockedAvatars;
  final Set<String> unlockedGears;
  final void Function(AvatarItem item) onBuyAvatar;
  final void Function(String id) onSelectAvatar;
  final void Function(GearItem item) onBuyGear;
  final void Function(GearSlot slot, String id) onSelectGear;

  const AvatarShopScreen({
    super.key,
    required this.stars,
    this.playerGender = '',
    required this.selectedAvatar,
    required this.selectedHat,
    required this.selectedGlasses,
    required this.selectedFrame,
    required this.unlockedAvatars,
    required this.unlockedGears,
    required this.onBuyAvatar,
    required this.onSelectAvatar,
    required this.onBuyGear,
    required this.onSelectGear,
  });

  @override
  State<AvatarShopScreen> createState() => _AvatarShopScreenState();
}

class _AvatarShopScreenState extends State<AvatarShopScreen> {
  late String _activeGender;

  @override
  void initState() {
    super.initState();
    if (widget.playerGender == 'boy' || widget.playerGender == 'girl') {
      _activeGender = widget.playerGender;
    } else if (widget.selectedAvatar.startsWith('boy_')) {
      _activeGender = 'boy';
    } else {
      _activeGender = 'girl';
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatars = _activeGender == 'boy'
        ? AvatarShopCatalog.boyAvatars
        : AvatarShopCatalog.girlAvatars;

    return Scaffold(
      backgroundColor: const Color(0xFF061B2B),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A2E44),
        foregroundColor: Colors.white,
        title: const Text(
          '🫧 İnci Pazarı',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F9FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                '🫧 ${widget.stars}',
                style: const TextStyle(
                  color: Color(0xFF075985),
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF0E354B),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF67E8F9).withAlpha(90)),
            ),
            child: Row(
              children: [
                AvatarBadge(
                  avatarId: widget.selectedAvatar,
                  hatId: widget.selectedHat,
                  glassesId: widget.selectedGlasses,
                  frameId: widget.selectedFrame,
                  size: 68,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AvatarShopCatalog.findById(widget.selectedAvatar)?.name ??
                            'Sedef Kaşif',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _activeGender == 'boy'
                            ? 'Seçili profil: Erkek Dalgıçlar (12)'
                            : 'Seçili profil: Kız Dalgıçlar (12)',
                        style: const TextStyle(
                          color: Color(0xFFBAE6FD),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'girl', label: Text('👧 Kız Avatarlar (12)')),
              ButtonSegment(value: 'boy', label: Text('👦 Erkek Avatarlar (12)')),
            ],
            selected: {_activeGender},
            onSelectionChanged: (s) => setState(() => _activeGender = s.first),
          ),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: avatars.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.88,
            ),
            itemBuilder: (_, i) {
              final item = avatars[i];
              final unlocked =
                  widget.unlockedAvatars.contains(item.id) || item.price == 0;
              final selected = widget.selectedAvatar == item.id;
              final canAfford = widget.stars >= item.price;

              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E354B),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFF67E8F9).withAlpha(65),
                    width: selected ? 2.2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AvatarBadge(
                      avatarId: item.id,
                      hatId: 'hat_none',
                      glassesId: 'gl_none',
                      frameId: selected ? 'fr_gold' : 'fr_none',
                      size: 62,
                    ),
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: unlocked
                          ? FilledButton.tonal(
                              onPressed: selected
                                  ? null
                                  : () => widget.onSelectAvatar(item.id),
                              child: Text(
                                selected ? 'Seçili ✓' : 'Seç',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w900),
                              ),
                            )
                          : FilledButton(
                              onPressed: canAfford
                                  ? () => widget.onBuyAvatar(item)
                                  : null,
                              child: Text(
                                '🫧 ${item.price}',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w900),
                              ),
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          const Text(
            '⚓ Dalış Aksesuarları',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          ...AvatarShopCatalog.gears.map((gear) {
            final unlocked =
                widget.unlockedGears.contains(gear.id) || gear.price == 0;
            final selected = (gear.slot == GearSlot.hat &&
                    widget.selectedHat == gear.id) ||
                (gear.slot == GearSlot.glasses &&
                    widget.selectedGlasses == gear.id) ||
                (gear.slot == GearSlot.frame &&
                    widget.selectedFrame == gear.id);
            final canAfford = widget.stars >= gear.price;

            return Card(
              color: const Color(0xFF0E354B),
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: ListTile(
                leading: Text(gear.emoji, style: const TextStyle(fontSize: 22)),
                title: Text(
                  gear.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                trailing: unlocked
                    ? OutlinedButton(
                        onPressed: selected
                            ? null
                            : () => widget.onSelectGear(gear.slot, gear.id),
                        child: Text(selected ? 'Takılı' : 'Tak'),
                      )
                    : FilledButton(
                        onPressed:
                            canAfford ? () => widget.onBuyGear(gear) : null,
                        child: Text('🫧 ${gear.price}'),
                      ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
