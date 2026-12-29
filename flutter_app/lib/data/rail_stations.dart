import 'package:flutter/material.dart';

class RailStationCoord {
  final String code;
  final String name;
  final double lat;
  final double lon;
  final String city;

  const RailStationCoord({
    required this.code,
    required this.name,
    required this.lat,
    required this.lon,
    required this.city,
  });
}

/// Real-world coordinates for major Indian Railways junctions & terminals.
/// Used when live Loko payloads omit lat/lon coordinates for a station code.
const Map<String, RailStationCoord> kRailStations = {
  'NDLS': RailStationCoord(code: 'NDLS', name: 'New Delhi', lat: 28.6429, lon: 77.2191, city: 'Delhi'),
  'DLI': RailStationCoord(code: 'DLI', name: 'Old Delhi Jn', lat: 28.6619, lon: 77.2279, city: 'Delhi'),
  'NZM': RailStationCoord(code: 'NZM', name: 'Hazrat Nizamuddin', lat: 28.5877, lon: 77.2508, city: 'Delhi'),
  'ANVT': RailStationCoord(code: 'ANVT', name: 'Anand Vihar Terminal', lat: 28.6491, lon: 77.3156, city: 'Delhi'),
  'CSMT': RailStationCoord(code: 'CSMT', name: 'Chhatrapati Shivaji Maharaj Terminus', lat: 18.9398, lon: 72.8355, city: 'Mumbai'),
  'MMCT': RailStationCoord(code: 'MMCT', name: 'Mumbai Central', lat: 18.9701, lon: 72.8195, city: 'Mumbai'),
  'BCT': RailStationCoord(code: 'BCT', name: 'Mumbai Central', lat: 18.9701, lon: 72.8195, city: 'Mumbai'),
  'BDTS': RailStationCoord(code: 'BDTS', name: 'Bandra Terminus', lat: 19.0626, lon: 72.8407, city: 'Mumbai'),
  'LTT': RailStationCoord(code: 'LTT', name: 'Lokmanya Tilak Terminus', lat: 19.0706, lon: 72.8919, city: 'Mumbai'),
  'DR': RailStationCoord(code: 'DR', name: 'Dadar', lat: 19.0178, lon: 72.8432, city: 'Mumbai'),
  'TNA': RailStationCoord(code: 'TNA', name: 'Thane', lat: 19.1860, lon: 72.9759, city: 'Mumbai'),
  'KYN': RailStationCoord(code: 'KYN', name: 'Kalyan Jn', lat: 19.2352, lon: 73.1305, city: 'Kalyan'),
  'SBC': RailStationCoord(code: 'SBC', name: 'KSR Bengaluru City', lat: 12.9781, lon: 77.5696, city: 'Bengaluru'),
  'YPR': RailStationCoord(code: 'YPR', name: 'Yesvantpur Jn', lat: 13.0238, lon: 77.5504, city: 'Bengaluru'),
  'SMVB': RailStationCoord(code: 'SMVB', name: 'SMVT Bengaluru', lat: 12.9964, lon: 77.6241, city: 'Bengaluru'),
  'HWH': RailStationCoord(code: 'HWH', name: 'Howrah Jn', lat: 22.5839, lon: 88.3426, city: 'Kolkata'),
  'SDAH': RailStationCoord(code: 'SDAH', name: 'Sealdah', lat: 22.5675, lon: 88.3709, city: 'Kolkata'),
  'KOAA': RailStationCoord(code: 'KOAA', name: 'Kolkata', lat: 22.6012, lon: 88.3854, city: 'Kolkata'),
  'MAS': RailStationCoord(code: 'MAS', name: 'MGR Chennai Central', lat: 13.0827, lon: 80.2750, city: 'Chennai'),
  'MS': RailStationCoord(code: 'MS', name: 'Chennai Egmore', lat: 13.0785, lon: 80.2610, city: 'Chennai'),
  'SC': RailStationCoord(code: 'SC', name: 'Secunderabad Jn', lat: 17.4344, lon: 78.5016, city: 'Hyderabad'),
  'HYB': RailStationCoord(code: 'HYB', name: 'Hyderabad Deccan', lat: 17.3921, lon: 78.4673, city: 'Hyderabad'),
  'KCG': RailStationCoord(code: 'KCG', name: 'Kacheguda', lat: 17.3895, lon: 78.4981, city: 'Hyderabad'),
  'PUNE': RailStationCoord(code: 'PUNE', name: 'Pune Jn', lat: 18.5289, lon: 73.8744, city: 'Pune'),
  'ADI': RailStationCoord(code: 'ADI', name: 'Ahmedabad Jn', lat: 23.0268, lon: 72.6010, city: 'Ahmedabad'),
  'BRC': RailStationCoord(code: 'BRC', name: 'Vadodara Jn', lat: 22.3107, lon: 73.1812, city: 'Vadodara'),
  'ST': RailStationCoord(code: 'ST', name: 'Surat', lat: 21.2049, lon: 72.8408, city: 'Surat'),
  'JP': RailStationCoord(code: 'JP', name: 'Jaipur Jn', lat: 26.9196, lon: 75.7878, city: 'Jaipur'),
  'AII': RailStationCoord(code: 'AII', name: 'Ajmer Jn', lat: 26.4565, lon: 74.6378, city: 'Ajmer'),
  'JU': RailStationCoord(code: 'JU', name: 'Jodhpur Jn', lat: 26.2837, lon: 73.0226, city: 'Jodhpur'),
  'UDZ': RailStationCoord(code: 'UDZ', name: 'Udaipur City', lat: 24.5720, lon: 73.6996, city: 'Udaipur'),
  'CNB': RailStationCoord(code: 'CNB', name: 'Kanpur Central', lat: 26.4541, lon: 80.3512, city: 'Kanpur'),
  'LKO': RailStationCoord(code: 'LKO', name: 'Lucknow NR', lat: 26.8318, lon: 80.9191, city: 'Lucknow'),
  'LJN': RailStationCoord(code: 'LJN', name: 'Lucknow Jn', lat: 26.8310, lon: 80.9199, city: 'Lucknow'),
  'PRYJ': RailStationCoord(code: 'PRYJ', name: 'Prayagraj Jn', lat: 25.4460, lon: 81.8295, city: 'Prayagraj'),
  'ALD': RailStationCoord(code: 'ALD', name: 'Prayagraj Jn', lat: 25.4460, lon: 81.8295, city: 'Prayagraj'),
  'BSB': RailStationCoord(code: 'BSB', name: 'Varanasi Jn', lat: 25.3270, lon: 82.9866, city: 'Varanasi'),
  'DDU': RailStationCoord(code: 'DDU', name: 'Pt DD Upadhyaya Jn', lat: 25.2764, lon: 83.1200, city: 'Mughalsarai'),
  'PNBE': RailStationCoord(code: 'PNBE', name: 'Patna Jn', lat: 25.6030, lon: 85.1376, city: 'Patna'),
  'GKP': RailStationCoord(code: 'GKP', name: 'Gorakhpur Jn', lat: 26.7484, lon: 83.3821, city: 'Gorakhpur'),
  'AGC': RailStationCoord(code: 'AGC', name: 'Agra Cantt', lat: 27.1586, lon: 77.9896, city: 'Agra'),
  'GWL': RailStationCoord(code: 'GWL', name: 'Gwalior Jn', lat: 26.2156, lon: 78.1828, city: 'Gwalior'),
  'VGLJ': RailStationCoord(code: 'VGLJ', name: 'Virangana Lakshmibai Jhansi', lat: 25.4486, lon: 78.5553, city: 'Jhansi'),
  'JHS': RailStationCoord(code: 'JHS', name: 'Jhansi Jn', lat: 25.4486, lon: 78.5553, city: 'Jhansi'),
  'BPL': RailStationCoord(code: 'BPL', name: 'Bhopal Jn', lat: 23.2679, lon: 77.4133, city: 'Bhopal'),
  'RKMP': RailStationCoord(code: 'RKMP', name: 'Rani Kamalapati', lat: 23.2215, lon: 77.4393, city: 'Bhopal'),
  'INDB': RailStationCoord(code: 'INDB', name: 'Indore Jn', lat: 22.7176, lon: 75.8685, city: 'Indore'),
  'NGP': RailStationCoord(code: 'NGP', name: 'Nagpur Jn', lat: 21.1520, lon: 79.0882, city: 'Nagpur'),
  'JBP': RailStationCoord(code: 'JBP', name: 'Jabalpur', lat: 23.1656, lon: 79.9502, city: 'Jabalpur'),
  'ET': RailStationCoord(code: 'ET', name: 'Itarsi Jn', lat: 22.6130, lon: 77.7660, city: 'Itarsi'),
  'KOTA': RailStationCoord(code: 'KOTA', name: 'Kota Jn', lat: 25.2233, lon: 75.8810, city: 'Kota'),
  'RTM': RailStationCoord(code: 'RTM', name: 'Ratlam Jn', lat: 23.3376, lon: 75.0499, city: 'Ratlam'),
  'ERS': RailStationCoord(code: 'ERS', name: 'Ernakulam Jn', lat: 9.9690, lon: 76.2909, city: 'Kochi'),
  'ERN': RailStationCoord(code: 'ERN', name: 'Ernakulam Town', lat: 9.9912, lon: 76.2878, city: 'Kochi'),
  'TVC': RailStationCoord(code: 'TVC', name: 'Thiruvananthapuram Central', lat: 8.4875, lon: 76.9525, city: 'Thiruvananthapuram'),
  'CLT': RailStationCoord(code: 'CLT', name: 'Kozhikode', lat: 11.2471, lon: 75.7804, city: 'Kozhikode'),
  'CBE': RailStationCoord(code: 'CBE', name: 'Coimbatore Jn', lat: 10.9968, lon: 76.9668, city: 'Coimbatore'),
  'MDU': RailStationCoord(code: 'MDU', name: 'Madurai Jn', lat: 9.9195, lon: 78.1103, city: 'Madurai'),
  'BZA': RailStationCoord(code: 'BZA', name: 'Vijayawada Jn', lat: 16.5186, lon: 80.6200, city: 'Vijayawada'),
  'VSKP': RailStationCoord(code: 'VSKP', name: 'Visakhapatnam', lat: 17.7219, lon: 83.2896, city: 'Visakhapatnam'),
  'BBS': RailStationCoord(code: 'BBS', name: 'Bhubaneswar', lat: 20.2662, lon: 85.8436, city: 'Bhubaneswar'),
  'KGP': RailStationCoord(code: 'KGP', name: 'Kharagpur Jn', lat: 22.3396, lon: 87.3266, city: 'Kharagpur'),
  'GHY': RailStationCoord(code: 'GHY', name: 'Guwahati', lat: 26.1818, lon: 91.7511, city: 'Guwahati'),
  'NJP': RailStationCoord(code: 'NJP', name: 'New Jalpaiguri', lat: 26.6836, lon: 88.4426, city: 'Siliguri'),
  'ASR': RailStationCoord(code: 'ASR', name: 'Amritsar Jn', lat: 31.6331, lon: 74.8675, city: 'Amritsar'),
  'CDG': RailStationCoord(code: 'CDG', name: 'Chandigarh', lat: 30.7016, lon: 76.8213, city: 'Chandigarh'),
  'DDN': RailStationCoord(code: 'DDN', name: 'Dehradun', lat: 30.3145, lon: 78.0332, city: 'Dehradun'),
  'HW': RailStationCoord(code: 'HW', name: 'Haridwar Jn', lat: 29.9478, lon: 78.1558, city: 'Haridwar'),
  'SVDK': RailStationCoord(code: 'SVDK', name: 'SMVD Katra', lat: 32.9896, lon: 74.9228, city: 'Katra'),
  'UMB': RailStationCoord(code: 'UMB', name: 'Ambala Cantt', lat: 30.3369, lon: 76.8277, city: 'Ambala'),
  'MAO': RailStationCoord(code: 'MAO', name: 'Madgaon Jn', lat: 15.2683, lon: 73.9708, city: 'Goa'),
  'SUR': RailStationCoord(code: 'SUR', name: 'Solapur', lat: 17.6691, lon: 75.8934, city: 'Solapur'),
  'R': RailStationCoord(code: 'R', name: 'Raipur Jn', lat: 21.2569, lon: 81.6295, city: 'Raipur'),
  'BSP': RailStationCoord(code: 'BSP', name: 'Bilaspur Jn', lat: 22.0626, lon: 82.1642, city: 'Bilaspur'),
  'RNC': RailStationCoord(code: 'RNC', name: 'Ranchi', lat: 23.3504, lon: 85.3204, city: 'Ranchi'),
  'TATA': RailStationCoord(code: 'TATA', name: 'Tatanagar Jn', lat: 22.7689, lon: 86.1972, city: 'Jamshedpur'),
  'BJU': RailStationCoord(code: 'BJU', name: 'Barauni Jn', lat: 25.4754, lon: 85.9963, city: 'Barauni'),
  'MTJ': RailStationCoord(code: 'MTJ', name: 'Mathura Jn', lat: 27.4796, lon: 77.6731, city: 'Mathura'),
  'TDL': RailStationCoord(code: 'TDL', name: 'Tundla Jn', lat: 27.2072, lon: 78.2345, city: 'Tundla'),
  'ALJN': RailStationCoord(code: 'ALJN', name: 'Aligarh Jn', lat: 27.8935, lon: 78.0751, city: 'Aligarh'),
  'ETW': RailStationCoord(code: 'ETW', name: 'Etawah Jn', lat: 26.7847, lon: 79.0209, city: 'Etawah'),
  'DHN': RailStationCoord(code: 'DHN', name: 'Dhanbad Jn', lat: 23.7928, lon: 86.4304, city: 'Dhanbad'),
  'ASN': RailStationCoord(code: 'ASN', name: 'Asansol Jn', lat: 23.6889, lon: 86.9742, city: 'Asansol'),
  'GAYA': RailStationCoord(code: 'GAYA', name: 'Gaya Jn', lat: 24.8054, lon: 84.9994, city: 'Gaya'),
  'KIR': RailStationCoord(code: 'KIR', name: 'Katihar Jn', lat: 25.5476, lon: 87.5718, city: 'Katihar'),
  'WL': RailStationCoord(code: 'WL', name: 'Warangal', lat: 17.9614, lon: 79.6095, city: 'Warangal'),
  'BPQ': RailStationCoord(code: 'BPQ', name: 'Balharshah', lat: 19.8398, lon: 79.3551, city: 'Balharshah'),
  'KPD': RailStationCoord(code: 'KPD', name: 'Katpadi Jn', lat: 12.9718, lon: 79.1380, city: 'Vellore'),
  'JTJ': RailStationCoord(code: 'JTJ', name: 'Jolarpettai Jn', lat: 12.5679, lon: 78.5734, city: 'Jolarpettai'),
  'SA': RailStationCoord(code: 'SA', name: 'Salem Jn', lat: 11.6708, lon: 78.1170, city: 'Salem'),
  'ED': RailStationCoord(code: 'ED', name: 'Erode Jn', lat: 11.3282, lon: 77.7273, city: 'Erode'),
  'TPJ': RailStationCoord(code: 'TPJ', name: 'Tiruchchirappalli Jn', lat: 10.7939, lon: 78.6852, city: 'Tiruchirappalli'),
  'TCR': RailStationCoord(code: 'TCR', name: 'Thrissur', lat: 10.5146, lon: 76.2089, city: 'Thrissur'),
  'PGT': RailStationCoord(code: 'PGT', name: 'Palakkad Jn', lat: 10.8035, lon: 76.6431, city: 'Palakkad'),
  'SRR': RailStationCoord(code: 'SRR', name: 'Shoranur Jn', lat: 10.7615, lon: 76.2712, city: 'Shoranur'),
  'LDH': RailStationCoord(code: 'LDH', name: 'Ludhiana Jn', lat: 30.9146, lon: 75.8473, city: 'Ludhiana'),
  'JAT': RailStationCoord(code: 'JAT', name: 'Jammu Tawi', lat: 32.7072, lon: 74.8806, city: 'Jammu'),
  'JUC': RailStationCoord(code: 'JUC', name: 'Jalandhar City', lat: 31.3318, lon: 75.5882, city: 'Jalandhar'),
  'PTKC': RailStationCoord(code: 'PTKC', name: 'Pathankot Cantt', lat: 32.2554, lon: 75.6384, city: 'Pathankot'),
  'MB': RailStationCoord(code: 'MB', name: 'Moradabad', lat: 28.8286, lon: 78.7702, city: 'Moradabad'),
  'BE': RailStationCoord(code: 'BE', name: 'Bareilly', lat: 28.3484, lon: 79.4239, city: 'Bareilly'),
  'SRE': RailStationCoord(code: 'SRE', name: 'Saharanpur', lat: 29.9616, lon: 77.5471, city: 'Saharanpur'),
  'RK': RailStationCoord(code: 'RK', name: 'Roorkee', lat: 29.8529, lon: 77.8780, city: 'Roorkee'),
  'PNP': RailStationCoord(code: 'PNP', name: 'Panipat Jn', lat: 29.3910, lon: 76.9682, city: 'Panipat'),
  'ABR': RailStationCoord(code: 'ABR', name: 'Abu Road', lat: 24.4796, lon: 72.7852, city: 'Abu Road'),
  'BSL': RailStationCoord(code: 'BSL', name: 'Bhusaval Jn', lat: 21.0457, lon: 75.7885, city: 'Bhusaval'),
  'AK': RailStationCoord(code: 'AK', name: 'Akola Jn', lat: 20.7136, lon: 77.0185, city: 'Akola'),
  'WR': RailStationCoord(code: 'WR', name: 'Wardha Jn', lat: 20.7339, lon: 78.5960, city: 'Wardha'),
  'JSG': RailStationCoord(code: 'JSG', name: 'Jharsuguda Jn', lat: 21.8554, lon: 84.0061, city: 'Jharsuguda'),
  'ROU': RailStationCoord(code: 'ROU', name: 'Rourkela', lat: 22.2279, lon: 84.8647, city: 'Rourkela'),
  'BLS': RailStationCoord(code: 'BLS', name: 'Balasore', lat: 21.4979, lon: 86.9218, city: 'Balasore'),
  'CTC': RailStationCoord(code: 'CTC', name: 'Cuttack', lat: 20.4648, lon: 85.8995, city: 'Cuttack'),
  'KUR': RailStationCoord(code: 'KUR', name: 'Khurda Road Jn', lat: 20.1518, lon: 85.7069, city: 'Khurda'),
  'NLR': RailStationCoord(code: 'NLR', name: 'Nellore', lat: 14.4557, lon: 79.9866, city: 'Nellore'),
  'GDR': RailStationCoord(code: 'GDR', name: 'Gudur Jn', lat: 14.1489, lon: 79.8453, city: 'Gudur'),
  'DD': RailStationCoord(code: 'DD', name: 'Daund Jn', lat: 18.4651, lon: 74.5797, city: 'Daund'),
  'WADI': RailStationCoord(code: 'WADI', name: 'Wadi', lat: 17.0510, lon: 76.9896, city: 'Wadi'),
  'GTL': RailStationCoord(code: 'GTL', name: 'Guntakal Jn', lat: 15.1710, lon: 77.3676, city: 'Guntakal'),
  'UBL': RailStationCoord(code: 'UBL', name: 'SSS Hubballi Jn', lat: 15.3446, lon: 75.1494, city: 'Hubballi'),
  'NK': RailStationCoord(code: 'NK', name: 'Nashik Road', lat: 19.9477, lon: 73.8414, city: 'Nashik'),
  'MMR': RailStationCoord(code: 'MMR', name: 'Manmad Jn', lat: 20.2528, lon: 74.4397, city: 'Manmad'),
  'SWM': RailStationCoord(code: 'SWM', name: 'Sawai Madhopur', lat: 26.0209, lon: 76.3455, city: 'Sawai Madhopur'),
  'VAPI': RailStationCoord(code: 'VAPI', name: 'Vapi', lat: 20.3728, lon: 72.9087, city: 'Vapi'),
  'UJN': RailStationCoord(code: 'UJN', name: 'Ujjain Jn', lat: 23.1782, lon: 75.7782, city: 'Ujjain'),
  'MFP': RailStationCoord(code: 'MFP', name: 'Muzaffarpur Jn', lat: 26.1225, lon: 85.3834, city: 'Muzaffarpur'),
  'BUG': RailStationCoord(code: 'BUG', name: 'Bagaha', lat: 27.1003, lon: 84.0884, city: 'Bagaha'),
  'RJPB': RailStationCoord(code: 'RJPB', name: 'Rajendra Nagar T', lat: 25.6033, lon: 85.1623, city: 'Patna'),
};

const List<String> kActiveTrunkTrains = [
  '12951', // Mumbai Rajdhani (MMCT -> NDLS)
  '12952', // Mumbai Rajdhani (NDLS -> MMCT)
  '12301', // Howrah Rajdhani (HWH -> NDLS)
  '12302', // Howrah Rajdhani (NDLS -> HWH)
  '12431', // Trivandrum Rajdhani
  '12432', // Trivandrum Rajdhani
  '22691', // Bengaluru Rajdhani (SBC -> NZM)
  '22692', // Bengaluru Rajdhani (NZM -> SBC)
  '12002', // Bhopal Shatabdi (NDLS -> RKMP)
  '12001', // Bhopal Shatabdi (RKMP -> NDLS)
  '22436', // New Delhi - Varanasi Vande Bharat
  '20901', // Mumbai Central - Gandhinagar Vande Bharat
  '22223', // CSMT - Sainagar Shirdi Vande Bharat
  '20661', // KSR Bengaluru - Dharwad Vande Bharat
  '12627', // Karnataka Express (SBC -> NDLS)
  '12628', // Karnataka Express (NDLS -> SBC)
  '12723', // Telangana Express (HYB -> NDLS)
  '12841', // Coromandel Express (SHM -> MAS)
  '12860', // Gitanjali Express (HWH -> CSMT)
  '12138', // Punjab Mail (FZR -> CSMT)
];

RailStationCoord? lookupRailStation(String? code) {
  if (code == null || code.trim().isEmpty) return null;
  return kRailStations[code.trim().toUpperCase()];
}

Color trainDelayColor(int? delayMin, {String? status}) {
  final s = (status ?? '').toLowerCase();
  if (s.contains('cancel')) return const Color(0xFFDC2626);
  if (s.contains('end') || s.contains('complet') || s.contains('arriv')) {
    return const Color(0xFF64748B);
  }
  if (s.contains('not_started') || s.contains('not started')) {
    return const Color(0xFF0284C7);
  }
  if (delayMin != null) {
    if (delayMin >= 45) return const Color(0xFFDC2626);
    if (delayMin >= 15) return const Color(0xFFD97706);
    return const Color(0xFF059669);
  }
  return const Color(0xFF1F5BFF);
}

String trainStatusLabel(String? status, int? delayMin) {
  final s = (status ?? '').toLowerCase();
  if (s.contains('cancel')) return 'Cancelled';
  if (s == 'end' || s.contains('complet')) return 'Journey Completed';
  if (s.contains('not_started') || s.contains('not started')) return 'Not Started Yet';
  if (delayMin != null) {
    if (delayMin <= 2) return 'Running · On Time';
    if (delayMin < 60) return 'Running · Delayed ${delayMin}m';
    final h = delayMin ~/ 60;
    final m = delayMin % 60;
    return 'Running · Delayed ${h}h ${m}m';
  }
  if (s.contains('running')) return 'Running Live';
  return 'Live Status';
}

String formatDelayShort(int? delayMin) {
  if (delayMin == null) return '—';
  if (delayMin <= 1) return 'On time';
  if (delayMin < 60) return '+$delayMin min';
  final h = delayMin ~/ 60;
  final m = delayMin % 60;
  return '+${h}h ${m}m';
}

int? parseBoardDelayMin(String? delay) {
  if (delay == null || delay.trim().isEmpty) return null;
  final lower = delay.toLowerCase();
  if (lower.contains('on time') || lower.contains('rt')) return 0;
  final hMatch = RegExp(r'(\d+)\s*h').firstMatch(lower);
  final mMatch = RegExp(r'(\d+)\s*m').firstMatch(lower);
  if (hMatch != null || mMatch != null) {
    return (hMatch != null ? int.parse(hMatch.group(1)!) * 60 : 0) +
        (mMatch != null ? int.parse(mMatch.group(1)!) : 0);
  }
  final nMatch = RegExp(r'(\d+)').firstMatch(lower);
  return nMatch != null ? int.parse(nMatch.group(1)!) : null;
}
