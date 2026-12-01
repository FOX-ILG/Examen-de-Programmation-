import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'manage_screen.dart';
import 'users_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final roleLabel = {'admin': 'Administrateur', 'manager': 'Gérant', 'vendeur': 'Vendeur'}[auth.role] ?? auth.role;
    return ListView(children: [
      ListTile(
        leading: const CircleAvatar(child: Icon(Icons.person)),
        title: Text(auth.user?['name'] ?? ''),
        subtitle: Text('${auth.user?['email']} • $roleLabel'),
      ),
      const Divider(),
      if (auth.canManage) ...[
        ListTile(
          leading: const Icon(Icons.category_outlined),
          title: const Text('Catégories'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageScreen(kind: ManageKind.categories))),
        ),
        ListTile(
          leading: const Icon(Icons.local_shipping_outlined),
          title: const Text('Fournisseurs'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageScreen(kind: ManageKind.suppliers))),
        ),
      ],
      if (auth.isAdmin)
        ListTile(
          leading: const Icon(Icons.admin_panel_settings_outlined),
          title: const Text('Utilisateurs'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UsersScreen())),
        ),
      const Divider(),
      ListTile(
        leading: const Icon(Icons.logout, color: Colors.red),
        title: const Text('Se déconnecter', style: TextStyle(color: Colors.red)),
        onTap: () => auth.logout(),
      ),
    ]);
  }
}
