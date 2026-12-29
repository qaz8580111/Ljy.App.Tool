export 'embedded_page_view_stub.dart'
    if (dart.library.io) 'embedded_page_view_native.dart'
    if (dart.library.js_interop) 'embedded_page_view_web.dart';
