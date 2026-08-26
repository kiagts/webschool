import 'dart:io';
import 'dart:convert';

void main() async {
  final directory = Directory('lib');
  final outputFile = File('daftar_text_global_array.txt');

  // Regex menangkap semua string di dalam kutip tunggal ('...') atau ganda ("...")
  final stringRegex = RegExp(r"""(['"])(.*?)\1""");

  // Pastikan string mengandung huruf abjad
  final alphabetRegex = RegExp(r'[a-zA-Z]');

  if (!directory.existsSync()) {
    print('❌ Folder lib/ tidak ditemukan. Pastikan Anda menjalankan skrip ini di root project.');
    return;
  }

  final Set<String> allUniqueStrings = {};
  int totalFilesScanned = 0;

  print('🔍 Mulai menyisir teks global (Wajib 2 Kata, Wajib Spasi, Tanpa Underscore)...');

  try {
    for (var entity in directory.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        totalFilesScanned++;
        try {
          final lines = entity.readAsLinesSync();

          for (final line in lines) {
            final trimmedLine = line.trim();

            // 1. FILTER BARIS: Abaikan import, print, atau yang sudah ditranslate
            if (trimmedLine.startsWith('import ') ||
                trimmedLine.startsWith('export ') ||
                trimmedLine.startsWith('part ') ||
                trimmedLine.contains('AppHelper.translate') ||
                trimmedLine.contains('print(') ||
                trimmedLine.contains('debugPrint(') ||
                trimmedLine.contains('throw Exception') ||
                trimmedLine.contains('Logger(')) {
              continue;
            }

            final matches = stringRegex.allMatches(line);

            for (final match in matches) {
              final capturedText = match.group(2) ?? '';
              final trimmedText = capturedText.trim();

              // 2. FILTER SPASI: Wajib ada spasi
              if (!trimmedText.contains(' ')) continue;

              // 3. FILTER 2 KATA: Pecah berdasarkan spasi dan pastikan minimal ada 2 kata
              final words = trimmedText.split(RegExp(r'\s+'));
              if (words.length < 2) continue;

              // 4. FILTER ANTI-KEY: Tidak boleh mengandung underscore '_' (membuang key/variabel)
              if (trimmedText.contains('_')) continue;

              // 5. FILTER ABJAD: Harus mengandung huruf abjad (bukan sekadar simbol/angka)
              if (!alphabetRegex.hasMatch(trimmedText)) continue;

              // 6. FILTER FORMAT: Abaikan path asset atau URL
              if (trimmedText.startsWith('assets/') || trimmedText.startsWith('/') || trimmedText.startsWith('http://') || trimmedText.startsWith('https://')) {
                continue;
              }

              // Jika lolos semua filter super ketat di atas, masukkan ke Array Global
              allUniqueStrings.add(capturedText);
            }
          }
        } catch (e) {
          print('⚠️ Gagal membaca file: ${entity.path}\nError: $e');
        }
      }
    }
  } catch (e) {
    print('❌ Terjadi kesalahan: $e');
    return;
  }

  print('📝 Menyimpan array ke ${outputFile.path}...');

  try {
    final sink = outputFile.openWrite();

    // Ubah ke List dan urutkan sesuai abjad (A-Z) agar rapi
    final sortedList = allUniqueStrings.toList()..sort();

    // Menggunakan JsonEncoder agar langsung berformat Array JSON murni ["...", "..."]
    final encoder = JsonEncoder.withIndent('  ');
    final arrayString = encoder.convert(sortedList);

    // Tulis murni HANYA array-nya ke dalam file
    sink.writeln(arrayString);

    await sink.close();

    print('✅ Selesai!');
    print('Total file di-scan: $totalFilesScanned');
    print('Ditemukan ${sortedList.length} teks unik (Min. 2 kata).');
    print('Silakan buka "daftar_text_global_array.txt", copy semua isinya, dan kirimkan ke sini!');
  } catch (e) {
    print('❌ Gagal menulis file output: $e');
  }
}
