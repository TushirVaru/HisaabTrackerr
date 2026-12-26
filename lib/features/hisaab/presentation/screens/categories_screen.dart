import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../domain/entities/category.dart';
import '../controllers/categories_controller.dart';
import '../widgets/hisaab_icon_helper.dart';

/// Opens a dialog to create or edit a Hisaab [Category].
void showAddCategoryDialog(
  BuildContext context,
  WidgetRef ref, [
  String defaultType = 'expense',
  Category? existingCategory,
]) {
  final p = context.palette;
  final nameController = TextEditingController(text: existingCategory?.name ?? '');
  String type = existingCategory?.type ?? defaultType;

  final defaultColors = [
    '0xFF0D6E4F',
    '0xFFC84B31',
    '0xFF1D4ED8',
    '0xFFD97706',
    '0xFF7C3AED',
    '0xFF0891B2',
  ];
  String selectedColor = existingCategory?.color ?? defaultColors.first;
  String selectedIcon = existingCategory?.icon ?? 'category';

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.border),
        ),
        title: Text(
          existingCategory == null ? 'Add category' : 'Edit category',
          style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w700, color: p.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: nameController,
                label: 'Category name',
                hint: 'e.g. Groceries, Gym, Investments',
                prefixIcon: Icons.category_outlined,
              ),
              const SizedBox(height: 14),
              Text('Type', style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Expense'),
                    selected: type == 'expense',
                    selectedColor: p.expenseSoft,
                    side: BorderSide(color: type == 'expense' ? p.expense : p.border),
                    labelStyle: GoogleFonts.inter(
                      color: type == 'expense' ? p.expense : p.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setDialogState(() => type = 'expense'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Income'),
                    selected: type == 'income',
                    selectedColor: p.incomeSoft,
                    side: BorderSide(color: type == 'income' ? p.income : p.border),
                    labelStyle: GoogleFonts.inter(
                      color: type == 'income' ? p.income : p.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setDialogState(() => type = 'income'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text('Icon', style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in HisaabIconHelper.selectableCategoryIcons.take(16))
                    GestureDetector(
                      onTap: () => setDialogState(() => selectedIcon = entry.key),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: selectedIcon == entry.key ? p.accentSoft : p.surfaceElevated,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: selectedIcon == entry.key ? p.accent : p.border,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          entry.value,
                          size: 18,
                          color: selectedIcon == entry.key ? p.accent : p.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text('Color', style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in defaultColors)
                    GestureDetector(
                      onTap: () => setDialogState(() => selectedColor = c),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Color(int.parse(c)),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selectedColor == c ? p.textPrimary : Colors.transparent,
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
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isEmpty) return;

              if (existingCategory == null) {
                ref.read(categoriesControllerProvider.notifier).createCategory(
                      name: name,
                      type: type,
                      icon: selectedIcon,
                      color: selectedColor,
                    );
              } else {
                ref.read(categoriesControllerProvider.notifier).updateCategory(
                      existingCategory.copyWith(
                        name: name,
                        type: type,
                        icon: selectedIcon,
                        color: selectedColor,
                      ),
                    );
              }
              Navigator.pop(ctx);
            },
            child: Text(existingCategory == null ? 'Add' : 'Save'),
          ),
        ],
      ),
    ),
  );
}

/// Swiss-Editorial Categories Screen with grouped inset sheets.
/// Manages income and expense categories, icons, visibility, and sort order.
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
    final p = context.palette;
    final categoriesState = ref.watch(categoriesControllerProvider);

    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Categories',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => showAddCategoryDialog(
                    context,
                    ref,
                    _tabController.index == 0 ? 'expense' : 'income',
                  ),
                  icon: Icon(Icons.add_rounded, size: 17, color: p.accent),
                  label: Text('Add', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: p.accent)),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
            child: TabBar(
              controller: _tabController,
              indicatorColor: p.textPrimary,
              indicatorWeight: 2,
              labelColor: p.textPrimary,
              unselectedLabelColor: p.textMuted,
              labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
              tabs: [
                Tab(text: 'Expense (${categoriesState.expenseCategories.length})'),
                Tab(text: 'Income (${categoriesState.incomeCategories.length})'),
              ],
            ),
          ),
          Expanded(
            child: categoriesState.isLoading
                ? Center(child: CircularProgressIndicator(color: p.accent, strokeWidth: 2))
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildCategoryTab(p, categoriesState.expenseCategories, 'expense'),
                      _buildCategoryTab(p, categoriesState.incomeCategories, 'income'),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryTab(AppPalette p, List<Category> categories, String type) {
    if (categories.isEmpty) {
      return Center(
        child: Text('No $type categories.', style: GoogleFonts.inter(color: p.textMuted)),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border),
        ),
        child: Column(
          children: [
            for (int i = 0; i < categories.length; i++) ...[
              _buildCategoryRow(p, categories[i], type),
              if (i < categories.length - 1)
                Divider(height: 1, indent: 46, endIndent: 16, color: p.border),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryRow(AppPalette p, Category category, String type) {
    Color itemColor = p.accent;
    if (category.color.isNotEmpty) {
      try {
        var hex = category.color.replaceAll('#', '');
        if (hex.length == 6) hex = 'FF$hex';
        itemColor = Color(int.parse(hex, radix: 16));
      } catch (_) {}
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: itemColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              HisaabIconHelper.categoryIcon(category.icon, fallbackName: category.name),
              color: itemColor,
              size: 18,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              category.name,
              style: GoogleFonts.inter(fontWeight: FontWeight.w500, color: p.textPrimary, fontSize: 14),
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz_rounded, size: 18, color: p.textMuted),
            color: p.surface,
            onSelected: (val) {
              if (val == 'edit') {
                showAddCategoryDialog(context, ref, type, category);
              } else if (val == 'delete') {
                ref.read(categoriesControllerProvider.notifier).deleteCategory(category.id!);
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'edit',
                child: Text('Edit', style: GoogleFonts.inter(color: p.textPrimary)),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text('Delete', style: GoogleFonts.inter(color: p.expense)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
