/// Sumber waktu yang dipakai repository untuk keputusan berbasis tanggal.
///
/// Default-nya jam dinding perangkat. Pengujian dapat menyuntikkan waktu tetap
/// agar aturan masa aktif paket tidak bergantung pada tanggal kalender saat
/// pengujian dijalankan, sementara perilaku produksi tidak berubah.
typedef Clock = DateTime Function();
