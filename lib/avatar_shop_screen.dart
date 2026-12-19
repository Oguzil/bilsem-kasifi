import 'package:flutter/material.dart';

class AvatarItem {
  final String id;
  final String name;
  final String emoji;
  final int price;
  final Color color;

  const AvatarItem({
    required this.id,
    required this.name,
    required this.emoji,
    required this.price,
    required this.color,
  });
}

const List<AvatarItem> kAvatars = [
  AvatarItem(id: 'mascot', name: 'BİLSEM Kaşifi', emoji: '', price: 0, color: Color(0xFF2EC4B6)),
  AvatarItem(id: 'astronaut', name: 'Astronot', emoji: '🧑‍🚀', price: 50, color: Color(0xFF3B82F6)),
  AvatarItem(id: 'robot', name: 'Zeki Robot', emoji: '🤖', price: 80, color: Color(0xFF6366F1)),
  AvatarItem(id: 'fox', name: 'Kurnaz Tilki', emoji: '🦊', price: 100, color: Color(0xFFF97316)),
  AvatarItem(id: 'owl', name: 'Bilge Baykuş', emoji: '🦉', price: 120, color: Color(0xFF8B5CF6)),
  AvatarItem(id: 'unicorn', name: 'Tekboynuz', emoji: '🦄', price: 150, color: Color(0xFFEC4899)),
  AvatarItem(id: 'lion', name: 'Cesur Aslan', emoji: '🦁', price: 180, color: Color(0xFFEAB308)),
  AvatarItem(id: 'ninja', name: 'Gölge Ninja', emoji: '🥷', price: 220, color: Color(0xFF334155)),
  AvatarItem(id: 'wizard', name: 'Büyücü', emoji: '🧙', price: 250, color: Color(0xFF7C3AED)),
  AvatarItem(id: 'dragon', name: 'Altın Ejderha', emoji: '🐉', price: 350, color: Color(0xFF10B981)),
  AvatarItem(id: 'alien', name: 'Uzaylı Kâşif', emoji: '👾', price: 400, color: Color(0xFF06B6D4)),
  AvatarItem(id: 'crown', name: 'Şampiyon', emoji: '👑', price: 500, color: Color(0xFFD97706)),
];

class AvatarBadge extends StatelessWidget {
  final String avatarId;
  final double size;

  const AvatarBadge({super.key, required this.avatarId, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final item = kAvatars.firstWhere(
      (a) => a.id == avatarId,
      orElse: () => kAvatars.first,
    );

    if (item.id == 'mascot') {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.28),
        child: Image.asset('icon.png', width: size, height: size, fit: BoxFit.cover),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: item.color.withAlpha(40),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: Colors.white, width: 2.5),
      ),
      alignment: Alignment.center,
      child: Text(item.emoji, style: TextStyle(fontSize: size * 0.56)),
    );
  }
}

class AvatarShopScreen extends StatefulWidget {
  final int stars;
  final String selectedId;
  final Set<String> unlockedIds;
  final void Function(AvatarItem item) onBuy;
  final void Function(String id) onSelect;

  const AvatarShopScreen({
    super.key,
    required this.stars,
    required this.selectedId,
    required this.unlockedIds,
    required this.onBuy,
    required this.onSelect,
  });

  @override
  State<AvatarShopScreen> createState() => _AvatarShopScreenState();
}

class _AvatarShopScreenState extends State<AvatarShopScreen> {
  late int _stars;
  late String _selected;
  late Set<String> _unlocked;

  @override
  void initState() {
    super.initState();
    _stars = widget.stars;
    _selected = widget.selectedId;
    _unlocked = Set<String>.from(widget.unlockedIds);
  }

  void _handleTap(AvatarItem item) {
    if (_unlocked.contains(item.id)) {
      setState(() => _selected = item.id);
      widget.onSelect(item.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✅ ${item.name} profil ikonu olarak seçildi!')),
      );
      return;
    }

    if (_stars < item.price) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('⭐ ${item.price - _stars} yıldıza daha ihtiyacın var!')),
      );
      return;
    }

    setState(() {
      _stars -= item.price;
      _unlocked.add(item.id);
      _selected = item.id;
    });
    widget.onBuy(item);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('🎉 ${item.name} açıldı ve profiline takıldı!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width > 600;
    return Scaffold(
      appBar: AppBar(
        title: const Text('🛍️ İkon Dükkanı', style: TextStyle(fontWeight: FontWeight.w900)),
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
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: kAvatars.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: isWide ? 4 : 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.92,
        ),
        itemBuilder: (_, i) {
          final item = kAvatars[i];
          final unlocked = _unlocked.contains(item.id);
          final selected = _selected == item.id;

          return GestureDetector(
            onTap: () => _handleTap(item),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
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
                  Text(
                    item.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: selected
                          ? item.color
                          : (unlocked ? const Color(0xFFE8F8F0) : const Color(0xFFFEF3C7)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      selected ? 'SEÇİLİ ✓' : (unlocked ? 'SEÇ' : '⭐ ${item.price}'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: selected
                            ? Colors.white
                            : (unlocked ? const Color(0xFF15803D) : const Color(0xFFD97706)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
