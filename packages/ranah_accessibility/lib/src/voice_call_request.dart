import 'contact_repository.dart';

class VoiceCallRequest {
  VoiceCallRequest({
    required this.contact,
    required this.number,
    required this.expiresAt,
  });
  final RanahContact contact;
  final String number;
  final DateTime expiresAt;
  bool _consumed = false;

  bool validAt(DateTime time, Iterable<RanahContact> contacts) =>
      !_consumed &&
      time.isBefore(expiresAt) &&
      contacts.any(
        (c) =>
            c.id == contact.id &&
            c.name == contact.name &&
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
