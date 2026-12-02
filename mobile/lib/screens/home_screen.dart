import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'more_screen.dart';
import 'dashboard_screen.dart';
import 'products_screen.dart';
import 'pos_screen.dart';
import 'sales_screen.dart';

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
    
    final tabs = [
      if (auth.canManage) {'title': 'Tableau de bord', 'icon': Icons.dashboard, 'screen': DashboardScreen()},
      {'title': 'Médicaments', 'icon': Icons.medication, 'screen': ProductsScreen()}, // Modifié ici
      {'title': 'Délivrer', 'icon': Icons.point_of_sale, 'screen': PosScreen()},      // Modifié ici
      {'title': 'Ventes', 'icon': Icons.receipt_long, 'screen': SalesScreen()},
      {'title': 'Plus', 'icon': Icons.more_horiz, 'screen': MoreScreen()},
    ];

    if (_index >= tabs.length) _index = 0;

    return Scaffold(
      appBar: AppBar(title: Text(tabs[_index]['title'] as String)),
      body: IndexedStack(
        index: _index,
        children: tabs.map((t) => t['screen'] as Widget).toList(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: tabs.map((t) => NavigationDestination(
          icon: Icon(t['icon'] as IconData),
          label: t['title'] as String,
        )).toList(),
      ),
    );
  }
}

// Widget pour les écrans en construction
class PlaceholderScreen extends StatelessWidget {
  final String title;
  final IconData icon;
  const PlaceholderScreen(this.title, {super.key, this.icon = Icons.construction});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text('$title\nÀ venir', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, color: Colors.grey)),
        ],
      ),
    );
  }
}