import 'package:flutter/widgets.dart';

/// Forces left-to-right layout for a number, phone, money or time widget
/// inside RTL screens (FE §6). For inline text use `ltrIsolate()`.
class Ltr extends StatelessWidget {
  const Ltr({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Directionality(textDirection: TextDirection.ltr, child: child);
}
