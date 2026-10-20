import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Reads the text in a payment screenshot, on the device (ARCH §7): the
/// recognised lines, or empty. The image never leaves the phone for this.
typedef PaymentTextReader = Future<String> Function(String imagePath);

/// ML Kit's Latin-script model (receipts are in English).
Future<String> readWithMlKit(String imagePath) async {
  final recognizer = TextRecognizer();
  try {
    final result = await recognizer.processImage(
      InputImage.fromFilePath(imagePath),
    );
    return [
      for (final block in result.blocks)
        for (final line in block.lines) line.text,
    ].join('\n');
  } finally {
    await recognizer.close();
  }
}

final paymentTextReaderProvider = Provider<PaymentTextReader>(
  (ref) => readWithMlKit,
);
