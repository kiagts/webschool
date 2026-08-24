import 'dart:io';

void main() async {
  // Hanya mencari di dalam folder lib/
  final directory = Directory('lib');

  // File tempat menyimpan hasil output
  final outputFile = File('daftar_text_hardcode.txt');

  // Regex untuk mencari pola Text("...") atau Text('...')
  final regex = RegExp(r"""Text\(\s*['"](.*?)['"]""");

  if (!directory.existsSync()) {
    print('Folder lib/ tidak ditemukan. Pastikan Anda menjalankan script ini di root project Flutter.');
    return;
  }

  // Map untuk menyimpan sementara hasil { 'path_file': jumlah_hardcode }
  final Map<String, int> fileResults = {};

  int totalMatchCount = 0;
  int totalFilesWithHardcode = 0;

  print('Mulai mencari Text hardcode dan menghitungnya per file...');

  // Looping semua file di dalam folder lib dan sub-foldernya
  for (var entity in directory.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      final lines = entity.readAsLinesSync();
      int fileMatchCount = 0;

      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];

        // Cek apakah baris ini memiliki Text("...") tapi BUKAN AppHelper.translate
        if (regex.hasMatch(line) && !line.contains('AppHelper.translate')) {
          fileMatchCount++;
        }
      }

      // Jika ditemukan hardcode, simpan ke dalam Map
      if (fileMatchCount > 0) {
        fileResults[entity.path] = fileMatchCount;
        totalMatchCount += fileMatchCount;
        totalFilesWithHardcode++;
      }
    }
  }

  // Mengubah Map menjadi List dan MENGURUTKAN dari yang terbesar (descending)
  final sortedResults = fileResults.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

  // Buka stream untuk menulis ke file .txt
  final sink = outputFile.openWrite();
  sink.writeln('=== DAFTAR FILE & JUMLAH TEXT HARDCODE (DIURUTKAN) ===');
  sink.writeln('Waktu scan: ${DateTime.now()}\n');

  // Menulis data yang sudah diurutkan ke dalam file
  for (var entry in sortedResults) {
    sink.writeln('${entry.key} -> ${entry.value} widget');
  }

  // Tulis rekapitulasi di akhir file
  sink.writeln('\n=== KESIMPULAN ===');
  sink.writeln('Total File: $totalFilesWithHardcode file');
  sink.writeln('Total Hardcode: $totalMatchCount widget Text');

  // Tutup file stream
  await sink.close();

  print('Selesai!');
  print('Ditemukan $totalMatchCount widget Text yang masih hardcode di $totalFilesWithHardcode file.');
  print('Daftar lengkap telah disimpan ke dalam file: ${outputFile.path}');
}
