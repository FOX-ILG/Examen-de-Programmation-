import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';

/// Gestion des comptes (réservé à l'administrateur).
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});
  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  static const _roles = {'admin': 'Administrateur', 'manager': 'Gérant', 'vendeur': 'Vendeur'};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = List<Map<String, dynamic>>.from(await Api.get('/users'));
      if (mounted) setState(() => _users = r);
    } catch (e) {
      showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([Map<String, dynamic>? u]) async {
    final name = TextEditingController(text: u?['name']);
    final email = TextEditingController(text: u?['email']);
    final password = TextEditingController();
    String role = u?['role'] ?? 'vendeur';
    bool active = u?['active'] ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(u == null ? 'Nouvel utilisateur' : 'Modifier l\'utilisateur'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Nom')),
              TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
              TextField(controller: password, obscureText: true, decoration: InputDecoration(labelText: u == null ? 'Mot de passe' : 'Nouveau mot de passe (optionnel)')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: role,
                decoration: const InputDecoration(labelText: 'Rôle'),
                items: _roles.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                onChanged: (v) => setD(() => role = v!),
              ),
              if (u != null) SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Compte actif'), value: active, onChanged: (v) => setD(() => active = v)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final body = <String, dynamic>{
        'name': name.text.trim(),
        'email': email.text.trim(),
        'role': role,
        if (password.text.isNotEmpty) 'password': password.text,
        if (u != null) 'active': active,
      };
      if (u == null) {
        await Api.post('/users', body);
      } else {
        await Api.put('/users/${u['id']}', body);
      }
      _load();
    } catch (e) {
      showError(context, e);
    }
  }

  Future<void> _delete(Map<String, dynamic> u) async {
    if (!await confirm(context, 'Supprimer l\'utilisateur ${u['name']} ?')) return;
    try {
      await Api.delete('/users/${u['id']}');
      _load();
    } catch (e) {
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Utilisateurs')),
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(), child: const Icon(Icons.person_add)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _users.length,
              itemBuilder: (_, i) {
                final u = _users[i];
                return ListTile(
                  leading: CircleAvatar(child: Text((u['name'] as String).substring(0, 1).toUpperCase())),
                  title: Text(u['name']),
                  subtitle: Text('${u['email']} • ${_roles[u['role']]}${u['active'] == false ? ' • désactivé' : ''}'),
                  onTap: () => _edit(u),
                  trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(u)),
                );
              },
            ),
    );
  }
}
