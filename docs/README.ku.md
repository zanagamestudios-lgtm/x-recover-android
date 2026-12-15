<p align="center">
  <img src="../assets/logo.png" width="96" alt="Logoya X Recover Android">
</p>

<h1 align="center">X Recover Android</h1>

<p align="center">
  Telefona xwe ya Androidê bi USBê li ser komputera xwe ya Windowsê paşkopî bike: wêne, vîdeo û sepan. Telefonê ji sermaseyê bi kar bîne.
</p>

<p align="center">
  <a href="../README.md">English</a> · <a href="README.tr.md">Türkçe</a> · <b>Kurdî (Kurmancî)</b>
</p>

<p align="center">
  <a href="https://github.com/zanagamestudios-lgtm/x-recover-android/releases/latest"><b>⬇ Ji bo Windowsê daxe</b></a>
</p>

![Nêrîna giştî](screenshots/ku-overview.png)

## Taybetmendî

- **Panela amûrê**: model, guhertoya Androidê, patcha ewlehiyê, bîrgeh, asta pîlê, tenduristî û germahiya wê, RAM.
  Rêberek gav bi gav ji bo vekirina debugkirina USBê.
- **Paşkopiya wêne û vîdeoyan** ku rêzkirina telefonê diparêze:
  - `Wêne/Hemû`: hemû wêne û vîdeo li cihekî, bi dîrokên xwe yên orîjînal;
  - `Wêne/Albûm/<albûm>`: ji bo her albûmê peldankek (NTFS hard link, cihê zêde nagire);
  - `Wêne/Cureyên Medyayê/…`: Vîdeo, Wêneyên Dîmenderê, Tomarên Dîmenderê, Bijare, Livok (GIF).
- **Zêdebûnî û bilez**: tenê pelên nû tên kopîkirin; çend `adb pull` bi hev re dixebitin.
  Dema paşkopî dewam dike, komputer naçe xewê.
- Li paşkopiyan di galeriya hundirîn de an jî di geroka xwe de **binêre** (`index.html`, `Wêne/Wêne.html`).
- **Sepan**: sepanên sazkirî bi mezinahiya sepan/dane/cacheyê bibîne û pelên wan ên APK paşkopî bike
  (split APK jî tê de).
- **Vegerandin**: albûman vegerîne telefonê (`Pictures/X Recover/<albûm>`, di Galerîyê de bi dîrokên xwe yên
  orîjînal xuya dibin) û sepanan ji APKyên wan ji nû ve saz bike. Daneyên sepanan ne tê de ne.
- **Dîmendera zindî** (scrcpy): telefonê bi mişk û klavyeyê bibîne û bi kar bîne; Paş / Destpêk / Sepanên dawî,
  bişkokên deng û hêzê, wêneya dîmenderê û tomara dîmenderê. Dîmendera zindî dikare bibe paceyeke cuda ya ku
  mezinahiya wê tê guhertin, û bi `Ctrl+Shift+L` vedigere panelê.
- **Sê ziman**: English, Türkçe û Kurdî (Kurmancî). Kengî bixwazî zimên ji binê kêleka çepê biguherîne.
  Navên peldankên paşkopiyê bi wî zimanî ne ku telefon cara yekem pê hate paşkopîkirin; paşkopiyên kevn
  dixebitin.
- **Rengê ronî û tarî**, li gorî Windowsê.

## Wêneyên dîmenderê

| Sepan | Paşkopî dewam dike |
|---|---|
| ![Sepan](screenshots/ku-apps.png) | ![Paşkopî dewam dike](screenshots/ku-progress.png) |
| **Paşkopî bike** | **Paşkopiyên min** |
| ![Paşkopî bike](screenshots/ku-backup.png) | ![Paşkopiyên min](screenshots/ku-library.png) |

Di hemû wêneyên dîmenderê de daneyên demoyê yên çêkirî hatine bikaranîn (binêre [Moda demoyê](#moda-demoyê)).

## Pêdivî

- Windows 10 an 11, 64-bit.
- Telefoneke Androidê ku **debugkirina USBê** lê vekirî ye (Mîheng → Derbarê telefonê → 7 caran li ser
  *Hejmara avakirinê* bitikîne → Vebijarkên pêşdebiran → Debugkirina USBê). Li ser telefonê pirsa
  “Destûr bide debugkirina USBê?” qebûl bike.
- Kabloyeke USB ya ku daneyan diguhezîne. Port û kabloya USB 3 ji USB 2 gelekî bileztir in.

## Sazkirin

Ji rûpela [Releases](https://github.com/zanagamestudios-lgtm/x-recover-android/releases/latest) pela
`XRecoverAndroid-<guherto>-Setup.exe` daxe û bixebitîne. Tenê ji bo bikarhênerê niha tê sazkirin, destûra
rêvebir naxwaze. `adb`, servera scrcpy û decodera FFmpeg tê de ne; ne hewce ye tiştekî din saz bikî.

> Ji ber ku pela sazkirinê ne bi kodê îmzekirî ye, dibe ku Windows SmartScreen hişyariyê nîşan bide.
> *Agahiyên zêdetir → Dîsa jî bixebitîne* hilbijêre.

## Ji çavkaniyê avakirin

Pêdivî: [Flutter](https://docs.flutter.dev/get-started/install/windows) (kanala stable), Visual Studio 2022 Build
Tools bi *Desktop development with C++*, û Android SDK Platform-Tools (ji bo `adb`).
Ji ber ku pêvekên Flutterê nayên bikaranîn, Moda Pêşdebiran a Windowsê ne hewce ye.

```powershell
git clone https://github.com/zanagamestudios-lgtm/x-recover-android.git
cd x-recover-android
powershell -File tools\fetch_adb.ps1      # adb ji Android SDK kopî dike windows\adb
powershell -File tools\fetch_scrcpy.ps1   # scrcpy 5.0.1 dadixe (bi SHA-256 kontrolkirî) û dixe windows\scrcpy
flutter test
flutter build windows --release           # → build\windows\x64\runner\Release
```

`fetch_adb.ps1` li SDKyê di `%ANDROID_HOME%`, `%ANDROID_SDK_ROOT%`, `%LOCALAPPDATA%\Android\Sdk` û
`%USERPROFILE%\Android\Sdk` de digere; an jî tu dikarî `-Source <peldanka platform-tools>` bidî.

Pela sazkirinê ([Inno Setup 6](https://jrsoftware.org/isinfo.php)):

```powershell
ISCC installer\XRecoverAndroid.iss        # → dist\XRecoverAndroid-<guherto>-Setup.exe
```

Peldanka `macos/` projeya standard a Flutterê ya macOSê ye. Di kodê de hin rêyên macOSê hene, lê avakirina
macOSê **nehatiye ceribandin** û guhertoyeke macOSê nayê weşandin.

## Moda demoyê

Moda demoyê sepanê bi daneyên çêkirî nîşan dide. Bi telefonê ve girê nade; mîheng û pelên te naxwîne û
naguherîne. Wêneyên dîmenderê yên vê rûpelê bi vê modê hatin girtin.

```powershell
XRecoverAndroid.exe --demo --page=overview --theme=dark --lang=ku --phone=tools\demo\phone-ku.png
```

| Vebijark | Nirx |
|---|---|
| `--page` | `overview`, `apps`, `backup`, `progress`, `library`, `restore` |
| `--theme` | `dark`, `light` |
| `--lang` | `en`, `tr`, `ku` |
| `--phone` | PNGyek ku wek dîmendera telefonê tê nîşandan (`python tools\demo\make_phone.py ku` yekê xêz dike) |
| `--shot` | piştî 2,5 çirkeyan PNGya paceyê li vê rêyê tomar dike û digire |

## Nepenî

- Her tişt li ser komputera te dimîne. Di sepanê de **telemetrî, hesab, reklam û gihîştina înternetê tune ye**.
  Ew tenê bi rêya `adb` bi telefonê re, û bi rêya navnîşana herêmî (`127.0.0.1`) bi servera scrcpy re diaxive.
- Paşkopî tenê di wê peldankê de tên nivîsandin ku tu hilbijêrî. Wêne û tomarên dîmenderê diçin
  `%USERPROFILE%\Pictures\X Recover`.
- Mîheng (peldanka paşkopiyê, ziman, paşkopiya xweber dema girêdanê) di
  `%APPDATA%\X Recover Android\settings.json` de tên tomarkirin.
- Di her paşkopiyê de pelek biçûk a `.xrecover\meta.json` heye ku modela telefonê, guhertoya Androidê û hejmara
  rêzê tê de ye, da ku paşkopiyên telefonên cuda ji hev bên naskirin. Ew di peldanka paşkopiyê de dimîne.

## Beşdarî

Raporên çewtiyan, sererastkirinên wergerê û pull request bi kêfxweşî tên pêşwazîkirin. Ji bo guhertinên mezin,
berê [issue](https://github.com/zanagamestudios-lgtm/x-recover-android/issues) veke. Berî şandina pull requestê
`flutter analyze` û `flutter test` bixebitîne; `test/l10n_test.dart` kontrol dike ku her nivîsa xuya werger
îngilîzî û kurdî heye.

## Lîsans

Mafê kopîkirinê © 2026 Zana Game Studios.

X Recover Android bi **[PolyForm Noncommercial License 1.0.0](../LICENSE.md)** tê weşandin.

- ✅ Tu dikarî wê ji bo her armanceke **ne bazirganî** bi kar bînî, kopî bikî, biguherînî û parve bikî: bikaranîna
  kesane, xwendin, lêkolîn, projeyên hobiyê; û ji hêla xêrxwazî, dibistan, saziyên lêkolîna giştî, tenduristî û
  dewletê ve.
- ❌ **Bikaranîna bazirganî qedexe ye**: wek nimûne firotin, xistina nav berhem an xizmeteke bi pere, an jî
  bikaranîna wê di karsaziyekê de ji bo qezenckirina pere. Ji bo lîsanseke bazirganî issueyekê veke.
- Dema parve dikî, lîsansê û rêza `Required Notice` ya di `LICENSE.md` de jî tê de bike.

Ji ber ku bikaranîna bazirganî sînorkirî ye, ev lîsans ne lîsanseke “çavkaniya vekirî” ya ku OSI pejirandiye,
lê lîsanseke *çavkanî-xuya* (source-available) ye. Nivîsa girêdayî bi îngilîzî [LICENSE.md](../LICENSE.md) ye.

Pêkhateyên aliyê sêyem ên di pakêtê de (adb, scrcpy-server, FFmpeg, dav1d, Flutter) lîsansên xwe diparêzin;
binêre [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md). Android marqeyeke bazirganî ya Google LLC ye. Ev
proje bi Google, Genymobile an hilberînerekî telefonê ve ne girêdayî ye.
