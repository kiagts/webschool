import 'dart:math' as math;
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/setting/id_card_template_model.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../utils/services/storage_service.dart';
import '../controllers/student_id_card_print_controller.dart';

// ==============================================================
// CUSTOM WIDGET: SLIDER DENGAN INPUT TEXT
// ==============================================================
class ValueInputSlider extends StatefulWidget {
  final String label;
  final double value;
  final double max;
  final Function(double) onChanged;

  const ValueInputSlider({super.key, required this.label, required this.value, required this.max, required this.onChanged});

  @override
  State<ValueInputSlider> createState() => _ValueInputSliderState();
}

class _ValueInputSliderState extends State<ValueInputSlider> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value.toStringAsFixed(1));
  }

  @override
  void didUpdateWidget(covariant ValueInputSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      final currentInput = double.tryParse(_ctrl.text) ?? -1;
      if ((currentInput - widget.value).abs() > 0.1) {
        _ctrl.text = widget.value.toStringAsFixed(1);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(widget.label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(trackHeight: 2, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5), overlayShape: const RoundSliderOverlayShape(overlayRadius: 10)),
              child: Slider(value: widget.value.clamp(0.0, widget.max), max: widget.max, min: 0, activeColor: Theme.of(context).primaryColor, onChanged: widget.onChanged),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 45,
            child: TextField(
              controller: _ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                filled: true,
                fillColor: Theme.of(context).primaryColor.withOpacity(0.05),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
              ),
              onSubmitted: (val) {
                double? parsed = double.tryParse(val);
                if (parsed != null) widget.onChanged(parsed.clamp(0.0, widget.max));
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ==============================================================
// MAIN SCREEN
// ==============================================================
class StudentIdCardPrintScreen extends StatefulWidget {
  const StudentIdCardPrintScreen({super.key});
  @override
  State<StudentIdCardPrintScreen> createState() => _StudentIdCardPrintScreenState();
}

class _StudentIdCardPrintScreenState extends State<StudentIdCardPrintScreen> {
  late StudentIdCardPrintController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentIdCardPrintController());
    controller.fetchIdCardTemplate();
    controller.fetchClassroomsForPrint();
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<StudentIdCardPrintController>();
  }

  // --- NEW: STUDENT SELECTION DIALOG DENGAN SOFT DESIGN & SEARCH ---
  void _showStudentSelectionDialog() {
    // Reset pencarian setiap kali dialog dibuka
    controller.searchStudentQuery.value = '';

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          elevation: 0, // Menghilangkan shadow kaku
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05)),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          actionsPadding: const EdgeInsets.all(24),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Pilih Spesifik Siswa", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              Obx(
                () => Text(
                  "${controller.selectedStudentIdsToPrint.length} / ${controller.availableStudentsForPrint.length}",
                  style: TextStyle(fontSize: 12, color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 500,
            height: 600,
            child: Obx(() {
              if (controller.isFetchingStudents.value) {
                return const Center(child: CircularProgressIndicator());
              }
              if (controller.availableStudentsForPrint.isEmpty) {
                return Center(
                  child: Text(
                    "Tidak ada siswa ditemukan di kelas yang dipilih.",
                    style: TextStyle(color: Theme.of(context).disabledColor),
                  ),
                );
              }

              final filteredStudents = controller.filteredStudentsForPrint;
              bool isAllFilteredSelected = filteredStudents.isNotEmpty && filteredStudents.every((s) => controller.selectedStudentIdsToPrint.contains(s.id));

              return Column(
                children: [
                  // --- SEARCH BAR (SOFT DESIGN) ---
                  TextField(
                    onChanged: (val) => controller.searchStudentQuery.value = val,
                    decoration: InputDecoration(
                      hintText: "Cari nama siswa...",
                      hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
                      prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).disabledColor, size: 20),
                      filled: true,
                      fillColor: Theme.of(context).primaryColor.withOpacity(0.05),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // --- SELECT ALL BUTTON (SOFT BACKGROUND) ---
                  Container(
                    decoration: BoxDecoration(
                      color: isAllFilteredSelected ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: CheckboxListTile(
                      title: const Text("Pilih Semua (Hasil Pencarian)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      value: isAllFilteredSelected,
                      activeColor: Theme.of(context).primaryColor,
                      side: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.4)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      onChanged: (val) {
                        if (val == true) {
                          for (var s in filteredStudents) {
                            if (!controller.selectedStudentIdsToPrint.contains(s.id)) {
                              controller.selectedStudentIdsToPrint.add(s.id!);
                            }
                          }
                        } else {
                          for (var s in filteredStudents) {
                            controller.selectedStudentIdsToPrint.remove(s.id);
                          }
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 8),

                  // --- STUDENT LIST ---
                  Expanded(
                    child: filteredStudents.isEmpty
                        ? Center(
                            child: Text(
                              "Tidak ada siswa yang cocok.",
                              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
                            ),
                          )
                        : ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            itemCount: filteredStudents.length,
                            itemBuilder: (context, index) {
                              final student = filteredStudents[index];
                              final isSelected = controller.selectedStudentIdsToPrint.contains(student.id);

                              return Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                decoration: BoxDecoration(
                                  color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.05) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: CheckboxListTile(
                                  title: Text(student.name ?? 'Unknown', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                  subtitle: Text(
                                    "Kelas: ${student.className ?? '-'}",
                                    style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                  ),
                                  value: isSelected,
                                  activeColor: Theme.of(context).primaryColor,
                                  side: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.3)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  onChanged: (val) {
                                    if (val == true) {
                                      controller.selectedStudentIdsToPrint.add(student.id!);
                                    } else {
                                      controller.selectedStudentIdsToPrint.remove(student.id);
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            }),
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Selesai", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _showTemplateGallery() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.8,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text("Pilih Dari Galeri Template", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Expanded(
              child: Obx(() {
                if (controller.globalTemplates.isEmpty) {
                  return const Center(
                    child: Text("Belum ada template yang tersedia.", style: TextStyle(color: Colors.grey)),
                  );
                }
                return GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: 0.8),
                  itemCount: controller.globalTemplates.length,
                  itemBuilder: (ctx, idx) {
                    final t = controller.globalTemplates[idx];
                    return InkWell(
                      onTap: () {
                        controller.activeLayout.backgroundUrl = t.frontEmptyImage;
                        if (controller.template.value != null) {
                          if (t.orientation == 'vertical') {
                            controller.template.value!.verticalBack.backgroundUrl = t.backEmptyImage;
                          } else {
                            controller.template.value!.horizontalBack.backgroundUrl = t.backEmptyImage;
                          }
                        }
                        controller.switchOrientation(t.orientation);
                        controller.refreshTemplate();
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.withOpacity(0.2)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                                child: Image.network(t.frontExampleImage, fit: BoxFit.cover),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                t.name,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadBackground() async {
    final image = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
    if (image != null) {
      controller.isUploadingBg.value = true;
      try {
        final path = 'settings/id_card/bg_${DateTime.now().millisecondsSinceEpoch}.png';
        final snapshot = await StorageService.uploadFile(path: path, file: image);
        if (snapshot != null) {
          final url = await snapshot.ref.getDownloadURL();
          controller.activeLayout.backgroundUrl = url;
          controller.refreshTemplate();
          if (mounted) AppSnackbar.success(context, "Background berhasil diunggah");
        }
      } catch (e) {
        if (mounted) AppSnackbar.error(context, "Gagal mengunggah gambar: $e");
      } finally {
        controller.isUploadingBg.value = false;
      }
    }
  }

  Future<void> _addCustomImage() async {
    final image = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
    if (image != null) {
      controller.isUploadingBg.value = true;
      try {
        final path = 'settings/id_card/custom_${DateTime.now().millisecondsSinceEpoch}.png';
        final snapshot = await StorageService.uploadFile(path: path, file: image);
        if (snapshot != null) {
          final url = await snapshot.ref.getDownloadURL();
          controller.activeLayout.customImages.add(IdCardElement(imageUrl: url, x: 10, y: 10, w: 50, h: 50, zIndex: 5));
          controller.selectedElement.value = 'Gambar Kustom ${controller.activeLayout.customImages.length}';
          controller.refreshTemplate();
        }
      } catch (e) {
        if (mounted) AppSnackbar.error(context, "Gagal mengunggah gambar: $e");
      } finally {
        controller.isUploadingBg.value = false;
      }
    }
  }

  Color _parseColor(String hexStr) {
    try {
      String hex = hexStr.replaceAll('#', '');
      if (hex.length == 6) hex = 'FF$hex';
      if (hex.length == 8) return Color(int.parse(hex, radix: 16));
    } catch (e) {}
    return Colors.black;
  }

  Alignment _getAlignment(String textAlign) {
    if (textAlign == 'center') return Alignment.center;
    if (textAlign == 'right') return Alignment.centerRight;
    return Alignment.centerLeft;
  }

  void _showColorPicker(String title, String currentColor, Function(String) onColorSelected) {
    TextEditingController hexCtrl = TextEditingController(text: currentColor.replaceAll('#', ''));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    [
                          Colors.black,
                          Colors.white,
                          Colors.red,
                          Colors.pink,
                          Colors.purple,
                          Colors.deepPurple,
                          Colors.indigo,
                          Colors.blue,
                          Colors.lightBlue,
                          Colors.cyan,
                          Colors.teal,
                          Colors.green,
                          Colors.lightGreen,
                          Colors.lime,
                          Colors.yellow,
                          Colors.amber,
                          Colors.orange,
                          Colors.deepOrange,
                          Colors.brown,
                          Colors.grey,
                          Colors.blueGrey,
                        ]
                        .map(
                          (c) => InkWell(
                            onTap: () {
                              String hex = '#${c.value.toRadixString(16).substring(2).toUpperCase()}';
                              onColorSelected(hex);
                              Navigator.pop(ctx);
                            },
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.grey.withOpacity(0.3)),
                              ),
                            ),
                          ),
                        )
                        .toList(),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: hexCtrl,
                decoration: InputDecoration(
                  labelText: 'Atau Masukkan Custom HEX (Tanpa #)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  isDense: true,
                ),
                onSubmitted: (val) {
                  onColorSelected('#$val');
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Tutup"))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final instName = controller.setting.schoolSetting.value?.name ?? "NAMA SEKOLAH";
    final instLogo = controller.setting.schoolSetting.value?.logo;
    bool isDesktop = MediaQuery.of(context).size.width > 850;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Editor Cetak ID Card", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        centerTitle: true,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        actions: [
          IconButton(onPressed: _showTemplateGallery, icon: const Icon(Remix.gallery_line), tooltip: "Galeri Template Global"),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 1400, minHeight: constraints.maxHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)), // Border sangat soft
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 24, offset: const Offset(0, 4))],
                  ),
                  child: Obx(() {
                    if (controller.template.value == null) {
                      return Center(child: CircularProgressIndicator(color: Theme.of(context).primaryColor));
                    }

                    bool isVert = controller.template.value!.activeOrientation == 'vertical';
                    double realWidth = isVert ? 153 : 244;
                    double realHeight = isVert ? 244 : 153;

                    IdCardElement? currentElement;
                    String sel = controller.selectedElement.value;
                    IdCardLayoutModel layout = controller.activeLayout;

                    if (sel.startsWith('Label Kustom')) {
                      int idx = int.tryParse(sel.replaceAll('Label Kustom ', '')) ?? 1;
                      if (idx - 1 >= 0 && idx - 1 < layout.customLabels.length) currentElement = layout.customLabels[idx - 1];
                    } else if (sel.startsWith('Gambar Kustom')) {
                      int idx = int.tryParse(sel.replaceAll('Gambar Kustom ', '')) ?? 1;
                      if (idx - 1 >= 0 && idx - 1 < layout.customImages.length) currentElement = layout.customImages[idx - 1];
                    } else {
                      switch (sel) {
                        case 'Foto':
                          currentElement = layout.photo;
                          break;
                        case 'QR Code':
                          currentElement = layout.qrCode;
                          break;
                        case 'Nama Siswa':
                          currentElement = layout.name;
                          break;
                        case 'NISN':
                          currentElement = layout.nisn;
                          break;
                        case 'Kelas':
                          currentElement = layout.className;
                          break;
                        case 'Logo Sekolah':
                          currentElement = layout.schoolLogo;
                          break;
                        case 'Nama Sekolah':
                          currentElement = layout.schoolName;
                          break;
                      }
                    }

                    List<String> elementOptions = ['Pilih Elemen...', 'Foto', 'QR Code', 'Nama Siswa', 'NISN', 'Kelas', 'Logo Sekolah', 'Nama Sekolah'];
                    for (int i = 0; i < layout.customLabels.length; i++) elementOptions.add('Label Kustom ${i + 1}');
                    for (int i = 0; i < layout.customImages.length; i++) elementOptions.add('Gambar Kustom ${i + 1}');

                    return isDesktop
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 3, child: _editorPanel(currentElement, elementOptions, realWidth, realHeight)),
                              Expanded(flex: 7, child: _previewPanel(instName, instLogo, realWidth, realHeight, isVert)),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 4, child: _previewPanel(instName, instLogo, realWidth, realHeight, isVert)),
                              Expanded(flex: 6, child: _editorPanel(currentElement, elementOptions, realWidth, realHeight)),
                            ],
                          );
                  }),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _alignToggle(IdCardElement element) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const SizedBox(
            width: 80,
            child: Text("Perataan:", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          ),
          ToggleButtons(
            constraints: const BoxConstraints(minHeight: 26, minWidth: 32),
            borderRadius: BorderRadius.circular(6),
            isSelected: [element.textAlign == 'left', element.textAlign == 'center', element.textAlign == 'right'],
            onPressed: (idx) {
              if (idx == 0) element.textAlign = 'left';
              if (idx == 1) element.textAlign = 'center';
              if (idx == 2) element.textAlign = 'right';
              controller.refreshTemplate();
            },
            children: const [Icon(Remix.align_left, size: 14), Icon(Remix.align_center, size: 14), Icon(Remix.align_right, size: 14)],
          ),
        ],
      ),
    );
  }

  Widget _fontStyleToggle(IdCardElement element) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const SizedBox(
            width: 80,
            child: Text("Style Teks:", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          ),
          ToggleButtons(
            constraints: const BoxConstraints(minHeight: 26, minWidth: 32),
            borderRadius: BorderRadius.circular(6),
            isSelected: [element.isBold, element.isItalic],
            onPressed: (idx) {
              if (idx == 0) element.isBold = !element.isBold;
              if (idx == 1) element.isItalic = !element.isItalic;
              controller.refreshTemplate();
            },
            children: const [Icon(Remix.bold, size: 14), Icon(Remix.italic, size: 14)],
          ),
        ],
      ),
    );
  }

  Widget _colorInput(String label, String value, Function(String) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: TextFormField(
              key: Key(label + value),
              initialValue: value,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Theme.of(context).scaffoldBackgroundColor,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              onFieldSubmitted: (newVal) {
                onChanged(newVal);
                controller.refreshTemplate();
              },
            ),
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: () {
              _showColorPicker('Pilih $label', value, (newColor) {
                onChanged(newColor);
                controller.refreshTemplate();
              });
            },
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: _parseColor(value),
                border: Border.all(color: Colors.grey.withOpacity(0.3)),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- EDITOR PANEL ---
  Widget _editorPanel(IdCardElement? currentElement, List<String> elementOptions, double realWidth, double realHeight) {
    bool isImage = ['Foto', 'Logo Sekolah'].contains(controller.selectedElement.value) || controller.selectedElement.value.startsWith('Gambar Kustom');
    bool isQR = controller.selectedElement.value == 'QR Code';
    bool isText = !isImage && !isQR;

    return Container(
      color: Theme.of(context).cardColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Pengaturan Data & Desain",
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900, color: Theme.of(context).primaryColor),
                  ),
                  const SizedBox(height: 20),

                  const Text("Opsi Cetak Sisi:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  Row(
                    children: [
                      Obx(() => Checkbox(activeColor: Theme.of(context).primaryColor, value: controller.printFront.value, onChanged: (v) => controller.printFront.value = v!)),
                      const Text("Depan", style: TextStyle(fontSize: 12)),
                      const SizedBox(width: 16),
                      Obx(() => Checkbox(activeColor: Theme.of(context).primaryColor, value: controller.printBack.value, onChanged: (v) => controller.printBack.value = v!)),
                      const Text("Belakang", style: TextStyle(fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 20),

                  const Text("Ukuran Kertas:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: controller.template.value!.paperSize,
                    icon: const Icon(EvaIcons.chevronDownOutline, size: 16),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Theme.of(context).scaffoldBackgroundColor,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold),
                    items: const [
                      DropdownMenuItem(value: 'A4', child: Text('A4 (210 x 297 mm)')),
                      DropdownMenuItem(value: 'F4', child: Text('F4 / Folio (215 x 330 mm)')),
                      DropdownMenuItem(value: 'Legal', child: Text('Legal (215.9 x 355.6 mm)')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        controller.template.value!.paperSize = val;
                        controller.refreshTemplate();
                      }
                    },
                  ),
                  const SizedBox(height: 20),

                  const Text("Pilih Kelas untuk Dicetak:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  if (controller.availableClassroomsForPrint.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, borderRadius: BorderRadius.circular(8)),
                      child: const Text("Tidak ada kelas pada tahun ajaran aktif.", style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, borderRadius: BorderRadius.circular(12)),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: controller.availableClassroomsForPrint.map((c) {
                          final isSelected = controller.selectedClassIdsToPrint.contains(c.id);
                          return FilterChip(
                            showCheckmark: false,
                            label: Text(
                              c.name ?? 'Unknown',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface),
                            ),
                            selected: isSelected,
                            selectedColor: Theme.of(context).primaryColor,
                            checkmarkColor: Colors.white,
                            backgroundColor: Theme.of(context).cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.1)),
                            ),
                            // --- UPDATED ACTION: Uses toggle method that auto fetches students ---
                            onSelected: (bool selected) {
                              controller.toggleClassroomSelection(c.id!, selected);
                            },
                          );
                        }).toList(),
                      ),
                    ),

                  // --- NEW: UI TO FILTER SPECIFIC STUDENTS ---
                  Obx(() {
                    if (controller.selectedClassIdsToPrint.isEmpty) return const SizedBox.shrink();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Siswa Terpilih: ${controller.selectedStudentIdsToPrint.length} / ${controller.availableStudentsForPrint.length}",
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                            TextButton.icon(
                              onPressed: () => _showStudentSelectionDialog(),
                              icon: const Icon(EvaIcons.peopleOutline, size: 16),
                              label: const Text("Pilih Spesifik Siswa", style: TextStyle(fontSize: 11)),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                              ),
                            ),
                          ],
                        ),
                        if (controller.isFetchingStudents.value) ...[
                          const SizedBox(height: 8),
                          LinearProgressIndicator(color: Theme.of(context).primaryColor, backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1)),
                        ],
                      ],
                    );
                  }),
                  const SizedBox(height: 24),

                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: Key(controller.activeLayout.backgroundUrl),
                          initialValue: controller.activeLayout.backgroundUrl,
                          style: const TextStyle(fontSize: 11),
                          decoration: InputDecoration(
                            hintText: "URL Background (Opsional)",
                            isDense: true,
                            filled: true,
                            fillColor: Theme.of(context).scaffoldBackgroundColor,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                          ),
                          onFieldSubmitted: (val) {
                            controller.activeLayout.backgroundUrl = val;
                            controller.refreshTemplate();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        onPressed: controller.isUploadingBg.value ? null : _uploadBackground,
                        icon: controller.isUploadingBg.value ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(EvaIcons.cloudUploadOutline, size: 16),
                        label: const Text("Upload", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  const Text("Edit Posisi Elemen", style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: elementOptions.contains(controller.selectedElement.value) ? controller.selectedElement.value : 'Pilih Elemen...',
                          icon: const Icon(EvaIcons.chevronDownOutline, size: 16),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Theme.of(context).scaffoldBackgroundColor,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold),
                          items: elementOptions.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                          onChanged: (val) {
                            controller.selectedElement.value = val!;
                            controller.refreshTemplate();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                          child: Icon(EvaIcons.plus, size: 16, color: Theme.of(context).primaryColor),
                        ),
                        onSelected: (value) {
                          if (value == 'text') {
                            controller.activeLayout.customLabels.add(IdCardElement(label: 'Teks Baru', x: 10, y: 10, w: 100, zIndex: 10));
                            controller.selectedElement.value = 'Label Kustom ${controller.activeLayout.customLabels.length}';
                            controller.refreshTemplate();
                          } else if (value == 'image') {
                            _addCustomImage();
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(value: 'text', child: Text("Tambah Teks Kustom")),
                          const PopupMenuItem(value: 'image', child: Text("Tambah Gambar/Stempel")),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (currentElement == null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        "Silakan klik elemen apa saja pada Canvas Preview di sebelah kanan, atau pilih dari menu dropdown untuk mulai memodifikasi.",
                        style: TextStyle(fontSize: 12, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ] else ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Tampilkan di Kartu", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        Switch(
                          value: currentElement.isVisible,
                          activeColor: Theme.of(context).primaryColor,
                          onChanged: (val) {
                            currentElement.isVisible = val;
                            controller.refreshTemplate();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    if (currentElement.isVisible) ...[
                      if (controller.selectedElement.value.startsWith('Label Kustom')) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                initialValue: currentElement.label,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                maxLines: null,
                                minLines: 1,
                                keyboardType: TextInputType.multiline,
                                textInputAction: TextInputAction.newline,
                                decoration: InputDecoration(
                                  labelText: 'Isi Teks',
                                  labelStyle: const TextStyle(fontSize: 10),
                                  isDense: true,
                                  filled: true,
                                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                                ),
                                onChanged: (v) {
                                  currentElement.label = v;
                                  controller.refreshTemplate();
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: IconButton(
                                icon: const Icon(EvaIcons.trash2Outline, color: Colors.redAccent, size: 18),
                                onPressed: () {
                                  int idx = int.tryParse(controller.selectedElement.value.replaceAll('Label Kustom ', '')) ?? 1;
                                  controller.activeLayout.customLabels.removeAt(idx - 1);
                                  controller.selectedElement.value = 'Pilih Elemen...';
                                  controller.refreshTemplate();
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],

                      if (controller.selectedElement.value.startsWith('Gambar Kustom')) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              icon: const Icon(EvaIcons.trash2Outline, color: Colors.redAccent, size: 16),
                              label: const Text("Hapus Gambar", style: TextStyle(color: Colors.redAccent, fontSize: 11)),
                              onPressed: () {
                                int idx = int.tryParse(controller.selectedElement.value.replaceAll('Gambar Kustom ', '')) ?? 1;
                                controller.activeLayout.customImages.removeAt(idx - 1);
                                controller.selectedElement.value = 'Pilih Elemen...';
                                controller.refreshTemplate();
                              },
                            ),
                          ],
                        ),
                      ],

                      ValueInputSlider(
                        label: "Lapisan (Z)",
                        value: currentElement.zIndex.toDouble(),
                        max: 20,
                        onChanged: (v) {
                          currentElement.zIndex = v.toInt();
                          controller.refreshTemplate();
                        },
                      ),
                      ValueInputSlider(
                        label: "Posisi X",
                        value: currentElement.x,
                        max: realWidth,
                        onChanged: (v) {
                          currentElement.x = v;
                          controller.refreshTemplate();
                        },
                      ),
                      ValueInputSlider(
                        label: "Posisi Y",
                        value: currentElement.y,
                        max: realHeight,
                        onChanged: (v) {
                          currentElement.y = v;
                          controller.refreshTemplate();
                        },
                      ),
                      ValueInputSlider(
                        label: "Rotasi",
                        value: currentElement.rotation,
                        max: 360,
                        onChanged: (v) {
                          currentElement.rotation = v;
                          controller.refreshTemplate();
                        },
                      ),
                      ValueInputSlider(
                        label: "Lebar (W)",
                        value: currentElement.w,
                        max: 300,
                        onChanged: (v) {
                          currentElement.w = v;
                          controller.refreshTemplate();
                        },
                      ),

                      if (isImage || isQR) ...[
                        ValueInputSlider(
                          label: "Tinggi (H)",
                          value: currentElement.h,
                          max: 300,
                          onChanged: (v) {
                            currentElement.h = v;
                            controller.refreshTemplate();
                          },
                        ),
                      ],

                      if (isImage) ...[
                        ValueInputSlider(
                          label: "Radius",
                          value: currentElement.borderRadius,
                          max: 100,
                          onChanged: (v) {
                            currentElement.borderRadius = v;
                            controller.refreshTemplate();
                          },
                        ),
                        ValueInputSlider(
                          label: "Tebal Garis",
                          value: currentElement.borderWidth,
                          max: 20,
                          onChanged: (v) {
                            currentElement.borderWidth = v;
                            controller.refreshTemplate();
                          },
                        ),
                        _colorInput("Warna Garis", currentElement.borderColorHex, (val) {
                          currentElement.borderColorHex = val;
                        }),
                      ],

                      if (isText) ...[
                        ValueInputSlider(
                          label: "Ukuran Font",
                          value: currentElement.fontSize,
                          max: 50,
                          onChanged: (v) {
                            currentElement.fontSize = v;
                            controller.refreshTemplate();
                          },
                        ),
                        _alignToggle(currentElement),
                        _fontStyleToggle(currentElement),
                        _colorInput("Warna Teks", currentElement.colorHex, (val) {
                          currentElement.colorHex = val;
                        }),
                      ],

                      if (isQR) ...[
                        _colorInput("Warna QR", currentElement.colorHex, (val) {
                          currentElement.colorHex = val;
                        }),
                      ],
                    ],
                  ],
                ],
              ),
            ),
          ),

          // --- BOTTOM BUTTONS (APPLY & PRINT) ---
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            color: Theme.of(context).cardColor,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      side: BorderSide(color: Theme.of(context).primaryColor),
                    ),
                    onPressed: () => controller.saveSettingsOnly(context),
                    child: Text(
                      "Apply Setting",
                      style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => controller.saveTemplateAndPrintIdCards(context),
                    icon: const Icon(EvaIcons.printerOutline, size: 18),
                    label: const Text("Save & Print", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _wrapSelectable(IdCardElement el, String elementName, Widget child, {bool isText = false}) {
    if (!el.isVisible) return const SizedBox.shrink();

    bool isSelected = controller.selectedElement.value == elementName;

    Widget content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        controller.selectedElement.value = elementName;
        controller.refreshTemplate();
      },
      onPanUpdate: isSelected
          ? (details) {
              el.x = math.max(0.0, el.x + details.delta.dx);
              el.y = math.max(0.0, el.y + details.delta.dy);
              controller.refreshTemplate();
            }
          : null,
      child: Transform.rotate(
        angle: el.rotation * 3.14159 / 180,
        child: Container(
          width: math.max(0.0, el.w),
          height: isText ? null : math.max(0.0, el.h),
          alignment: isText ? _getAlignment(el.textAlign) : null,
          decoration: isSelected
              ? BoxDecoration(
                  border: Border.all(color: Theme.of(context).primaryColor, width: 1.0),
                  borderRadius: BorderRadius.circular(isText ? 0.0 : el.borderRadius),
                  color: Theme.of(context).primaryColor.withOpacity(0.05),
                )
              : BoxDecoration(
                  border: Border.all(color: Colors.transparent, width: 1.0),
                  borderRadius: BorderRadius.circular(isText ? 0.0 : el.borderRadius),
                ),
          child: isText ? child : SizedBox.expand(child: child),
        ),
      ),
    );

    return Positioned(left: el.x, top: el.y, child: content);
  }

  Widget _previewPanel(String instName, String? instLogo, double realWidth, double realHeight, bool isVert) {
    IdCardLayoutModel layout = controller.activeLayout;

    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () {
                          controller.pageController.animateToPage(0, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(color: controller.activeSide.value == 'front' ? Theme.of(context).primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            "Halaman Depan",
                            style: TextStyle(color: controller.activeSide.value == 'front' ? Colors.white : Theme.of(context).disabledColor, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          controller.pageController.animateToPage(1, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(color: controller.activeSide.value == 'back' ? Theme.of(context).primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            "Halaman Belakang",
                            style: TextStyle(color: controller.activeSide.value == 'back' ? Colors.white : Theme.of(context).disabledColor, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => controller.switchOrientation('vertical'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(color: isVert ? Theme.of(context).primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            "Vert",
                            style: TextStyle(color: isVert ? Colors.white : Theme.of(context).disabledColor, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => controller.switchOrientation('horizontal'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(color: !isVert ? Theme.of(context).primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            "Horz",
                            style: TextStyle(color: !isVert ? Colors.white : Theme.of(context).disabledColor, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: SizedBox.expand(
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: GestureDetector(
                    onTap: () {
                      controller.selectedElement.value = 'Pilih Elemen...';
                      controller.refreshTemplate();
                    },
                    child: Container(
                      width: realWidth,
                      height: realHeight,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade400, width: 0.5),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30, offset: const Offset(0, 15))],
                      ),
                      child: PageView(
                        physics: const NeverScrollableScrollPhysics(),
                        controller: controller.pageController,
                        onPageChanged: (index) => controller.switchSide(index),
                        children: [
                          _buildCardPreview(layout, instName, instLogo),
                          _buildCardPreview(layout, instName, instLogo),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardPreview(IdCardLayoutModel layout, String instName, String? instLogo) {
    List<Map<String, dynamic>> renderLayers = [];

    renderLayers.add({
      'z': layout.photo.zIndex,
      'w': _wrapSelectable(
        layout.photo,
        'Foto',
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade300,
            borderRadius: BorderRadius.circular(layout.photo.borderRadius),
            border: layout.photo.borderWidth > 0 ? Border.all(color: _parseColor(layout.photo.borderColorHex), width: layout.photo.borderWidth) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: const Center(child: Icon(EvaIcons.person, color: Colors.white, size: 24)),
        ),
      ),
    });

    renderLayers.add({
      'z': layout.schoolLogo.zIndex,
      'w': _wrapSelectable(
        layout.schoolLogo,
        'Logo Sekolah',
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(layout.schoolLogo.borderRadius),
            border: layout.schoolLogo.borderWidth > 0 ? Border.all(color: _parseColor(layout.schoolLogo.borderColorHex), width: layout.schoolLogo.borderWidth) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: instLogo != null ? Image.network(instLogo, fit: BoxFit.contain) : const Center(child: Icon(EvaIcons.shield, color: Colors.blueGrey, size: 16)),
        ),
      ),
    });

    renderLayers.add({
      'z': layout.qrCode.zIndex,
      'w': _wrapSelectable(
        layout.qrCode,
        'QR Code',
        Container(
          decoration: BoxDecoration(border: Border.all(color: Colors.black87, width: 0.5)),

          child: FittedBox(
            fit: BoxFit.fill,
            child: Icon(Icons.qr_code_2, color: _parseColor(layout.qrCode.colorHex)),
          ),
        ),
      ),
    });

    var textItems = [
      {'el': layout.schoolName, 'name': 'Nama Sekolah', 'text': instName.toUpperCase()},
      {'el': layout.name, 'name': 'Nama Siswa', 'text': "JOHN DOE"},
      {'el': layout.nisn, 'name': 'NISN', 'text': "123456789"},
      {'el': layout.className, 'name': 'Kelas', 'text': "Grade 10 - A"},
    ];

    for (var item in textItems) {
      IdCardElement el = item['el'] as IdCardElement;
      renderLayers.add({
        'z': el.zIndex,
        'w': _wrapSelectable(
          el,
          item['name'].toString(),
          Text(
            item['text'].toString(),
            textAlign: el.textAlign == 'center' ? TextAlign.center : (el.textAlign == 'right' ? TextAlign.right : TextAlign.left),
            style: TextStyle(fontWeight: el.isBold ? FontWeight.bold : FontWeight.normal, fontStyle: el.isItalic ? FontStyle.italic : FontStyle.normal, fontSize: el.fontSize, color: _parseColor(el.colorHex)),
          ),
          isText: true,
        ),
      });
    }

    for (int i = 0; i < layout.customLabels.length; i++) {
      IdCardElement el = layout.customLabels[i];
      renderLayers.add({
        'z': el.zIndex,
        'w': _wrapSelectable(
          el,
          'Label Kustom ${i + 1}',
          Text(
            el.label,
            textAlign: el.textAlign == 'center' ? TextAlign.center : (el.textAlign == 'right' ? TextAlign.right : TextAlign.left),
            style: TextStyle(fontWeight: el.isBold ? FontWeight.bold : FontWeight.normal, fontStyle: el.isItalic ? FontStyle.italic : FontStyle.normal, fontSize: el.fontSize, color: _parseColor(el.colorHex)),
          ),
          isText: true,
        ),
      });
    }

    for (int i = 0; i < layout.customImages.length; i++) {
      IdCardElement el = layout.customImages[i];
      renderLayers.add({
        'z': el.zIndex,
        'w': _wrapSelectable(
          el,
          'Gambar Kustom ${i + 1}',
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(el.borderRadius),
              border: el.borderWidth > 0 ? Border.all(color: _parseColor(el.borderColorHex), width: el.borderWidth) : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.network(
              el.imageUrl,
              fit: BoxFit.fill,
              errorBuilder: (_, __, ___) => const Center(child: Text("Err", style: TextStyle(fontSize: 8))),
            ),
          ),
        ),
      });
    }

    renderLayers.sort((a, b) => (a['z'] as int).compareTo(b['z'] as int));

    List<Widget> stackChildren = [];
    if (layout.backgroundUrl.isNotEmpty)
      stackChildren.add(
        Positioned.fill(
          child: Image.network(
            layout.backgroundUrl,
            fit: BoxFit.fill,
            errorBuilder: (_, __, ___) => const Center(child: Text("Bg Err", style: TextStyle(fontSize: 8))),
          ),
        ),
      );

    stackChildren.addAll(renderLayers.map((e) => e['w'] as Widget));

    return Stack(children: stackChildren);
  }
}
