import 'package:flutter/material.dart';

import '../../../inventory_stock_helper.dart';
import '../../../live_translated_text.dart';

class InventoryProductTile extends StatelessWidget {
  const InventoryProductTile({
    super.key,
    required this.product,
    required this.image,
    required this.onEdit,
    required this.onEditImage,
    required this.onDelete,
    this.onShareLowStock,
  });

  final Map<String, dynamic> product;
  final Widget image;
  final VoidCallback onEdit;
  final VoidCallback onEditImage;
  final VoidCallback onDelete;
  final VoidCallback? onShareLowStock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isLowStock = InventoryStockHelper.isLowStock(product);
    final isOutOfStock = InventoryStockHelper.isOutOfStock(product);
    final statusColor = isOutOfStock
        ? colors.error
        : isLowStock
        ? const Color(0xFFD97706)
        : const Color(0xFF059669);
    final statusLabel = isOutOfStock
        ? 'Out of stock'
        : isLowStock
        ? 'Low stock'
        : 'In stock';
    final sku = product['sku']?.toString() ?? '';
    final category = product['category']?.toString() ?? 'General';

    final isDark = theme.brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131D31) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isOutOfStock || isLowStock
              ? statusColor.withValues(alpha: isDark ? 0.35 : 0.25)
              : (isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : const Color(0xFFE2E8F0)),
        ),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF0F2447))
                .withValues(alpha: isDark ? 0.22 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(width: 44, height: 44, child: image),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        '${product['product_name'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      LiveTranslatedText(
                        '${sku.isEmpty ? '' : 'Barcode: $sku · '}$category',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      LiveTranslatedText(
                        '₹${product['unit_price'] ?? 0}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    constraints: const BoxConstraints(minHeight: 24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: LiveTranslatedText(
                      statusLabel,
                      maxLines: 1,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  LiveTranslatedText(
                    '${product['current_stock'] ?? 0}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  LiveTranslatedText(
                    '${product['unit'] ?? 'pcs'}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'Edit product',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
              ),
              IconButton(
                tooltip: 'Product image',
                onPressed: onEditImage,
                icon: Icon(
                  (product['image_url']?.toString().isNotEmpty ?? false)
                      ? Icons.photo_camera_back_outlined
                      : Icons.add_photo_alternate_outlined,
                ),
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
              ),
              if (onShareLowStock != null)
                IconButton(
                  tooltip: 'Share restock message',
                  onPressed: onShareLowStock,
                  icon: const Icon(Icons.share_outlined),
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                ),
              IconButton(
                tooltip: 'Delete product',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
                color: colors.error,
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
