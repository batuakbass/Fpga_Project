# Week 11 — Alt Sistemler, Birim Testbench'leri ve Modüler Kod Sunumu

**Grup:** S2.G12 — *FPGA-Based Gas Leak Detector with Fan Control (MQ-2 on Basys3)*  
**Week 11 Kılavuz Kriteri:** *"Subsystems developed and tested separately. Testbenches prepared. Modular code organization demonstrated."*

---

## 1. Week 11'de Tamamlanan 5 Alt Sistem ve Bireysel Sunum Tablosu

| Üye | Geliştirdiği Alt Sistem | Birim Testbench | Vivado Hızlı Simülasyon Süresi | Dalga Formunda Gösterilecek Kanıt |
| :--- | :--- | :--- | :--- | :--- |
| **Furkan Şan** | `rtl/peripherals/pwm_fan.vhd` | `tb_pwm_fan` | `6500ns` | `motor_in1=1, motor_in2=0`; `motor_en` duty oranları: `%0 (OFF)`, `%30 (Ext.1)`, `%40 (G=4.0)`, `%70 (G=7.0)`, `%100 (G=10.0)` |
| **Yusuf Asaf Yiğit** | `rtl/peripherals/buzzer_driver.vhd` | `tb_buzzer_driver` | `3500ns` | `SAFE` sessiz, `WARNING` sabit 1 kHz, `DANGER` 2.5 kHz kesikli (`flash` kapılı), `muted=1` susturma + `ACTIVE_BUZZER` modu |
| **Yusuf Asaf Yiğit** | `rtl/peripherals/seg7_driver.vhd` | `tb_seg7_driver` | `200ns` | `0..9` active-low segment kodları (`an="1110"`), Ext.1 `3 → 2 → 1` dizisi ve `show='0'` karartma (`an="1111"`) |
| **Muhammet Fatih Satık** | `rtl/core/bin2bcd.vhd` + `rtl/peripherals/lcd16x2_ctrl.vhd` | `tb_lcd16x2_ctrl` | `36us` | HD44780 4-bit init (`0x3×3, 0x2, 0x28, 0x0C, 0x06, 0x01`) + sanal LCD ekranında 6 senaryonun (`WARM-UP`, `SAFE`, `WARNING`, `RAPID RISE`, `DANGER 10.0`, `DANGER MUTED`) birebir ASCII metni |
| **Hatip Adar Temel** | `rtl/peripherals/xadc_drp_ctrl.vhd` + `rtl/peripherals/xadc_interface.vhd` | `tb_xadc_interface` | `500ns` | DRP adresi `0x16` (`VAUX6`), `eoc → den (1 clk) → drdy → DO[15:4]` yakalama, alt 4 bitin atılması ve `sample_tick` senkron çıkışı |
| **Batuhan Akbaş** | `rtl/gas_detector_top.vhd` + `gas_main_fsm.vhd` | `tb_gas_main_fsm` + tüm 9 TB | `550ns` | Modüler üst seviye hiyerarşi, 9/9 testbench doğrulaması ve Vivado sentez/timing raporu |

---

## 2. Vivado 2015.3'te Herhangi Bir Week 11 Grafiğini Hızlıca Açma

Projeyi güncellenmiş dosyalarla açmak için **Tcl Console**'a bir kez yazın:
```tcl
cd "C:/Users/batuh/Downloads/Digital design project"
source scripts/create_project.tcl
```

Herhangi bir testbench'in dalga formunu donmadan (~5 sn) açmak için (örnek: `tb_pwm_fan`):
```tcl
catch {close_sim -force}
set_property top tb_pwm_fan [get_filesets sim_1]
set_property -name {xsim.elaborate.mt_level} -value {off} -objects [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {6500ns} -objects [get_filesets sim_1]
launch_simulation
```
Açılınca sol kenardan **Zoom Fit** (3. büyüteç) tıklayın. Diğer testbench'ler için yukarıdaki tabloda verilen isim ve süreleri (`3500ns`, `200ns`, `36us`, `500ns`) kullanın.

---

## 3. Week 12 Donanım Testine Geçiş Kontrol Listesi
- [ ] Mini breadboard üzerinde `47 kΩ / 10 kΩ` gerilim bölücü (ve 100 nF filtre kondansatörü) kurulumunu multimetre ile `max ≤ 0.88 V` olarak doğrula.
- [ ] Marmara eğitim kartındaki 16-pin DIP motor sürücü IC pin dizilimini (`EN / IN1 / IN2`) ve buzzer tipini (pasif / aktif) teyit et.
- [ ] MQ-2'yi 5 V besleyip ortak GND'yi Basys 3 GND'ye bağla; temiz hava (`D0`) ve çakmak gazı (`DFS`) ham XADC okumalarını ölçüp `gas_detector_pkg.vhd` içine gir.
- [ ] DC motorun kararlı döndüğü en düşük PWM duty oranını ölç; `%30`'dan büyükse `C_PWM_EXT1_FIXED` sabitini güncelle.
