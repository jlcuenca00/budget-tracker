import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../ledger/data/database.dart';
import '../ledger/data/preferences_repository.dart';

class LivePcServer {
  LivePcServer(this._server, this.url);
  final HttpServer _server;
  final Uri url;

  static Future<List<InternetAddress>> addresses() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    return [
      for (final interface in interfaces)
        for (final address in interface.addresses)
          if (_privateAddress(address)) address,
    ];
  }

  static bool _privateAddress(InternetAddress address) {
    final bytes = address.rawAddress;
    return bytes.length == 4 &&
        (bytes[0] == 10 ||
            (bytes[0] == 192 && bytes[1] == 168) ||
            (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31));
  }

  static Future<LivePcServer> start(
    InternetAddress address,
    Uint8List pem,
    AppDatabase db,
  ) async {
    if (!_privateAddress(address))
      throw ArgumentError('Select a private address.');
    final tls = SecurityContext()
      ..useCertificateChainBytes(pem)
      ..usePrivateKeyBytes(pem);
    final assets = {
      '/': (
        'text/html; charset=utf-8',
        await rootBundle.loadString('pc/index.html'),
      ),
      '/style.css': (
        'text/css; charset=utf-8',
        await rootBundle.loadString('pc/style.css'),
      ),
      '/dashboard.js': (
        'application/javascript; charset=utf-8',
        await rootBundle.loadString('pc/dashboard.js'),
      ),
    };
    final random = Random.secure();
    final token = base64UrlEncode(
      List.generate(32, (_) => random.nextInt(256)),
    );
    final server = await HttpServer.bindSecure(address, 0, tls);
    server.idleTimeout = const Duration(seconds: 10);
    final url = Uri(
      scheme: 'https',
      host: address.address,
      port: server.port,
      fragment: token,
    );
    var reading = false;
    server.listen((request) async {
      final response = request.response;
      response.headers
        ..set('Cache-Control', 'no-store')
        ..set('Referrer-Policy', 'no-referrer')
        ..set('X-Content-Type-Options', 'nosniff')
        ..set(
          'Content-Security-Policy',
          "default-src 'self'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'",
        );
      try {
        if (request.headers.value(HttpHeaders.hostHeader) !=
            '${address.address}:${server.port}') {
          response.statusCode = HttpStatus.badRequest;
        } else if (request.method != 'GET') {
          response.statusCode = HttpStatus.methodNotAllowed;
        } else if (assets[request.uri.path] case final asset?) {
          response.headers.set(HttpHeaders.contentTypeHeader, asset.$1);
          response.write(asset.$2);
        } else if (request.uri.path != '/live') {
          response.statusCode = HttpStatus.notFound;
        } else if (request.headers.value(HttpHeaders.authorizationHeader) !=
            'Bearer $token') {
          response.statusCode = HttpStatus.unauthorized;
        } else if (reading) {
          response.statusCode = HttpStatus.serviceUnavailable;
        } else {
          reading = true;
          try {
            final data = await db.transaction(() async {
              final wallets = await db.select(db.wallets).get();
              final entries = await db.select(db.entries).get();
              final preferences = await PreferencesRepository(db).watch().first;
              return {
                'format': 'money-tracker-backup',
                'version': 1,
                'schema': 3,
                'tables': {
                  'wallets': wallets.map((w) => w.toJson()).toList(),
                  'entries': entries
                      .where((e) => e.deletedAt == null)
                      .map((e) => e.toJson())
                      .toList(),
                  'app_settings': [
                    {'key': 'currency', 'value': preferences.currency},
                  ],
                },
              };
            });
            response.headers.contentType = ContentType.json;
            response.write(jsonEncode(data));
          } finally {
            reading = false;
          }
        }
      } catch (_) {
        response.statusCode = HttpStatus.internalServerError;
      } finally {
        try {
          await response.close();
        } catch (_) {
          // The browser may already have disconnected.
        }
      }
    });
    return LivePcServer(server, url);
  }

  Future<void> close() async {
    await _server.close(force: true);
  }
}
