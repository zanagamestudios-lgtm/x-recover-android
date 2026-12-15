/// Turkish key → (English, Kurdish Kurmancî): backup job log, gallery and
/// the HTML pages written into backups.
const jobStrings = <String, (String, String)>{
  'İptal istendi…': ('Cancelling…', 'Tê betalkirin…'),
  'Hazırlanıyor…': ('Preparing…', 'Tê amadekirin…'),
  'Hedef: {path} ({device})': ('Destination: {path} ({device})', 'Armanc: {path} ({device})'),
  'Galeri okunuyor…': ('Reading the gallery…', 'Galerî tê xwendin…'),
  'Kitaplıkta {photos} fotoğraf, {videos} video ({albums} albüm).': (
    'Library: {photos} {photos|photo|photos}, {videos} {videos|video|videos} ({albums} {albums|album|albums}).',
    'Di pirtûkxaneyê de {photos} wêne, {videos} vîdeo ({albums} albûm).'
  ),
  'Fotoğraf ve videolar kopyalanıyor…': ('Copying photos and videos…', 'Wêne û vîdeo tên kopîkirin…'),
  'Albümler düzenleniyor…': ('Arranging albums…', 'Albûm tên rêzkirin…'),
  'Yeni fotoğraf veya video yok ({skipped} dosya zaten yedekli).': (
    'No new photos or videos ({skipped} {skipped|file is|files are} already backed up).',
    'Wêne an vîdeoyên nû tune ne ({skipped} pel berê hatine paşkopîkirin).'
  ),
  '{n} yeni dosya kopyalanacak, {skipped} dosya zaten yedekli.': (
    '{n} new {n|file|files} to copy, {skipped} already backed up.',
    '{n} pelên nû dê bên kopîkirin, {skipped} pel berê hatine paşkopîkirin.'
  ),
  'Hata: {error}': ('Error: {error}', 'Çewtî: {error}'),
  'Fotoğraf ve videolar tamam: {n} yeni dosya, {size}.': (
    'Photos and videos done: {n} new {n|file|files}, {size}.',
    'Wêne û vîdeo qediyan: {n} pelên nû, {size}.'
  ),
  'Ortalama hız {speed} MB/sn: bu, USB 2.0 bağlantının sınırı (~40 MB/sn). Telefon USB 3 destekliyorsa USB 3 (5/10 Gbps) kablo ve bilgisayarın USB 3 / USB-C portu daha hızlıdır.':
      (
    'Average speed {speed} MB/s: this is the limit of a USB 2.0 connection (~40 MB/s). If the phone supports USB 3, a USB 3 (5/10 Gbps) cable and a USB 3 / USB-C port on the computer are faster.',
    'Leza navîn {speed} MB/ç: ev sînorê girêdana USB 2.0 ye (~40 MB/ç). Heke telefon USB 3 piştgirî dike, kabloyeke USB 3 (5/10 Gbps) û porta USB 3 / USB-C ya komputerê bileztir in.'
  ),
  '{n} uygulama bulundu.': ('Found {n} {n|app|apps}.', '{n} sepan hatin dîtin.'),
  'Uygulamalar yedekleniyor…': ('Backing up apps…', 'Sepan tên paşkopîkirin…'),
  'Hata: {package} yedeklenemedi.': ('Error: {package} could not be backed up.', 'Çewtî: {package} nehat paşkopîkirin.'),
  'Uygulamalar tamam: {n} APK paketi.': ('Apps done: {n} APK {n|package|packages}.', 'Sepan qediyan: {n} pakêtên APK.'),
  'Özet yazılıyor…': ('Writing summary…', 'Kurte tê nivîsandin…'),
  'Bitti. {n} yeni fotoğraf/video, toplam {size} aktarıldı.': (
    'Done. {n} new {n|photo/video|photos/videos}, {size} transferred in total.',
    'Qediya. {n} wêne/vîdeoyên nû, bi tevahî {size} hatin veguhestin.'
  ),
  'İptal edildi. Kopyalananlar korundu.': ('Cancelled. Files already copied were kept.', 'Hate betalkirin. Pelên kopîkirî hatin parastin.'),
  // HTML pages inside the backup folder
  '{n} öğe · {albums} albüm': ('{n} {n|item|items} · {albums} {albums|album|albums}', '{n} hêman · {albums} albûm'),
  'Fotoğraf ve video': ('Photos and videos', 'Wêne û vîdeo'),
  'Uygulama (APK)': ('Apps (APK)', 'Sepan (APK)'),
  'Uygulamalar': ('Apps', 'Sepan'),
  'Paket': ('Package', 'Pakêt'),
  'Sürüm kodu': ('Version code', 'Koda guhertoyê'),
  'Boyut': ('Size', 'Mezinahî'),
  'Dosyalar': ('Files', 'Pel'),
  // File names of screenshots and screen recordings (Pictures\X Recover)
  'Ekran Görüntüsü': ('Screenshot', 'Wêneya Dîmenderê'),
  'Ekran Kaydı': ('Screen Recording', 'Tomara Dîmenderê'),
  // Gallery (backup browser)
  'Kitaplık': ('Library', 'Pirtûkxane'),
  'Tümü': ('All', 'Hemû'),
  'Albümler': ('Albums', 'Albûm'),
  'Ortam Türleri': ('Media Types', 'Cureyên Medyayê'),
  'Fotoğraflar': ('Photos', 'Wêne'),
  'Videolar': ('Videos', 'Vîdeo'),
  'Ekran Görüntüleri': ('Screenshots', 'Wêneyên Dîmenderê'),
  'Ekran Kayıtları': ('Screen Recordings', 'Tomarên Dîmenderê'),
  'Favoriler': ('Favorites', 'Bijare'),
  'Hareketli (GIF)': ('Animated (GIF)', 'Livok (GIF)'),
  '{title} · {n} öğe': ('{title} · {n} {n|item|items}', '{title} · {n} hêman'),
  'Küçük resim boyutu': ('Thumbnail size', 'Mezinahiya wêneyên biçûk'),
  'Bu yedekte fotoğraf yok': ('No photos in this backup', 'Di vê paşkopiyê de wêne tune ne'),
};
