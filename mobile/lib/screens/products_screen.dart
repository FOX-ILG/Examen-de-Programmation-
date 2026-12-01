import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';
import 'product_form_screen.dart';
import 'scanner_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _categories = [];
  int _page = 1;
  int _total = 0;
  bool _loading = false;
  String? _error;

  int? _categoryId;
  bool _lowOnly = false;
  String _sort = 'name';
  String _order = 'asc';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200 && !_loading && _items.length < _total) {
        _load(page: _page + 1);
      }
    });
    _loadCategories();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      _categories = List<Map<String, dynamic>>.from(await Api.get('/categories'));
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _load({int page = 1}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Api.get('/products', query: {
        'q': _search.text.trim(),
        'category_id': _categoryId,
        'low_stock': _lowOnly ? 'true' : null,
        'sort': _sort,
        'order': _order,
        'page': page,
        'limit': 20,
      });
      final data = List<Map<String, dynamic>>.from(res['data']);
      if (!mounted) return;
      setState(() {
        _items = page == 1 ? data : [..._items, ...data];
        _page = page;
        _total = res['total'];
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _load());
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const ScannerScreen()));
    if (code != null) {
      _search.text = code;
      _load();
    }
  }

  Future<void> _openForm([Map<String, dynamic>? product]) async {
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ProductFormScreen(product: product)));
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final canManage = context.watch<AuthProvider>().canManage;
    return Scaffold(
      floatingActionButton: canManage ? FloatingActionButton.extended(onPressed: () => _openForm(), icon: const Icon(Icons.add), label: const Text('Produit')) : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _search,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Rechercher (nom ou code-barres)',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              suffixIcon: IconButton(icon: const Icon(Icons.qr_code_scanner), onPressed: _scan),
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            FilterChip(
              label: const Text('Stock bas'),
              avatar: const Icon(Icons.warning_amber, size: 18),
              selected: _lowOnly,
              onSelected: (v) {
                setState(() => _lowOnly = v);
                _load();
              },
            ),
            const SizedBox(width: 8),
            for (final c in _categories) ...[
              ChoiceChip(
                label: Text(c['name']),
                selected: _categoryId == c['id'],
                onSelected: (v) {
                  setState(() => _categoryId = v ? c['id'] : null);
                  _load();
                },
              ),
              const SizedBox(width: 8),
            ],
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            Text('$_total produit(s)', style: const TextStyle(color: Colors.grey)),
            const Spacer(),
            DropdownButton<String>(
              value: _sort,
              underline: const SizedBox(),
              items: const [
                DropdownMenuItem(value: 'name', child: Text('Nom')),
                DropdownMenuItem(value: 'price', child: Text('Prix')),
                DropdownMenuItem(value: 'stock', child: Text('Stock')),
              ],
              onChanged: (v) {
                setState(() => _sort = v!);
                _load();
              },
            ),
            IconButton(
              icon: Icon(_order == 'asc' ? Icons.arrow_upward : Icons.arrow_downward),
              onPressed: () {
                setState(() => _order = _order == 'asc' ? 'desc' : 'asc');
                _load();
              },
            ),
          ]),
        ),
        Expanded(child: _body(canManage)),
      ]),
    );
  }

  Widget _body(bool canManage) {
    if (_error != null && _items.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!), TextButton(onPressed: _load, child: const Text('Réessayer'))]));
    }
    if (_loading && _items.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_items.isEmpty) return const EmptyState('Aucun produit');
    return RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: 80),
        itemCount: _items.length + (_loading ? 1 : 0),
        itemBuilder: (context, i) {
          if (i >= _items.length) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
          final p = _items[i];
          final low = p['stock'] <= p['min_stock'];
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: low ? Colors.orange.shade100 : Colors.green.shade100,
              child: Icon(low ? Icons.warning_amber : Icons.inventory_2, color: low ? Colors.orange.shade800 : Colors.green.shade800),
            ),
            title: Text(p['name']),
            subtitle: Text('${p['category_name'] ?? 'Sans catégorie'} • Stock : ${p['stock']}'),
            trailing: Text(money(toNum(p['price'])), style: const TextStyle(fontWeight: FontWeight.bold)),
            onTap: canManage ? () => _openForm(p) : null,
          );
        },
      ),
    );
  }
}
