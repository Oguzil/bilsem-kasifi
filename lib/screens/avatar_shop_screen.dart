import 'package:flutter/material.dart';

class AvatarItem {
  final String id;
  final String name;
  final String assetPath;
  final String fallbackEmoji;
  final int price;
  final Color color;

  const AvatarItem({
    required this.id,
    required this.name,
    required this.assetPath,
    required this.fallbackEmoji,
    required this.price,
    required this.color,
  });
}

enum GearSlot { hat, glasses, frame }

class GearItem {
  final String id;
  final String name;
  final String icon;
  final GearSlot slot;
  final int price;
  final Color color;

  const GearItem({
    required this.id,
    required this.name,
    required this.icon,
    required this.slot,
    required this.price,
    required this.color,
  });
}

const List<AvatarItem> kAvatars = [
  AvatarItem(id: 'mascot', name: 'Kaşif Tilki', assetPath: 'icon.png', fallbackEmoji: '🦊', price: 0, color: Color(0xFF2EC4B6)),
  AvatarItem(id: 'astronaut', name: 'Astronot Tilki', assetPath: 'assets/avatars/astronaut.png', fallbackEmoji: '🧑‍🚀', price: 60, color: Color(0xFF3B82F6)),
  AvatarItem(id: 'wizard', name: 'Sihirbaz Tilki', assetPath: 'assets/avatars/wizard.png', fallbackEmoji: '🧙', price: 90, color: Color(0xFF7C3AED)),
  AvatarItem(id: 'detective', name: 'Dedektif Tilki', assetPath: 'assets/avatars/detective.png', fallbackEmoji: '🕵️', price: 110, color: Color(0xFFB45309)),
  AvatarItem(id: 'scientist', name: 'Bilgin Tilki', assetPath: 'assets/avatars/scientist.png', fallbackEmoji: '🔬', price: 130, color: Color(0xFF0EA5E9)),
  AvatarItem(id: 'pilot', name: 'Pilot Tilki', assetPath: 'assets/avatars/pilot.png', fallbackEmoji: '👨‍✈️', price: 150, color: Color(0xFFD97706)),
  AvatarItem(id: 'champion', name: 'Şampiyon Tilki', assetPath: 'assets/avatars/champion.png', fallbackEmoji: '👑', price: 200, color: Color(0xFFEAB308)),
  AvatarItem(id: 'ninja', name: 'Ninja Tilki', assetPath: 'assets/avatars/ninja.png', fallbackEmoji: '🥷', price: 240, color: Color(0xFF334155)),
  AvatarItem(id: 'diver', name: 'Dalgıç Tilki', assetPath: 'assets/avatars/diver.png', fallbackEmoji: '🤿', price: 280, color: Color(0xFF06B6D4)),
  AvatarItem(id: 'firefighter', name: 'İtfaiyeci Tilki', assetPath: 'assets/avatars/firefighter.png', fallbackEmoji: '👨‍🚒', price: 320, color: Color(0xFFEF4444)),
  AvatarItem(id: 'chef', name: 'Şef Aşçı Tilki', assetPath: 'assets/avatars/chef.png', fallbackEmoji: '👨‍🍳', price: 360, color: Color(0xFFF97316)),
  AvatarItem(id: 'superhero', name: 'Süper Kahraman', assetPath: 'assets/avatars/superhero.png', fallbackEmoji: '🦸', price: 420, color: Color(0xFF3B82F6)),
];

class AvatarBadge extends StatelessWidget {
  final String avatarId;
  final String hatId;
  final String glassesId;
  final String frameId;
  final double size;

  const AvatarBadge({
    super.key,
    required this.avatarId,
    this.hatId = 'hat_none',
    this.glassesId = 'gl_none',
    this.frameId = 'fr_none',
    this.size = 64,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = kAvatars.firstWhere(
      (a) => a.id == avatarId,
      orElse: () => kAvatars.first,
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: avatar.color.withAlpha(45),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: Colors.white,
          width: 2.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.24),
        child: Image.asset(
          avatar.assetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Center(
            child: Text(
              avatar.fallbackEmoji,
              style: TextStyle(fontSize: size * 0.55),
            ),
          ),
        ),
      ),
    );
  }
}

class AvatarShopScreen extends StatefulWidget {
  final int stars;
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
  late int _stars;
  late String _avatar;
  late Set<String> _unlockedAvatars;

  @override
  void initState() {
    super.initState();
    _stars = widget.stars;
    _avatar = widget.selectedAvatar;
    _unlockedAvatars = Set<String>.from(widget.unlockedAvatars);
  }

  void _tapAvatar(AvatarItem item) {
    if (_unlockedAvatars.contains(item.id)) {
      setState(() => _avatar = item.id);
      widget.onSelectAvatar(item.id);
      return;
    }
    if (_stars < item.price) {
      _msg('⭐ ${item.price - _stars} yıldıza daha ihtiyacın var!');
      return;
    }
    setState(() {
      _stars -= item.price;
      _unlockedAvatars.add(item.id);
      _avatar = item.id;
    });
    widget.onBuyAvatar(item);
    _msg('🎉 ${item.name} artık senin!');
  }

  void _msg(String text) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(milliseconds: 1200), content: Text(text)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🛍️ Avatar Pazarı', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              backgroundColor: const Color(0xFFFEF3C7),
              label: Text('⭐ $_stars', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFD97706))),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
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
                AvatarBadge(
                  avatarId: _avatar,
                  size: 92,
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Kostümün Hazır!', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                      SizedBox(height: 4),
                      Text(
                        'Kazandığın yıldızlarla yeni Tilki kostümlerini aç ve giy!',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: kAvatars.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.92,
              ),
              itemBuilder: (_, i) {
                final item = kAvatars[i];
                final unlocked = _unlockedAvatars.contains(item.id);
                final selected = _avatar == item.id;
                return GestureDetector(
                  onTap: () => _tapAvatar(item),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: selected ? item.color.withAlpha(35) : Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: selected ? item.color : Colors.grey.shade200,
                        width: selected ? 3 : 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        AvatarBadge(avatarId: item.id, size: 68),
                        Text(item.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
                        _pricePill(selected, unlocked, item.price, item.color),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _pricePill(bool selected, bool unlocked, int price, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? accent : (unlocked ? const Color(0xFFE8F8F0) : const Color(0xFFFEF3C7)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        selected ? 'GİYİLİ ✓' : (unlocked ? 'GİY' : '⭐ $price'),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: selected ? Colors.white : (unlocked ? const Color(0xFF15803D) : const Color(0xFFD97706)),
        ),
      ),
    );
  }
}
