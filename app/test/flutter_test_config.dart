import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz_data;

/// Runs before every test file: loads the timezone database and intl date
/// symbols that `bootstrap()` / Material localizations load in the app.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  tz_data.initializeTimeZones();
  await initializeDateFormatting();
  await testMain();
}
