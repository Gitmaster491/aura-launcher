class AuraAction {
  final String emotion;
  final String replyText;
  final String actionType;
  final Map<String, dynamic> payload;

  AuraAction({
    required this.emotion,
    required this.replyText,
    required this.actionType,
    this.payload = const {},
  });

  factory AuraAction.fromJson(Map<String, dynamic> json) {
    return AuraAction(
      emotion: (json['emotion'] ?? 'calm').toString(),
      replyText: (json['reply_text'] ?? '').toString(),
      actionType: (json['action'] ?? 'none').toString(),
      payload: (json['payload'] is Map<String, dynamic>)
          ? json['payload'] as Map<String, dynamic>
          : <String, dynamic>{},
    );
  }
}
