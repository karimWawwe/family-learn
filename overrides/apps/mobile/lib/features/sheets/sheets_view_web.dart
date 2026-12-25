import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

// Shows web/sheets/index.html (the practice sheets page) inside the app.

@JS('document')
external _Doc get _document;

extension type _Doc._(JSObject _) implements JSObject {
  external _Frame createElement(String tag);
}

extension type _Frame._(JSObject _) implements JSObject {
  external set src(String v);
  external set title(String v);
  external _Style get style;
}

extension type _Style._(JSObject _) implements JSObject {
  external set width(String v);
  external set height(String v);
  external set border(String v);
}

final Set<String> _registered = <String>{};

Widget buildSheetsView(String src) {
  final viewType = 'fl-sheets-$src';
  if (_registered.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final f = _document.createElement('iframe');
      f.src = src;
      f.title = 'شيتات التمارين';
      f.style.width = '100%';
      f.style.height = '100%';
      f.style.border = '0';
      return f;
    });
  }
  return HtmlElementView(viewType: viewType);
}
