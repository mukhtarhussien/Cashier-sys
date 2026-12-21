import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/store_db.dart';
import '../services/print_service.dart';
import '../utils/format.dart';

const _green = Color(0xFF177449);
const _ink = Color(0xFF1D2924);
const _muted = Color(0xFF68756D);
const _border = Color(0xFFE5EAE6);

Widget sectionTitle(String title, {IconData icon = Icons.circle_outlined}) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [Icon(icon, color: _green), const SizedBox(width: 9), Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: _ink))]),
    );

Widget emptyState(String text) => Padding(padding: const EdgeInsets.symmetric(vertical: 28), child: Center(child: Text(text, style: const TextStyle(color: _muted), textAlign: TextAlign.center)));

void showMessage(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? const Color(0xFFA62929) : _green, behavior: SnackBarBehavior.floating));
}

Future<void> showDebtStatus(BuildContext context, StoreDb db, Map<String, Object?> invoice, VoidCallback onChanged) async {
  var paid = invoice['debt_settled'] == 1;
  final id = invoice['id'] as int;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(builder: (context, setLocal) => AlertDialog(
      title: const Text('حالة الدين'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${invoice['customer'] ?? 'زبون بدون اسم'} — ${money(invoice['total'] as int)}', textAlign: TextAlign.center),
        const SizedBox(height: 12),
        RadioGroup<bool>(
          groupValue: paid,
          onChanged: (value) {
            if (value != null) setLocal(() => paid = value);
          },
          child: Column(children: [
            RadioListTile<bool>(value: false, title: const Text('غير مسدد'), subtitle: const Text('الفلوس بعدها ما وصلت')),
            RadioListTile<bool>(value: true, title: const Text('مسدد'), subtitle: const Text('الفلوس وصلت')),
          ]),
        ),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(dialogContext, paid), child: const Text('حفظ الحالة'))],
    )),
  );
  if (result == null || !context.mounted) return;
  try {
    await db.setDebtStatus(id, result);
    onChanged();
    if (context.mounted) showMessage(context, 'انحفظت حالة الدين');
  } catch (error) {
    if (context.mounted) showMessage(context, error.toString(), error: true);
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.db, required this.revision, required this.onSell, required this.onDebts, required this.onChanged});
  final StoreDb db;
  final int revision;
  final VoidCallback onSell;
  final VoidCallback onDebts;
  final VoidCallback onChanged;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<List<Map<String, Object?>>> _invoices;
  late Future<int> _debts;
  @override
  void initState() { super.initState(); _load(); }
  @override
  void didUpdateWidget(covariant HomePage oldWidget) { super.didUpdateWidget(oldWidget); if (oldWidget.revision != widget.revision) _load(); }
  void _load() { _invoices = widget.db.latestInvoices(); _debts = widget.db.unpaidTotal(); }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(18), children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 12, children: [
          const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('أهلاً بيك', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: _ink)), Text('أحدث الفواتير', style: TextStyle(color: _muted))]),
          FilledButton.icon(onPressed: widget.onSell, icon: const Icon(Icons.add), label: const Text('بيع جديد'), style: FilledButton.styleFrom(minimumSize: const Size(150, 54))),
        ]),
        const SizedBox(height: 18),
        FutureBuilder<int>(future: _debts, builder: (context, snap) => Card(child: ListTile(leading: const CircleAvatar(backgroundColor: Color(0xFFFFF0D4), child: Icon(Icons.account_balance_wallet_outlined, color: Color(0xFF77500B))), title: const Text('ديون غير مسددة'), subtitle: const Text('المبلغ المتبقي على الزبائن'), trailing: Text(money(snap.data ?? 0), style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)), onTap: widget.onDebts))),
        const SizedBox(height: 14),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          sectionTitle('آخر الفواتير', icon: Icons.receipt_long_outlined),
          FutureBuilder<List<Map<String, Object?>>>(future: _invoices, builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: Padding(padding: EdgeInsets.all(18), child: CircularProgressIndicator()));
            final rows = snapshot.data!;
            if (rows.isEmpty) return emptyState('ماكو فواتير لحد الآن.\nاضغط «بيع جديد» حتى تبدأ.');
            return Column(children: rows.map((invoice) {
              final debt = invoice['payment_type'] == 'debt';
              final settled = invoice['debt_settled'] == 1;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(backgroundColor: debt ? const Color(0xFFFFF0D4) : const Color(0xFFE4F4E9), child: Icon(debt ? Icons.schedule : Icons.check, color: debt ? const Color(0xFF77500B) : _green)),
                title: Text('فاتورة #${invoice['id']} — ${invoice['customer'] ?? '—'}', maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(dateTimeText(invoice['created_at'] as String)),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [Text(money(invoice['total'] as int), style: const TextStyle(fontWeight: FontWeight.w800)), Text(debt ? (settled ? 'دين مسدد' : 'دين غير مسدد') : 'واصل', style: TextStyle(fontSize: 12, color: debt && !settled ? const Color(0xFF8A5B0A) : _green))]),
                onTap: debt ? () => showDebtStatus(context, widget.db, invoice, widget.onChanged) : null,
              );
            }).toList());
          }),
        ]))),
      ]);
}

class DebtsPage extends StatefulWidget {
  const DebtsPage({super.key, required this.db, required this.revision, required this.onChanged});
  final StoreDb db;
  final int revision;
  final VoidCallback onChanged;
  @override
  State<DebtsPage> createState() => _DebtsPageState();
}
class _DebtsPageState extends State<DebtsPage> {
  late Future<List<Map<String, Object?>>> _future;
  @override
  void initState() { super.initState(); _future = widget.db.debts(); }
  @override
  void didUpdateWidget(covariant DebtsPage oldWidget) { super.didUpdateWidget(oldWidget); if (oldWidget.revision != widget.revision) _future = widget.db.debts(); }
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(18), children: [
        const Text('الديون', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 8), const Text('اضغط على الحالة حتى تغيّرها إلى مسدد أو غير مسدد.', style: TextStyle(color: _muted)),
        const SizedBox(height: 14),
        FutureBuilder<List<Map<String, Object?>>>(future: _future, builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          if (snap.data!.isEmpty) return Card(child: emptyState('ماكو ديون مسجلة.'));
          return Column(children: snap.data!.map((invoice) {
            final paid = invoice['debt_settled'] == 1;
            return Card(child: ListTile(
              onTap: () => showDebtStatus(context, widget.db, invoice, widget.onChanged),
              leading: CircleAvatar(backgroundColor: paid ? const Color(0xFFE4F4E9) : const Color(0xFFFFF0D4), child: Icon(paid ? Icons.check : Icons.schedule, color: paid ? _green : const Color(0xFF77500B))),
              title: Text(invoice['customer'] as String? ?? 'زبون بدون اسم'),
              subtitle: Text('فاتورة #${invoice['id']} • ${dateTimeText(invoice['created_at'] as String)}'),
              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [Text(money(invoice['total'] as int), style: const TextStyle(fontWeight: FontWeight.w800)), Text(paid ? 'مسدد' : 'غير مسدد', style: TextStyle(color: paid ? _green : const Color(0xFF8A5B0A), fontSize: 12))]),
            ));
          }).toList());
        }),
      ]);
}

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key, required this.db, required this.revision});
  final StoreDb db;
  final int revision;
  @override
  State<ActivityPage> createState() => _ActivityPageState();
}
class _ActivityPageState extends State<ActivityPage> {
  late Future<List<Map<String, Object?>>> _future;
  @override
  void initState() { super.initState(); _future = widget.db.activity(); }
  @override
  void didUpdateWidget(covariant ActivityPage oldWidget) { super.didUpdateWidget(oldWidget); if (oldWidget.revision != widget.revision) _future = widget.db.activity(); }
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(18), children: [
        const Text('سجل التغييرات', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 14),
        FutureBuilder<List<Map<String, Object?>>>(future: _future, builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          if (snap.data!.isEmpty) return Card(child: emptyState('ماكو تغييرات مسجلة لحد الآن.'));
          return Card(child: Column(children: snap.data!.map((row) => ListTile(leading: const Icon(Icons.history, color: _green), title: Text(row['action'] as String), subtitle: Text(row['details'] as String), trailing: Text(dateTimeText(row['created_at'] as String), style: const TextStyle(fontSize: 11, color: _muted)))).toList()));
        }),
      ]);
}

class ProductPage extends StatefulWidget {
  const ProductPage({super.key, required this.db, required this.revision, required this.onChanged});
  final StoreDb db;
  final int revision;
  final VoidCallback onChanged;
  @override
  State<ProductPage> createState() => _ProductPageState();
}
class _ProductPageState extends State<ProductPage> {
  late Future<List<Map<String, Object?>>> _future;
  String _filter = '';
  @override
  void initState() { super.initState(); _future = widget.db.products(); }
  @override
  void didUpdateWidget(covariant ProductPage oldWidget) { super.didUpdateWidget(oldWidget); if (oldWidget.revision != widget.revision) _reload(); }
  void _reload() => setState(() => _future = widget.db.products(_filter));

  Future<void> _editDialog([Map<String, Object?>? product]) async {
    final name = TextEditingController(text: product?['name'] as String? ?? '');
    final price = TextEditingController(text: product?['price']?.toString() ?? '');
    final stock = TextEditingController(text: product?['stock']?.toString() ?? '0');
    final barcode = TextEditingController(text: product?['barcode'] as String? ?? '');
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setLocal) => AlertDialog(
      title: Text(product == null ? 'إضافة مادة' : 'تعديل المادة'),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: name, autofocus: product == null, decoration: const InputDecoration(labelText: 'اسم المادة'), validator: (v) => v == null || v.trim().isEmpty ? 'اكتب اسم المادة' : null),
        const SizedBox(height: 10),
        TextFormField(controller: price, decoration: const InputDecoration(labelText: 'السعر بالدينار'), keyboardType: TextInputType.number, validator: _nonNegative),
        const SizedBox(height: 10),
        TextFormField(controller: stock, decoration: const InputDecoration(labelText: 'الكمية بالمخزون'), keyboardType: TextInputType.number, validator: _nonNegative),
        const SizedBox(height: 10),
        TextFormField(controller: barcode, decoration: InputDecoration(labelText: 'الباركود أو QR (اختياري)', hintText: 'اتركه فارغاً ليحفظ NULL', suffixIcon: IconButton(tooltip: 'مسح بالكاميرا', onPressed: () async { final code = await scanCode(context); if (code != null) setLocal(() => barcode.text = code); }, icon: const Icon(Icons.qr_code_scanner))),),
        const Align(alignment: Alignment.centerRight, child: Padding(padding: EdgeInsets.only(top: 4), child: Text('بدون باركود؟ اترك الحقل فارغاً.', style: TextStyle(fontSize: 12, color: _muted)))),
      ])))),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')), FilledButton(onPressed: () async {
        if (!formKey.currentState!.validate()) return;
        try {
          if (product == null) {
            await widget.db.addProduct(name: name.text, price: int.parse(price.text), stock: int.parse(stock.text), barcode: barcode.text);
          } else {
            await widget.db.updateProduct(id: product['id'] as int, name: name.text, price: int.parse(price.text), stock: int.parse(stock.text), barcode: barcode.text);
          }
          if (dialogContext.mounted) Navigator.pop(dialogContext);
          _reload(); widget.onChanged();
          if (mounted) showMessage(this.context, product == null ? 'انضافت المادة' : 'انحفظت التغييرات');
        } catch (error) { if (mounted) showMessage(this.context, 'تعذر الحفظ: $error', error: true); }
      }, child: const Text('حفظ'))],
    )));
    name.dispose(); price.dispose(); stock.dispose(); barcode.dispose();
  }

  String? _nonNegative(String? value) { final number = int.tryParse(value ?? ''); return number == null || number < 0 ? 'اكتب رقماً صحيحاً' : null; }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(onPressed: () => _editDialog(), backgroundColor: _green, foregroundColor: Colors.white, icon: const Icon(Icons.add), label: const Text('إضافة مادة')),
        body: ListView(padding: const EdgeInsets.all(18), children: [
          const Text('المواد والأسعار', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 12),
          TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'ابحث عن مادة أو باركود'), onChanged: (value) { _filter = value; _reload(); }),
          const SizedBox(height: 12),
          FutureBuilder<List<Map<String, Object?>>>(future: _future, builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.data!.isEmpty) return Card(child: emptyState('ماكو مواد بعد. أضف أول مادة من زر «إضافة مادة».'));
            return Column(children: snap.data!.map((product) => Card(child: ListTile(
              onTap: () => _editDialog(product),
              leading: const CircleAvatar(backgroundColor: Color(0xFFEAF5EE), child: Icon(Icons.inventory_2_outlined, color: _green)),
              title: Text(product['name'] as String),
              subtitle: Text('${product['barcode'] ?? 'بدون باركود'} • ${product['stock_tracked'] == 1 ? 'المخزون ${product['stock']}' : 'المخزون غير محسوب'}'),
              trailing: Text(money(product['price'] as int), style: const TextStyle(fontWeight: FontWeight.w800)),
            ))).toList());
          }),
          const SizedBox(height: 80),
        ]),
      );
}

Future<String?> scanCode(BuildContext context) => Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const CodeScannerPage()));

class CodeScannerPage extends StatefulWidget {
  const CodeScannerPage({super.key});
  @override
  State<CodeScannerPage> createState() => _CodeScannerPageState();
}
class _CodeScannerPageState extends State<CodeScannerPage> {
  final MobileScannerController _controller = MobileScannerController(facing: CameraFacing.back, detectionSpeed: DetectionSpeed.noDuplicates);
  bool _sent = false;
  @override
  void dispose() { unawaited(_controller.dispose()); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('امسح باركود أو QR')),
        body: Stack(children: [
          MobileScanner(controller: _controller, onDetect: (capture) {
            if (_sent) return;
            for (final barcode in capture.barcodes) {
              final value = barcode.rawValue?.trim();
              if (value != null && value.isNotEmpty) { _sent = true; Navigator.of(context).pop(value); return; }
            }
          }, errorBuilder: (context, error) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.no_photography_outlined, size: 52, color: _muted), const SizedBox(height: 12), Text('ما قدرنا نشغّل الكاميرا. تأكد من إذن الكاميرا من إعدادات الجهاز. (${error.errorCode.name})', textAlign: TextAlign.center)])))),
          IgnorePointer(child: Center(child: Container(width: 270, height: 180, decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 3), borderRadius: BorderRadius.circular(18))))),
          const Positioned(bottom: 28, left: 18, right: 18, child: Text('وجّه الكاميرا نحو الباركود أو QR', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 8, color: Colors.black)]))),
        ]),
      );
}

class _CartLine {
  _CartLine({required this.id, required this.name, required this.price, this.quantity = 1});
  final int? id;
  final String name;
  final int price;
  int quantity;
}

class SellPage extends StatefulWidget {
  const SellPage({super.key, required this.db, required this.onSaved});
  final StoreDb db;
  final VoidCallback onSaved;
  @override
  State<SellPage> createState() => _SellPageState();
}
class _SellPageState extends State<SellPage> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _manualName = TextEditingController();
  final TextEditingController _manualPrice = TextEditingController();
  final TextEditingController _manualQuantity = TextEditingController(text: '1');
  final Map<String, _CartLine> _cart = {};
  List<Map<String, Object?>> _matches = [];
  Timer? _timer;
  bool _manual = false;
  bool _saving = false;

  @override
  void dispose() { _timer?.cancel(); _search.dispose(); _manualName.dispose(); _manualPrice.dispose(); _manualQuantity.dispose(); super.dispose(); }

  Future<void> _searchChanged(String value) async {
    _timer?.cancel();
    if (value.trim().length < 2) { setState(() { _matches = []; _manual = false; }); return; }
    _timer = Timer(const Duration(milliseconds: 180), () async {
      final rows = await widget.db.products(value.trim());
      if (!mounted || _search.text.trim() != value.trim()) return;
      setState(() { _matches = rows; _manual = rows.isEmpty; if (_manual) _manualName.text = value.trim(); });
    });
  }

  void _addProduct(Map<String, Object?> product) {
    final id = product['id'] as int;
    final key = 'product:$id';
    setState(() {
      final existing = _cart[key];
      if (existing == null) _cart[key] = _CartLine(id: id, name: product['name'] as String, price: product['price'] as int);
      else existing.quantity++;
      _matches = []; _manual = false; _search.clear();
    });
  }

  Future<void> _submitEntry(String value) async {
    final query = value.trim();
    if (query.isEmpty) return;
    final rows = await widget.db.products(query);
    if (rows.length == 1 && (rows.first['barcode'] == query || (rows.first['name'] as String).toLowerCase() == query.toLowerCase())) {
      _addProduct(rows.first); return;
    }
    if (rows.isNotEmpty) { setState(() { _matches = rows; _manual = false; }); return; }
    setState(() { _manual = true; _matches = []; _manualName.text = query; });
  }

  Future<void> _manualAdd() async {
    final name = _manualName.text.trim();
    final price = int.tryParse(_manualPrice.text);
    final quantity = int.tryParse(_manualQuantity.text);
    if (name.isEmpty || price == null || price < 0 || quantity == null || quantity < 1) { showMessage(context, 'اكتب الاسم والسعر والكمية بشكل صحيح', error: true); return; }
    setState(() {
      final key = 'manual:${DateTime.now().microsecondsSinceEpoch}';
      _cart[key] = _CartLine(id: null, name: name, price: price, quantity: quantity);
      _search.clear(); _manualPrice.clear(); _manualQuantity.text = '1'; _manual = false;
    });
    showMessage(context, 'انضافت للفاتورة، وتنحفظ ضمن المواد بعد إتمام البيع');
  }

  int get _total => _cart.values.fold(0, (sum, line) => sum + line.price * line.quantity);

  Future<String?> _askCustomer() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(context: context, builder: (context) => AlertDialog(
      title: const Text('تسجيل دين'),
      content: TextField(controller: controller, autofocus: true, decoration: const InputDecoration(labelText: 'اسم الزبون', hintText: 'الاسم مطلوب')),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')), FilledButton(onPressed: () { if (controller.text.trim().isNotEmpty) Navigator.pop(context, controller.text.trim()); }, child: const Text('متابعة'))],
    ));
    controller.dispose();
    return result;
  }

  Future<void> _checkout(bool debt) async {
    if (_cart.isEmpty || _saving) { if (_cart.isEmpty) showMessage(context, 'أضف مادة أولاً', error: true); return; }
    final customer = debt ? await _askCustomer() : null;
    if (debt && (customer == null || customer.isEmpty)) return;
    setState(() => _saving = true);
    final lines = _cart.values.map((line) => <String, Object?>{'id': line.id, 'name': line.name, 'price': line.price, 'quantity': line.quantity}).toList();
    try {
      final id = await widget.db.saveSale(lines: lines, debt: debt, customer: customer);
      if (!mounted) return;
      await showDialog<void>(context: context, barrierDismissible: false, builder: (context) => AlertDialog(
        icon: const Icon(Icons.check_circle_outline, color: _green, size: 42),
        title: const Text('انحفظت الفاتورة'),
        content: Text('رقم الفاتورة #$id\nالمجموع ${money(_total)}', textAlign: TextAlign.center),
        actions: [
          TextButton.icon(onPressed: () async { try { await PrintService.printReceipt(invoiceId: id, customer: customer ?? '', debt: debt, lines: lines, total: _total); } catch (error) { if (context.mounted) showMessage(context, 'تعذرت الطباعة: $error', error: true); } }, icon: const Icon(Icons.print_outlined), label: const Text('طباعة وصل')),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('بيع آخر')),
        ],
      ));
      if (!mounted) return;
      widget.onSaved();
    } catch (error) {
      if (mounted) showMessage(context, error.toString().replaceFirst('Bad state: ', ''), error: true);
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _scan() async {
    final code = await scanCode(context);
    if (code != null && mounted) { _search.text = code; await _submitEntry(code); }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(18), children: [
        Row(children: [const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('بيع جديد', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: _ink)), Text('امسح المادة أو ابحث عنها بالاسم', style: TextStyle(color: _muted))])), TextButton.icon(onPressed: widget.onSaved, icon: const Icon(Icons.arrow_forward), label: const Text('رجوع'))]),
        const SizedBox(height: 14),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('الباركود أو اسم المادة', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(children: [Expanded(child: TextField(controller: _search, autofocus: true, onChanged: _searchChanged, onSubmitted: _submitEntry, textInputAction: TextInputAction.search, decoration: const InputDecoration(hintText: 'اكتب اسم المادة أو امسح الباركود', prefixIcon: Icon(Icons.search)))), const SizedBox(width: 8), IconButton.filledTonal(tooltip: 'مسح بالكاميرا', onPressed: _scan, icon: const Icon(Icons.qr_code_scanner, color: _green), style: IconButton.styleFrom(minimumSize: const Size(54, 54)))]),
          const Padding(padding: EdgeInsets.only(top: 8, bottom: 4), child: Text('ينصح باستخدام مسح الباركود. قارئ USB يشتغل مثل الكيبورد، وتكدر تكتب اسم المادة.', style: TextStyle(color: _muted, fontSize: 13))),
          if (_matches.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final product in _matches) ListTile(dense: true, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), tileColor: const Color(0xFFF5F8F5), title: Text(product['name'] as String), subtitle: Text(product['stock_tracked'] == 1 ? 'المخزون ${product['stock']}' : 'المخزون غير محسوب'), trailing: Text(money(product['price'] as int), style: const TextStyle(fontWeight: FontWeight.w800)), onTap: () => _addProduct(product)),
          ],
          if (_manual) ...[
            const SizedBox(height: 8),
            Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFF5F8F5), borderRadius: BorderRadius.circular(12), border: Border.all(color: _border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('المادة مو مسجلة', style: TextStyle(fontWeight: FontWeight.w800)),
              const Text('اكتب سعرها وكميتها. تنحفظ ضمن المواد بعد إتمام البيع.', style: TextStyle(color: _muted, fontSize: 13)),
              const SizedBox(height: 10),
              TextField(controller: _manualName, decoration: const InputDecoration(labelText: 'اسم المادة')),
              const SizedBox(height: 8),
              Row(children: [Expanded(child: TextField(controller: _manualPrice, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر بالدينار'))), const SizedBox(width: 8), SizedBox(width: 100, child: TextField(controller: _manualQuantity, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية')))]),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _manualAdd, icon: const Icon(Icons.add), label: const Text('إضافة للفاتورة'))),
            ])),
          ],
        ]))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          sectionTitle('مواد الفاتورة', icon: Icons.receipt_long_outlined),
          if (_cart.isEmpty) emptyState('امسح أول مادة أو اكتب اسمها للبدء.')
          else for (final entry in _cart.entries.toList()) _cartTile(entry.key, entry.value),
          const Divider(height: 24),
          Row(children: [const Text('المجموع', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)), const Spacer(), Text(money(_total), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: _green))]),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: FilledButton.icon(onPressed: _saving ? null : () => _checkout(false), icon: const Icon(Icons.payments_outlined), label: Text(_saving ? 'جارٍ الحفظ…' : 'وصلت الفلوس'), style: FilledButton.styleFrom(minimumSize: const Size(0, 54)))), const SizedBox(width: 8), Expanded(child: FilledButton.icon(onPressed: _saving ? null : () => _checkout(true), icon: const Icon(Icons.menu_book_outlined), label: const Text('دين'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFF1D9), foregroundColor: const Color(0xFF77500B), minimumSize: const Size(0, 54))))]),
        ]))),
        const SizedBox(height: 20),
      ]);

  Widget _cartTile(String key, _CartLine line) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(line.name, style: const TextStyle(fontWeight: FontWeight.w700)), Text('${money(line.price)} × ${line.quantity}', style: const TextStyle(color: _muted, fontSize: 13))])),
          IconButton(onPressed: () => setState(() { line.quantity--; if (line.quantity < 1) _cart.remove(key); }), tooltip: 'تقليل', icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFB85A43))),
          Text('${line.quantity}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          IconButton(onPressed: () => setState(() => line.quantity++), tooltip: 'زيادة', icon: const Icon(Icons.add_circle_outline, color: _green)),
          IconButton(onPressed: () => setState(() => _cart.remove(key)), tooltip: 'حذف', icon: const Icon(Icons.delete_outline, color: Color(0xFFB85A43))),
        ]),
      );
}

class ReportPage extends StatefulWidget {
  const ReportPage({super.key, required this.db, required this.revision});
  final StoreDb db;
  final int revision;
  @override
  State<ReportPage> createState() => _ReportPageState();
}
class _ReportPageState extends State<ReportPage> {
  late final TextEditingController _from;
  late final TextEditingController _to;
  List<Map<String, Object?>>? _rows;
  bool _loading = false;
  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _from = TextEditingController(text: dateText(today.subtract(const Duration(days: 7))));
    _to = TextEditingController(text: dateText(today));
  }
  @override
  void dispose() { _from.dispose(); _to.dispose(); super.dispose(); }

  Future<void> _load() async {
    final pattern = RegExp(r'^\d{4}/\d{2}/\d{2}$');
    if (!pattern.hasMatch(_from.text) || !pattern.hasMatch(_to.text)) { showMessage(context, 'اكتب التاريخ بصيغة سنة/شهر/يوم مثل 2026/12/21', error: true); return; }
    try {
      final from = DateTime.parse(_from.text.replaceAll('/', '-'));
      final to = DateTime.parse(_to.text.replaceAll('/', '-'));
      if (dateText(from) != _from.text || dateText(to) != _to.text || to.isBefore(from)) throw FormatException('invalid date range');
      setState(() => _loading = true);
      final rows = await widget.db.report(_from.text, _to.text);
      if (mounted) setState(() { _rows = rows; _loading = false; });
    } on FormatException {
      showMessage(context, 'تأكد من صحة التاريخ وأن تاريخ النهاية بعد البداية', error: true);
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _total => (_rows ?? []).fold(0, (sum, row) => sum + (row['total'] as int));
  int get _paid => (_rows ?? []).fold(0, (sum, row) => sum + ((row['payment_type'] == 'paid' || row['debt_settled'] == 1) ? row['total'] as int : 0));

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(18), children: [
        const Text('طباعة تقرير', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          Row(children: [Expanded(child: TextField(controller: _from, textDirection: TextDirection.ltr, keyboardType: TextInputType.datetime, decoration: const InputDecoration(labelText: 'من (سنة/شهر/يوم)', hintText: '2026/12/21'))), const SizedBox(width: 8), Expanded(child: TextField(controller: _to, textDirection: TextDirection.ltr, keyboardType: TextInputType.datetime, decoration: const InputDecoration(labelText: 'إلى (سنة/شهر/يوم)', hintText: '2026/12/21')))]),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: FilledButton.icon(onPressed: _loading ? null : _load, icon: const Icon(Icons.search), label: const Text('عرض التقرير'))), const SizedBox(width: 8), IconButton.filledTonal(tooltip: 'طباعة التقرير', onPressed: _rows == null ? null : () => PrintService.printReport(from: _from.text, to: _to.text, invoices: _rows!).catchError((error) => showMessage(context, 'تعذرت الطباعة: $error', error: true)), icon: const Icon(Icons.print_outlined))]),
        ]))),
        if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
        if (_rows != null && !_loading) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _stat('الفواتير', '${_rows!.length}', Icons.receipt_long_outlined),
            _stat('المبيعات', money(_total), Icons.point_of_sale),
            _stat('واصل', money(_paid), Icons.payments_outlined),
            _stat('دين غير مسدد', money(_total - _paid), Icons.schedule),
          ]),
          const SizedBox(height: 12),
          Card(child: _rows!.isEmpty ? emptyState('ماكو فواتير بهالفترة.') : Column(children: _rows!.map((row) => ListTile(title: Text('فاتورة #${row['id']} — ${row['customer'] ?? '—'}'), subtitle: Text(dateTimeText(row['created_at'] as String)), trailing: Text(money(row['total'] as int), style: const TextStyle(fontWeight: FontWeight.w800)))).toList())),
        ],
      ]);

  Widget _stat(String label, String value, IconData icon) => SizedBox(width: 220, child: Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: _green), const SizedBox(height: 8), Text(label, style: const TextStyle(color: _muted)), Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17))]))));
}
