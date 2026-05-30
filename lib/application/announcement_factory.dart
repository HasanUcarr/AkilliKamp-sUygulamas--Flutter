import '../domain/models/announcement_model.dart';

// FACTORY SINIFI: Duyuru nesne üretimini tek merkezden yöneten fabrika
// Amaç: Nesne oluşturma sorumluluğunu UI katmanından alıp Application katmanına taşımak.
// Presentation katmanı yalnızca "ne tür duyuru istediğini" söyler;
// hangi sınıfın örnekleneceğine bu Factory karar verir.
class AnnouncementFactory {
  /// [type] parametresine göre uygun duyuru nesnesini üretip döner.
  /// Desteklenen tipler: 'exam', 'food', 'seminar', 'library', 'event'
  static Announcement create({
    required String type,
    required String title,
    required String content,
  }) {
    switch (type.toLowerCase()) {
      case 'exam':
        return ExamAnnouncement(title: title, content: content);
      case 'food':
        return FoodMenuAnnouncement(title: title, content: content);
      case 'seminar':
      case 'event':
        return EventAnnouncement(title: title, content: content);
      case 'library':
        return LibraryAnnouncement(title: title, content: content);
      default:
        throw ArgumentError(
          "Bilinmeyen duyuru tipi: '$type'. "
          "Geçerli tipler: exam, food, seminar, event, library",
        );
    }
  }
}
