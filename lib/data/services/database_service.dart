import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/claim.dart';
import '../../domain/models/product.dart';

class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  static const String _dbName = 'warranty_box.db';
  static const int _dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);

    return openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE products (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            purchaseDate TEXT NOT NULL,
            warrantyMonths INTEGER NOT NULL,
            warrantyEndDate TEXT NOT NULL,
            serialNumber TEXT NOT NULL,
            seller TEXT NOT NULL,
            imagePath TEXT,
            notes TEXT NOT NULL DEFAULT '',
            isWarrantyConfirmed INTEGER NOT NULL DEFAULT 1,
            createdAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE documents (
            id TEXT PRIMARY KEY,
            productId TEXT NOT NULL,
            type TEXT NOT NULL,
            filePath TEXT NOT NULL,
            createdAt TEXT NOT NULL,
            FOREIGN KEY (productId) REFERENCES products(id) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE claims (
            id TEXT PRIMARY KEY,
            productId TEXT NOT NULL,
            issue TEXT NOT NULL,
            status TEXT NOT NULL,
            attachmentPaths TEXT NOT NULL DEFAULT '[]',
            contactChannel TEXT NOT NULL DEFAULT '',
            createdAt TEXT NOT NULL,
            FOREIGN KEY (productId) REFERENCES products(id) ON DELETE CASCADE
          )
        ''');

        await _seedDemoData(db);
      },
    );
  }

  Future<void> _seedDemoData(Database db) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Demo products consistent with the WarrantyBox specification.
    final macbookPurchase = DateTime(today.year, today.month - 4, today.day);
    final sonyPurchase = today.subtract(const Duration(days: 361));
    final coffeePurchase = DateTime(today.year, today.month - 1, today.day);
    final tvPurchase = DateTime(today.year - 1, today.month - 11, today.day);
    final phonePurchase = DateTime(today.year, today.month - 2, today.day);
    final fryerPurchase = DateTime(today.year - 2, today.month - 2, today.day);

    final demoProducts = [
      Product(
        id: 'demo-macbook-m3',
        name: 'MacBook Pro 14" (M3)',
        category: 'Laptop & PC',
        purchaseDate: macbookPurchase,
        warrantyMonths: 12,
        warrantyEndDate: Product.calculateEndDate(macbookPurchase, 12),
        serialNumber: 'C02YM4K8MD6R',
        seller: 'Điện máy X - Chi nhánh Quận 1',
        notes: 'Bảo hành chính hãng Apple Việt Nam 12 tháng. Kèm sạc MagSafe 70W.',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      Product(
        id: 'demo-sony-wh1000xm5',
        name: 'Tai nghe Sony WH-1000XM5',
        category: 'Âm thanh',
        purchaseDate: sonyPurchase,
        warrantyMonths: 12,
        warrantyEndDate: today.add(const Duration(days: 4)),
        serialNumber: 'SN-XM5-8841209',
        seller: 'CellphoneS - Nguyễn Thị Minh Khai',
        notes: 'Còn 4 ngày hết hạn bảo hành. Nên kiểm tra pin và chống ồn chủ động.',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      Product(
        id: 'demo-coffee-breville',
        name: 'Máy pha cà phê Breville 870XL',
        category: 'Gia dụng',
        purchaseDate: coffeePurchase,
        warrantyMonths: 24,
        warrantyEndDate: Product.calculateEndDate(coffeePurchase, 24),
        serialNumber: 'BRV-870-2026991',
        seller: 'Nguyễn Kim - Trần Hưng Đạo',
        notes: 'Bảo hành điện tử 24 tháng, miễn phí vệ sinh máy lần đầu.',
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      Product(
        id: 'demo-iphone-16-pro',
        name: 'iPhone 16 Pro 256GB',
        category: 'Điện thoại & Tablet',
        purchaseDate: phonePurchase,
        warrantyMonths: 12,
        warrantyEndDate: Product.calculateEndDate(phonePurchase, 12),
        serialNumber: 'F2LZN9Q1P002',
        seller: 'FPT Shop - Lê Lợi',
        notes: 'Gói bảo hành 1 đổi 1 trong 30 ngày đầu, bảo hành hãng 12 tháng.',
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      Product(
        id: 'demo-lg-oled',
        name: 'Smart TV LG OLED C4 55"',
        category: 'TV & Giải trí',
        purchaseDate: tvPurchase,
        warrantyMonths: 24,
        warrantyEndDate: today.add(const Duration(days: 18)),
        serialNumber: 'LG55C4VN77312',
        seller: 'Điện máy Xanh - Thủ Đức',
        notes: 'Bảo hành tận nhà 24 tháng. Hotline LG: 1800-1503.',
        createdAt: now.subtract(const Duration(days: 7)),
      ),
      Product(
        id: 'demo-philips-fryer',
        name: 'Nồi chiên không dầu Philips HD9270',
        category: 'Gia dụng',
        purchaseDate: fryerPurchase,
        warrantyMonths: 24,
        warrantyEndDate: Product.calculateEndDate(fryerPurchase, 24),
        serialNumber: 'PHL-9270-44102',
        seller: 'MediaMart',
        notes: 'Đã hết hạn bảo hành chính hãng, lưu trữ để tra cứu linh kiện.',
        createdAt: now.subtract(const Duration(days: 12)),
      ),
    ];

    for (final product in demoProducts) {
      await db.insert('products', product.toMap());
    }

    final demoClaim = Claim(
      id: 'demo-claim-1',
      productId: 'demo-sony-wh1000xm5',
      issue: 'Tai nghe bên trái thỉnh thoảng rè nhẹ khi bật chế độ chống ồn ANC.',
      status: ClaimStatus.readyToSend,
      contactChannel: 'CellphoneS CSKH - 1800.2097',
      createdAt: now.subtract(const Duration(hours: 6)),
    );
    await db.insert('claims', demoClaim.toMap());
  }
}
