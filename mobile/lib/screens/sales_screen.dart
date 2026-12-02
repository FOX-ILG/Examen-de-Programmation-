import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  List<dynamic> _sales = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  Future<void> _loadSales() async {
    setState(() => _isLoading = true);
    try {
      final res = await Api.get('/sales');
      setState(() => _sales = res['data'] ?? []);
    } catch (e) {
      print("Erreur de chargement des ventes : $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSaleDetails(int saleId) async {
    showDialog(context: context, barrierDismissible: false, builder: (ctx) => const Center(child: CircularProgressIndicator()));
    try {
      final sale = await Api.get('/sales/$saleId');
      if (mounted) Navigator.pop(context); 
      if (!mounted) return;
      
      final isCancelled = sale['status'] == 'cancelled';
      
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              Text('Délivrance #${sale['id']}'),
              if (isCancelled) const Padding(padding: EdgeInsets.only(left: 8.0), child: Text('(ANNULÉE)', style: TextStyle(color: Colors.red, fontSize: 12))),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                Text('Patient : ${sale['customer_name'] ?? 'Anonyme'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('Date : ${dateTime(sale['created_at'])}'),
                const Divider(),
                ...(sale['items'] as List).map((item) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item['product_name']),
                  subtitle: Text('${item['quantity']} x ${money(toNum(item['unit_price']))}'),
                  trailing: Text(money(toNum(item['quantity']) * toNum(item['unit_price'])), style: const TextStyle(fontWeight: FontWeight.bold)),
                )),
                const Divider(),
                Text('TOTAL : ${money(toNum(sale['total']))}', textAlign: TextAlign.right, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isCancelled ? Colors.grey : Colors.green)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer')),
            if (!isCancelled)
              TextButton.icon(
                icon: const Icon(Icons.cancel, color: Colors.red),
                label: const Text('Annuler', style: TextStyle(color: Colors.red)),
                onPressed: () async {
                  final ok = await confirm(context, 'Annuler cette délivrance et remettre les médicaments en stock ?');
                  if (!ok) return;
                  try {
                    await Api.delete('/sales/$saleId');
                    if (context.mounted) {
                      Navigator.pop(ctx);
                      showInfo(context, 'Délivrance annulée');
                      _loadSales();
                    }
                  } catch (e) {
                    if (context.mounted) showError(context, e);
                  }
                },
              ),
            FilledButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Reçu'),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  final Uint8List bytes = await Api.getBytes('/sales/$saleId/receipt.pdf');
                  await openPdf(bytes, 'recu-$saleId.pdf');
                } catch (e) {
                  if (context.mounted) showError(context, e);
                }
              },
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) { Navigator.pop(context); showError(context, e); }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: _loadSales, child: const Icon(Icons.refresh)),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _sales.isEmpty
              ? RefreshIndicator(
                  onRefresh: _loadSales,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 150),
                      EmptyState('Aucune délivrance enregistrée.\nTirez vers le bas pour rafraîchir.', icon: Icons.receipt_long)
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadSales,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: _sales.length,
                    itemBuilder: (context, index) {
                      final s = _sales[index];
                      final isToday = DateTime.parse(s['created_at']).day == DateTime.now().day;

                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isToday ? Colors.green.shade100 : Colors.grey.shade200,
                            child: Icon(Icons.receipt, color: isToday ? Colors.green.shade800 : Colors.grey),
                          ),
                          title: Text('Délivrance #${s['id']} - ${s['customer_name'] ?? 'Anonyme'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('${dateTime(s['created_at'])}\nPar : ${s['user_name']} • ${s['items_count']} médicament(s)'),
                          isThreeLine: true,
                          trailing: Text(money(toNum(s['total'])), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.green)),
                          onTap: () => _showSaleDetails(s['id']),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}