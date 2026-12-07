\# hm-ecommerce-elt-data-warehouse



Gerçek \*\*H\&M Personalized Fashion Recommendations\*\* veri seti (\~31,78 milyon satış işlemi, 1,37 milyon müşteri, 105 bin ürün) üzerine kurgulanmış; \*\*PostgreSQL\*\*, \*\*Pentaho Data Integration (PDI)\*\* ve \*\*Power BI (DirectQuery)\*\* kullanan uçtan uca, 3 katmanlı \*\*ELT (SQL Pushdown)\*\* veri ambarı projesi.



> \*\*Veri Seti Notu:\*\* Ham CSV dosyaları (\~4,3 GB) GitHub dosya boyutu sınırları nedeniyle repoya dahil edilmemiştir. Veri seti \[Kaggle — H\&M Personalized Fashion Recommendations](https://www.kaggle.com/competitions/h-and-m-personalized-fashion-recommendations/data) üzerinden ücretsiz olarak indirilebilir.



\---



\## Genel Bakış ve Mimari



Bu proje, yalnızca veriyi taşıyan basit bir aktarım akışı yerine \*\*gerçek üretim (production) veri ambarı mühendisliği pratiklerine\*\* odaklanır: disk/I/O tasarrufu, aylık \*\*Range Partitioning\*\*, \*\*Covering Index (`Index Only Scan`)\*\*, ön-hesaplanmış \*\*Materialized View\*\* sunum katmanı, sıfır kesintili güncelleme (`CONCURRENTLY`), \*\*Idempotent Incremental Load\*\* ve canlı \*\*DirectQuery\*\* raporlama.



```mermaid

flowchart LR

&#x20;   A\["Ham CSV Dosyaları<br/>\~4,3 GB / 31,78M Satır"] -->|"Pentaho Batch Insert<br/>\& PostgreSQL COPY"| B\[("1. STAGING Katmanı<br/>UNLOGGED / Ham TEXT<br/>staging şeması")]

&#x20;   B -->|"SQL Pushdown<br/>PL/pgSQL Dönüşüm"| C\[("2. CORE Katmanı<br/>Kimball Star Schema<br/>25 Aylık Partition + Index")]

&#x20;   C -->|"Ön-Hesaplama<br/>CONCURRENTLY Refresh"| D\[("3. MART Katmanı<br/>Materialized Views<br/>+ Thin BI Views")]

&#x20;   D -->|"Canlı DirectQuery<br/>23–36 ms"| E\["Power BI Dashboard<br/>24 KB .pbix"]



&#x20;   P\["Pentaho PDI Master Job<br/>jb\_master\_daily\_etl.kjb"] -.->|"Uçtan Uca Orkestrasyon"| B

&#x20;   P -.-> C

&#x20;   P -.-> D

```



\### Neden Klasik ETL Yerine ELT (SQL Pushdown) Seçildi?



31,78 milyon satırlık bir işlem tablosunu Pentaho'nun Java belleğine (JVM) çekip satır satır müşteri/ürün eşleştirmesi (`Stream/Database Lookup`) yapmak ciddi bellek darboğazlarına ve dakikalara varan yükleme sürelerine yol açar.



Bu projede modern \*\*ELT (Extract → Load → Transform)\*\* yaklaşımı benimsenmiştir:

\* \*\*Extract \& Load:\*\* Ham veriler hiçbir dönüşüm veya tip kontrolüne takılmadan `staging` katmanındaki `UNLOGGED` tablolara maksimum hızla indirilir (`articles` ve `customers` Pentaho Batch Insert ile, 31,78M satırlık `transactions` doğrudan PostgreSQL `COPY` ile).

\* \*\*Transform (SQL Pushdown):\*\* Veri temizleme, Surrogate Key eşleştirmesi, Partition yönlendirmesi ve `Materialized View` özetlemeleri doğrudan PostgreSQL'in paralel C tabanlı sorgu motorunda çalıştırılır. \*\*Pentaho Spoon\*\* ağır dönüşüm motoru yerine tüm katmanları yöneten \*\*orkestra şefi\*\* rolünü üstlenir.



\---



\## 3 Katmanlı Veri Ambarı Tasarımı



\### 1. `staging` Katmanı (Hızlı İniş Alanı)

\* Tüm tablolar (`stg\_articles`, `stg\_customers`, `stg\_transactions`) \*\*`UNLOGGED`\*\* olarak oluşturulmuştur; WAL (Write-Ahead Log) maliyeti ortadan kaldırılarak ham yükleme hızlandırılmıştır.

\* Tüm sütunlar ham \*\*`TEXT`\*\* tipindedir; kaynak sistemden gelebilecek beklenmedik format bozukluklarının aktarım aşamasında akışı kesmesi (Schema/Type Failure) engellenmiştir.



\### 2. `core` Katmanı (Kimball Star Schema)

Merkezde 25 aylık parçalı bir Fact tablosu ve çevresinde 4 Dimension tablosu yer alır:



| Tablo | Rol | Satır Sayısı | Temel Tasarım Detayı |

| :--- | :--- | ---: | :--- |

| `core.fact\_transactions` | Fact Tablosu | `31.788.324` | `transaction\_date` üzerinde aylık `RANGE` Partitioning (`2018-09` – `2020-09`) + `DEFAULT` partition |

| `core.dim\_customer` | Dimension | `1.371.980` | `INT` Surrogate Key, temizlenmiş üyelik/bülten alanları ve yaş grupları (SCD Type 1) |

| `core.dim\_article` | Dimension | `105.542` | `INT` Surrogate Key, ürün hiyerarşisi (`index\_group\_name` → `product\_group\_name`) (SCD Type 1) |

| `core.dim\_date` | Dimension | `1.096` | `generate\_series` ile üretilmiş kesintisiz takvim (`year`, `quarter`, `month`, `is\_weekend`, `year\_month`) |

| `core.dim\_channel` | Dimension | `2` | Satış kanalı referans tablosu (`Physical Store`, `Online`) |

| `core.etl\_audit\_log` | Denetim Tablosu | Dinamik | Her artımlı yüklemede tarih aralığı, silinen/eklenen satır sayısı ve durum (`SUCCESS`) kaydı |



\#### Çözülen Veri Kalitesi Problemleri (`staging` → `core`)



| Problem | Ham Verideki Örnek / Durum | Uygulanan Mühendislik Çözümü |

| :--- | :--- | :--- |

| Tutarsız metin büyük/küçük harf | `fashion\_news\_frequency` alanında `None` ve `NONE` ayrımı | `UPPER(TRIM(...))` ile tekil `'NONE'` standardında birleştirildi |

| Anlamsal `NULL` ayrımı | 16.009 boş bülten ve 6.062 boş üyelik kaydı | "İstemiyorum" (`NONE`) ile "bilgi eksik" (`UNKNOWN`) ayrı tutuldu |

| Eksik yaş kayıtları | 15.861 müşteride boş `age` alanı | Ortalama (`AVG`) bozulmasın diye `age` sütununda `NULL`, BI kırılımı için `age\_group` sütununda `'Unknown'` atandı |

| Ondalıklı metin sayı formatı | CSV içinde `'49.0'` veya `'1.0'` şeklinde gelen tamsayılar | Çift tip dönüşümü (`::NUMERIC::SMALLINT`) ve `BOOLEAN` normalizasyonu (`is\_active`) uygulandı |

| Tekrarlayan yüklemede gereksiz disk şişmesi (Bloat) | Değişmemiş boyut satırlarının her gece tekrar güncellenmesi | `ON CONFLICT ... DO UPDATE ... WHERE ... IS DISTINCT FROM ...` ile yalnızca gerçekten değişen satırlar güncellendi |



\### 3. `mart` Katmanı (BI Sunum Katmanı)

31,78 milyon satır üzerinde her dashboard etkileşiminde 3'lü `JOIN` ve gruplama yapılmasını önlemek için iki hedefli \*\*`Materialized View`\*\* tasarlanmıştır:

\* `mart.mv\_monthly\_category\_sales` (`2.444` satır / `488 kB`): Aylık kanal ve ürün kategorisi ciro/işlem özeti.

\* `mart.mv\_customer\_segment\_sales` (`2.790` satır / `496 kB`): Aylık yaş grubu, üyelik durumu ve bülten segmenti özeti.



Her iki `Materialized View` üzerine \*\*`UNIQUE INDEX`\*\* eklenerek gece güncellemelerinin BI kullanıcılarını kilitlemeden \*\*`REFRESH MATERIALIZED VIEW CONCURRENTLY`\*\* ile sıfır kesintide çalışması sağlanmıştır. Power BI Gezgin ekranında doğrudan görünürlük ve `Query Folding` uyumu için üzerlerine sıfır maliyetli birer standart \*\*`VIEW`\*\* (`mart.v\_monthly\_category\_sales`, `mart.v\_customer\_segment\_sales`) eklenmiştir.



\---



\## Performans Mühendisliği ve Canlı Ölçümler



Tüm optimizasyon iddiaları PostgreSQL `EXPLAIN (ANALYZE, BUFFERS)` planları ve sistem katalog fonksiyonları (`pg\_relation\_size`, `pg\_partition\_tree`) ile doğrulanmıştır.



\### 1. Depolama Optimizasyonu (%63,06 Disk Tasarrufu)



64 karakterlik metin `customer\_id` ve 10 karakterlik `article\_id` yerine 4 byte'lık `INT` Surrogate Key'ler ile sıkı veri tipleri (`DATE`, `SMALLINT`, `NUMERIC(10,6)`) kullanılması, hiçbir ek sıkıştırma olmadan tablo boyutunu \*\*2,7 GB küçültmüştür\*\*:



| Katman | Nesne | Satır Sayısı | Disk Boyutu | Mühendislik Kazanımı |

| :--- | :--- | ---: | ---: | :--- |

| \*\*Staging\*\* | `staging.stg\_transactions` | `31.788.324` | `4.282 MB` | Ham `TEXT`, `UNLOGGED` |

| \*\*Core (Veri)\*\* | `core.fact\_transactions` (25 partition) | `31.788.324` | `1.582 MB` | \*\*%63,06 daha küçük\*\* |

| \*\*Core (Veri + Index)\*\* | `core.fact\_transactions` + 3 B-Tree Index | `31.788.324` | `3.114 MB` | İndeksli haliyle bile Staging'den \*\*1,17 GB küçük\*\* |

| \*\*Mart\*\* | `mart.mv\_monthly\_category\_sales` | `2.444` | `488 kB` | \~9.000 kat küçük özet katman |



!\[Depolama Optimizasyonu](docs/images/storage\_optimization.png)



\### 2. Sorgu Optimizasyonu Karşılaştırma Tablosu (`EXPLAIN ANALYZE, BUFFERS`)



| Test Senaryosu | Çalışma Süresi | Okunan Blok (`Buffers`) | Kanıtlanan Mekanizma |

| :--- | ---: | ---: | :--- |

| \*\*Non-SARGable Sorgu\*\* (`TO\_CHAR(transaction\_date, 'YYYY-MM') = '2019-06'`) | `3.959,27 ms` | `202.501` (\~1,58 GB) | Fonksiyon planlayıcıyı kör etti; 26 partition'ın tamamı tarandı (`Parallel Append`) |

| \*\*SARGable Sorgu\*\* (`transaction\_date >= '2019-06-01' AND < '2019-07-01'`) | \*\*`178,30 ms`\*\* | `12.156` (\~95 MB) | \*\*Partition Pruning\*\* ile \*\*22 kat hızlanma\*\* ve \*\*%94 daha az I/O\*\* |

| \*\*Covering Index Testi\*\* (Tek gün `2020-07-01`, `INCLUDE (price)`) | \*\*`8,93 ms`\*\* | `231` (`shared hit`) | \*\*`Index Only Scan`\*\*, \*\*`Heap Fetches: 0`\*\*, sıralamasız `GroupAggregate` |

| \*\*Tarih Filtresiz Tek Müşteri Geçmişi\*\* (`customer\_sk = 100`, 31,78M satırda) | \*\*`1,75 ms`\*\* | `79` (\~632 kB) | Yerel B-Tree `Bitmap Index Scan` + `Memoize` ile \*\*2.000x+ hızlanma\*\* |

| \*\*25 Aylık Yönetici Raporu (`core` — 31,78M satır + 3 `JOIN`)\*\* | `13.548,93 ms` | `206.653` (\~1,61 GB) | 26 partition'da paralel tam tarama + 3 `Hash Join` |

| \*\*Aynı 25 Aylık Yönetici Raporu (`mart` — 0 `JOIN`)\*\* | \*\*`1,52 ms`\*\* \*(soğuk: `3,38 ms`)\* | `35` (`shared hit`) | \*\*\~4.000x – 8.900x hızlanma\*\*, \*\*%99,98 daha az I/O\*\* |



\#### Covering Index (`Index Only Scan` \& `Heap Fetches: 0`) Kanıtı

`(transaction\_date, channel\_sk) INCLUDE (price)` Covering Index'i ve ardından çalıştırılan `VACUUM ANALYZE` (Visibility Map güncellemesi) sayesinde, tek günlük kanal ciro sorgusu ana tabloya (\*\*heap\*\*) tek bir kez bile erişmeden `8.929 ms` içinde tamamlanmıştır:



!\[Covering Index Sorgu Planı](docs/images/covering\_index\_plan.png)



\#### `mart` Katmanı Hız Kanıtı

Doğrudan `core` katmanında `13,55 saniye` ve `206.653` blok maliyet çıkaran 25 aylık yönetici raporu, `mart.mv\_monthly\_category\_sales` üzerinden yalnızca `35` blok okuyarak `1.519 ms` içinde sonuç dönmektedir:



!\[Mart Katmanı Benchmark](docs/images/mart\_benchmark\_plan.png)



\### Mühendislik Notu: Seçicilik (\*Selectivity\*) ve Cost-Based Optimizer Davranışı

`idx\_fact\_date\_channel\_inc\_price` Covering Index'i kurulduktan sonra yapılan testlerde, 1 aylık parçanın tamamını (`%100` satır) isteyen sorguda PostgreSQL bilerek `Index Only Scan` yerine `Parallel Seq Scan` seçmiştir. Bu bir hata değil, Maliyet Bazlı Optimizatörün (\*Cost-Based Optimizer\*) doğru kararıdır: bir partition'ın tamamı okunacaksa düz paralel disk okuması B-Tree gezinmesinden ucuzdur. Sorgu tek bir güne daraltıldığında (`2020-07-01`) seçicilik yükselmiş ve optimizatör anında `Index Only Scan (Heap Fetches: 0)` planına geçmiştir.



\---



\## Artımlı Yükleme (Incremental Load) ve Idempotency Motoru



Günlük veri akışında eski 31,78 milyon satıra dokunmadan yalnızca yeni gelen günleri güvenli şekilde işlemek için `core.sp\_load\_fact\_incremental()` saklı yordamı (Stored Procedure) geliştirilmiştir:



1\. \*\*Otomatik Takvim Koruması:\*\* Gelen yeni tarihler `core.dim\_date` içinde yoksa otomatik eklenir (`ON CONFLICT DO NOTHING`).

2\. \*\*Otomatik Yeni Ay Partition Üretimi:\*\* Gelen veri yeni bir aya aitse (ör. `2020-10`), ilgili `core.fact\_transactions\_YYYY\_MM` alt tablosu dinamik olarak oluşturulur ve ana tablodaki 3 indeks yeni parçaya otomatik miras kalır.

3\. \*\*Partition Pruning Garantili Idempotent Delete-Insert:\*\* H\&M verisinde tekil bir `transaction\_id` bulunmadığı için her gelen gün bazında sabit tarih filtresiyle (`WHERE transaction\_date = %L`) yalnızca o günün kaydı silinir ve yeniden yazılır. Tüm işlem tek atomik blokta çalışır; akış hata sonrası tekrar tetiklense bile \*\*çift kayıt (duplicate) oluşmaz\*\*.

4\. \*\*Denetim İzi (`core.etl\_audit\_log`):\*\* Her çalışma sonunda tarih aralığı, silinen satır, eklenen satır ve `SUCCESS` durumu kaydedilir.



\*\*Canlı Simülasyon Doğrulaması:\*\* Eylül 2020'de biten veri setine temsili `2020-10-01` tarihli `1.000` satırlık günlük CSV verilerek Master Job üst üste 2 kez koşturulmuştur:

\* \*\*1. Koşum:\*\* `core.fact\_transactions\_2020\_10` otomatik oluşturuldu → `rows\_deleted = 0`, `rows\_inserted = 1.000`, toplam `31.789.324` satır.

\* \*\*2. Koşum (Idempotency Testi):\*\* Eski 25 aya dokunulmadı → `rows\_deleted = 1.000`, `rows\_inserted = 1.000`, sıfır çift kayıt (`31.789.324` satır korundu).

\* Test sonrası sahte ay, disk şişmesi (\*bloat\*) üretmeden `DROP TABLE core.fact\_transactions\_2020\_10` ile milisaniyeler içinde temizlendi.



\---



\## Pentaho PDI Orkestrasyonu



Tüm veri hattı `pentaho/jb\_master\_daily\_etl.kjb` Master Job dosyası üzerinden tek tuşla ve `${P\_TX\_FILE\_PATH}` parametresiyle yönetilir. Adımlar arasındaki yeşil başarı okları (\*Fail-Fast\*) sayesinde herhangi bir adımda hata oluştuğunda akış kesilir ve tutarsız verinin `mart` katmanına sızması engellenir.



!\[Pentaho Master Job](docs/images/pentaho\_master\_job.png)



| Pentaho Dosyası | Görev |

| :--- | :--- |

| `pentaho/jb\_master\_daily\_etl.kjb` | Uçtan uca günlük orkestrasyon (`Start → Staging → Dims → Incremental Fact → Concurrent Mart Refresh → Success`) |

| `pentaho/tr\_load\_stg\_articles.ktr` | `articles.csv` dosyasını `staging.stg\_articles` tablosuna yükler |

| `pentaho/tr\_load\_stg\_customers.ktr` | `customers.csv` dosyasını `staging.stg\_customers` tablosuna yükler |

| `pentaho/tr\_load\_stg\_transactions.ktr` | İlk kurulumda işlem akışı şablonu (yüksek hacimli günlük yükleme Master Job içinde `COPY` ile yapılır) |



\---



\## Power BI Canlı `DirectQuery` Dashboard ve Performans



`bi/ecommerce\_dashboard.pbix` dosyası yalnızca \*\*24 KB\*\* boyutundadır; içerisinde hiçbir yerel veri kopyası (\*Import Mode\*) barındırmaz. Her filtre tıklamasında PostgreSQL `mart` görünümlerine canlı SQL sorgusu gönderir.



\### Görsellerden Çıkan Gerçek İş İçgörüleri

\* \*\*Nisan 2020 Pandemi Kırılımı:\*\* `Physical Store` ciro çizgisi `2020-04` ayında kapanmalar nedeniyle sıfıra düşerken, tam aynı ayda `Online` satışlar 25 ayın zirvesine sıçramıştır.

\* \*\*Kategori Dağılımı:\*\* `Ladieswear` ana kategorisi toplam ciroda açık ara lider konumdadır; onu `Divided`, `Menswear`, `Sport` ve `Baby/Children` takip etmektedir.

\* \*\*Müşteri Segmenti:\*\* `ACTIVE` kulüp üyeleri `31,05 milyon` işlemle hacmin ezici çoğunluğunu oluşturmakta; en yüksek harcama `20-29` yaş grubunda toplanmaktadır.



\### Canlı `DirectQuery` Performans Analizi (Sıcak Bağlantı)



| Dashboard Görseli | Doğrudan Sorgu (DirectQuery) | Görsel Çizim | Toplam Süre |

| :--- | ---: | ---: | ---: |

| \*\*Aylık Kanal Bazlı Ciro Trendi\*\* | `23 ms` | `11 ms` | `87 ms` |

| \*\*Kategori Bazlı Ciro Dağılımı\*\* | `23 ms` | `7 ms` | `65 ms` |

| \*\*Yıl Dilimleyicisi\*\* | `26 ms` | `15 ms` | `105 ms` |

| \*\*Müşteri Segmenti ve Üyelik Özeti (Matris)\*\* | `36 ms` | `32 ms` | `117 ms` |



!\[Power BI Dashboard ve Performans Analizi](docs/images/powerbi\_dashboard.png)



\---



\## Proje Klasör Yapısı



```text

hm-ecommerce-elt-data-warehouse/

├── bi/

│   └── ecommerce\_dashboard.pbix       # Power BI DirectQuery dashboard (24 KB, yerel veri yok)

├── docs/

│   └── images/                        # Mimari, EXPLAIN ANALYZE ve Power BI kanıt görselleri

├── pentaho/

│   ├── jb\_master\_daily\_etl.kjb        # Parametrik Master Orkestrasyon Job'ı

│   ├── tr\_load\_stg\_articles.ktr       # Articles staging transformation

│   ├── tr\_load\_stg\_customers.ktr      # Customers staging transformation

│   └── tr\_load\_stg\_transactions.ktr   # Transactions staging transformation

├── sql/

│   ├── create\_staging.sql             # Şemalar ve UNLOGGED staging tabloları

│   ├── create\_core\_dims.sql           # Identity Surrogate Key'li boyut tabloları

│   ├── create\_core\_fact.sql           # Aylık RANGE partitioned fact tablosu + DEFAULT partition

│   ├── load\_dim\_channel\_date.sql      # Kanal ve kesintisiz takvim (generate\_series) yüklemesi

│   ├── load\_dim\_article.sql           # Bloat-free SCD Type 1 upsert (IS DISTINCT FROM)

│   ├── load\_dim\_customer.sql          # Veri temizliği (NONE/UNKNOWN, yaş grubu) + SCD Type 1 upsert

│   ├── load\_core\_fact.sql             # İlk tarihsel yükleme (31,78M satır, tek geçiş)

│   ├── create\_core\_indexes.sql        # Stratejik B-Tree + Covering Index + VACUUM ANALYZE

│   ├── create\_mart\_views.sql          # Materialized View'lar + CONCURRENTLY için UNIQUE INDEX

│   ├── create\_mart\_bi\_views.sql       # Power BI Gezgin görünürlüğü için ince VIEW katmanı

│   ├── create\_incremental\_engine.sql  # core.etl\_audit\_log + core.sp\_load\_fact\_incremental()

│   ├── refresh\_mart.sql               # Sıfır kesintili (CONCURRENTLY) mart yenileme scripti

│   └── benchmark\_core\_vs\_mart.sql     # Core vs. Mart EXPLAIN (ANALYZE, BUFFERS) kıyaslama sorguları

├── .gitattributes

├── .gitignore

└── README.md

```



\---



\## Kurulum ve Çalıştırma



1\. \*\*Veri Setini İndirin:\*\* Kaggle üzerinden `articles.csv`, `customers.csv` ve `transactions\_train.csv` dosyalarını indirip proje içinde `data/raw/` klasörüne yerleştirin.

2\. \*\*Veritabanı ve Şemaları Oluşturun:\*\* PostgreSQL 14+ üzerinde `ecommerce\_dw` veritabanını açın ve şu sırayla DDL scriptlerini çalıştırın:

&#x20;  1. `sql/create\_staging.sql`

&#x20;  2. `sql/create\_core\_dims.sql`

&#x20;  3. `sql/create\_core\_fact.sql`

3\. \*\*Tarihsel İlk Yüklemeyi Yapın:\*\*

&#x20;  \* Pentaho Spoon üzerinde `PostgreSQL\_Ecommerce\_DW` bağlantı şifresini kendi yerel PostgreSQL şifrenizle güncelleyin (`YOUR\_DB\_PASSWORD` yerine).

&#x20;  \* `articles.csv` ve `customers.csv` dosyalarını ilgili `.ktr` dosyalarıyla, `transactions\_train.csv` dosyasını PostgreSQL `COPY` ile `staging` katmanına alın.

&#x20;  \* Sırasıyla `load\_dim\_channel\_date.sql` → `load\_dim\_article.sql` → `load\_dim\_customer.sql` → `load\_core\_fact.sql` → `create\_core\_indexes.sql` scriptlerini çalıştırın.

4\. \*\*Sunum ve Artımlı Yükleme Katmanlarını Kurun:\*\* `create\_mart\_views.sql`, `create\_mart\_bi\_views.sql` ve `create\_incremental\_engine.sql` dosyalarını çalıştırın.

5\. \*\*Günlük Akış ve BI:\*\* Günlük CSV dosyasını `data/daily/` altına koyup `pentaho/jb\_master\_daily\_etl.kjb` akışını çalıştırın; ardından `bi/ecommerce\_dashboard.pbix` dosyasını Power BI Desktop ile açın.



\---



\## Kullanılan Teknolojiler



\* \*\*Veri Ambarı ve Sorgu Motoru:\*\* PostgreSQL (PL/pgSQL, Declarative Partitioning, Covering Indexes, Materialized Views)

\* \*\*Orkestrasyon:\*\* Pentaho Data Integration (PDI / Spoon)

\* \*\*İş Zekası (BI):\*\* Microsoft Power BI Desktop (`DirectQuery`)

\* \*\*Yönetim ve Performans Analizi:\*\* pgAdmin 4 (`EXPLAIN (ANALYZE, BUFFERS)`)

