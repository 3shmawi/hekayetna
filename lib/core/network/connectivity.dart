import 'package:connectivity_plus/connectivity_plus.dart';

/// What kind of connection the phone has.
enum ConnectionKind { none, mobile, wifi }

/// Online/offline state of the device (true = has a network connection).
/// Having a connection doesn't guarantee the internet works — requests still
/// go through `guard` and can fail with a `NetworkFailure`.
abstract final class ConnectivityStatus {
  static Future<ConnectionKind> currentKind() async =>
      kindOf(await Connectivity().checkConnectivity());

  static Stream<ConnectionKind> get kindChanges async* {
    final connectivity = Connectivity();
    yield kindOf(await connectivity.checkConnectivity());
    yield* connectivity.onConnectivityChanged.map(kindOf).distinct();
  }

  /// Anything that isn't Wi-Fi or a cable counts as mobile data: a download
  /// the member restricted to Wi-Fi must not guess.
  static ConnectionKind kindOf(List<ConnectivityResult> results) {
    if (results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet)) {
      return ConnectionKind.wifi;
    }
    return _isOnline(results) ? ConnectionKind.mobile : ConnectionKind.none;
  }

  static Stream<bool> get onlineChanges async* {
    final connectivity = Connectivity();
    yield _isOnline(await connectivity.checkConnectivity());
    yield* connectivity.onConnectivityChanged.map(_isOnline).distinct();
  }

  static bool _isOnline(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);
}
