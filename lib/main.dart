import 'package:flutter/material.dart';
import 'package:openfoodfacts/openfoodfacts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'welcome_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

void main() {
  // Set app’s user agent
  OpenFoodAPIConfiguration.userAgent = UserAgent(
    name: 'SugarTrackerApp',
  );

  runApp(const MyApp());
}

// widget handling theming and app state
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final ValueNotifier<ThemeMode> _themeModeNotifier = ValueNotifier(ThemeMode.light);

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  /// Load the saved theme from local storage
  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool('isDarkMode') ?? false;
    _themeModeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
  }

  // Update the theme and save it
  void _updateTheme(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', isDark);
    _themeModeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: _themeModeNotifier,
      builder: (context, themeMode, _) {
        final baseTheme = themeMode == ThemeMode.dark
            ? ThemeData.dark(useMaterial3: true)
            : ThemeData.light(useMaterial3: true);
            
            // creates an instance 
        return MaterialApp(
          title: 'Sugar Tracker',
          theme: baseTheme.copyWith(
            colorScheme: baseTheme.colorScheme.copyWith(
              primary: Colors.teal,
              secondary: Colors.orangeAccent,
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(fontSize: 16),
              ),
            ),
            textTheme: baseTheme.textTheme.apply(
              fontFamily: 'Roboto',
            ),
            cardTheme: CardThemeData(
              color: themeMode == ThemeMode.dark ? Colors.grey[800] : Colors.white,
              elevation: 2,
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          darkTheme: ThemeData.dark(useMaterial3: true),
          themeMode: themeMode,
          home: WelcomeScreen(
            isDarkMode: themeMode == ThemeMode.dark,
            onThemeChanged: _updateTheme,
          ),
        );
      },
    );
  }
}

/// Main Home Screen where tracking happens
class HomeScreen extends StatefulWidget {
  final bool isDarkMode;
  final Function(bool) onThemeChanged;

  const HomeScreen({
    super.key,
    required this.isDarkMode,
    required this.onThemeChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<Map<String, dynamic>> _entries = [];
  double _dailyGoal = 50.0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  // 'sharedprefence' saves entries and loads them up on reboot
  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    _dailyGoal = prefs.getDouble('dailyGoal') ?? 50.0;

    final entryStrings = prefs.getStringList('entries') ?? [];
    _entries.clear();
    for (var jsonStr in entryStrings) {
      final map = Map<String, dynamic>.from(json.decode(jsonStr));
      _entries.add({
        'grams': map['grams'],
        'label': map['label'] ?? 'Unknown',
        'time': DateTime.parse(map['time']),
      });
    }
    setState(() {});
  }

  // Save entries to local storage
  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('dailyGoal', _dailyGoal);

    final entryStrings = _entries.map((entry) {
      return json.encode({
        'grams': entry['grams'],
        'label': entry['label'],
        'time': (entry['time'] as DateTime).toIso8601String(),
      });
    }).toList();

    await prefs.setStringList('entries', entryStrings);
  }

  // Add a new sugar intake entry
  void _addEntry(double grams, String label) {
    setState(() {
      _entries.add({
        'grams': grams,
        'label': label,
        'time': DateTime.now(),
      });
    });
    _saveData();
  }

  double get _totalSugar =>
      _entries.fold(0.0, (sum, e) => sum + (e['grams'] as double));

  double get _progress => (_totalSugar / _dailyGoal);

  // Allow setting a custom daily goal
  void _setDailyGoal() {
    final controller = TextEditingController(text: _dailyGoal.toString());
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set Daily Goal (g)'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(hintText: 'e.g., 60'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final goal = double.tryParse(controller.text);
              if (goal != null && goal > 0) {
                setState(() {
                  _dailyGoal = goal;
                });
                _saveData();
              }
              Navigator.of(context).pop();
            },
            child: const Text('Set'),
          ),
        ],
      ),
    );
  }

  // Display sugar info dialog when searching products
  void _showSugarDialog(String name, double sugarPer100g) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          name,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.info_outline, size: 48, color: Colors.teal),
            const SizedBox(height: 12),
            Text(
              'This product contains ${sugarPer100g.toStringAsFixed(1)}g sugar per 100g.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              final controller = TextEditingController();
              showDialog(
                context: context,
                builder: (inputCtx) => AlertDialog(
                  title: const Text('Add Intake'),
                  content: TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      hintText: 'Enter grams consumed',
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(inputCtx).pop(),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        final grams = double.tryParse(controller.text);
                        if (grams != null && grams > 0) {
                          final sugarAmount = (grams * sugarPer100g) / 100.0;
                          _addEntry(sugarAmount, name);
                          Navigator.of(inputCtx).pop();
                          _showMessage('Added ${sugarAmount.toStringAsFixed(1)}g sugar.');
                        } else {
                          _showMessage('Please enter a valid number.');
                        }
                      },
                      child: const Text('Add'),
                    ),
                  ],
                ),
              );
            },
            child: const Text('Add to Intake'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // Show a snackbar message
  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sugar Tracker'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'View History',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => HistoryScreen(entries: List<Map<String, dynamic>>.from(_entries)),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SettingsScreen(
                    isDarkMode: widget.isDarkMode,
                    onThemeChanged: widget.onThemeChanged,
                    onClearData: () {
                      setState(() => _entries.clear());
                      _saveData();
                    },
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 20),
          // Circular progress showing intake
          Padding(
            padding: const EdgeInsets.all(16),
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  height: 160,
                  width: 160,
                  child: CircularProgressIndicator(
                    value: _progress > 1.0 ? 1.0 : _progress,
                    strokeWidth: 12,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _progress >= 1.0 ? Colors.red : _progress >= 0.7 ? Colors.orange : Colors.teal,
                    ),
                    backgroundColor: Colors.grey.shade300,
                  ),
                ),
                Column(
                  children: [
                    Text(
                      '${(_progress * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    Text('${_totalSugar.toStringAsFixed(1)} / ${_dailyGoal.toStringAsFixed(1)} g'),
                  ],
                ),
              ],
            ),
          ),
          if (_progress > 1.0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'You are ${(_totalSugar - _dailyGoal).toStringAsFixed(1)}g over your target!',
                style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton(
                onPressed: _lookupSugarContent,
                child: const Text('Lookup Sugar'),
              ),
              ElevatedButton(
                onPressed: () {
                  final gramsController = TextEditingController();
                  final labelController = TextEditingController();
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Add Sugar Intake'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            controller: gramsController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(hintText: 'Enter grams'),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: labelController,
                            decoration: const InputDecoration(hintText: 'What is this? (e.g., Cereal)'),
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            final grams = double.tryParse(gramsController.text);
                            final label = labelController.text.trim().isEmpty
                                ? 'Manual Entry'
                                : labelController.text.trim();
                            if (grams != null && grams > 0) {
                              _addEntry(grams, label);
                              Navigator.of(context).pop();
                              _showMessage('Added $label: ${grams.toStringAsFixed(1)}g');
                            } else {
                              _showMessage('Please enter a valid number.');
                            }
                          },
                          child: const Text('Add'),
                        ),
                      ],
                    ),
                  );
                },
                child: const Text('Add Intake'),
              ),
              ElevatedButton(
                onPressed: _setDailyGoal,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: const Text('Set Goal'),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() => _entries.clear());
                  _saveData();
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('Clear'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.builder(
              itemCount: _entries.length,
              itemBuilder: (context, idx) {
                final e = _entries[idx];
                final grams = e['grams'] as double;
                final label = e['label'] as String;
                final time = e['time'] as DateTime;
                final formattedTime =
                    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                return Card(
                  child: ListTile(
                    title: Text('$label - ${grams.toStringAsFixed(1)} g'),
                    subtitle: Text(formattedTime),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () {
                        setState(() => _entries.removeAt(idx));
                        _saveData();
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // Lookup sugar content using OpenFoodFacts API
  Future<void> _lookupSugarContent() async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Lookup Sugar Content'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Enter product name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                final query = controller.text.trim();
                await Navigator.of(context).maybePop();
                if (query.isEmpty) return;
                if (!mounted) return;

                BuildContext? dialogContext;
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (ctx) {
                    dialogContext = ctx;
                    return const Center(child: CircularProgressIndicator());
                  },
                );

                final configuration = ProductSearchQueryConfiguration(
                  version: ProductQueryVersion.v3,
                  language: OpenFoodFactsLanguage.ENGLISH,
                  parametersList: [
                    SearchTerms(terms: [query]),
                    PageSize(size: 1),
                  ],
                  fields: [
                    ProductField.NUTRIMENTS,
                    ProductField.NAME,
                  ],
                );

                final result = await OpenFoodAPIClient.searchProducts(
                  null,
                  configuration,
                ).timeout(
                  const Duration(seconds: 15),
                  onTimeout: () => throw TimeoutException(''),
                );

                if (dialogContext != null && mounted) {
                  Navigator.of(dialogContext!).pop();
                }

                if (result.products == null || result.products!.isEmpty) {
                  _showMessage('No product found for "$query".');
                } else {
                  final prod = result.products!.first;
                  final name = prod.productName ?? 'Unnamed';
                  final nutriments = prod.nutriments!;
                  final sugar = nutriments.getValue(
                        Nutrient.sugars,
                        PerSize.oneHundredGrams,
                      ) ??
                      0.0;

                  _showSugarDialog(name, sugar);
                }
              } on SocketException {
                _showMessage('No internet connection.');
              } catch (e) {
                _showMessage('Error loading data: $e');
              }
            },
            child: const Text('Search'),
          ),
        ],
      ),
    );
  }
}
