# Akıllı Kampüs Duyuru ve Bildirim Yönetim Sistemi

**BİL 3204 – Yazılım Mimari ve Tasarımı | Final Ödevi**

Flutter ile geliştirilmiş, Observer, Factory ve Singleton tasarım desenlerini kullanan katmanlı bir üniversite kampüs bildirim sistemi.

---

## 🏛️ Katmanlı Mimari

```
lib/
├── domain/                        ← Domain Layer (İş Kuralları & Soyutlamalar)
│   ├── models/
│   │   └── announcement_model.dart    # Announcement (abstract) + 4 somut duyuru sınıfı
│   └── repositories/
│       └── observer_interfaces.dart   # AppObserver & AnnouncementSubject (abstract)
│
├── application/                   ← Application Layer (İş Mantığı & Desenler)
│   ├── announcement_factory.dart      # AnnouncementFactory  ← Factory Pattern #1
│   ├── notification_factory.dart      # NotificationFactory  ← Factory Pattern #2
│   ├── notification_center.dart       # NotificationCenter   ← Singleton + Observer
│   └── user_observers.dart            # StudentObserver, TeacherObserver ← Observer Pattern
│
├── infrastructure/                ← Infrastructure Layer (Veri & Dış Servisler)
│   └── mock_data_service.dart         # MockDataService (test kullanıcıları)
│
├── presentation/                  ← Presentation Layer (UI)
│   └── dashboard_page.dart            # Flutter arayüzü
│
└── main.dart                      ← Uygulama giriş noktası
```

---

## 🎨 Kullanılan Tasarım Desenleri

### 1. Observer Pattern
**Nerede:** `domain/repositories/observer_interfaces.dart` → `AppObserver`, `AnnouncementSubject`  
**Somut Sınıflar:** `application/user_observers.dart` → `StudentObserver`, `TeacherObserver`

**Neden:** Yeni bir duyuru yayınlandığında, sistemdeki tüm kayıtlı kullanıcıların otomatik olarak haberdar edilmesi gerekiyor. Observer Pattern sayesinde `NotificationCenter` (yayıncı), kullanıcıları tek tek tanımadan `notifyObservers()` metoduyla hepsine ulaşabiliyor. Yeni bir kullanıcı tipi eklemek için yalnızca `AppObserver`'ı implement eden yeni bir sınıf yazmak yeterli — mevcut kod değişmiyor.

```dart
// Duyuru yayınlanır → tüm gözlemciler otomatik güncellenir
notificationCenter.notifyObservers(announcement);
```

---

### 2. Factory Pattern (İki Yerde)
**Nerede #1:** `application/announcement_factory.dart` → `AnnouncementFactory`  
**Nerede #2:** `application/notification_factory.dart` → `NotificationFactory`

**Neden:** Nesne üretim sorumluluğunun UI veya iş mantığı sınıflarına dağılmasını önlemek için. UI katmanı yalnızca "ne tür duyuru istediğini" bilir; hangi sınıfın örnekleneceğine Factory karar verir. Bu sayede yeni bir duyuru veya bildirim tipi eklemek için yalnızca Factory sınıfı ve ilgili model güncellenir, hiçbir UI kodu değişmez.

```dart
// Presentation katmanı — Factory'ye tip söyler, nesneyi almaz
AnnouncementFactory.create(type: 'exam', title: '...', content: '...');

// Observer içinde — bildirim kanalını Factory üretiyor
NotificationFactory.createNotification('email');
```

---

### 3. Singleton Pattern
**Nerede:** `application/notification_center.dart` → `NotificationCenter`

**Neden:** Tüm uygulama boyunca tek bir bildirim merkezi olmalı. `NotificationCenter`, kayıtlı gözlemcileri ve sistem loglarını tutuyor. Birden fazla örnek olsaydı her biri ayrı bir gözlemci listesi taşır ve sistemde tutarsızlık oluşurdu. Dart'ın `factory constructor` benzeri bir yapı olan `static final _instance` ile tek örnek garanti altına alınmıştır.

```dart
// Her yerden aynı örneğe erişilir
final center = NotificationCenter.instance;
```

---

## 👥 Kullanıcı Tipleri

| Tip | Sınıf | Desteklenen Kanallar |
|---|---|---|
| Öğrenci | `StudentObserver` | E-posta, SMS, Mobil (Push) |
| Öğretmen | `TeacherObserver` | E-posta, SMS, Mobil (Push) |

---

## 📢 Duyuru Tipleri

| Tip | Sınıf | Kategori |
|---|---|---|
| Sınav | `ExamAnnouncement` | Sınav Tarihi Değişikliği |
| Yemekhane | `FoodMenuAnnouncement` | Yemekhane Menüsü |
| Seminer/Etkinlik | `SeminarAnnouncement` | Seminer Duyurusu |
| Kütüphane | `LibraryAnnouncement` | Kütüphane Çalışma Saatleri |

---

## 📡 Bildirim Kanalları

| Tip | Sınıf | Çıktı |
|---|---|---|
| E-posta | `EmailNotification` | `📧 [E-POSTA GÖNDERİLDİ]` |
| SMS | `SMSNotification` | `💬 [SMS GÖNDERİLDİ]` |
| Mobil (Push) | `PushNotification` | `📱 [MOBİL BİLDİRİM]` |

> Not: Gerçek servis entegrasyonu yapılmamıştır; tüm bildirimler konsola yazdırılmaktadır.

---

## ▶️ Çalışan Senaryo Akışı

Uygulama açıldığında sırasıyla şunlar gerçekleşir:

1. `MockDataService.initializeSystem()` → 4 öğrenci + 1 öğretmen sisteme kaydedilir  
2. Her kullanıcıya bildirim kanalı tercihi atanır (`preferredChannels`)  
3. Yönetici bir duyuru butonuna tıklar  
4. **`AnnouncementFactory.create()`** → Uygun duyuru nesnesini üretir (Factory Pattern)  
5. `NotificationCenter.instance.notifyObservers()` → Duyuru tüm gözlemcilere iletilir (Singleton + Observer)  
6. Her `Observer.update()` çağrısında **`NotificationFactory.createNotification()`** → Kullanıcının tercih ettiği kanal nesneleri üretilir (Factory Pattern)  
7. Bildirimler Flutter konsoluna ve uygulama içi log paneline yazdırılır  

---

## 🚀 Kurulum ve Çalıştırma

```bash
flutter pub get
flutter run
```
