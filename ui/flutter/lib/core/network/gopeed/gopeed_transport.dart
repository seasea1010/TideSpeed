import 'entry/gopeed_transport_stub.dart' if (dart.library.io) 'entry/gopeed_transport_native.dart';

class GopeedTransportConfig {
  const GopeedTransportConfig({required this.network, required this.address, required this.apiToken});

  final String network;
  final String address;
  final String apiToken;
}

abstract interface class GopeedTransport {
  Future<dynamic> request(String path, {String method = 'GET', dynamic data, Map<String, dynamic>? queryParameters});

  String join(String path);
}

GopeedTransport createGopeedTransport(GopeedTransportConfig config) => createTransport(config);
