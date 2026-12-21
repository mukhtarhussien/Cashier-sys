import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class StoreDb {
  StoreDb._();
  static final StoreDb instance = StoreDb._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final root = await getDatabasesPath();
    _database = await openDatabase(
      p.join(root, 'dukkani_flutter.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''CREATE TABLE products(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          barcode TEXT UNIQUE,
          name TEXT NOT NULL,
          price INTEGER NOT NULL CHECK(price >= 0),
          stock INTEGER NOT NULL DEFAULT 0 CHECK(stock >= 0),
          stock_tracked INTEGER NOT NULL DEFAULT 1
        )''');
        await db.execute('''CREATE TABLE invoices(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          customer TEXT,
          payment_type TEXT NOT NULL CHECK(payment_type IN ('paid','debt')),
          debt_settled INTEGER NOT NULL DEFAULT 0,
          total INTEGER NOT NULL,
          created_at TEXT NOT NULL
        )''');
        await db.execute('''CREATE TABLE invoice_items(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          invoice_id INTEGER NOT NULL REFERENCES invoices(id),
          product_id INTEGER NOT NULL REFERENCES products(id),
          product_name TEXT NOT NULL,
          quantity INTEGER NOT NULL,
          unit_price INTEGER NOT NULL
        )''');
        await db.execute('''CREATE TABLE activity_log(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          action TEXT NOT NULL,
          details TEXT NOT NULL,
          created_at TEXT NOT NULL
        )''');
      },
    );
    return _database!;
  }

  String _now() => DateTime.now().toIso8601String();

  Future<List<Map<String, Object?>>> products([String query = '']) async {
    final db = await database;
    final q = query.trim();
    if (q.isEmpty) return db.query('products', orderBy: 'name COLLATE NOCASE');
    return db.query('products', where: 'barcode = ? OR name LIKE ?', whereArgs: [q, '%$q%'], orderBy: 'name COLLATE NOCASE', limit: 20);
  }

  Future<List<Map<String, Object?>>> latestInvoices() async {
    final db = await database;
    return db.query('invoices', orderBy: 'id DESC', limit: 12);
  }

  Future<int> unpaidTotal() async {
    final db = await database;
    final rows = await db.rawQuery("SELECT COALESCE(SUM(total),0) AS total FROM invoices WHERE payment_type='debt' AND debt_settled=0");
    return (rows.first['total'] as num).toInt();
  }

  Future<List<Map<String, Object?>>> debts() async {
    final db = await database;
    return db.query('invoices', where: "payment_type='debt'", orderBy: 'debt_settled ASC, id DESC');
  }

  Future<List<Map<String, Object?>>> activity() async {
    final db = await database;
    return db.query('activity_log', orderBy: 'id DESC', limit: 150);
  }

  Future<int> addProduct({required String name, required int price, required int stock, String? barcode}) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert('products', {
        'barcode': barcode == null || barcode.trim().isEmpty ? null : barcode.trim(),
        'name': name.trim(), 'price': price, 'stock': stock, 'stock_tracked': 1,
      });
      await txn.insert('activity_log', {'action': 'إضافة مادة', 'details': '$name، السعر $price، المخزون $stock', 'created_at': _now()});
      return id;
    });
  }

  Future<void> updateProduct({required int id, required String name, required int price, required int stock, String? barcode}) async {
    final db = await database;
    await db.transaction((txn) async {
      final oldRows = await txn.query('products', where: 'id=?', whereArgs: [id], limit: 1);
      if (oldRows.isEmpty) return;
      final old = oldRows.first;
      final nextBarcode = barcode == null || barcode.trim().isEmpty ? null : barcode.trim();
      await txn.update('products', {'name': name.trim(), 'price': price, 'stock': stock, 'barcode': nextBarcode, 'stock_tracked': 1}, where: 'id=?', whereArgs: [id]);
      final changes = <String>[];
      if (old['price'] != price) changes.add('السعر ${old['price']} ← $price');
      if (old['stock'] != stock) changes.add('المخزون ${old['stock']} ← $stock');
      if (old['name'] != name.trim()) changes.add('الاسم ${old['name']} ← ${name.trim()}');
      if (old['barcode'] != nextBarcode) changes.add('الباركود ${old['barcode'] ?? 'بدون'} ← ${nextBarcode ?? 'بدون'}');
      if (changes.isNotEmpty) {
        await txn.insert('activity_log', {'action': 'تعديل مادة', 'details': '${old['name']}: ${changes.join('، ')}', 'created_at': _now()});
      }
    });
  }

  Future<int> saveSale({required List<Map<String, Object?>> lines, required bool debt, String? customer}) async {
    if (lines.isEmpty) throw StateError('أضف مادة قبل إتمام البيع');
    if (debt && (customer == null || customer.trim().isEmpty)) throw StateError('اسم الزبون مطلوب للدين');
    final db = await database;
    return db.transaction((txn) async {
      final resolved = <({int id, String name, int price, int quantity, bool tracked})>[];
      var total = 0;
      for (final line in lines) {
        final quantity = line['quantity'] as int;
        if (quantity < 1) throw StateError('الكمية لازم تكون واحد أو أكثر');
        Map<String, Object?>? product;
        final rawId = line['id'];
        if (rawId is int) {
          final matches = await txn.query('products', where: 'id=?', whereArgs: [rawId], limit: 1);
          if (matches.isNotEmpty) product = matches.first;
        } else {
          final name = (line['name'] as String? ?? '').trim();
          final price = line['price'] as int? ?? -1;
          if (name.isEmpty || price < 0) throw StateError('اكتب اسم المادة وسعرها');
          final matches = await txn.query('products', where: 'lower(name)=lower(?)', whereArgs: [name], limit: 1);
          if (matches.isNotEmpty) {
            product = matches.first;
          } else {
            final id = await txn.insert('products', {'barcode': null, 'name': name, 'price': price, 'stock': 0, 'stock_tracked': 0});
            product = {'id': id, 'name': name, 'price': price, 'stock': 0, 'stock_tracked': 0};
            await txn.insert('activity_log', {'action': 'إضافة مادة من البيع', 'details': '$name بسعر $price دينار', 'created_at': _now()});
          }
        }
        if (product == null) throw StateError('المادة مو موجودة');
        final tracked = (product['stock_tracked'] as int) == 1;
        if (tracked && (product['stock'] as int) < quantity) throw StateError('الكمية بالمخزون ما تكفي: ${product['name']}');
        final price = product['price'] as int;
        resolved.add((id: product['id'] as int, name: product['name'] as String, price: price, quantity: quantity, tracked: tracked));
        total += price * quantity;
      }
      final invoiceId = await txn.insert('invoices', {
        'customer': customer?.trim(), 'payment_type': debt ? 'debt' : 'paid', 'debt_settled': 0,
        'total': total, 'created_at': _now(),
      });
      for (final line in resolved) {
        await txn.insert('invoice_items', {'invoice_id': invoiceId, 'product_id': line.id, 'product_name': line.name, 'quantity': line.quantity, 'unit_price': line.price});
        if (line.tracked) await txn.rawUpdate('UPDATE products SET stock=stock-? WHERE id=?', [line.quantity, line.id]);
      }
      await txn.insert('activity_log', {'action': 'بيع', 'details': 'فاتورة رقم $invoiceId بمبلغ $total دينار', 'created_at': _now()});
      return invoiceId;
    });
  }

  Future<void> setDebtStatus(int id, bool settled) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('invoices', where: "id=? AND payment_type='debt'", whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('الفاتورة مو موجودة');
      if ((rows.first['debt_settled'] as int) == (settled ? 1 : 0)) return;
      await txn.update('invoices', {'debt_settled': settled ? 1 : 0}, where: 'id=?', whereArgs: [id]);
      await txn.insert('activity_log', {'action': 'تغيير حالة دين', 'details': 'الفاتورة رقم $id: ${settled ? 'مسدد' : 'غير مسدد'}', 'created_at': _now()});
    });
  }

  Future<List<Map<String, Object?>>> report(String from, String to) async {
    final db = await database;
    return db.query('invoices', where: 'date(created_at) BETWEEN date(?) AND date(?)', whereArgs: [from.replaceAll('/', '-'), to.replaceAll('/', '-')], orderBy: 'id');
  }
}
