import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';
import 'scanner_screen.dart';

class CartLine {
  final Map<String, dynamic> product;
  int quantity;
  CartLine(this.product, this.quantity);
  num get price => toNum(product['price']);
  num get total => price * quantity;
}

/// Caisse : panier, ajout par recherche ou scan, validation de la vente, reçu PDF.
class PosScreen extends StatefulWidget {
  const PosScreen({super.key});
  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final List<CartLine> _cart = [];
  final _customer = TextEditingController();
  bool _saving = false;

  num get _total => _cart.fold<num>(0, (s, l) => s + l.total);

  void _add(Map<String, dynamic> product) {
    final idx = _cart.indexWhere((l) => l.product['id'] == product['id']);
    final inCart = idx >= 0 ? _cart[idx].quantity : 0;
    if (inCart + 1 > product['stock']) {
      showError(context, 'Stock insuffisant pour « ${product['name']} » (reste ${product['stock']})');
      return;
    }
    setState(() {
      if (idx >= 0) {
        _cart[idx].quantity++;
      } else {
        _cart.add(CartLine(product, 1));
      }
    });
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const ScannerScreen()));
    if (code == null) return;
    try {
      _add(Map<String, dynamic>.from(await Api.get('/products/barcode/$code')));
    } catch (e) {
      showError(context, e);
    }
  }

  Future<void> _pick() async {
    final p = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ProductPicker(),
    );
    if (p != null) _add(p);
  }

  Future<void> _checkout() async {
    setState(() => _saving = true);
    try {
      final sale = await Api.post('/sales', {
        'customer_name': _customer.text.trim().isEmpty ? null : _customer.text.trim(),
        'items': _cart.map((l) => {'product_id': l.product['id'], 'quantity': l.quantity}).toList(),
      });
      final total = _total;
      setState(() {
        _cart.clear();
        _customer.clear();
      });
      if (!mounted) return;
      final wantReceipt = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 48),
          title: const Text('Vente enregistrée'),
          content: Text('Total : ${money(total)}'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Fermer')),
            FilledButton.icon(onPressed: () => Navigator.pop(c, true), icon: const Icon(Icons.picture_as_pdf), label: const Text('Reçu PDF')),
          ],
        ),
      );
      if (wantReceipt == true) {
        final bytes = await Api.getBytes('/sales/${sale['id']}/receipt.pdf');
        await openPdf(bytes, 'recu-${sale['id']}.pdf');
      }
    } catch (e) {
      showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(child: FilledButton.tonalIcon(onPressed: _pick, icon: const Icon(Icons.search), label: const Text('Ajouter un produit'))),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(onPressed: _scan, icon: const Icon(Icons.qr_code_scanner), label: const Text('Scanner')),
        ]),
      ),
      Expanded(
        child: _cart.isEmpty
            ? const EmptyState('Panier vide', icon: Icons.shopping_cart_outlined)
            : ListView.separated(
                itemCount: _cart.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final l = _cart[i];
                  return ListTile(
                    title: Text(l.product['name']),
                    subtitle: Text('${money(l.price)} × ${l.quantity} = ${money(l.total)}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => setState(() => l.quantity > 1 ? l.quantity-- : _cart.removeAt(i)),
                      ),
                      Text('${l.quantity}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () => _add(l.product)),
                    ]),
                  );
                },
              ),
      ),
      Material(
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: _customer, decoration: const InputDecoration(labelText: 'Nom du client (optionnel)', prefixIcon: Icon(Icons.person_outline), isDense: true, border: OutlineInputBorder())),
            const SizedBox(height: 8),
            Row(children: [
              Text('Total', style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              Text(money(_total), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: (_cart.isEmpty || _saving) ? null : _checkout,
                icon: const Icon(Icons.check),
                label: const Text('Valider la vente'),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}

class _ProductPicker extends StatefulWidget {
  const _ProductPicker();
  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  final _q = TextEditingController();
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _search();
  }

  Future<void> _search() async {
    try {
      final res = await Api.get('/products', query: {'q': _q.text.trim(), 'limit': 30});
      if (mounted) setState(() => _items = List<Map<String, dynamic>>.from(res['data']));
    } catch (e) {
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _q,
              autofocus: true,
              onChanged: (_) => _search(),
              decoration: const InputDecoration(hintText: 'Rechercher un produit', prefixIcon: Icon(Icons.search), border: OutlineInputBorder()),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final p = _items[i];
                final out = p['stock'] <= 0;
                return ListTile(
                  enabled: !out,
                  title: Text(p['name']),
                  subtitle: Text(out ? 'Rupture de stock' : 'Stock : ${p['stock']}'),
                  trailing: Text(money(toNum(p['price']))),
                  onTap: () => Navigator.pop(context, p),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
