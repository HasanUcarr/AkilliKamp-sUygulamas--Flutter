// ============================================================
//  AKILLI PARKINSON ELDİVENİ - v3.0 (Klinik Karar Motoru)
//  BIL3203 / BIL310 Gömülü Sistemler Dönem Projesi
//
//  Sensörler : MPU6050 (ivme/jiroskop), Flex (kasılma)
//  Çıkış     : OLED SSD1306 (0.96")
//  Platform  : ESP32 DevKit-C V4
//
//  v3.0 Değişiklikler:
//    - Risk skoru: titreme ve kasılma puanlarının orantılı ortalaması
//      Biri bile >0 ise risk asla 0 olamaz
//    - Periyodiklik filtresi: 4 ardışık ölçüm ile kararlı titreme tespiti
//    - Bağlam duyarlı OLED: sadece kasılma varsa titreme bilgisi yok,
//      sadece titreme varsa kasılma bilgisi yok
//    - Klinik doğruluk: Parkinson bandı, esansiyel tremor, rijidite ayrımı
// ============================================================

#include "arduinoFFT.h"
#include <Adafruit_GFX.h>
#include <Adafruit_MPU6050.h>
#include <Adafruit_SSD1306.h>
#include <Adafruit_Sensor.h>
#include <Wire.h>
#include <math.h>

// ─── OLED ───────────────────────────────────────────────────
#define SCREEN_WIDTH 128
#define SCREEN_HEIGHT 64
#define OLED_RESET -1
Adafruit_SSD1306 display(SCREEN_WIDTH, SCREEN_HEIGHT, &Wire, OLED_RESET);

// ─── MPU6050 ────────────────────────────────────────────────
Adafruit_MPU6050 mpu;
#define MPU_INT_PIN 35

// ─── FLEX SENSÖRÜ ───────────────────────────────────────────
const int FLEX_PIN = 34;
const int KASILMA_ESIGI = 85; // %85 ve üzeri → klinik rijidite

// ─── FFT AYARLARI ───────────────────────────────────────────
const uint16_t SAMPLES = 128;
const double SAMPLING_FREQ = 64.0; // Hz

double vReal[SAMPLES];
double vImag[SAMPLES];

ArduinoFFT<double> FFT =
    ArduinoFFT<double>(vReal, vImag, SAMPLES, SAMPLING_FREQ);

// ─── PARKINSON FREKANS BANTLARI ─────────────────────────────
const double TITREME_MIN = 4.0;  // Hz
const double TITREME_MAX = 6.5;  // Hz
const double NORMAL_MIN  = 0.5;  // Hz (fizyolojik alt sınır)
const double NORMAL_MAX  = 3.9;  // Hz

// ─── PERİYODİKLİK FİLTRESİ (SPEKTRAL KARARLILIK) ──────────
// Son 4 FFT ölçümünün frekans geçmişini tutarak anlık gürültüyü
// gerçek Parkinson titremesinden ayırır.
double g_frekansGecmisi[4] = {0, 0, 0, 0};
uint8_t g_gecmisIndeks = 0;

// ─── DONANIM TIMER ──────────────────────────────────────────
hw_timer_t *g_timer = NULL;
portMUX_TYPE g_timerMux = portMUX_INITIALIZER_UNLOCKED;

volatile uint32_t g_saniyeSayaci = 0;
volatile bool g_ekranGuncelle = false;

void IRAM_ATTR onTimer() {
  portENTER_CRITICAL_ISR(&g_timerMux);
  g_saniyeSayaci++;
  g_ekranGuncelle = true;
  portEXIT_CRITICAL_ISR(&g_timerMux);
}

// ─── DONANIM KESMESİ ────────────────────────────────────────
volatile bool g_hareketAlgilandi = false;
volatile uint32_t g_sonHareketSaniye = 0;

void IRAM_ATTR onMpuInterrupt() {
  portENTER_CRITICAL_ISR(&g_timerMux);
  g_hareketAlgilandi = true;
  g_sonHareketSaniye = g_saniyeSayaci;
  portEXIT_CRITICAL_ISR(&g_timerMux);
}

// ─── GÜÇ YÖNETİMİ ───────────────────────────────────────────
const uint32_t UYKU_SURE_SN = 15;

// ─── KLİNİK KARAR MOTORU ────────────────────────────────────
//
// Risk Skoru Hesaplama:
//   titremePuani (0-100): Frekans analizinden elde edilen titreme şiddeti
//   kasilmaPuani (0-100): Flex sensör verisinden elde edilen kasılma şiddeti
//   İkisi de >0 → risk = ortalama
//   Biri >0     → risk = o değer
//   İkisi de 0  → risk = 0
//
// Klinik Durumlar:
//   TEHLIKE! : Kombine atak (titreme + rijidite)
//   UYARI    : Tek başına ciddi semptom
//   DIKKAT   : Subklinik bulgu veya geçici gürültü
//   NORMAL   : Sağlıklı hareket veya sabit el

struct KararSonucu {
  uint8_t tehlikeSkor;    // 0-100
  const char *durumKisa;  // "NORMAL" "DIKKAT" "UYARI" "TEHLIKE!"
  const char *durumAcik;  // OLED detay açıklaması
  bool tatikleyici;       // true → uyku sayacını sıfırla
  bool titremeGoster;     // true → ekranda titreme Hz göster
  bool kasilmaGoster;     // true → ekranda kasılma % göster
};

KararSonucu kararMotoru(double peakHz, int flexYuzde, bool kararliTitreme) {
  KararSonucu k;

  // ═══════════════════════════════════════════════════════════
  // 1. TİTREME PUANI (0-100)
  // ═══════════════════════════════════════════════════════════
  int titremePuani = 0;
  k.titremeGoster = false;

  if (peakHz >= TITREME_MIN && peakHz <= TITREME_MAX && kararliTitreme) {
    // Kararlı Parkinson bandı (4-6.5 Hz, 4 ardışık tutarlı)
    titremePuani = (int)map((long)(peakHz * 10),
                            (long)(TITREME_MIN * 10),
                            (long)(TITREME_MAX * 10), 60, 100);
    titremePuani = constrain(titremePuani, 60, 100);
    k.titremeGoster = true;
  } else if (peakHz >= TITREME_MIN && peakHz <= TITREME_MAX && !kararliTitreme) {
    // Parkinson bandında ama kararsız (gürültü olabilir)
    titremePuani = (int)map((long)(peakHz * 10),
                            (long)(TITREME_MIN * 10),
                            (long)(TITREME_MAX * 10), 20, 45);
    titremePuani = constrain(titremePuani, 20, 45);
    k.titremeGoster = true;
  } else if (peakHz > TITREME_MAX && peakHz <= 12.0) {
    // Yüksek frekans titremes (esansiyel tremor aralığı)
    titremePuani = (int)map((long)(peakHz * 10),
                            (long)(TITREME_MAX * 10 + 1), 120, 30, 60);
    titremePuani = constrain(titremePuani, 30, 60);
    k.titremeGoster = true;
  } else if (peakHz >= NORMAL_MIN && peakHz < TITREME_MIN) {
    // Normal fizyolojik hareket (0.5-3.9 Hz)
    titremePuani = (int)map((long)(peakHz * 10),
                            (long)(NORMAL_MIN * 10),
                            (long)(TITREME_MIN * 10 - 1), 3, 15);
    titremePuani = constrain(titremePuani, 3, 15);
    k.titremeGoster = true;
  }
  // peakHz < 0.5 → titremePuani = 0, titremeGoster = false

  // ═══════════════════════════════════════════════════════════
  // 2. KASILMA PUANI (0-100)
  // ═══════════════════════════════════════════════════════════
  int kasilmaPuani = 0;
  k.kasilmaGoster = false;

  if (flexYuzde >= KASILMA_ESIGI) {
    // Klinik rijidite eşiği aşıldı (%85+)
    kasilmaPuani = (int)map(flexYuzde, KASILMA_ESIGI, 100, 50, 100);
    kasilmaPuani = constrain(kasilmaPuani, 50, 100);
    k.kasilmaGoster = true;
  } else if (flexYuzde >= 50) {
    // Orta seviye kasılma (subklinik, takip edilmeli)
    kasilmaPuani = (int)map(flexYuzde, 50, KASILMA_ESIGI - 1, 15, 49);
    kasilmaPuani = constrain(kasilmaPuani, 15, 49);
    k.kasilmaGoster = true;
  } else if (flexYuzde > 0) {
    // Düşük kasılma (fizyolojik normal)
    kasilmaPuani = (int)map(flexYuzde, 1, 49, 1, 14);
    kasilmaPuani = constrain(kasilmaPuani, 1, 14);
    // kasilmaGoster = false → çok düşük, ekranda vurgulanmaz
  }

  // ═══════════════════════════════════════════════════════════
  // 3. RİSK SKORU — Orantılı ortalama
  //    Kural: Biri bile >0 ise risk asla 0 olamaz
  // ═══════════════════════════════════════════════════════════
  int risk;
  if (titremePuani > 0 && kasilmaPuani > 0) {
    risk = (titremePuani + kasilmaPuani) / 2;
  } else if (titremePuani > 0) {
    risk = titremePuani;
  } else if (kasilmaPuani > 0) {
    risk = kasilmaPuani;
  } else {
    risk = 0;
  }
  k.tehlikeSkor = (uint8_t)constrain(risk, 0, 100);

  // ═══════════════════════════════════════════════════════════
  // 4. KLİNİK DURUM BELİRLEME
  // ═══════════════════════════════════════════════════════════
  bool p_tremor = (peakHz >= TITREME_MIN && peakHz <= TITREME_MAX && kararliTitreme);
  bool y_tremor = (peakHz > TITREME_MAX && peakHz <= 12.0);
  bool gurultu  = (peakHz >= TITREME_MIN && peakHz <= TITREME_MAX && !kararliTitreme);
  bool rijidite = (flexYuzde >= KASILMA_ESIGI);
  bool orta_kas = (flexYuzde >= 50 && flexYuzde < KASILMA_ESIGI);

  // DURUM 1: Parkinson titremes + Rijidite → kombine atak
  if (p_tremor && rijidite) {
    k.durumKisa   = "TEHLIKE!";
    k.durumAcik   = "[TITREME+RIJIDITE]";
    k.tatikleyici = true;
  }
  // DURUM 2: Yüksek frekans titreme + Rijidite
  else if (y_tremor && rijidite) {
    k.durumKisa   = "TEHLIKE!";
    k.durumAcik   = "[TREMOR+RIJIDITE]";
    k.tatikleyici = true;
  }
  // DURUM 3: Parkinson titremes + orta kasılma
  else if (p_tremor && orta_kas) {
    k.durumKisa   = "UYARI";
    k.durumAcik   = "Tremor+HafifKas";
    k.tatikleyici = true;
  }
  // DURUM 4: Kararlı Parkinson bandı titremes (tek başına)
  else if (p_tremor) {
    k.durumKisa   = "UYARI";
    k.durumAcik   = "Parkinson Bandi";
    k.tatikleyici = true;
  }
  // DURUM 5: Yüksek frekans titreme + orta kasılma
  else if (y_tremor && orta_kas) {
    k.durumKisa   = "UYARI";
    k.durumAcik   = "Y.Tremor+HafifKas";
    k.tatikleyici = true;
  }
  // DURUM 6: Yüksek frekans titreme (esansiyel tremor, tek başına)
  else if (y_tremor) {
    k.durumKisa   = "UYARI";
    k.durumAcik   = "Esansiyel Tremor";
    k.tatikleyici = true;
  }
  // DURUM 7: Sadece rijidite (titreme yok)
  else if (rijidite) {
    k.durumKisa   = "UYARI";
    k.durumAcik   = "Rijidite Tespiti";
    k.tatikleyici = true;
  }
  // DURUM 8: Parkinson bandında gürültü (kararsız)
  else if (gurultu && orta_kas) {
    k.durumKisa   = "DIKKAT";
    k.durumAcik   = "Gecici+HafifKas";
    k.tatikleyici = true;
  }
  else if (gurultu) {
    k.durumKisa   = "DIKKAT";
    k.durumAcik   = "Gecici Titresim";
    k.tatikleyici = true;
  }
  // DURUM 9: Orta seviye kasılma (tek başına)
  else if (orta_kas) {
    k.durumKisa   = "DIKKAT";
    k.durumAcik   = "Kasilma Takipte";
    k.tatikleyici = true;
  }
  // DURUM 10: Normal günlük hareket
  else if (peakHz >= NORMAL_MIN) {
    k.durumKisa   = "NORMAL";
    k.durumAcik   = "Gunluk Hareket";
    k.tatikleyici = true; // Hareket var, uyku sayacını sıfırla
  }
  // DURUM 11: El tamamen sabit
  else {
    k.durumKisa   = "NORMAL";
    k.durumAcik   = "El Sabit";
    k.tatikleyici = false;
  }

  return k;
}

// ====================================================== SETUP
void setup() {
  Serial.begin(115200);
  delay(100);

  pinMode(FLEX_PIN, INPUT);

  // ── 1. OLED ─────────────────────────────────────────────
  if (!display.begin(SSD1306_SWITCHCAPVCC, 0x3C)) {
    Serial.println("OLED Hatasi!");
    for (;;);
  }
  display.clearDisplay();
  display.setTextSize(1);
  display.setTextColor(SSD1306_WHITE);
  display.setCursor(0, 0);
  display.println("Sistem Aciliyor...");
  display.display();
  delay(500);

  // ── 2. MPU6050 ──────────────────────────────────────────
  if (!mpu.begin()) {
    display.clearDisplay();
    display.setCursor(0, 0);
    display.println("MPU6050 Hatasi!");
    display.display();
    while (1) { delay(10); }
  }

  mpu.setHighPassFilter(MPU6050_HIGHPASS_5_HZ);
  mpu.setMotionDetectionThreshold(8);
  mpu.setMotionDetectionDuration(20);
  mpu.setInterruptPinLatch(true);
  mpu.setInterruptPinPolarity(true);
  mpu.setMotionInterrupt(true);

  // ── 3. DONANIM KESMESİ (MPU6050 INT → GPIO35) ──────────
  pinMode(MPU_INT_PIN, INPUT);
  attachInterrupt(digitalPinToInterrupt(MPU_INT_PIN), onMpuInterrupt, RISING);

  // ── 4. DONANIM TIMER (Core v3.x API) ────────────────────
  g_timer = timerBegin(1000000);
  timerAttachInterrupt(g_timer, &onTimer);
  timerAlarm(g_timer, 1000000, true, 0);

  // ── 5. Uyku uyanma pini ─────────────────────────────────
  esp_sleep_enable_ext0_wakeup(GPIO_NUM_35, 1);

  display.clearDisplay();
  display.setCursor(0, 0);
  display.println("Eldiven Aktif!");
  display.display();
  delay(1000);

  g_sonHareketSaniye = 0;
}

// ======================================================= LOOP
void loop() {
  // ── A. FLEX SENSÖR OKUMA ────────────────────────────────
  int flexRaw = analogRead(FLEX_PIN);
  int flexYuzde = map(flexRaw, 0, 4095, 0, 100);
  flexYuzde = constrain(flexYuzde, 0, 100);

  // ── B. MPU6050 VERİ TOPLAMA ─────────────────────────────
  unsigned long sampling_period_us =
      (unsigned long)round(1000000.0 / SAMPLING_FREQ);
  unsigned long t0 = micros();
  double sumMag = 0;

  for (int i = 0; i < SAMPLES; i++) {
    sensors_event_t a, g, temp;
    mpu.getEvent(&a, &g, &temp);

    double mag = sqrt(a.acceleration.x * a.acceleration.x +
                      a.acceleration.y * a.acceleration.y +
                      a.acceleration.z * a.acceleration.z);
    vReal[i] = mag;
    sumMag += mag;
    vImag[i] = 0.0;

    while (micros() - t0 < (unsigned long)(i + 1) * sampling_period_us) {
      delayMicroseconds(10);
    }
  }

  // DC offset temizle
  double meanMag = sumMag / SAMPLES;
  for (int i = 0; i < SAMPLES; i++) {
    vReal[i] -= meanMag;
  }

  // ── C. FFT ANALİZİ ──────────────────────────────────────
  FFT.windowing(FFTWindow::Hamming, FFTDirection::Forward);
  FFT.compute(FFTDirection::Forward);
  FFT.complexToMagnitude();

  double peakHz = FFT.majorPeak();
  if (isnan(peakHz) || isinf(peakHz) || peakHz < 0) {
    peakHz = 0.0;
  }

  // ── D. PERİYODİKLİK FİLTRESİ ───────────────────────────
  // Son 4 ölçümü kaydedip hepsinin Parkinson bandında olup
  // olmadığını kontrol et. Kararlı titreme = gerçek semptom.
  g_frekansGecmisi[g_gecmisIndeks] = peakHz;
  g_gecmisIndeks = (g_gecmisIndeks + 1) % 4;

  bool kararliTitreme = true;
  for (int i = 0; i < 4; i++) {
    if (g_frekansGecmisi[i] < TITREME_MIN || g_frekansGecmisi[i] > TITREME_MAX) {
      kararliTitreme = false;
      break;
    }
  }

  // ── E. AKILLI KARAR MOTORU ──────────────────────────────
  KararSonucu karar = kararMotoru(peakHz, flexYuzde, kararliTitreme);

  // MPU interrupt bayrağını kontrol et
  bool hareketVar = false;
  portENTER_CRITICAL(&g_timerMux);
  if (g_hareketAlgilandi) {
    g_hareketAlgilandi = false;
    hareketVar = true;
  }
  portEXIT_CRITICAL(&g_timerMux);

  // ── F. OLED ÇIKTI (BAĞLAM DUYARLI) ─────────────────────
  // Ekran yalnızca aktif semptomların bilgisini gösterir.
  // Titreme yoksa titreme satırı gösterilmez.
  // Kasılma yoksa kasılma satırı gösterilmez.
  display.clearDisplay();
  display.setTextSize(1);
  display.setTextColor(SSD1306_WHITE);

  // Satır 0: Başlık
  display.setCursor(0, 0);
  display.println("--- AKILLI ELDIVEN ---");

  // Satır 1-2: Bağlama göre veri gösterimi
  if (karar.titremeGoster && karar.kasilmaGoster) {
    // ── HEM TİTREME HEM KASILMA AKTİF ──
    display.setCursor(0, 12);
    display.print("Tremor Hz : ");
    display.print(peakHz, 1);

    display.setCursor(0, 22);
    display.print("Kasilma   : %");
    display.print(flexYuzde);

  } else if (karar.titremeGoster && !karar.kasilmaGoster) {
    // ── SADECE TİTREME AKTİF ── kasılma bilgisi gösterilmez
    display.setCursor(0, 12);
    display.print("Tremor Hz : ");
    display.print(peakHz, 1);

    display.setCursor(0, 22);
    if (peakHz >= TITREME_MIN && peakHz <= TITREME_MAX) {
      display.print("Bant: Parkinson");
    } else if (peakHz > TITREME_MAX) {
      display.print("Bant: Esansiyel");
    } else {
      display.print("Bant: Fizyolojik");
    }

  } else if (!karar.titremeGoster && karar.kasilmaGoster) {
    // ── SADECE KASILMA AKTİF ── titreme bilgisi gösterilmez
    display.setCursor(0, 12);
    display.print("Kasilma   : %");
    display.print(flexYuzde);

    display.setCursor(0, 22);
    if (flexYuzde >= KASILMA_ESIGI) {
      display.print("Seviye: Rijidite");
    } else {
      display.print("Seviye: Orta");
    }

  } else {
    // ── HİÇBİRİ AKTİF DEĞİL ── el sabit
    display.setCursor(0, 12);
    display.print("El Durumu : Sabit");

    display.setCursor(0, 22);
    display.print("Titresim  : Yok");
  }

  // Satır 3: Risk skoru
  display.setCursor(0, 32);
  display.print("Risk Skoru: ");
  display.print(karar.tehlikeSkor);
  display.print("/100");

  // Satır 4: Durum
  display.setCursor(0, 44);
  display.print("DURUM: ");
  display.println(karar.durumKisa);

  // Satır 5: Detay açıklaması veya uyku geri sayımı
  display.setCursor(0, 54);
  uint32_t gecenSn;
  portENTER_CRITICAL(&g_timerMux);
  gecenSn = g_saniyeSayaci - g_sonHareketSaniye;
  portEXIT_CRITICAL(&g_timerMux);

  if (karar.tatikleyici) {
    display.println(karar.durumAcik);
  } else {
    uint32_t kalanSn = (gecenSn < UYKU_SURE_SN) ? (UYKU_SURE_SN - gecenSn) : 0;
    if (kalanSn <= 5) {
      display.print("Uyku: ");
      display.print(kalanSn);
      display.println("s");
    } else {
      display.println("Eldiven Beklemede");
    }
  }

  display.display();

  // ── G. GÜÇ YÖNETİMİ ────────────────────────────────────
  uint32_t hareketsizSn;
  portENTER_CRITICAL(&g_timerMux);
  hareketsizSn = g_saniyeSayaci - g_sonHareketSaniye;
  portEXIT_CRITICAL(&g_timerMux);

  if (karar.tatikleyici || hareketVar) {
    portENTER_CRITICAL(&g_timerMux);
    g_sonHareketSaniye = g_saniyeSayaci;
    portEXIT_CRITICAL(&g_timerMux);
    hareketsizSn = 0;
  }

  if (hareketsizSn >= UYKU_SURE_SN) {
    timerStop(g_timer);
    timerDetachInterrupt(g_timer);
    timerEnd(g_timer);

    display.clearDisplay();
    display.setCursor(0, 20);
    display.setTextSize(2);
    display.println("UYKU MODU");
    display.display();
    delay(1500);

    display.clearDisplay();
    display.display();

    Serial.println("ESP32 Derin Uykuya Geciyor...");
    mpu.getMotionInterruptStatus();
    esp_deep_sleep_start();
  }
}
