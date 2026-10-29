/// Every route path from FE §4, plus helpers that build parameterised paths.
///
/// Screens navigate with these instead of string literals, e.g.
/// `context.go(Routes.order(id))`.
abstract final class Routes {
  static const splash = '/splash';

  static const signIn = '/auth/sign-in';
  static const signUp = '/auth/sign-up';
  static const verifyEmail = '/auth/verify-email';
  static String verifyEmailFor(String email) =>
      Uri(path: verifyEmail, queryParameters: {'email': email}).toString();

  /// Email-confirmation links land here (`parchi://app/auth/callback`);
  /// supabase_flutter exchanges the code, then the start redirect moves on.
  static const authCallback = '/auth/callback';
  static const resetPassword = '/auth/reset';

  static const onboardingBusiness = '/onboarding/business';
  static const onboardingProducts = '/onboarding/products';
  static const onboardingLook = '/onboarding/look';
  static const onboardingAiPrivacy = '/onboarding/ai-privacy';

  static const today = '/today';
  static String prepList(String date) => '$today/prep/$date';
  static String deliveryList(String date) => '$today/delivery/$date';

  static const orders = '/orders';
  static const ordersCalendar = '$orders/calendar';
  static const newOrder = '$orders/new';
  static String newOrderFor({required String customerId}) => Uri(
    path: newOrder,
    queryParameters: {'customerId': customerId},
  ).toString();
  static String order(String id) => '$orders/$id';
  static String editOrder(String id) => '$orders/$id/edit';

  static const capturePaste = '/capture/paste';
  static const captureQueue = '/capture/queue';
  static String captureReview(String draftId) => '/capture/review/$draftId';

  static const newPaymentPath = '/payments/new';
  static String newPayment({required String orderId, String? draftImage}) =>
      Uri(
        path: newPaymentPath,
        queryParameters: {
          'orderId': orderId,
          'draftImage': ?draftImage,
        },
      ).toString();

  /// A shared payment screenshot not yet tied to an order (CAP-01 → PAY).
  static String newPaymentFromImage(String draftImage) => Uri(
    path: newPaymentPath,
    queryParameters: {'draftImage': draftImage},
  ).toString();
  static String payment(String id) => '/payments/$id';

  static const customers = '/customers';
  static String customer(String id) => '$customers/$id';
  static String editCustomer(String id) => '$customers/$id/edit';

  static const more = '/more';
  static const catalog = '/catalog';
  static String product(String productId) => '$catalog/$productId';
  static String recipe(String productId) => '$catalog/$productId/recipe';
  static const shoppingList = '/shopping';
  static const menuCard = '/menu-card';
  static const winBack = '/win-back';

  /// Id segment meaning "create a new one" (`/catalog/new`,
  /// `/customers/new/edit`).
  static const newId = 'new';
  static const String newProductId = newId;
  static const insights = '/insights';
  static const expenses = '/expenses';
  static const requests = '/requests';
  static const tutorial = '/tutorial';
  static const templates = '/templates';
  static String template(String id) => '$templates/$id';
  static String templateNew(String language) =>
      '$templates/$newId?lang=$language';

  static const settings = '/settings';
  static const settingsBusiness = '$settings/business';
  static const settingsAppearance = '$settings/appearance';
  static const settingsLanguage = '$settings/language';
  static const settingsReminders = '$settings/reminders';
  static const settingsWhatsapp = '$settings/whatsapp';
  static const settingsPrivacy = '$settings/privacy';
  static const settingsSecurity = '$settings/security';
  static const settingsSync = '$settings/sync';
  static const settingsExport = '$settings/export';
  static const settingsAccount = '$settings/account';
  static const settingsOrderPage = '$settings/order-page';
  static const settingsAccountDelete = '$settingsAccount/delete';
}
