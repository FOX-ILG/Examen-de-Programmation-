import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<Map<String, dynamic>> _future;
  static const _palette = [Color(0xFF1B6B5A), Color(0xFFE08E0B), Color(0xFF3B7DD8), Color(0xFFC0392B), Color(0xFF8E44AD)];

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async => Map<String, dynamic>.from(await Api.get('/dashboard'));

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _report(String path, String name, {Map<String, dynamic>? query}) async {
    try {
      final bytes = await Api.getBytes(path, query: query);
      await openPdf(bytes, name);
    } catch (e) {
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(snap.error.toString(), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              FilledButton(onPressed: _refresh, child: const Text('Réessayer')),
            ]),
          );
        }
        final d = snap.data!;
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(padding: const EdgeInsets.all(12), children: [
            Row(children: [
              _kpi('Ventes du jour', money(d['today_revenue']), Icons.payments, Colors.green),
              _kpi('Nb ventes (jour)', '${d['today_sales']}', Icons.shopping_cart, Colors.blue),
            ]),
            Row(children: [
              _kpi('CA du mois', money(d['month_revenue']), Icons.calendar_month, Colors.indigo),
              _kpi('Stock bas', '${d['low_stock_count']}', Icons.warning_amber, Colors.orange),
            ]),
            Row(children: [
              _kpi('Produits', '${d['products_count']}', Icons.inventory_2, Colors.teal),
              _kpi('Valeur du stock', money(d['stock_value']), Icons.account_balance, Colors.brown),
            ]),
            const SizedBox(height: 8),
            _section('Ventes des 7 derniers jours', _lineChart(List<Map<String, dynamic>>.from(d['sales_last_7_days']))),
            _section('CA par catégorie (30 jours)', _pie(List<Map<String, dynamic>>.from(d['revenue_by_category']))),
            _section('Produits les plus vendus (30 jours)', _top(List<Map<String, dynamic>>.from(d['top_products']))),
            _section('⚠ Alertes de stock', _lowStock(List<Map<String, dynamic>>.from(d['low_stock']))),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () => _report('/reports/stock.pdf', 'rapport-stock.pdf'),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Rapport stock'),
              ),
              OutlinedButton.icon(
                onPressed: () => _report('/reports/sales.pdf', 'rapport-ventes.pdf'),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Rapport ventes'),
              ),
            ]),
          ]),
        );
      },
    );
  }

  Widget _kpi(String label, String value, IconData icon, Color color) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: color),
              const SizedBox(height: 6),
              FittedBox(child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
              Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ]),
          ),
        ),
      );

  Widget _section(String title, Widget child) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            child,
          ]),
        ),
      );

  Widget _lineChart(List<Map<String, dynamic>> days) {
    final spots = [for (var i = 0; i < days.length; i++) FlSpot(i.toDouble(), toNum(days[i]['revenue']).toDouble())];
    return SizedBox(
      height: 180,
      child: LineChart(LineChartData(
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i < 0 || i >= days.length) return const SizedBox();
                final parts = (days[i]['day'] as String).split('-');
                return Padding(padding: const EdgeInsets.only(top: 4), child: Text('${parts[2]}/${parts[1]}', style: const TextStyle(fontSize: 10)));
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(spots: spots, isCurved: true, color: _palette[0], barWidth: 3, belowBarData: BarAreaData(show: true, color: _palette[0].withOpacity(0.15))),
        ],
      )),
    );
  }

  Widget _pie(List<Map<String, dynamic>> cats) {
    if (cats.isEmpty) return const Text('Aucune vente sur la période');
    return Row(children: [
      SizedBox(
        height: 140,
        width: 140,
        child: PieChart(PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: 28,
          sections: [
            for (var i = 0; i < cats.length; i++)
              PieChartSectionData(value: toNum(cats[i]['revenue']).toDouble(), color: _palette[i % _palette.length], title: '', radius: 36),
          ],
        )),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < cats.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Container(width: 12, height: 12, color: _palette[i % _palette.length]),
                const SizedBox(width: 8),
                Expanded(child: Text(cats[i]['name'], overflow: TextOverflow.ellipsis)),
                Text(money(cats[i]['revenue'])),
              ]),
            ),
        ]),
      ),
    ]);
  }

  Widget _top(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return const Text('Aucune vente sur la période');
    final max = items.map((e) => toNum(e['qty'])).reduce((a, b) => a > b ? a : b).toDouble();
    return Column(children: [
      for (final it in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(flex: 3, child: Text(it['name'], overflow: TextOverflow.ellipsis)),
            Expanded(flex: 4, child: LinearProgressIndicator(value: toNum(it['qty']) / max, minHeight: 8, borderRadius: BorderRadius.circular(4))),
            SizedBox(width: 40, child: Text('${it['qty']}', textAlign: TextAlign.right)),
          ]),
        ),
    ]);
  }

  Widget _lowStock(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return const Text('Tous les stocks sont suffisants ✅');
    return Column(children: [
      for (final it in items)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.warning_amber, color: it['stock'] == 0 ? Colors.red : Colors.orange),
          title: Text(it['name']),
          trailing: Text('${it['stock']} / min ${it['min_stock']}', style: TextStyle(color: it['stock'] == 0 ? Colors.red : null)),
        ),
    ]);
  }
}
