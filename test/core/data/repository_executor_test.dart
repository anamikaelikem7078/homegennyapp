import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/core/data/repository_executor.dart';
import 'package:homegennyapp/core/exceptions/failures.dart';
import 'package:homegennyapp/core/network/network_info.dart';
import 'package:homegennyapp/core/utils/result.dart';

class _Net extends NetworkInfo {
  _Net(this.online);
  final bool online;
  @override
  Future<bool> get isConnected async => online;
}

RepositoryExecutor _real(bool online) =>
    RepositoryExecutor(networkInfo: _Net(online), useDummyApi: false, enableOfflineCache: true);

Failure? _failure<T>(Result<T> r) => r.fold(onSuccess: (_) => null, onError: (f) => f);

// QA R4 / WP1.2: the real build never shows demo data or a fake "done".
void main() {
  test('fetch with only demo data fails instead of showing it', () async {
    final r = await _real(true).fetch<int>(dummy: () async => 42);
    expect(_failure(r), isA<ServerFailure>());
    expect(_failure(r)!.message, RepositoryExecutor.notAvailable);
  });

  test('fetch offline with no saved copy gives the offline error, not demo data', () async {
    final r = await _real(false).fetch<int>(
      remote: () async => 1,
      local: () async => null,
      dummy: () async => 42,
    );
    expect(_failure(r), isA<NetworkFailure>());
  });

  test('fetch offline uses the saved copy', () async {
    final r = await _real(false).fetch<int>(remote: () async => 1, local: () async => 7);
    expect(r.fold(onSuccess: (v) => v, onError: (_) => -1), 7);
  });

  test('mutation with no server call never reports success', () async {
    var ran = false;
    final r = await _real(true).mutateVoid(dummy: () async => ran = true);
    expect(_failure(r), isA<ServerFailure>());
    expect(ran, isFalse);
  });

  test('mutation with a server call reaches the server', () async {
    var sent = false;
    final r = await _real(true).mutateVoid(remote: () async => sent = true);
    expect(_failure(r), isNull);
    expect(sent, isTrue);
  });

  test('demo build still uses demo data', () async {
    final ex = RepositoryExecutor(networkInfo: _Net(true), useDummyApi: true);
    final r = await ex.fetch<int>(dummy: () async => 42);
    expect(r.fold(onSuccess: (v) => v, onError: (_) => -1), 42);
  });
}
