import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';

enum ManageKind { categories, suppliers }

/// CRUD générique pour les catégories et les fournisseurs.
class ManageScreen extends StatefulWidget {
  final ManageKind kind;
  const ManageScreen({super.key, required this.kind});
  @override
  State<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends State<ManageScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  final _search = TextEditingController();

  bool get _isCat => widget.kind == ManageKind.categories;
  String get _path => _isCat ? '/categories' : '/suppliers';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = List<Map<String, dynamic>>.from(await Api.get(_path, query: {'q': _search.text.trim()}));
      if (mounted) setState(() => _items = r);
    } catch (e) {
      showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([Map<String, dynamic>? item]) async {
    final name = TextEditingController(text: item?['name']);
    final phone = TextEditingController(text: item?['phone']);
    final email = TextEditingController(text: item?['email']);
    final address = TextEditingController(text: item?['address']);
    final action = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(item == null ? 'Ajouter' : 'Modifier'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Nom')),
            if (!_isCat) ...[
              TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Téléphone')),
              TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
              TextField(controller: address, decoration: const InputDecoration(labelText: 'Adresse')),
            ],
          ]),
        ),
        actions: [
          if (item != null)
            TextButton(
              onPressed: () async {
                if (await confirm(c, 'Supprimer « ${item['name']} » ?') && c.mounted) Navigator.pop(c, 'delete');
              },
              child: const Text('Supprimer', style: TextStyle(color: Colors.red)),
            ),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: const Text('Enregistrer')),
        ],
      ),
    );
    try {
      if (action == 'delete' && item != null) {
        await Api.delete('$_path/${item['id']}');
      } else if (action == 'save') {
        final body = <String, dynamic>{
          'name': name.text.trim(),
          if (!_isCat) ...{'phone': phone.text.trim(), 'email': email.text.trim(), 'address': address.text.trim()},
        };
        if (item == null) {
          await Api.post(_path, body);
        } else {
          await Api.put('$_path/${item['id']}', body);
        }
      } else {
        return;
      }
      _load();
    } catch (e) {
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isCat ? 'Catégories' : 'Fournisseurs')),
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(), child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _search,
            onChanged: (_) => _load(),
            decoration: InputDecoration(hintText: 'Rechercher', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _items.isEmpty
                  ? const EmptyState('Aucun élément')
                  : ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final it = _items[i];
                        return ListTile(
                          leading: Icon(_isCat ? Icons.category : Icons.local_shipping),
                          title: Text(it['name']),
                          subtitle: _isCat ? null : Text([it['phone'], it['email']].where((e) => e != null && e.toString().isNotEmpty).join(' • ')),
                          onTap: () => _edit(it),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}
