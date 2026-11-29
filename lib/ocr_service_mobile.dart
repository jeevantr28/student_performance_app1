import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'ocr_document.dart';

Future<OcrDocument> readPaperImage(String path) async {
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final recognized = await recognizer.processImage(
      InputImage.fromFilePath(path),
    );
    return OcrDocument(
      text: recognized.text,
      tokens: [
        for (final block in recognized.blocks)
          for (final line in block.lines)
            for (final element in line.elements)
              OcrToken(
                text: element.text,
                left: element.boundingBox.left,
                top: element.boundingBox.top,
                right: element.boundingBox.right,
                bottom: element.boundingBox.bottom,
              ),
      ],
    );
  } finally {
    await recognizer.close();
  }
}
