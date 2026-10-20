import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Paints [widget] off screen at [width] logical pixels (height fits the
/// content, up to [maxHeight]) and returns PNG bytes. Used for shareable
/// pictures such as the kitchen-ticket prep list (PRP-03). [widget] must
/// bring its own Directionality, Theme and MediaQuery if it needs them.
Future<Uint8List> renderToPng(
  Widget widget, {
  required double width,
  double maxHeight = 6000,
  double pixelRatio = 2,
}) async {
  final boundary = RenderRepaintBoundary();
  final view = ui.PlatformDispatcher.instance.implicitView!;
  final renderView = RenderView(
    view: view,
    child: RenderPositionedBox(
      alignment: AlignmentDirectional.topStart.resolve(TextDirection.ltr),
      child: boundary,
    ),
    configuration: ViewConfiguration(
      logicalConstraints: BoxConstraints(maxWidth: width, maxHeight: maxHeight),
      devicePixelRatio: pixelRatio,
    ),
  );
  final pipeline = PipelineOwner()..rootNode = renderView;
  renderView.prepareInitialFrame();
  final build = BuildOwner(focusManager: FocusManager());
  final root = RenderObjectToWidgetAdapter<RenderBox>(
    container: boundary,
    child: SizedBox(width: width, child: widget),
  ).attachToRenderTree(build);
  build
    ..buildScope(root)
    ..finalizeTree();
  pipeline
    ..flushLayout()
    ..flushCompositingBits()
    ..flushPaint();
  final image = await boundary.toImage(pixelRatio: pixelRatio);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
