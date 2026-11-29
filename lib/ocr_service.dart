import 'ocr_document.dart';
import 'ocr_service_stub.dart'
    if (dart.library.io) 'ocr_service_mobile.dart'
    as implementation;

export 'ocr_document.dart';

Future<OcrDocument> readPaperImage(String path) =>
    implementation.readPaperImage(path);
