import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../domain/entities/category.dart';
import '../controllers/categories_controller.dart';

void showAddCategoryDialog(
  BuildContext context,
  WidgetRef ref, [
  String defaultType = 'expense',
  Category? existingCategory,
]) {
  final nameController = TextEditingController(text: existingCategory?.name ?? '');
  String type = existingCategory?.type ?? defaultType;

  final defaultColors = [
    '0xFFFF5722',
    '0xFF2196F3',
    '0xFFE91E63',
    '0xFF9C27B0',
    '0xFF00BCD4',
    '0xFF4CAF50',
    '0xFFFF9800',
    '0xFF673AB7',
  ];
  String selectedColor = existingCategory?.color ?? defaultColors.first;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.dialog)),
        title: Text(
          existingCategory == null ? 'Add Category' : 'Edit Category',
          style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: nameController,
                label: 'Category Name',
                hint: 'e.g. Groceries, Gym, Investments',
                prefixIcon: Icons.category,
              ),
              const SizedBox(height: 12),
              const Text('Type', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 6),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('EXPENSE'),
                    selected: type == 'expense',
                    selectedColor: AppColors.expense,
                    onSelected: (_) => setDialogState(() => type = 'expense'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('INCOME'),
                    selected: type == 'income',
                    selectedColor: AppColors.income,
                    onSelected: (_) => setDialogState(() => type = 'income'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Color Accent', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in defaultColors)
                    GestureDetector(
                      onTap: () => setDialogState(() => selectedColor = c),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Color(int.parse(c)),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selectedColor == c ? Colors.white : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.black),
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isEmpty) return;

              if (existingCategory == null) {
                ref.read(categoriesControllerProvider.notifier).createCategory(
                  name: name,
                  type: type,
                  icon: 'category',
                  color: selectedColor,
                );
              } else {
                ref.read(categoriesControllerProvider.notifier).updateCategory(
                  existingCategory.copyWith(
                    name: name,
                    type: type,
                    color: selectedColor,
                  ),
                );
              }
              Navigator.pop(ctx);
            },
            child: Text(existingCategory == null ? 'Add' : 'Save', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ),
  );
}

/// Categories screen matching Screenshot 5 in Futuristic Dark UI
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    Future.microtask(() {
      ref.read(categoriesControllerProvider.notifier).loadCategories();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesState = ref.watch(categoriesControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bar,
        elevation: 0,
        title: Text(
          'Categories',
          style: GoogleFonts.orbitron(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.text,
            letterSpacing: 0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
            tooltip: 'Refresh',
            onPressed: () => ref.read(categoriesControllerProvider.notifier).loadCategories(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.accent,
          indicatorWeight: 3,
          labelColor: AppColors.accent,
          unselectedLabelColor: AppColors.textSecondary,
          labelStyle: GoogleFonts.orbitron(fontSize: 13, fontWeight: FontWeight.bold),
          tabs: [
            Tab(text: 'Expense (${categoriesState.expenseCategories.length})'),
            Tab(text: 'Income (${categoriesState.incomeCategories.length})'),
          ],
        ),
      ),
      body: categoriesState.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildCategoryTab(categoriesState.expenseCategories, 'expense'),
                _buildCategoryTab(categoriesState.incomeCategories, 'income'),
              ],
            ),
    );
  }

  Widget _buildCategoryTab(List<Category> categories, String type) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 80),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner matching Screenshot 5
          Container(
            margin: const EdgeInsets.all(AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.accentFill,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: AppColors.accentLine),
            ),
            child: const Row(
              children: [
                Icon(Icons.drag_indicator, size: 20, color: AppColors.accent),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Drag handle on the right to reorder categories. Top items appear first in the overlay.',
                    style: TextStyle(color: AppColors.text, fontSize: 12, height: 1.3),
                  ),
                ),
              ],
            ),
          ),

          // Header Row with Category Count & "+ Add" button matching Screenshot 5
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 4, AppSpacing.md, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 16,
                      decoration: BoxDecoration(
                        color: type == 'expense' ? AppColors.expense : AppColors.income,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${type == 'expense' ? 'Expense' : 'Income'} Categories',
                      style: GoogleFonts.orbitron(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        '${categories.length}',
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                InkWell(
                  onTap: () => showAddCategoryDialog(context, ref, type),
                  borderRadius: BorderRadius.circular(4),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      children: [
                        Icon(Icons.add, size: 16, color: AppColors.accent),
                        SizedBox(width: 4),
                        Text(
                          'Add',
                          style: TextStyle(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Category items
          if (categories.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text('No $type categories.', style: const TextStyle(color: AppColors.textSecondary)),
              ),
            )
          else
            ...categories.map((cat) => _buildCategoryRow(cat, type)),
        ],
      ),
    );
  }

  Widget _buildCategoryRow(Category category, String type) {
    Color itemColor = AppColors.accent;
    if (category.color.isNotEmpty) {
      try {
        var hex = category.color.replaceAll('#', '');
        if (hex.length == 6) hex = 'FF$hex';
        itemColor = Color(int.parse(hex, radix: 16));
      } catch (_) {}
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          // Circular Avatar
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: itemColor,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.restaurant_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          // Category Name
          Expanded(
            child: Text(
              category.name,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.text,
                fontSize: 15,
              ),
            ),
          ),
          // 3-dots popup menu
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 20, color: AppColors.textSecondary),
            color: AppColors.surface,
            onSelected: (val) {
              if (val == 'edit') {
                showAddCategoryDialog(context, ref, type, category);
              } else if (val == 'delete') {
                ref.read(categoriesControllerProvider.notifier).deleteCategory(category.id!);
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit, size: 16, color: AppColors.accent),
                    SizedBox(width: 8),
                    Text('Edit', style: TextStyle(color: AppColors.text)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, size: 16, color: AppColors.expense),
                    SizedBox(width: 8),
                    Text('Delete', style: TextStyle(color: AppColors.expense)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
          // Drag handle matching Screenshot 5
          const Icon(Icons.menu, size: 20, color: AppColors.textMuted),
        ],
      ),
    );
  }
}
