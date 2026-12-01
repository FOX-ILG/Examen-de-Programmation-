import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

String money(num? n) => '${NumberFormat('#,##0.00', 'fr_FR').format(n ?? 0)} \$';
String dateTime(String iso) => DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(iso).toLocal());
String dateApi(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
num toNum(dynamic v) => v is num ? v : (num.tryParse(v.toString()) ?? 0); // PostgreSQL renvoie NUMERIC en texte

void showError(BuildContext context, Object e) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: Colors.red.shade700));
}

void showInfo(BuildContext context, String msg) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirm(BuildContext context, String message) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Confirmation'),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Confirmer')),
      ],
    ),
  );
  return res ?? false;
}

/// Affiche un PDF téléchargé (aperçu, impression, enregistrement, partage).
Future<void> openPdf(Uint8List bytes, String name) =>
    Printing.layoutPdf(onLayout: (_) async => bytes, name: name);

class EmptyState extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyState(this.text, {super.key, this.icon = Icons.inbox_outlined});
  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 64, color: Colors.grey),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(color: Colors.grey)),
        ]),
      );
}
