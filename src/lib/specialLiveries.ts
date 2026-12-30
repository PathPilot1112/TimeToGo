export interface KnownLiveryIcaoInfo {
  registration: string;
  livery: string;
}

/**
 * Verified global special, retro, alliance, character & milestone aircraft liveries
 * indexed by uppercase registration (both hyphenated & stripped matching supported).
 */
export const SPECIAL_LIVERY_REGS: Record<string, string> = {
  // Cathay Pacific
  'B-KQU': 'Cathay Pacific – Spirit of Hong Kong (80th Anniv.)',
  'B-KPO': 'Cathay Pacific – 80th Anniversary Special',
  'B-LRJ': 'Cathay Pacific – 80th Anniv. Retro (Lettuce Leaf)',
  'B-KQI': 'Cathay Pacific – oneworld Alliance',
  'B-KQL': 'Cathay Pacific – oneworld Alliance',
  'B-KQQ': 'Cathay Pacific – oneworld Alliance',
  'B-KPB': 'Cathay Pacific – Spirit of Hong Kong',
  'B-KPF': "Cathay Pacific – Asia's World City",
  'B-LJA': 'Cathay Cargo – Hong Kong Trader',

  // Air India & Vistara
  'VT-ATV': 'Vistara / Air India – Tata RetroJet Heritage',
  'VT-JRA': 'Air India – Flagship A350 New Vista Livery',
  'VT-JRB': 'Air India – A350 New Vista Livery',
  'VT-JRC': 'Air India – A350 New Vista Livery',
  'VT-ALJ': 'Air India – Star Alliance',
  'VT-ANU': 'Air India – Star Alliance Dreamliner',
  'VT-ESF': 'Air India – Star Alliance',

  // Emirates
  'A6-EOD': 'Emirates – NBA / NBA Cup Special Livery',
  'A6-EOE': 'Emirates – Arsenal FC Special Livery',
  'A6-EEO': 'Emirates – Dubai Expo 2020 Special',
  'A6-EOT': 'Emirates – Destination Dubai Special',
  'A6-EEU': 'Emirates – Destination Dubai / Expo Special',
  'A6-EEW': 'Emirates – Dubai Expo / Be Part of the Magic',
  'A6-EUG': 'Emirates – Real Madrid Special',
  'A6-EOI': 'Emirates – Real Madrid / Sports Special',
  'A6-EVB': 'Emirates – Year of Tolerance Special',
  'A6-EVS': 'Emirates – Final A380 Built',
  'A6-EPU': 'Emirates – Expo 2020 Sustainability (777)',
  'A6-EGZ': 'Emirates – Year of Zayed Special (777)',
  'A6-EEI': 'Emirates – A380 Special Livery',

  // Etihad Airways
  'A6-BLV': 'Etihad – Formula 1 Abu Dhabi GP',
  'A6-BND': 'Etihad – Manchester City Special',
  'A6-BMI': 'Etihad – McLaren F1 Papaya Livery',
  'A6-BMH': 'Etihad – Greenliner Sustainability',
  'A6-BMA': 'Etihad – Warner Bros. World Abu Dhabi',

  // Qatar Airways
  'A7-BEG': 'Qatar Airways – Formula 1 Special Livery',
  'A7-BED': 'Qatar Airways – UEFA Champions League',
  'A7-BEK': 'Qatar Airways – Paris Saint-Germain (PSG)',
  'A7-BAC': 'Qatar Airways – 25th Anniv. Retro Livery',
  'A7-BAA': 'Qatar Airways – oneworld Alliance',
  'A7-ANA': 'Qatar Airways – oneworld Alliance',
  'A7-ANE': 'Qatar Airways – oneworld Alliance',

  // Saudia
  'HZ-AK36': 'Saudia – 80 Years Retro Livery',
  'HZ-AK28': 'Saudia – 75th Anniv. 1970s Retro Livery',
  'HZ-AK43': 'Saudia – Formula E Racing Livery',
  'HZ-ARF': 'Saudia – Welcome to Arabia Special',
  'HZ-ARB': 'Saudia – Saudi National Day Livery',
  'HZ-AR29': 'Saudia – Esports World Cup Livery',
  'HZ-ARE': 'Saudia – Golden Founders Tail Livery',
  'HZ-AQE': 'Saudia – National Day A330',

  // Turkish Airlines
  'TC-JNB': 'Turkish Airlines – Türkiye Special Seal',
  'TC-JNC': 'Turkish Airlines – Retro Stamp Heritage',
  'TC-JOG': 'Turkish Airlines – Star Alliance',
  'TC-JMM': 'Turkish Airlines – Star Alliance',
  'TC-JFH': 'Turkish Airlines – Star Alliance',
  'TC-JFI': 'Turkish Airlines – Star Alliance',
  'TC-JHC': 'Turkish Airlines – Star Alliance',
  'TC-LNC': 'Turkish Airlines – Special Livery',
  'TC-JRO': 'Turkish Airlines – EuroLeague Basketball',

  // Singapore Airlines
  '9V-SWI': 'Singapore Airlines – Star Alliance',
  '9V-SWJ': 'Singapore Airlines – Star Alliance',
  '9V-SWM': 'Singapore Airlines – Star Alliance',
  '9V-SCB': 'Singapore Airlines – Star Alliance Dreamliner',
  '9V-SYL': 'Singapore Airlines – Star Alliance',
  '9V-STU': 'Singapore Airlines – Star Alliance',

  // Malaysia Airlines, Thai Airways & AirAsia X
  '9M-MXA': 'Malaysia Airlines – 40th Anniv. Retro',
  'HS-TKF': 'Thai Airways – Royal Barge Suphannahong',
  'HS-TGK': 'Thai Airways – Royal Barge Retro',
  '9M-XXD': 'AirAsia X – UFC Special Livery',

  // Lufthansa
  'D-ABYT': 'Lufthansa – 1970s Retro Livery',
  'D-AISZ': 'Lufthansa – 1970s Retro A321',
  'D-ABPU': 'Lufthansa – 100th Anniv. Centennial (Berlin)',
  'D-AIMH': 'Lufthansa – 100th Anniv. Centennial A380',
  'D-ABYN': 'Lufthansa – 100th Anniv. Centennial 747-8',
  'D-AIXL': 'Lufthansa – 100th Anniv. Centennial A350',
  'D-AIFA': 'Lufthansa – 100th Anniv. Centennial (Deutschland)',
  'D-AIND': 'Lufthansa – 100th Anniv. Centennial A320neo',
  'D-AING': 'Lufthansa – 100th Anniv. Centennial A320neo',
  'D-AIKO': 'Lufthansa – Star Alliance',
  'D-AIQT': 'Lufthansa – Star Alliance',
  'D-AIRW': 'Lufthansa – Star Alliance',
  'D-AIGC': 'Lufthansa – Star Alliance',
  'D-AIGN': 'Lufthansa – Star Alliance',
  'D-AIGV': 'Lufthansa – Star Alliance',
  'D-AIGW': 'Lufthansa – Star Alliance',
  'D-ABTH': 'Lufthansa – Star Alliance',

  // British Airways, KLM, Air France, SWISS, Finnair, Brussels, Icelandair
  'G-EUPJ': 'British Airways – BEA Retro Heritage',
  'G-BNLY': 'British Airways – Landor Retro',
  'G-BYGC': 'British Airways – BOAC Retro',
  'G-CIVB': 'British Airways – Negus Retro',
  'G-XLEF': 'British Airways – oneworld Alliance',
  'PH-BVA': 'KLM – Orange Pride Special',
  'PH-BXA': 'KLM – Retro Flying Dutchman',
  'F-GZNE': 'Air France – SkyTeam Alliance',
  'HB-JNA': 'SWISS – People’s Plane (Faces of SWISS)',
  'HB-JNB': 'SWISS – Wanderlust Special',
  'HB-IJM': 'SWISS – Star Alliance',
  'OH-LWB': 'Finnair – oneworld Alliance',
  'OH-LWL': 'Finnair – Marimekko Special',
  'OO-SNB': 'Brussels Airlines – Tintin (Rackham)',
  'OO-SNF': 'Brussels Airlines – Tomorrowland (Amare)',
  'TF-FIU': 'Icelandair – Hekla Aurora',
  'TF-FIR': 'Icelandair – Vatnajökull Glacier',

  // ANA & JAL
  'JA381A': 'ANA – Flying Honu (Lani)',
  'JA382A': 'ANA – Flying Honu (Kai)',
  'JA383A': 'ANA – Flying Honu (Ka La)',
  'JA894A': 'ANA – Pikachu Jet NH',
  'JA784A': 'ANA – Eevee Jet NH',
  'JA819A': 'ANA – Pokémon Jet Red',
  'JA823A': 'ANA – Pokémon Jet Green',
  'JA8959': 'ANA – Pokémon / Pikachu Jet',
  'JA873A': 'ANA – Star Wars R2-D2',
  'JA789A': 'ANA – Star Wars BB-8',
  'JA743A': 'ANA – Star Wars C-3PO',
  'JA604A': 'ANA – Star Wars Jet',
  'JA871A': 'ANA – Future Promise Green Livery',
  'JA823J': 'JAL – Expo 2025 Myaku-Myaku Jet',
  'JA601J': 'JAL – Disney 100th Anniversary',
  'JA05XJ': 'JAL – Shurijo Castle Support',
  'JA04XJ': 'JAL – Arashi Thank You Jet',
  'JA15XJ': 'JAL – oneworld Alliance A350',
  'JA704J': 'JAL – oneworld Alliance',

  // EVA Air, China Airlines, Korean Air
  'B-16740': 'EVA Air – Hello Kitty Lolly Jet',
  'B-16722': 'EVA Air – Hello Kitty Besties / Shining Star',
  'B-16217': 'EVA Air – Hello Kitty Pinky Jet',
  'B-16333': 'EVA Air – Sanrio Joyful Dream',
  'B-16332': 'EVA Air – Sanrio Celebration Flight',
  'B-16331': 'EVA Air – Sanrio Badtz-Maru Travel',
  'B-18918': 'China Airlines – Airbus Carbon Fiber Livery',
  'B-18007': 'China Airlines – Boeing House Colors',
  'HL7614': 'Korean Air – 50th Anniv. A380',

  // Qantas & Air New Zealand
  'VH-ZND': 'Qantas – Yam Dreaming Indigenous Art',
  'VH-ZNJ': 'Qantas – Centenary 100 Years',
  'ZK-OKP': 'Air New Zealand – The Hobbit / Silver Fern',

  // North America (Delta, United, American, Alaska, JetBlue, Southwest)
  'N411DX': 'Delta – Team USA LA28',
  'N412DX': 'Delta – Centennial / Team USA',
  'N845MH': 'Delta – BCRF Pink Ribbon Plane',
  'N75436': 'United – Continental Retro Blue Skyway',
  'N921NN': 'American – Astrojet Polished Retro',
  'N915NN': 'American – TWA Heritage Retro',
  'N791AN': 'American – oneworld Alliance',
  'N796AN': 'American – oneworld Alliance',
  'N559AS': 'Alaska – Xàat Kwáani (Salmon People)',
  'N607JB': 'JetBlue – Beantown Blue Special',
  'N714CB': 'Southwest – Desert Gold Retro',
};

/**
 * Known Mode-S ICAO24 hex codes for flagship special liveries,
 * enabling instant identification even if registry metadata omits or lags registration.
 */
export const SPECIAL_LIVERY_ICAOS: Record<string, KnownLiveryIcaoInfo> = {
  '780a89': { registration: 'B-KQU', livery: 'Cathay Pacific – Spirit of Hong Kong (80th Anniv.)' },
  '7801db': { registration: 'B-KQI', livery: 'Cathay Pacific – oneworld Alliance' },
  '7801dc': { registration: 'B-KQL', livery: 'Cathay Pacific – oneworld Alliance' },
  '780a85': { registration: 'B-KQQ', livery: 'Cathay Pacific – oneworld Alliance' },
  '896315': { registration: 'A6-EEU', livery: 'Emirates – Destination Dubai / Expo Special' },
  '8963e4': { registration: 'A6-EOD', livery: 'Emirates – NBA / NBA Cup Special Livery' },
  '8963e5': { registration: 'A6-EOE', livery: 'Emirates – Arsenal FC Special Livery' },
  '89643a': { registration: 'A6-EOT', livery: 'Emirates – Destination Dubai Special' },
  '800cf2': { registration: 'VT-ATV', livery: 'Vistara / Air India – Tata RetroJet Heritage' },
};

// Build hyphen/space-stripped lookup mirror so "BKQU" matches "B-KQU" identically
const NORMALIZED_REG_MAP: Record<string, string> = {};
for (const [reg, label] of Object.entries(SPECIAL_LIVERY_REGS)) {
  NORMALIZED_REG_MAP[reg.toUpperCase()] = label;
  NORMALIZED_REG_MAP[reg.toUpperCase().replace(/[^A-Z0-9]/g, '')] = label;
}

export function detectSpecialLivery(params: {
  icao24?: string | null;
  photoLink?: string | null;
  owner?: string | null;
  model?: string | null;
  registration?: string | null;
}): string | null {
  const cleanReg = params.registration?.trim().toUpperCase();
  if (cleanReg) {
    if (NORMALIZED_REG_MAP[cleanReg]) return NORMALIZED_REG_MAP[cleanReg];
    const stripped = cleanReg.replace(/[^A-Z0-9]/g, '');
    if (stripped && NORMALIZED_REG_MAP[stripped]) return NORMALIZED_REG_MAP[stripped];
  }

  const cleanIcao = params.icao24?.trim().toLowerCase();
  if (cleanIcao && SPECIAL_LIVERY_ICAOS[cleanIcao]) {
    return SPECIAL_LIVERY_ICAOS[cleanIcao].livery;
  }

  const haystack = `${params.photoLink ?? ''} ${params.owner ?? ''} ${params.model ?? ''} ${params.registration ?? ''}`.toLowerCase();
  const rules: Array<[RegExp, string]> = [
    [/star[- ]?alliance/, 'Star Alliance Livery'],
    [/oneworld|one[- ]world/, 'oneworld Livery'],
    [/skyteam|sky[- ]team/, 'SkyTeam Livery'],
    [/spirit[- ]of[- ]hong[- ]kong|lettuce[- ]leaf/, 'Cathay Special Livery'],
    [/retro|heritage|throwback|boac|landor|negus|bea-retro|continental-retro|astrojet/, 'Retro Heritage Livery'],
    [/anniversary|centenary|centennial|years-of|birthday|jubilee|100th|80th|75th|50th/, 'Anniversary Livery'],
    [/olympic|paralympic|fifa|world[- ]cup|rugby|euro[- ]?20|team-usa|real-madrid|liverpool|manchester-city|arsenal|ac-milan|nba/, 'Sports Special Livery'],
    [/pride|rainbow|orange-pride|diversity|pink-ribbon|bcrf/, 'Pride / Cultural Livery'],
    [/disney|pokemon|pikachu|eevee|star[- ]?wars|r2-d2|bb-8|c-3po|frozen|mickey|snoopy|tintin|hello-kitty|sanrio|honu|salmon/, 'Character Special Livery'],
    [/expo[- ]?20\d\d|dubai-expo|destination-dubai/, 'World Expo Livery'],
    [/formula[- ]?1|formula[- ]?e|f1|ferrari|abu-dhabi-gp|grand-prix|mclaren/, 'Motorsport Livery'],
    [/aurora|glacier|eco-skies|sustainable|biofuel|greenliner|future-promise|carbon-fiber/, 'Nature / Eco Livery'],
    [/cargo|freighter|dhl|fedex|ups|cargolux|atlas/, 'Cargo Freighter'],
    [/royal[- ]?flight|government|air[- ]force|navy|army|military|nato|vip/, 'Gov / Military'],
    [/special[- ]?livery|special-colou?rs|painted|sticker|decal|commemorative|house-colou?rs/, 'Special Livery'],
  ];
  for (const [pattern, label] of rules) {
    if (pattern.test(haystack)) return label;
  }
  return null;
}
