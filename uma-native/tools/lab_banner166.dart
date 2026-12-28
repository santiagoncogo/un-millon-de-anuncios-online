// Dedicated entry point of the separate lab application. This file is never
// imported by lib/main.dart. Use a fixed public response to isolate UI from network.
import 'package:flutter/material.dart';
import 'package:uma_native/main.dart' show UmaApp;
import 'package:uma_native/model.dart';

class _Demo extends PublicApi {
  @override
  Future<Obj> get(String path, {Map<String, String>? query}) async {
    if (path == publicRevisionPath) {
      return {'success': true, 'data': {
        for (final k in ['listings','campaigns','categories','transport','home'])
          k: List.filled(32,'a').join()
      }};
    }
    if (path == hybridPath) {
      return {'success': true, 'schema': 1, 'data': {
        'services': hybridServices, 'pages': [], 'recent': 20,
        'featured': 8, 'viewed': 8,
        'notice': 'UMA 2.0.21 ya está en la prueba cerrada de Google Play. Si eres tester, abre la tienda con tu cuenta de prueba y pulsa «Actualizar» si aparece.'
      }};
    }
    if (path.endsWith('/campaigns')) return {'square': [], 'wide': []};
    if (path.endsWith('/public-metrics')) return {'values': {}};
    if (path.endsWith('/publication/categories')) return {'items':[{'id':4,'name':'Servicios'}]};
    return {'data': {'items': [], 'pagination': {'page':1, 'total':0, 'has_next':false}}};
  }
}

void main() => runApp(UmaApp(store: UmaStore(api: _Demo())));
