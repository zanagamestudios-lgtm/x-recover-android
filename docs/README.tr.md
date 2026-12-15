<p align="center">
  <img src="../assets/logo.png" width="96" alt="X Recover Android logosu">
</p>

<h1 align="center">X Recover Android</h1>

<p align="center">
  Android telefonunuzu USB ile Windows bilgisayarınıza yedekleyin: fotoğraflar, videolar ve uygulamalar. Telefonu masaüstünden kullanın.
</p>

<p align="center">
  <a href="../README.md">English</a> · <b>Türkçe</b> · <a href="README.ku.md">Kurdî (Kurmancî)</a>
</p>

<p align="center">
  <a href="https://github.com/zanagamestudios-lgtm/x-recover-android/releases/latest"><b>⬇ Windows için indir</b></a>
</p>

![Genel Bakış](screenshots/tr-overview.png)

## Özellikler

- **Cihaz paneli**: model, Android sürümü, güvenlik yaması, depolama, pil seviyesi, sağlığı ve sıcaklığı, RAM.
  USB hata ayıklamasını açmak için adım adım rehber.
- Telefonun kendi düzenini koruyan **fotoğraf ve video yedeği**:
  - `Fotoğraflar/Tümü`: tüm fotoğraf ve videolar tek yerde, orijinal tarihleriyle;
  - `Fotoğraflar/Albümler/<albüm>`: her albüm ayrı klasörde (NTFS hard link, ek disk alanı kaplamaz);
  - `Fotoğraflar/Ortam Türleri/…`: Videolar, Ekran Görüntüleri, Ekran Kayıtları, Favoriler, Hareketli (GIF).
- **Artımlı ve hızlı**: yalnızca yeni dosyalar kopyalanır, birden çok `adb pull` aynı anda çalışır.
  Yedekleme sürerken bilgisayar uyku moduna geçmez.
- Yedeklere yerleşik galeriden ya da tarayıcıdan **göz atın** (`index.html`, `Fotoğraflar/Fotoğraflar.html`).
- **Uygulamalar**: yüklü uygulamaları uygulama/veri/önbellek boyutlarıyla listeleyin, APK dosyalarını yedekleyin
  (split APK'lar dahil).
- **Geri yükleme**: albümleri telefona geri gönderin (`Pictures/X Recover/<albüm>`, Galeri'de orijinal tarihleriyle
  görünür) ve uygulamaları APK'larından yeniden kurun. Uygulama verileri dahil değildir.
- **Canlı ekran** (scrcpy): telefonu fare ve klavyeyle görün ve kullanın; Geri / Ana ekran / Son uygulamalar,
  ses ve güç tuşları, ekran görüntüsü ve ekran kaydı. Canlı ekran ayrı, boyutlandırılabilir bir pencereye
  alınabilir ve `Ctrl+Shift+L` ile panele geri döner.
- **Üç dil**: English, Türkçe ve Kurdî (Kurmancî). Dili istediğiniz an kenar çubuğunun altından değiştirin.
  Yedek klasör adları, telefon ilk kez yedeklenirken kullanılan dilde olur; eski yedekler çalışmaya devam eder.
- Windows'a uyan **açık ve koyu tema**.

## Ekran görüntüleri

| Uygulamalar | Yedekleme sürüyor |
|---|---|
| ![Uygulamalar](screenshots/tr-apps.png) | ![Yedekleme sürüyor](screenshots/tr-progress.png) |
| **Yedekle** | **Yedeklerim** |
| ![Yedekle](screenshots/tr-backup.png) | ![Yedeklerim](screenshots/tr-library.png) |

Tüm ekran görüntülerinde uydurma demo verisi kullanılmıştır (bkz. [Demo modu](#demo-modu)).

## Gereksinimler

- Windows 10 veya 11, 64 bit.
- **USB hata ayıklaması** açık bir Android telefon (Ayarlar → Telefon hakkında → *Yapım numarası*na 7 kez dokunun →
  Geliştirici seçenekleri → USB hata ayıklaması). Telefonda çıkan “USB hata ayıklamasına izin verilsin mi?”
  sorusunu onaylayın.
- Veri aktarabilen bir USB kablo. USB 3 bağlantı noktası ve kablo, USB 2'den çok daha hızlıdır.

## Kurulum

[Releases](https://github.com/zanagamestudios-lgtm/x-recover-android/releases/latest) sayfasından
`XRecoverAndroid-<sürüm>-Setup.exe` dosyasını indirip çalıştırın. Yalnızca geçerli kullanıcıya kurulur, yönetici
izni gerekmez. `adb`, scrcpy sunucusu ve FFmpeg çözücü içindedir; başka bir şey kurmanız gerekmez.

> Kurulum dosyası kod imzalı olmadığı için Windows SmartScreen uyarı gösterebilir. *Ek bilgi → Yine de çalıştır*'ı seçin.

## Kaynaktan derleme

Gerekenler: [Flutter](https://docs.flutter.dev/get-started/install/windows) (stable kanal), *C++ ile masaüstü
geliştirme* iş yükü kurulu Visual Studio 2022 Build Tools ve Android SDK Platform-Tools (`adb` için).
Flutter eklentisi kullanılmadığından Windows Geliştirici Modu gerekmez.

```powershell
git clone https://github.com/zanagamestudios-lgtm/x-recover-android.git
cd x-recover-android
powershell -File tools\fetch_adb.ps1      # adb'yi Android SDK'dan windows\adb altına kopyalar
powershell -File tools\fetch_scrcpy.ps1   # scrcpy 5.0.1'i indirir (SHA-256 doğrulamalı), windows\scrcpy altına koyar
flutter test
flutter build windows --release           # → build\windows\x64\runner\Release
```

`fetch_adb.ps1`, SDK'yı `%ANDROID_HOME%`, `%ANDROID_SDK_ROOT%`, `%LOCALAPPDATA%\Android\Sdk` ve
`%USERPROFILE%\Android\Sdk` içinde arar; isterseniz `-Source <platform-tools klasörü>` verebilirsiniz.

Kurulum dosyası ([Inno Setup 6](https://jrsoftware.org/isinfo.php)):

```powershell
ISCC installer\XRecoverAndroid.iss        # → dist\XRecoverAndroid-<sürüm>-Setup.exe
```

`macos/` klasörü standart Flutter macOS projesidir. Kodda bazı macOS yolları var, ancak macOS derlemesi
**test edilmedi** ve macOS sürümü yayınlanmıyor.

## Demo modu

Demo modu, uygulamayı uydurma verilerle gösterir. Telefona bağlanmaz; ayarlarınızı ve dosyalarınızı okumaz,
değiştirmez. Bu sayfadaki ekran görüntüleri bu modla alındı.

```powershell
XRecoverAndroid.exe --demo --page=overview --theme=dark --lang=tr --phone=tools\demo\phone-tr.png
```

| Seçenek | Değerler |
|---|---|
| `--page` | `overview`, `apps`, `backup`, `progress`, `library`, `restore` |
| `--theme` | `dark`, `light` |
| `--lang` | `en`, `tr`, `ku` |
| `--phone` | telefon ekranında gösterilecek PNG (`python tools\demo\make_phone.py tr` bir tane çizer) |
| `--shot` | 2,5 sn sonra pencerenin PNG'sini bu yola kaydeder ve kapanır |

## Gizlilik

- Her şey bilgisayarınızda kalır. Uygulamada **telemetri, hesap, reklam ve internet erişimi yoktur**. Telefonla
  yalnızca `adb` üzerinden, scrcpy sunucusuyla da yerel geri döngü adresi (`127.0.0.1`) üzerinden konuşur.
- Yedekler yalnızca seçtiğiniz klasöre yazılır. Ekran görüntüleri ve ekran kayıtları
  `%USERPROFILE%\Pictures\X Recover` klasörüne kaydedilir.
- Ayarlar (yedek klasörü, dil, bağlanınca otomatik yedekleme) `%APPDATA%\X Recover Android\settings.json`
  dosyasında tutulur.
- Her yedekte, farklı telefonların yedeklerini ayırt etmek için telefon modeli, Android sürümü ve seri numarasını
  içeren küçük bir `.xrecover\meta.json` dosyası bulunur. Bu dosya yedek klasörünüzde kalır.

## Katkı

Hata bildirimleri, çeviri düzeltmeleri ve pull request'ler memnuniyetle karşılanır. Büyük değişiklikler için önce bir
[issue](https://github.com/zanagamestudios-lgtm/x-recover-android/issues) açın. Pull request göndermeden önce
`flutter analyze` ve `flutter test` çalıştırın; `test/l10n_test.dart`, görünen her metnin İngilizce ve Kürtçe
çevirisi olduğunu denetler.

## Lisans

Telif hakkı © 2026 Zana Game Studios.

X Recover Android, **[PolyForm Noncommercial License 1.0.0](../LICENSE.md)** ile yayınlanır.

- ✅ **Ticari olmayan** her amaçla kullanabilir, kopyalayabilir, değiştirebilir ve paylaşabilirsiniz: kişisel
  kullanım, eğitim, araştırma, hobi projeleri; hayır kurumları, okullar, kamu araştırma, sağlık ve devlet kurumları.
- ❌ **Ticari kullanım yasaktır**: örneğin satmak, ücretli bir ürün ya da hizmete eklemek veya bir işletmede para
  kazanmak için kullanmak. Ticari lisans için bir issue açın.
- Paylaşırken lisansı ve `LICENSE.md` içindeki `Required Notice` satırını da ekleyin.

Ticari kullanım kısıtlı olduğu için bu lisans OSI onaylı bir “açık kaynak” lisansı değil, *kaynağı açık*
(source-available) bir lisanstır. Bağlayıcı metin İngilizce [LICENSE.md](../LICENSE.md) dosyasıdır.

Pakete dahil üçüncü taraf bileşenler (adb, scrcpy-server, FFmpeg, dav1d, Flutter) kendi lisanslarını korur; bkz.
[THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md). Android, Google LLC'nin ticari markasıdır. Bu proje Google,
Genymobile ya da herhangi bir telefon üreticisiyle bağlantılı değildir.
