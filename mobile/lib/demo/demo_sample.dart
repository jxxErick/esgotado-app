/// What the camera of the demo can be pointed at. Nobody points a phone at
/// itself, and so each one is a button.
enum DemoSample(final String label) {
  whole('Inteira'),
  half('Meia'),
  ofAnotherEvent('De outro evento'),
  fake('Falso'),

  /// The ticket goes in, and the answer gets lost on the way back.
  unheard('Sem resposta');

  static DemoSample? withCode(String code) =>
      values.where((it) => it.code == code).firstOrNull;

  /// What its QR says. Which ticket it is depends on the event where it is
  /// read: there is one of each for all of them.
  String get code => 'demo.$name';
}
