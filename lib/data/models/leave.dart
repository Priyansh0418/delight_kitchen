class Leave {
  final String id;
  final String userId;
  final DateTime date;
  final String? session; // 'morning', 'evening', 'full'
  final String status; // 'pending', 'approved', 'rejected'
  final String? reason;
  final DateTime createdAt;

  Leave({
    required this.id,
    required this.userId,
    required this.date,
    this.session,
    this.status = 'approved',
    this.reason,
    required this.createdAt,
  });

  factory Leave.fromJson(Map<String, dynamic> json) {
    return Leave(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      date: DateTime.parse(json['date'] as String),
      session: json['session'] as String? ?? 'full',
      status: json['status'] as String? ?? 'approved',
      reason: json['reason'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'date': date.toIso8601String().split('T')[0],
      'session': session,
      'status': status,
      'reason': reason,
    };
  }
}
