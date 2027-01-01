import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/hardware_component.dart';
import '../models/purchase_order.dart';
import '../services/local_storage_service.dart';
import 'inventory_provider.dart';

/// Offline-first procurement state manager.
///
/// Enforces strict separation between incoming ordered stock and physically
/// received inventory:
/// - `placeOrder`: adds pending order, DOES NOT touch physical stock.
/// - `receiveOrderItems`: idempotent via [receiptId], increments physical stock
///   and writes matching ledger transaction exactly once.
/// - `recordOfflinePurchase`: immediate physical purchase (already received),
///   no pending sticky note generated.
/// - `cancelOrder`: cancels outstanding quantities without erasing prior receipts.
class ProcurementProvider with ChangeNotifier {
  final LocalStorageService _storage;
  final _uuid = const Uuid();

  List<PurchaseOrder> _orders = [];

  ProcurementProvider(this._storage) {
    loadData();
  }

  void loadData() {
    _orders = _storage.loadOrders();
    _orders.sort((a, b) => b.orderDate.compareTo(a.orderDate));
    notifyListeners();
  }

  List<PurchaseOrder> get orders => List.unmodifiable(_orders);

  List<PurchaseOrder> get pendingOrders =>
      _orders.where((o) => o.isPending).toList();

  List<PurchaseOrder> get receivedOrders =>
      _orders.where((o) => o.status == OrderStatus.received).toList();

  List<PurchaseOrder> get cancelledOrders =>
      _orders.where((o) => o.status == OrderStatus.cancelled).toList();

  int get pendingOrdersCount => pendingOrders.length;

  int get receivedOrdersCount => receivedOrders.length;

  int get totalIncomingUnits =>
      pendingOrders.fold(0, (s, o) => s + o.totalIncomingQuantity);

  int incomingQuantityForComponent(String componentId) {
    var total = 0;
    for (final order in _orders) {
      if (!order.isPending) continue;
      for (final item in order.items) {
        if (item.componentId == componentId) {
          total += item.outstandingQuantity;
        }
      }
    }
    return total;
  }

  List<PurchaseOrder> pendingOrdersForComponent(String componentId) {
    return _orders
        .where((o) =>
            o.isPending &&
            o.items.any((i) =>
                i.componentId == componentId && i.outstandingQuantity > 0))
        .toList();
  }

  PurchaseOrder? getOrderById(String id) {
    try {
      return _orders.firstWhere((o) => o.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Creates a new pending purchase order. Physical inventory is NOT modified.
  Future<PurchaseOrder> placeOrder({
    required List<PurchaseOrderItemDraft> drafts,
    String? vendor,
    String? externalOrderReference,
    DateTime? orderDate,
    DateTime? expectedDeliveryDate,
    String? trackingIdentifier,
    String? trackingUrl,
    String currency = 'INR',
    double? shippingCost,
    double? discount,
    String? notes,
  }) async {
    if (drafts.isEmpty) {
      throw Exception('Add at least one item to place an order.');
    }
    final orderId = _uuid.v4();
    final now = DateTime.now();
    final items = drafts.map((d) {
      if (d.quantity <= 0) {
        throw Exception('Order quantity must be greater than zero.');
      }
      return PurchaseOrderItem(
        id: _uuid.v4(),
        orderId: orderId,
        componentId: d.componentId,
        catalogueId: d.catalogueId,
        componentNameSnapshot: d.name.trim(),
        skuSnapshot: d.sku,
        categoryName: d.categoryName,
        orderedQuantity: d.quantity,
        receivedQuantity: 0,
        unitCost: d.unitCost,
        destinationLocation: d.destinationLocation,
      );
    }).toList();

    final order = PurchaseOrder(
      id: orderId,
      vendor: vendor?.trim().isNotEmpty == true ? vendor!.trim() : null,
      externalOrderReference: externalOrderReference?.trim().isNotEmpty == true
          ? externalOrderReference!.trim()
          : null,
      orderDate: orderDate ?? now,
      expectedDeliveryDate: expectedDeliveryDate,
      trackingIdentifier: trackingIdentifier?.trim().isNotEmpty == true
          ? trackingIdentifier!.trim()
          : null,
      trackingUrl:
          trackingUrl?.trim().isNotEmpty == true ? trackingUrl!.trim() : null,
      currency: currency,
      shippingCost: shippingCost,
      discount: discount,
      notes: notes?.trim().isNotEmpty == true ? notes!.trim() : null,
      status: OrderStatus.ordered,
      isOfflinePurchase: false,
      items: items,
      createdAt: now,
      updatedAt: now,
    );

    _orders.insert(0, order);
    await _storage.saveOrders(_orders);
    notifyListeners();
    return order;
  }

  /// Records an immediate offline purchase ("Purchased offline / Already received").
  /// Immediately increments physical inventory (or creates the new component).
  Future<PurchaseOrder> recordOfflinePurchase({
    required InventoryProvider inventory,
    required List<PurchaseOrderItemDraft> drafts,
    String? vendor,
    DateTime? purchaseDate,
    String currency = 'INR',
    double? shippingCost,
    double? discount,
    String? notes,
  }) async {
    if (drafts.isEmpty) {
      throw Exception('Add at least one item to record a purchase.');
    }
    final orderId = _uuid.v4();
    final receiptId = 'offline-$orderId';
    final now = DateTime.now();
    final when = purchaseDate ?? now;
    final cleanVendor =
        vendor?.trim().isNotEmpty == true ? vendor!.trim() : 'Local Store';

    final items = <PurchaseOrderItem>[];
    for (final d in drafts) {
      if (d.quantity <= 0) {
        throw Exception('Purchased quantity must be greater than zero.');
      }
      var targetCompId = d.componentId;
      final dest = d.destinationLocation?.trim().isNotEmpty == true
          ? d.destinationLocation!.trim()
          : 'Bin A1 • Shelf 1';

      if (targetCompId != null &&
          inventory.getComponentById(targetCompId) != null) {
        await inventory.restockComponent(
          targetCompId,
          d.quantity,
          note: 'Offline purchase from $cleanVendor'
              '${notes?.trim().isNotEmpty == true ? ' — ${notes!.trim()}' : ''}',
        );
      } else {
        // Create new physical component immediately upon offline purchase
        final newId = _uuid.v4();
        final cat = ComponentCategory.values.firstWhere(
          (c) => c.name.toLowerCase() == (d.categoryName ?? '').toLowerCase(),
          orElse: () => ComponentCategory.misc,
        );
        final generatedSku = d.sku?.trim().isNotEmpty == true
            ? d.sku!.trim()
            : '${cat.shortLabel}-${(now.millisecondsSinceEpoch % 9000 + 1000)}';
        final newComp = HardwareComponent(
          id: newId,
          name: d.name.trim(),
          sku: generatedSku,
          subtitle: d.subtitle ?? '',
          category: cat,
          totalQuantity: d.quantity,
          inUseQuantity: 0,
          physicalLocation: dest,
          assetId: d.assetId,
          isProcurementTracked: d.unitCost != null || cleanVendor.isNotEmpty,
          vendor: cleanVendor,
          unitPrice: d.unitCost,
          specs: d.specs ?? const {},
          datasheetUrl: d.datasheetUrl,
          pinoutUrl: d.pinoutUrl,
          tags: d.tags ?? const [],
          createdAt: now,
          updatedAt: now,
        );
        await inventory.addComponent(newComp);
        targetCompId = newId;
      }

      items.add(PurchaseOrderItem(
        id: _uuid.v4(),
        orderId: orderId,
        componentId: targetCompId,
        catalogueId: d.catalogueId,
        componentNameSnapshot: d.name.trim(),
        skuSnapshot: d.sku,
        categoryName: d.categoryName,
        orderedQuantity: d.quantity,
        receivedQuantity: d.quantity,
        unitCost: d.unitCost,
        destinationLocation: dest,
      ));
    }

    final order = PurchaseOrder(
      id: orderId,
      vendor: cleanVendor,
      orderDate: when,
      actualDeliveryDate: when,
      currency: currency,
      shippingCost: shippingCost,
      discount: discount,
      notes: notes?.trim().isNotEmpty == true ? notes!.trim() : null,
      status: OrderStatus.received,
      isOfflinePurchase: true,
      appliedReceiptIds: [receiptId],
      items: items,
      createdAt: now,
      updatedAt: now,
    );

    _orders.insert(0, order);
    await _storage.saveOrders(_orders);
    notifyListeners();
    return order;
  }

  /// Idempotent receipt of partial or full quantities for an existing pending order.
  ///
  /// Repeated calls with the same [receiptId] are ignored safely so stock can
  /// never be double-counted.
  Future<void> receiveOrderItems({
    required String orderId,
    required String receiptId,
    required Map<String, int> receivedByItemId,
    Map<String, String>? destinationByItemId,
    required InventoryProvider inventory,
    String? note,
  }) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx == -1) throw Exception('Order not found.');

    final order = _orders[idx];
    if (order.appliedReceiptIds.contains(receiptId)) {
      return; // Idempotency guard: already applied!
    }
    if (order.status == OrderStatus.cancelled) {
      throw Exception('Cannot receive a cancelled order.');
    }
    if (order.status == OrderStatus.received) {
      return;
    }

    final updatedItems = List<PurchaseOrderItem>.from(order.items);
    var anyReceived = false;

    for (var i = 0; i < updatedItems.length; i++) {
      final item = updatedItems[i];
      final qty = receivedByItemId[item.id] ?? 0;
      if (qty <= 0) continue;
      if (qty > item.outstandingQuantity) {
        throw Exception(
          'Cannot receive $qty of ${item.componentNameSnapshot}; only ${item.outstandingQuantity} outstanding.',
        );
      }

      final dest = destinationByItemId?[item.id]?.trim().isNotEmpty == true
          ? destinationByItemId![item.id]!.trim()
          : (item.destinationLocation?.trim().isNotEmpty == true
              ? item.destinationLocation!.trim()
              : 'Bin A1 • Shelf 1');

      var compId = item.componentId;
      if (compId != null && inventory.getComponentById(compId) != null) {
        await inventory.restockComponent(
          compId,
          qty,
          note: note?.trim().isNotEmpty == true
              ? note!.trim()
              : 'Received from order ${order.externalOrderReference ?? order.vendor ?? order.id.substring(0, 6)}',
        );
      } else {
        // Pending procurement item not yet in inventory -> create physical entry on receipt
        final newId = _uuid.v4();
        final cat = ComponentCategory.values.firstWhere(
          (c) =>
              c.name.toLowerCase() == (item.categoryName ?? '').toLowerCase(),
          orElse: () => ComponentCategory.misc,
        );
        final generatedSku = item.skuSnapshot?.trim().isNotEmpty == true
            ? item.skuSnapshot!.trim()
            : '${cat.shortLabel}-${(DateTime.now().millisecondsSinceEpoch % 9000 + 1000)}';
        await inventory.addComponent(HardwareComponent(
          id: newId,
          name: item.componentNameSnapshot,
          sku: generatedSku,
          subtitle: '',
          category: cat,
          totalQuantity: qty,
          inUseQuantity: 0,
          physicalLocation: dest,
          isProcurementTracked: item.unitCost != null || order.vendor != null,
          vendor: order.vendor,
          unitPrice: item.unitCost,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ));
        compId = newId;
      }

      updatedItems[i] = item.copyWith(
        componentId: compId,
        receivedQuantity: item.receivedQuantity + qty,
        destinationLocation: dest,
      );
      anyReceived = true;
    }

    if (!anyReceived) {
      throw Exception('Specify at least 1 unit to receive.');
    }

    final allDone = updatedItems.every((i) => i.isFullyReceived);
    final now = DateTime.now();
    _orders[idx] = order.copyWith(
      items: updatedItems,
      status: allDone ? OrderStatus.received : OrderStatus.partiallyReceived,
      actualDeliveryDate: allDone ? now : order.actualDeliveryDate,
      appliedReceiptIds: [...order.appliedReceiptIds, receiptId],
      updatedAt: now,
    );

    await _storage.saveOrders(_orders);
    notifyListeners();
  }

  /// Cancels remaining outstanding quantities without modifying already received stock.
  Future<void> cancelOrder(String orderId) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return;
    final order = _orders[idx];
    if (order.status == OrderStatus.received ||
        order.status == OrderStatus.cancelled) {
      return;
    }
    _orders[idx] = order.copyWith(
      status: OrderStatus.cancelled,
      updatedAt: DateTime.now(),
    );
    await _storage.saveOrders(_orders);
    notifyListeners();
  }

  /// Deletes a completely unreceived order (pending or cancelled with 0 received).
  /// Refuses deletion if any stock or receipt history exists so physical inventory
  /// and audit history are never silently erased.
  Future<void> deletePendingOrder(String orderId) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return;
    final order = _orders[idx];
    final hasReceipts = order.appliedReceiptIds.isNotEmpty ||
        order.items.any((i) => i.receivedQuantity > 0);
    if (hasReceipts) {
      throw Exception(
        'This order already has received stock or receipt history. Cancel any remaining quantity instead of deleting.',
      );
    }
    _orders.removeAt(idx);
    await _storage.saveOrders(_orders);
    notifyListeners();
  }

  Future<void> updateOrderStatus(String orderId, OrderStatus status) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return;
    final order = _orders[idx];
    // Prevent marking received without going through receipt transaction
    if (status == OrderStatus.received &&
        order.totalIncomingQuantity > 0) {
      throw Exception('Use the Receive workflow to commit incoming stock.');
    }
    _orders[idx] = order.copyWith(
      status: status,
      updatedAt: DateTime.now(),
    );
    await _storage.saveOrders(_orders);
    notifyListeners();
  }

  Future<void> updateOrderMetadata(PurchaseOrder updated) async {
    final idx = _orders.indexWhere((o) => o.id == updated.id);
    if (idx == -1) return;
    _orders[idx] = updated.copyWith(updatedAt: DateTime.now());
    await _storage.saveOrders(_orders);
    notifyListeners();
  }

  Future<void> replaceFromImport(List<PurchaseOrder> orders) async {
    _orders = List<PurchaseOrder>.from(orders)
      ..sort((a, b) => b.orderDate.compareTo(a.orderDate));
    await _storage.saveOrders(_orders);
    notifyListeners();
  }
}

class PurchaseOrderItemDraft {
  final String? componentId;
  final String? catalogueId;
  final String name;
  final String? sku;
  final String? subtitle;
  final String? categoryName;
  final int quantity;
  final double? unitCost;
  final String? destinationLocation;
  final String? assetId;
  final Map<String, String>? specs;
  final String? datasheetUrl;
  final String? pinoutUrl;
  final List<String>? tags;

  const PurchaseOrderItemDraft({
    this.componentId,
    this.catalogueId,
    required this.name,
    this.sku,
    this.subtitle,
    this.categoryName,
    required this.quantity,
    this.unitCost,
    this.destinationLocation,
    this.assetId,
    this.specs,
    this.datasheetUrl,
    this.pinoutUrl,
    this.tags,
  });
}
