import 'dart:io';

void main() {
  final directory = Directory('lib');

  // ===========================================================================
  // KAMUS PEMETAAN KODE - BATCH 2
  // ===========================================================================
  final Map<String, String> dictionary = {
    // -------------------------------------------------------------------------
    // TEKS DENGAN VARIABEL (INTERPOLASI)
    // -------------------------------------------------------------------------
    r'Error: ${snapshot.error}': r'AppHelper.translate("error_snapshot", args: [snapshot.error.toString()])',
    r'${replyController.currentPage.value} / ${replyController.totalPages.value}': r'AppHelper.translate("page_out_of_total", args: [replyController.currentPage.value.toString(), replyController.totalPages.value.toString()])',
    r'${items.length} data belum terkirim ke cloud': r'AppHelper.translate("data_not_sent_to_cloud", args: [items.length.toString()])',
    r'$showing hasil pencarian': r'AppHelper.translate("search_results_showing", args: [showing.toString()])',
    r'20 terbaru (Total: $total)': r'AppHelper.translate("latest_20_total", args: [total.toString()])',
    r'$dateStr • In: $inStr - Out: $outStr': r'AppHelper.translate("attendance_in_out_format", args: [dateStr.toString(), inStr.toString(), outStr.toString()])',
    r'Printed on: $currentDate': r'AppHelper.translate("printed_on_date", args: [currentDate.toString()])',
    r'${questions.length} Questions': r'AppHelper.translate("questions_count", args: [questions.length.toString()])',
    r'Enter mark (Max: $maxMark)': r'AppHelper.translate("enter_mark_max", args: [maxMark.toString()])',
    r'Mark cannot exceed $maxMark': r'AppHelper.translate("mark_cannot_exceed", args: [maxMark.toString()])',
    r'• ${controller.getTeacherName(id)}': r'AppHelper.translate("teacher_name_bullet", args: [controller.getTeacherName(id).toString()])',
    r'#${(transaction.id.length > 8 ? transaction.id.substring(0, 8) : transaction.id).toUpperCase()}': r'AppHelper.translate("transaction_id_format", args: [(transaction.id.length > 8 ? transaction.id.substring(0, 8) : transaction.id).toUpperCase().toString()])',
    r'Date: $dateStr': r'AppHelper.translate("date_format_str", args: [dateStr.toString()])',
    r'Are you sure you want to delete ${selectedQuestions.length} selected questions?': r'AppHelper.translate("delete_selected_questions_confirm", args: [selectedQuestions.length.toString()])',
    r'Variations: ${formController.numVariations.value}': r'AppHelper.translate("variations_count", args: [formController.numVariations.value.toString()])',
    r'Variation ${index + 1}': r'AppHelper.translate("variation_index", args: [(index + 1).toString()])',
    r'Preview Imported Questions (${controller.importedQuestions.length})': r'AppHelper.translate("preview_imported_questions", args: [controller.importedQuestions.length.toString()])',
    r'Mark: ${q.mark} | Timer: ${q.timer}s': r'AppHelper.translate("mark_timer_format", args: [q.mark.toString(), q.timer.toString()])',
    r'Failed to save: $e': r'AppHelper.translate("failed_to_save", args: [e.toString()])',
    r'Cannot swap between classes ($oldClassName to $newClassName)': r'AppHelper.translate("cannot_swap_classes", args: [oldClassName.toString(), newClassName.toString()])',
    r'W: ${mark.weight.toInt()}% | Max: ${mark.maxScore.toInt()}': r'AppHelper.translate("weight_max_format", args: [mark.weight.toInt().toString(), mark.maxScore.toInt().toString()])',
    r'📝 ${permission.reason}': r'AppHelper.translate("reason_note", args: [permission.reason.toString()])',
    r'Select All (${controller.filteredStudents.length})': r'AppHelper.translate("select_all_count", args: [controller.filteredStudents.length.toString()])',
    r'Siswa di ${targetClass.name}': r'AppHelper.translate("students_in_class", args: [targetClass.name.toString()])',
    r'${controller.targetClassStudents.length} Terdaftar': r'AppHelper.translate("registered_count", args: [controller.targetClassStudents.length.toString()])',
    r'Berhasil: ${successes.length}  |  Dilewati: ${skips.length}': r'AppHelper.translate("success_skipped_count", args: [successes.length.toString(), skips.length.toString()])',
    r'(${timeRange.format(context)})': r'AppHelper.translate("time_range_format", args: [timeRange.format(context).toString()])',
    r'📝 ${info.note}': r'AppHelper.translate("info_note", args: [info.note.toString()])',
    r'Slot $slots': r'AppHelper.translate("slot_format", args: [slots.toString()])',
    r'You Have ${data.totalUndone} Undone Tasks': r'AppHelper.translate("you_have_undone_tasks", args: [data.totalUndone.toString()])',
    r'${data.totalTaskInProress} Tasks are in progress': r'AppHelper.translate("tasks_are_in_progress", args: [data.totalTaskInProress.toString()])',

    // -------------------------------------------------------------------------
    // TEKS STATIS MURNI
    // -------------------------------------------------------------------------
    r'Data peserta ': r'AppHelper.translate("participant_data_label")',
    r'CONFIRM': r'AppHelper.translate("confirm_upper")',
    r'Gagal memuat daftar Arena.': r'AppHelper.translate("failed_load_arena_list")',
    r'Anda yakin ingin membongkar arena ': r'AppHelper.translate("disassemble_arena_confirm")',
    r'Keluarkan Entitas ': r'AppHelper.translate("remove_entity")',
    r'Anda yakin ingin membongkar regu ': r'AppHelper.translate("disassemble_squad_confirm")',
    r'Keluarkan Operative ': r'AppHelper.translate("remove_operative")',
    r'Prev': r'AppHelper.translate("prev_label")',
    r'Next': r'AppHelper.translate("next_label")',
    r'Tidak ada data untuk diekspor': r'AppHelper.translate("no_data_to_export")',
    r'File Excel berhasil diekspor!': r'AppHelper.translate("excel_exported_successfully")',
    r'Gagal mengekspor file Excel.': r'AppHelper.translate("failed_export_excel")',
    r'Pindahkan ke Kordinat': r'AppHelper.translate("move_to_coordinate")',
    r'Masukkan Latitude dan Longitude untuk memusatkan area peta secara spesifik.': r'AppHelper.translate("enter_lat_long_center_map")',
    r'Gambar Area Sekolah': r'AppHelper.translate("draw_school_area")',
    r'Selesai': r'AppHelper.translate("done_label")',
    r'Tap pada peta untuk menambah titik batas area sekolah. Minimal 3 titik.': r'AppHelper.translate("tap_map_add_boundary")',
    r'Belum ada petugas absensi terpilih.': r'AppHelper.translate("no_attendance_officer_selected")',
    r'Ubah Pengaturan': r'AppHelper.translate("change_settings")',
    r'Tambah Petugas Baru': r'AppHelper.translate("add_new_officer")',
    r'Tidak ditemukan pegawai': r'AppHelper.translate("no_employee_found")',
    r'Gunakan salah satu cara di bawah ini untuk mendata kehadiran.': r'AppHelper.translate("use_methods_to_record_attendance")',
    r'Tidak ada siswa ditemukan.': r'AppHelper.translate("no_student_found")',
    r'Antrean Offline': r'AppHelper.translate("offline_queue")',
    r'Semua data telah tersinkron': r'AppHelper.translate("all_data_synced")',
    r'Riwayat': r'AppHelper.translate("history_label")',
    r'Tidak ada data ditemukan.': r'AppHelper.translate("no_data_found")',
    r'Semua Orang': r'AppHelper.translate("everyone_label")',
    r'Hanya Guru': r'AppHelper.translate("only_teachers")',
    r'Hanya Siswa': r'AppHelper.translate("only_students")',
    r'Kelas Spesifik': r'AppHelper.translate("specific_class")',
    r'Tidak ada kelas yang tersedia.': r'AppHelper.translate("no_classes_available")',
    r'Kosongkan jika ingin mengikuti pengaturan jam harian sekolah.': r'AppHelper.translate("leave_blank_for_daily_hours")',
    r'Siswa tidak bisa lagi absen di acara ini jika diaktifkan.': r'AppHelper.translate("student_cannot_attend_if_enabled")',
    r'Daftar Kelas Target': r'AppHelper.translate("target_class_list")',
    r'Tidak ada kelas spesifik yang dipilih.': r'AppHelper.translate("no_specific_class_selected")',
    r'Belum ada acara khusus yang dibuat.': r'AppHelper.translate("no_special_event_created")',
    r'Lihat Records': r'AppHelper.translate("view_records")',
    r'Attendance Settings': r'AppHelper.translate("attendance_settings")',
    r'Tidak ada jadwal slot mapel hari ini.': r'AppHelper.translate("no_subject_slot_today")',
    r'Monitor and export institutional attendance records': r'AppHelper.translate("monitor_export_attendance")',
    r'No attendance history found.': r'AppHelper.translate("no_attendance_history")',
    r'Aturan & Jam Kerja': r'AppHelper.translate("rules_working_hours")',
    r'Monitor attendance records': r'AppHelper.translate("monitor_attendance_records")',
    r'Hari Libur': r'AppHelper.translate("holiday_label")',
    r'Pulang Cepat': r'AppHelper.translate("early_leave")',
    r'Masuk Terlambat': r'AppHelper.translate("late_arrival")',
    r'Jam Khusus': r'AppHelper.translate("special_hours")',
    r'Lainnya': r'AppHelper.translate("others_label")',
    r'Semua (Guru & Siswa)': r'AppHelper.translate("all_teachers_students")',
    r'Kosongkan jika ingin mengikuti pengaturan master sekolah.': r'AppHelper.translate("leave_blank_for_master_settings")',
    r'Jika aktif, scanner absen reguler tetap bisa digunakan.': r'AppHelper.translate("regular_scanner_can_be_used")',
    r'Tidak ada special case yang ditemukan.': r'AppHelper.translate("no_special_case_found")',
    r'Monitor your attendance records and percentage': r'AppHelper.translate("monitor_attendance_percentage")',
    r'Menyiapkan jadwal hari ini...': r'AppHelper.translate("preparing_today_schedule")',
    r'Tidak ada jadwal absensi hari ini': r'AppHelper.translate("no_attendance_schedule_today")',
    r'Manage study programs, question banks, and learning materials': r'AppHelper.translate("manage_study_programs")',
    r'Ya, Lanjutkan': r'AppHelper.translate("yes_continue")',
    r'Pause Ujian': r'AppHelper.translate("pause_exam")',
    r'Kirim Pesan ke Siswa': r'AppHelper.translate("send_message_to_student")',
    r'Tidak ada catatan pelanggaran.': r'AppHelper.translate("no_violation_records")',
    r'Delete Word': r'AppHelper.translate("delete_word")',
    r'Do you want to remove ': r'AppHelper.translate("do_you_want_to_remove")',
    r'Delete': r'AppHelper.translate("delete_label")',
    r'No words selected yet.': r'AppHelper.translate("no_words_selected")',
    r'Analisis Statistik Lengkap': r'AppHelper.translate("complete_statistical_analysis")',
    r'Peserta belum memulai ujian': r'AppHelper.translate("participant_not_started_exam")',
    r'Token Ujian': r'AppHelper.translate("exam_token")',
    r'EXAM TOKEN CREDENTIALS': r'AppHelper.translate("exam_token_credentials")',
    r'Online Exam Title:': r'AppHelper.translate("online_exam_title")',
    r'Associated Classrooms:': r'AppHelper.translate("associated_classrooms")',
    r'FOLD HERE': r'AppHelper.translate("fold_here")',
    r'Strictly confidential. Do not share.': r'AppHelper.translate("strictly_confidential")',
    r'LOGO': r'AppHelper.translate("logo_label")',
    r'BELUM MULAI': r'AppHelper.translate("not_started_yet")',
    r'Delete Exam': r'AppHelper.translate("delete_exam")',
    r'Are you sure you want to delete this exam? All related student exam results will also be permanently deleted. This action cannot be undone.': r'AppHelper.translate("delete_exam_confirm")',
    r'Akses Kamera Ditolak': r'AppHelper.translate("camera_access_denied")',
    r'Buka Pengaturan': r'AppHelper.translate("open_settings")',
    r'Cek Ulang Izin': r'AppHelper.translate("recheck_permissions")',
    r'Instructions': r'AppHelper.translate("instructions_label")',
    r'Question Overview': r'AppHelper.translate("question_overview")',
    r'Previous': r'AppHelper.translate("previous_label")',
    r'Scan End Token': r'AppHelper.translate("scan_end_token")',
    r'End Token Required': r'AppHelper.translate("end_token_required")',
    r'Reviewing submission': r'AppHelper.translate("reviewing_submission")',
    r'Attachment': r'AppHelper.translate("attachment_label")',
    r'Grade Answer': r'AppHelper.translate("grade_answer")',
    r'Validation saved successfully!': r'AppHelper.translate("validation_saved_successfully")',
    r'Grade Question': r'AppHelper.translate("grade_question")',
    r'Scan QR Code': r'AppHelper.translate("scan_qr_code")',
    r'Pilih Kelas': r'AppHelper.translate("select_class")',
    r'Ujian tidak ditemukan': r'AppHelper.translate("exam_not_found")',
    r'Platform yang Didukung': r'AppHelper.translate("supported_platforms")',
    r'Token': r'AppHelper.translate("token_label")',
    r'Scan QR': r'AppHelper.translate("scan_qr")',
    r'Token Manual': r'AppHelper.translate("manual_token")',
    r'A4': r'AppHelper.translate("a4_paper")',
    r'Legal': r'AppHelper.translate("legal_paper")',
    r'Manage and organize exam events': r'AppHelper.translate("manage_exam_events")',
    r'EVENT DETAILS': r'AppHelper.translate("event_details")',
    r'DATES': r'AppHelper.translate("dates_label")',
    r'STATUS': r'AppHelper.translate("status_label")',
    r'ACTIONS': r'AppHelper.translate("actions_label")',
    r'Participating Classes': r'AppHelper.translate("participating_classes")',
    r'No classes assigned to this event.': r'AppHelper.translate("no_classes_assigned")',
    r'Failed to load classes.': r'AppHelper.translate("failed_to_load_classes")',
    r'View and participate in scheduled exam events': r'AppHelper.translate("view_scheduled_exam_events")',
    r'Available exams': r'AppHelper.translate("available_exams")',
    r'No classes available. Select Subject & Year first.': r'AppHelper.translate("no_classes_select_subject")',
    r'Select classes to configure.': r'AppHelper.translate("select_classes_configure")',
    r'Save Config': r'AppHelper.translate("save_config")',
    r'EXAM TITLE & CODE': r'AppHelper.translate("exam_title_code")',
    r'CATEGORY & DETAILS': r'AppHelper.translate("category_details")',
    r'No matches found for your search.': r'AppHelper.translate("no_matches_found")',
    r'Bank Transfer': r'AppHelper.translate("bank_transfer")',
    r'Uploading proof...': r'AppHelper.translate("uploading_proof")',
    r'Total Amount Due': r'AppHelper.translate("total_amount_due")',
    r'Transfer Receipt': r'AppHelper.translate("transfer_receipt")',
    r'Cancel Transaction': r'AppHelper.translate("cancel_transaction")',
    r'Are you sure you want to cancel this transaction? This action cannot be undone.': r'AppHelper.translate("cancel_transaction_confirm")',
    r'No, Keep it': r'AppHelper.translate("no_keep_it")',
    r'Yes, Cancel': r'AppHelper.translate("yes_cancel")',
    r'Transaction not found': r'AppHelper.translate("transaction_not_found")',
    r'Payment Proof': r'AppHelper.translate("payment_proof")',
    r'No proof attached': r'AppHelper.translate("no_proof_attached")',
    r'Back to Billing': r'AppHelper.translate("back_to_billing")',
    r'Midtrans Checkout': r'AppHelper.translate("midtrans_checkout")',
    r'Go Back': r'AppHelper.translate("go_back")',
    r'Are you sure you want to cancel this transaction?': r'AppHelper.translate("cancel_transaction_ask")',
    r'Offline Payment': r'AppHelper.translate("offline_payment")',
    r'Cancel Payment': r'AppHelper.translate("cancel_payment")',
    r'Are you sure you want to cancel this offline payment request?': r'AppHelper.translate("cancel_offline_payment_confirm")',
    r'Keep it': r'AppHelper.translate("keep_it")',
    r'Loading payment details...': r'AppHelper.translate("loading_payment_details")',
    r'Cancel Payment Request': r'AppHelper.translate("cancel_payment_request")',
    r'CASH / OFFLINE SETTLEMENT': r'AppHelper.translate("cash_offline_settlement")',
    r'DESCRIPTION': r'AppHelper.translate("description_label")',
    r'AMOUNT': r'AppHelper.translate("amount_label")',
    r'TOTAL PAID:': r'AppHelper.translate("total_paid")',
    r'DIGITAL VALIDATION': r'AppHelper.translate("digital_validation")',
    r'NOTES': r'AppHelper.translate("notes_label")',
    r'Authorized Signature': r'AppHelper.translate("authorized_signature")',
    r'PayPal Payment': r'AppHelper.translate("paypal_payment")',
    r'Payment Details': r'AppHelper.translate("payment_details")',
    r'PayPal Checkout': r'AppHelper.translate("paypal_checkout")',
    r'Paystack Checkout': r'AppHelper.translate("paystack_checkout")',
    r'Stripe Payment': r'AppHelper.translate("stripe_payment")',
    r'Xendit Payment': r'AppHelper.translate("xendit_payment")',
    r'Error': r'AppHelper.translate("error_label")',
    r'Data tidak ditemukan.': r'AppHelper.translate("data_not_found")',
    r'Ketuk salah satu kandidat untuk membaca detail visi dan misi.': r'AppHelper.translate("tap_candidate_for_details")',
    r'Sinkronisasi waktu satelit...': r'AppHelper.translate("satellite_time_sync")',
    r'Polling & Elections': r'AppHelper.translate("polling_elections")',
    r'Kelola status polling & tabulasi': r'AppHelper.translate("manage_polling_status")',
    r'Kosongkan untuk memulai perhitungan otomatis saat ini juga.': r'AppHelper.translate("leave_blank_for_auto_count")',
    r'No pollings found.': r'AppHelper.translate("no_pollings_found")',
    r'Ubah Status': r'AppHelper.translate("change_status")',
    r'Edit Polling': r'AppHelper.translate("edit_polling")',
    r'Load More': r'AppHelper.translate("load_more")',
    r'Voting Scanner': r'AppHelper.translate("voting_scanner")',
    r'Delete Folder': r'AppHelper.translate("delete_folder")',
    r'Select Folder': r'AppHelper.translate("select_folder")',
    r'Root (Home)': r'AppHelper.translate("root_home")',
    r'Main directory': r'AppHelper.translate("main_directory")',
    r'No folders available': r'AppHelper.translate("no_folders_available")',
    r'Grid Previews': r'AppHelper.translate("grid_previews")',
    r'Could not generate.': r'AppHelper.translate("could_not_generate")',
    r'Upload Excel Format (.xlsx)': r'AppHelper.translate("upload_excel_format")',
    r'New Folder': r'AppHelper.translate("new_folder")',
    r'There are no questions or sub-folders here.': r'AppHelper.translate("no_questions_subfolders")',
    r'Move to main directory': r'AppHelper.translate("move_to_main_directory")',
    r'No other folders available': r'AppHelper.translate("no_other_folders")',
    r'Rename': r'AppHelper.translate("rename_label")',
    r'Move Folder': r'AppHelper.translate("move_folder")',
    r'Move to Folder': r'AppHelper.translate("move_to_folder")',
    r'Schedule saved successfully!': r'AppHelper.translate("schedule_saved_successfully")',
    r'Conflict detected: Teacher busy': r'AppHelper.translate("conflict_teacher_busy")',
    r'Gaps filled successfully!': r'AppHelper.translate("gaps_filled_successfully")',
    r'Classroom Mismatch': r'AppHelper.translate("classroom_mismatch")',
    r'Section Management': r'AppHelper.translate("section_management")',
    r'Institution ID berhasil disalin!': r'AppHelper.translate("institution_id_copied")',
    r'Sinkronisasi Data': r'AppHelper.translate("data_sync")',
    r'Nama & Search Index': r'AppHelper.translate("name_search_index")',
    r'Foto Profil (Avatar)': r'AppHelper.translate("profile_avatar")',
    r'Nama Kelas': r'AppHelper.translate("class_name")',
    r'Admissions': r'AppHelper.translate("admissions_label")',
    r'Student Admissions': r'AppHelper.translate("student_admissions")',
    r'No student records found.': r'AppHelper.translate("no_student_records_found")',
    r'Pilih Tahun Ajaran': r'AppHelper.translate("select_academic_year")',
    r'Pilih Status': r'AppHelper.translate("select_status")',
    r'Manage and view student examination performance logs horizontally': r'AppHelper.translate("manage_view_student_exam_logs")',
    r'Track student records with trends': r'AppHelper.translate("track_student_records_trends")',
    r'Class Avg': r'AppHelper.translate("class_avg")',
    r'Score Distribution': r'AppHelper.translate("score_distribution")',
    r'TREND': r'AppHelper.translate("trend_label")',
    r'Overall %': r'AppHelper.translate("overall_percentage")',
    r'Subjects Performance': r'AppHelper.translate("subjects_performance")',
    r'Pilih': r'AppHelper.translate("choose_label")',
    r'Pilih Foto': r'AppHelper.translate("choose_photo")',
    r'Kelola dan tambahkan perijinan siswa secara fleksibel': r'AppHelper.translate("manage_add_student_permissions_flexible")',
    r'Kelola perijinan siswa': r'AppHelper.translate("manage_student_permissions")',
    r'Tambah Perijinan': r'AppHelper.translate("add_permission")',
    r'Hapus Perijinan': r'AppHelper.translate("delete_permission")',
    r'Yakin ingin menghapus riwayat izin ini?': r'AppHelper.translate("confirm_delete_permission")',
    r'Student Promotion': r'AppHelper.translate("student_promotion")',
    r'Menunggu target kelas...': r'AppHelper.translate("waiting_for_target_class")',
    r'Belum ada siswa': r'AppHelper.translate("no_students_yet")',
    r'Laporan Kenaikan Kelas': r'AppHelper.translate("promotion_report")',
    r'Berhasil Dipromosikan': r'AppHelper.translate("successfully_promoted")',
    r'Bagikan Program Studi': r'AppHelper.translate("share_study_program")',
    r'Belum ada kelas tersedia. Pilih guru & subject.': r'AppHelper.translate("no_class_available_select_teacher_subject")',
    r'Buang (Discard)': r'AppHelper.translate("discard_label")',
    r'Share': r'AppHelper.translate("share_label")',
    r'Study Year Management': r'AppHelper.translate("study_year_management")',
    r'Duplikasi Mata Pelajaran': r'AppHelper.translate("duplicate_subject")',
    r'Pilih Tahun Ajaran Target': r'AppHelper.translate("select_target_academic_year")',
    r'Subjects': r'AppHelper.translate("subjects_label")',
    r'Subject Management': r'AppHelper.translate("subject_management")',
    r'Tidak ada data siswa': r'AppHelper.translate("no_student_data")',
    r'Detailed student monitoring matrix view across subjects and sessions': r'AppHelper.translate("detailed_student_matrix_view_across")',
    r'Detailed student monitoring matrix view': r'AppHelper.translate("detailed_student_matrix_view")',
    r'Monitor subject attendance distributions and records': r'AppHelper.translate("monitor_subject_attendance_distributions")',
    r'Monitor subject records': r'AppHelper.translate("monitor_subject_records")',
    r'Your subscription payments will appear here.': r'AppHelper.translate("subscription_payments_appear_here")',
    r'Ticket not found': r'AppHelper.translate("ticket_not_found")',
    r'Only Administrators can access this area.': r'AppHelper.translate("only_admin_can_access")',
    r'Save': r'AppHelper.translate("save_label")',
    r'Manage and monitor daily teacher attendance records': r'AppHelper.translate("manage_monitor_daily_teacher_attendance")',
    r'Manage daily teacher records': r'AppHelper.translate("manage_daily_teacher_records")',
    r'Assignments': r'AppHelper.translate("assignments_label")',
    r'Teaching Assignments': r'AppHelper.translate("teaching_assignments")',
    r'No assignments found.': r'AppHelper.translate("no_assignments_found")',
    r'Track / Major': r'AppHelper.translate("track_major")',
    r'Error load face data': r'AppHelper.translate("error_load_face_data")',
    r'User Management': r'AppHelper.translate("user_management")',
    r'No users found.': r'AppHelper.translate("no_users_found")',
    r'View Profile': r'AppHelper.translate("view_profile")',
    r'Get Started': r'AppHelper.translate("get_started")',
    r'Learn More': r'AppHelper.translate("learn_more")',
    r'Switch School': r'AppHelper.translate("switch_school")',
    r'Remove School?': r'AppHelper.translate("remove_school_question")',
    r'Remove': r'AppHelper.translate("remove_label")',
    r'Manage your school with ease and efficiency.': r'AppHelper.translate("manage_school_ease_efficiency")',
    r'Brush Configuration': r'AppHelper.translate("brush_configuration")',
    r'Apply': r'AppHelper.translate("apply_label")',
    r'Translate': r'AppHelper.translate("translate_label")',
    r'Copy': r'AppHelper.translate("copy_label")',
    r'Connection failed.': r'AppHelper.translate("connection_failed")',
    r'Body': r'AppHelper.translate("body_label")',
    r'No subjects available': r'AppHelper.translate("no_subjects_available")',
    r'No teachers found': r'AppHelper.translate("no_teachers_found")',
    r'Get\nPremium\nAccount': r'AppHelper.translate("get_premium_account")',
    r'To add more members': r'AppHelper.translate("to_add_more_members")',
    r'Check': r'AppHelper.translate("check_label")',
    r'Completed': r'AppHelper.translate("completed_label")',
    r'Release time : ': r'AppHelper.translate("release_time")',
    r'Today': r'AppHelper.translate("today_label")',
    r'Upgrade your account': r'AppHelper.translate("upgrade_your_account")',
    r'in order to get full access': r'AppHelper.translate("in_order_to_get_full_access")',
    r'Phone number is not available': r'AppHelper.translate("phone_number_not_available")',
  };

  if (!directory.existsSync()) {
    print('❌ Folder lib/ tidak ditemukan. Jalankan di root project.');
    return;
  }

  int totalFilesModified = 0;
  int totalReplacements = 0;
  bool autoApproveAll = false;

  print('\n🔍 Memulai proses overwrite interaktif BATCH 2...\n');

  final widgetRegex = RegExp(r"""(?:const\s+)?Text\(\s*r?(['"])(.*?)\1""");

  for (var entity in directory.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      try {
        String originalContent = entity.readAsStringSync();
        List<String> previewChanges = [];
        int fileReplacements = 0;

        String modifiedContent = originalContent.replaceAllMapped(widgetRegex, (match) {
          final capturedText = match.group(2) ?? '';

          if (dictionary.containsKey(capturedText)) {
            final replacementHelper = dictionary[capturedText]!;
            fileReplacements++;

            previewChanges.add('  ❌ Hapus : ${match.group(0)}');
            previewChanges.add('  ✅ Ganti : Text($replacementHelper');
            previewChanges.add('  ------------------------------------------');

            return 'Text($replacementHelper';
          }
          return match.group(0)!;
        });

        if (fileReplacements > 0) {
          totalReplacements += fileReplacements;
          print('==================================================');
          print('📄 File: ${entity.path}');
          for (var preview in previewChanges) {
            print(preview);
          }

          if (autoApproveAll) {
            entity.writeAsStringSync(modifiedContent);
            print('✅ Otomatis diterapkan.\n');
            totalFilesModified++;
          } else {
            while (true) {
              stdout.write('👉 Terapkan perubahan ini? [y = Ya | n = Lewati | a = Ya Semua | q = Batal/Keluar]: ');
              String? response = stdin.readLineSync()?.toLowerCase().trim();

              if (response == 'y') {
                entity.writeAsStringSync(modifiedContent);
                print('✅ Perubahan disimpan ke file.\n');
                totalFilesModified++;
                break;
              } else if (response == 'n') {
                print('⏭️ File dilewati.\n');
                break;
              } else if (response == 'a') {
                autoApproveAll = true;
                entity.writeAsStringSync(modifiedContent);
                print('🚀 Mode Auto-Approve Aktif! Menerapkan semua sisa file...\n');
                totalFilesModified++;
                break;
              } else if (response == 'q') {
                print('\n🛑 Proses dibatalkan oleh pengguna.');
                print('=== REKAP SEMENTARA ===');
                print('File diubah: $totalFilesModified file');
                return;
              } else {
                print('⚠️ Pilihan tidak valid.');
              }
            }
          }
        }
      } catch (e) {
        print('⚠️ Gagal memproses file: ${entity.path}\nError: $e');
      }
    }
  }

  print('\n=== ✨ SELESAI ✨ ===');
  print('Total file yang berhasil ditimpa : $totalFilesModified file');
  print('Total pergantian (replace)       : $totalReplacements widget');
}
