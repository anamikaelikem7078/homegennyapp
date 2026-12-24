import 'dart:async';

import 'legal_models.dart';

/// Fires when any write is refused with 403 `CONSENT_REQUIRED` (the gate
/// the Admin turns on), carrying the server's `consent_required` list. A
/// plain singleton like `ProfileGateBus`: the Dio interceptor reporting it
/// sits underneath the providers that react to it.
class ConsentGateBus {
  ConsentGateBus._();
  static final ConsentGateBus instance = ConsentGateBus._();

  final _controller = StreamController<List<ConsentItem>>.broadcast();

  Stream<List<ConsentItem>> get onConsentRequired => _controller.stream;

  void notifyConsentRequired(List<ConsentItem> items) => _controller.add(items);
}
