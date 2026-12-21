import 'package:material_ui/material_ui.dart';

import '../data/store_db.dart';
import 'pages.dart';

class DukkaniShell extends StatefulWidget {
  const DukkaniShell({super.key});

  @override
  State<DukkaniShell> createState() => _DukkaniShellState();
}

class _DukkaniShellState extends State<DukkaniShell> {
  final StoreDb db = StoreDb.instance;
  int selected = 2;
  int revision = 0;
  bool selling = false;

  void refreshAll() => setState(() => revision++);

  void choose(int index) => setState(() {
        selected = index;
        selling = false;
      });

  Widget page() {
    if (selling) return SellPage(db: db, onSaved: () => setState(() { selling = false; selected = 2; revision++; }));
    return switch (selected) {
      0 => DebtsPage(db: db, revision: revision, onChanged: refreshAll),
      1 => ProductPage(db: db, revision: revision, onChanged: refreshAll),
      2 => HomePage(db: db, revision: revision, onSell: () => setState(() => selling = true), onDebts: () => choose(0), onChanged: refreshAll),
      3 => ActivityPage(db: db, revision: revision),
      _ => ReportPage(db: db, revision: revision),
    };
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (wide) _sideRail(),
            Expanded(
              child: Column(
                children: [
                  _header(),
                  Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: KeyedSubtree(key: ValueKey('$selected-$selling-$revision'), child: page()))),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide ? null : _mobileNav(),
    );
  }

  Widget _header() => Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE4E9E5)))),
        child: Row(children: [
          const Icon(Icons.storefront_outlined, color: Color(0xFF177449)),
          const SizedBox(width: 10),
          const Text('دكّاني', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF176B46))),
          const Spacer(),
          const Icon(Icons.phone_android, size: 19, color: Color(0xFF68756D)),
          const SizedBox(width: 6),
          Text('يعمل محلياً على هذا الجهاز', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF596760))),
        ]),
      );

  static const _items = <({String label, IconData icon, Color color})>[
    (label: 'الديون', icon: Icons.account_balance_wallet_outlined, color: Color(0xFFD88B38)),
    (label: 'المواد', icon: Icons.inventory_2_outlined, color: Color(0xFF527BC2)),
    (label: 'الرئيسية', icon: Icons.home_rounded, color: Color(0xFF177449)),
    (label: 'التغييرات', icon: Icons.history, color: Color(0xFF8B6BB4)),
    (label: 'التقرير', icon: Icons.bar_chart_rounded, color: Color(0xFF3C9B8B)),
  ];

  Widget _mobileNav() => Container(
        height: 78,
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E8E2)))),
        child: Row(
          textDirection: TextDirection.rtl,
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(_items.length, (index) {
            final item = _items[index];
            final active = selected == index && !selling;
            if (index == 2) {
              return SizedBox(
                width: 70,
                child: Transform.translate(
                  offset: const Offset(0, -11),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(40),
                    onTap: () => choose(index),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(color: item.color, shape: BoxShape.circle, boxShadow: [BoxShadow(color: item.color.withValues(alpha: .25), blurRadius: 14, offset: const Offset(0, 5)), if (active) const BoxShadow(color: Color(0xFFE0F2E6), blurRadius: 0, spreadRadius: 5)]),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(item.icon, color: Colors.white, size: 27), const Text('الرئيسية', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700))]),
                    ),
                  ),
                ),
              );
            }
            return Expanded(
              child: InkWell(
                onTap: () => choose(index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(color: active ? item.color.withValues(alpha: .08) : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(item.icon, color: active ? item.color : item.color.withValues(alpha: .75), size: 23), const SizedBox(height: 3), Text(item.label, style: TextStyle(fontSize: 11, fontWeight: active ? FontWeight.w800 : FontWeight.w600, color: active ? const Color(0xFF176B46) : const Color(0xFF596760))) ]),
                ),
              ),
            );
          }),
        ),
      );

  Widget _sideRail() => Container(
        width: 235,
        decoration: const BoxDecoration(color: Colors.white, border: Border(left: BorderSide(color: Color(0xFFE4E9E5)))),
        child: Column(children: [
          const SizedBox(height: 24),
          const Text('دكّاني', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Color(0xFF176B46))),
          const SizedBox(height: 20),
          ListTile(
            selected: selected == 2 && !selling,
            selectedTileColor: const Color(0xFFEAF5EE),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            leading: const Icon(Icons.home_rounded, color: Color(0xFF177449)),
            title: const Text('الرئيسية'),
            onTap: () => choose(2),
          ),
          for (var i = 0; i < _items.length; i++)
            if (i != 2)
              ListTile(
                selected: selected == i && !selling,
                selectedTileColor: const Color(0xFFEAF5EE),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                leading: Icon(_items[i].icon, color: _items[i].color),
                title: Text(_items[i].label),
                onTap: () => choose(i),
              ),
          const Spacer(),
          const Padding(padding: EdgeInsets.all(16), child: Text('نظام كاشير محلي', style: TextStyle(color: Color(0xFF7B887F)))),
        ]),
      );
}
