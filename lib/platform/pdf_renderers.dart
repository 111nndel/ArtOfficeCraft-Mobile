import 'dart:io';

import '../native/pdf_page_renderer.dart';
import '../native/native_pdf_page_renderer.dart';
import '../capture/document_scan.dart';
import 'application_storage.dart';

PdfPageRenderer createPdfPageRenderer({
  ApplicationStorage storage = const AndroidApplicationStorage(),
}) => NativePdfPageRenderer(
  recognizeImage: Platform.isAndroid
      ? DocumentScanner(storage).recognizePdf
      : null,
);
