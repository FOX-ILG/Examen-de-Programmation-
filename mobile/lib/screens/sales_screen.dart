import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';

/// Historique des ventes avec filtre par période et recherche client.
class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _search = TextEditingController();
  List<Map<String, dynamic>> _sales = [];
  DateTimeRange? _range;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Api.get('/sales', query: {
        'q': _search.text.trim(),
        'from': _range == null ? null : dateApi(_range!.start),
        'to': _range == null ? null : dateApi(_range!.end),
        'limit': 100,
      });
      if (mounted) setState(() => _sales = List<Map<String, dynamic>>.from(res['data']));
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: _range,
    );
    if (r != null) {
      setState(() => _range = r);
      _load();
    }
  }

  Future<void> _receipt(Map<String, dynamic> s) async {
    try {
      await openPdf(await Api.getBytes('/sales/${s['id']}/receipt.pdf'), 'recu-${s['id']}.pdf');
    } catch (e) {
      showError(context, e);
    }
  }

  Future<void> _exportPeriod() async {
    try {
      final bytes = await Api.getBytes('/reports/sales.pdf', query: {
        'from': _range == null ? null : dateApi(_range!.start),
        'to': _range == null ? null : dateApi(_range!.end),
      });
      await openPdf(bytes, 'rapport-ventes.pdf');
    } catch (e) {
      showError(context, e);
    }
  }

  Future<void> _cancel(Map<String, dynamic> s) async {
    if (!await confirm(context, 'Annuler la vente n°${s['id']} ? Le stock sera remis.')) return;
    try {
      await Api.delete('/sales/${s['id']}');
      _load();
    } catch (e) {
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = context.watch<AuthProvider>().canManage;
    final total = _sales.fold<num>(0, (s, x) => s + toNum(x['total']));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: TextField(
          controller: _search,
          onSubmitted: (_) => _load(),
          decoration: InputDecoration(
            hintText: 'Rechercher un client',
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            suffixIcon: IconButton(icon: const Icon(Icons.date_range), onPressed: _pickRange),
          ),
        ),
      ),
      if (_range != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            Chip(
              label: Text('${dateApi(_range!.start)} → ${dateApi(_range!.end)}'),
              onDeleted: () {
                setState(() => _range = null);
                _load();
              },
            ),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          Text('${_sales.length} vente(s) • ${money(total)}', style: const TextStyle(fontWeight: FontWeight.bold)),
          const Spacer(),
          if (canManage) TextButton.icon(onPressed: _exportPeriod, icon: const Icon(Icons.picture_as_pdf), label: const Text('Exporter')),
        ]),
      ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : _sales.isEmpty
                    ? const EmptyState('Aucune vente', icon: Icons.receipt_long_outlined)
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          itemCount: _sales.length,
                          itemBuilder: (_, i) {
                            final s = _sales[i];
                            return ListTile(
                              leading: CircleAvatar(child: Text('${s['id']}')),
                              title: Text(s['customer_name'] ?? 'Client anonyme'),
                              subtitle: Text('${dateTime(s['created_at'])} • ${s['user_name']} • ${s['items_count']} article(s)'),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(money(toNum(s['total'])), style: const TextStyle(fontWeight: FontWeight.bold)),
                                if (canManage) IconButton(icon: const Icon(Icons.undo), tooltip: 'Annuler', onPressed: () => _cancel(s)),
                              ]),
                              onTap: () => _receipt(s),
                            );
                          },
                        ),
                      ),
      ),
    ]);
  }
}
