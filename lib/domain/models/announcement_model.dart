// Tüm duyuru tiplerinin türeyeceği üst sınıf
abstract class Announcement {
  final String title;
  final String content;
  final DateTime createdAt;

  Announcement({required this.title, required this.content})
    : createdAt = DateTime.now();

  String get category;
}

// 1. Duyuru Tipi: Sınav Duyurusu
class ExamAnnouncement extends Announcement {
  ExamAnnouncement({required super.title, required super.content});

  @override
  String get category => "Sınav Tarihi Değişikliği";
}

// 2. Duyuru Tipi: Yemekhane Duyurusu
class FoodMenuAnnouncement extends Announcement {
  FoodMenuAnnouncement({required super.title, required super.content});

  @override
  String get category => "Yemekhane Menüsü";
}

// 3. Duyuru Tipi: Etkinlik Duyurusu
class EventAnnouncement extends Announcement {
  EventAnnouncement({required super.title, required super.content});

  @override
  String get category => "Etkinlik Duyurusu";
}

// 4. Duyuru Tipi: Kütüphane Duyurusu
class LibraryAnnouncement extends Announcement {
  LibraryAnnouncement({required super.title, required super.content});

  @override
  String get category => "Kütüphane Çalışma Saatleri";
}
