import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unified_app/features/hisaab/presentation/controllers/accounts_controller.dart';
import 'package:unified_app/features/hisaab/presentation/controllers/budgets_controller.dart';
import 'package:unified_app/features/hisaab/presentation/controllers/categories_controller.dart';
import 'package:unified_app/features/hisaab/presentation/controllers/records_controller.dart';
import 'package:unified_app/features/hisaab/presentation/screens/accounts_screen.dart';
import 'package:unified_app/features/hisaab/presentation/screens/budgets_screen.dart';
import 'package:unified_app/features/hisaab/presentation/screens/categories_screen.dart';
import 'package:unified_app/features/hisaab/presentation/screens/records_screen.dart';
import '../../helpers/fake_hisaab_repositories.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async {
        return '.';
      },
    );
  });

  Widget buildTestApp(Widget screen) {
    return ProviderScope(
      overrides: [
        recordRepositoryProvider.overrideWithValue(FakeRecordRepository()),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        accountRepositoryProvider.overrideWithValue(FakeAccountRepository()),
        budgetRepositoryProvider.overrideWithValue(FakeBudgetRepository()),
      ],
      child: MaterialApp(
        home: screen,
      ),
    );
  }

  testWidgets('MyMoney RecordsScreen renders correctly with wired state', (tester) async {
    await tester.pumpWidget(buildTestApp(const RecordsScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(RecordsScreen), findsOneWidget);
    expect(find.text('Records'), findsOneWidget);
  });

  testWidgets('CategoriesScreen renders correctly with wired categories', (tester) async {
    await tester.pumpWidget(buildTestApp(const CategoriesScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(CategoriesScreen), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
  });

  testWidgets('AccountsScreen renders correctly with wired accounts', (tester) async {
    await tester.pumpWidget(buildTestApp(const AccountsScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(AccountsScreen), findsOneWidget);
    expect(find.text('Accounts'), findsOneWidget);
    expect(find.text('Primary Bank'), findsOneWidget);
  });

  testWidgets('BudgetsScreen renders correctly with wired budgets', (tester) async {
    await tester.pumpWidget(buildTestApp(const BudgetsScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(BudgetsScreen), findsOneWidget);
    expect(find.text('Budgets'), findsOneWidget);
  });
}
