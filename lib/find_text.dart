import 'dart:io';

void main() async {
  // Hanya mencari di dalam folder lib/
  final directory = Directory('lib');

  // File tempat menyimpan hasil output
  final outputFile = File('daftar_text_hardcode.txt');

  // Regex 1: Untuk menangkap pola Text("..."), Text('...'), atau Text(r"...")
  final regex = RegExp(r"""Text\(\s*r?['"](.*?)['"]""");

  // Regex 2: Untuk memastikan string yang ditangkap mengandung SETIDAKNYA satu abjad (a-z atau A-Z)
  final alphabetRegex = RegExp(r'[a-zA-Z]');

  // Pengecekan awal keberadaan folder
  if (!directory.existsSync()) {
    print('❌ Folder lib/ tidak ditemukan. Pastikan Anda menjalankan skrip ini di root project Flutter.');
    return;
  }

  // Map untuk menyimpan hasil { 'path_file': ['Teks 1', 'Teks 2', ...] }
  final Map<String, List<String>> fileResults = {};

  int totalMatchCount = 0;
  int totalFilesWithHardcode = 0;

  print('🔍 Mulai mencari Text hardcode (berisi kata/huruf) per file...');

  try {
    // Looping semua file di dalam folder lib dan sub-foldernya secara asinkron
    for (var entity in directory.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        try {
          // Membaca baris secara aman
          final lines = entity.readAsLinesSync();
          final List<String> capturedTextsInFile = [];

          for (final line in lines) {
            // Abaikan baris jika sudah menggunakan AppHelper.translate
            if (line.contains('AppHelper.translate')) continue;

            // Cari SEMUA kecocokan Text() dalam satu baris
            final matches = regex.allMatches(line);

            for (final match in matches) {
              // Ambil teks yang ada di dalam tanda kutip
              final capturedText = match.group(1) ?? '';

              // BULLET-PROOF: Pastikan teks yang ditangkap memiliki setidaknya 1 huruf abjad.
              if (alphabetRegex.hasMatch(capturedText)) {
                capturedTextsInFile.add(capturedText);
              }
            }
          }

          // Jika ditemukan hardcode abjad, simpan Array-nya ke dalam Map
          if (capturedTextsInFile.isNotEmpty) {
            // Normalisasi path agar menggunakan '/' sebagai pemisah (cross-platform)
            final normalizedPath = entity.path.replaceAll(r'\', '/');

            fileResults[normalizedPath] = capturedTextsInFile;
            totalMatchCount += capturedTextsInFile.length;
            totalFilesWithHardcode++;
          }
        } catch (e) {
          print('⚠️ Gagal membaca file (Mungkin encoding bukan UTF-8): ${entity.path}\nError: $e');
        }
      }
    }
  } catch (e) {
    print('❌ Terjadi kesalahan saat membaca direktori lib: $e');
    return;
  }

  // Mengurutkan hasil berdasarkan PATH FILE secara alfabetis (A-Z)
  final sortedResults = fileResults.entries.toList()..sort((a, b) => a.key.compareTo(b.key));

  print('📝 Menyimpan hasil ke ${outputFile.path}...');

  try {
    // Buka stream untuk menulis ke file .txt
    final sink = outputFile.openWrite();
    sink.writeln('=== DAFTAR FILE & TEXT HARDCODE (DIURUTKAN BERDASARKAN PATH) ===');
    sink.writeln('Waktu scan: ${DateTime.now()}\n');

    // Menulis data yang sudah diurutkan ke dalam file
    for (var entry in sortedResults) {
      final path = entry.key;
      final textArray = entry.value;

      // Menulis path file dan jumlahnya
      sink.writeln('$path -> ${textArray.length} widget');

      // Menulis array kata tepat di bawah path-nya
      final arrayFormatted = textArray.map((text) => '"$text"').join(', ');
      sink.writeln('  [$arrayFormatted]\n'); // Tambahan spasi indentasi dan enter kosong agar mudah dibaca
    }

    // Tulis rekapitulasi di akhir file
    sink.writeln('=== KESIMPULAN ===');
    sink.writeln('Total File: $totalFilesWithHardcode file');
    sink.writeln('Total Hardcode: $totalMatchCount widget Text');

    // Tutup file stream
    await sink.close();

    print('✅ Selesai!');
    print('📊 Ditemukan $totalMatchCount widget Text (berisi kata/huruf) yang masih hardcode di $totalFilesWithHardcode file.');
  } catch (e) {
    print('❌ Gagal menulis atau menyimpan ke file output: $e');
  }
}
