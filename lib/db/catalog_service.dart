import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/category.dart';
import '../models/product.dart';
import '../models/order.dart';

/// Сервис каталога на Supabase (PostgreSQL + Realtime).
class CatalogService {
  CatalogService._internal();
  static final CatalogService instance = CatalogService._internal();

  final SupabaseClient _client = Supabase.instance.client;

  // ---------------- CATEGORIES ----------------

  Stream<List<ProductCategory>> watchAllCategories() {
    return _client
        .from('categories')
        .stream(primaryKey: ['id']).map((rows) => rows.map(ProductCategory.fromMap).toList());
  }

  Future<void> addCategory(ProductCategory category) async {
    await _client.from('categories').insert(category.toMap());
  }

  Future<void> updateCategory(String id, Map<String, dynamic> fields) async {
    await _client.from('categories').update(fields).eq('id', id);
  }

  Future<void> deleteCategory(String id) async {
    await _client.from('categories').delete().eq('id', id);
  }

  // ---------------- PRODUCTS ----------------

  Stream<List<Product>> watchProductsByCategory(String categoryId) {
    return _client
        .from('products')
        .stream(primaryKey: ['id'])
        .eq('category_id', categoryId)
        .map((rows) => rows.map(Product.fromMap).toList());
  }

  Stream<List<Product>> watchAllProducts() {
    return _client
        .from('products')
        .stream(primaryKey: ['id']).map((rows) => rows.map(Product.fromMap).toList());
  }

  Future<List<Product>> searchProducts(String query) async {
    final byName = await _client.from('products').select().ilike('name', '%$query%');
    final byBrand = await _client.from('products').select().ilike('brand', '%$query%');

    final merged = <String, Product>{};
    for (final row in [...byName, ...byBrand]) {
      final p = Product.fromMap(row as Map<String, dynamic>);
      if (p.id != null) merged[p.id!] = p;
    }
    return merged.values.toList();
  }

  Future<void> addProduct(Product product) async {
    await _client.from('products').insert(product.toMap());
  }

  Future<void> updateProductFull(String id, Product product) async {
    await _client.from('products').update(product.toMap()).eq('id', id);
  }

  Future<void> updateProduct(String id, Map<String, dynamic> fields) async {
    await _client.from('products').update(fields).eq('id', id);
  }

  Future<void> deleteProduct(String id) async {
    await _client.from('products').delete().eq('id', id);
  }

  // ---------------- ORDERS ----------------

  Future<void> placeOrder(CustomerOrder order) async {
    await _client.from('orders').insert(order.toMap());
  }

  Stream<List<CustomerOrder>> watchOrders() {
    return _client
        .from('orders')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .map((rows) => rows.map(CustomerOrder.fromMap).toList());
  }

  /// Подтверждает заказ и списывает товар со склада.
  /// Если товаров недостаточно — выбрасывает исключение.
  Future<void> confirmOrder(CustomerOrder order) async {
    // Проверяем текущий остаток
    final productRow = await _client
        .from('products')
        .select('stock_quantity, in_stock')
        .eq('id', order.productId)
        .single();

    final currentQty = (productRow['stock_quantity'] as num?)?.toInt() ?? 0;
    if (currentQty < order.quantity) {
      throw Exception('Недостаточно товара на складе. Остаток: $currentQty шт.');
    }

    final newQty = currentQty - order.quantity;

    // Списываем со склада и обновляем in_stock
    await _client.from('products').update({
      'stock_quantity': newQty,
      'in_stock': newQty > 0,
    }).eq('id', order.productId);

    // Обновляем статус заказа
    await _client.from('orders').update({'status': 'confirmed'}).eq('id', order.id!);
  }

  /// Отменяет заказ (без возврата на склад — так надёжнее).
  Future<void> cancelOrder(String orderId) async {
    await _client.from('orders').update({'status': 'cancelled'}).eq('id', orderId);
  }

  // ---------------- АНАЛИТИКА ----------------

  /// Выручка за сегодня (только подтверждённые заказы).
  Future<double> revenueToday() async {
    final today = DateTime.now();
    final from = DateTime(today.year, today.month, today.day).toIso8601String();
    final to = DateTime(today.year, today.month, today.day, 23, 59, 59).toIso8601String();

    final rows = await _client
        .from('orders')
        .select('price, quantity')
        .eq('status', 'confirmed')
        .gte('created_at', from)
        .lte('created_at', to);

    double total = 0;
    for (final r in rows as List) {
      final price = (r['price'] as num?)?.toDouble() ?? 0;
      final qty = (r['quantity'] as num?)?.toInt() ?? 1;
      total += price * qty;
    }
    return total;
  }

  /// Выручка по категориям (за всё время, только подтверждённые).
  Future<Map<String, double>> revenueByCategory(List<ProductCategory> allCategories) async {
    final rows = await _client
        .from('orders')
        .select('price, quantity, product_category_id')
        .eq('status', 'confirmed');

    final Map<String, double> result = {};
    for (final r in rows as List) {
      final catId = r['product_category_id'] as String?;
      if (catId == null) continue;
      final catName = allCategories.firstWhere(
        (c) => c.id == catId,
        orElse: () => ProductCategory(id: catId, name: 'Без категории', kind: '', icon: '📦'),
      ).name;
      final price = (r['price'] as num?)?.toDouble() ?? 0;
      final qty = (r['quantity'] as num?)?.toInt() ?? 1;
      result[catName] = (result[catName] ?? 0) + price * qty;
    }
    return result;
  }

  /// Общая выручка (только подтверждённые заказы).
  Future<double> revenueTotal() async {
    final rows = await _client
        .from('orders')
        .select('price, quantity')
        .eq('status', 'confirmed');

    double total = 0;
    for (final r in rows as List) {
      final price = (r['price'] as num?)?.toDouble() ?? 0;
      final qty = (r['quantity'] as num?)?.toInt() ?? 1;
      total += price * qty;
    }
    return total;
  }

  // ---------------- ПЕРВИЧНЫЙ СИДИНГ ----------------

  Future<void> seedIfEmpty() async {
    final existing = await _client.from('categories').select('id').limit(1);
    if ((existing as List).isNotEmpty) return;

    Future<String> addCat(Map<String, dynamic> data) async {
      final row = await _client.from('categories').insert(data).select().single();
      return row['id'] as String;
    }

    Future<void> addProd(Map<String, dynamic> data) async {
      await _client.from('products').insert(data);
    }

    final tiresId = await addCat({'name': 'Шины', 'kind': 'tires', 'icon': '🛞'});
    final disksId = await addCat({'name': 'Диски', 'kind': 'disks', 'icon': '⚙️'});
    final partsId = await addCat({'name': 'Автозапчасти', 'kind': 'parts', 'icon': '🔧'});

    final summer = await addCat({'name': 'Летние', 'parent_id': tiresId, 'kind': 'tires', 'icon': '☀️'});
    final winter = await addCat({'name': 'Зимние', 'parent_id': tiresId, 'kind': 'tires', 'icon': '❄️'});
    final allSeason = await addCat({'name': 'Всесезонные', 'parent_id': tiresId, 'kind': 'tires', 'icon': '🌦️'});
    final cast = await addCat({'name': 'Литые', 'parent_id': disksId, 'kind': 'disks', 'icon': '⭕'});
    final forged = await addCat({'name': 'Кованые', 'parent_id': disksId, 'kind': 'disks', 'icon': '🔘'});
    final steel = await addCat({'name': 'Стальные', 'parent_id': disksId, 'kind': 'disks', 'icon': '⚪'});
    final oils = await addCat({'name': 'Масла', 'parent_id': partsId, 'kind': 'parts', 'icon': '🛢️'});
    final batteries = await addCat({'name': 'Аккумуляторы', 'parent_id': partsId, 'kind': 'parts', 'icon': '🔋'});
    final brakes = await addCat({'name': 'Тормозная система', 'parent_id': partsId, 'kind': 'parts', 'icon': '🛑'});

    await addProd(Product(categoryId: summer, name: 'Pilot Sport 4', brand: 'Michelin', price: 7800, width: 205, profile: 55, diameter: 16, stockQuantity: 10, description: 'Премиальная летняя шина с отличной управляемостью на сухой дороге.', imageUrl: 'https://images.unsplash.com/photo-1622185135505-2d795003994a?w=600').toMap());
    await addProd(Product(categoryId: summer, name: 'PremiumContact 6', brand: 'Continental', price: 8200, width: 215, profile: 60, diameter: 16, stockQuantity: 8, description: 'Комфортная шина с коротким тормозным путём.', carBrand: 'Toyota', imageUrl: 'https://images.unsplash.com/photo-1605559424843-9e4c228bf1c2?w=600').toMap());
    await addProd(Product(categoryId: summer, name: 'Ecsta PS71', brand: 'Kumho', price: 5400, width: 195, profile: 65, diameter: 15, stockQuantity: 20, description: 'Бюджетная летняя шина для городской езды.').toMap());
    await addProd(Product(categoryId: winter, name: 'X-Ice Snow', brand: 'Michelin', price: 9100, width: 205, profile: 55, diameter: 16, stockQuantity: 6, description: 'Нешипуемая зимняя шина с отличным сцеплением на льду.', imageUrl: 'https://images.unsplash.com/photo-1577494259812-3596cfb3ea3d?w=600').toMap());
    await addProd(Product(categoryId: winter, name: 'Viking Contact 7', brand: 'Continental', price: 8700, width: 215, profile: 60, diameter: 16, stockQuantity: 4, description: 'Скандинавская зимняя резина для сложных условий.', carBrand: 'Volkswagen').toMap());
    await addProd(Product(categoryId: winter, name: 'WinterCraft WP71', brand: 'Kumho', price: 6200, width: 195, profile: 65, diameter: 15, stockQuantity: 15, description: 'Доступная зимняя шина с хорошими отзывами.').toMap());
    await addProd(Product(categoryId: allSeason, name: 'CrossClimate 2', brand: 'Michelin', price: 8900, width: 205, profile: 55, diameter: 16, stockQuantity: 7, description: 'Универсальная шина для регионов с мягкими зимами.').toMap());
    await addProd(Product(categoryId: allSeason, name: 'WeatherContact', brand: 'Continental', price: 8300, width: 215, profile: 60, diameter: 17, stockQuantity: 5, description: 'Всесезонная шина с маркировкой 3PMSF.', carBrand: 'Hyundai').toMap());
    await addProd(Product(categoryId: cast, name: 'OZ Superturismo', brand: 'OZ Racing', price: 12500, stockQuantity: 4, description: 'Лёгкие литые диски R16 для спортивного стиля.', imageUrl: 'https://images.unsplash.com/photo-1568605117036-731ce9d8e0fb?w=600').toMap());
    await addProd(Product(categoryId: cast, name: 'Replica BMW Style', brand: 'Replica', price: 9800, stockQuantity: 6, description: 'Реплика дисков BMW, R17.', carBrand: 'BMW').toMap());
    await addProd(Product(categoryId: forged, name: 'Vossen Forged HF', brand: 'Vossen', price: 38000, stockQuantity: 2, description: 'Кованые диски премиум-класса, R18.').toMap());
    await addProd(Product(categoryId: steel, name: 'Стальной диск 15"', brand: 'СтальДиск', price: 3200, stockQuantity: 25, description: 'Надёжный бюджетный диск для зимнего комплекта.').toMap());
    await addProd(Product(categoryId: oils, name: 'Edge 5W-30', brand: 'Castrol', price: 3400, stockQuantity: 30, description: 'Синтетическое моторное масло, 4 литра.', imageUrl: 'https://images.unsplash.com/photo-1632823469850-1b7b1e8b7e7c?w=600').toMap());
    await addProd(Product(categoryId: oils, name: 'Ultra 5W-40', brand: 'Mobil', price: 3100, stockQuantity: 18, description: 'Универсальное масло для бензиновых двигателей.').toMap());
    await addProd(Product(categoryId: batteries, name: 'Asia 60Ah', brand: 'Bosch', price: 6800, stockQuantity: 9, carBrand: 'Toyota', description: 'Аккумулятор для азиатских автомобилей, 60Ач.').toMap());
    await addProd(Product(categoryId: batteries, name: 'Silver 70Ah', brand: 'Varta', price: 7600, stockQuantity: 5, description: 'Аккумулятор повышенной ёмкости, 70Ач.').toMap());
    await addProd(Product(categoryId: brakes, name: 'Тормозные колодки передние', brand: 'Brembo', price: 2900, stockQuantity: 12, description: 'Комплект передних тормозных колодок.').toMap());
    await addProd(Product(categoryId: brakes, name: 'Тормозной диск вентилируемый', brand: 'TRW', price: 2100, stockQuantity: 0, inStock: false, description: 'Передний тормозной диск, временно нет в наличии.').toMap());
  }
}
