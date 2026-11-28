import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    _db = await openDatabase(
      join(dbPath, 'barang_baik.db'),
      version: 2,
      onCreate: _createDb,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute("ALTER TABLE transactions ADD COLUMN payment_method TEXT NOT NULL DEFAULT 'COD'");
          await db.execute("ALTER TABLE transactions ADD COLUMN payment_status TEXT NOT NULL DEFAULT 'unpaid'");
        }
      },
    );
    return _db!;
  }

  String _hash(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  Future<void> _createDb(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL, email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL, salt TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'user',
        phone TEXT, created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE categories(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE, icon TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE products(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL, category_id INTEGER NOT NULL,
        title TEXT NOT NULL, description TEXT NOT NULL,
        price INTEGER NOT NULL, condition TEXT NOT NULL,
        image_path TEXT, location TEXT,
        status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        FOREIGN KEY(user_id) REFERENCES users(id),
        FOREIGN KEY(category_id) REFERENCES categories(id)
      )
    ''');
    await db.execute('CREATE TABLE favorites(id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, product_id INTEGER NOT NULL, UNIQUE(user_id, product_id))');
    await db.execute('''
      CREATE TABLE transactions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER NOT NULL, buyer_id INTEGER NOT NULL,
        seller_id INTEGER NOT NULL, total INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending', payment_method TEXT NOT NULL DEFAULT 'COD',
        payment_status TEXT NOT NULL DEFAULT 'unpaid', created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE chats(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER NOT NULL, buyer_id INTEGER NOT NULL,
        seller_id INTEGER NOT NULL, created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE messages(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chat_id INTEGER NOT NULL, sender_id INTEGER NOT NULL,
        body TEXT NOT NULL, created_at TEXT NOT NULL
      )
    ''');

    final now = DateTime.now().toIso8601String();
    final salt = 'barangbaik-admin-salt';
    await db.insert('users', {
      'name': 'Administrator',
      'email': 'admin@barangbaik.local',
      'password_hash': _hash('admin123', salt),
      'salt': salt,
      'role': 'admin',
      'created_at': now,
    });
    final cats = [
      ['Elektronik', 'devices'], ['Fashion', 'checkroom'],
      ['Rumah Tangga', 'chair'], ['Olahraga', 'sports_soccer'],
      ['Buku', 'menu_book'], ['Lainnya', 'category']
    ];
    for (final c in cats) {
      await db.insert('categories', {'name': c[0], 'icon': c[1]});
    }
    final users = await db.query('users', where: 'role = ?', whereArgs: ['admin']);
    final adminId = users.first['id'] as int;
    final categoryRows = await db.query('categories');
    final demo = [
      ['Headphone Bekas Mulus', 'Headphone wireless, suara jernih, baterai tahan lama. Kondisi sangat baik.', 150000, 'Sangat Baik', 1],
      ['Tas Ransel', 'Tas ransel harian, resleting normal dan bersih.', 100000, 'Baik', 2],
      ['Lampu Meja Minimalis', 'Lampu meja masih berfungsi dengan baik.', 75000, 'Baik', 3],
    ];
    for (final p in demo) {
      await db.insert('products', {
        'user_id': adminId, 'category_id': categoryRows[(p[4] as int)-1]['id'],
        'title': p[0], 'description': p[1], 'price': p[2],
        'condition': p[3], 'location': 'Palembang',
        'status': 'approved', 'created_at': now,
      });
    }
  }

  Future<Map<String, Object?>?> login(String email, String password) async {
    final db = await database;
    final rows = await db.query('users', where: 'email = ?', whereArgs: [email.trim().toLowerCase()]);
    if (rows.isEmpty) return null;
    final user = rows.first;
    if (_hash(password, user['salt'] as String) != user['password_hash']) return null;
    return user;
  }

  Future<int> register(String name, String email, String password) async {
    final db = await database;
    final salt = DateTime.now().microsecondsSinceEpoch.toString();
    return db.insert('users', {
      'name': name.trim(), 'email': email.trim().toLowerCase(),
      'password_hash': _hash(password, salt), 'salt': salt,
      'role': 'user', 'created_at': DateTime.now().toIso8601String()
    });
  }

  Future<List<Map<String, Object?>>> categories() async =>
      (await database).query('categories', orderBy: 'name');

  Future<List<Map<String, Object?>>> products({String? query, String status = 'approved'}) async {
    final db = await database;
    final args = <Object?>[status];
    var where = 'p.status = ?';
    if (query != null && query.trim().isNotEmpty) {
      where += ' AND (p.title LIKE ? OR p.description LIKE ?)';
      args.add('%${query.trim()}%'); args.add('%${query.trim()}%');
    }
    return db.rawQuery('''
      SELECT p.*, u.name AS seller_name, c.name AS category_name
      FROM products p JOIN users u ON u.id=p.user_id
      JOIN categories c ON c.id=p.category_id
      WHERE $where ORDER BY p.id DESC
    ''', args);
  }

  Future<int> addProduct(Map<String, Object?> data) async =>
      (await database).insert('products', data);

  Future<void> toggleFavorite(int userId, int productId) async {
    final db = await database;
    final rows = await db.query('favorites', where: 'user_id=? AND product_id=?', whereArgs: [userId, productId]);
    if (rows.isEmpty) {
      await db.insert('favorites', {'user_id': userId, 'product_id': productId});
    } else {
      await db.delete('favorites', where: 'user_id=? AND product_id=?', whereArgs: [userId, productId]);
    }
  }

  Future<List<Map<String, Object?>>> favorites(int userId) async {
    final db = await database;
    return db.rawQuery('''
      SELECT p.*, u.name AS seller_name, c.name AS category_name
      FROM favorites f JOIN products p ON p.id=f.product_id
      JOIN users u ON u.id=p.user_id JOIN categories c ON c.id=p.category_id
      WHERE f.user_id=? AND p.status='approved' ORDER BY f.id DESC
    ''', [userId]);
  }

  Future<List<Map<String, Object?>>> allProducts() async {
    final db = await database;
    return db.rawQuery('SELECT p.*, u.name AS seller_name, c.name AS category_name FROM products p JOIN users u ON u.id=p.user_id JOIN categories c ON c.id=p.category_id ORDER BY p.id DESC');
  }

  Future<int> updateProductStatus(int id, String status) async =>
      (await database).update('products', {'status': status}, where: 'id=?', whereArgs: [id]);

  Future<int> deleteProduct(int id) async =>
      (await database).delete('products', where: 'id=?', whereArgs: [id]);

  Future<List<Map<String, Object?>>> users() async =>
      (await database).query('users', orderBy: 'id DESC');

  Future<int> deleteUser(int id) async =>
      (await database).delete('users', where: 'id=? AND role != ?', whereArgs: [id, 'admin']);


  Future<int> createTransaction({required int productId, required int buyerId,
    required int sellerId, required int total, required String paymentMethod}) async {
    final db = await database;
    return db.insert('transactions', {
      'product_id': productId, 'buyer_id': buyerId, 'seller_id': sellerId,
      'total': total, 'status': 'pending', 'payment_method': paymentMethod,
      'payment_status': paymentMethod == 'COD' ? 'pay_on_delivery' : 'waiting_demo',
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> transactionsForUser(int userId) async {
    final db = await database;
    return db.rawQuery('''
      SELECT t.*, p.title AS product_title, b.name AS buyer_name, s.name AS seller_name
      FROM transactions t JOIN products p ON p.id=t.product_id
      JOIN users b ON b.id=t.buyer_id JOIN users s ON s.id=t.seller_id
      WHERE t.buyer_id=? OR t.seller_id=? ORDER BY t.id DESC
    ''', [userId, userId]);
  }

  Future<List<Map<String, Object?>>> allTransactions() async {
    final db = await database;
    return db.rawQuery('''
      SELECT t.*, p.title AS product_title, b.name AS buyer_name, s.name AS seller_name
      FROM transactions t JOIN products p ON p.id=t.product_id
      JOIN users b ON b.id=t.buyer_id JOIN users s ON s.id=t.seller_id
      ORDER BY t.id DESC
    ''');
  }

  Future<int> updateTransactionStatus(int id, String status) async =>
      (await database).update('transactions', {'status': status},
        where: 'id=?', whereArgs: [id]);

  Future<int> createOrGetChat(int productId, int buyerId, int sellerId) async {
    final db = await database;
    final rows = await db.query('chats',
      where: 'product_id=? AND buyer_id=? AND seller_id=?',
      whereArgs: [productId, buyerId, sellerId], limit: 1);
    if (rows.isNotEmpty) return rows.first['id'] as int;
    return db.insert('chats', {'product_id': productId, 'buyer_id': buyerId,
      'seller_id': sellerId, 'created_at': DateTime.now().toIso8601String()});
  }

  Future<List<Map<String, Object?>>> chatsForUser(int userId) async {
    final db = await database;
    return db.rawQuery('''
      SELECT c.*, p.title AS product_title,
      CASE WHEN c.buyer_id=? THEN s.name ELSE b.name END AS other_name,
      (SELECT body FROM messages m WHERE m.chat_id=c.id ORDER BY m.id DESC LIMIT 1) AS last_message
      FROM chats c JOIN products p ON p.id=c.product_id
      JOIN users b ON b.id=c.buyer_id JOIN users s ON s.id=c.seller_id
      WHERE c.buyer_id=? OR c.seller_id=? ORDER BY c.id DESC
    ''', [userId, userId, userId]);
  }

  Future<List<Map<String, Object?>>> messages(int chatId) async {
    final db = await database;
    return db.query('messages', where: 'chat_id=?', whereArgs: [chatId], orderBy: 'id ASC');
  }

  Future<int> sendMessage(int chatId, int senderId, String body) async =>
      (await database).insert('messages', {'chat_id': chatId,
        'sender_id': senderId, 'body': body.trim(),
        'created_at': DateTime.now().toIso8601String()});

  Future<Map<String, int>> stats() async {
    final db = await database;
    Future<int> count(String table, [String? where]) async =>
        Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM $table ${where ?? ''}')) ?? 0;
    return {
      'users': await count('users', "WHERE role='user'"),
      'products': await count('products'),
      'pending': await count('products', "WHERE status='pending'"),
      'transactions': await count('transactions'),
    };
  }
}
