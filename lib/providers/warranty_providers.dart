import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/claim_repository.dart';
import '../data/repositories/product_repository.dart';
import '../domain/models/claim.dart';
import '../domain/models/document.dart';
import '../domain/models/product.dart';

final productRepositoryProvider = Provider<ProductRepository>(
  (ref) => ProductRepository(),
);

final claimRepositoryProvider = Provider<ClaimRepository>(
  (ref) => ClaimRepository(),
);

class ProductsNotifier extends AsyncNotifier<List<Product>> {
  @override
  Future<List<Product>> build() async {
    return ref.read(productRepositoryProvider).getAllProducts();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(productRepositoryProvider).getAllProducts(),
    );
  }

  Future<void> addProduct(
    Product product, {
    List<WarrantyDocument> documents = const [],
  }) async {
    await ref
        .read(productRepositoryProvider)
        .saveProduct(product, documents: documents);
    await refresh();
  }

  Future<void> updateProduct(Product product) async {
    await ref.read(productRepositoryProvider).updateProduct(product);
    await refresh();
  }

  Future<void> deleteProduct(String id) async {
    await ref.read(productRepositoryProvider).deleteProduct(id);
    await refresh();
  }
}

final productsProvider =
    AsyncNotifierProvider<ProductsNotifier, List<Product>>(
  ProductsNotifier.new,
);

final productDocumentsProvider =
    FutureProvider.family<List<WarrantyDocument>, String>((ref, productId) {
  return ref.read(productRepositoryProvider).getDocumentsForProduct(productId);
});

class ClaimsNotifier extends AsyncNotifier<List<Claim>> {
  @override
  Future<List<Claim>> build() async {
    return ref.read(claimRepositoryProvider).getAllClaims();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(claimRepositoryProvider).getAllClaims(),
    );
  }

  Future<void> addClaim(Claim claim) async {
    await ref.read(claimRepositoryProvider).saveClaim(claim);
    await refresh();
  }

  Future<void> updateStatus(String id, ClaimStatus status) async {
    await ref.read(claimRepositoryProvider).updateClaimStatus(id, status);
    await refresh();
  }

  Future<void> deleteClaim(String id) async {
    await ref.read(claimRepositoryProvider).deleteClaim(id);
    await refresh();
  }
}

final claimsProvider = AsyncNotifierProvider<ClaimsNotifier, List<Claim>>(
  ClaimsNotifier.new,
);

/// Active navigation tab in MainShell (0: Dashboard, 1: Devices, 2: Claims)
class SelectedTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) => state = index;
}

final selectedTabProvider = NotifierProvider<SelectedTabNotifier, int>(
  SelectedTabNotifier.new,
);

/// Quick status filter for DeviceListScreen when navigating from Dashboard cards
class DeviceStatusFilterNotifier extends Notifier<WarrantyStatus?> {
  @override
  WarrantyStatus? build() => null;

  void setFilter(WarrantyStatus? status) => state = status;
}

final deviceStatusFilterProvider =
    NotifierProvider<DeviceStatusFilterNotifier, WarrantyStatus?>(
  DeviceStatusFilterNotifier.new,
);
