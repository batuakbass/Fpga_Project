# FPGA-Based Gas Leak Detector with Fan Control (MQ-2 on Basys3)

**Ders:** EE2003 Digital Design Lab — **Grup:** S2.G12  
**Hedef Kart:** Digilent Basys 3 (`xc7a35tcpg236-1`) + Marmara Üniversitesi STM32 & FPGA Eğitim Kartı  
**Araç:** Xilinx Vivado **2015.3** (2015.1+ uyumlu, saf **VHDL-93**, sadece `IEEE.STD_LOGIC_1164` ve `IEEE.NUMERIC_STD`)

---

## 1. Vivado 2015.3 ile Projeyi Açma ve Simülasyon Çalıştırma

1. **Vivado 2015.3**'ü açın.
2. En alttaki **Tcl Console** sekmesine sırasıyla şu iki komutu yazın:
   ```tcl
   cd "C:/Users/<kullanici>/Downloads/Digital design project"
   source scripts/create_project.tcl
   ```
3. Proje `vivado/gas_detector.xpr` konumunda otomatik oluşturulur. (`vivado/` klasörü `.gitignore` ile hariç tutulmuştur; ekiple paylaşırken her zaman `rtl/`, `tb/`, `constraints/` klasörleri paylaşılır ve her bilgisayarda script ile temizce yeniden kurulur.)
4. **Tüm Week 10 testbench'lerini tek seferde çalıştırmak için:**
   ```tcl
   source scripts/run_all_tests.tcl
   ```
   Tek tek dalga formu (waveform) incelemek için sol panelde **Simulation Sources** altında istediğiniz `tb_*.vhd` dosyasına sağ tıklayıp **Set as Top** → **Run Behavioral Simulation** deyin.

> **Not:** Tüm 20 RTL dosyası + 9 birim testbench'i (Week 10 + Week 11) katı **VHDL-93** standardında derlenip simüle edilmiş ve **9/9 ALL TESTS PASSED** olarak doğrulanmıştır.

---

## 2. Dosyaların Genel Mimari Diyagramı

Aşağıdaki diyagram, projedeki tüm VHDL dosyalarının birbirine nasıl bağlandığını ve sinyallerin sensörden çıkış birimlerine kadar hangi dosyalardan geçtiğini gösterir:

```mermaid
flowchart TB
    PKG["rtl/pkg/gas_detector_pkg.vhd<br/>(Tüm sabitler, state kodları, eşikler, D0/DFS/K)"]
    XDC["constraints/basys3_gas_detector.xdc<br/>(Basys3 Fiziksel Pin Atamaları)"]

    subgraph TOP["rtl/gas_detector_top.vhd (Ana Çatı / Bağlantı Dosyası)"]
        direction LR

        subgraph INP["1. Giriş Koşullandırma (rtl/primitives/)"]
            direction TB
            S2FF["sync_2ff.vhd<br/>(3x: BTNU, BTNC, SW0)"]
            DEB["debouncer.vhd<br/>(2x: BTNU rst, BTNC pulse)"]
            S2FF --> DEB
        end

        subgraph TIM["2. Zamanlama & Sayaçlar (rtl/primitives/)"]
            direction TB
            TC["tick_counter.vhd<br/>(Temel mod-N sayaç)"]
            TBG["timebase_gen.vhd<br/>(100Hz, 200ms, 250ms, 1s)"]
            TFF["toggle_ff.vhd<br/>(2 Hz LED flaşör)"]
            WU["warmup_counter.vhd<br/>(30 -> 0 sn ısıtma sayacı)"]
            TC -.-> TBG
            TBG --> TFF
            TBG --> WU
        end

        subgraph SENS["3. Sensör Veri Yolu (primitives + core)"]
            direction TB
            XADC["xadc_interface.vhd<br/>(Week 11 iskelet: VAUX6)"]
            AVG["moving_avg8.vhd<br/>(8x12-bit shift reg + ort.)"]
            SC["gas_scaler.vhd<br/>(Sabit noktalı 0..100 G10)"]
            HIS["g10_history_reg.vhd<br/>(1 sn geçmiş + RAPID RISE)"]
            XADC --> AVG --> SC --> HIS
        end

        subgraph CTRL["4. Karar & Kontrol (core + primitives)"]
            direction TB
            FSM["gas_main_fsm.vhd<br/>(4-Durumlu Histerezisli FSM)"]
            MUTE["mute_ff.vhd<br/>(Ext.2 Set/Clear D-FF)"]
            CD["countdown_fsm.vhd<br/>(Ext.1: 3-2-1-RUN FSM)"]
            FSM --> MUTE
            FSM --> CD
        end

        subgraph OUTP["5. Çıkış Sürücüleri (rtl/peripherals/ - Week 11 İskelet)"]
            direction TB
            LEDS["LED Çıkışları<br/>(Green, Yellow, Red)"]
            BUZ["buzzer_driver.vhd<br/>(1 kHz / 2.5 kHz + Mute)"]
            PWM["pwm_fan.vhd<br/>(5 kHz PWM + Motor EN/IN1/IN2)"]
            SEG["seg7_driver.vhd<br/>(7-Segment 3-2-1 Gösterge)"]
            LCD["lcd16x2_ctrl.vhd<br/>(16x2 HD44780 LCD + MUX)"]
        end

        INP --> CTRL
        INP --> TIM
        TIM --> SENS
        TIM --> CTRL
        TIM --> OUTP
        SENS --> CTRL
        SENS --> OUTP
        CTRL --> OUTP
    end

    PKG -. "use work.gas_detector_pkg" .-> TOP
    XDC -. "Pin & Clock Kısıtları" .-> TOP
```

---

## 3. Tek Tek Dosya Rehberi (Hangi Kod Ne İşe Yarar?)

### A. Paket ve Pin Kısıtlamaları

| Dosya | Ne İşe Yarar? |
| :--- | :--- |
| **`rtl/pkg/gas_detector_pkg.vhd`** | **Projenin merkezi sabitler sözlüğü.** 100 MHz saat frekansı, tüm sayaç üst sınırları (`999_999`, `19_999_999`, `24_999_999`, `99_999_999`, `1_999_999`), 2-bit durum kodları (`00` WARM-UP, `01` SAFE, `10` WARNING, `11` DANGER), histerezis eşikleri (`8, 10, 35, 40`), kalibrasyon sabitleri (`D0 = 420`, `DFS = 2500`) ve sabit noktalı çarpım katsayısını hesaplayan `calc_scale_k()` fonksiyonu buradadır. Bir eşiği veya kalibrasyonu değiştirmek için sadece bu dosyaya dokunulur. |
| **`constraints/basys3_gas_detector.xdc`** | **Fiziksel pin eşleme dosyası.** Proposal Bölüm 9'daki tüm bağlantıları Basys 3 FPGA bacaklarına bağlar: 100 MHz saat (`W5`), `BTNU/BTNC/SW0` (`T18/U18/V17`), MQ-2 analog XADC girişi (`J3/K3`), Pmod JC LED'leri (`K17/M18/N17`), Pmod JA motor sürücü + buzzer (`J1/L2/J2/G2`), Pmod JB 16×2 LCD (`A14/A16/B15/B16/A15/A17`) ve 7-segment display pinleri. |

---

### B. Week 10 Temel Yapı Taşları (`rtl/primitives/`) — *Tamamlandı & Test Edildi*

#### 1. Flip-Flop Modülleri (Sahibi: Yusuf Asaf Yiğit)
- **`rtl/primitives/sync_2ff.vhd`** *(2 Kademeli D Flip-Flop Senkronizör)*  
  Dış dünyadan gelen mekanik buton ve anahtar sinyalleri (`BTNU`, `BTNC`, `SW0`) FPGA saatine göre rastgele anlarda değişir ve **metastabilite** (kararsız voltaj) riski taşır. Bu modül sinyali arka arkaya iki D Flip-Flop'tan geçirerek 100 MHz saatine güvenli biçimde hizalar (`ASYNC_REG` özelliği ile Vivado'ya yan yana yerleştirmesi söylenir).
- **`rtl/primitives/debouncer.vhd`** *(20 ms Buton Ark Temizleyici + Kenar Dedektörü)*  
  Bir butona basıldığında kontaklar birkaç milisaniye boyunca onlarca kez açılıp kapanır (bounce). Bu modül dahili sayaçla girişin **20 ms boyunca kesintisiz** aynı seviyede kalmasını bekler, sonra `dout` çıkışını günceller. Ayrıca `rise` çıkışı, butona her basılışta yalnızca **1 saat darbesi (10 ns)** uzunluğunda tek bir tetik üretir (böylece `BTNC`'ye basılı tutsanız bile tek basış olarak algılanır).
- **`rtl/primitives/toggle_ff.vhd`** *(T Flip-Flop)*  
  `t = '1'` darbesi her geldiğinde çıkışını tersler (`Q <= not Q`). `250 ms` tick ile sürüldüğünde tam **2 Hz (%50 duty)** LED yanıp sönme sinyali üretir. Week 11'de aynı modül ton sayaçlarıyla sürülerek 1 kHz ve 2.5 kHz buzzer kare dalgalarını da üretecektir.
- **`rtl/primitives/mute_ff.vhd`** *(Extension 2 — Set/Clear D Flip-Flop)*  
  1-bitlik susturma belleğidir. Karakteristik denklemi: `q <= (q or set) and not clr`. Yalnızca sistem `DANGER ("11")` durumundayken `BTNC` darbesiyle `muted = '1'` olur. Sistem `DANGER`'dan çıktığı anda veya `BTNU` reset basıldığında `clr` öncelikli olarak `muted <= '0'` yapar; böylece bir sonraki alarmda buzzer tekrar çalar.

#### 2. Sayaç Modülleri (Sahipleri: Muhammet Fatih Satık & Batuhan Akbaş)
- **`rtl/primitives/tick_counter.vhd`** *(Genel Amaçlı Modulo Sayaç)*  
  `0`'dan `MAX` değerine kadar sayar, başa dönerken tek bir saat çevrimi boyunca `tick = '1'` üretir. Projedeki **tek saat domeni** kuralının temelidir: yavaş saat üretip FPGA'da timing bozmak yerine tüm yavaş işler bu `tick` (clock enable) sinyalleriyle yürütülür.
- **`rtl/primitives/timebase_gen.vhd`** *(Paylaşımlı Zaman Tabanı)*  
  İçinde 4 adet `tick_counter` barındırarak sistemin tüm periyodik nabızlarını tek merkezden üretir:
  - `tick_100hz` (10 ms — XADC örnekleme ve FSM güncelleme)
  - `tick_200ms` (200 ms — LCD tazeleme)
  - `tick_250ms` (250 ms — 2 Hz LED flaşör ve buzzer beep zarfı)
  - `tick_1s` (1 saniye — warm-up sayacı ve 1 sn geçmiş kaydı)  
  Tüm `MAX` değerleri `generic` olduğu için simülasyonlarda saniyeler yerine mikrosaniyeler içinde test edilebilir.
- **`rtl/primitives/warmup_counter.vhd`** *(MQ-2 30 Saniye Isıtma Sayacı)*  
  Güç açılışında veya `BTNU` basıldığında `30`'dan başlayarak her `tick_1s` darbesinde geriye sayar. `0`'a ulaştığında durur (taşıp başa dönmez) ve `done = '1'` yaparak Ana FSM'in `WARM-UP`'tan `SAFE` durumuna geçmesine izin verir. `remaining` çıkışı LCD'deki `"WAIT xx s"` yazısını besler.

#### 3. Kaydedici (Register) Modülleri (Sahibi: Hatip Adar Temel)
- **`rtl/primitives/moving_avg8.vhd`** *(12-bit Örnek Kaydedici + 8×12-bit Shift Register + Hareketli Ortalama)*  
  MQ-2 sensöründen gelen analog okumalardaki anlık gürültüyü bastırır. Son 8 adet 12-bit örneği kaydırmalı kaydedicide (`shreg(0..7)`) tutar ve 15-bit toplayıcıda (`acc <= acc + yeni - en_eski`) sürekli güncel toplamı hesaplar. Toplamı 3 bit sağa kaydırarak (`acc(14 downto 3)`) bölme devresi harcamadan 8 örneğin tam ortalamasını (`avg_out`) üretir.
- **`rtl/primitives/g10_history_reg.vhd`** *(1 Saniye Geçmiş Kaydedicisi + RAPID RISE Karşılaştırıcısı)*  
  Her `tick_1s` darbesinde mevcut gaz seviyesini (`g10`) `prev_reg` kaydedicisine kopyalar. Anlık değer ile 1 saniye önceki değer arasındaki fark `>= 10` (yani `+1.0` gaz artışı) ise `rapid_rise = '1'` bayrağını kaldırır. Proposal gereği bu bayrak sadece LCD 1. satırda `"RAPID RISE xx.x"` uyarısı gösterir, FSM durumunu değiştirmez.

---

### C. Week 10 Çekirdek Karar ve Aritmetik Modülleri (`rtl/core/`) — *Tamamlandı & Test Edildi*

- **`rtl/core/gas_scaler.vhd`** *(Sabit Noktalı 0.0–10.0 Ölçekleyici — Sahibi: Hatip Adar Temel)*  
  FPGA'da donanım bölücüsü maliyetli ve yavaş olduğu için Proposal Bölüm 8'deki sabit noktalı yöntemi 2 aşamalı pipeline ile uygular:
  1. Aşama: `diff = max(avg_in - D0, 0)` (temiz hava altını sıfıra kırpar).
  2. Aşama: `G10 = min((diff * K) >> 16, 100)` (`D0 = 420`, `DFS = 2500` için `K = 3151`).  
  Çıkış `g10` (7-bit, `0..100`) doğrudan onda birlik gaz seviyesini temsil eder (örn. `40` → `G = 4.0`).
- **`rtl/core/gas_main_fsm.vhd`** *(4 Durumlu Histerezisli Ana Moore FSM — Sahibi: Batuhan Akbaş)*  
  Sistemin beynidir. 2-bit durum kaydedicisi (`00` WARM-UP, `01` SAFE, `10` WARNING, `11` DANGER) her `update_tick` (100 Hz) darbesinde güncellenir.
  - 4 eşik karşılaştırıcısı (`G10 >= 8, 10, 35, 40`) ile **histerezis bantlarını** (`0.8–1.0` ve `3.5–4.0`) uygular; bu bantların içindeyken durum korunur ve çıkışlarda titreme (flicker) olmaz.
  - Çıkışlar doğrudan 2-bit durum kodundan K-map ile sadeleştirilmiş Boole denklemleriyle çözülür (`green_on = not s1 and s0`, `yellow_flash = s1`, `red_flash = s1 and s0`, `buzzer_on = s1`, `buzzer_hi = s1 and s0`).
  - `BTNU` (`rst = '1'`) hangi durumda olursa olsun FSM'i `WARM-UP`'a döndürür.
- **`rtl/core/countdown_fsm.vhd`** *(Extension 1 Geri Sayım FSM'i — Sahibi: Yusuf Asaf Yiğit)*  
  `SW0 = '1'` iken sistem `WARNING` durumuna girdiğinde `IDLE -> C3 -> C2 -> C1 -> RUN` sıralamasını 1 Hz hızında işletir. Her adımda `digit` (`3, 2, 1`) çıkışını 7-segment sürücüye gönderir. 3 saniye dolduğunda sistem hâlâ `WARNING` içindeyse `fan_run = '1'` yaparak fanı sabit `%30` (veya Week 12'de ölçülecek minimum dönme) hızında başlatır. `WARNING`'den çıkılır veya `SW0` kapatılırsa anında `IDLE`'a döner.

---

### D. Week 11 Çevre Birimi Alt Sistemleri (`rtl/peripherals/` & `rtl/core/bin2bcd.vhd`) — *Tamamlandı & Test Edildi*

| Dosya | Sahibi | İçindeki Donanım Mantığı |
| :--- | :--- | :--- |
| **`rtl/peripherals/xadc_drp_ctrl.vhd` + `xadc_interface.vhd`** | Hatip Adar Temel | Xilinx `UNISIM.XADC` (`VAUX6`, `ACQ=1` genişletilmiş örnekleme, 25 MHz ADCCLK) + saf RTL DRP okuyucu (`0x16`, `DO[15:4]` → 100 Hz `sample_valid`). |
| **`rtl/peripherals/pwm_fan.vhd`** | Furkan Şan | 5 kHz PWM sayacı (`0..19_999`), 3-to-1 Duty MUX (`0` / `6000` / `200*G10`), kayıtlı karşılaştırıcı (`motor_en`), sabit yön (`IN1=1, IN2=0`). |
| **`rtl/peripherals/buzzer_driver.vhd`** | Yusuf Asaf Yiğit | 1 kHz (`49_999`) ve 2.5 kHz (`19_999`) ton sayaçları + T-FF'ler, 2-to-1 Ton MUX, `flash` ile kesikli beep, `muted` kapılaması ve `ACTIVE_BUZZER` yedeği. |
| **`rtl/peripherals/seg7_driver.vhd`** | Yusuf Asaf Yiğit | Active-low BCD (`0..9`) → 7-segment kod çözücü (`an="1110"` sağdaki hane), `show = '0'` iken karartma. |
| **`rtl/core/bin2bcd.vhd` + `rtl/peripherals/lcd16x2_ctrl.vhd`** | Muhammet Fatih Satık | 7-bit Double-Dabble BCD dönüştürücü (3×4-bit kayıtlı hane) + HD44780 4-bit başlatma dizisi, gecikme sayacı, Satır 1 (3-to-1) ve Satır 2 (8-to-1) mesaj MUX'u. |

---

### E. Üst Seviye Bağlantı Dosyası (`rtl/gas_detector_top.vhd`)

- **`rtl/gas_detector_top.vhd`** *(Tüm Ekip)*  
  Yukarıdaki tüm modülleri (`sync_2ff`, `debouncer`, `timebase_gen`, `toggle_ff`, `warmup_counter`, `xadc_interface`, `moving_avg8`, `gas_scaler`, `g10_history_reg`, `gas_main_fsm`, `mute_ff`, `countdown_fsm`, `buzzer_driver`, `pwm_fan`, `seg7_driver`, `lcd16x2_ctrl`) birbirine bağlayan yapısal (`structural`) çatı dosyasıdır. İçinde ekstra karmaşık mantık tutulmaz; sadece sinyaller modülden modüle aktarılır ve fiziksel pinlere çıkarılır.

---

### F. Testbench Dosyaları (`tb/`) — *Week 10 + Week 11 Simülasyonları (9/9 PASS)*

Her testbench kendi kendini denetler (`check` prosedürü) ve sonunda konsola **`ALL TESTS PASSED`** yazar:

| Dosya | Hafta | Hangi Modülleri Test Eder? | Neyi Kanıtlar? |
| :--- | :---: | :--- | :--- |
| **`tb/tb_input_ffs.vhd`** | W10 | `sync_2ff`, `debouncer`, `toggle_ff`, `mute_ff` | 2 saatlik senkronizör gecikmesi, gürültülü buton sıçrama filtresi + tek `rise` darbesi, T-FF ve `mute_ff` set/clear. |
| **`tb/tb_counters.vhd`** | W10 | `timebase_gen`, `tick_counter`, `warmup_counter`, `countdown_fsm` | Tick periyotları (`MAX+1`), warm-up `0`'da durma + `BTNU` reload, Ext.1 `3→2→1→RUN` ve iptal. |
| **`tb/tb_sensor_path.vhd`** | W10 | `moving_avg8`, `gas_scaler`, `g10_history_reg` | 8-örnek hareketli ortalama, `K = 3151` ile `G10 = 0..100` ölçekleme + kırpma, `+1.0` RAPID RISE bayrağı. |
| **`tb/tb_gas_main_fsm.vhd`** | W10 | `gas_main_fsm` | Tüm durum geçişleri, `0.8/1.0` ve `3.5/4.0` histerezis bantları, direkt `SAFE↔DANGER`, `BTNU` reset ve Moore çıkışları. |
| **`tb/tb_pwm_fan.vhd`** | W11 | `pwm_fan` | `%0` (OFF), `%30` (Ext.1), `%40` (`G=4.0`), `%70` (`G=7.0`), `%100` (`G=10.0`) PWM duty oranları ve yön pinleri. |
| **`tb/tb_buzzer_driver.vhd`** | W11 | `buzzer_driver` | SAFE sessiz, WARNING sabit 1 kHz, DANGER kesikli 2.5 kHz, `muted=1` susturma ve `ACTIVE_BUZZER` modu. |
| **`tb/tb_seg7_driver.vhd`** | W11 | `seg7_driver` | `0..9` active-low segment kodları, Ext.1 `3→2→1` dizisi, geçersiz BCD ve `show='0'` karartma. |
| **`tb/tb_lcd16x2_ctrl.vhd`** | W11 | `lcd16x2_ctrl`, `bin2bcd` | Sanal HD44780 alıcı ile 4-bit init dizisi ve 6 durumun (`WARM-UP`, `SAFE`, `WARNING`, `RAPID RISE`, `DANGER 10.0`, `DANGER MUTED`) ASCII metinleri. |
| **`tb/tb_xadc_interface.vhd`** | W11 | `xadc_drp_ctrl` | `0x16` (`VAUX6`) DRP adresi, `eoc→den→drdy` zamanlaması, `DO[15:4]` yakalama ve `sample_tick` çıkışı. |

---

### G. Yardımcı Betikler ve Dokümantasyon (`scripts/`, `docs/`, `.gitignore`)

- **`scripts/create_project.tcl`:** Vivado 2015.3 üzerinde `xc7a35tcpg236-1` part numarasıyla projeyi sıfırdan kurar; `rtl/`, `constraints/`, `tb/` altındaki tüm dosyaları doğru derleme sırasıyla ekler.
- **`scripts/create_demo_project.tcl` + `rtl/demo/basys3_board_demo.vhd` + `constraints/basys3_board_demo.xdc`:** Sensör/eğitim kartı bağlamadan sadece **Basys 3 üzerindeki switch (`SW0` Ext.1, `SW7..SW1` manuel `G10`), buton (`BTNU` reset, `BTNC` mute), LED (`LD0..LD7`, `LD15..LD14` state) ve 7-segment** ile Week 10 çekirdeğini canlı FPGA üzerinde test etmek için hazır demo projesi.
- **`scripts/run_all_tests.tcl`:** Açık Vivado projesinde 4 testbench'i sırayla otomatik simüle eder.
- **`docs/week10/week10_design_notes.md`:** Week 10 lab kontrolünde asistana sunulacak donanım bağlantı şeması, blok diyagramı, FSM durum tablosu, K-map sadeleştirmeleri ve ölçekleme tablosunu içerir.
- **`.gitignore`:** Vivado'nun ürettiği geçici/büyük derleme klasörlerini (`vivado/`, `.Xil/`, `*.log`, `*.jou`) git dışına alır.

---

## 4. Temel Tasarım Kuralları

- **Tek saat domeni:** Tüm sıralı devreler `rising_edge(clk)` @ 100 MHz ile çalışır; türetilmiş saat (ripple/divided clock) yoktur.
- **Standart VHDL-93:** Vivado 2015.3 ile %100 uyumlu olacak şekilde yazılmıştır.
- **Simülasyon hızlandırma:** Zamanlama sabitleri `generic` tanımlı olduğundan testbench'ler mikrosaniyeler içinde tamamlanır.
