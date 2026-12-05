# DATAWISE

**Manage Your Data, Plan Your Usage.**

DATAWISE adalah aplikasi Android untuk membantu pengguna mengelola paket internet dan memantau penggunaan kuota secara lebih terencana.

Aplikasi ini membantu pengguna mencatat paket internet, melihat estimasi sisa kuota, menentukan target penggunaan harian dan mingguan, serta menerima peringatan ketika penggunaan mendekati batas yang ditentukan.

DATAWISE memanfaatkan statistik penggunaan data dari Android dan menyimpan informasi paket serta riwayat penggunaan secara lokal. Dengan begitu, pengguna dapat memahami pola pemakaian internet dan mengatur kuota agar sesuai dengan masa aktif paket.

## Mengapa DATAWISE?

Banyak pengguna internet menghadapi masalah seperti:

- Tidak mengetahui berapa banyak kuota yang aman digunakan setiap hari.
- Kuota habis sebelum masa aktif paket berakhir.
- Kesulitan memantau penggunaan beberapa kategori kuota.
- Tidak mengetahui aplikasi yang paling banyak menggunakan data.
- Tidak memiliki catatan paket internet yang pernah digunakan.

DATAWISE membantu mengatasi masalah tersebut melalui pengelolaan paket, pemantauan penggunaan, perhitungan target, dan sistem peringatan dalam satu aplikasi.

## Gambaran Aplikasi

Alur utama DATAWISE dimulai ketika pengguna masuk ke aplikasi dan mendaftarkan paket internet yang sedang digunakan.

Setelah paket tersimpan, DATAWISE menghitung target penggunaan berdasarkan kapasitas kuota dan masa aktif paket. Aplikasi kemudian membaca statistik penggunaan data seluler Android jika pengguna telah memberikan izin Usage Access.

Data penggunaan tersebut diproses untuk memperbarui estimasi pemakaian, sisa kuota, dan target penggunaan. Pengguna dapat melihat seluruh ringkasan melalui Dashboard.

Gambaran alur kerja:

```text
        DATAWISE
            |
            v
      Register / Login
            |
            v
     Tambahkan Paket
            |
            v
    Atur Kategori Kuota
            |
            v
      Aktifkan Paket
            |
            v
       Dashboard
            |
     +------+------+
     |      |      |
     v      v      v
   Monitor Planner Alert
     |      |      |
     +------+------+
            |
            v
     Riwayat Penggunaan
```

## Fitur Utama

### 1. Authentication

Pengguna dapat membuat akun, login, dan logout menggunakan email dan password.

DATAWISE menggunakan Firebase Authentication untuk mengelola identitas dan sesi pengguna.

### 2. Package Management

Pengguna dapat mengelola paket internet yang dimiliki.

Fitur ini mencakup:
- Menambahkan paket internet.
- Mengubah informasi paket.
- Menghapus atau mengarsipkan paket.
- Mengatur nama paket dan operator.
- Menentukan kapasitas kuota.
- Menentukan tanggal mulai dan berakhir.
- Melihat status paket.

DATAWISE mendukung satu paket aktif pada satu waktu untuk setiap pengguna.

### 3. Multiple Quota Management

Pengguna dapat membagi kapasitas paket menjadi beberapa kategori kuota.

Contohnya:
- Kuota Utama.
- Kuota Malam.
- Kuota Sosial.
- Kuota Aplikasi Khusus.
- Kategori kuota buatan sendiri.

Setiap kategori memiliki kapasitas dan estimasi pemakaian tersendiri.

### 4. Usage Monitor

DATAWISE dapat membaca statistik penggunaan data seluler melalui layanan Android.

Informasi yang dapat digunakan meliputi:
- Total penggunaan data seluler.
- Penggunaan berdasarkan aplikasi jika statistik tersedia.
- Data yang diterima dan dikirim.
- Periode penggunaan.
- Waktu pembaruan terakhir.

Jika izin Usage Access belum diberikan atau pembacaan otomatis tidak tersedia, pengguna dapat memasukkan penggunaan secara manual.

### 5. Usage Classification

Fitur ini memperkirakan kategori kuota yang digunakan berdasarkan aturan aplikasi dan waktu penggunaan.

Contohnya, pengguna dapat membuat aturan agar penggunaan aplikasi tertentu pada malam hari diperkirakan menggunakan kategori Kuota Malam.

Hasil klasifikasi merupakan estimasi. DATAWISE tidak mengetahui secara langsung aturan pemotongan kuota dari operator.

### 6. Data Planner

Data Planner menghitung rekomendasi penggunaan kuota berdasarkan sisa kuota dan sisa masa aktif.

Contoh:

- Sisa kuota: 20 GB.
- Sisa masa aktif: 10 hari.
- Rekomendasi penggunaan: 2 GB per hari.

Jika penggunaan meningkat, DATAWISE akan menghitung ulang target berdasarkan kondisi kuota terbaru.

### 7. Dashboard

Dashboard menjadi halaman utama untuk melihat kondisi paket internet.

Informasi yang ditampilkan meliputi:
- Paket yang sedang aktif.
- Total dan sisa kuota estimasi.
- Persentase penggunaan.
- Target penggunaan harian.
- Ringkasan penggunaan mingguan.
- Grafik penggunaan.
- Ringkasan kategori kuota.
- Status pemantauan dan waktu pembaruan.

### 8. Smart Alert

DATAWISE menyediakan notifikasi lokal berdasarkan kondisi penggunaan.

Contohnya:
- Penggunaan mendekati target harian.
- Target penggunaan harian tercapai.
- Target harian terlampaui.
- Sisa kuota utama mulai menipis.

Riwayat peringatan dapat dilihat melalui Notification Center di dalam aplikasi.

### 9. Package History

Pengguna dapat melihat paket yang sudah tidak aktif, kedaluwarsa, atau diarsipkan.

Informasi paket dan riwayat pemakaiannya tetap tersimpan sehingga pengguna dapat melihat kembali paket yang pernah digunakan.

### 10. Data Limit Warning

Pengguna dapat menentukan batas penggunaan harian.

Jika batas manual tidak ditentukan, DATAWISE dapat menggunakan target harian dari Data Planner sebagai acuan.

Peringatan diberikan ketika penggunaan mendekati atau mencapai batas yang ditentukan.

### 11. Fitur Pendukung

DATAWISE juga menyediakan beberapa fitur pendukung:
- Usage Analytics untuk melihat tren penggunaan.
- Usage Prediction untuk memperkirakan waktu kuota habis berdasarkan riwayat yang tersedia.
- Usage Schedule untuk membuat jadwal pengingat.
- Package Renewal Reminder untuk mengingatkan masa aktif paket.
- Custom Theme untuk menyesuaikan tampilan aplikasi.
- Internet Settings Shortcut untuk membuka pengaturan konektivitas Android.
- Data Export & Backup untuk mengekspor data aplikasi.

Ketersediaan dan hasil fitur analitik serta prediksi bergantung pada data penggunaan yang tersimpan.

## Manfaat DATAWISE

Dengan menggunakan DATAWISE, pengguna dapat:

1. Mengetahui estimasi sisa kuota paket internet.
2. Menentukan target penggunaan harian dan mingguan.
3. Memantau pola konsumsi data seluler.
4. Mengelola beberapa kategori kuota dalam satu paket.
5. Mengetahui aplikasi yang menggunakan data paling banyak jika statistik tersedia.
6. Mendapatkan peringatan sebelum penggunaan melewati target.
7. Menyimpan dan melihat kembali riwayat paket internet.
8. Membuat keputusan penggunaan kuota berdasarkan data yang tersedia.

## Cara Menggunakan DATAWISE

### 1. Membuat Akun

1. Buka aplikasi DATAWISE.
2. Pilih Register.
3. Masukkan nama, email, dan password.
4. Selesaikan proses registrasi.
5. Login menggunakan akun yang telah dibuat.

### 2. Memberikan Izin Usage Access

Agar DATAWISE dapat membaca statistik penggunaan data Android:

1. Buka halaman Pengaturan di DATAWISE.
2. Cari bagian Usage Access.
3. Buka pengaturan izin penggunaan Android.
4. Pilih DATAWISE.
5. Aktifkan izin Usage Access.
6. Kembali ke DATAWISE.

Jika izin belum tersedia, pengguna tetap dapat mencatat penggunaan secara manual.

### 3. Menambahkan Paket Internet

1. Buka tab Paket.
2. Pilih Tambah Paket.
3. Masukkan nama paket.
4. Pilih operator seluler.
5. Masukkan total kuota.
6. Tentukan tanggal mulai dan tanggal berakhir.
7. Atur kategori kuota jika paket memiliki pembagian kuota.
8. Simpan paket.

Pastikan kapasitas setiap kategori sesuai dengan pembagian kuota yang diberikan operator.

### 4. Mengaktifkan Paket

Pilih paket yang ingin digunakan, kemudian aktifkan paket tersebut.

DATAWISE menggunakan satu paket aktif dalam satu waktu. Ketika paket lain diaktifkan, paket aktif sebelumnya akan menjadi tidak aktif.

### 5. Memantau Penggunaan Kuota

Buka tab Beranda untuk melihat Dashboard.

Periksa informasi:
- Total kuota.
- Kuota yang telah digunakan.
- Estimasi sisa kuota.
- Target penggunaan harian.
- Ringkasan penggunaan mingguan.
- Pemakaian setiap kategori kuota.

Pastikan statistik penggunaan telah diperbarui agar informasi yang ditampilkan lebih sesuai dengan kondisi perangkat.

### 6. Mengatur Klasifikasi Kuota

Jika paket memiliki kuota malam, sosial, atau aplikasi khusus:

1. Buka detail paket.
2. Masuk ke pengaturan aturan klasifikasi.
3. Pilih aplikasi atau kelompok aplikasi.
4. Tentukan rentang waktu penggunaan.
5. Pilih kategori kuota tujuan.
6. Simpan aturan.

DATAWISE akan menggunakan aturan tersebut untuk memperkirakan alokasi penggunaan ke kategori kuota.

### 7. Melihat Notifikasi dan Riwayat

- Buka Notification Center untuk melihat peringatan penggunaan.
- Buka tab Riwayat untuk melihat paket yang telah digunakan.
- Buka halaman Analytics untuk melihat grafik dan tren penggunaan jika data mencukupi.

### 8. Mengatur Aplikasi

Melalui tab Pengaturan, pengguna dapat mengelola profil, tema aplikasi, izin, notifikasi, jadwal penggunaan, dan fitur ekspor data yang tersedia.

## Catatan Penting Mengenai Akurasi Data

DATAWISE menggunakan statistik penggunaan dari Android melalui `NetworkStatsManager`.

Karena itu, ada beberapa hal yang perlu dipahami:

- Data yang dibaca merupakan statistik penggunaan perangkat, bukan data pemotongan kuota resmi operator.
- Pembaruan statistik tidak selalu berlangsung secara real-time.
- Android dapat membatasi waktu pembaruan statistik di latar belakang.
- Estimasi kategori kuota bergantung pada aturan klasifikasi yang dibuat pengguna.
- Perbedaan antara perhitungan DATAWISE dan informasi operator dapat terjadi.
- Pengguna dapat menggunakan input manual ketika pembacaan otomatis tidak tersedia.

DATAWISE berfungsi sebagai alat bantu perencanaan dan pemantauan kuota. Aplikasi tidak dapat mematikan koneksi internet atau memblokir aplikasi secara otomatis ketika kuota habis.

## Teknologi yang Digunakan

| Teknologi | Kegunaan |
|---|---|
| Flutter | Pengembangan antarmuka aplikasi Android |
| Dart | Bahasa pemrograman utama |
| Kotlin | Integrasi dengan fitur native Android |
| Firebase Authentication | Registrasi dan autentikasi pengguna |
| SQLite (sqflite) | Penyimpanan data paket dan penggunaan secara lokal |
| Provider | State management |
| NetworkStatsManager | Membaca statistik penggunaan data Android |
| WorkManager | Menjadwalkan pemeriksaan penggunaan di latar belakang |
| fl_chart | Menampilkan grafik penggunaan |
| Local Notifications | Menampilkan peringatan dan pengingat |

## Persyaratan Sistem

- Platform: Android.
- Minimum Android: Android 10 (API 29).
- Koneksi internet diperlukan untuk proses autentikasi.
- Izin Usage Access diperlukan untuk pemantauan otomatis.
- Penyimpanan lokal menggunakan SQLite.

## Instalasi

### Menggunakan APK

1. Unduh file APK DATAWISE dari halaman Releases repository.
2. Buka file APK pada perangkat Android.
3. Izinkan instalasi dari sumber tersebut jika Android memintanya.
4. Tekan Install.
5. Buka aplikasi DATAWISE.

### Menjalankan dari Source Code

Jika ingin menjalankan proyek melalui Flutter:

```bash
git clone https://github.com/RedzyIN/datawise.git

cd datawise

git checkout integrasi/aplikasi-per-fitur

flutter pub get

flutter run
```

Untuk konfigurasi pengembangan, proyek memerlukan Flutter SDK, Android SDK, dan konfigurasi Firebase yang sesuai.

## Struktur Proyek

```text
lib/
├── core/
│   ├── constants.dart
│   ├── routes.dart
│   ├── theme.dart
│   ├── db_helper.dart
│   └── home_shell.dart
│
├── models/
│
├── repositories/
│
├── services/
│
├── features/
│   ├── auth/
│   ├── package/
│   ├── usage_monitor/
│   ├── dashboard/
│   ├── history/
│   ├── alerts/
│   ├── analytics/
│   ├── prediction/
│   ├── schedule/
│   ├── profile/
│   └── settings/
│
├── shared/
│
└── main.dart

test/
packages/
docs/
```

## Arsitektur Aplikasi

DATAWISE menggunakan pemisahan tanggung jawab agar logika aplikasi lebih mudah dikelola dan dikembangkan.

```text
UI
 |
 v
Provider
 |
 v
Service / Repository
 |
 +------ SQLite
 |
 +------ Firebase Authentication
 |
 +------ Android Native
```

Antarmuka tidak mengakses database atau MethodChannel secara langsung. Perhitungan dan pengelolaan data dilakukan melalui lapisan service dan repository.

## Pengembang

DATAWISE dikembangkan sebagai proyek kolaborasi mahasiswa Teknik Komputer.

Repository: https://github.com/RedzyIN/datawise

Platform pengembangan: Android

Framework: Flutter

---

**DATAWISE. Manage Your Data, Plan Your Usage.**
:::
