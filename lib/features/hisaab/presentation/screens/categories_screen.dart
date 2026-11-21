import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/category.dart';
import '../controllers/categories_controller.dart';

/// Categories screen following MyMoney style with grouped Income/Expense
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen>
    with SingleTickerProviderStateMixin {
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
      appBar: AppBar(
        title: const Text('Categories'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Expense'),
            Tab(text: 'Income'),
          ],
        ),
      ),
      body: categoriesState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildCategoriesList(categoriesState.expenseCategories, 'expense'),
                _buildCategoriesList(categoriesState.incomeCategories, 'income'),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddCategoryDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildCategoriesList(List<Category> categories, String type) {
    if (categories.isEmpty) {
      return _buildEmptyState(type);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final category = categories[index];
        return _buildCategoryCard(category);
      },
    );
  }

  Widget _buildCategoryCard(Category category) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: _parseColor(category.color),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            _getCategoryIcon(category.icon),
            color: Colors.white,
          ),
        ),
        title: Text(
          category.name,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: category.isHidden
            ? const Text('Hidden', style: TextStyle(color: Colors.orange, fontSize: 12))
            : null,
        trailing: PopupMenuButton(
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  Icon(Icons.edit, size: 20),
                  SizedBox(width: 8),
                  Text('Edit'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'hide',
              child: Row(
                children: [
                  Icon(category.isHidden ? Icons.visibility : Icons.visibility_off, size: 20),
                  const SizedBox(width: 8),
                  Text(category.isHidden ? 'Show' : 'Hide'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, size: 20, color: Colors.red),
                  SizedBox(width: 8),
                  Text('Delete', style: TextStyle(color: Colors.red)),
                ],
              ),
            ),
          ],
          onSelected: (value) {
            switch (value) {
              case 'edit':
                _showEditCategoryDialog(category);
                break;
              case 'hide':
                ref
                    .read(categoriesControllerProvider.notifier)
                    .hideCategory(category.id!, !category.isHidden);
                break;
              case 'delete':
                _showDeleteConfirmation(category);
                break;
            }
          },
        ),
        onTap: () => _showEditCategoryDialog(category),
      ),
    );
  }

  Widget _buildEmptyState(String type) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.category,
            size: 80,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          Text(
            'No ${type} categories',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tap + to add a category',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  void _showAddCategoryDialog() {
    String selectedType = _tabController.index == 0 ? 'expense' : 'income';
    String selectedColor = '#FF5722';
    String selectedIcon = 'other';
    final nameController = TextEditingController();

    final colors = [
      '#F44336', '#E91E63', '#9C27B0', '#673AB7',
      '#3F51B5', '#2196F3', '#03A9F4', '#00BCD4',
      '#009688', '#4CAF50', '#8BC34A', '#CDDC39',
      '#FFC107', '#FF9800', '#FF5722', '#795548',
    ];

    final icons = [
      {'icon': 'food', 'name': 'Food', 'iconData': Icons.restaurant},
      {'icon': 'transport', 'name': 'Transport', 'iconData': Icons.directions_car},
      {'icon': 'shopping', 'name': 'Shopping', 'iconData': Icons.shopping_bag},
      {'icon': 'bills', 'name': 'Bills', 'iconData': Icons.receipt},
      {'icon': 'entertainment', 'name': 'Entertainment', 'iconData': Icons.movie},
      {'icon': 'health', 'name': 'Health', 'iconData': Icons.local_hospital},
      {'icon': 'education', 'name': 'Education', 'iconData': Icons.school},
      {'icon': 'salary', 'name': 'Salary', 'iconData': Icons.work},
      {'icon': 'investment', 'name': 'Investment', 'iconData': Icons.trending_up},
      {'icon': 'gift', 'name': 'Gift', 'iconData': Icons.card_giftcard},
      {'icon': 'other', 'name': 'Other', 'iconData': Icons.more_horiz},
    ];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add Category'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category name
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Category Name',
                    hintText: 'e.g., Groceries',
                  ),
                ),
                const SizedBox(height: 16),

                // Type selector
                const Text('Type', style: TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Expense'),
                      selected: selectedType == 'expense',
                      onSelected: (_) {
                        setDialogState(() {
                          selectedType = 'expense';
                          // Reset to a default expense icon
                          selectedIcon = 'other';
                        });
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Income'),
                      selected: selectedType == 'income',
                      onSelected: (_) {
                        setDialogState(() {
                          selectedType = 'income';
                          selectedIcon = 'salary';
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Color selector
                const Text('Color', style: TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: colors.map((color) {
                    final isSelected = color == selectedColor;
                    return GestureDetector(
                      onTap: () => setDialogState(() => selectedColor = color),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _parseColor(color),
                          borderRadius: BorderRadius.circular(8),
                          border: isSelected
                              ? Border.all(color: Colors.white, width: 2)
                              : null,
                        ),
                        child: isSelected
                            ? const Icon(Icons.check, color: Colors.white, size: 20)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                // Icon selector
                const Text('Icon', style: TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: icons.map((item) {
                    final isSelected = item['icon'] == selectedIcon;
                    return GestureDetector(
                      onTap: () => setDialogState(() => selectedIcon = item['icon'] as String),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _parseColor(selectedColor)
                              : Colors.grey[800],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          item['iconData'] as IconData,
                          color: Colors.white,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.isNotEmpty) {
                  final category = Category(
                    name: nameController.text,
                    color: selectedColor,
                    icon: selectedIcon,
                    type: selectedType,
                    sortOrder: selectedType == 'expense'
                        ? ref.read(categoriesControllerProvider).expenseCategories.length
                        : ref.read(categoriesControllerProvider).incomeCategories.length,
                  );
                  ref.read(categoriesControllerProvider.notifier).addCategory(category);
                  Navigator.pop(context);
                }
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditCategoryDialog(Category category) {
    String selectedColor = category.color;
    String selectedIcon = category.icon;
    final nameController = TextEditingController(text: category.name);

    final colors = [
      '#F44336', '#E91E63', '#9C27B0', '#673AB7',
      '#3F51B5', '#2196F3', '#03A9F4', '#00BCD4',
      '#009688', '#4CAF50', '#8BC34A', '#CDDC39',
      '#FFC107', '#FF9800', '#FF5722', '#795548',
    ];

    final icons = [
      {'icon': 'food', 'name': 'Food', 'iconData': Icons.restaurant},
      {'icon': 'transport', 'name': 'Transport', 'iconData': Icons.directions_car},
      {'icon': 'shopping', 'name': 'Shopping', 'iconData': Icons.shopping_bag},
      {'icon': 'bills', 'name': 'Bills', 'iconData': Icons.receipt},
      {'icon': 'entertainment', 'name': 'Entertainment', 'iconData': Icons.movie},
      {'icon': 'health', 'name': 'Health', 'iconData': Icons.local_hospital},
      {'icon': 'education', 'name': 'Education', 'iconData': Icons.school},
      {'icon': 'salary', 'name': 'Salary', 'iconData': Icons.work},
      {'icon': 'investment', 'name': 'Investment', 'iconData': Icons.trending_up},
      {'icon': 'gift', 'name': 'Gift', 'iconData': Icons.card_giftcard},
      {'icon': 'other', 'name': 'Other', 'iconData': Icons.more_horiz},
    ];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Category'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category name
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Category Name'),
                ),
                const SizedBox(height: 16),

                // Color selector
                const Text('Color', style: TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: colors.map((color) {
                    final isSelected = color == selectedColor;
                    return GestureDetector(
                      onTap: () => setDialogState(() => selectedColor = color),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _parseColor(color),
                          borderRadius: BorderRadius.circular(8),
                          border: isSelected
                              ? Border.all(color: Colors.white, width: 2)
                              : null,
                        ),
                        child: isSelected
                            ? const Icon(Icons.check, color: Colors.white, size: 20)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                // Icon selector
                const Text('Icon', style: TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: icons.map((item) {
                    final isSelected = item['icon'] == selectedIcon;
                    return GestureDetector(
                      onTap: () => setDialogState(() => selectedIcon = item['icon'] as String),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: isSelected ? _parseColor(selectedColor) : Colors.grey[800],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          item['iconData'] as IconData,
                          color: Colors.white,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.isNotEmpty) {
                  final updated = category.copyWith(
                    name: nameController.text,
                    color: selectedColor,
                    icon: selectedIcon,
                  );
                  ref.read(categoriesControllerProvider.notifier).updateCategory(updated);
                  Navigator.pop(context);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmation(Category category) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Category'),
        content: Text(
          'Are you sure you want to delete "${category.name}"? Transactions in this category will not be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              ref.read(categoriesControllerProvider.notifier).deleteCategory(category.id!);
              Navigator.pop(context);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Color _parseColor(String hexColor) {
    try {
      hexColor = hexColor.toUpperCase().replaceAll('#', '');
      if (hexColor.length == 6) {
        hexColor = 'FF$hexColor';
      }
      return Color(int.parse(hexColor, radix: 16));
    } catch (e) {
      return Colors.grey;
    }
  }

  IconData _getCategoryIcon(String iconName) {
    final iconMap = {
      'food': Icons.restaurant,
      'transport': Icons.directions_car,
      'shopping': Icons.shopping_bag,
      'bills': Icons.receipt,
      'entertainment': Icons.movie,
      'health': Icons.local_hospital,
      'education': Icons.school,
      'salary': Icons.work,
      'investment': Icons.trending_up,
      'gift': Icons.card_giftcard,
      'other': Icons.more_horiz,
    };
    return iconMap[iconName.toLowerCase()] ?? Icons.category;
  }
}