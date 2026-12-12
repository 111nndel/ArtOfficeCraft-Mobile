import 'dart:io';

import '../native/pdf_page_renderer.dart';
import '../native/native_pdf_page_renderer.dart';
import 'bundled_pdf_image_ocr.dart';
import 'application_storage.dart';
import 'desktop_bundle.dart';

PdfPageRenderer createPdfPageRenderer({
  ApplicationStorage storage = const AndroidApplicationStorage(),
}) => NativePdfPageRenderer(
  recognizeImage: Platform.isAndroid || isDesktopBundle
      ? bundledPdfImageOcr(storage).recognize
      : null,
);
