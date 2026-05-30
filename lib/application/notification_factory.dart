import 'package:flutter/foundation.dart';
import '../domain/models/announcement_model.dart';
import '../domain/repositories/observer_interfaces.dart';
import 'notification_center.dart';

// Tüm bildirim kanallarının uyması gereken taban sınıf (Arayüz)
abstract class AppNotification {
  void send(AppObserver observer, Announcement announcement);
}

// 1. Somut Bildirim Kanalı: E-posta
class EmailNotification implements AppNotification {
  @override
  void send(AppObserver observer, Announcement announcement) {
    final salutation = observer.userType == "Öğretmen" ? "Sayın Hocam" : "Sayın Öğrenci";
    final logMessage = "📧 [E-POSTA GÖNDERİLDİ] -> Alıcı: $salutation ${observer.name} | Kategori: ${announcement.category} | Başlık: ${announcement.title}";
    // Ödev isterlerine uygun olarak konsola çıktı veriyoruz
    debugPrint(logMessage);
    // UI'daki canlı konsola da ekliyoruz (ağaç yapısı için girintili)
    NotificationCenter.instance.systemLogs.add("      ➤ $logMessage");
  }
}

// 2. Somut Bildirim Kanalı: SMS
class SMSNotification implements AppNotification {
  @override
  void send(AppObserver observer, Announcement announcement) {
    final salutation = observer.userType == "Öğretmen" ? "Sayın Hocam" : "Sayın Öğrenci";
    final logMessage = "💬 [SMS GÖNDERİLDİ] -> Alıcı: $salutation ${observer.name} | İçerik: [${announcement.category}] ${announcement.title} yayındadır.";
    debugPrint(logMessage);
    // UI'daki canlı konsola da ekliyoruz (ağaç yapısı için girintili)
    NotificationCenter.instance.systemLogs.add("      ➤ $logMessage");
  }
}

// 3. Somut Bildirim Kanalı: Push (Mobil) Bildirim
class PushNotification implements AppNotification {
  @override
  void send(AppObserver observer, Announcement announcement) {
    final salutation = observer.userType == "Öğretmen" ? "Sayın Hocam" : "Sayın Öğrenci";
    final logMessage = "📱 [MOBİL BİLDİRİM] -> $salutation ${observer.name}, yeni duyuru: ${announcement.title}";
    debugPrint(logMessage);
    // UI'daki canlı konsola da ekliyoruz (ağaç yapısı için girintili)
    NotificationCenter.instance.systemLogs.add("      ➤ $logMessage");
  }
}

// FACTORY SINIFI: Nesne üretimini tek bir merkezden yöneten fabrika
class NotificationFactory {
  // Verilen tipe göre ilgili bildirim nesnesini üretip döner
  static AppNotification createNotification(String type) {
    switch (type.toLowerCase()) {
      case 'email':
        return EmailNotification();
      case 'sms':
        return SMSNotification();
      case 'push':
        return PushNotification();
      default:
        throw Exception("Bilinmeyen bildirim tipi: $type");
    }
  }
}
