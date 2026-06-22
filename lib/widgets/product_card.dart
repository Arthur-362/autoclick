import 'package:flutter/material.dart';

import '../models/product.dart';
import '../theme/app_theme.dart';
import 'buy_bottom_sheet.dart';
import 'placeholder_image.dart';

class ProductCard extends StatelessWidget {
  final Product product;
  const ProductCard({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PlaceholderImage(imageUrl: product.imageUrl),
            const SizedBox(height: 10),
            Text(
              product.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 2),
            Text(
              product.sizeLabel ?? product.brand,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${product.price.toStringAsFixed(0)} сом',
                    style: const TextStyle(color: AppColors.accentOrange, fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!product.inStock)
              Text('Нет в наличии', style: TextStyle(color: Colors.red.shade400, fontSize: 12, fontWeight: FontWeight.w600))
            else
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(38)),
                  onPressed: () => showBuyBottomSheet(context, product),
                  child: const Text('Купить', style: TextStyle(fontSize: 14)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
