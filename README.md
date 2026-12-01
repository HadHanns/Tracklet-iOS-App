<div align="center">

# Tracklet

Aplikasi pencatat keuangan pribadi berbasis SwiftUI untuk iOS. Semua catatan transaksi, anggaran, dan dompet diproses langsung di perangkat tanpa server eksternal.

`SwiftUI` · `iOS 17.5+` · `Xcode 16+` · `Offline-first`

</div>

## Tampilan aplikasi

<table>
  <tr>
    <td align="center">
      <img src="screenshots/splash.png" alt="Splash screen animasi Tracklet" width="220" /><br />
      <sub>Splash screen animasi</sub>
    </td>
    <td align="center">
      <img src="screenshots/onboarding.png" alt="Onboarding Tracklet" width="220" /><br />
      <sub>Onboarding</sub>
    </td>
    <td align="center">
      <img src="screenshots/overview-light.png" alt="Overview mode terang" width="220" /><br />
      <sub>Overview (mode terang)</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="screenshots/overview-dark.png" alt="Overview mode gelap" width="220" /><br />
      <sub>Overview (mode gelap)</sub>
    </td>
    <td align="center">
      <img src="screenshots/transactions.png" alt="Daftar transaksi, pencarian, dan filter" width="220" /><br />
      <sub>Daftar transaksi &amp; filter</sub>
    </td>
    <td align="center">
      <img src="screenshots/add-transaction.png" alt="Form tambah transaksi dan scan struk" width="220" /><br />
      <sub>Tambah transaksi &amp; scan struk</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="screenshots/budgets.png" alt="Anggaran bulanan dan per kategori" width="220" /><br />
      <sub>Anggaran bulanan</sub>
    </td>
    <td align="center">
      <img src="screenshots/wallets.png" alt="Dompet dan rekening" width="220" /><br />
      <sub>Dompet &amp; rekening</sub>
    </td>
    <td align="center">
      <img src="screenshots/settings.png" alt="Pengaturan keamanan dan cadangan data" width="220" /><br />
      <sub>Pengaturan &amp; keamanan</sub>
    </td>
  </tr>
</table>

## Fitur

| Area | Kemampuan |
| --- | --- |
| Pencatatan transaksi | Tambah, edit, hapus, cari, dan filter transaksi berdasarkan tipe, kategori, dompet, serta catatan. |
| Analitik bulanan | Navigasi antar-bulan di Overview untuk melihat saldo bersih, pemasukan, pengeluaran, grafik harian, dan kategori teratas. |
| Scan struk OCR | Baca foto struk belanja secara lokal via Apple Vision untuk mengisi merchant, nominal, dan tanggal otomatis. |
| Siri &amp; Shortcuts | Catat pengeluaran cepat melalui suara atau otomasi Shortcuts menggunakan App Intents. |
| Multi-dompet | Pisahkan saldo `Cash`, `Bank Account`, `E-Wallet`, atau `Credit Card` dengan kalkulasi saldo otomatis. |
| Anggaran &amp; berulang | Atur batas pengeluaran bulanan maupun per kategori, serta jadwalkan pemasukan dan tagihan rutin tiap bulan. |
| Kustomisasi | Tambah kategori kustom beserta ikonnya, pilih mata uang (`IDR`, `USD`, `SGD`, `MYR`, `EUR`, `GBP`, `JPY`, `AUD`), dan ganti bahasa (Indonesia / Inggris). |
| Keamanan lokal | Vault terenkripsi AES-256-GCM dengan kunci di iOS Keychain, dikecualikan dari backup cloud, opsional App Lock (Face ID / Touch ID / Passcode), serta mode sembunyikan saldo. |
| Portabilitas data | Ekspor dan impor CSV (dilindungi dari *formula injection*), serta buat atau pulihkan cadangan `.tracklet` berbasis kata sandi. |

## Dependensi

- Swift Package: `SwiftUIFontIcon`, `swift-collections`, `ChartView`
- Framework Apple bawaan: `SwiftUI`, `Charts`, `Vision`, `PhotosUI`, `AppIntents`, `CryptoKit`, `LocalAuthentication`, `Security`

## Cara menjalankan

1. Kloning repositori:
   ```bash
   git clone https://github.com/HadHanns/Tracklet-iOS-App.git
   ```

2. Masuk ke direktori proyek lalu buka di Xcode:
   ```bash
   cd Tracklet-iOS-App
   open Tracklet.xcodeproj
   ```

3. Tunggu Xcode menyelesaikan pengunduhan Swift Package.

4. Pilih simulator iPhone (minimum iOS 17.5) atau perangkat iOS Anda, lalu tekan `Cmd + R`.

## Kontribusi

Proyek ini bersifat *open source*. Jika menemukan bug atau ingin mengusulkan fitur baru, silakan buka tiket di [GitHub Issues](https://github.com/HadHanns/Tracklet-iOS-App/issues).
