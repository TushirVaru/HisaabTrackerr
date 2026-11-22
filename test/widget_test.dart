import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unified_app/app.dart';
import 'package:unified_app/features/auth/presentation/controllers/auth_controller.dart';

class FakeAuthController extends AuthController {
  @override
  AuthState build() {
    return const AuthState(status: AuthStatus.unauthenticated);
  }
}

void main() {
  testWidgets('UnifiedApp scaffold smoke test renders navigation bars', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(() => FakeAuthController()),
        ],
        child: const UnifiedApp(),
      ),
    );
    await tester.pump();

    // Verify global bar items are present
    expect(find.text('Hisaab'), findsOneWidget);
    expect(find.text('Split'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    // Verify default module is Hisaab with local tabs
    expect(find.text('MyMoney'), findsWidgets);
    expect(find.text('Analysis'), findsOneWidget);
    expect(find.text('Budgets'), findsOneWidget);
    expect(find.text('Accounts'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
  });
}
