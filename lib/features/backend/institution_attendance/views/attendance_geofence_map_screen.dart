import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
//import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart'; // Untuk menampilkan pesan error/info

class AttendanceGeofenceMapScreen extends StatefulWidget {
  final List<Map<String, double>> initialPoints;
  const AttendanceGeofenceMapScreen({super.key, required this.initialPoints});

  @override
  State<AttendanceGeofenceMapScreen> createState() => _AttendanceGeofenceMapScreenState();
}

class _AttendanceGeofenceMapScreenState extends State<AttendanceGeofenceMapScreen> {
  // final Set<Marker> _markers = {};
  // final Set<Polygon> _polygons = {};
  // List<LatLng> _polygonLatLngs = [];
  //
  // late GoogleMapController _mapController;
  //
  // // Controller untuk fitur Search & Input Kordinat
  // final TextEditingController _searchController = TextEditingController();
  // final TextEditingController _latController = TextEditingController();
  // final TextEditingController _lngController = TextEditingController();
  //
  // @override
  // void initState() {
  //   super.initState();
  //   // Konversi data awal dari Firestore ke LatLng Maps
  //   _polygonLatLngs = widget.initialPoints.map((p) => LatLng(p['lat']!, p['lng']!)).toList();
  //   _updateMap();
  // }
  //
  // @override
  // void dispose() {
  //   _searchController.dispose();
  //   _latController.dispose();
  //   _lngController.dispose();
  //   super.dispose();
  // }
  //
  // void _updateMap() {
  //   _markers.clear();
  //   for (int i = 0; i < _polygonLatLngs.length; i++) {
  //     _markers.add(
  //       Marker(
  //         markerId: MarkerId('point_$i'),
  //         position: _polygonLatLngs[i],
  //         draggable: true,
  //         onDragEnd: (newPos) {
  //           setState(() {
  //             _polygonLatLngs[i] = newPos;
  //             _updateMap();
  //           });
  //         },
  //       ),
  //     );
  //   }
  //
  //   _polygons.clear();
  //   if (_polygonLatLngs.length >= 3) {
  //     _polygons.add(
  //       Polygon(
  //         polygonId: const PolygonId('school_area'),
  //         points: _polygonLatLngs,
  //         strokeWidth: 2,
  //         strokeColor: Colors.orange,
  //         fillColor: Colors.orange.withOpacity(0.15),
  //       ),
  //     );
  //   }
  //   setState(() {});
  // }
  //
  // // --- FUNGSI UNTUK MEMINDAHKAN KAMERA PETA ---
  // void _moveToLocation(LatLng location) {
  //   _mapController.animateCamera(CameraUpdate.newLatLngZoom(location, 18));
  // }
  //
  // // --- FUNGSI SEARCH BAR (Membaca format Lat, Lng) ---
  // void _handleSearch(String value) {
  //   if (value.trim().isEmpty) return;
  //
  //   // Coba pisahkan berdasarkan koma untuk membaca input Lat, Lng
  //   final parts = value.split(',');
  //   if (parts.length == 2) {
  //     final lat = double.tryParse(parts[0].trim());
  //     final lng = double.tryParse(parts[1].trim());
  //
  //     if (lat != null && lng != null) {
  //       _moveToLocation(LatLng(lat, lng));
  //       _searchController.clear(); // Bersihkan setelah berhasil
  //       return;
  //     }
  //   }
  //
  //   // Jika input bukan format kordinat (berupa teks alamat)
  //   AppSnackbar.info(context, "Masukkan format koordinat (Lat, Lng) contoh: -6.200, 106.816. (Integrasi Geocoding diperlukan untuk pencarian nama jalan).");
  // }
  //
  // // --- DIALOG UNTUK INPUT LATITUDE LENGKAP ---
  // void _showLatLngDialog() {
  //   // Isi default dari titik pertama jika ada
  //   if (_polygonLatLngs.isNotEmpty) {
  //     _latController.text = _polygonLatLngs.first.latitude.toString();
  //     _lngController.text = _polygonLatLngs.first.longitude.toString();
  //   } else {
  //     _latController.clear();
  //     _lngController.clear();
  //   }
  //
  //   showDialog(
  //     context: context,
  //     builder: (context) {
  //       return AlertDialog(
  //         backgroundColor: Theme.of(context).cardColor,
  //         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  //         title: const Text("Pindahkan ke Kordinat", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
  //         content: Column(
  //           mainAxisSize: MainAxisSize.min,
  //           crossAxisAlignment: CrossAxisAlignment.start,
  //           children: [
  //             Text("Masukkan Latitude dan Longitude untuk memusatkan area peta secara spesifik.", style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), height: 1.4)),
  //             const SizedBox(height: 16),
  //             TextField(
  //               controller: _latController,
  //               keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
  //               style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
  //               decoration: InputDecoration(
  //                 labelText: "Latitude",
  //                 hintText: "Contoh: -6.200000",
  //                 filled: true,
  //                 fillColor: Theme.of(context).scaffoldBackgroundColor,
  //                 border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
  //               ),
  //             ),
  //             const SizedBox(height: 12),
  //             TextField(
  //               controller: _lngController,
  //               keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
  //               style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
  //               decoration: InputDecoration(
  //                 labelText: "Longitude",
  //                 hintText: "Contoh: 106.816666",
  //                 filled: true,
  //                 fillColor: Theme.of(context).scaffoldBackgroundColor,
  //                 border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
  //               ),
  //             ),
  //           ],
  //         ),
  //         actions: [
  //           TextButton(
  //             onPressed: () => Navigator.pop(context),
  //             child: Text("Batal", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
  //           ),
  //           ElevatedButton(
  //             style: ElevatedButton.styleFrom(
  //               backgroundColor: Theme.of(context).primaryColor,
  //               shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  //               elevation: 0,
  //             ),
  //             onPressed: () {
  //               final lat = double.tryParse(_latController.text);
  //               final lng = double.tryParse(_lngController.text);
  //
  //               if (lat != null && lng != null) {
  //                 Navigator.pop(context); // Tutup dialog
  //                 _moveToLocation(LatLng(lat, lng)); // Pindah peta
  //               } else {
  //                 AppSnackbar.error(context, "Format kordinat yang dimasukkan tidak valid.");
  //               }
  //             },
  //             child: const Text(
  //               "Pindahkan Peta",
  //               style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
  //             ),
  //           ),
  //         ],
  //       );
  //     },
  //   );
  // }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Gambar Area Sekolah", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        // actions: [
        //   TextButton(
        //     onPressed: () {
        //       // Kirim kembali data koordinat ke Controller Setting
        //       final List<Map<String, double>> result = _polygonLatLngs.map((l) => {'lat': l.latitude, 'lng': l.longitude}).toList();
        //       Navigator.pop(context, result);
        //     },
        //     child: const Text("Selesai", style: TextStyle(fontWeight: FontWeight.bold)),
        //   ),
        // ],
      ),
      body: Center(
        child: Text('New Coming'),
      ),
      // body: Stack(
      //   children: [
      //     // 1. KOMPONEN PETA
      //     GoogleMap(
      //       initialCameraPosition: CameraPosition(
      //         target: _polygonLatLngs.isNotEmpty ? _polygonLatLngs.first : const LatLng(-6.200000, 106.816666),
      //         zoom: 17,
      //       ),
      //       onMapCreated: (ctrl) => _mapController = ctrl,
      //       markers: _markers,
      //       polygons: _polygons,
      //       onTap: (latLng) {
      //         setState(() {
      //           _polygonLatLngs.add(latLng);
      //           _updateMap();
      //         });
      //       },
      //     ),
      //
      //     // 2. TOOLTIP INSTRUKSI (Di Atas)
      //     Positioned(
      //       top: 16,
      //       left: 16,
      //       right: 16,
      //       child: Container(
      //         padding: const EdgeInsets.all(12),
      //         decoration: BoxDecoration(
      //           color: Theme.of(context).cardColor.withOpacity(0.95),
      //           borderRadius: BorderRadius.circular(12),
      //           boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 10, offset: const Offset(0, 4))],
      //         ),
      //         child: const Row(
      //           children: [
      //             Icon(EvaIcons.infoOutline, size: 18, color: Colors.blue),
      //             SizedBox(width: 8),
      //             Expanded(
      //               child: Text("Tap pada peta untuk menambah titik batas area sekolah. Minimal 3 titik.", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      //             ),
      //           ],
      //         ),
      //       ),
      //     ),
      //
      //     // 3. FLOATING SEARCH BAR & LAT/LNG BUTTON (Di Bawah Tooltip)
      //     Positioned(
      //       top: 76,
      //       left: 16,
      //       right: 16,
      //       child: Container(
      //         padding: const EdgeInsets.symmetric(horizontal: 12),
      //         decoration: BoxDecoration(
      //           color: Theme.of(context).cardColor,
      //           borderRadius: BorderRadius.circular(16),
      //           boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 15, offset: const Offset(0, 5))],
      //         ),
      //         child: Row(
      //           children: [
      //             Icon(EvaIcons.searchOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      //             const SizedBox(width: 8),
      //             Expanded(
      //               child: TextField(
      //                 controller: _searchController,
      //                 style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      //                 decoration: InputDecoration(
      //                   hintText: "Cari Kordinat (Lat, Lng)...",
      //                   hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      //                   border: InputBorder.none,
      //                 ),
      //                 onSubmitted: _handleSearch,
      //               ),
      //             ),
      //             Container(width: 1, height: 24, color: Theme.of(context).dividerColor.withOpacity(0.2)),
      //             IconButton(
      //               icon: Icon(EvaIcons.navigation2Outline, color: Theme.of(context).primaryColor),
      //               tooltip: "Set Kordinat Manual",
      //               onPressed: _showLatLngDialog,
      //             ),
      //           ],
      //         ),
      //       ),
      //     ),
      //
      //     // 4. TOMBOL RESET (Di Bawah)
      //     Positioned(
      //       bottom: 30,
      //       left: 16,
      //       child: FloatingActionButton.extended(
      //         onPressed: () {
      //           setState(() {
      //             _polygonLatLngs.clear();
      //             _updateMap();
      //           });
      //         },
      //         backgroundColor: Colors.redAccent,
      //         label: const Text(
      //           "Reset Area",
      //           style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
      //         ),
      //         icon: const Icon(EvaIcons.refreshOutline, color: Colors.white, size: 18),
      //       ),
      //     ),
      //   ],
      // ),
    );
  }
}
