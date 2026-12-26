# Musigame — Claude için proje devri

Bu dosya 26 Aralık 2026 tarihli V17 durumunu anlatıyor. Emre ile Türkçe konuş. Kodda, yorumlarda, teknik proje belgelerinde ve commit mesajlarında İngilizce kullan. Bu devir notu Türkçe tutuluyor. Aşağıdaki sonraki adımlar öneridir. Emre’nin güncel isteğini esas al.

## Önce çalışma alanını doğrula

```sh
git status -sb
git branch --show-current
git log -5 --oneline
```

- **Main’e asla push yapma.** Main üzerinde geliştirme yapma. Emre’nin kişisel dalı `emre`. Başka bir daldaysan mevcut değişiklikleri koru ve doğru çalışma alanını doğrula.
- Açıkça istenmedikçe push, PR veya merge yapma. Küçük, anlamlı yerel commit’ler kullan. Örnek commit mesajı `fix(game): preserve the safe lane during crystal rain`.
- Proje iki kişilik. İşe başlamadan ilgili issue’ları, arkadaşının güncel çalışmasını ve aynı dosyalardaki değişiklikleri kontrol et. Geçmişte boşta olması bugünkü görev durumunu göstermez. Doğrulayamadığın durumu belirt. Başkasının değişikliklerini silme veya üzerine yazma.
- Özel MP3’leri, kişisel yolları, kayıtları, yerel analiz dosyalarını, model ağırlıklarını, kimlik bilgilerini ve üretilen oyun paketlerini Git’e ekleme. Oyunda dağıtılan küçük risk ağacı ile kampanya kartları sürümlü proje varlıklarıdır.
- Devir öncesinde `emre`, yerel `origin/emre` referansının **12 commit ilerisindeydi**. Yeni bir klonda bu çalışmalar bulunmayabilir. `git log -1 --oneline 80a5f76` ile V17’yi doğrula. Eksikse önce Emre’nin mevcut yerel reposunu bul.

## Ne yapıyoruz?

AI in Games dersi için Lua ve LÖVE 11.5 ile müzikten otomatik bölüm üreten bir kaçış oyunu geliştiriyoruz. Ders demosunda hem oynanışın eğlenceli olması hem de AI kararlarının açıklanabilmesi önemli.

**Başarı ölçütü** oyuncunun daha ekrana bakmadan duyduğu bir vuruştan yaklaşan tehlikeyi tahmin edebilmesi. Yeni bir rock, pop, rap veya enstrümantal kayıt yüklendiğinde aynı sistem farklı kaçış kararları üretmeli. Oyuncu ses kapalıyken de görsel uyarılarla oynayabilmeli.

Emre’nin önceki sürümlerdeki başlıca eleştirileri şunlardı. Köşede beklemek işe yarıyordu. Saldırılar müzik görselleştiricisi gibi hissettiriyordu. Tek düşmanın sürekli ateş etmesi monotondu. Parry, kalkan ve dash kontrolleri öğrenmeyi zorlaştırıyordu. V17’nin insanlarla oynanış değerlendirmesi henüz yapılmadı.

### Korunacak tasarım kararları

- Tek ana oyun döngüsü var. Hareket WASD veya yön tuşlarıyla. Oyuncu hızı sabit, yakın geçiş puanı otomatik. Eski Survival, dash ve parry kodlarını ana moda geri taşıma.
- Oyun parçadan sürekli bir bölümü otomatik seçiyor. Sabit 60 saniye ve elle başlangıç seçimi kaldırıldı. Süre en fazla 300 saniye. Uzun bölümlerde kontrol noktasından devam edilebiliyor.
- Parçanın 1–5 yıldızlık genel zorluğunu, bölüm içinde yükselip düşen anlık baskıdan ayrı tut. Zirveler hızlı, sakin bölümler nefes aldırıcı olmalı.
- Hedef müzikal ilişki davulun saldırı zamanını, basın hareketi, vokal perdesinin koridoru ve tekrarlayan müzikal cümlenin tanıdık bir deseni belirlemesi. Bu ilişkilerin algılanabilirliği hâlâ sınanıyor.
- Şarkı adı, sanatçı, dosya yolu veya kayıt kimliğine göre özel saldırı yazma. Pilot listeleri yalnızca test seçimi için var. Aynı kayıt ve başlangıç koşullarında bölüm planı tekrarlanabilmeli. Oyuncuya tepki veren kararlar tur sırasında alınmalı.
- Neon sahneyi, okunabilir beyaz oyuncu çekirdeğini ve kehribar uyarıları koru. Yeni efektler güvenli yolu kapatmamalı. Mac’te işlev tuşlarına bağımlı kontroller ekleme.

## V17’yi çalıştır

Repo kökünde macOS komutu

```sh
/Applications/love.app/Contents/MacOS/love src/game
```

Diğer sistemlerde LÖVE kuruluysa `love src/game`. Hazır paket `../Musigame-17.love`, ekran görüntüsü `../Musigame-17-Preview.png`. Kod değişikliklerini denerken kaynak dizinini çalıştır. Eski paket kendiliğinden güncellenmez.

| Tuş | İşlev |
| --- | --- |
| Enter / N | Seçili parçayı başlat |
| T / B | 25 saniyelik öğretici / 14 aşamalı kampanya |
| H / O | Yerel kütüphane / ses dosyası aç |
| 1 / 2 / 3 | AI kararı ve risk / ritim / ses katmanları |
| 4 | Analiz kaynağı, vuruş, BPM, perde, baskı ve sıradaki saldırı |
| Esc / R | Duraklat veya geri dön / yeniden başlat |
| Enter | Kaybedilen uzun bölümde son kontrol noktasına dön |
| Ctrl+Enter | Tam ekran |

V17’de 6 can, 2 saniye hasar koruması, 1,3 saniye atış öncesi uyarı ve %25 daha geniş geçitler var. Normal mermi hızı en fazla 250, hedefli atış 350, oyuncu 430 birim/sn. Normalde bir saldırı grubu, nakarat, drop ve finalde iki grup etkin olabilir. Kehribar mayın 750 ms boyunca zararsızdır. Kristal yağmuru en fazla 18 sütun oluşturur.

## Kodda nereden başlamalı?

Önce [Music Run](docs/MUSIC_RUN.md), [README](README.md), [katkı kuralları](CONTRIBUTING.md) ve [CI](.github/workflows/checks.yml) dosyalarını oku. Eski belgelerde geçmiş prototiplere ait tuşlar ve hedefler bulunabilir. Çelişki olduğunda çalışan V17 akışını ve testleri doğrula.

| Dosya veya modül | Sorumluluk |
| --- | --- |
| `src/game/main.lua`, `front/menu.lua` | Giriş, ekranlar, klavye ve menü |
| `analysis/analyze.py`, `collection.py` | Demucs ile ses ayrıştırma, özellikler, yerel koleksiyon |
| `analysis/timeline.py` | İsteğe bağlı vuruş ve bölüm haritalarını ayrı V3 dosyalarına yazma |
| `src/game/music_run/controller.lua`, `worker.lua` | Parça açma, arka plan analizi, oynatma ve yeniden deneme |
| `timeline.lua`, `level.lua` | Harita doğrulama, bölüm seçimi, fazlar, motifler ve üç aday düzenin puanlanması |
| `runtime.lua`, `balance.lua` | Şarkı saatine göre simülasyon, güvenli rota kontrolü, hasar ve ortak denge sabitleri |
| `director.lua`, `risk.lua` | Son 15 saniyedeki davranış, kamp yapma, yön alışkanlığı, toparlanma ve isabet tahmini |
| `barrage.lua`, `impact.lua` | Mermi dağılımı, hedef kilidi, hareket ve vuruş anındaki davranış |
| `view.lua`, `barrage_view.lua`, `stage.lua`, `guide.lua` | HUD, uyarılar, sahne ve öğretici |
| `memory.lua`, `score.lua`, `campaign.lua` | Kontrol noktaları, puan, Flow ve kampanya |
| `analysis/train.py`, `scripts/simulate.lua`, `scripts/run_bot.lua` | Bot denemeleri, eğitim örnekleri ve karar ağacı |

Kısa Lua yolları `src/game/music_run/` altındadır. Zamanlar şarkının başından itibaren saniye cinsindendir. `warningTime` uyarı ve hedef kilidi, `launchTime` hareket başlangıcı, `impactTime` müzikal olaydır. Örneğin hedefli atış o anda kilitlenen noktadan geçer, mayın o anda açılır. Çizim, çarpışma ve rota tahmininin aynı hareket hesabını kullanmasını koru.

### AI ile ses analizini ayır

1. **Ses modelleri** kayıttan özellik çıkarır. Demucs davul, bas, vokal ve diğer sesleri ayırır. Beat This! vuruşları ve ölçü başlarını önerir. Yerel kayıtlarla bu modellerin ağırlıklarını yeniden eğitmedik.
2. **Bölüm üretici** bu verileri kullanarak desen, zaman ve yoğunluk seçer. Gerçek nakarat etiketi bulunmadığında Chorus gibi adlar enerji ve yerel cümlelerden yapılan tahmindir.
3. **Director** tur içindeki davranışı gözlemler. Kalıcı kişisel oyuncu modeli yok. V5 karar ağacı 55 girdiden bir grubun hasar verme olasılığını tahmin eder. Eğitim etiketi botun hasar alıp almamasıdır. Bu değer oyuncunun eğlence puanı değildir.
4. **Güvenlik kontrolü** olası kaçış yollarını tarar, gerekirse grubu seyreltir veya atlar. Uyarıdan sonra hedefi oyuncunun üzerine yeniden kilitleme.

## Yerel veri ve model durumu

- Kişisel kayıtlar `~/Music/Musigame` altında. Devir sırasında 32 yerel kayıt ve ayrıca dağıtılabilir 14 kampanya kaydı vardı. Kayıtları veya önbellekleri silme.
- Python ortamları `~/Library/Application Support/MusigameAnalyzer` altında. `venv` ana analiz, `beat17` Beat This!, `structure17` All-In-One için ayrıldı. Mevcut Mac’te kurulu. Yeniden kurulum ve sürüm ayrıntıları [Music Run rehberinde](docs/MUSIC_RUN.md).
- LÖVE kayıt dizini `~/Library/Application Support/LOVE/musigame`. Burada `collection.json`, `mr-*-htdemucs-1.json`, `v3-beat-*.json`, `training17/`, `training17-report.json`, `levels17.json` ve `risk17.json` bulunur. Yerel risk modeli paket içindeki sürümden önce okunur.
- 32 kaydın 24’ünde yeni vuruş haritası seçildi. Sekizinde eski analiz korundu. Bozuk veya eksik katmanlar diğerlerini devre dışı bırakmamalı. Analiz yetişmezse spektral tahminle başlayan turda haritayı değiştirme. Parçayı tekrar açarak tamamlanan analizi dene.
- All-In-One sekiz adet 30 saniyelik kesitte denendi. Altısında 70 ms veya daha kısa bölüm etiketleri görüldü. Tam kayıt denemesi disk baskısı nedeniyle durduruldu. Kesitler oyun haritası olarak kaydedilmedi. All-In-One varsayılan değil. Basic Pitch ertelendi.
- Ağır işlemler öncesi `df -h .` çalıştır. En az 2 GiB boş alan payı bırak. Aynı anda birden çok ağır model çalıştırma. Ön kontrol, macOS takas alanının sonradan büyümesini engellemez.

## Son doğrulanmış sonuçlar

V17 kod geçmişi sırasıyla `4205b3c` (analiz), `8997224` (oyun ve eğitim), `80a5f76` (belgeler). Ayrıntılar [V17 ölçümlerinde](docs/MUSIC_RUN.md#version-17-local-benchmark).

- 32 şarkı, 8 bot profili, 3 başlangıç. Eğitim, doğrulama ve test için kayıt bazında 20/6/6 ayrımı yapıldı. 27.650 örnek, derinlik 6, test Brier skoru 0,0767. Sabit tahmin 0,1007. Düşük değer daha iyi. Dağıtım ağacı sonradan 32 kaydın tamamına uyarlandı.
- Gecikmeli bot V16’da 66/96, V17’de 85/96 tur bitirdi. Üç yıldızda 14/15, dört yıldızda 10/15, beş yıldızda 8/12. Sabit ve köşede bekleyen botların her biri 0/96. Bölümler ve uyarı süreleri de değiştiği için farkı yalnızca eğitime bağlama.
- 1.800/1.800 olay seçilen vuruş çizelgesinin 50 ms yakınındaydı. Bu, motorun çizelgeye uyduğunu gösterir. Duyulan ritmi, cihaz gecikmesini veya eğlenceyi doğrulamaz. Belirgin ses ataklarına yakınlık eski ve seçilmiş haritalarda yaklaşık %67,5 kaldı.
- Hasar verebilecek grup bulunmayan kareler %23. İlk hedef %15–20 idi. 200 mermilik sentetik stres testinde 58,97 FPS ve en yavaş ölçülen rota araması 28,54 ms. Normal üst sınır 170 mermi.
- 22 Lua test dosyası ve 7 Python testi geçti. Sekiz kayıtta kısa sesli ve sessiz başlatma kontrolleri yapıldı. İnsanlarla karşılaştırmalı oyun testi hâlâ açık.

## Bir sonraki çalışma için önerim

**İlk soru** oyuncu müziği duyarak bir sonraki tehlikeyi daha iyi öngörebiliyor mu? Yeni bir model kurmadan veya genel zorluğu artırmadan önce bunu ölç.

1. Üç yeni ve farklı tarzda kayıt seç. Aynı otomatik bölümde ses açık ve kapalı denemelerin sırasını oyuncular arasında değiştir. Tanılama panelini yalnızca geliştirici incelemesinde aç. Hasar anını, tahmin edilebilen vuruşları, adaletsiz hissedilen saldırıları ve tekrar oynama isteğini yaz.
2. Aynı kaydın sakin ve yoğun kısımlarında gerçekten kabul edilen saldırıları karşılaştır. Önerilen ama rota kontrolünde elenen saldırıları ayır. Davul duyulduğunda hangi hareketin başladığı ve nakarat geri geldiğinde hangi rotanın tanındığı anlaşılmalı.
3. Sonuca göre tek değişkenli deneme yap. Örneğin aynı bölümde yalnızca basın mermi hızına etkisini değiştir. Oyuncu hızını ve rastlantısallığı sabit tut. En çok şikâyet edilen saldırıyı önce düzelt.
4. Mevcut sürümle karşılaştır. Köşede bekleme, kaçış yolunun kapanması, sessizlikte hasar, kontrol noktasından dönüş ve kare süresi gerilemelerini kontrol et. Küçük örneklerden yola çıkarak tüm oyunu zorlaştırma.

## Test, eğitim ve paketleme

Repo kökünden hızlı kontroller

```sh
root="$HOME/Library/Application Support/MusigameAnalyzer"
for test in tests/*.lua; do lua "$test" || break; done
"$root/venv/bin/python" -m unittest discover -s tests -p 'test_*.py'
lua scripts/check_sync.lua src/game/assets/risk17.json src/game/assets/mr-*.json
git diff --check
```

Son Lua komutu paketli haritaları kullanır. 32 yerel kayıtta V17 senkron kontrolünü tekrarlamak için

```sh
python3 - <<'PYTHON'
from pathlib import Path
import subprocess

save = Path.home() / "Library/Application Support/LOVE/musigame"
charts = [save / p.name for p in sorted((save / "training17").glob("mr-*-htdemucs-1.json"))]
assert len(charts) == 32 and all(p.is_file() for p in charts)
subprocess.run(["lua", "scripts/check_sync.lua", "src/game/assets/risk17.json", *charts], check=True)
PYTHON
```

Kütüphane değiştiyse eğitim klasöründeki kayıt kimliklerini `collection.json` ile karşılaştır. Biçim ve statik analiz komutları için CI dosyasına bak. Yeni Lua modüllerinde yerel değişkenler ve açık modül dönüşleri kullan.

**Yalnızca gerektiğinde eğitim çalıştır.** Mevcut haritalarla `"$root/venv/bin/python" analysis/train.py` kullanılır. Yeni kayıtlar ve eksik ayrıştırmalar için `scripts/refresh-training.sh` daha uzun süren tam akıştır. İkisi de yerel model ve raporları günceller. Karşılaştırma gerekiyorsa önce eski sonuçları sakla. Yerel ağacın güncellenmesi paket içindeki ağacı değiştirmez. Girdi şeması değişirse eğitim, Lua okuyucusu, model sürümü, önbellek ve testleri birlikte güncelle.

Paket hazırlarken gözden geçirilmiş commit’ten yalnızca `src/game` dizinini arşivle. Yeni sürüm için benzersiz bir çıktı adı seç. Örneğin `git archive --format=zip --output=../Musigame-18.love HEAD:src/game`. Ardından `unzip -tq` ile bütünlüğü ve `unzip -Z1` ile içeriği kontrol et. Kişisel sesler veya kayıt dosyaları pakete girmemeli.
