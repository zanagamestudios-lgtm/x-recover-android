/// Turkish key → (English, Kurdish Kurmancî).
const serviceStrings = <String, (String, String)>{
  // app_model.dart — sidebar sections and groups
  'Genel Bakış': ('Overview', 'Nêrîna giştî'),
  'Cihaz': ('Device', 'Amûr'),
  'Uygulamalar': ('Apps', 'Sepan'),
  'Yedekle': ('Back Up', 'Paşkopî bike'),
  'Yedekleme': ('Backup', 'Paşkopî'),
  'Yedeklerim': ('My Backups', 'Paşkopiyên min'),
  'Geri Yükle': ('Restore', 'Vegerîne'),

  // fs_utils.dart — durations
  '{h} sa {m} dk': ('{h} h {m} min', '{h} s {m} xl'),
  '{m} dk {s} sn': ('{m} min {s} s', '{m} xl {s} ç'),
  '{s} sn': ('{s} s', '{s} ç'),

  // adb.dart
  'adb çalıştırılamadı: {e}': ('Could not run adb: {e}', 'adb nehat xebitandin: {e}'),

  // platform.dart — folder picker
  'Klasör seçin': ('Choose a folder', 'Peldankekê hilbijêre'),
  'Bu klasörü kullan': ('Use this folder', 'Vê peldankê bi kar bîne'),

  // restore.dart — restore log
  '“{name}” gönderiliyor…': ('Sending “{name}”…', '“{name}” tê şandin…'),
  'Hata: {name} — {err}': ('Error: {name} — {err}', 'Çewtî: {name} — {err}'),
  '“{name}” tamam ({summary}).': ('“{name}” done ({summary}).', '“{name}” qediya ({summary}).'),
  '“{name}” tamam.': ('“{name}” done.', '“{name}” qediya.'),
  'Galeri yenileniyor…': ('Refreshing the gallery…', 'Galerî tê nûkirin…'),
  '{pkg} yükleniyor…': ('Installing {pkg}…', '{pkg} tê sazkirin…'),
  '{pkg} yüklendi.': ('{pkg} installed.', '{pkg} hate sazkirin.'),

  // live_screen.dart — notices
  'Boş görüntü': ('Empty image', 'Wêneya vala'),
  'Ekran görüntüsü kaydedildi': ('Screenshot saved', 'Wêneya dîmenderê hate tomarkirin'),
  'Ekran görüntüsü alınamadı': ('Could not take a screenshot', 'Wêneya dîmenderê nehat girtin'),
  'Ekran kaydı kaydedildi': ('Screen recording saved', 'Tomara dîmenderê hate tomarkirin'),
  'Ekran kaydı alınamadı': ('Could not save the screen recording', 'Tomara dîmenderê nehat girtin'),

  // scrcpy.dart — live screen connection errors
  'scrcpy sunucusu bulunamadı: {path}': ('scrcpy server not found: {path}', 'Servera scrcpy nehat dîtin: {path}'),
  'Sunucu telefona kopyalanamadı: {err}': (
    'Could not copy the server to the phone: {err}',
    'Server li telefonê nehat kopîkirin: {err}'
  ),
  'adb forward başarısız: {err}': ('adb forward failed: {err}', 'adb forward bi ser neket: {err}'),
  'Telefondaki ekran sunucusu kapandı': (
    'The screen server on the phone stopped',
    'Servera dîmenderê ya li telefonê girtî bû'
  ),
  'Ekran sunucusu başlatılamadı': ('Could not start the screen server', 'Servera dîmenderê nehat destpêkirin'),
  'Telefona bağlanılamadı (zaman aşımı)': (
    'Could not connect to the phone (timed out)',
    'Girêdana bi telefonê re çênebû (dem derbas bû)'
  ),
  'Beklenmeyen video biçimi': ('Unexpected video format', 'Formata vîdeoyê ya nepayî'),
  'Beklenmeyen video akışı': ('Unexpected video stream', 'Herikîna vîdeoyê ya nepayî'),
  'Bağlantı kesildi': ('Connection lost', 'Girêdan qut bû'),

  // video_decoder.dart
  'Video çözücü yüklenemedi: {e}': ('Could not load the video decoder: {e}', 'Dekodera vîdeoyê nehat barkirin: {e}'),
  'H.264 çözücü bulunamadı': ('H.264 decoder not found', 'Dekodera H.264 nehat dîtin'),
  'avcodec_open2 başarısız': ('avcodec_open2 failed', 'avcodec_open2 bi ser neket'),
};
