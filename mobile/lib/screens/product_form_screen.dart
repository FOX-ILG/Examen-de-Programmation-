import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';
import 'scanner_screen.dart';

/// Création / modification d'un produit + gestion du stock (entrée, sortie, inventaire).
class ProductFormScreen extends StatefulWidget {
  final Map<String, dynamic>? product;
  const ProductFormScreen({super.key, this.product});
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?['name']);
  late final _barcode = TextEditingController(text: widget.product?['barcode']);
  late final _cost = TextEditingController(text: widget.product == null ? '' : '${toNum(widget.product!['cost_price'])}');
  late final _price = TextEditingController(text: widget.product == null ? '' : '${toNum(widget.product!['price'])}');
  late final _stock = TextEditingController(text: '0');
  late final _minStock = TextEditingController(text: '${widget.product?['min_stock'] ?? 5}');
  int? _categoryId;
  int? _supplierId;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _suppliers = [];
  bool _saving = false;

  bool get _isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.product?['category_id'];
    _supplierId = widget.product?['supplier_id'];
    _loadLists();
  }

  Future<void> _loadLists() async {
    try {
      final c = List<Map<String, dynamic>>.from(await Api.get('/categories'));
      final s = List<Map<String, dynamic>>.from(await Api.get('/suppliers'));
      if (mounted) setState(() {
        _categories = c;
        _suppliers = s;
      });
    } catch (e) {
      showError(context, e);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'barcode': _barcode.text.trim(),
      'category_id': _categoryId,
      'supplier_id': _supplierId,
      'cost_price': double.parse(_cost.text.replaceAll(',', '.')),
      'price': double.parse(_price.text.replaceAll(',', '.')),
      'min_stock': int.parse(_minStock.text),
      if (!_isEdit) 'stock': int.parse(_stock.text),
    };
    try {
      if (_isEdit) {
        await Api.put('/products/${widget.product!['id']}', body);
      } else {
        await Api.post('/products', body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      showError(context, e);
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'Supprimer ce produit ?')) return;
    try {
      await Api.delete('/products/${widget.product!['id']}');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      showError(context, e);
    }
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const ScannerScreen()));
    if (code != null) _barcode.text = code;
  }

  Future<void> _stockMovement() async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _StockSheet(productId: widget.product!['id'], currentStock: widget.product!['stock']),
    );
    if (changed == true && mounted) Navigator.pop(context, true);
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Champ requis' : null;
  String? _decimal(String? v) => (v == null || double.tryParse(v.replaceAll(',', '.')) == null) ? 'Nombre invalide' : null;
  String? _integer(String? v) => (v == null || int.tryParse(v) == null) ? 'Entier invalide' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Modifier le produit' : 'Nouveau produit'),
        actions: [if (_isEdit) IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete)],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Nom du produit', border: OutlineInputBorder()), validator: _required),
          const SizedBox(height: 12),
          TextFormField(
            controller: _barcode,
            decoration: InputDecoration(
              labelText: 'Code-barres (optionnel)',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(icon: const Icon(Icons.qr_code_scanner), onPressed: _scan),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            value: _categories.any((c) => c['id'] == _categoryId) ? _categoryId : null,
            decoration: const InputDecoration(labelText: 'Catégorie', border: OutlineInputBorder()),
            items: _categories.map((c) => DropdownMenuItem<int>(value: c['id'], child: Text(c['name']))).toList(),
            onChanged: (v) => setState(() => _categoryId = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            value: _suppliers.any((s) => s['id'] == _supplierId) ? _supplierId : null,
            decoration: const InputDecoration(labelText: 'Fournisseur', border: OutlineInputBorder()),
            items: _suppliers.map((s) => DropdownMenuItem<int>(value: s['id'], child: Text(s['name']))).toList(),
            onChanged: (v) => setState(() => _supplierId = v),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextFormField(controller: _cost, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Prix d\'achat', border: OutlineInputBorder()), validator: _decimal)),
            const SizedBox(width: 12),
            Expanded(child: TextFormField(controller: _price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Prix de vente', border: OutlineInputBorder()), validator: _decimal)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            if (!_isEdit) ...[
              Expanded(child: TextFormField(controller: _stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock initial', border: OutlineInputBorder()), validator: _integer)),
              const SizedBox(width: 12),
            ],
            Expanded(child: TextFormField(controller: _minStock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Seuil d\'alerte', border: OutlineInputBorder()), validator: _integer)),
          ]),
          if (_isEdit) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.inventory),
                title: Text('Stock actuel : ${widget.product!['stock']}'),
                subtitle: const Text('Entrée, sortie, inventaire, historique'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _stockMovement,
              ),
            ),
          ],
          const SizedBox(height: 24),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Enregistrer'),
            ),
          ),
        ]),
      ),
    );
  }
}

class _StockSheet extends StatefulWidget {
  final int productId;
  final int currentStock;
  const _StockSheet({required this.productId, required this.currentStock});
  @override
  State<_StockSheet> createState() => _StockSheetState();
}

class _StockSheetState extends State<_StockSheet> {
  String _type = 'in';
  final _qty = TextEditingController();
  final _note = TextEditingController();
  List<Map<String, dynamic>> _history = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final h = List<Map<String, dynamic>>.from(await Api.get('/products/${widget.productId}/movements'));
      if (mounted) setState(() => _history = h);
    } catch (_) {}
  }

  Future<void> _submit() async {
    final q = int.tryParse(_qty.text);
    if (q == null || q < 0) {
      showError(context, 'Quantité invalide');
      return;
    }
    setState(() => _saving = true);
    try {
      await Api.post('/products/${widget.productId}/stock', {'type': _type, 'quantity': q, 'note': _note.text.trim()});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      showError(context, e);
      if (mounted) setState(() => _saving = false);
    }
  }

  static const _labels = {'in': 'Entrée', 'out': 'Sortie', 'adjust': 'Inventaire'};

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 16, right: 16, top: 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Stock actuel : ${widget.currentStock}', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'in', label: Text('Entrée'), icon: Icon(Icons.add)),
              ButtonSegment(value: 'out', label: Text('Sortie'), icon: Icon(Icons.remove)),
              ButtonSegment(value: 'adjust', label: Text('Inventaire'), icon: Icon(Icons.fact_check)),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _qty,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: _type == 'adjust' ? 'Nouveau stock réel' : 'Quantité', border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(controller: _note, decoration: const InputDecoration(labelText: 'Note (optionnel)', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _saving ? null : _submit, child: const Text('Valider'))),
          const Divider(height: 32),
          const Text('Historique', style: TextStyle(fontWeight: FontWeight.bold)),
          for (final m in _history.take(15))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${_labels[m['type']]} : ${m['quantity']}${m['note'] != null ? ' — ${m['note']}' : ''}'),
              subtitle: Text('${dateTime(m['created_at'])} • ${m['user_name'] ?? ''}'),
            ),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }
}
