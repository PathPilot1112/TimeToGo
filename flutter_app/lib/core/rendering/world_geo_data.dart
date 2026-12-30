/// Simplified geographically accurate continent & regional polygons as
/// `[latitude, longitude]` lists for zero-dependency orthographic 3D globe rendering.
/// Stored as flat `List<double>` pairs (`[lat0, lon0, lat1, lon1, ...]`) to keep
/// memory footprint tiny and eliminate per-frame allocations.
class WorldGeoPolygon {
  final String name;
  final List<double> latLonPairs;
  final int colorHex; // subtle biome tint (land vs desert vs polar)
  final bool highlightBorder;

  const WorldGeoPolygon({
    required this.name,
    required this.latLonPairs,
    this.colorHex = 0xFF1F3B2E,
    this.highlightBorder = false,
  });
}

/// India outline highlighted subtly when focused over South Asia.
const WorldGeoPolygon kIndiaHighlightPolygon = WorldGeoPolygon(
  name: 'India',
  colorHex: 0xFF2B5440,
  highlightBorder: true,
  latLonPairs: [
    35.5, 74.0, 34.4, 77.6, 32.7, 78.9, 31.1, 78.9, 30.2, 80.2, 28.8, 80.2,
    27.6, 82.8, 26.8, 84.9, 26.7, 88.2, 27.9, 88.8, 27.8, 91.6, 28.9, 94.5,
    29.3, 96.1, 27.8, 97.1, 26.4, 95.3, 24.8, 94.6, 22.9, 93.1, 21.9, 92.4,
    24.0, 91.4, 25.1, 89.8, 24.4, 88.6, 22.2, 89.0, 21.6, 87.8, 20.3, 86.7,
    19.1, 84.8, 17.7, 83.3, 16.2, 81.2, 14.5, 80.2, 13.1, 80.3, 10.3, 79.9,
    9.3, 79.1, 8.1, 77.5, 8.5, 76.9, 10.0, 76.2, 12.9, 74.8, 15.4, 73.8,
    19.1, 72.8, 21.1, 72.6, 21.7, 70.6, 20.8, 70.9, 22.2, 69.0, 23.0, 68.5,
    24.6, 70.9, 26.9, 69.6, 28.0, 70.6, 30.1, 73.9, 32.1, 74.6, 33.4, 74.0,
    34.8, 73.8,
  ],
);

const List<WorldGeoPolygon> kWorldGeoPolygons = [
  // Eurasia (broad continent with Mediterranean, Arabian, Indian, Indochina peninsulas)
  WorldGeoPolygon(
    name: 'Eurasia',
    colorHex: 0xFF213C30,
    latLonPairs: [
      36.0, -5.6, 38.7, -9.4, 43.3, -8.5, 43.4, -1.8, 48.4, -4.5, 51.0, 1.5,
      54.0, 8.5, 57.7, 10.6, 55.6, 12.5, 60.5, 5.1, 65.0, 11.2, 70.2, 20.0,
      70.8, 30.0, 69.0, 40.0, 68.5, 55.0, 71.5, 68.0, 73.5, 85.0, 76.5, 104.0,
      73.5, 128.0, 71.0, 150.0, 67.5, 175.0, 60.0, 165.0, 52.0, 158.0, 54.5, 141.0,
      46.5, 138.0, 42.3, 130.7, 35.1, 129.0, 37.5, 126.2, 39.8, 124.2, 39.0, 118.0,
      36.0, 120.4, 31.2, 122.0, 25.0, 119.5, 22.3, 114.2, 20.2, 110.2, 21.5, 107.8,
      16.0, 108.3, 11.5, 109.1, 9.0, 104.8, 13.5, 100.5, 8.5, 100.2, 1.3, 103.8,
      6.5, 99.8, 14.0, 98.1, 16.5, 96.2, 20.8, 92.4, 22.2, 89.0, 20.3, 86.7,
      17.7, 83.3, 13.1, 80.3, 8.1, 77.5, 10.0, 76.2, 15.4, 73.8, 19.1, 72.8,
      22.2, 69.0, 25.1, 67.0, 25.4, 61.5, 26.8, 56.5, 29.8, 49.0, 26.0, 50.8,
      25.2, 55.3, 22.6, 59.8, 16.5, 52.5, 12.6, 43.4, 21.5, 39.1, 29.5, 34.9,
      31.3, 32.3, 36.6, 36.1, 36.5, 29.0, 40.2, 26.4, 41.2, 29.1, 45.2, 29.7,
      46.5, 37.5, 42.2, 41.6, 40.5, 26.2, 37.8, 23.7, 40.5, 19.4, 45.6, 13.8,
      40.2, 18.4, 38.2, 15.6, 44.3, 8.9, 43.3, 5.4, 41.4, 2.2, 36.7, -2.5,
    ],
  ),
  // Arabian & Central Asian subtle warm desert accent
  WorldGeoPolygon(
    name: 'ArabiaDesert',
    colorHex: 0xFF3E3A2C,
    latLonPairs: [
      30.2, 35.0, 31.8, 41.5, 29.8, 48.8, 26.0, 50.5, 24.5, 55.5,
      22.5, 59.6, 16.5, 52.4, 12.8, 43.5, 21.4, 39.2, 28.0, 35.2,
    ],
  ),
  // Sri Lanka
  WorldGeoPolygon(
    name: 'SriLanka',
    colorHex: 0xFF284C3B,
    latLonPairs: [9.8, 80.1, 8.5, 81.2, 6.9, 81.8, 5.9, 80.5, 6.9, 79.8, 8.5, 79.8],
  ),
  // Japan
  WorldGeoPolygon(
    name: 'Japan',
    colorHex: 0xFF264738,
    latLonPairs: [44.2, 141.6, 43.2, 145.5, 40.5, 141.6, 35.5, 140.4, 33.4, 135.7, 31.2, 130.6, 34.4, 131.0, 37.5, 137.0, 41.4, 140.2],
  ),
  // Philippines
  WorldGeoPolygon(
    name: 'Philippines',
    colorHex: 0xFF244334,
    latLonPairs: [18.5, 120.7, 18.0, 122.4, 14.5, 123.5, 10.2, 125.8, 6.5, 126.2, 6.9, 122.1, 11.2, 122.0, 14.6, 120.2],
  ),
  // Sumatra
  WorldGeoPolygon(
    name: 'Sumatra',
    colorHex: 0xFF234132,
    latLonPairs: [5.5, 95.3, 3.6, 99.0, 0.2, 103.5, -5.8, 105.9, -5.5, 104.2, -1.0, 100.3, 4.0, 96.2],
  ),
  // Java
  WorldGeoPolygon(
    name: 'Java',
    colorHex: 0xFF234132,
    latLonPairs: [-6.1, 105.8, -6.9, 110.5, -7.8, 114.4, -8.5, 114.2, -8.0, 109.2, -6.9, 105.7],
  ),
  // Borneo
  WorldGeoPolygon(
    name: 'Borneo',
    colorHex: 0xFF223F31,
    latLonPairs: [6.8, 116.8, 5.2, 118.8, 1.0, 118.8, -3.5, 116.0, -3.1, 111.0, 1.5, 109.0, 4.5, 114.0],
  ),
  // New Guinea
  WorldGeoPolygon(
    name: 'NewGuinea',
    colorHex: 0xFF213C30,
    latLonPairs: [-1.0, 131.0, -2.5, 140.5, -6.0, 147.8, -10.2, 150.5, -9.0, 143.0, -5.5, 136.0, -2.5, 132.0],
  ),
  // United Kingdom & Ireland
  WorldGeoPolygon(
    name: 'UK',
    colorHex: 0xFF264637,
    latLonPairs: [58.6, -5.0, 57.6, -1.8, 52.8, 1.7, 50.2, -5.2, 53.4, -3.2, 55.6, -5.5],
  ),
  // Africa
  WorldGeoPolygon(
    name: 'Africa',
    colorHex: 0xFF33392A,
    latLonPairs: [
      35.8, -5.6, 37.1, 10.2, 32.5, 14.5, 31.3, 32.3, 21.5, 37.2, 12.6, 43.3,
      11.5, 51.2, 2.0, 45.3, -4.0, 39.8, -12.0, 40.5, -20.0, 35.0, -26.0, 33.0,
      -34.0, 25.0, -34.4, 18.4, -22.5, 14.4, -12.0, 13.7, -4.5, 11.7, 4.0, 9.2,
      5.0, 2.0, 4.5, -7.5, 11.5, -16.2, 18.0, -16.0, 27.0, -13.2, 32.5, -9.2,
    ],
  ),
  // Madagascar
  WorldGeoPolygon(
    name: 'Madagascar',
    colorHex: 0xFF274536,
    latLonPairs: [-12.2, 49.2, -16.0, 49.9, -25.1, 47.0, -24.5, 44.0, -16.5, 45.2],
  ),
  // Australia
  WorldGeoPolygon(
    name: 'Australia',
    colorHex: 0xFF3E352A,
    latLonPairs: [
      -12.5, 131.0, -11.5, 142.5, -19.0, 146.5, -26.5, 153.2, -33.9, 151.2,
      -37.8, 148.5, -38.3, 141.0, -34.5, 135.5, -31.8, 128.0, -34.4, 115.2,
      -26.0, 113.5, -20.2, 118.5, -15.5, 124.2,
    ],
  ),
  // New Zealand
  WorldGeoPolygon(
    name: 'NewZealand',
    colorHex: 0xFF264738,
    latLonPairs: [-34.5, 173.0, -37.8, 178.4, -41.6, 175.0, -46.2, 167.2, -41.8, 171.6],
  ),
  // North America
  WorldGeoPolygon(
    name: 'NorthAmerica',
    colorHex: 0xFF243F32,
    latLonPairs: [
      68.0, -166.0, 71.0, -156.0, 69.5, -135.0, 68.0, -100.0, 62.0, -78.0,
      54.0, -60.0, 46.0, -60.0, 41.0, -70.0, 35.0, -75.5, 25.2, -80.2,
      29.5, -85.0, 29.0, -95.0, 20.0, -87.0, 10.0, -83.0, 8.2, -77.5,
      15.5, -93.0, 22.0, -105.5, 31.5, -114.5, 34.0, -118.5, 42.0, -124.4,
      54.0, -131.0, 60.5, -148.0, 56.0, -161.0,
    ],
  ),
  // Greenland
  WorldGeoPolygon(
    name: 'Greenland',
    colorHex: 0xFF475569,
    latLonPairs: [82.0, -32.0, 75.0, -18.0, 66.0, -36.0, 60.2, -45.0, 70.0, -55.0, 79.0, -65.0],
  ),
  // South America
  WorldGeoPolygon(
    name: 'SouthAmerica',
    colorHex: 0xFF20402F,
    latLonPairs: [
      11.5, -73.0, 8.5, -60.0, 0.0, -50.0, -6.0, -35.2, -15.5, -39.0,
      -23.5, -44.0, -35.0, -53.5, -43.0, -64.5, -55.0, -68.0, -47.0, -75.0,
      -33.0, -71.6, -18.0, -70.5, -5.0, -81.0, 4.0, -77.5,
    ],
  ),
  // Antarctica polar rim
  WorldGeoPolygon(
    name: 'Antarctica',
    colorHex: 0xFF64748B,
    latLonPairs: [
      -70.0, -180.0, -68.0, -120.0, -65.0, -60.0, -71.0, -10.0, -69.0, 40.0,
      -66.5, 100.0, -69.0, 155.0, -74.0, 180.0, -89.5, 180.0, -89.5, -180.0,
    ],
  ),
];
