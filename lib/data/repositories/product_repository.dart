import 'package:sqflite/sqflite.dart';

import '../../domain/models/document.dart';
import '../../domain/models/product.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';

class ProductRepository {
  ProductRepository({
    DatabaseService? dbService,
    NotificationService? notificationService,
  })  : _dbService = dbService ?? DatabaseService.instance,
        _notificationService =
            notificationService ?? NotificationService.instance;

  final DatabaseService _dbService;
  final NotificationService _notificationService;

  Future<List<Product>> getAllProducts() async {
    final db = await _dbService.database;
    final rows = await db.query(
      'products',
      orderBy: 'createdAt DESC',
    );
    return rows.map(Product.fromMap).toList();
  }

  Future<Product?> getProductById(String id) async {
    final db = await _dbService.database;
    final rows = await db.query(
      'products',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Product.fromMap(rows.first);
  }

  Future<void> saveProduct(
    Product product, {
    List<WarrantyDocument> documents = const [],
  }) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.insert(
        'products',
        product.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (final doc in documents) {
        await txn.insert(
          'documents',
          doc.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    await _notificationService.scheduleWarrantyReminders(product);
  }

  Future<void> updateProduct(Product product) async {
    final db = await _dbService.database;
    await db.update(
      'products',
      product.toMap(),
      where: 'id = ?',
      whereArgs: [product.id],
    );
    await _notificationService.scheduleWarrantyReminders(product);
  }

  Future<void> deleteProduct(String id) async {
    final db = await _dbService.database;
    await db.delete(
      'products',
      where: 'id = ?',
      whereArgs: [id],
    );
    await _notificationService.cancelRemindersForProduct(id);
  }

  Future<List<WarrantyDocument>> getDocumentsForProduct(String productId) async {
    final db = await _dbService.database;
    final rows = await db.query(
      'documents',
      where: 'productId = ?',
      whereArgs: [productId],
      orderBy: 'createdAt DESC',
    );
    return rows.map(WarrantyDocument.fromMap).toList();
  }

  Future<void> addDocument(WarrantyDocument document) async {
    final db = await _dbService.database;
    await db.insert(
      'documents',
      document.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteDocument(String documentId) async {
    final db = await _dbService.database;
    await db.delete(
      'documents',
      where: 'id = ?',
      whereArgs: [documentId],
    );
  }
}
