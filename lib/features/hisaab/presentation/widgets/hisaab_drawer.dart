import 'package:flutter/material.dart';

/// Navigation drawer menu for switching between Hisaab sections.
class HisaabDrawer extends StatelessWidget {
  final int currentIndex;
  final Function(int) onItemSelected;

  const HisaabDrawer({
    super.key,
    required this.currentIndex,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            // Header
            _buildHeader(),

            // Menu items
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildDrawerItem(
                    icon: Icons.receipt_long,
                    title: 'Records',
                    onTap: () => _navigateTo(0, context),
                    isSelected: currentIndex == 0,
                  ),
                  _buildDrawerItem(
                    icon: Icons.pie_chart,
                    title: 'Analysis',
                    onTap: () => _navigateTo(1, context),
                    isSelected: currentIndex == 1,
                  ),
                  _buildDrawerItem(
                    icon: Icons.account_balance_wallet,
                    title: 'Budgets',
                    onTap: () => _navigateTo(2, context),
                    isSelected: currentIndex == 2,
                  ),
                  _buildDrawerItem(
                    icon: Icons.account_balance,
                    title: 'Accounts',
                    onTap: () => _navigateTo(3, context),
                    isSelected: currentIndex == 3,
                  ),
                  _buildDrawerItem(
                    icon: Icons.category,
                    title: 'Categories',
                    onTap: () => _navigateTo(4, context),
                    isSelected: currentIndex == 4,
                  ),

                  const Divider(height: 32),

                  _buildDrawerItem(
                    icon: Icons.settings,
                    title: 'Preferences',
                    onTap: () => _showFeatureDialog(context, 'Preferences'),
                  ),
                  _buildDrawerItem(
                    icon: Icons.file_download,
                    title: 'Export Report',
                    onTap: () => _showFeatureDialog(context, 'Export Report'),
                  ),
                  _buildDrawerItem(
                    icon: Icons.backup,
                    title: 'Backup & Restore',
                    onTap: () => _showFeatureDialog(context, 'Backup & Restore'),
                  ),
                  _buildDrawerItem(
                    icon: Icons.delete_forever,
                    title: 'Delete & Reset',
                    onTap: () => _showFeatureDialog(context, 'Delete & Reset'),
                    isDestructive: true,
                  ),

                  const Divider(height: 32),

                  // Pro version banner
                  _buildProBanner(context),

                  const Divider(height: 32),

                  _buildDrawerItem(
                    icon: Icons.thumb_up,
                    title: 'Like MyMoney',
                    onTap: () => _showFeatureDialog(context, 'Like MyMoney'),
                  ),
                  _buildDrawerItem(
                    icon: Icons.help_outline,
                    title: 'Help',
                    onTap: () => _showFeatureDialog(context, 'Help'),
                  ),
                  _buildDrawerItem(
                    icon: Icons.feedback,
                    title: 'Feedback',
                    onTap: () => _showFeatureDialog(context, 'Feedback'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.blue,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.account_balance_wallet,
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MyMoney',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Track your expenses',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isSelected = false,
    bool isDestructive = false,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: isDestructive
            ? Colors.red
            : isSelected
                ? Colors.blue
                : Colors.grey,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isDestructive ? Colors.red : null,
        ),
      ),
      selected: isSelected,
      selectedTileColor: Colors.blue.withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      onTap: onTap,
    );
  }

  Widget _buildProBanner(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.amber.withOpacity(0.2),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.amber,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(
            Icons.star,
            color: Colors.white,
          ),
        ),
        title: const Text(
          'Go Pro',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: const Text('Remove ads, unlock features'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _showFeatureDialog(context, 'Pro Version'),
      ),
    );
  }

  void _navigateTo(int index, BuildContext context) {
    onItemSelected(index);
    Navigator.pop(context);
  }

  void _showFeatureDialog(BuildContext context, String feature) {
    Navigator.pop(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(feature),
        content: const Text(
          'This feature is coming soon! Stay tuned for updates.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}