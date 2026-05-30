import '../domain/models/announcement_model.dart';
import '../domain/repositories/observer_interfaces.dart';
import 'notification_factory.dart';

class StudentObserver implements AppObserver {
  @override
  final String id;
  @override
  final String name;
  @override
  List<String> preferredChannels; // final kaldırıldı

  StudentObserver({
    required this.id,
    required this.name,
    required this.preferredChannels,
  });

  @override
  String get userType => "Öğrenci";

  @override
  void update(Announcement announcement) {
    for (var channel in preferredChannels) {
      final notification = NotificationFactory.createNotification(
        channel,
      );
      notification.send(this, announcement); // name yerine this geçildi
    }
  }
}

class TeacherObserver implements AppObserver {
  @override
  final String id;
  @override
  final String name;
  @override
  List<String> preferredChannels; // final kaldırıldı

  TeacherObserver({
    required this.id,
    required this.name,
    required this.preferredChannels,
  });

  @override
  String get userType => "Öğretmen";

  @override
  void update(Announcement announcement) {
    for (var channel in preferredChannels) {
      final notification = NotificationFactory.createNotification(
        channel,
      );
      notification.send(this, announcement); // name yerine this geçildi
    }
  }
}
