import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const FatortyApp());
}

class FatortyApp extends StatelessWidget {
  const FatortyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'فاتورتي',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
      ),
      home: const HomePage(),
    );
  }
}

class Invoice {
  final String customer;
  final String product;
  final double quantity;
  final double price;
  final double discount;
  final DateTime date;

  Invoice({
    required this.customer,
    required this.product,
    required this.quantity,
    required this.price,
    required this.discount,
    required this.date,
  });

  double get total =>
      (quantity * price - discount).clamp(0, double.infinity).toDouble();

  Map<String, dynamic> toJson() => {
        'customer': customer,
        'product': product,
        'quantity': quantity,
        'price': price,
        'discount': discount,
        'date': date.toIso8601String(),
      };

  factory Invoice.fromJson(Map<String, dynamic> j) => Invoice(
        customer: j['customer'] ?? '',
        product: j['product'] ?? '',
        quantity: (j['quantity'] as num).toDouble(),
        price: (j['price'] as num).toDouble(),
        discount: (j['discount'] as num).toDouble(),
        date: DateTime.parse(j['date']),
      );
}

class InvoiceStore {
  static const key = 'invoices';

  static Future<List<Invoice>> all() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList(key) ?? [];
    return raw
        .map((s) => Invoice.fromJson(jsonDecode(s)))
        .toList()
        .reversed
        .toList();
  }

  static Future<void> add(Invoice invoice) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList(key) ?? [];
    raw.add(jsonEncode(invoice.toJson()));
    await p.setStringList(key, raw);
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Future<void> openHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HistoryPage()),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('فاتورتي')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'أنشئ واحفظ فواتيرك بسهولة',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const InvoicePage(),
                    ),
                  );
                  setState(() {});
                },
                icon: const Icon(Icons.receipt_long),
                label: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'فاتورة جديدة',
                    style: TextStyle(fontSize: 18),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: openHistory,
                icon: const Icon(Icons.history),
                label: const Text('الفواتير السابقة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class InvoicePage extends StatefulWidget {
  const InvoicePage({super.key});

  @override
  State<InvoicePage> createState() => _InvoicePageState();
}

class _InvoicePageState extends State<InvoicePage> {
  final customer = TextEditingController();
  final product = TextEditingController();
  final quantity = TextEditingController(text: '1');
  final price = TextEditingController(text: '0');
  final discount = TextEditingController(text: '0');

  double get total {
    final q = double.tryParse(quantity.text) ?? 0;
    final p = double.tryParse(price.text) ?? 0;
    final d = double.tryParse(discount.text) ?? 0;
    return (q * p - d).clamp(0, double.infinity).toDouble();
  }

  @override
  void initState() {
    super.initState();
    for (final c in [quantity, price, discount]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [
      customer,
      product,
      quantity,
      price,
      discount
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    final invoice = Invoice(
      customer: customer.text.trim(),
      product: product.text.trim(),
      quantity: double.tryParse(quantity.text) ?? 0,
      price: double.tryParse(price.text) ?? 0,
      discount: double.tryParse(discount.text) ?? 0,
      date: DateTime.now(),
    );

    await InvoiceStore.add(invoice);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ الفاتورة')),
    );
  }

  Invoice currentInvoice() => Invoice(
        customer: customer.text.trim(),
        product: product.text.trim(),
        quantity: double.tryParse(quantity.text) ?? 0,
        price: double.tryParse(price.text) ?? 0,
        discount: double.tryParse(discount.text) ?? 0,
        date: DateTime.now(),
      );

  Future<Uint8List> makePdf(Invoice i) async {
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        build: (_) => pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'فاتورة',
                style: pw.TextStyle(
                  fontSize: 28,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Text('الزبون: ${i.customer}'),
              pw.Text('المنتج: ${i.product}'),
              pw.Text('الكمية: ${i.quantity}'),
              pw.Text('السعر: ${i.price.toStringAsFixed(2)}'),
              pw.Text('الخصم: ${i.discount.toStringAsFixed(2)}'),
              pw.SizedBox(height: 20),
              pw.Text(
                'المجموع: ${i.total.toStringAsFixed(2)}',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return doc.save();
  }

  Future<void> sharePdf() async {
    final bytes = await makePdf(currentInvoice());

    await Printing.sharePdf(
      bytes: bytes,
      filename: 'fatorty_invoice.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('فاتورة جديدة')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: customer,
              decoration: const InputDecoration(
                labelText: 'اسم الزبون',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: product,
              decoration: const InputDecoration(
                labelText: 'اسم المنتج',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: quantity,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الكمية',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'السعر',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: discount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'الخصم',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'المجموع',
                      style: TextStyle(fontSize: 20),
                    ),
                    Text(
                      total.toStringAsFixed(2),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: save,
              icon: const Icon(Icons.save),
              label: const Text('حفظ الفاتورة'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: sharePdf,
              icon: const Icon(Icons.share),
              label: const Text('إنشاء PDF ومشاركة'),
            ),
          ],
        ),
      ),
    );
  }
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  late Future<List<Invoice>> invoices;

  @override
  void initState() {
    super.initState();
    invoices = InvoiceStore.all();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الفواتير السابقة')),
        body: FutureBuilder<List<Invoice>>(
          future: invoices,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            final list = snapshot.data!;

            if (list.isEmpty) {
              return const Center(
                child: Text('لا توجد فواتير محفوظة بعد'),
              );
            }

            return ListView.builder(
              itemCount: list.length,
              itemBuilder: (_, index) {
                final i = list[index];

                return ListTile(
                  leading: const Icon(Icons.receipt_long),
                  title: Text(
                    i.customer.isEmpty ? 'زبون' : i.customer,
                  ),
                  subtitle: Text(i.product),
                  trailing: Text(
                    i.total.toStringAsFixed(2),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
