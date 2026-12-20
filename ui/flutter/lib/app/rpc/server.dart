import 'dart:convert';
import 'dart:io';

import 'package:dart_ipc/dart_ipc.dart';

import '../../util/util.dart';
import 'rpc_token.dart';

class RpcContext {
  final HttpRequest request;
  final HttpResponse response;
  String? _bodyCache;

  RpcContext(this.request, this.response);

  Future<Map<String, dynamic>> readJSON() async {
    final body = await readText();
    return body.isEmpty ? {} : jsonDecode(body) as Map<String, dynamic>;
  }

  Future<String> readText() async {
    return _bodyCache ??= await utf8.decoder.bind(request).join();
  }

  Future<void> writeJSON(Map<String, dynamic> data) async {
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(data));
  }

  Future<void> writeError(String message, [int statusCode = 500]) async {
    response.statusCode = statusCode;
    await writeJSON({'error': message});
  }
}

typedef RouteHandler = Future<void> Function(RpcContext ctx);

class RouteRegistry {
  final Map<String, RouteHandler> _routes = {};

  void register(String path, RouteHandler handler) {
    _routes[path] = handler;
  }

  RouteHandler? getHandler(String path) {
    return _routes[path];
  }
}

class RpcBinding {
  final String network;
  final String address;

  const RpcBinding({required this.network, required this.address});
}

class RpcServerHandle {
  final RpcBinding binding;
  final HttpServer server;
  final Future<void> Function()? _cleanup;

  RpcServerHandle({required this.binding, required this.server, Future<void> Function()? cleanup}) : _cleanup = cleanup;

  Future<void> close({bool force = true}) async {
    await server.close(force: force);
    final cleanup = _cleanup;
    if (cleanup != null) {
      await cleanup();
    }
  }
}

Future<RpcBinding> defaultHostRpcBinding() async {
  if (Util.isWindows()) {
    return const RpcBinding(network: 'pipe', address: r'\\.\pipe\tidespeed_host');
  }
  return RpcBinding(network: 'unix', address: await Util.homePathJoin('tidespeed_host.sock'));
}

Future<RpcBinding> defaultWebViewRpcBinding() async {
  if (Util.supportUnixSocket()) {
    return RpcBinding(network: 'unix', address: await Util.homePathJoin('tidespeed_webview.sock'));
  }
  return const RpcBinding(network: 'tcp', address: '127.0.0.1:0');
}

/// Starts the local RPC HTTP server. Every request must present [authToken]
/// (see [_isAuthorized]): the pipe/socket names are fixed and reachable by
/// other local processes, so the transport alone is not authentication.
Future<RpcServerHandle> startRpcServer({
  RpcBinding? binding,
  Map<String, RouteHandler>? routes,
  required String authToken,
}) async {
  if (authToken.isEmpty) {
    throw ArgumentError('rpc auth token must not be empty');
  }
  final rpcBinding = binding ?? await defaultHostRpcBinding();
  Future<void> Function()? cleanup;
  late final HttpServer httpServer;

  switch (rpcBinding.network) {
    case 'pipe':
      final serverSocket = await bind(rpcBinding.address);
      httpServer = HttpServer.listenOn(serverSocket);
      break;
    case 'unix':
      final socketFile = File(rpcBinding.address);
      if (await socketFile.exists()) {
        try {
          await socketFile.delete();
        } catch (_) {}
      }
      final serverSocket = await bind(rpcBinding.address);
      // Owner-only socket: other local users must not even connect. Best
      // effort (e.g. Android may lack a chmod binary); the token check below
      // is the actual authentication.
      try {
        await Process.run('chmod', ['600', rpcBinding.address]);
      } catch (_) {}
      httpServer = HttpServer.listenOn(serverSocket);
      cleanup = () async {
        if (await socketFile.exists()) {
          try {
            await socketFile.delete();
          } catch (_) {}
        }
      };
      break;
    case 'tcp':
      final separator = rpcBinding.address.lastIndexOf(':');
      if (separator <= 0 || separator == rpcBinding.address.length - 1) {
        throw ArgumentError('invalid tcp rpc address: ${rpcBinding.address}');
      }
      final host = rpcBinding.address.substring(0, separator);
      final port = int.parse(rpcBinding.address.substring(separator + 1));
      httpServer = await HttpServer.bind(host, port);
      break;
    default:
      throw ArgumentError('unsupported rpc network: ${rpcBinding.network}');
  }

  final registry = RouteRegistry();
  routes?.forEach(registry.register);

  httpServer.forEach((request) async {
    final ctx = RpcContext(request, request.response);
    try {
      if (!_isAuthorized(request, authToken)) {
        await ctx.writeError('unauthorized', 401);
        return;
      }
      final handler = registry.getHandler(request.uri.path);
      if (handler != null) {
        await handler(ctx);
      } else {
        await ctx.writeError('Route not found: ${request.uri.path}', 404);
      }
    } catch (e) {
      await ctx.writeError('Internal server error: $e', 500);
    } finally {
      await request.response.close();
    }
  });

  var resolvedBinding = rpcBinding;
  if (rpcBinding.network == 'tcp') {
    resolvedBinding = RpcBinding(
      network: rpcBinding.network,
      address: '${httpServer.address.address}:${httpServer.port}',
    );
  }

  return RpcServerHandle(binding: resolvedBinding, server: httpServer, cleanup: cleanup);
}

/// Accepts the token as `X-Tidespeed-Host-Token` (native host) or
/// `Authorization: Bearer` (Go WebView RPC client).
bool _isAuthorized(HttpRequest request, String authToken) {
  final headerToken = request.headers.value(hostRpcTokenHeader);
  if (headerToken != null && _constantTimeEquals(headerToken.trim(), authToken)) {
    return true;
  }
  final authorization = request.headers.value(HttpHeaders.authorizationHeader);
  if (authorization != null) {
    final parts = authorization.trim().split(RegExp(r'\s+'));
    if (parts.length == 2 && parts[0].toLowerCase() == 'bearer' && _constantTimeEquals(parts[1], authToken)) {
      return true;
    }
  }
  return false;
}

bool _constantTimeEquals(String actual, String expected) {
  var diff = actual.length ^ expected.length;
  final length = actual.length > expected.length ? actual.length : expected.length;
  for (var i = 0; i < length; i++) {
    final a = i < actual.length ? actual.codeUnitAt(i) : 0;
    final b = i < expected.length ? expected.codeUnitAt(i) : 0;
    diff |= a ^ b;
  }
  return diff == 0;
}
