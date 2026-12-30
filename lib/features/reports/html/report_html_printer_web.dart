import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Opens the browser's native print preview for a complete HTML document.
///
/// This implementation is compiled only for Flutter Web through the conditional
/// import in `report_html_printer.dart`.
///
/// A same-origin iframe is used so the browser's native print preview opens
/// without leaving a visible report tab behind.
Future<bool> printHtml({
  required String title,
  required String html,
}) async {
  final printFrame = web.HTMLIFrameElement()
    ..setAttribute('title', '$title print preview')
    ..style.setProperty('position', 'fixed')
    ..style.setProperty('left', '-10000px')
    ..style.setProperty('top', '0')
    ..style.setProperty('width', '100vw')
    ..style.setProperty('height', '100vh')
    ..style.setProperty('border', '0')
    ..style.setProperty('opacity', '0')
    ..style.setProperty('pointer-events', 'none');

  try {
    final body = web.document.body;
    if (body == null) {
      return false;
    }
    body.append(printFrame);
    final printWindow = printFrame.contentWindow;
    if (printWindow == null) {
      printFrame.remove();
      return false;
    }

    final document = printWindow.document;
    document.open();
    document.write(html.toJS);
    document.close();
    document.title = title;
    printWindow.addEventListener(
      'afterprint',
      ((web.Event _) => printFrame.remove()).toJS,
    );

    // Allow CSS, inline SVG charts, fonts, and A4 page layout to settle.
    await Future<void>.delayed(const Duration(milliseconds: 700));

    if (printWindow.closed) {
      printFrame.remove();
      return false;
    }

    printWindow.print();
    return true;
  } catch (_) {
    printFrame.remove();
    return false;
  }
}
