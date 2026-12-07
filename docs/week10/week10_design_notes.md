# Week 10 — İlk Tasarım, Devre Çizimleri ve Simülasyon Planı

Group S2.G12 — Gas Leak Detector (MQ-2 on Basys3)

Week 10 kontrol maddesi (kılavuz): *"Initial design prepared. Baseline VHDL modules
(flip-flops, counters, registers) written. First circuit sketches and simulations completed."*

---

## 1. Donanım bağlantı çizimi (training board ↔ Basys3)

```mermaid
flowchart LR
    subgraph TB["Marmara STM32 & FPGA Training Board (5 V)"]
        MQ2["MQ-2 AO (0..5 V)"]
        LEDS["Green / Yellow / Red LED"]
        BUZ["Buzzer"]
        MDRV["Motor driver IC + DC fan"]
        LCD["16x2 HD44780 LCD (R/W = GND)"]
    end
    subgraph BB["Mini breadboard"]
        DIV["47 kΩ / 10 kΩ divider + filter C<br/>max 0.88 V"]
    end
    subgraph B3["Basys3 (3.3 V I/O)"]
        XADC["JXADC1 J3 (VAUXP6) / JXADC7 K3 (VAUXN6 = GND)"]
        JC["JC1 K17 / JC2 M18 / JC3 N17"]
        JA["JA1 J1 EN / JA2 L2 IN1 / JA3 J2 IN2 / JA4 G2 buzzer"]
        JB["JB1 A14 RS / JB2 A16 E / JB3,4,7,8 D4..D7"]
        BTN["BTNU T18 / BTNC U18 / SW0 V17"]
        SEG["7-seg rightmost digit"]
    end
    MQ2 --> DIV --> XADC
    JC --> LEDS
    JA --> BUZ
    JA --> MDRV
    JB --> LCD
```

Ortak GND: training board GND ↔ Basys3 GND (zorunlu). MQ-2 ısıtıcısı ~150 mA → 5 V training board beslemesi.

Divider hesabı: `Vout = 5 V · 10k / (47k + 10k) = 0.877 V` < 1 V XADC sınırı.

---

## 2. Modül blok diyagramı (VHDL hiyerarşisi)

```mermaid
flowchart LR
    BTNU --> S1["sync_2ff"] --> D1["debouncer"] -->|rst| ALL(("tüm modüller"))
    BTNC --> S2["sync_2ff"] --> D2["debouncer"] -->|pulse| MUTE["mute_ff"]
    SW0 --> S3["sync_2ff"] --> CD["countdown_fsm"]
    CLK["100 MHz"] --> TBG["timebase_gen"]
    TBG -->|tick_100hz| XADC["xadc_interface"]
    XADC --> AVG["moving_avg8"] --> SC["gas_scaler"] -->|G10| FSM["gas_main_fsm"]
    SC --> HIS["g10_history_reg"] -->|rapid_rise| LCD["lcd16x2_ctrl"]
    TBG -->|tick_1s| WU["warmup_counter"] -->|done| FSM
    TBG -->|tick_250ms| TFF["toggle_ff (2 Hz)"]
    FSM -->|state| MUTE
    FSM -->|WARNING| CD
    FSM --> BUZ["buzzer_driver"]
    FSM --> PWM["pwm_fan"]
    CD -->|fan_run| PWM
    CD -->|digit| SEG["seg7_driver"]
    MUTE --> BUZ
    FSM --> LCD
```

---

## 3. Ana FSM — durum tablosu ve K-map'ler

| Mevcut (s1 s0) | Koşul (G10) | Sonraki |
|---|---|---|
| 00 WARM-UP | warmup_done = 0 | 00 |
| 00 WARM-UP | warmup_done = 1 | 01 |
| 01 SAFE | G10 ≥ 40 | 11 |
| 01 SAFE | 10 ≤ G10 < 40 | 10 |
| 01 SAFE | G10 < 10 | 01 |
| 10 WARNING | G10 ≥ 40 | 11 |
| 10 WARNING | G10 < 8 | 01 |
| 10 WARNING | 8 ≤ G10 < 40 | 10 |
| 11 DANGER | G10 < 8 | 01 |
| 11 DANGER | 8 ≤ G10 < 35 | 10 |
| 11 DANGER | G10 ≥ 35 | 11 |

Karşılaştırıcı çıkışları: `a = G10≥8`, `b = G10≥10`, `c = G10≥35`, `d = G10≥40`
(her zaman `d → c → b → a`, yani geçerli kombinasyonlar sınırlıdır).

### Moore çıkış K-map'leri (s1 s0 → çıkış)

| s1 \ s0 | 0 | 1 |
|---|---|---|
| **0** | Green 0 | Green 1 |
| **1** | Green 0 | Green 0 |

→ `green = s1' · s0`

| s1 \ s0 | 0 | 1 |
|---|---|---|
| **0** | 0 | 0 |
| **1** | 1 | 1 |

→ `yellow_flash = s1`, `buzzer_on = s1`

| s1 \ s0 | 0 | 1 |
|---|---|---|
| **0** | 0 | 0 |
| **1** | 0 | 1 |

→ `red_flash = s1 · s0`, `buzzer_hi (2.5 kHz) = s1 · s0`

Fiziksel LED: `led_yellow = yellow_flash · flash2Hz`, `led_red = red_flash · flash2Hz`.

### Mute flip-flop (Extension 2)

`D = (Q + BTNC_pulse · DANGER) · DANGER · rst'` → kodda: `q <= (q or set) and not clr`,
`set = btn and in_danger`, `clr = rst or not in_danger`.

---

## 4. Ölçekleme örnekleri (D0 = 420, DFS = 2500, K = 3151)

| A (ort.) | (A−D0)·K >> 16 | G |
|---|---|---|
| 420 | 0 | 0.0 |
| 628 | 10 | 1.0 (WARNING eşiği) |
| 1252 | 40 | 4.0 (DANGER eşiği) |
| 1460 | 50 | 5.0 |
| 2500 | 100 | 10.0 |
| 4000 | 196 → clamp 100 | 10.0 |

---

## 5. Week 10 simülasyonları

| Testbench | Doğruladığı | Sunan |
|---|---|---|
| `tb_input_ffs` | 2-FF senkronizör gecikmesi, debouncer (sıçrama filtresi + tek pulse), T-FF, mute FF set/clear | Yusuf |
| `tb_counters` | tick periyotları, warm-up 5→0 + reload, countdown 3→2→1→RUN + iptal | Fatih |
| `tb_sensor_path` | 8-örnek ortalama, G10 ölçekleme + clamp, RAPID RISE (+1.0 evet, +0.9 hayır) | Hatip |
| `tb_gas_main_fsm` | tüm geçişler, iki histerezis bandı, SAFE↔DANGER direkt, BTNU reset, Moore çıkışlar | Batuhan |
| (PWM sayaç ön tasarımı) | `tick_counter MAX=19 999` + karşılaştırıcı planı (`pwm_fan.vhd` iskeleti) | Furkan |

Lab'a getirilecekler: her testbench için waveform ekran görüntüsü (`docs/week10/waveforms/`),
Vivado *RTL Analysis → Schematic* ekran görüntüsü, bu dokümandaki çizimlerin el çizimi/çıktısı.
