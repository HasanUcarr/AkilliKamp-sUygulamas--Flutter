import '../domain/models/announcement_model.dart';
import '../domain/repositories/observer_interfaces.dart';

class NotificationCenter implements AnnouncementSubject {
  NotificationCenter._privateConstructor();
  static final NotificationCenter _instance =
      NotificationCenter._privateConstructor();
  static NotificationCenter get instance => _instance;

  final List<AppObserver> _observers = [];

  List<AppObserver> get observers => _observers;

  // Ekrana ve terminale akacak olan ortak log hafızası
  final List<String> systemLogs = [];

  @override
  void registerObserver(AppObserver observer) {
    if (!_observers.contains(observer)) {
      _observers.add(observer);
      systemLogs.add(
        "⚙️ [SİSTEM] ${observer.userType} (${observer.name}) başarıyla merkeze bağlandı.",
      );
    }
  }

  @override
  void removeObserver(AppObserver observer) {
    _observers.remove(observer);
    systemLogs.add("⚙️ [SİSTEM] ${observer.name} sistemden ayrıldı.");
  }

  @override
  void notifyObservers(Announcement announcement) {
    systemLogs.add("");
    systemLogs.add("============================================================");
    systemLogs.add("📢 [YENİ DUYURU YAYINLANDI]");
    systemLogs.add("🏷️ Kategori : ${announcement.category}");
    systemLogs.add("📌 Başlık   : ${announcement.title}");
    systemLogs.add("📝 İçerik   : ${announcement.content}");
    systemLogs.add("────────────────────────────────────────────────────────────");
    systemLogs.add("👥 BİLDİRİM DAĞITIM SÜRECİ:");
    systemLogs.add("");

    for (var observer in _observers) {
      systemLogs.add("👤 Alıcı: ${observer.name} (${observer.userType})");
      systemLogs.add("   └─ Kanallar: ${observer.preferredChannels.isEmpty ? 'YOK (Bildirim Gönderilmedi)' : observer.preferredChannels.join(', ').toUpperCase()}");
      
      // Gözlemciyi güncelliyoruz (bu süreçte tercih ettiği kanallardan bildirim logları eklenecek)
      observer.update(announcement);
      systemLogs.add(""); // Her alıcı arasına boş satır
    }
    systemLogs.add("============================================================");
    systemLogs.add("");
  }
}
