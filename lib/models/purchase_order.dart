import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';

const Object _unset = Object();

enum OrderStatus {
  ordered,
  processing,
  shipped,
  outForDelivery,
  partiallyReceived,
  received,
  cancelled;

  String get label {
    switch (this) {
      case OrderStatus.ordered:
        return 'Ordered';
      case OrderStatus.processing:
        return 'Processing';
      case OrderStatus.shipped:
        return 'Shipped';
      case OrderStatus.outForDelivery:
        return 'Out for Delivery';
      case OrderStatus.partiallyReceived:
        return 'Partially Received';
      case OrderStatus.received:
        return 'Received';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  bool get isPending =>
      this == OrderStatus.ordered ||
      this == OrderStatus.processing ||
      this == OrderStatus.shipped ||
      this == OrderStatus.outForDelivery ||
      this == OrderStatus.partiallyReceived;

  IconData get icon {
    switch (this) {
      case OrderStatus.ordered:
        return Icons.receipt_long_outlined;
      case OrderStatus.processing:
        return Icons.hourglass_top_rounded;
      case OrderStatus.shipped:
        return Icons.local_shipping_outlined;
      case OrderStatus.outForDelivery:
        return Icons.delivery_dining_outlined;
      case OrderStatus.partiallyReceived:
        return Icons.call_split_rounded;
      case OrderStatus.received:
        return Icons.check_circle_outline_rounded;
      case OrderStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }

  Color get color {
    switch (this) {
      case OrderStatus.received:
        return ObsidianColors.sage;
      case OrderStatus.cancelled:
        return ObsidianColors.textMuted;
      case OrderStatus.partiallyReceived:
        return ObsidianColors.sand;
      default:
        return ObsidianColors.amber;
    }
  }

  Color get badgeBg {
    switch (this) {
      case OrderStatus.received:
        return ObsidianColors.sageTint;
      case OrderStatus.cancelled:
        return ObsidianColors.surfaceElevated;
      case OrderStatus.partiallyReceived:
        return ObsidianColors.sandTint;
      default:
        return ObsidianColors.amberTint;
    }
  }
}

class PurchaseOrderItem {
  final String id;
  final String orderId;

  /// Null when ordering a catalogue/custom component not yet in physical inventory.
  final String? componentId;
  final String? catalogueId;
  final String componentNameSnapshot;
  final String? skuSnapshot;
  final String? categoryName;
  final int orderedQuantity;
  final int receivedQuantity;
  final double? unitCost;
  final String? destinationLocation;

  const PurchaseOrderItem({
    required this.id,
    required this.orderId,
    this.componentId,
    this.catalogueId,
    required this.componentNameSnapshot,
    this.skuSnapshot,
    this.categoryName,
    required this.orderedQuantity,
    this.receivedQuantity = 0,
    this.unitCost,
    this.destinationLocation,
  });

  int get outstandingQuantity =>
      (orderedQuantity - receivedQuantity).clamp(0, orderedQuantity);

  bool get isFullyReceived => receivedQuantity >= orderedQuantity;

  double get lineTotal => (unitCost ?? 0.0) * orderedQuantity;

  PurchaseOrderItem copyWith({
    Object? componentId = _unset,
    Object? catalogueId = _unset,
    String? componentNameSnapshot,
    Object? skuSnapshot = _unset,
    Object? categoryName = _unset,
    int? orderedQuantity,
    int? receivedQuantity,
    Object? unitCost = _unset,
    Object? destinationLocation = _unset,
  }) {
    return PurchaseOrderItem(
      id: id,
      orderId: orderId,
      componentId: identical(componentId, _unset)
          ? this.componentId
          : componentId as String?,
      catalogueId: identical(catalogueId, _unset)
          ? this.catalogueId
          : catalogueId as String?,
      componentNameSnapshot:
          componentNameSnapshot ?? this.componentNameSnapshot,
      skuSnapshot: identical(skuSnapshot, _unset)
          ? this.skuSnapshot
          : skuSnapshot as String?,
      categoryName: identical(categoryName, _unset)
          ? this.categoryName
          : categoryName as String?,
      orderedQuantity: orderedQuantity ?? this.orderedQuantity,
      receivedQuantity: receivedQuantity ?? this.receivedQuantity,
      unitCost:
          identical(unitCost, _unset) ? this.unitCost : unitCost as double?,
      destinationLocation: identical(destinationLocation, _unset)
          ? this.destinationLocation
          : destinationLocation as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'orderId': orderId,
        'componentId': componentId,
        'catalogueId': catalogueId,
        'componentNameSnapshot': componentNameSnapshot,
        'skuSnapshot': skuSnapshot,
        'categoryName': categoryName,
        'orderedQuantity': orderedQuantity,
        'receivedQuantity': receivedQuantity,
        'unitCost': unitCost,
        'destinationLocation': destinationLocation,
      };

  factory PurchaseOrderItem.fromJson(Map<String, dynamic> json) {
    final ordered = ((json['orderedQuantity'] as num?)?.toInt() ?? 0).clamp(0, 1000000);
    final received = ((json['receivedQuantity'] as num?)?.toInt() ?? 0).clamp(0, ordered);
    return PurchaseOrderItem(
      id: json['id'] as String,
      orderId: json['orderId'] as String? ?? '',
      componentId: json['componentId'] as String?,
      catalogueId: json['catalogueId'] as String?,
      componentNameSnapshot:
          json['componentNameSnapshot'] as String? ?? 'Unknown Component',
      skuSnapshot: json['skuSnapshot'] as String?,
      categoryName: json['categoryName'] as String?,
      orderedQuantity: ordered,
      receivedQuantity: received,
      unitCost: (json['unitCost'] as num?)?.toDouble(),
      destinationLocation: json['destinationLocation'] as String?,
    );
  }
}

class PurchaseOrder {
  final String id;
  final String? vendor;
  final String? externalOrderReference;
  final DateTime orderDate;
  final DateTime? expectedDeliveryDate;
  final DateTime? actualDeliveryDate;
  final String? trackingIdentifier;
  final String? trackingUrl;
  final String currency;
  final double? shippingCost;
  final double? discount;
  final String? notes;
  final OrderStatus status;
  final bool isOfflinePurchase;

  /// Idempotency keys recording every applied receipt transaction.
  final List<String> appliedReceiptIds;
  final List<PurchaseOrderItem> items;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PurchaseOrder({
    required this.id,
    this.vendor,
    this.externalOrderReference,
    required this.orderDate,
    this.expectedDeliveryDate,
    this.actualDeliveryDate,
    this.trackingIdentifier,
    this.trackingUrl,
    this.currency = 'INR',
    this.shippingCost,
    this.discount,
    this.notes,
    this.status = OrderStatus.ordered,
    this.isOfflinePurchase = false,
    this.appliedReceiptIds = const [],
    this.items = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPending => !isOfflinePurchase && status.isPending;

  int get totalOrderedQuantity =>
      items.fold(0, (s, i) => s + i.orderedQuantity);

  int get totalReceivedQuantity =>
      items.fold(0, (s, i) => s + i.receivedQuantity);

  int get totalIncomingQuantity =>
      isPending ? items.fold(0, (s, i) => s + i.outstandingQuantity) : 0;

  bool get hasAnyCost =>
      items.any((i) => i.unitCost != null) ||
      shippingCost != null ||
      discount != null;

  double get subtotalCost => items.fold(0.0, (s, i) => s + i.lineTotal);

  double get totalCost =>
      (subtotalCost + (shippingCost ?? 0.0) - (discount ?? 0.0))
          .clamp(0.0, double.infinity);

  String get displayTitle {
    if (items.isEmpty) return vendor?.isNotEmpty == true ? vendor! : 'Order';
    if (items.length == 1) return items.first.componentNameSnapshot;
    return '${items.first.componentNameSnapshot} + ${items.length - 1} more';
  }

  PurchaseOrder copyWith({
    Object? vendor = _unset,
    Object? externalOrderReference = _unset,
    DateTime? orderDate,
    Object? expectedDeliveryDate = _unset,
    Object? actualDeliveryDate = _unset,
    Object? trackingIdentifier = _unset,
    Object? trackingUrl = _unset,
    String? currency,
    Object? shippingCost = _unset,
    Object? discount = _unset,
    Object? notes = _unset,
    OrderStatus? status,
    bool? isOfflinePurchase,
    List<String>? appliedReceiptIds,
    List<PurchaseOrderItem>? items,
    DateTime? updatedAt,
  }) {
    return PurchaseOrder(
      id: id,
      vendor: identical(vendor, _unset) ? this.vendor : vendor as String?,
      externalOrderReference: identical(externalOrderReference, _unset)
          ? this.externalOrderReference
          : externalOrderReference as String?,
      orderDate: orderDate ?? this.orderDate,
      expectedDeliveryDate: identical(expectedDeliveryDate, _unset)
          ? this.expectedDeliveryDate
          : expectedDeliveryDate as DateTime?,
      actualDeliveryDate: identical(actualDeliveryDate, _unset)
          ? this.actualDeliveryDate
          : actualDeliveryDate as DateTime?,
      trackingIdentifier: identical(trackingIdentifier, _unset)
          ? this.trackingIdentifier
          : trackingIdentifier as String?,
      trackingUrl: identical(trackingUrl, _unset)
          ? this.trackingUrl
          : trackingUrl as String?,
      currency: currency ?? this.currency,
      shippingCost: identical(shippingCost, _unset)
          ? this.shippingCost
          : shippingCost as double?,
      discount:
          identical(discount, _unset) ? this.discount : discount as double?,
      notes: identical(notes, _unset) ? this.notes : notes as String?,
      status: status ?? this.status,
      isOfflinePurchase: isOfflinePurchase ?? this.isOfflinePurchase,
      appliedReceiptIds: appliedReceiptIds ?? this.appliedReceiptIds,
      items: items ?? this.items,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'vendor': vendor,
        'externalOrderReference': externalOrderReference,
        'orderDate': orderDate.toIso8601String(),
        'expectedDeliveryDate': expectedDeliveryDate?.toIso8601String(),
        'actualDeliveryDate': actualDeliveryDate?.toIso8601String(),
        'trackingIdentifier': trackingIdentifier,
        'trackingUrl': trackingUrl,
        'currency': currency,
        'shippingCost': shippingCost,
        'discount': discount,
        'notes': notes,
        'status': status.name,
        'isOfflinePurchase': isOfflinePurchase,
        'appliedReceiptIds': appliedReceiptIds,
        'items': items.map((e) => e.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory PurchaseOrder.fromJson(Map<String, dynamic> json) {
    final statusStr = json['status'] as String? ?? 'ordered';
    final status = OrderStatus.values.firstWhere(
      (s) => s.name.toLowerCase() == statusStr.toLowerCase(),
      orElse: () => OrderStatus.ordered,
    );
    final rawItems = (json['items'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(PurchaseOrderItem.fromJson)
        .toList();
    final now = DateTime.now();
    return PurchaseOrder(
      id: json['id'] as String,
      vendor: json['vendor'] as String?,
      externalOrderReference: json['externalOrderReference'] as String?,
      orderDate: json['orderDate'] != null
          ? DateTime.tryParse(json['orderDate'] as String) ?? now
          : now,
      expectedDeliveryDate: json['expectedDeliveryDate'] != null
          ? DateTime.tryParse(json['expectedDeliveryDate'] as String)
          : null,
      actualDeliveryDate: json['actualDeliveryDate'] != null
          ? DateTime.tryParse(json['actualDeliveryDate'] as String)
          : null,
      trackingIdentifier: json['trackingIdentifier'] as String?,
      trackingUrl: json['trackingUrl'] as String?,
      currency: json['currency'] as String? ?? 'INR',
      shippingCost: (json['shippingCost'] as num?)?.toDouble(),
      discount: (json['discount'] as num?)?.toDouble(),
      notes: json['notes'] as String?,
      status: status,
      isOfflinePurchase: json['isOfflinePurchase'] as bool? ?? false,
      appliedReceiptIds: (json['appliedReceiptIds'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      items: rawItems,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? now
          : now,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String) ?? now
          : now,
    );
  }
}
