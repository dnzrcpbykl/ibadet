import 'package:flutter/material.dart';

const board = 'https://kurul.diyanet.gov.tr/';
const quranPortal = 'https://kuran.diyanet.gov.tr/';
const pilgrimage = 'https://hacumre.diyanet.gov.tr/';
const childPortal = 'https://diyanetcocuk.diyanet.gov.tr/';

class Lesson {
  const Lesson(
    this.title,
    this.category,
    this.icon,
    this.summary,
    this.steps,
    this.source, {
    this.tags = '',
  });
  final String title;
  final String category;
  final IconData icon;
  final String summary;
  final List<String> steps;
  final String source;
  final String tags;
}

const lessons = [
  Lesson(
    'İslam’a ilk adımlar',
    'Öğren',
    Icons.explore_outlined,
    'Temel kavramları öğrenmek için küçük bir başlangıç planı.',
    [
      'İman, ibadet ve ahlâk kavramlarına göz at.',
      'Abdest ve namaz rehberlerini açıp sırayla ilerle.',
      'Bir sureyi sesli dinle, ardından mealini oku.',
      'Sorularını yaz ve yerel müftülük veya Din İşleri Yüksek Kurulu üzerinden kaynak bul.',
    ],
    board,
    tags:
        'yeni Müslüman namaza yeni başlıyorum öğreniyorum iman kelime şehadet',
  ),
  Lesson(
    'Abdest',
    'Öğren',
    Icons.water_drop_outlined,
    'Namaza hazırlanırken takip edebileceğin temel adımlar.',
    [
      'Niyet et ve ellerini yıka.',
      'Ağzı ve burnu temizle, ardından yüzünü yıka.',
      'Kollarını dirseklerle birlikte yıka.',
      'Başını mesh et; kulak ve boyunla ilgili uygulamaları kaynaktan incele.',
      'Ayaklarını topuklarla birlikte yıka. Farz ve sünnetlerin ayrıntıları için kaynağı aç.',
    ],
    'https://kuran.diyanet.gov.tr/kuran?ayet=6&mode=tefsir&sure=5',
    tags: 'abdest gusül teyemmüm',
  ),
  Lesson(
    'Namazı öğren',
    'Öğren',
    Icons.accessibility_new_outlined,
    'Namazın temel hareketleri ve sesli surelere geçiş.',
    [
      'Vaktin girdiğini kontrol et, abdest al ve kıbleye yönel.',
      'Niyet ve başlangıç tekbirinden sonra ayakta okuyuşa geç.',
      'Rükû ve doğrulmadan sonra iki secdeyi takip et.',
      'Rekât, oturuş ve selam ayrıntıları için kaynakta ilgili vakti seç.',
    ],
    board,
    tags: 'namaza yeni başlıyorum rekat kılınış namaz nasıl',
  ),
  Lesson(
    'Cuma ve cami adabı',
    'Öğren',
    Icons.mosque_outlined,
    'Cuma için hazırlık ve cami ziyareti.',
    [
      'Gitmek istediğin camiyi seç ve saati caminin duyurusundan teyit et.',
      'Yol için bir çıkış saati planla.',
      'Hutbe ve namazla ilgili ayrıntıları kaynakta incele.',
    ],
    board,
    tags: 'cuma hutbe cami',
  ),
  Lesson(
    'Ramazan’a hazırlık',
    'Ramazan',
    Icons.nights_stay_outlined,
    'Sahurdan iftara, kendi günlük planını oluştur.',
    [
      'İl ve ilçeni ayarlayıp imsak ile iftar vakitlerini kontrol et.',
      'Sahur için kaç dakika önce hatırlatılmak istediğini seç.',
      'Okuma hedefi belirle; tutulan ve kaza edilen oruçları takvime kaydet.',
    ],
    board,
    tags: 'yarın oruç tutacağım sahur iftar üç aylar kandil',
  ),
  Lesson(
    'Kaza orucu',
    'Ramazan',
    Icons.event_repeat_outlined,
    'Kayıtlarını ve planını bir arada gör.',
    [
      'Önceki dönemden kalan gün sayısını biliniyorsa oruç günlüğüne ekle.',
      'Takvimden tutmak istediğin günü planla.',
      'Tuttuğunda günün durumunu kaza olarak kaydet.',
      'Kaza, fidye ve kefaret hakkındaki dinî sorular için kaynağı aç.',
    ],
    board,
    tags: 'kefaret fidye oruç kaçırdım',
  ),
  Lesson(
    'Hac hazırlığı',
    'Hac ve umre',
    Icons.luggage_outlined,
    'Yola çıkmadan önce hazırlıklarını tamamla.',
    [
      'Başvuru ve yolculuk takvimini yetkili kaynaktan kontrol et.',
      'Kimlik, rezervasyonlar ve grup iletişim bilgilerini hazırla.',
      'İhram, Arafat vakfesi ve ziyaret tavafı için yetkili rehberin planını incele.',
    ],
    pilgrimage,
  ),
  Lesson(
    'Umre adımları',
    'Hac ve umre',
    Icons.mosque_outlined,
    'Rehberinle birlikte takip edebileceğin ana duraklar.',
    [
      'İhram ve mîkat hazırlığını rehberinle planla.',
      'Tavaf ve Safâ–Merve arasında sa‘y adımlarını kaynaktan incele.',
      'İhramdan çıkış ve ziyaret programına ilişkin ayrıntıları kafile rehberinden öğren.',
    ],
    pilgrimage,
  ),
  Lesson(
    'Nikâh ve aile',
    'Hayat',
    Icons.favorite_outline,
    'Nikâh hazırlığı ve aile hayatı için kaynaklara ulaş.',
    [
      'Resmî işlemler için belediyenin veya ilgili makamın şartlarını öğren.',
      'Dinî sorular için yetkili kuruma danış.',
      'Davet, tarih ve aileye iletilecek bilgileri not et.',
    ],
    board,
    tags: 'evlilik düğün nikah',
  ),
  Lesson(
    'Yeni doğan ve aile',
    'Hayat',
    Icons.child_friendly_outlined,
    'Ailenin ilk günlerine eşlik eden kaynaklar.',
    [
      'İsim ve ziyaretlerle ilgili aile notlarını oluştur.',
      'Yeni doğan için dua, isim ve akîka konularını kaynaktan incele.',
    ],
    board,
    tags: 'bebek çocuk isim akika',
  ),
  Lesson(
    'Cenaze ve taziye',
    'Hayat',
    Icons.volunteer_activism_outlined,
    'Bir yakınını kaybettiğinde ilk adımları tek ekranda bul.',
    [
      'Yakınların ve belediyenin cenaze hizmetleriyle iletişime geç.',
      'Namaz ve defin saati kesinleşince ilgili kişilere duyur.',
      'Cenaze namazı ve taziye adabı hakkında yetkili kaynağı aç.',
    ],
    board,
    tags: 'yakınımı kaybettim vefat öldü yas defin cenaze namazı',
  ),
  Lesson(
    'Yolculukta ibadet',
    'Hayat',
    Icons.travel_explore,
    'Seyahat için konumunu ve hatırlatıcılarını hazırla.',
    [
      'Gideceğin şehre geç ve yerel vakitleri kontrol et.',
      'Yakındaki cami ve mescitleri haritadan aç.',
      'Seferilik ve vakitlerle ilgili görüşleri kaynaktan incele.',
    ],
    board,
  ),
  Lesson(
    'Zekât, fitre ve sadaka',
    'Dayanışma',
    Icons.volunteer_activism_outlined,
    'Hazırlık tarihini ve yaptığın yardımları kişisel olarak takip et.',
    [
      'Zekâtla ilgili durumunu yetkili kaynak üzerinden değerlendir.',
      'Vereceğin tutarı ve hedef tarihi kendin belirleyip kaydet.',
      'Fitre ve diğer yardımlar için ilgilendiğin kuruluşun resmî adresini kontrol et.',
    ],
    board,
    tags: 'bağış fitre zekat gönüllülük sadaka',
  ),
  Lesson(
    'Bir iyilik günü',
    'Çocuklar',
    Icons.auto_stories_outlined,
    'Küçük bir paylaşım hikâyesi.',
    [
      'Zeynep, evden çıkarken çantasına iki mandalina koydu.',
      'Teneffüste arkadaşı beslenme çantasını evde unuttuğunu söyledi.',
      'Zeynep mandalinalarından birini ona uzattı. İkisi de gülümsedi.',
      'Eve döndüğünde annesiyle, ertesi gün kimi sevindirebileceklerini konuştular.',
      'Birlikte düşünelim. Yarın sen kimin için küçük bir iyilik yapabilirsin?',
    ],
    childPortal,
    tags: 'hikaye sesli hikâye çocuk',
  ),
  Lesson(
    'İlk oruç hatıram',
    'Çocuklar',
    Icons.auto_stories_outlined,
    'Bir aile sahuru ve küçük bir hatıra.',
    [
      'Kerem, sahurda büyüklerinin hazırladığı sofraya oturdu.',
      'Akşam ailesine gün boyunca neler hissettiğini anlattı.',
      'Babası birlikte bugünün tarihini ve en güzel anı yazmayı önerdi.',
      'Ailene sor. Senin hatıra kartına hangi anı yazalım?',
    ],
    childPortal,
    tags: 'çocuk oruç hatıra hikaye',
  ),
];

class Dua {
  const Dua(
    this.title,
    this.category,
    this.arabic,
    this.reading,
    this.meaning,
    this.surah,
    this.verse, {
    this.lastVerse,
  });
  final String title;
  final String category;
  final String arabic;
  final String reading;
  final String meaning;
  final int surah;
  final int verse;
  final int? lastVerse;
}

const duas = [
  Dua(
    'Dünyada ve ahirette iyilik',
    'Günlük',
    'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
    'Rabbenâ âtinâ fi’d-dünyâ haseneten ve fi’l-âhireti haseneten ve kınâ azâbe’n-nâr.',
    'Rabbimiz, bize dünyada iyilik, ahirette de iyilik ver ve bizi ateşin azabından koru.',
    2,
    201,
  ),
  Dua(
    'Sabah ve akşam · Felak',
    'Sabah ve akşam',
    'قُلْ أَعُوذُ بِرَبِّ الْفَلَقِ',
    'Kul eûzü bi-rabbi’l-felak.',
    'De ki: Sabahın Rabbine sığınırım. Surenin tamamını okumak için Kur’an bölümünü aç.',
    113,
    1,
    lastVerse: 5,
  ),
  Dua(
    'Uyku öncesi · Nâs',
    'Uyku',
    'قُلْ أَعُوذُ بِرَبِّ النَّاسِ',
    'Kul eûzü bi-rabbi’n-nâs.',
    'De ki: İnsanların Rabbine sığınırım. Surenin tamamını okumak için Kur’an bölümünü aç.',
    114,
    1,
    lastVerse: 6,
  ),
  Dua(
    'Yolculuğa çıkarken',
    'Yolculuk',
    'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَٰذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ',
    'Sübhânellezî sehhara lenâ hâzâ ve mâ künnâ lehû mukrinîn.',
    'Bunu bize boyun eğdiren Allah her türlü eksiklikten uzaktır. Biz ona kendi gücümüzle güç yetiremezdik.',
    43,
    13,
  ),
  Dua(
    'Zor zamanlarda',
    'Zor zamanlar',
    'أَنِّي مَسَّنِيَ الضُّرُّ وَأَنْتَ أَرْحَمُ الرَّاحِمِينَ',
    'Ennî messeniyed-durru ve ente erhamü’r-râhimîn.',
    'Bana sıkıntı dokundu. Sen merhametlilerin en merhametlisisin.',
    21,
    83,
  ),
  Dua(
    'Bilgimi artır',
    'Öğrenme',
    'رَبِّ زِدْنِي عِلْمًا',
    'Rabbi zidnî ilmâ.',
    'Rabbim, bilgimi artır.',
    20,
    114,
  ),
  Dua(
    'Anne ve babam için',
    'Aile',
    'رَبِّ ارْحَمْهُمَا كَمَا رَبَّيَانِي صَغِيرًا',
    'Rabbi’rhamhümâ kemâ rabbeyânî sağîrâ.',
    'Rabbim, küçükken beni yetiştirdikleri gibi sen de onlara merhamet et.',
    17,
    24,
  ),
];
