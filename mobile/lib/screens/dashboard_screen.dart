import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/api.dart';
import '../widgets/helpers.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? _data;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      final res = await Api.get('/dashboard');
      setState(() => _data = res);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildKpiCard(String title, String value, IconData icon, Color color) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: const TextStyle(color: Colors.grey, fontSize: 13), overflow: TextOverflow.ellipsis)),
              ],
            ),
            const SizedBox(height: 12),
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(_errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red, fontSize: 16)),
              const SizedBox(height: 24),
              FilledButton.icon(onPressed: _loadData, icon: const Icon(Icons.refresh), label: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }

    if (_data == null) return const EmptyState('Aucune donnée disponible', icon: Icons.info_outline);

    final kpi = _data!['kpi'];
    final salesChart = _data!['salesChart'] as List;
    final topProducts = _data!['topProducts'] as List;

    double maxRevenue = 10;
    if (salesChart.isNotEmpty) {
      for (var item in salesChart) {
        final rev = toNum(item['revenue']).toDouble();
        if (rev > maxRevenue) maxRevenue = rev;
      }
      maxRevenue *= 1.2;
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: _buildKpiCard('Chiffre d\'affaires', money(toNum(kpi['total_revenue'])), Icons.attach_money, Colors.green)),
              const SizedBox(width: 12),
              Expanded(child: _buildKpiCard('Délivrances', '${kpi['total_sales']}', Icons.shopping_bag, Colors.blue)),
            ],
          ),
          const SizedBox(height: 12),
          _buildKpiCard('Alertes de rupture', '${kpi['low_stock_count']} médicament(s)', Icons.warning, Colors.red),
          const SizedBox(height: 24),

          const Text('Délivrances des 7 derniers jours', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: salesChart.isEmpty
                ? const Center(child: Text('Aucune délivrance cette semaine'))
                : BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      maxY: maxRevenue,
                      barTouchData: BarTouchData(enabled: false),
                      titlesData: FlTitlesData(
                        show: true,
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              if (value.toInt() < salesChart.length) {
                                return Text(salesChart[value.toInt()]['day'], style: const TextStyle(fontSize: 10));
                              }
                              return const Text('');
                            },
                          ),
                        ),
                        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      barGroups: List.generate(salesChart.length, (index) {
                        return BarChartGroupData(
                          x: index,
                          barRods: [
                            BarChartRodData(
                              toY: toNum(salesChart[index]['revenue']).toDouble(),
                              color: const Color(0xFF1B6B5A),
                              width: 16,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
          ),
          const SizedBox(height: 24),

          const Text('Top 5 des médicaments délivrés', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (topProducts.isEmpty)
            const Text('Aucune délivrance enregistrée', style: TextStyle(color: Colors.grey))
          else
            ...topProducts.map((p) => Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    leading: const CircleAvatar(backgroundColor: Color(0xFF1B6B5A), child: Icon(Icons.medication, color: Colors.white, size: 20)),
                    title: Text(p['name']),
                    trailing: Text('${p['total_sold']} vendus', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                  ),
                )),
        ],
      ),
    );
  }
}