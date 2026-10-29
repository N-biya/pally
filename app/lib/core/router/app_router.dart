import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/router/app_shell.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/dev/dev_routes.dart';
import 'package:parchi/features/auth/application/auth_state.dart';
import 'package:parchi/features/auth/presentation/auth_callback_screen.dart';
import 'package:parchi/features/auth/presentation/reset_password_screen.dart';
import 'package:parchi/features/auth/presentation/sign_in_screen.dart';
import 'package:parchi/features/auth/presentation/sign_up_screen.dart';
import 'package:parchi/features/auth/presentation/splash_screen.dart';
import 'package:parchi/features/auth/presentation/verify_email_screen.dart';
import 'package:parchi/features/capture/presentation/capture_queue_screen.dart';
import 'package:parchi/features/capture/presentation/paste_screen.dart';
import 'package:parchi/features/capture/presentation/review_screen.dart';
import 'package:parchi/features/catalog/presentation/catalog_screen.dart';
import 'package:parchi/features/catalog/presentation/menu_card_screen.dart';
import 'package:parchi/features/catalog/presentation/product_editor_screen.dart';
import 'package:parchi/features/customers/presentation/customer_detail_screen.dart';
import 'package:parchi/features/customers/presentation/customer_edit_screen.dart';
import 'package:parchi/features/customers/presentation/customers_screen.dart';
import 'package:parchi/features/customers/presentation/win_back_screen.dart';
import 'package:parchi/features/delivery/presentation/delivered_sheet.dart';
import 'package:parchi/features/delivery/presentation/delivery_list_screen.dart';
import 'package:parchi/features/delivery/presentation/rider_share_bar.dart';
import 'package:parchi/features/expenses/presentation/expenses_screen.dart';
import 'package:parchi/features/insights/presentation/insights_screen.dart';
import 'package:parchi/features/messages/presentation/template_editor_screen.dart';
import 'package:parchi/features/messages/presentation/templates_screen.dart';
import 'package:parchi/features/more/presentation/more_screen.dart';
import 'package:parchi/features/onboarding/presentation/ai_privacy_screen.dart';
import 'package:parchi/features/onboarding/presentation/business_details_screen.dart';
import 'package:parchi/features/onboarding/presentation/look_screen.dart';
import 'package:parchi/features/onboarding/presentation/starter_products_screen.dart';
import 'package:parchi/features/order_page/presentation/order_page_screen.dart';
import 'package:parchi/features/orders/presentation/order_detail_screen.dart';
import 'package:parchi/features/orders/presentation/order_form_screen.dart';
import 'package:parchi/features/orders/presentation/orders_calendar_screen.dart';
import 'package:parchi/features/orders/presentation/orders_screen.dart';
import 'package:parchi/features/payments/presentation/record_payment_screen.dart';
import 'package:parchi/features/prep/presentation/prep_list_screen.dart';
import 'package:parchi/features/prep/presentation/prep_share_bar.dart';
import 'package:parchi/features/recipes/presentation/recipe_screen.dart';
import 'package:parchi/features/recipes/presentation/shopping_list_screen.dart';
import 'package:parchi/features/requests/presentation/requests_screen.dart';
import 'package:parchi/features/settings/presentation/account_screen.dart';
import 'package:parchi/features/settings/presentation/appearance_screen.dart';
import 'package:parchi/features/settings/presentation/business_profile_screen.dart';
import 'package:parchi/features/settings/presentation/delete_account_screen.dart';
import 'package:parchi/features/settings/presentation/export_screen.dart';
import 'package:parchi/features/settings/presentation/language_screen.dart';
import 'package:parchi/features/settings/presentation/privacy_settings_screen.dart';
import 'package:parchi/features/settings/presentation/reminder_settings_screen.dart';
import 'package:parchi/features/settings/presentation/security_settings_screen.dart';
import 'package:parchi/features/settings/presentation/settings_screen.dart';
import 'package:parchi/features/settings/presentation/sync_settings_screen.dart';
import 'package:parchi/features/settings/presentation/whatsapp_settings_screen.dart';
import 'package:parchi/features/today/presentation/today_screen.dart';
import 'package:parchi/features/tutorial/tutorial_screen.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// App router (FE §4). Tabs live in a [StatefulShellRoute]; everything else
/// is full-screen on the root navigator.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref
    ..listen(appStartProvider, (_, _) => refresh.value++)
    ..listen(passwordRecoveryProvider, (_, _) => refresh.value++)
    ..onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      // Dev tools open in any start state (debug builds only).
      if (kDebugMode && state.matchedLocation.startsWith('/dev/')) return null;
      return resolveStartRedirect(
        ref.read(appStartProvider),
        state.uri,
        recovering: ref.read(passwordRecoveryProvider),
      );
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: Routes.signIn, builder: (_, _) => const SignInScreen()),
      GoRoute(
        path: Routes.signUp,
        builder: (_, _) => const SignUpScreen(),
      ),
      GoRoute(
        path: Routes.verifyEmail,
        builder: (_, state) => VerifyEmailScreen(
          email: state.uri.queryParameters['email'] ?? '',
        ),
      ),
      GoRoute(
        path: Routes.resetPassword,
        builder: (_, _) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: Routes.authCallback,
        builder: (_, _) => const AuthCallbackScreen(),
      ),
      GoRoute(
        path: Routes.onboardingBusiness,
        builder: (_, _) => const BusinessDetailsScreen(),
      ),
      GoRoute(
        path: Routes.onboardingProducts,
        builder: (_, _) => const StarterProductsScreen(),
      ),
      GoRoute(
        path: Routes.onboardingLook,
        builder: (_, _) => const LookScreen(),
      ),
      GoRoute(
        path: Routes.onboardingAiPrivacy,
        builder: (_, _) => const AiPrivacyScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.today,
                builder: (_, _) => const TodayScreen(),
                routes: [
                  GoRoute(
                    path: 'prep/:date',
                    builder: (_, state) => PrepListScreen(
                      day: _dayParam(state.pathParameters['date']),
                      footer: (shown) => PrepShareBar(
                        day: shown.day,
                        groups: shown.groups,
                        byWindow: shown.byWindow,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'delivery/:date',
                    builder: (_, state) => DeliveryListScreen(
                      day: _dayParam(state.pathParameters['date']),
                      onDelivered: (context, ref, order) =>
                          unawaited(markDelivered(context, ref, order)),
                      footer: (day, sections) =>
                          RiderShareBar(day: day, sections: sections),
                    ),
                  ),
                ],
              ),
            ],
          ),
          // `calendar` and `new` must precede `:id`.
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.orders,
                builder: (_, _) => const OrdersScreen(),
                routes: [
                  GoRoute(
                    path: 'calendar',
                    builder: (_, _) => const OrdersCalendarScreen(),
                  ),
                  GoRoute(
                    path: Routes.newId,
                    parentNavigatorKey: _rootKey,
                    builder: (_, state) => OrderFormScreen(
                      customerId: state.uri.queryParameters['customerId'],
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (_, state) => OrderDetailScreen(
                      orderId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootKey,
                        builder: (_, state) => OrderFormScreen(
                          orderId: state.pathParameters['id'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.customers,
                builder: (_, _) => const CustomersScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) => CustomerDetailScreen(
                      customerId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootKey,
                        builder: (_, state) => CustomerEditScreen(
                          customerId: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.more,
                builder: (_, _) => const MoreScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.capturePaste,
        builder: (_, _) => const PasteScreen(),
      ),
      GoRoute(
        path: Routes.captureQueue,
        builder: (_, _) => const CaptureQueueScreen(),
      ),
      GoRoute(
        path: '/capture/review/:draftId',
        builder: (_, state) =>
            ReviewScreen(draftId: state.pathParameters['draftId']!),
      ),
      GoRoute(
        path: Routes.newPaymentPath,
        builder: (_, state) => RecordPaymentScreen(
          orderId: state.uri.queryParameters['orderId'],
          draftImage: state.uri.queryParameters['draftImage'],
        ),
      ),
      GoRoute(
        path: '/payments/:id',
        builder: (_, state) =>
            RecordPaymentScreen(paymentId: state.pathParameters['id']),
      ),
      GoRoute(
        path: Routes.catalog,
        builder: (_, _) => const CatalogScreen(),
        routes: [
          GoRoute(
            path: ':productId',
            builder: (_, state) => ProductEditorScreen(
              productId: state.pathParameters['productId']!,
            ),
            routes: [
              GoRoute(
                path: 'recipe',
                builder: (_, state) => RecipeScreen(
                  productId: state.pathParameters['productId']!,
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.insights,
        builder: (_, _) => const InsightsScreen(),
      ),
      GoRoute(
        path: Routes.winBack,
        builder: (_, _) => const WinBackScreen(),
      ),
      GoRoute(
        path: Routes.menuCard,
        builder: (_, _) => const MenuCardScreen(),
      ),
      GoRoute(
        path: Routes.shoppingList,
        builder: (_, _) => const ShoppingListScreen(),
      ),
      GoRoute(
        path: Routes.tutorial,
        builder: (_, _) => const TutorialScreen(),
      ),
      GoRoute(
        path: Routes.requests,
        builder: (_, _) => const RequestsScreen(),
      ),
      GoRoute(
        path: Routes.expenses,
        builder: (_, _) => const ExpensesScreen(),
      ),
      GoRoute(
        path: Routes.templates,
        builder: (_, _) => const TemplatesScreen(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (_, state) => TemplateEditorScreen(
              id: state.pathParameters['id']!,
              language: state.uri.queryParameters['lang'],
            ),
          ),
        ],
      ),
      GoRoute(
        path: Routes.settings,
        builder: (_, _) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: Routes.settingsBusiness.substring(Routes.settings.length + 1),
            builder: (_, _) => const BusinessProfileScreen(),
          ),
          GoRoute(
            path: Routes.settingsAppearance.substring(
              Routes.settings.length + 1,
            ),
            builder: (_, _) => const AppearanceScreen(),
          ),
          GoRoute(
            path: Routes.settingsLanguage.substring(Routes.settings.length + 1),
            builder: (_, _) => const LanguageScreen(),
          ),
          GoRoute(
            path: Routes.settingsSync.substring(Routes.settings.length + 1),
            builder: (_, _) => const SyncSettingsScreen(),
          ),
          GoRoute(
            path: Routes.settingsWhatsapp.substring(Routes.settings.length + 1),
            builder: (_, _) => const WhatsAppSettingsScreen(),
          ),
          GoRoute(
            path: Routes.settingsReminders.substring(
              Routes.settings.length + 1,
            ),
            builder: (_, _) => const ReminderSettingsScreen(),
          ),
          GoRoute(
            path: Routes.settingsPrivacy.substring(Routes.settings.length + 1),
            builder: (_, _) => const PrivacySettingsScreen(),
          ),
          GoRoute(
            path: Routes.settingsSecurity.substring(Routes.settings.length + 1),
            builder: (_, _) => const SecuritySettingsScreen(),
          ),
          GoRoute(
            path: Routes.settingsOrderPage.substring(
              Routes.settings.length + 1,
            ),
            builder: (_, _) => const OrderPageScreen(),
          ),
          GoRoute(
            path: Routes.settingsExport.substring(Routes.settings.length + 1),
            builder: (_, _) => const ExportScreen(),
          ),
          GoRoute(
            path: Routes.settingsAccount.substring(Routes.settings.length + 1),
            builder: (_, _) => const AccountScreen(),
            routes: [
              GoRoute(
                path: 'delete',
                builder: (_, _) => const DeleteAccountScreen(),
              ),
            ],
          ),
        ],
      ),
      ...DevRoutes.routes(),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// `YYYY-MM-DD` route parameter → Karachi day as UTC midnight; today if bad.
DateTime _dayParam(String? raw) {
  final p = raw?.split('-').map(int.tryParse).toList();
  if (p != null && p.length == 3 && p.every((x) => x != null)) {
    return DateTime.utc(p[0]!, p[1]!, p[2]!);
  }
  return karachiDay(DateTime.now());
}
