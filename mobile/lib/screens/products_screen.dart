import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api.dart';
import '../providers/auth_provider.dart';
import '../widgets/helpers.dart';
import 'product_form_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<dynamic> _products = [];
  bool _isLoading = true;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      final res = await Api.get('/products', query: {'q': _searchCtrl.text});
      setState(() {
        _products = res['data'] ?? [];
      });
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteProduct(int id) async {
    final ok = await confirm(context, 'Voulez-vous vraiment supprimer ce médicament ? Cette action est irréversible.');
    if (!ok) return;

    try {
      await Api.delete('/products/$id');
      if (mounted) {
        showInfo(context, 'Médicament supprimé');
        _loadProducts();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  void _showStockDialog(Map<String, dynamic> product) {
    String type = 'in';
    final qtyCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text('Stock : ${product['name']}'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Stock actuel : ${product['stock']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: type,
                    decoration: const InputDecoration(labelText: 'Type de mouvement', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'in', child: Text('Réception (Ajouter)')),
                      DropdownMenuItem(value: 'out', child: Text('Périmé / Perdu (Retirer)')),
                      DropdownMenuItem(value: 'adjust', child: Text('Ajustement d\'inventaire')),
                    ],
                    onChanged: (v) => setStateDialog(() => type = v!),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: qtyCtrl,
                    decoration: InputDecoration(
                      labelText: type == 'adjust' ? 'Nouveau stock exact' : 'Quantité',
                      border: const OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(labelText: 'Note (optionnel)', border: OutlineInputBorder()),
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
                FilledButton(
                  onPressed: () async {
                    final qty = int.tryParse(qtyCtrl.text);
                    if (qty == null || qty < 0) {
                      showError(context, 'Veuillez entrer une quantité valide');
                      return;
                    }
                    
                    Navigator.pop(ctx);
                    
                    try {
                      await Api.post('/products/${product['id']}/stock', {
                        'type': type,
                        'quantity': qty,
                        'note': noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                      });
                      if (mounted) {
                        showInfo(context, 'Stock mis à jour');
                        _loadProducts();
                      }
                    } catch (e) {
                      if (mounted) showError(context, e);
                    }
                  },
                  child: const Text('Valider'),
                ),
              ],
            );
          }
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final canManage = context.watch<AuthProvider>().canManage;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Rechercher un médicament...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchCtrl.clear();
                    _loadProducts();
                  },
                ),
              ),
              onSubmitted: (_) => _loadProducts(),
            ),
          ),
          
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _products.isEmpty
                    ? const EmptyState('Aucun médicament trouvé', icon: Icons.medication)
                    : RefreshIndicator(
                        onRefresh: _loadProducts,
                        child: ListView.builder(
                          itemCount: _products.length,
                          itemBuilder: (context, index) {
                            final p = _products[index];
                            final stock = toNum(p['stock']);

                            Color bgColor;
                            Color textColor;

                            if (stock <= 5) {
                              bgColor = Colors.red.shade100;
                              textColor = Colors.red.shade900;
                            } else if (stock <= 10) {
                              bgColor = Colors.orange.shade100;
                              textColor = Colors.orange.shade900;
                            } else {
                              bgColor = Colors.green.shade100;
                              textColor = Colors.green.shade900;
                            }

                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              child: ListTile(
                                title: Text(p['name'] ?? 'Sans nom', style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text('${p['category_name'] ?? 'Sans catégorie'} • ${money(toNum(p['price']))}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Chip(
                                      label: Text('Stock: $stock'),
                                      backgroundColor: bgColor,
                                      labelStyle: TextStyle(color: textColor, fontWeight: FontWeight.bold),
                                    ),
                                    if (canManage)
                                      PopupMenuButton<String>(
                                        icon: const Icon(Icons.more_vert),
                                        onSelected: (value) {
                                          if (value == 'edit') {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(builder: (_) => ProductFormScreen(product: p)),
                                            ).then((updated) {
                                              if (updated == true) _loadProducts();
                                            });
                                          } else if (value == 'stock') {
                                            _showStockDialog(p);
                                          } else if (value == 'delete') {
                                            _deleteProduct(p['id']);
                                          }
                                        },
                                        itemBuilder: (BuildContext context) => [
                                          const PopupMenuItem(value: 'edit', child: Text('Modifier')),
                                          const PopupMenuItem(value: 'stock', child: Text('Gérer le stock')),
                                          const PopupMenuItem(value: 'delete', child: Text('Supprimer', style: TextStyle(color: Colors.red))),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: canManage
          ? FloatingActionButton(
              onPressed: () async {
                final added = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProductFormScreen()),
                );
                if (added == true) _loadProducts();
              },
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}