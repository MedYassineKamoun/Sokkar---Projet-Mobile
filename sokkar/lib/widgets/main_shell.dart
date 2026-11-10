import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/theme/app_colors.dart';
import '../features/chat/chat_screen.dart';
import '../features/home/home_screen.dart';
import '../features/journal/journal_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/scan/scan_screen.dart';

/// Barre de navigation à 4 onglets, le scan au centre (maquette 00).
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialIndex;

  static const _tabs = <_TabItem>[
    _TabItem('Accueil', LucideIcons.house, LucideIcons.house),
    _TabItem('Chat', LucideIcons.messageCircle, LucideIcons.messageCircle),
    _TabItem('Journal', LucideIcons.fileText, LucideIcons.fileText),
    _TabItem('Profil', LucideIcons.user, LucideIcons.user),
  ];

  void _openScan() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ScanScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          HomeScreen(onOpenTab: (i) => setState(() => _index = i)),
          const ChatScreen(),
          const JournalScreen(),
          const ProfileScreen(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openScan,
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        tooltip: 'Scanner un produit',
        child: const Icon(LucideIcons.scanBarcode),
      ),
      floatingActionButtonLocation: const _LoweredCenterDock(),
      bottomNavigationBar: BottomAppBar(
        color: AppColors.surface,
        height: 68,
        padding: EdgeInsets.zero,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: <Widget>[
            for (var i = 0; i < _tabs.length; i++) ...<Widget>[
              _NavButton(
                item: _tabs[i],
                selected: _index == i,
                onTap: () => setState(() => _index = i),
              ),
              // Espace réservé au bouton de scan, entre Chat et Journal.
              if (i == 1) const SizedBox(width: 56),
            ],
          ],
        ),
      ),
    );
  }
}

/// Le bouton de scan, centré mais posé plus bas que la position par défaut :
/// ainsi il repose sur la barre, comme dans les maquettes, au lieu de
/// recouvrir le bas du contenu.
class _LoweredCenterDock extends FloatingActionButtonLocation {
  const _LoweredCenterDock();

  static const _drop = 18.0;

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry geometry) {
    final base = FloatingActionButtonLocation.centerDocked.getOffset(geometry);
    return Offset(base.dx, base.dy + _drop);
  }
}

class _TabItem {
  const _TabItem(this.label, this.icon, this.activeIcon);

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _TabItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.green : AppColors.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(selected ? item.activeIcon : item.icon, color: color),
            const SizedBox(height: 2),
            Text(
              item.label,
              style: TextStyle(
                fontSize: 12,
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
