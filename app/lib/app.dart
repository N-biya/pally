import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/router/app_router.dart';

/// Root widget. Theme tokens land in DS-01 and locales in DS-05.
class ParchiApp extends ConsumerWidget {
  const ParchiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Parchi',
      routerConfig: ref.watch(routerProvider),
    );
  }
}
