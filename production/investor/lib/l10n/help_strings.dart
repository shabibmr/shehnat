/// Short plain-word explanations. Draft wording: each one needs owner or
/// compliance approval before release (see docs/redesign/HELP_TEXT_REGISTER.md).
mixin HelpStrings {
  String get helpAvailableTitle => 'What is my available balance?';
  String get helpAvailableBody =>
      'Money in your wallet that is not on hold. Money on hold is kept separately and is not included.';
  String get helpParticipationTitle => 'What does taking part mean?';
  String get helpParticipationBody =>
      'You put money into one shipment. It is recorded against the terms you accept for that shipment.';
  String get helpShipmentTitle => 'What is a shipment?';
  String get helpShipmentBody =>
      'One trade: goods are bought, moved and sold. Only recorded stages are shown. This is not a live location.';
  String get helpRealisedTitle => 'What is a realised return?';
  String get helpRealisedBody =>
      'Profit or loss recorded after settlement. Figures shown before then are expectations, not guarantees.';
}
