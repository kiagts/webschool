import 'dart:io';

void main() async {
  final directory = Directory('lib');

  // ===========================================================================
  // KAMUS KHUSUS 4 FILE COMPETITION (DETAIL, MONITORING, PARTICIPANT, PLAYER)
  // ===========================================================================
  final Map<String, String> dictionary = {
    r"You must be logged in to join this competition.": r'"must_be_logged_in_to_join"',
    r"This competition is exclusively tailored and not available for your role (${userRole.capitalizeFirst}).": r'"competition_exclusive_role_warning", args: [userRole.capitalizeFirst ?? ""]',
    r"This competition is highly restricted and not available for your institution.": r'"competition_restricted_institution_warning"',
    r"You are already registered and ready for this competition.": r'"already_registered_ready_competition"',
    r"Competition no longer exists.": r'"competition_no_longer_exists"',
    r"Registration failed. The quota is already full.": r'"registration_failed_quota_full"',
    r"Registration Successful!": r'"registration_successful_title"',
    r"Welcome aboard! You are officially registered for this competition.": r'"welcome_officially_registered"',
    r"Registration Failed": r'"registration_failed_title"',
    r"Unknown Stage": r'"unknown_stage"',
    r"TBA": r'"tba"',
    r"VIEW": r'"view_caps"',
    r"ENTER": r'"enter_caps"',

    r"Unassigned / Lobby": r'"unassigned_lobby"',
    r"Squad $key": r'"squad_name_placeholder", args: [key]',
    r"Squad ${e.id.substring(0, 4)}": r'"squad_name_placeholder", args: [e.id.substring(0, 4)]',
    r"Arena / Room $key": r'"arena_room_placeholder", args: [key]',
    r"Evaluated & Finalized by System": r'"evaluated_finalized_system"',
    r"Berikut simulasi kelulusan berdasarkan kriteria: ${s.passingCriteriaType?.name.toUpperCase() ?? 'SCORE'}. Harap tinjau kembali sebelum dikunci ke database.": r'"passing_simulation_criteria_warning", args: [s.passingCriteriaType?.name.toUpperCase() ?? "SCORE"]',
    r"Memenuhi Syarat (${passedEntities.length} ${s.isTeamBased == true ? 'Regu' : 'Operative'})": r'"meet_requirements_count", args: [passedEntities.length.toString(), s.isTeamBased == true ? "Regu" : "Operative"]',
    r"Tereliminasi (${failedEntities.length} ${s.isTeamBased == true ? 'Regu' : 'Operative'})": r'"eliminated_count", args: [failedEntities.length.toString(), s.isTeamBased == true ? "Regu" : "Operative"]',
    r"Gagal melakukan finalisasi: $e": r'"failed_to_finalize", args: [e.toString()]',
    r"[Commander]: $message": r'"commander_message_prefix", args: [message]',
    r"[Commander]: $pauseMessage": r'"commander_message_prefix", args: [pauseMessage ?? ""]',
    r"Pesan berhasil dikirim.": r'"message_sent_successfully"',
    r"Gagal mengirim pesan: $e": r'"failed_to_send_message", args: [e.toString()]',
    r"Operasi dilanjutkan.": r'"operation_resumed"',
    r"Operasi dijeda.": r'"operation_paused"',
    r"Gagal menjeda/melanjutkan: $e": r'"failed_pause_resume", args: [e.toString()]',
    r"Gagal mereset operasi: $e": r'"failed_reset_operation", args: [e.toString()]',
    r"Misi dihentikan paksa oleh Commander (Pelanggaran).": r'"mission_force_stopped_violation"',
    r"Suspended in Live Monitoring by Admin.": r'"suspended_live_monitoring_admin"',
    r"Operative berhasil disuspend.": r'"operative_suspended_successfully"',
    r"Gagal melakukan suspend: $e": r'"failed_to_suspend", args: [e.toString()]',
    r"Misi diselesaikan manual oleh Commander.": r'"mission_completed_manually_commander"',
    r"Marked as Done in Live Monitoring by Admin.": r'"marked_done_live_monitoring"',
    r"Operasi ditandai selesai.": r'"operation_marked_completed"',
    r"Gagal menandai selesai: $e": r'"failed_mark_completed", args: [e.toString()]',
    r"Reactivated in Live Monitoring by Admin.": r'"reactivated_live_monitoring"',
    r"Gagal membuka akses: $e": r'"failed_open_access", args: [e.toString()]',
    r"Anonim": r'"anonymous"',

    r"Status peserta berhasil diubah menjadi ${newStatus.name.toUpperCase()}": r'"participant_status_changed_success", args: [newStatus.name.toUpperCase()]',
    r"Gagal mengubah status: $e": r'"failed_change_status", args: [e.toString()]',
    r"Peserta tidak ditemukan.": r'"participant_not_found"',
    r"Log panggung berhasil diperbarui.": r'"stage_log_updated_successfully"',
    r"Data peserta berhasil dihapus secara permanen.": r'"participant_data_deleted_permanently"',
    r"Gagal menghapus peserta: $e": r'"failed_delete_participant", args: [e.toString()]',

    r"Aktivitas Mencurigakan": r'"suspicious_activity_title"',
    r"Dilarang melakukan aktivitas di luar terminal misi selama deployment berlangsung. Pelanggaran berulang akan mengeliminasi Anda secara otomatis.": r'"mission_terminal_violation_warning"',
    r"Sesi ujian tidak ditemukan.": r'"exam_session_not_found"',
    r"Initial sequence failed: $e": r'"initial_sequence_failed", args: [e.toString()]',
    r"Sesi dihentikan oleh sistem/pengawas.": r'"session_stopped_by_system"',
    r"Operative keluar dari antarmuka terminal misi.": r'"operative_left_terminal_interface"',
    r"Failed to transmit data: $e": r'"failed_to_transmit_data", args: [e.toString()]',
    r"MISSION ACCOMPLISHED": r'"mission_accomplished_caps"',
    r"You secured a score of $displayScore%.": r'"secured_score_message", args: [displayScore.toString()]',
    r"MISSION FAILED": r'"mission_failed_caps"',
    r"AWAITING EVALUATION": r'"awaiting_evaluation_caps"',
    r"You secured a score of $displayScore%. The final ranking evaluation is in progress.": r'"secured_score_evaluating_message", args: [displayScore.toString()]',
  };

  // 🚀 OPTIMASI 1: Pre-Compile Regex
  final Map<String, RegExp> compiledRegexes = {};
  dictionary.forEach((originalText, translationKey) {
    String escapedText = RegExp.escape(originalText);
    compiledRegexes[originalText] = RegExp(r"(['" + r'"]' + r")(" + escapedText + r")\1");
  });

  bool globalAutoApprove = false;
  int totalReplacements = 0;
  int totalFilesModified = 0;

  print('\n🔍 Memulai Proses Replace Khusus Biometrik (Versi TURBO 🚀)...\n');

  for (var file in directory.listSync(recursive: true)) {
    if (file is! File || !file.path.endsWith('.dart')) continue;

    // Supaya sangat cepat, skip file yang bukan target kita
    if (!file.path.contains('biometric_list_controller.dart') &&
        !file.path.contains('face_registration_controller.dart') &&
        !file.path.contains('face_verification_controller.dart') &&
        !file.path.contains('fast_face_verification_controller.dart') &&
        !file.path.contains('face_registration_view.dart')) {
      continue;
    }

    List<String> lines = file.readAsLinesSync();
    bool fileModified = false;
    bool fileAutoApprove = false;

    for (int i = 0; i < lines.length; i++) {
      String line = lines[i];

      if (line.contains('AppHelper.translate')) continue;

      dictionary.forEach((originalText, translationKey) {
        // 🚀 OPTIMASI 2: Fast-Path String.contains()
        if (!line.contains(originalText)) return;

        RegExp regex = compiledRegexes[originalText]!;

        if (regex.hasMatch(line)) {
          String newLine = line.replaceAllMapped(regex, (match) {
            // PERUBAHAN PENTING: Menghilangkan tanda kutip baku agar bisa menerima argumen!
            return 'AppHelper.translate($translationKey)';
          });

          if (line != newLine) {
            if (globalAutoApprove || fileAutoApprove) {
              line = newLine;
              fileModified = true;
              totalReplacements++;
            } else {
              print('\n' + '=' * 80);
              print('📄 File  : ${file.path} (Baris ${i + 1})');
              print('🔍 Awal  : ${line.trim()}');
              print('✨ Ubah  : ${newLine.trim()}');
              print('-' * 80);

              while (true) {
                stdout.write('👉 Terapkan? [y=Ya | n=Lewati | f=Ya Semua File | a=Auto All | q=Batal]: ');
                String? response = stdin.readLineSync()?.toLowerCase().trim();

                if (response == 'y') {
                  line = newLine;
                  fileModified = true;
                  totalReplacements++;
                  break;
                } else if (response == 'n') {
                  break;
                } else if (response == 'f') {
                  fileAutoApprove = true;
                  line = newLine;
                  fileModified = true;
                  totalReplacements++;
                  break;
                } else if (response == 'a') {
                  globalAutoApprove = true;
                  line = newLine;
                  fileModified = true;
                  totalReplacements++;
                  break;
                } else if (response == 'q') {
                  print('\n🛑 Proses dibatalkan oleh pengguna.');
                  return;
                } else {
                  print('⚠️ Pilihan tidak valid.');
                }
              }
            }
          }
        }
      });
      lines[i] = line;
    }

    if (fileModified) {
      file.writeAsStringSync(lines.join('\n'));
      totalFilesModified++;
    }
  }

  print('\n=== ✨ SELESAI ✨ ===');
  print('Total file biometrik yang diubah : $totalFilesModified file');
  print('Total replace text               : $totalReplacements item');
}
