import 'package:flutter/material.dart';

class HistoryScreen extends StatelessWidget {
  final List<Map<String, dynamic>> entries;

  const HistoryScreen({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
      ),
      body: entries.isEmpty
          ? const Center(child: Text('No entries recorded.'))
          : ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, idx) {
                final e = entries[idx];
                final grams = e['grams'] as double;
                final time = e['time'] as DateTime;
                final formattedTime =
                    '${time.day}/${time.month}/${time.year}  ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                return ListTile(
                  title: Text('${grams.toStringAsFixed(1)} g'),
                  subtitle: Text(formattedTime),
                );
              },
            ),
    );
  }
}
