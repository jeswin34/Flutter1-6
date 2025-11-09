import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'dart:io';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Force database creation on app start
  final dbHelper = DatabaseHelper();
  await dbHelper.insertHistory("DB Initialized");

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Currency Converter',
      theme: ThemeData(primarySwatch: Colors.blue),
      initialRoute: '/',
      routes: {
        '/': (context) => const CurrencyConverterScreen(),
        '/details': (context) => const ConversionDetailScreen(),
      },
    );
  }
}

class CurrencyConverterScreen extends StatefulWidget {
  const CurrencyConverterScreen({super.key});

  @override
  State<CurrencyConverterScreen> createState() =>
      _CurrencyConverterScreenState();
}

class _CurrencyConverterScreenState extends State<CurrencyConverterScreen> {
  static const Map<String, double> _defaultRates = {
    "USD": 1.0,
    "INR": 83.0,
    "EUR": 0.92,
    "GBP": 0.78,
    "JPY": 156.0,
  };

  final Map<String, double> _extraRates = {};
  final List<String> _conversionHistory = [];

  final DatabaseHelper _dbHelper = DatabaseHelper();

  @override
  void initState() {
    super.initState();
    _loadExtraRates();
    _loadHistory();
    _printDatabasePath();
  }

  Future<void> _printDatabasePath() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'currency_converter.db');
    print('📍 Database path: $fullPath');
    print('📁 Exists: ${await File(fullPath).exists()}');
  }

  Future<void> _loadHistory() async {
    final data = await _dbHelper.getHistory();
    setState(() {
      _conversionHistory.clear();
      _conversionHistory.addAll(data.map((e) => e['conversion'] as String));
    });
  }

  Future<void> _loadExtraRates() async {
    final savedRates = await _dbHelper.getExtraRates();
    setState(() {
      _extraRates.clear();
      _extraRates.addAll(savedRates);
    });
  }

  Future<void> _addExtraCurrency(String code, double rate) async {
    await _dbHelper.insertOrUpdateRate(code, rate);
    await _loadExtraRates();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("$code added for conversion.")),
    );
  }

  Future<void> _addHistoryItem(String item) async {
    await _dbHelper.insertHistory(item);
    _loadHistory();
  }

  Future<void> _clearHistory() async {
    await _dbHelper.clearHistory();
    _loadHistory();
  }

  Future<void> _deleteHistoryItem(int index) async {
    final data = await _dbHelper.getHistory();
    if (index < data.length) {
      final id = data[index]['id'] as int;
      await _dbHelper.deleteHistory(id);
      _loadHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Currency Converter"),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Default Conversion Rates:",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Column(
              children: _defaultRates.entries.map((entry) {
                return Card(
                  child: ListTile(
                    leading:
                        const Icon(Icons.monetization_on, color: Colors.green),
                    title: Text("${entry.key} = ${entry.value}"),
                  ),
                );
              }).toList(),
            ),
            const Divider(height: 40),
            CurrencyConverterForm(
              defaultRates: _defaultRates,
              extraRates: _extraRates,
              onAddHistoryItem: _addHistoryItem,
            ),
            const SizedBox(height: 20),
            Center(
              child: ElevatedButton.icon(
                onPressed: _clearHistory,
                icon: const Icon(Icons.delete),
                label: const Text("Clear History"),
                style:
                    ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              "Conversion History (tap to view details):",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _conversionHistory.isEmpty
                ? const Text("No conversions yet.")
                : SizedBox(
                    height: 200,
                    child: ListView.builder(
                      itemCount: _conversionHistory.length,
                      itemBuilder: (context, index) {
                        final item = _conversionHistory[index];
                        return Dismissible(
                          key: ValueKey(item),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: Colors.red,
                            alignment: Alignment.centerRight,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 20),
                            child:
                                const Icon(Icons.delete, color: Colors.white),
                          ),
                          onDismissed: (direction) {
                            _deleteHistoryItem(index);
                          },
                          child: Card(
                            child: ListTile(
                              leading: const Icon(Icons.history),
                              title: Text(item),
                              trailing:
                                  const Icon(Icons.arrow_forward_ios, size: 16),
                              onTap: () {
                                Navigator.pushNamed(
                                  context,
                                  '/details',
                                  arguments: item,
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => _addExtraCurrency("JPY", 156.0),
              child: const Text("Add JPY Currency"),
            ),
          ],
        ),
      ),
    );
  }
}

class CurrencyConverterForm extends StatefulWidget {
  final Map<String, double> defaultRates;
  final Map<String, double> extraRates;
  final Function(String) onAddHistoryItem;

  const CurrencyConverterForm({
    super.key,
    required this.defaultRates,
    required this.extraRates,
    required this.onAddHistoryItem,
  });

  @override
  State<CurrencyConverterForm> createState() => _CurrencyConverterFormState();
}

class _CurrencyConverterFormState extends State<CurrencyConverterForm> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();

  String _fromCurrency = "USD";
  String _toCurrency = "INR";
  double _result = 0.0;

  void _convertCurrency() {
    if (_formKey.currentState!.validate()) {
      final amount = double.parse(_amountController.text);
      final fromRate = (widget.extraRates[_fromCurrency] ??
          widget.defaultRates[_fromCurrency])!;
      final toRate =
          (widget.extraRates[_toCurrency] ?? widget.defaultRates[_toCurrency])!;
      setState(() {
        _result = (amount / fromRate) * toRate;
      });
      widget.onAddHistoryItem(
        "$amount $_fromCurrency → ${_result.toStringAsFixed(2)} $_toCurrency",
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dropdownCurrencies = [
      ...widget.defaultRates.keys,
      ...widget.extraRates.keys
    ].toSet().toList();

    return Form(
      key: _formKey,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: "Enter amount",
                    border: OutlineInputBorder(),
                    hintText: "e.g. 100.50",
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return "Please enter an amount";
                    }
                    final parsed = double.tryParse(value);
                    if (parsed == null) return "Enter a valid number";
                    if (parsed <= 0) return "Amount must be greater than zero";
                    if (parsed > 1000000000) return "Amount too large";
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: _convertCurrency,
                child: const Text("Convert"),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _fromCurrency,
                  decoration: const InputDecoration(
                    labelText: "From",
                    border: OutlineInputBorder(),
                  ),
                  items: dropdownCurrencies
                      .map((currency) => DropdownMenuItem(
                            value: currency,
                            child: Text(currency),
                          ))
                      .toList(),
                  onChanged: (value) {
                    setState(() => _fromCurrency = value!);
                  },
                ),
              ),
              IconButton(
                icon: const Icon(Icons.swap_horiz),
                onPressed: () {
                  setState(() {
                    final temp = _fromCurrency;
                    _fromCurrency = _toCurrency;
                    _toCurrency = temp;
                  });
                },
              ),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _toCurrency,
                  decoration: const InputDecoration(
                    labelText: "To",
                    border: OutlineInputBorder(),
                  ),
                  items: dropdownCurrencies
                      .map((currency) => DropdownMenuItem(
                            value: currency,
                            child: Text(currency),
                          ))
                      .toList(),
                  onChanged: (value) {
                    setState(() => _toCurrency = value!);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            "Result: ${_result.toStringAsFixed(2)} $_toCurrency",
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class ConversionDetailScreen extends StatelessWidget {
  const ConversionDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final conversionText =
        ModalRoute.of(context)!.settings.arguments as String?;
    return Scaffold(
      appBar: AppBar(title: const Text("Conversion Details")),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Card(
            elevation: 4,
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.info, size: 60, color: Colors.blue),
                  const SizedBox(height: 20),
                  Text(
                    conversionText ?? "No data available",
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text("Back"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
