import 'package:sqflite/sqflite.dart';

import '../../domain/models/claim.dart';
import '../services/database_service.dart';

class ClaimRepository {
  ClaimRepository({DatabaseService? dbService})
      : _dbService = dbService ?? DatabaseService.instance;

  final DatabaseService _dbService;

  Future<List<Claim>> getAllClaims() async {
    final db = await _dbService.database;
    final rows = await db.query(
      'claims',
      orderBy: 'createdAt DESC',
    );
    return rows.map(Claim.fromMap).toList();
  }

  Future<List<Claim>> getClaimsForProduct(String productId) async {
    final db = await _dbService.database;
    final rows = await db.query(
      'claims',
      where: 'productId = ?',
      whereArgs: [productId],
      orderBy: 'createdAt DESC',
    );
    return rows.map(Claim.fromMap).toList();
  }

  Future<void> saveClaim(Claim claim) async {
    final db = await _dbService.database;
    await db.insert(
      'claims',
      claim.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateClaimStatus(String id, ClaimStatus status) async {
    final db = await _dbService.database;
    await db.update(
      'claims',
      {'status': status.value},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteClaim(String id) async {
    final db = await _dbService.database;
    await db.delete(
      'claims',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
