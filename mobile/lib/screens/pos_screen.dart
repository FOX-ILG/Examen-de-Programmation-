import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  List<dynamic> _products = [];
  bool _isLoading = true;
  final _searchCtrl = TextEditingController();
  final Map<Map<String, dynamic>, int> _cart = {};

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      final res = await Api.get('/products', query: {'q': _searchCtrl.text});
      setState(() => _products = res['data'] ?? []);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _addToCart(Map<String, dynamic> product) {
    final stock = toNum(product['stock']);
    if (stock <= 0) {
      showError(context, 'Médicament en rupture de stock !');
      return;
    }
    setState(() {
      if (_cart.containsKey(product)) {
        if (_cart[product]! < stock) {
          _cart[product] = _cart[product]! + 1;
        } else {
          showError(context, 'Stock maximum atteint');
        }
      } else {
        _cart[product] = 1;
      }
    });
  }

  void _removeFromCart(Map<String, dynamic> product) {
    setState(() {
      if (_cart.containsKey(product)) {
        if (_cart[product]! > 1) {
          _cart[product] = _cart[product]! - 1;
        } else {
          _cart.remove(product);
        }
      }
    });
  }

  double get _cartTotal {
    double total = 0;
    _cart.forEach((product, qty) => total += toNum(product['price']) * qty);
    return total;
  }

  int get _cartItemCount {
    int count = 0;
    _cart.forEach((_, qty) => count += qty);
    return count;
  }

  void _showCartBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
              decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Panier de délivrance', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                          IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                        ],
                      ),
                      const Divider(),
                      Flexible(
                        child: _cart.isEmpty
                            ? const Center(child: Padding(padding: EdgeInsets.all(32.0), child: Text('Le panier est vide', style: TextStyle(color: Colors.grey))))
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: _cart.length,
                                itemBuilder: (context, index) {
                                  final product = _cart.keys.elementAt(index);
                                  final qty = _cart[product]!;
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(product['name'], style: const TextStyle(fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                                    subtitle: Text('${money(toNum(product['price']))} / unité'),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.remove_circle, color: Colors.red),
                                          onPressed: () { _removeFromCart(product); setModalState(() {}); setState(() {}); },
                                        ),
                                        Text('$qty', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                        IconButton(
                                          icon: const Icon(Icons.add_circle, color: Colors.green),
                                          onPressed: () { _addToCart(product); setModalState(() {}); setState(() {}); },
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total à payer', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          Text(money(_cartTotal), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.green)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1B6B5A)),
                          onPressed: _cart.isEmpty ? null : () { Navigator.pop(ctx); _checkout(); },
                          child: const Text('Valider la délivrance', style: TextStyle(fontSize: 18)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _checkout() async {
    final customerCtrl = TextEditingController();
    final confirmCheckout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finaliser la délivrance'),
        content: TextField(
          controller: customerCtrl,
          decoration: const InputDecoration(labelText: 'Nom du patient (optionnel)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Valider')),
        ],
      ),
    );

    if (confirmCheckout != true) return;
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final items = _cart.entries.map((e) => {'product_id': e.key['id'], 'quantity': e.value}).toList();
      await Api.post('/sales', {
        'customer_name': customerCtrl.text.trim().isEmpty ? null : customerCtrl.text.trim(),
        'items': items,
      });
      if (mounted) {
        showInfo(context, 'Délivrance enregistrée ! Total : ${money(_cartTotal)}');
        setState(() => _cart.clear());
        _loadProducts();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Rechercher un médicament...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  suffixIcon: IconButton(icon: const Icon(Icons.clear), onPressed: () { _searchCtrl.clear(); _loadProducts(); }),
                ),
                onSubmitted: (_) => _loadProducts(),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _products.isEmpty
                      ? const EmptyState('Aucun médicament trouvé', icon: Icons.medication)
                      : ListView.builder(
                          itemCount: _products.length,
                          itemBuilder: (context, index) {
                            final p = _products[index];
                            final stock = toNum(p['stock']);
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              child: ListTile(
                                title: Text(p['name'], style: const TextStyle(fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                                subtitle: Text('${money(toNum(p['price']))} • Stock: $stock'),
                                trailing: IconButton(
                                  icon: const Icon(Icons.add_shopping_cart, color: Colors.green),
                                  onPressed: stock > 0 ? () => _addToCart(p) : null,
                                ),
                                onTap: stock > 0 ? () => _addToCart(p) : null,
                              ),
                            );
                          },
                        ),
            ),
            if (_cart.isNotEmpty)
              Container(
                decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -5))]),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('$_cartItemCount article(s)', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                              FittedBox(fit: BoxFit.scaleDown, child: Text(money(_cartTotal), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green))),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1B6B5A), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                          icon: const Icon(Icons.shopping_cart),
                          label: const Text('Voir le panier'),
                          onPressed: _showCartBottomSheet,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}