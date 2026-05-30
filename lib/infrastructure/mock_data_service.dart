import '../application/notification_center.dart';
import '../application/user_observers.dart';

class MockDataService {
  // Rastgele üretilmiş öğrenci ve öğretmen havuzu
  static final List<Map<String, String>> mockUsers = [
    {"name": "Can Yılmaz", "role": "Öğrenci", "channels": "SMS, Mobil"},
    {"name": "Elif Demir", "role": "Öğrenci", "channels": "E-posta"},
    {"name": "Burak Kaya", "role": "Öğrenci", "channels": "Mobil"},
    {"name": "Merve Çelik", "role": "Öğrenci", "channels": "SMS, E-posta"},
    {
      "name": "Dr. Murat Aksoy",
      "role": "Öğretmen",
      "channels": "E-posta, Mobil",
    },
  ];

  // Sistem ilk açıldığında bu gözlemcileri arka plandaki merkeze kayıt eden fonksiyon
  static void initializeSystem() {
    final notificationCenter = NotificationCenter.instance;

    // Gerçek Observer nesnelerini oluşturup Singleton merkeze bağlıyoruz
    notificationCenter.registerObserver(
      StudentObserver(
        id: "O-1",
        name: "Can Yılmaz",
        preferredChannels: ["sms", "push"],
      ),
    );
    notificationCenter.registerObserver(
      StudentObserver(
        id: "O-2",
        name: "Elif Demir",
        preferredChannels: ["email"],
      ),
    );
    notificationCenter.registerObserver(
      StudentObserver(
        id: "O-3",
        name: "Burak Kaya",
        preferredChannels: ["push"],
      ),
    );
    notificationCenter.registerObserver(
      StudentObserver(
        id: "O-4",
        name: "Merve Çelik",
        preferredChannels: ["sms", "email"],
      ),
    );
    notificationCenter.registerObserver(
      TeacherObserver(
        id: "H-1",
        name: "Dr. Murat Aksoy",
        preferredChannels: ["email", "push"],
      ),
    );
  }
}
