import 'contact_repository.dart';

class VoiceCallRequest {
  VoiceCallRequest({
    required this.contact,
    required this.number,
    required this.expiresAt,
    this.direct = false,
  });
  final RanahContact contact;
  final String number;
  final DateTime expiresAt;
  final bool direct;
  static int _nextId = 0;
  final String requestId =
      '${DateTime.now().microsecondsSinceEpoch}-${_nextId++}';
  bool _consumed = false;

  bool validAt(DateTime time, Iterable<RanahContact> contacts) =>
      !_consumed &&
      time.isBefore(expiresAt) &&
      contacts.any(
        (c) =>
            c.id == contact.id &&
            c.name == contact.name &&
            c.category == contact.category &&
            c.builtIn == contact.builtIn &&
            c.numbers.contains(number) &&
            (c.verified || !c.builtIn),
      );

  bool consume(DateTime time, Iterable<RanahContact> contacts) {
    if (!validAt(time, contacts)) return false;
    _consumed = true;
    return true;
  }

  void cancel() => _consumed = true;
}
