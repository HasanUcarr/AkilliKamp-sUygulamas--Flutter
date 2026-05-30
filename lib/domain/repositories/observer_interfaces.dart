import '../models/announcement_model.dart';

// Kendisine bildirim giden her aktör bu kontrata uymak zorunda [cite: 24]
abstract class AppObserver {
  String get id;
  String get name;
  String get userType;

  // Hatanın çözümü: Her gözlemcinin tercih ettiği kanalları arayüz seviyesinde zorunlu kılıyoruz
  List<String> get preferredChannels;
  set preferredChannels(List<String> channels);

  // Yeni bir duyuru yayınlandığında tetiklenecek olan fonksiyon [cite: 20]
  void update(Announcement announcement);
}

// Duyuru yayınlama merkezinin uyması gereken kurallar
abstract class AnnouncementSubject {
  void registerObserver(AppObserver observer);
  void removeObserver(AppObserver observer);
  void notifyObservers(Announcement announcement); // [cite: 69]
}
