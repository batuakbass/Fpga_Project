# FPGA Tabanlı Gaz Kaçağı Dedektörü ve Fan Kontrolü

**Ders:** EE2003 Digital Design Lab, Grup S2.G12
**Kart:** Digilent Basys 3 (`xc7a35tcpg236-1`) + Marmara STM32 & FPGA eğitim kartı
**Araç:** Vivado 2015.3, VHDL-93

MQ-2 sensörünün analog çıkışı XADC ile okunur, 0.0–10.0 arası gaz seviyesine (G) çevrilir. Sistem bu seviyeye göre LED, buzzer, fan ve LCD'yi sürer.

## Davranış

| G | Durum | Yeşil | Sarı | Kırmızı | Buzzer | Fan | LCD 2. satır |
|---|---|---|---|---|---|---|---|
| ilk 30 s | WARM-UP | – | – | – | – | – | `WAIT xx s` |
| 0–1 | SAFE | sabit | – | – | – | – | `SAFE` |
| 1–4 | WARNING | – | 2 Hz | – | sürekli 1 kHz | – (Ek 1: %80) | `Gas Increasing` |
| 4–10 | DANGER | 2 Hz | 2 Hz | 2 Hz | kesikli 2.5 kHz | %(70 + 3·G) | `DANGER` |

- **Histerezis:** WARNING'e 1.0'da girilir, 0.8'in altında çıkılır. DANGER'a 4.0'da girilir, 3.5'in altında çıkılır.
- **Hız sınırı:** G saniyede en fazla 2.5 yükselir, en fazla 0.25 düşer. Değer ani sıçramaz, gaz kesilince alarm ve fan hemen kapanmaz. Hızlar pakette `C_RISE_SAMPLES` ve `C_FALL_SAMPLES` ile ayarlanır.
- **LED yedeği:** Aynı üç sinyal Basys 3 üzerindeki LD0 (yeşil), LD1 (sarı) ve LD2'de (kırmızı) de görünür.
- **RAPID RISE:** G bir saniye içinde 1.0 veya daha fazla artarsa LCD'nin 1. satırında görünür.
- **BTNU:** reset, WARM-UP'a döner.
- **Ek 1 (SW0 = 1):** WARNING'de 7-segment 3-2-1 sayar, sonra fan %80 ile çalışır.
- **Fan:** Motor %70'in altında duruyor, bu yüzden DANGER'da güç G ile %82'den %100'e çıkar. Fan ilk 0.5 s tam güçle kalkar.
- **Ek 2 (BTNC):** DANGER'da buzzer susar, fan çalışmaya devam eder.

## Veri yolu

```mermaid
flowchart LR
    MQ2["MQ-2 + 47k/10k bölücü"] --> XADC[xadc_interface] --> AVG[moving_avg8] --> SC[gas_scaler] --> SF[g10_slew] --> FSM[gas_main_fsm]
    SF --> HIS[g10_history_reg] --> LCD
    BTN["BTNU, BTNC, SW0"] --> SYNC["sync_2ff + debouncer"] --> FSM
    TB["timebase_gen + warmup_counter"] --> FSM
    FSM --> LED["LED'ler"]
    FSM --> BUZ[buzzer_driver]
    FSM --> PWM[pwm_fan]
    FSM --> LCD[lcd16x2_ctrl]
    FSM --> CD[countdown_fsm] --> SEG[seg7_driver]
    CD --> PWM
    FSM --> MUTE[mute_ff] --> BUZ
```

## Dosyalar

| Dosya | Görevi |
|---|---|
| `rtl/gas_detector_top.vhd` | Tüm modülleri bağlar |
| `rtl/pkg/gas_detector_pkg.vhd` | Eşikler, süreler ve kalibrasyon sabitleri |
| `rtl/primitives/sync_2ff.vhd`, `debouncer.vhd` | Buton/switch senkronizasyonu, 20 ms ark temizleme |
| `rtl/primitives/tick_counter.vhd`, `timebase_gen.vhd` | 100 Hz, 200 ms, 250 ms ve 1 s darbeleri |
| `rtl/primitives/toggle_ff.vhd`, `mute_ff.vhd` | 2 Hz flaş ve buzzer tonu; susturma belleği |
| `rtl/primitives/warmup_counter.vhd` | 30 → 0 ısınma sayacı |
| `rtl/primitives/moving_avg8.vhd`, `g10_history_reg.vhd` | 8 örnek ortalama; 1 s önceki değer |
| `rtl/core/gas_main_fsm.vhd` | 4 durumlu, histerezisli Moore FSM |
| `rtl/core/gas_scaler.vhd` | `G10 = ((A − D0) · K) >> 16`, 0–100 arası |
| `rtl/core/g10_slew.vhd` | Gaz seviyesinin yükselme ve düşme hızını sınırlar |
| `rtl/core/countdown_fsm.vhd` | Ek 1 geri sayımı |
| `rtl/core/bin2bcd.vhd` | LCD için ikilikten BCD'ye çevirici |
| `rtl/peripherals/` | XADC, fan PWM, buzzer, 7-segment ve LCD sürücüleri |
| `constraints/basys3_gas_detector.xdc` | Pin atamaları |
| `tb/` | 9 birim testbench'i + tam sistem testi (`tb_gas_detector_top`) |

## Kurulum

Vivado Tcl Console'da:

```tcl
cd "C:/Users/<kullanici>/Downloads/Digital design project"
source scripts/create_project.tcl
```

> **Dikkat:** Script `vivado/` klasörünü sıfırdan kurar, içindeki eski bitstream silinir.

Ardından **Generate Bitstream → Open Hardware Manager → Program Device**.

Tüm testler (her biri konsola `ALL TESTS PASSED` yazmalı):

```tcl
source scripts/run_all_tests.tcl
```

## Kalibrasyon

`rtl/pkg/gas_detector_pkg.vhd` içinde iki sabit vardır:

- `C_CAL_D0`: temiz havadaki XADC değeri (şu an 420)
- `C_CAL_DFS`: G = 10.0 sayılacak XADC değeri (şu an 2500)

Bölücü çıkışındaki voltajdan hesap: `XADC = V × 4096`. Örnek: 0.103 V → 420.

İki değer de öneri raporundaki başlangıç değeridir, voltmetreyle ölçülmedi. Kartta temiz havada ekranın 0.0 gösterdiği doğrulandı. 0–10 ölçeği görecelidir, ppm değildir.
