/// Модель заказа, оформленного пользователем в "2-3 клика".
/// [quantity] — количество единиц товара.
/// [status] — 'new' | 'confirmed' | 'cancelled'.
class CustomerOrder {
  final String? id;
  final String productId;
  final String productName;
  final String? productCategoryId; // для отчёта по категориям
  final double price;
  final int quantity;
  final String customerName;
  final String phone;
  final String deliveryType; // 'pickup' или 'delivery'
  final String? address;
  final String createdAt;
  final String status; // 'new' | 'confirmed' | 'cancelled'

  const CustomerOrder({
    this.id,
    required this.productId,
    required this.productName,
    this.productCategoryId,
    required this.price,
    this.quantity = 1,
    required this.customerName,
    required this.phone,
    required this.deliveryType,
    this.address,
    required this.createdAt,
    this.status = 'new',
  });

  double get total => price * quantity;

  Map<String, dynamic> toMap() {
    return {
      'product_id': productId,
      'product_name': productName,
      'product_category_id': productCategoryId,
      'price': price,
      'quantity': quantity,
      'customer_name': customerName,
      'phone': phone,
      'delivery_type': deliveryType,
      'address': address,
      'created_at': createdAt,
      'status': status,
    };
  }

  factory CustomerOrder.fromMap(Map<String, dynamic> map) {
    return CustomerOrder(
      id: map['id'] as String?,
      productId: map['product_id'] as String? ?? '',
      productName: map['product_name'] as String? ?? '',
      productCategoryId: map['product_category_id'] as String?,
      price: (map['price'] as num?)?.toDouble() ?? 0,
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      customerName: map['customer_name'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      deliveryType: map['delivery_type'] as String? ?? 'pickup',
      address: map['address'] as String?,
      createdAt: map['created_at'] as String? ?? '',
      status: map['status'] as String? ?? 'new',
    );
  }

  CustomerOrder copyWith({String? status}) {
    return CustomerOrder(
      id: id,
      productId: productId,
      productName: productName,
      productCategoryId: productCategoryId,
      price: price,
      quantity: quantity,
      customerName: customerName,
      phone: phone,
      deliveryType: deliveryType,
      address: address,
      createdAt: createdAt,
      status: status ?? this.status,
    );
  }
}
