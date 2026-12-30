import 'package:flutter/material.dart';

class Runway3D {
  final String ident;
  final double headingDeg;
  final double lengthM;
  final double xM;
  final double zM;

  const Runway3D({
    required this.ident,
    required this.headingDeg,
    required this.lengthM,
    required this.xM,
    required this.zM,
  });
}

class AircraftSpec3D {
  final String typeCode;
  final String label;
  final double lengthM;
  final double wingspanM;
  final double fuselageWidthM;
  final double fuselageHeightM;
  final double tailHeightM;
  final int engineCount;
  final double engineDiameterM;
  final String engineType; // 'turbofan', 'turboprop', 'piston', 'fighter', 'rotor'
  final String engineMount; // 'underwing', 'rear', 'trijet', 'nose', 'rotor'
  final String tailType; // 'conventional', 't-tail', 'twin-fin', 'heli'
  final String wingletStyle; // 'none', 'sharklet', 'cant', 'raked', 'split'
  final String upperDeck; // 'none', 'b747-hump', 'a380-full'
  final double wingSweepDeg;
  final bool cockpitMask;
  final bool chevrons;
  final bool doubleDeck;
  final String wingMount; // 'low', 'mid', 'high'
  final int flapTrackFairings;
  final String noseShape; // 'airliner', 'sleek', 'blunt', 'pointed'

  const AircraftSpec3D({
    required this.typeCode,
    this.label = '',
    required this.lengthM,
    required this.wingspanM,
    required this.fuselageWidthM,
    double? fuselageHeightM,
    required this.tailHeightM,
    required this.engineCount,
    this.engineDiameterM = 2.4,
    this.engineType = 'turbofan',
    this.engineMount = 'underwing',
    this.tailType = 'conventional',
    this.wingletStyle = 'sharklet',
    this.upperDeck = 'none',
    this.wingSweepDeg = 28,
    this.cockpitMask = false,
    this.chevrons = false,
    this.doubleDeck = false,
    this.wingMount = 'low',
    this.flapTrackFairings = 3,
    this.noseShape = 'airliner',
  }) : fuselageHeightM = fuselageHeightM ?? fuselageWidthM;
}

AircraftSpec3D resolveAircraftSpec3D(String? typeCode, {double? altM}) {
  final code = (typeCode ?? '').trim().toUpperCase();
  const table = <String, AircraftSpec3D>{
    // SUPERHEAVY
    'A388': AircraftSpec3D(typeCode: 'A388', label: 'Airbus A380-800', lengthM: 72.7, wingspanM: 79.8, fuselageWidthM: 7.14, fuselageHeightM: 8.4, tailHeightM: 24.1, engineCount: 4, engineDiameterM: 3.16, wingletStyle: 'cant', upperDeck: 'a380-full', wingSweepDeg: 33.5, doubleDeck: true, flapTrackFairings: 4, noseShape: 'blunt'),
    // QUAD HEAVY & MILITARY TRANSPORT
    'B748': AircraftSpec3D(typeCode: 'B748', label: 'Boeing 747-8', lengthM: 76.3, wingspanM: 68.4, fuselageWidthM: 6.5, fuselageHeightM: 7.8, tailHeightM: 19.4, engineCount: 4, engineDiameterM: 2.86, wingletStyle: 'raked', upperDeck: 'b747-hump', wingSweepDeg: 37.5, chevrons: true, doubleDeck: true, flapTrackFairings: 4),
    'B744': AircraftSpec3D(typeCode: 'B744', label: 'Boeing 747-400', lengthM: 70.7, wingspanM: 64.4, fuselageWidthM: 6.5, fuselageHeightM: 7.8, tailHeightM: 19.4, engineCount: 4, engineDiameterM: 2.65, wingletStyle: 'sharklet', upperDeck: 'b747-hump', wingSweepDeg: 37.5, doubleDeck: true, flapTrackFairings: 4),
    'A346': AircraftSpec3D(typeCode: 'A346', label: 'Airbus A340-600', lengthM: 75.4, wingspanM: 63.5, fuselageWidthM: 5.64, tailHeightM: 17.9, engineCount: 4, engineDiameterM: 2.47, wingletStyle: 'sharklet', wingSweepDeg: 30, flapTrackFairings: 4),
    'A343': AircraftSpec3D(typeCode: 'A343', label: 'Airbus A340-300', lengthM: 63.7, wingspanM: 60.3, fuselageWidthM: 5.64, tailHeightM: 16.9, engineCount: 4, engineDiameterM: 1.98, wingletStyle: 'sharklet', wingSweepDeg: 30, flapTrackFairings: 4),
    'C17': AircraftSpec3D(typeCode: 'C17', label: 'C-17 Globemaster III', lengthM: 53.0, wingspanM: 51.8, fuselageWidthM: 6.8, tailHeightM: 16.8, engineCount: 4, engineDiameterM: 2.18, wingMount: 'high', wingSweepDeg: 25, tailType: 't-tail', wingletStyle: 'sharklet', flapTrackFairings: 3, noseShape: 'blunt'),
    'A124': AircraftSpec3D(typeCode: 'A124', label: 'Antonov An-124', lengthM: 69.1, wingspanM: 73.3, fuselageWidthM: 7.4, fuselageHeightM: 7.6, tailHeightM: 21.1, engineCount: 4, engineDiameterM: 2.55, wingMount: 'high', wingSweepDeg: 32, wingletStyle: 'none', flapTrackFairings: 4, noseShape: 'blunt'),
    'A400': AircraftSpec3D(typeCode: 'A400', label: 'Airbus A400M Atlas', lengthM: 45.1, wingspanM: 42.4, fuselageWidthM: 5.64, tailHeightM: 14.7, engineCount: 4, engineType: 'turboprop', engineDiameterM: 1.5, wingMount: 'high', wingSweepDeg: 18, tailType: 't-tail', wingletStyle: 'none', flapTrackFairings: 3, noseShape: 'blunt'),
    // WIDE-BODY TWINS
    'B77W': AircraftSpec3D(typeCode: 'B77W', label: 'Boeing 777-300ER', lengthM: 73.9, wingspanM: 64.8, fuselageWidthM: 6.2, tailHeightM: 18.5, engineCount: 2, engineDiameterM: 3.43, wingletStyle: 'raked', wingSweepDeg: 31.6, flapTrackFairings: 4),
    'B772': AircraftSpec3D(typeCode: 'B772', label: 'Boeing 777-200ER', lengthM: 63.7, wingspanM: 60.9, fuselageWidthM: 6.2, tailHeightM: 18.5, engineCount: 2, engineDiameterM: 3.12, wingletStyle: 'none', wingSweepDeg: 31.6, flapTrackFairings: 4),
    'B779': AircraftSpec3D(typeCode: 'B779', label: 'Boeing 777-9X', lengthM: 76.7, wingspanM: 71.8, fuselageWidthM: 6.2, tailHeightM: 19.7, engineCount: 2, engineDiameterM: 3.7, wingletStyle: 'raked', wingSweepDeg: 32, chevrons: true, flapTrackFairings: 4, noseShape: 'sleek'),
    'A35K': AircraftSpec3D(typeCode: 'A35K', label: 'Airbus A350-1000', lengthM: 73.8, wingspanM: 64.8, fuselageWidthM: 5.96, fuselageHeightM: 6.09, tailHeightM: 17.1, engineCount: 2, engineDiameterM: 3.0, wingletStyle: 'cant', wingSweepDeg: 31.9, cockpitMask: true, flapTrackFairings: 4, noseShape: 'sleek'),
    'A359': AircraftSpec3D(typeCode: 'A359', label: 'Airbus A350-900', lengthM: 66.8, wingspanM: 64.8, fuselageWidthM: 5.96, fuselageHeightM: 6.09, tailHeightM: 17.1, engineCount: 2, engineDiameterM: 3.0, wingletStyle: 'cant', wingSweepDeg: 31.9, cockpitMask: true, flapTrackFairings: 4, noseShape: 'sleek'),
    'B78X': AircraftSpec3D(typeCode: 'B78X', label: 'Boeing 787-10', lengthM: 68.3, wingspanM: 60.1, fuselageWidthM: 5.77, fuselageHeightM: 5.97, tailHeightM: 17.0, engineCount: 2, engineDiameterM: 2.85, wingletStyle: 'raked', wingSweepDeg: 32.2, chevrons: true, flapTrackFairings: 3, noseShape: 'sleek'),
    'B789': AircraftSpec3D(typeCode: 'B789', label: 'Boeing 787-9', lengthM: 62.8, wingspanM: 60.1, fuselageWidthM: 5.77, fuselageHeightM: 5.97, tailHeightM: 17.0, engineCount: 2, engineDiameterM: 2.85, wingletStyle: 'raked', wingSweepDeg: 32.2, chevrons: true, flapTrackFairings: 3, noseShape: 'sleek'),
    'B788': AircraftSpec3D(typeCode: 'B788', label: 'Boeing 787-8', lengthM: 56.7, wingspanM: 60.1, fuselageWidthM: 5.77, fuselageHeightM: 5.97, tailHeightM: 16.9, engineCount: 2, engineDiameterM: 2.85, wingletStyle: 'raked', wingSweepDeg: 32.2, chevrons: true, flapTrackFairings: 3, noseShape: 'sleek'),
    'A339': AircraftSpec3D(typeCode: 'A339', label: 'Airbus A330-900neo', lengthM: 63.7, wingspanM: 64.0, fuselageWidthM: 5.64, tailHeightM: 16.8, engineCount: 2, engineDiameterM: 2.84, wingletStyle: 'cant', wingSweepDeg: 30, cockpitMask: true, flapTrackFairings: 4),
    'A333': AircraftSpec3D(typeCode: 'A333', label: 'Airbus A330-300', lengthM: 63.7, wingspanM: 60.3, fuselageWidthM: 5.64, tailHeightM: 16.8, engineCount: 2, engineDiameterM: 2.47, wingletStyle: 'sharklet', wingSweepDeg: 30, flapTrackFairings: 4),
    'A332': AircraftSpec3D(typeCode: 'A332', label: 'Airbus A330-200', lengthM: 58.8, wingspanM: 60.3, fuselageWidthM: 5.64, tailHeightM: 17.4, engineCount: 2, engineDiameterM: 2.47, wingletStyle: 'sharklet', wingSweepDeg: 30, flapTrackFairings: 4),
    'B763': AircraftSpec3D(typeCode: 'B763', label: 'Boeing 767-300ER', lengthM: 54.9, wingspanM: 47.6, fuselageWidthM: 5.03, fuselageHeightM: 5.41, tailHeightM: 15.8, engineCount: 2, engineDiameterM: 2.4, wingletStyle: 'sharklet', wingSweepDeg: 31.5, flapTrackFairings: 3),
    'MD11': AircraftSpec3D(typeCode: 'MD11', label: 'McDonnell Douglas MD-11', lengthM: 61.2, wingspanM: 51.7, fuselageWidthM: 6.02, tailHeightM: 17.6, engineCount: 3, engineDiameterM: 2.45, engineMount: 'trijet', wingletStyle: 'sharklet', wingSweepDeg: 35, flapTrackFairings: 3),
    // NARROW-BODY AIRLINERS
    'B753': AircraftSpec3D(typeCode: 'B753', label: 'Boeing 757-300', lengthM: 54.5, wingspanM: 38.1, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 13.6, engineCount: 2, engineDiameterM: 1.98, wingletStyle: 'sharklet', wingSweepDeg: 25, flapTrackFairings: 3, noseShape: 'sleek'),
    'B752': AircraftSpec3D(typeCode: 'B752', label: 'Boeing 757-200', lengthM: 47.3, wingspanM: 38.1, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 13.6, engineCount: 2, engineDiameterM: 1.98, wingletStyle: 'sharklet', wingSweepDeg: 25, flapTrackFairings: 3, noseShape: 'sleek'),
    'A21N': AircraftSpec3D(typeCode: 'A21N', label: 'Airbus A321neo', lengthM: 44.5, wingspanM: 35.8, fuselageWidthM: 3.95, fuselageHeightM: 4.14, tailHeightM: 11.8, engineCount: 2, engineDiameterM: 2.06, wingletStyle: 'sharklet', wingSweepDeg: 25, cockpitMask: true, flapTrackFairings: 3),
    'A321': AircraftSpec3D(typeCode: 'A321', label: 'Airbus A321', lengthM: 44.5, wingspanM: 34.1, fuselageWidthM: 3.95, fuselageHeightM: 4.14, tailHeightM: 11.8, engineCount: 2, engineDiameterM: 1.74, wingletStyle: 'sharklet', wingSweepDeg: 25, flapTrackFairings: 3),
    'A20N': AircraftSpec3D(typeCode: 'A20N', label: 'Airbus A320neo', lengthM: 37.6, wingspanM: 35.8, fuselageWidthM: 3.95, fuselageHeightM: 4.14, tailHeightM: 11.8, engineCount: 2, engineDiameterM: 2.06, wingletStyle: 'sharklet', wingSweepDeg: 25, cockpitMask: true, flapTrackFairings: 3),
    'A320': AircraftSpec3D(typeCode: 'A320', label: 'Airbus A320', lengthM: 37.6, wingspanM: 34.1, fuselageWidthM: 3.95, fuselageHeightM: 4.14, tailHeightM: 11.8, engineCount: 2, engineDiameterM: 1.74, wingletStyle: 'none', wingSweepDeg: 25, flapTrackFairings: 3),
    'A319': AircraftSpec3D(typeCode: 'A319', label: 'Airbus A319', lengthM: 33.8, wingspanM: 34.1, fuselageWidthM: 3.95, fuselageHeightM: 4.14, tailHeightM: 11.8, engineCount: 2, engineDiameterM: 1.74, wingletStyle: 'sharklet', wingSweepDeg: 25, flapTrackFairings: 3),
    'B39M': AircraftSpec3D(typeCode: 'B39M', label: 'Boeing 737 MAX 9', lengthM: 42.2, wingspanM: 35.9, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 12.3, engineCount: 2, engineDiameterM: 1.76, wingletStyle: 'split', wingSweepDeg: 25, chevrons: true, flapTrackFairings: 3, noseShape: 'sleek'),
    'B38M': AircraftSpec3D(typeCode: 'B38M', label: 'Boeing 737 MAX 8', lengthM: 39.5, wingspanM: 35.9, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 12.3, engineCount: 2, engineDiameterM: 1.76, wingletStyle: 'split', wingSweepDeg: 25, chevrons: true, flapTrackFairings: 3, noseShape: 'sleek'),
    'B739': AircraftSpec3D(typeCode: 'B739', label: 'Boeing 737-900ER', lengthM: 42.1, wingspanM: 35.8, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 12.5, engineCount: 2, engineDiameterM: 1.55, wingletStyle: 'split', wingSweepDeg: 25, flapTrackFairings: 3, noseShape: 'sleek'),
    'B738': AircraftSpec3D(typeCode: 'B738', label: 'Boeing 737-800', lengthM: 39.5, wingspanM: 35.8, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 12.5, engineCount: 2, engineDiameterM: 1.55, wingletStyle: 'sharklet', wingSweepDeg: 25, flapTrackFairings: 3, noseShape: 'sleek'),
    'B737': AircraftSpec3D(typeCode: 'B737', label: 'Boeing 737-700', lengthM: 33.6, wingspanM: 35.8, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 12.5, engineCount: 2, engineDiameterM: 1.55, wingletStyle: 'sharklet', wingSweepDeg: 25, flapTrackFairings: 3, noseShape: 'sleek'),
    // REGIONAL JETS & BIZJETS
    'BCS3': AircraftSpec3D(typeCode: 'BCS3', label: 'Airbus A220-300', lengthM: 38.7, wingspanM: 35.1, fuselageWidthM: 3.5, fuselageHeightM: 3.7, tailHeightM: 11.5, engineCount: 2, engineDiameterM: 1.85, wingletStyle: 'sharklet', wingSweepDeg: 25, flapTrackFairings: 3, noseShape: 'sleek'),
    'E195': AircraftSpec3D(typeCode: 'E195', label: 'Embraer E195-E2', lengthM: 41.5, wingspanM: 35.1, fuselageWidthM: 3.01, fuselageHeightM: 3.35, tailHeightM: 10.9, engineCount: 2, engineDiameterM: 1.85, wingletStyle: 'raked', wingSweepDeg: 23, flapTrackFairings: 2, noseShape: 'sleek'),
    'E190': AircraftSpec3D(typeCode: 'E190', label: 'Embraer E190', lengthM: 36.2, wingspanM: 28.7, fuselageWidthM: 3.01, fuselageHeightM: 3.35, tailHeightM: 10.6, engineCount: 2, engineDiameterM: 1.5, wingletStyle: 'sharklet', wingSweepDeg: 23, flapTrackFairings: 2, noseShape: 'sleek'),
    'E175': AircraftSpec3D(typeCode: 'E175', label: 'Embraer E175', lengthM: 31.7, wingspanM: 28.6, fuselageWidthM: 3.01, fuselageHeightM: 3.35, tailHeightM: 9.7, engineCount: 2, engineDiameterM: 1.4, wingletStyle: 'sharklet', wingSweepDeg: 22, flapTrackFairings: 2, noseShape: 'sleek'),
    'CRJ9': AircraftSpec3D(typeCode: 'CRJ9', label: 'Bombardier CRJ-900', lengthM: 36.2, wingspanM: 24.8, fuselageWidthM: 2.69, tailHeightM: 7.5, engineCount: 2, engineDiameterM: 1.25, engineMount: 'rear', tailType: 't-tail', wingletStyle: 'sharklet', wingSweepDeg: 24, flapTrackFairings: 2, noseShape: 'sleek'),
    'CRJ7': AircraftSpec3D(typeCode: 'CRJ7', label: 'Bombardier CRJ-700', lengthM: 32.5, wingspanM: 23.2, fuselageWidthM: 2.69, tailHeightM: 7.6, engineCount: 2, engineDiameterM: 1.25, engineMount: 'rear', tailType: 't-tail', wingletStyle: 'sharklet', wingSweepDeg: 24, flapTrackFairings: 2, noseShape: 'sleek'),
    'GLF6': AircraftSpec3D(typeCode: 'GLF6', label: 'Gulfstream G650', lengthM: 30.4, wingspanM: 30.4, fuselageWidthM: 2.59, tailHeightM: 7.7, engineCount: 2, engineDiameterM: 1.48, engineMount: 'rear', tailType: 't-tail', wingletStyle: 'sharklet', wingSweepDeg: 36, flapTrackFairings: 2, noseShape: 'sleek'),
    'C525': AircraftSpec3D(typeCode: 'C525', label: 'Cessna CitationJet', lengthM: 15.8, wingspanM: 15.5, fuselageWidthM: 1.55, tailHeightM: 4.5, engineCount: 2, engineDiameterM: 0.9, engineMount: 'rear', tailType: 't-tail', wingletStyle: 'none', wingSweepDeg: 14, flapTrackFairings: 0, noseShape: 'sleek'),
    // TURBOPROPS & GA
    'AT76': AircraftSpec3D(typeCode: 'AT76', label: 'ATR 72-600', lengthM: 27.2, wingspanM: 27.1, fuselageWidthM: 2.77, tailHeightM: 7.65, engineCount: 2, engineDiameterM: 1.05, engineType: 'turboprop', tailType: 't-tail', wingletStyle: 'none', wingSweepDeg: 4, wingMount: 'high', flapTrackFairings: 2),
    'DH8D': AircraftSpec3D(typeCode: 'DH8D', label: 'Dash 8 Q400', lengthM: 32.8, wingspanM: 28.4, fuselageWidthM: 2.69, tailHeightM: 8.3, engineCount: 2, engineDiameterM: 1.15, engineType: 'turboprop', tailType: 't-tail', wingletStyle: 'none', wingSweepDeg: 4, wingMount: 'high', flapTrackFairings: 2, noseShape: 'sleek'),
    'C130': AircraftSpec3D(typeCode: 'C130', label: 'C-130 Hercules', lengthM: 29.8, wingspanM: 40.4, fuselageWidthM: 4.1, tailHeightM: 11.7, engineCount: 4, engineDiameterM: 1.1, engineType: 'turboprop', wingletStyle: 'none', wingSweepDeg: 4, wingMount: 'high', flapTrackFairings: 2, noseShape: 'blunt'),
    'C172': AircraftSpec3D(typeCode: 'C172', label: 'Cessna 172 Skyhawk', lengthM: 8.3, wingspanM: 11.0, fuselageWidthM: 1.25, fuselageHeightM: 1.35, tailHeightM: 2.7, engineCount: 1, engineDiameterM: 0.7, engineType: 'piston', engineMount: 'nose', wingletStyle: 'none', wingSweepDeg: 2, wingMount: 'high', flapTrackFairings: 0, noseShape: 'blunt'),
    'PA28': AircraftSpec3D(typeCode: 'PA28', label: 'Piper PA-28 Cherokee', lengthM: 7.3, wingspanM: 10.7, fuselageWidthM: 1.15, fuselageHeightM: 1.2, tailHeightM: 2.2, engineCount: 1, engineDiameterM: 0.65, engineType: 'piston', engineMount: 'nose', wingletStyle: 'none', wingSweepDeg: 2, wingMount: 'low', flapTrackFairings: 0, noseShape: 'blunt'),
    // MILITARY FIGHTERS
    'F35': AircraftSpec3D(typeCode: 'F35', label: 'F-35 Lightning II', lengthM: 15.7, wingspanM: 10.7, fuselageWidthM: 2.2, fuselageHeightM: 1.6, tailHeightM: 4.4, engineCount: 1, engineDiameterM: 1.35, engineType: 'fighter', engineMount: 'rear', tailType: 'twin-fin', wingletStyle: 'none', wingSweepDeg: 34, wingMount: 'mid', flapTrackFairings: 0, noseShape: 'pointed'),
    'F16': AircraftSpec3D(typeCode: 'F16', label: 'F-16 Fighting Falcon', lengthM: 15.1, wingspanM: 10.0, fuselageWidthM: 1.8, fuselageHeightM: 1.4, tailHeightM: 4.9, engineCount: 1, engineDiameterM: 1.2, engineType: 'fighter', engineMount: 'rear', tailType: 'conventional', wingletStyle: 'none', wingSweepDeg: 40, wingMount: 'mid', flapTrackFairings: 0, noseShape: 'pointed'),
    'F18': AircraftSpec3D(typeCode: 'F18', label: 'F/A-18 Hornet', lengthM: 18.3, wingspanM: 13.6, fuselageWidthM: 2.3, fuselageHeightM: 1.5, tailHeightM: 4.9, engineCount: 2, engineDiameterM: 1.05, engineType: 'fighter', engineMount: 'rear', tailType: 'twin-fin', wingletStyle: 'none', wingSweepDeg: 35, wingMount: 'mid', flapTrackFairings: 0, noseShape: 'pointed'),
    'EUFI': AircraftSpec3D(typeCode: 'EUFI', label: 'Eurofighter Typhoon', lengthM: 16.0, wingspanM: 11.0, fuselageWidthM: 2.0, fuselageHeightM: 1.4, tailHeightM: 5.3, engineCount: 2, engineDiameterM: 0.95, engineType: 'fighter', engineMount: 'rear', tailType: 'conventional', wingletStyle: 'none', wingSweepDeg: 52, wingMount: 'low', flapTrackFairings: 0, noseShape: 'pointed'),
    // HELICOPTER
    'H145': AircraftSpec3D(typeCode: 'H145', label: 'Airbus H145', lengthM: 13.6, wingspanM: 11.0, fuselageWidthM: 1.85, fuselageHeightM: 1.75, tailHeightM: 3.9, engineCount: 2, engineDiameterM: 11.0, engineType: 'rotor', engineMount: 'rotor', tailType: 'heli', wingletStyle: 'none', wingSweepDeg: 0, wingMount: 'high', flapTrackFairings: 0, noseShape: 'blunt'),
  };

  if (table.containsKey(code)) return table[code]!;
  const aliases = <String, String>{
    'A380': 'A388',
    'B741': 'B744', 'B742': 'B744', 'B743': 'B744', 'B74R': 'B744', 'B74S': 'B744', 'BLCF': 'B744',
    'A342': 'A343', 'A345': 'A346', 'IL96': 'A343',
    'A350': 'A359', 'B787': 'B789',
    'B773': 'B77W', 'B77L': 'B772', 'B778': 'B779',
    'A330': 'A333', 'A338': 'A332',
    'B762': 'B763', 'B764': 'B763', 'A306': 'A332', 'A310': 'A332', 'A30B': 'A332', 'DC10': 'MD11',
    'A318': 'A319', 'A32N': 'A20N',
    'B736': 'B737', 'B735': 'B737', 'B734': 'B738', 'B733': 'B737', 'B37M': 'B737',
    'BCS1': 'BCS3', 'E290': 'E190', 'E295': 'E195', 'E170': 'E175',
    'CRJ2': 'CRJ7', 'CRJX': 'CRJ9',
    'AT43': 'AT76', 'AT45': 'AT76', 'AT72': 'AT76', 'DH8A': 'DH8D', 'DH8B': 'DH8D', 'DH8C': 'DH8D',
    'C30J': 'C130',
    'F15': 'F18', 'F22': 'F35', 'F18H': 'F18', 'F18S': 'F18', 'FA18': 'F18', 'TYPH': 'EUFI', 'RFAL': 'EUFI',
    'C150': 'C172', 'C152': 'C172', 'C182': 'C172', 'C206': 'C172', 'C208': 'C172', 'SR20': 'PA28', 'SR22': 'PA28',
    'DA40': 'PA28', 'PA18': 'C172', 'PA32': 'PA28',
    'R22': 'H145', 'R44': 'H145', 'R66': 'H145', 'EC35': 'H145', 'EC45': 'H145', 'H125': 'H145', 'H135': 'H145',
    'H160': 'H145', 'H175': 'H145', 'H225': 'H145', 'S76': 'H145', 'S92': 'H145', 'UH60': 'H145', 'H60': 'H145',
  };
  final aliased = aliases[code];
  if (aliased != null && table.containsKey(aliased)) return table[aliased]!;
  if (code.startsWith('A38')) return table['A388']!;
  if (code.startsWith('B74')) return table['B744']!;
  if (code.startsWith('B77')) return table['B77W']!;
  if (code.startsWith('A35')) return table['A359']!;
  if (code.startsWith('B78')) return table['B789']!;
  if (code.startsWith('A34')) return table['A343']!;
  if (code.startsWith('A33')) return table['A333']!;
  if (code.startsWith('B76')) return table['B763']!;
  if (code.startsWith('B75')) return table['B752']!;
  if (code.startsWith('E19')) return table['E190']!;
  if (code.startsWith('E17')) return table['E175']!;
  if (code.startsWith('CRJ')) return table['CRJ9']!;
  if (code.startsWith('AT7') || code.startsWith('AT4')) return table['AT76']!;
  if (code.startsWith('DH8')) return table['DH8D']!;
  if (code.startsWith('BCS')) return table['BCS3']!;
  if (code.startsWith('GLF')) return table['GLF6']!;
  if (code.startsWith('B73') || code.startsWith('B38') || code.startsWith('B39')) return table['B738']!;
  if (code.startsWith('A21') || code.startsWith('A321')) return table['A21N']!;
  if (code.startsWith('A20') || code.startsWith('A32N')) return table['A20N']!;
  if (code.startsWith('A31')) return table['A319']!;
  if ((altM ?? 0) > 9500) return table['B789']!;
  return table['A320']!;
}

class HubLiverySpec {
  final String code;
  final String label;
  final String typeCode;
  final Color fuselage;
  final Color stripe;
  final Color tail;
  final Color belly;
  final Color engine;
  final Color? engineCollar;
  final Color? upperFuselage;

  const HubLiverySpec({
    required this.code,
    required this.label,
    required this.typeCode,
    required this.fuselage,
    required this.stripe,
    required this.tail,
    this.belly = const Color(0xFFCBD5E1),
    Color? engine,
    this.engineCollar,
    this.upperFuselage,
  }) : engine = engine ?? fuselage;

  AircraftSpec3D get spec => resolveAircraftSpec3D(typeCode);
}

class TopAirport3D {
  final int rank;
  final String icao;
  final String iata;
  final String name;
  final String city;
  final String country;
  final double lat;
  final double lon;
  final double passengersM;
  final String runwaysLabel;
  final String landmarkTag;
  final List<Runway3D> runways;
  final List<HubLiverySpec> parkedFleet;

  const TopAirport3D({
    required this.rank,
    required this.icao,
    required this.iata,
    required this.name,
    required this.city,
    required this.country,
    required this.lat,
    required this.lon,
    required this.passengersM,
    required this.runwaysLabel,
    required this.landmarkTag,
    required this.runways,
    required this.parkedFleet,
  });
}

const List<TopAirport3D> kTopAirports3D = [
  TopAirport3D(
    rank: 1,
    icao: 'KATL',
    iata: 'ATL',
    name: 'Hartsfield-Jackson Atlanta International',
    city: 'Atlanta',
    country: 'United States',
    lat: 33.6407,
    lon: -84.4277,
    passengersM: 108.1,
    runwaysLabel: '5 parallel E-W (2 North, 3 South)',
    landmarkTag: 'DOM · T + A–E + INTL · F Spine',
    runways: [
      Runway3D(ident: '08L/26R', headingDeg: 90, lengthM: 2743, xM: 0, zM: 1950),
      Runway3D(ident: '08R/26L', headingDeg: 90, lengthM: 3048, xM: 0, zM: 1400),
      Runway3D(ident: '09L/27R', headingDeg: 90, lengthM: 3776, xM: 0, zM: -1400),
      Runway3D(ident: '09R/27L', headingDeg: 90, lengthM: 2743, xM: 0, zM: -1950),
      Runway3D(ident: '10/28', headingDeg: 90, lengthM: 2743, xM: 0, zM: -2500),
    ],
    parkedFleet: [
      HubLiverySpec(code: 'DAL', label: 'Delta A350-900', typeCode: 'A359', fuselage: Color(0xFFF8FAFC), stripe: Color(0xFF0B2D6E), tail: Color(0xFFE01933)),
      HubLiverySpec(code: 'DAL', label: 'Delta 757-200', typeCode: 'B752', fuselage: Color(0xFFF8FAFC), stripe: Color(0xFF0B2D6E), tail: Color(0xFF0B2D6E)),
      HubLiverySpec(code: 'DAL', label: 'Delta CRJ-900', typeCode: 'CRJ9', fuselage: Color(0xFFF8FAFC), stripe: Color(0xFF0B2D6E), tail: Color(0xFFE01933)),
      HubLiverySpec(code: 'SWA', label: 'Southwest 737 MAX', typeCode: 'B38M', fuselage: Color(0xFF1D4ED8), stripe: Color(0xFFFACC15), tail: Color(0xFFDC2626)),
    ],
  ),
  TopAirport3D(
    rank: 2,
    icao: 'OMDB',
    iata: 'DXB',
    name: 'Dubai International',
    city: 'Dubai',
    country: 'United Arab Emirates',
    lat: 25.2532,
    lon: 55.3657,
    passengersM: 92.3,
    runwaysLabel: '2 parallel NW-SE flanking T1/T3',
    landmarkTag: 'T1/T2/T3 + Concourses A/B/C',
    runways: [
      Runway3D(ident: '12R/30L', headingDeg: 119, lengthM: 4447, xM: 450, zM: 1300),
      Runway3D(ident: '12L/30R', headingDeg: 119, lengthM: 4000, xM: -450, zM: -1300),
    ],
    parkedFleet: [
      HubLiverySpec(code: 'UAE', label: 'Emirates A380-800', typeCode: 'A388', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFC8A951), tail: Color(0xFFD71920)),
      HubLiverySpec(code: 'UAE', label: 'Emirates A380-800', typeCode: 'A388', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFC8A951), tail: Color(0xFF007A3D)),
      HubLiverySpec(code: 'UAE', label: 'Emirates 777-300ER', typeCode: 'B77W', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFC8A951), tail: Color(0xFFD71920)),
      HubLiverySpec(code: 'FDB', label: 'flydubai 737 MAX', typeCode: 'B38M', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF0057A8), tail: Color(0xFFF26522)),
    ],
  ),
  TopAirport3D(
    rank: 3,
    icao: 'KDFW',
    iata: 'DFW',
    name: 'Dallas Fort Worth International',
    city: 'Dallas-Fort Worth',
    country: 'United States',
    lat: 32.8998,
    lon: -97.0403,
    passengersM: 87.8,
    runwaysLabel: '5 N-S flanking A–E + 2 diagonals',
    landmarkTag: '5 Horseshoe Terminals A–E',
    runways: [
      Runway3D(ident: '18R/36L', headingDeg: 179, lengthM: 4085, xM: -2100, zM: 0),
      Runway3D(ident: '18L/36R', headingDeg: 179, lengthM: 4099, xM: -1550, zM: 0),
      Runway3D(ident: '17R/35L', headingDeg: 179, lengthM: 4084, xM: 1550, zM: 0),
      Runway3D(ident: '17C/35C', headingDeg: 179, lengthM: 4085, xM: 2100, zM: 0),
      Runway3D(ident: '17L/35R', headingDeg: 179, lengthM: 2591, xM: 2650, zM: -200),
      Runway3D(ident: '13R/31L', headingDeg: 132, lengthM: 2835, xM: -2250, zM: 2450),
      Runway3D(ident: '13L/31R', headingDeg: 132, lengthM: 2835, xM: 2250, zM: -2450),
    ],
    parkedFleet: [
      HubLiverySpec(code: 'AAL', label: 'American 787-9', typeCode: 'B789', fuselage: Color(0xFFD1D5DB), stripe: Color(0xFF1D4ED8), tail: Color(0xFFDC2626)),
      HubLiverySpec(code: 'AAL', label: 'American 777-300ER', typeCode: 'B77W', fuselage: Color(0xFFD1D5DB), stripe: Color(0xFF1D4ED8), tail: Color(0xFFDC2626)),
      HubLiverySpec(code: 'QTR', label: 'Qatar A350-1000', typeCode: 'A35K', fuselage: Color(0xFFF8FAFC), stripe: Color(0xFF5C0632), tail: Color(0xFF5C0632)),
      HubLiverySpec(code: 'AAL', label: 'American A321neo', typeCode: 'A21N', fuselage: Color(0xFFD1D5DB), stripe: Color(0xFF1D4ED8), tail: Color(0xFF1D4ED8)),
    ],
  ),
  TopAirport3D(
    rank: 4,
    icao: 'KDEN',
    iata: 'DEN',
    name: 'Denver International',
    city: 'Denver',
    country: 'United States',
    lat: 39.8561,
    lon: -104.6737,
    passengersM: 82.4,
    runwaysLabel: '4 N-S flanking A/B/C + 2 E-W',
    landmarkTag: 'Jeppesen Tents + Concourses A/B/C',
    runways: [
      Runway3D(ident: '16R/34L', headingDeg: 178, lengthM: 3658, xM: -2050, zM: 200),
      Runway3D(ident: '16L/34R', headingDeg: 178, lengthM: 3658, xM: -1500, zM: 200),
      Runway3D(ident: '17L/35R', headingDeg: 179, lengthM: 3658, xM: 1500, zM: 200),
      Runway3D(ident: '17R/35L', headingDeg: 179, lengthM: 3658, xM: 2050, zM: 200),
      Runway3D(ident: '08/26', headingDeg: 90, lengthM: 3658, xM: -400, zM: 2350),
      Runway3D(ident: '07/25', headingDeg: 90, lengthM: 3658, xM: 1600, zM: -2000),
    ],
    parkedFleet: [
      HubLiverySpec(code: 'UAL', label: 'United 787-9', typeCode: 'B789', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF1D4ED8), tail: Color(0xFF0C2340)),
      HubLiverySpec(code: 'UAL', label: 'United 737 MAX 9', typeCode: 'B39M', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF1D4ED8), tail: Color(0xFF1D4ED8)),
      HubLiverySpec(code: 'SWA', label: 'Southwest 737-800', typeCode: 'B738', fuselage: Color(0xFF1D4ED8), stripe: Color(0xFFF59E0B), tail: Color(0xFFDC2626)),
      HubLiverySpec(code: 'FFT', label: 'Frontier A321neo', typeCode: 'A21N', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF047857), tail: Color(0xFF047857)),
    ],
  ),
  TopAirport3D(
    rank: 5,
    icao: 'LTFM',
    iata: 'IST',
    name: 'Istanbul Airport',
    city: 'Istanbul',
    country: 'Türkiye',
    lat: 41.2753,
    lon: 28.7519,
    passengersM: 80.1,
    runwaysLabel: '5 parallel N-S (2 West, 3 East)',
    landmarkTag: 'Tulip Tower + Piers A/B/D/F/G',
    runways: [
      Runway3D(ident: '17R/35L', headingDeg: 178, lengthM: 4100, xM: -2150, zM: 0),
      Runway3D(ident: '17L/35R', headingDeg: 178, lengthM: 4100, xM: -1650, zM: 0),
      Runway3D(ident: '16R/34L', headingDeg: 178, lengthM: 3750, xM: 1650, zM: 0),
      Runway3D(ident: '16L/34R', headingDeg: 178, lengthM: 3750, xM: 2150, zM: 0),
      Runway3D(ident: '18/36', headingDeg: 178, lengthM: 3060, xM: 2650, zM: 300),
    ],
    parkedFleet: [
      HubLiverySpec(code: 'THY', label: 'Turkish 777-300ER', typeCode: 'B77W', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFC8102E), tail: Color(0xFFC8102E)),
      HubLiverySpec(code: 'THY', label: 'Turkish A350-900', typeCode: 'A359', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFC8102E), tail: Color(0xFFC8102E)),
      HubLiverySpec(code: 'THY', label: 'Turkish 787-9', typeCode: 'B789', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFC8102E), tail: Color(0xFFC8102E)),
      HubLiverySpec(code: 'PGT', label: 'Pegasus A321neo', typeCode: 'A21N', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFF59E0B), tail: Color(0xFFF59E0B)),
    ],
  ),
  TopAirport3D(
    rank: 6,
    icao: 'EGLL',
    iata: 'LHR',
    name: 'London Heathrow',
    city: 'London',
    country: 'United Kingdom',
    lat: 51.47,
    lon: -0.4543,
    passengersM: 83.9,
    runwaysLabel: '2 parallel E-W flanking T2/T3/T5',
    landmarkTag: 'T5A–C + T2/T3 + T4 South',
    runways: [
      Runway3D(ident: '09L/27R', headingDeg: 90, lengthM: 3902, xM: 0, zM: 1250),
      Runway3D(ident: '09R/27L', headingDeg: 90, lengthM: 3660, xM: 0, zM: -1250),
    ],
    parkedFleet: [
      HubLiverySpec(code: 'BAW', label: 'BA A380-800', typeCode: 'A388', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF075AAA), tail: Color(0xFFDA291C)),
      HubLiverySpec(code: 'BAW', label: 'BA 747-400', typeCode: 'B744', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF075AAA), tail: Color(0xFFDA291C)),
      HubLiverySpec(code: 'VIR', label: 'Virgin A350-1000', typeCode: 'A35K', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFE10A0A), tail: Color(0xFFE10A0A)),
      HubLiverySpec(code: 'BAW', label: 'BA A320neo', typeCode: 'A20N', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF075AAA), tail: Color(0xFF075AAA)),
    ],
  ),
  TopAirport3D(
    rank: 7,
    icao: 'VIDP',
    iata: 'DEL',
    name: 'Indira Gandhi International',
    city: 'New Delhi',
    country: 'India',
    lat: 28.5562,
    lon: 77.1,
    passengersM: 78.3,
    runwaysLabel: '4 parallel E-W / WNW-ESE',
    landmarkTag: 'T3 Piers A/B/C + T2 + T1',
    runways: [
      Runway3D(ident: '09/27', headingDeg: 90, lengthM: 4430, xM: -400, zM: 1250),
      Runway3D(ident: '10/28', headingDeg: 98, lengthM: 3810, xM: 800, zM: 1900),
      Runway3D(ident: '11L/29R', headingDeg: 102, lengthM: 4430, xM: 200, zM: -1300),
      Runway3D(ident: '11R/29L', headingDeg: 102, lengthM: 3810, xM: 200, zM: -1800),
    ],
    parkedFleet: [
      HubLiverySpec(code: 'AIC', label: 'Air India A350-900', typeCode: 'A359', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF9E1B32), tail: Color(0xFF9E1B32)),
      HubLiverySpec(code: 'AIC', label: 'Air India 787-8', typeCode: 'B788', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF9E1B32), tail: Color(0xFF9E1B32)),
      HubLiverySpec(code: 'IGO', label: 'IndiGo A321neo', typeCode: 'A21N', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF001B94), tail: Color(0xFF001B94)),
      HubLiverySpec(code: 'IGO', label: 'IndiGo ATR 72-600', typeCode: 'AT76', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF001B94), tail: Color(0xFF001B94)),
    ],
  ),
  TopAirport3D(
    rank: 8,
    icao: 'ZGGG',
    iata: 'CAN',
    name: 'Guangzhou Baiyun International',
    city: 'Guangzhou',
    country: 'China',
    lat: 23.3924,
    lon: 113.2988,
    passengersM: 76.4,
    runwaysLabel: '3 parallel N-S flanking T1 & T2',
    landmarkTag: 'T1 South & T2 North Spine',
    runways: [
      Runway3D(ident: '01/19', headingDeg: 10, lengthM: 3800, xM: -1650, zM: 0),
      Runway3D(ident: '02L/20R', headingDeg: 10, lengthM: 3600, xM: 1650, zM: 0),
      Runway3D(ident: '02R/20L', headingDeg: 10, lengthM: 3800, xM: 2200, zM: 0),
    ],
    parkedFleet: [
      HubLiverySpec(code: 'CSN', label: 'China Southern A380', typeCode: 'A388', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF0072CE), tail: Color(0xFFDC2626)),
      HubLiverySpec(code: 'CSN', label: 'China Southern 787-9', typeCode: 'B789', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF0072CE), tail: Color(0xFF0072CE)),
      HubLiverySpec(code: 'CCA', label: 'Air China 747-8', typeCode: 'B748', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFC8102E), tail: Color(0xFFC8102E)),
      HubLiverySpec(code: 'CSN', label: 'China Southern A321neo', typeCode: 'A21N', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF0072CE), tail: Color(0xFF0072CE)),
    ],
  ),
  TopAirport3D(
    rank: 9,
    icao: 'RJTT',
    iata: 'HND',
    name: 'Tokyo Haneda',
    city: 'Tokyo',
    country: 'Japan',
    lat: 35.5494,
    lon: 139.7798,
    passengersM: 85.5,
    runwaysLabel: '2 N-S + 2 crosswind bay runways',
    landmarkTag: 'T1/T2/T3 Tokyo Bay Hub',
    runways: [
      Runway3D(ident: '16R/34L', headingDeg: 158, lengthM: 3000, xM: -1600, zM: -50),
      Runway3D(ident: '16L/34R', headingDeg: 158, lengthM: 3360, xM: 1600, zM: 150),
      Runway3D(ident: '04/22', headingDeg: 42, lengthM: 2500, xM: -750, zM: -2000),
      Runway3D(ident: '05/23', headingDeg: 50, lengthM: 2500, xM: 1800, zM: 2150),
    ],
    parkedFleet: [
      HubLiverySpec(code: 'ANA', label: 'ANA 787-9', typeCode: 'B789', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF00467F), tail: Color(0xFF00467F)),
      HubLiverySpec(code: 'JAL', label: 'JAL A350-1000', typeCode: 'A35K', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFCC0000), tail: Color(0xFFCC0000)),
      HubLiverySpec(code: 'ANA', label: 'ANA 777-300ER', typeCode: 'B77W', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF00A0DF), tail: Color(0xFF00467F)),
      HubLiverySpec(code: 'JAL', label: 'JAL 737-800', typeCode: 'B738', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFCC0000), tail: Color(0xFFCC0000)),
    ],
  ),
  TopAirport3D(
    rank: 10,
    icao: 'KLAX',
    iata: 'LAX',
    name: 'Los Angeles International',
    city: 'Los Angeles',
    country: 'United States',
    lat: 33.9416,
    lon: -118.4085,
    passengersM: 76.6,
    runwaysLabel: '4 parallel E-W (2 North, 2 South)',
    landmarkTag: 'Horseshoe T1–T8 + TBIT',
    runways: [
      Runway3D(ident: '06L/24R', headingDeg: 83, lengthM: 2721, xM: -150, zM: 1850),
      Runway3D(ident: '06R/24L', headingDeg: 83, lengthM: 3135, xM: -150, zM: 1350),
      Runway3D(ident: '07L/25R', headingDeg: 83, lengthM: 3685, xM: 150, zM: -1350),
      Runway3D(ident: '07R/25L', headingDeg: 83, lengthM: 3382, xM: 150, zM: -1850),
    ],
    parkedFleet: [
      HubLiverySpec(code: 'QFA', label: 'Qantas A380-800', typeCode: 'A388', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFFE40000), tail: Color(0xFFE40000)),
      HubLiverySpec(code: 'DAL', label: 'Delta A350-900', typeCode: 'A359', fuselage: Color(0xFFF8FAFC), stripe: Color(0xFF0B2D6E), tail: Color(0xFFE01933)),
      HubLiverySpec(code: 'UAL', label: 'United 787-9', typeCode: 'B789', fuselage: Color(0xFFFFFFFF), stripe: Color(0xFF1D4ED8), tail: Color(0xFF0C2340)),
      HubLiverySpec(code: 'AAL', label: 'American 777-300ER', typeCode: 'B77W', fuselage: Color(0xFFD1D5DB), stripe: Color(0xFF1D4ED8), tail: Color(0xFFDC2626)),
    ],
  ),
];
