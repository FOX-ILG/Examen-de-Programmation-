import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'dashboard_screen.dart';
import 'more_screen.dart';
import 'pos_screen.dart';
import 'products_screen.dart';
import 'sales_screen.dart';

/// Navigation principale : les onglets dépendent du rôle de l'utilisateur.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final tabs = <_Tab>[
      if (auth.canManage) _Tab('Tableau de bord', Icons.dashboard_outlined, Icons.dashboard, const DashboardScreen()),
      _Tab('Produits', Icons.inventory_2_outlined, Icons.inventory_2, const ProductsScreen()),
      _Tab('Vendre', Icons.point_of_sale_outlined, Icons.point_of_sale, const PosScreen()),
      _Tab('Ventes', Icons.receipt_long_outlined, Icons.receipt_long, const SalesScreen()),
      _Tab('Plus', Icons.menu, Icons.menu, const MoreScreen()),
    ];
    if (_index >= tabs.length) _index = 0;

    return Scaffold(
      appBar: AppBar(title: Text(tabs[_index].label)),
      // IndexedStack garde l'état de chaque onglet (panier conservé, filtres, etc.)
      body: IndexedStack(index: _index, children: tabs.map((t) => t.screen).toList()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: tabs
            .map((t) => NavigationDestination(icon: Icon(t.icon), selectedIcon: Icon(t.activeIcon), label: t.label.split(' ').first))
            .toList(),
      ),
    );
  }
}

class _Tab {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Widget screen;
  _Tab(this.label, this.icon, this.activeIcon, this.screen);
}
