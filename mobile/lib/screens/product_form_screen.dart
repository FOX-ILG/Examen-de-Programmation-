import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';

class ProductFormScreen extends StatefulWidget {
  final Map<String, dynamic>? product;

  const ProductFormScreen({super.key, this.product});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _barcodeCtrl;
  late TextEditingController _costPriceCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _minStockCtrl;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.product?['name'] ?? '');
    _barcodeCtrl = TextEditingController(text: widget.product?['barcode'] ?? '');
    _costPriceCtrl = TextEditingController(text: widget.product?['cost_price']?.toString() ?? '0');
    _priceCtrl = TextEditingController(text: widget.product?['price']?.toString() ?? '');
    _minStockCtrl = TextEditingController(text: widget.product?['min_stock']?.toString() ?? '5');
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final body = {
      'name': _nameCtrl.text.trim(),
      'barcode': _barcodeCtrl.text.trim().isEmpty ? null : _barcodeCtrl.text.trim(),
      'cost_price': double.tryParse(_costPriceCtrl.text) ?? 0,
      'price': double.tryParse(_priceCtrl.text) ?? 0,
      'min_stock': int.tryParse(_minStockCtrl.text) ?? 5,
    };

    try {
      if (widget.product == null) {
        await Api.post('/products', body);
      } else {
        await Api.put('/products/${widget.product!['id']}', body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.product != null;

    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Modifier le médicament' : 'Nouveau médicament')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Nom du médicament *', border: OutlineInputBorder()),
                validator: (v) => v == null || v.isEmpty ? 'Requis' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _barcodeCtrl,
                decoration: const InputDecoration(labelText: 'Code-barres (CIP)', border: OutlineInputBorder()),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _costPriceCtrl,
                      decoration: const InputDecoration(labelText: 'Prix d\'achat', border: OutlineInputBorder()),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      decoration: const InputDecoration(labelText: 'Prix public *', border: OutlineInputBorder()),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => v == null || v.isEmpty ? 'Requis' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _minStockCtrl,
                decoration: const InputDecoration(labelText: 'Seuil d\'alerte (stock min)', border: OutlineInputBorder()),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: _isLoading ? null : _save,
                  child: _isLoading 
                      ? const CircularProgressIndicator(color: Colors.white) 
                      : Text(isEditing ? 'Enregistrer les modifications' : 'Créer le médicament'),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}