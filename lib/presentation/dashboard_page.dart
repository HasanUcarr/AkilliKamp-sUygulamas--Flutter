import 'package:flutter/material.dart';
import '../application/announcement_factory.dart';
import '../application/notification_center.dart';
import '../application/user_observers.dart';
import '../domain/models/announcement_model.dart';
import '../domain/repositories/observer_interfaces.dart';
import '../infrastructure/mock_data_service.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final notificationCenter = NotificationCenter.instance;
  String _selectedRoleTab = "Öğrenci";

  // ÇÖZÜM: Siyah terminali kontrol edecek scroll yöneticisi
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Altyapı katmanından kullanıcı kayıtlarını tetikliyoruz [cite: 64]
    MockDataService.initializeSystem();
  }

  @override
  void dispose() {
    _scrollController
        .dispose(); // Bellek sızıntısını önlemek için controller'ı kapatıyoruz
    super.dispose();
  }

  // Ekranı otomatik en aşağıya kaydıran fonksiyon
  void _scrollToBottom() {
    // WidgetsBinding, arayüz çizildikten hemen sonra bu kodun çalışmasını sağlar
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(
            milliseconds: 300,
          ), // 300 milisaniyede kaydır
          curve: Curves.easeOut, // Yumuşak bir kayma efekti
        );
      }
    });
  }

  void _handlePublish(Announcement announcement) {
    setState(() {
      // Arka plandaki gerçek Singleton merkezini tetikliyoruz [cite: 39, 43, 69]
      notificationCenter.notifyObservers(announcement);
    });
    // Her duyurudan sonra otomatik aşağı kaydırıyoruz
    _scrollToBottom();
  }

  void _showAddObserverDialog() {
    final nameController = TextEditingController();
    String selectedRole = _selectedRoleTab;
    bool emailPref = true;
    bool smsPref = false;
    bool pushPref = true;

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Yeni Gözlemci Ekle"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: "Ad Soyad",
                        hintText: "Örn: Ahmet Yılmaz",
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: selectedRole,
                      decoration: const InputDecoration(
                        labelText: "Rol",
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: "Öğrenci", child: Text("Öğrenci")),
                        DropdownMenuItem(value: "Öğretmen", child: Text("Öğretmen")),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedRole = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Bildirim Kanalları",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    CheckboxListTile(
                      title: const Text("E-posta (Email)"),
                      value: emailPref,
                      onChanged: (val) {
                        setDialogState(() {
                          emailPref = val ?? false;
                        });
                      },
                    ),
                    CheckboxListTile(
                      title: const Text("SMS"),
                      value: smsPref,
                      onChanged: (val) {
                        setDialogState(() {
                          smsPref = val ?? false;
                        });
                      },
                    ),
                    CheckboxListTile(
                      title: const Text("Mobil Bildirim (Push)"),
                      value: pushPref,
                      onChanged: (val) {
                        setDialogState(() {
                          pushPref = val ?? false;
                        });
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text("İptal"),
                ),
                ElevatedButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Lütfen geçerli bir isim girin!")),
                      );
                      return;
                    }

                    final List<String> channels = [];
                    if (emailPref) channels.add("email");
                    if (smsPref) channels.add("sms");
                    if (pushPref) channels.add("push");

                    final id = "${selectedRole == 'Öğretmen' ? 'H' : 'O'}-${DateTime.now().millisecondsSinceEpoch}";

                    AppObserver newObserver;
                    if (selectedRole == "Öğretmen") {
                      newObserver = TeacherObserver(
                        id: id,
                        name: name,
                        preferredChannels: channels,
                      );
                    } else {
                      newObserver = StudentObserver(
                        id: id,
                        name: name,
                        preferredChannels: channels,
                      );
                    }

                    setState(() {
                      notificationCenter.registerObserver(newObserver);
                    });

                    Navigator.pop(dialogContext);
                  },
                  child: const Text("Kaydet"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showEditObserverDialog(AppObserver observer) {
    bool emailPref = observer.preferredChannels.contains("email");
    bool smsPref = observer.preferredChannels.contains("sms");
    bool pushPref = observer.preferredChannels.contains("push");

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text("${observer.name} Tercihlerini Düzenle"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("Rol: ${observer.userType}", style: const TextStyle(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 16),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Tercih Edilen Kanallar",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  CheckboxListTile(
                    title: const Text("E-posta (Email)"),
                    value: emailPref,
                    onChanged: (val) {
                      setDialogState(() {
                        emailPref = val ?? false;
                      });
                    },
                  ),
                  CheckboxListTile(
                    title: const Text("SMS"),
                    value: smsPref,
                    onChanged: (val) {
                      setDialogState(() {
                        smsPref = val ?? false;
                      });
                    },
                  ),
                  CheckboxListTile(
                    title: const Text("Mobil Bildirim (Push)"),
                    value: pushPref,
                    onChanged: (val) {
                      setDialogState(() {
                        pushPref = val ?? false;
                      });
                    },
                  ),
                ],
              ),
              actions: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () {
                        setState(() {
                          notificationCenter.removeObserver(observer);
                        });
                        Navigator.pop(dialogContext);
                      },
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                      child: const Text("Sistemden Kaldır"),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text("İptal"),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            final List<String> updatedChannels = [];
                            if (emailPref) updatedChannels.add("email");
                            if (smsPref) updatedChannels.add("sms");
                            if (pushPref) updatedChannels.add("push");

                            setState(() {
                              observer.preferredChannels = updatedChannels;
                              notificationCenter.systemLogs.add(
                                "⚙️ [SİSTEM] ${observer.userType} (${observer.name}) tercihleri güncellendi: ${updatedChannels.join(', ').toUpperCase()}",
                              );
                            });

                            Navigator.pop(dialogContext);
                          },
                          child: const Text("Güncelle"),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildObserversRow(List<AppObserver> filteredObservers, String emptyMessage) {
    if (filteredObservers.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Text(
          emptyMessage,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: filteredObservers.map((observer) {
          return InkWell(
            onTap: () => _showEditObserverDialog(observer),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: observer.userType == "Öğretmen"
                    ? Colors.orange.shade50
                    : Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: observer.userType == "Öğretmen"
                      ? Colors.orange.shade200
                      : Colors.blue.shade200,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    observer.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Rol: ${observer.userType}",
                    style: TextStyle(
                      fontSize: 11,
                      color: observer.userType == "Öğretmen"
                          ? Colors.orange.shade900
                          : Colors.blue.shade900,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (observer.preferredChannels.contains("email"))
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Icon(Icons.email, size: 14, color: Colors.blueGrey),
                        ),
                      if (observer.preferredChannels.contains("sms"))
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Icon(Icons.sms, size: 14, color: Colors.blueGrey),
                        ),
                      if (observer.preferredChannels.contains("push"))
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Icon(Icons.phone_android, size: 14, color: Colors.blueGrey),
                        ),
                      if (observer.preferredChannels.isEmpty)
                        const Text(
                          "Bildirim Yok",
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final teachers = notificationCenter.observers.where((o) => o.userType == "Öğretmen").toList();
    final students = notificationCenter.observers.where((o) => o.userType == "Öğrenci").toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '🏛️ Akıllı Kampüs Bildirim Sistemi',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.indigo,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "👥 Sistemdeki Gözlemciler (Canlı Yönetim)",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            // Tab bar switcher and Add button (+) in a single horizontal row
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _selectedRoleTab = "Öğrenci";
                              });
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _selectedRoleTab == "Öğrenci"
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: _selectedRoleTab == "Öğrenci"
                                    ? [
                                        const BoxShadow(
                                          color: Color(0x0D000000),
                                          blurRadius: 4,
                                          offset: Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.face,
                                    color: _selectedRoleTab == "Öğrenci"
                                        ? Colors.blue.shade700
                                        : Colors.grey.shade600,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Öğrenciler (${students.length})",
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: _selectedRoleTab == "Öğrenci"
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: _selectedRoleTab == "Öğrenci"
                                          ? Colors.blue.shade800
                                          : Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _selectedRoleTab = "Öğretmen";
                              });
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _selectedRoleTab == "Öğretmen"
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: _selectedRoleTab == "Öğretmen"
                                    ? [
                                        const BoxShadow(
                                          color: Color(0x0D000000),
                                          blurRadius: 4,
                                          offset: Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.school,
                                    color: _selectedRoleTab == "Öğretmen"
                                        ? Colors.orange.shade700
                                        : Colors.grey.shade600,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Öğretmenler (${teachers.length})",
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: _selectedRoleTab == "Öğretmen"
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: _selectedRoleTab == "Öğretmen"
                                          ? Colors.orange.shade800
                                          : Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: Colors.indigo,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x26000000),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    onPressed: _showAddObserverDialog,
                    icon: const Icon(Icons.add, color: Colors.white, size: 24),
                    tooltip: "Yeni Gözlemci Ekle",
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Tab-specific filtered list
            _buildObserversRow(
              _selectedRoleTab == "Öğrenci" ? students : teachers,
              _selectedRoleTab == "Öğrenci"
                  ? "Kayıtlı öğrenci bulunmuyor. 'Yeni Gözlemci' butonundan ekleyebilirsiniz."
                  : "Kayıtlı öğretmen bulunmuyor. 'Yeni Gözlemci' butonundan ekleyebilirsiniz.",
            ),

            const SizedBox(height: 25),
            const Text(
              "🕹️ Yönetici Paneli (Duyuru Tetikleyicileri)",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: Container(
                    color: Colors.redAccent,
                    child: TextButton(
                      onPressed: () => _handlePublish(
                        // AnnouncementFactory duyuru nesnesini üretiyor [Factory Pattern]
                        AnnouncementFactory.create(
                          type: 'exam',
                          title: "Yazılım Mimarisi Finali",
                          content: "Teslimler GitHub üzerindendir.",
                        ),
                      ),
                      child: const Text(
                        "Sınav Duyurusu",
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    color: Colors.green,
                    child: TextButton(
                      onPressed: () => _handlePublish(
                        AnnouncementFactory.create(
                          type: 'food',
                          title: "Bugünkü Menü",
                          content: "Mercimek Çorbası, Köfte.",
                        ),
                      ),
                      child: const Text(
                        "Yemekhane Menüsü",
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Container(
                    color: Colors.purple,
                    child: TextButton(
                      onPressed: () => _handlePublish(
                        AnnouncementFactory.create(
                          type: 'event',
                          title: "Yapay Zeka Semineri",
                          content: "Saat 14:00'te amfide.",
                        ),
                      ),
                      child: const Text(
                        "Seminer Duyurusu",
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    color: Colors.teal,
                    child: TextButton(
                      onPressed: () => _handlePublish(
                        AnnouncementFactory.create(
                          type: 'library',
                          title: "Kütüphane Çalışma Saati",
                          content: "Kütüphane vize haftası 7/24 açıktır.",
                        ),
                      ),
                      child: const Text(
                        "Kütüphane Saati",
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 25),
            const Text(
              "🖥️ Canlı Mimari Dağıtım Konsolu (Gerçek Singleton Verisi)",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                color: Colors.black87,
                child: SingleChildScrollView(
                  controller: _scrollController, // Controller'ı buraya bağladık
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: notificationCenter.systemLogs.map((log) {
                      return Text(
                        log,
                        style: const TextStyle(
                          color: Colors.greenAccent,
                          fontSize: 13,
                          fontFamily: 'monospace',
                        ),
                      ); //
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
