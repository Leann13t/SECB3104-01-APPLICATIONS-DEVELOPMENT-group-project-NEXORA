enum CreatureRarity {
  common,
  rare,
  legendary;

  String get label {
    switch (this) {
      case CreatureRarity.common:
        return 'Common';
      case CreatureRarity.rare:
        return 'Rare';
      case CreatureRarity.legendary:
        return 'Legendary';
    }
  }

  String get badgeText {
    switch (this) {
      case CreatureRarity.common:
        return 'Common';
      case CreatureRarity.rare:
        return 'Rare';
      case CreatureRarity.legendary:
        return 'Legendary';
    }
  }
}

class CulturalCreature {
  String get huntArea => switch (id) {
    'c_johor' => 'Johor',
    'c_hornbill' => 'Sarawak',
    'c_taiyaki' || 'c_maneki' => 'Tokyo',
    'c_batik' => 'Kuala Lumpur',
    'c_batu' => 'Selangor',
    'c_klcc' => 'Kuala Lumpur',
    'c_langkawi' => 'Langkawi',
    'c_kinabalu' => 'Sabah',
    'c_nasi_lemak' => 'Selangor',
    'c_orangutan' => 'Sabah',
    'c_cendol' => 'Penang',
    'c_rafflesia' => 'Sabah',
    'c_laksa' => 'Sarawak',
    'c_turtle' => 'Pahang',
    'c_wau' => 'Kelantan',
    _ => country,
  };

  final String id;
  final String name;
  final String title;
  final String country;
  final String culturalOrigin;
  final String eligibleLocation;
  final double latitude;
  final double longitude;
  final CreatureRarity rarity;
  final String imageUrl; // Empty image link: ready for insert image!
  final String imageAsset; // Empty asset path: ready for insert image!
  final bool isCollected;
  final DateTime? collectedAt;
  final String lore;

  const CulturalCreature({
    required this.id,
    required this.name,
    required this.title,
    required this.country,
    required this.culturalOrigin,
    required this.eligibleLocation,
    required this.latitude,
    required this.longitude,
    required this.rarity,
    this.imageUrl = '', // Empty image link
    this.imageAsset = '', // Empty asset path
    this.isCollected = false,
    this.collectedAt,
    required this.lore,
  });

  bool get hasCustomImage =>
      imageUrl.trim().isNotEmpty || imageAsset.trim().isNotEmpty;

  CulturalCreature copyWith({
    String? id,
    String? name,
    String? title,
    String? country,
    String? culturalOrigin,
    String? eligibleLocation,
    double? latitude,
    double? longitude,
    CreatureRarity? rarity,
    String? imageUrl,
    String? imageAsset,
    bool? isCollected,
    DateTime? collectedAt,
    String? lore,
  }) {
    return CulturalCreature(
      id: id ?? this.id,
      name: name ?? this.name,
      title: title ?? this.title,
      country: country ?? this.country,
      culturalOrigin: culturalOrigin ?? this.culturalOrigin,
      eligibleLocation: eligibleLocation ?? this.eligibleLocation,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      rarity: rarity ?? this.rarity,
      imageUrl: imageUrl ?? this.imageUrl,
      imageAsset: imageAsset ?? this.imageAsset,
      isCollected: isCollected ?? this.isCollected,
      collectedAt: collectedAt ?? this.collectedAt,
      lore: lore ?? this.lore,
    );
  }

  factory CulturalCreature.fromMap(Map<String, dynamic> map) {
    CreatureRarity rarity = CreatureRarity.common;
    final rStr = (map['rarity'] as String?)?.toLowerCase() ?? '';
    if (rStr == 'rare') {
      rarity = CreatureRarity.rare;
    } else if (rStr == 'legendary') {
      rarity = CreatureRarity.legendary;
    }

    return CulturalCreature(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? 'Cultural Creature',
      title: map['title']?.toString() ?? 'Wandering Spirit',
      country: map['country']?.toString() ?? 'Global',
      culturalOrigin: map['cultural_origin']?.toString() ?? '',
      eligibleLocation: map['eligible_location']?.toString() ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      rarity: rarity,
      imageUrl: map['image_url']?.toString() ?? '',
      imageAsset: map['image_asset']?.toString() ?? '',
      isCollected: map['is_collected'] == true,
      collectedAt: map['collected_at'] != null
          ? DateTime.tryParse(map['collected_at'].toString())
          : null,
      lore: map['lore']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'title': title,
      'country': country,
      'cultural_origin': culturalOrigin,
      'eligible_location': eligibleLocation,
      'latitude': latitude,
      'longitude': longitude,
      'rarity': rarity.name,
      'image_url': imageUrl,
      'image_asset': imageAsset,
      'is_collected': isCollected,
      'collected_at': collectedAt?.toIso8601String(),
      'lore': lore,
    };
  }

  static List<CulturalCreature> get placeholderCreatures =>
      curatedGlobalCreatures;

  // Keep site IDs and coordinates in sync with collect_hunt_creature.
  static List<CulturalCreature> get curatedGlobalCreatures => [
    const CulturalCreature(
      id: 'c_taiyaki',
      name: 'Taiyaki Spirit',
      title: 'Sweet Sea Spirit',
      country: 'Japan',
      culturalOrigin: 'Edo Tokyo Street Confections',
      eligibleLocation: 'Tsukiji Market, Tokyo',
      latitude: 35.6655,
      longitude: 139.7708,
      rarity: CreatureRarity.rare,
      imageUrl: '', // Empty image link
      imageAsset: 'assets/creatures/taiyaki.png',
      isCollected: false,
      lore: 'Inspired by traditional fish-shaped waffle cakes filled with sweet red bean paste. Legend says holding one brings prosperity and warm river breezes.',
    ),
    const CulturalCreature(
      id: 'c_maneki',
      name: 'Lucky Maneki Cat',
      title: 'Fortune Guardian',
      country: 'Japan',
      culturalOrigin: 'Gotokuji Edo Folk Heritage',
      eligibleLocation: 'Gotokuji Temple, Tokyo',
      latitude: 35.6480,
      longitude: 139.6486,
      rarity: CreatureRarity.legendary,
      imageUrl: '', // Empty image link
      imageAsset: 'assets/creatures/maneki.png',
      isCollected: false,
      lore: 'A beloved beckoning feline carrying a Sakura fan and golden bell, celebrated since the 17th century for guiding travelers and blessing homes with good fortune.',
    ),
    const CulturalCreature(
      id: 'c_burger',
      name: 'Cowboy Slider',
      title: 'Desert Trail Guide',
      country: 'USA',
      culturalOrigin: 'Route 66 American Diner Tradition',
      eligibleLocation: 'Route 66 Historic Mile, Arizona',
      latitude: 35.1983,
      longitude: -111.6513,
      rarity: CreatureRarity.rare,
      imageUrl: '', // Empty image link
      imageAsset: 'assets/creatures/cowboy_slider.png',
      isCollected: false,
      lore: 'Wearing a miniature Stetson hat amidst desert sagebrush, this cheery wanderer honors classic roadside drive-ins and open road explorer heritage.',
    ),
    const CulturalCreature(
      id: 'c_bao',
      name: 'Bao Bao Dumpling',
      title: 'Steamer Joy',
      country: 'China',
      culturalOrigin: 'Jiangnan Dim Sum & Bamboo Steamers',
      eligibleLocation: 'Yuyuan Old Street, Shanghai',
      latitude: 31.2272,
      longitude: 121.4922,
      rarity: CreatureRarity.common,
      imageUrl: '', // Empty image link
      imageAsset: 'assets/creatures/bao_bao.png',
      isCollected: false,
      lore: 'Peeking out from aromatic woven bamboo steamers, Bao Bao embodies familial warmth and festival reunion feasts celebrated under glowing red lanterns.',
    ),
    const CulturalCreature(
      id: 'c_elephant',
      name: 'Royal Chang',
      title: 'Sacred Tusker',
      country: 'Thailand',
      culturalOrigin: 'Siam Royal Temple Ceremonies',
      eligibleLocation: 'Wat Arun River Temple, Bangkok',
      latitude: 13.7437,
      longitude: 100.4888,
      rarity: CreatureRarity.rare,
      imageUrl: '', // Empty image link
      imageAsset: 'assets/creatures/royal_chang.png',
      isCollected: false,
      lore: 'Adorned in ornate gold filigree and fresh lotus blossoms, Chang symbolizes wisdom, royal peace, and spiritual guardian blessings along the Chao Phraya River.',
    ),
    const CulturalCreature(
      id: 'c_owl',
      name: 'Athena Owl',
      title: 'Wisdom Totem',
      country: 'Greece',
      culturalOrigin: 'Ancient Hellenic Philosophy & Coins',
      eligibleLocation: 'Acropolis Parthenon, Athens',
      latitude: 37.9715,
      longitude: 23.7267,
      rarity: CreatureRarity.common,
      imageUrl: '', // Empty image link
      imageAsset: 'assets/creatures/athena_owl.png',
      isCollected: false,
      lore: 'Crowned with olive laurels above ancient marble columns, this solemn little owl accompanied philosophers through classical dialogues on democracy and truth.',
    ),
    const CulturalCreature(
      id: 'c_nandi',
      name: 'Nandi Sentinel',
      title: 'Temple Protector',
      country: 'India',
      culturalOrigin: 'Dravidian Sacred Temple Sculpture',
      eligibleLocation: 'Meenakshi Amman Gopuram, Madurai',
      latitude: 9.9195,
      longitude: 78.1193,
      rarity: CreatureRarity.rare,
      imageUrl: '', // Empty image link
      imageAsset: 'assets/creatures/nandi_sentinel.png',
      isCollected: false,
      lore: 'Carved from timeless granite and garlanded in marigolds, this noble bull guardian protects sacred shrines and blesses travelers with steadfast devotion.',
    ),
    const CulturalCreature(
      id: 'c_moose',
      name: 'Timber Moose',
      title: 'Boreal Wanderer',
      country: 'Canada',
      culturalOrigin: 'First Nations & Northern Forest Heritage',
      eligibleLocation: 'Banff Bow Valley Heritage Woods, Alberta',
      latitude: 51.1784,
      longitude: -115.5708,
      rarity: CreatureRarity.common,
      imageUrl: '', // Empty image link
      imageAsset: 'assets/creatures/timber_moose.png',
      isCollected: false,
      lore: 'Roaming deep pine needles and snowmelt streams, the gentle Timber Moose embodies northern resilience and quiet harmony with primeval wilderness.',
    ),
    const CulturalCreature(
      id: 'c_hornbill',
      name: 'Sarawak Hornbill',
      title: 'Sky Messenger',
      country: 'Malaysia',
      culturalOrigin: 'Borneo Orang Ulu & Dayak Ancestry',
      eligibleLocation: 'Rajang Waterfront, Sibu, Sarawak',
      latitude: 2.2889,
      longitude: 111.8289,
      rarity: CreatureRarity.legendary,
      imageUrl: '', // Empty image link
      imageAsset: 'assets/icons/hunt/malaysia/hornbill.png',
      isCollected: false,
      lore: 'Known as the Rhinoceros Hornbill, this sacred bird bridges earthly river life with the heavens, depicted in ancestral Kenyah and Iban woodcarvings.',
    ),
    const CulturalCreature(
      id: 'c_croissant',
      name: 'Croissant Petit',
      title: 'Golden Flake',
      country: 'France',
      culturalOrigin: 'Parisian Boulangerie Craft',
      eligibleLocation: 'Montmartre Hillside Bakeries, Paris',
      latitude: 48.8867,
      longitude: 2.3431,
      rarity: CreatureRarity.common,
      imageUrl: '', // Empty image link
      imageAsset: 'assets/creatures/croissant_petit.png',
      isCollected: false,
      lore: 'Laminated with French churned butter and baked to a golden crescent curve, this joyful spirit celebrates café morning culture and cobblestone strolls.',
    ),
    const CulturalCreature(
      id: 'c_johor',
      name: 'Malayan Tiger',
      title: 'Johor Guardian',
      country: 'Malaysia',
      culturalOrigin: 'Johor Bahru heritage',
      eligibleLocation: 'Sultan Ibrahim Building, Johor Bahru',
      latitude: 1.4586,
      longitude: 103.7618,
      rarity: CreatureRarity.rare,
      imageAsset: 'assets/icons/hunt/malaysia/malayan_tiger.png',
      lore:
          'From Bukit Timbalan, this striped guardian watches over the '
          'streets of Johor Bahru. Look for the tower of the Sultan Ibrahim Building.',
    ),
    const CulturalCreature(
      id: 'c_batik',
      name: 'Malaysian Batik',
      title: 'Wax & Colour',
      country: 'Malaysia',
      culturalOrigin: 'Kuala Lumpur, Malaysia',
      eligibleLocation: 'National Textile Museum, Kuala Lumpur',
      latitude: 3.1465453,
      longitude: 101.6939406,
      rarity: CreatureRarity.rare,
      imageAsset: 'assets/icons/hunt/malaysia/batik.png',
      lore: 'Wax keeps dye off selected areas of cloth. Look for the flowers and leaves woven into this little bundle of colour.',
    ),
    const CulturalCreature(
      id: 'c_batu',
      name: 'Batu Caves',
      title: 'Rainbow Steps',
      country: 'Malaysia',
      culturalOrigin: 'Selangor, Malaysia',
      eligibleLocation: 'Lord Murugan statue, Batu Caves',
      latitude: 3.2374772,
      longitude: 101.6839815,
      rarity: CreatureRarity.legendary,
      imageAsset: 'assets/icons/hunt/malaysia/batu caves selangor.png',
      lore: 'Look up from the foot of the colourful steps at this Hindu pilgrimage site. Respect worshippers and observe local temple etiquette.',
    ),
    const CulturalCreature(
      id: 'c_klcc',
      name: 'Petronas Towers',
      title: 'Twin Lights',
      country: 'Malaysia',
      culturalOrigin: 'Kuala Lumpur, Malaysia',
      eligibleLocation: 'Petronas Twin Towers, KLCC',
      latitude: 3.1579679,
      longitude: 101.7112048,
      rarity: CreatureRarity.legendary,
      imageAsset: 'assets/icons/hunt/malaysia/klcc.png',
      lore: 'Two silver towers share a skybridge over Kuala Lumpur. Look for the repeating geometric patterns in their design.',
    ),
    const CulturalCreature(
      id: 'c_langkawi',
      name: 'Langkawi Eagle',
      title: 'Island Wings',
      country: 'Malaysia',
      culturalOrigin: 'Langkawi, Malaysia',
      eligibleLocation: 'Eagle Square, Kuah, Langkawi',
      latitude: 6.3083461,
      longitude: 99.851958,
      rarity: CreatureRarity.rare,
      imageAsset: 'assets/icons/hunt/malaysia/langkawi.png',
      lore: 'The eagle at Dataran Lang spreads its wings above the waterfront, welcoming visitors arriving by ferry.',
    ),
    const CulturalCreature(
      id: 'c_kinabalu',
      name: 'Mount Kinabalu',
      title: 'Cloud Keeper',
      country: 'Malaysia',
      culturalOrigin: 'Sabah, Malaysia',
      eligibleLocation: 'Kinabalu Park ticket office, Kundasang',
      latitude: 6.0058311,
      longitude: 116.5423988,
      rarity: CreatureRarity.legendary,
      imageAsset: 'assets/icons/hunt/malaysia/mount kinaballu.png',
      lore: 'Clouds gather over the granite peaks of Mount Kinabalu. Meet this mountain friend at the park entrance without climbing the summit.',
    ),
    const CulturalCreature(
      id: 'c_nasi_lemak',
      name: 'Nasi Lemak',
      title: 'Coconut Rice',
      country: 'Malaysia',
      culturalOrigin: 'Selangor, Malaysia',
      eligibleLocation: 'Village Park Restaurant, Petaling Jaya',
      latitude: 3.1377593,
      longitude: 101.6233892,
      rarity: CreatureRarity.common,
      imageAsset: 'assets/icons/hunt/malaysia/nasi_lemak.png',
      lore: 'Fragrant coconut rice meets sambal, peanuts and crisp anchovies. Look for the green banana leaf around this breakfast favourite.',
    ),
    const CulturalCreature(
      id: 'c_orangutan',
      name: 'Bornean Orangutan',
      title: 'Forest Friend',
      country: 'Malaysia',
      culturalOrigin: 'Sabah, Malaysia',
      eligibleLocation: 'Sepilok Orangutan Rehabilitation Centre, Sandakan',
      latitude: 5.8649716,
      longitude: 117.9487815,
      rarity: CreatureRarity.rare,
      imageAsset: 'assets/icons/hunt/malaysia/orangutan.png',
      lore: 'This forest friend represents the orangutans of Borneo. Stay on visitor paths and give wildlife plenty of space.',
    ),
    const CulturalCreature(
      id: 'c_cendol',
      name: 'Penang Cendol',
      title: 'Pandan Swirls',
      country: 'Malaysia',
      culturalOrigin: 'Penang, Malaysia',
      eligibleLocation: 'Penang Road Famous Teochew Chendul, George Town',
      latitude: 5.41714,
      longitude: 100.3306743,
      rarity: CreatureRarity.common,
      imageAsset: 'assets/icons/hunt/malaysia/penang.png',
      lore: 'Green pandan jelly, coconut milk and palm sugar syrup come together over shaved ice in this George Town favourite.',
    ),
    const CulturalCreature(
      id: 'c_rafflesia',
      name: 'Rafflesia',
      title: 'Forest Bloom',
      country: 'Malaysia',
      culturalOrigin: 'Sabah, Malaysia',
      eligibleLocation: 'Rafflesia Information Centre, Tambunan',
      latitude: 5.7772919,
      longitude: 116.3435498,
      rarity: CreatureRarity.legendary,
      imageAsset: 'assets/icons/hunt/malaysia/rafflesia.png',
      lore: 'Look for the speckled petals of this extraordinary forest flower. The collectible is here even when no flowers are in bloom.',
    ),
    const CulturalCreature(
      id: 'c_laksa',
      name: 'Sarawak Laksa',
      title: 'Spiced Broth',
      country: 'Malaysia',
      culturalOrigin: 'Sarawak, Malaysia',
      eligibleLocation: 'Choon Hui Cafe, Jalan Ban Hock, Kuching',
      latitude: 1.5530017,
      longitude: 110.3545349,
      rarity: CreatureRarity.common,
      imageAsset: 'assets/icons/hunt/malaysia/sarawak_laksa.png',
      lore: 'Rice vermicelli, prawns and strips of omelette rest in a fragrant bowl of Sarawak laksa.',
    ),
    const CulturalCreature(
      id: 'c_turtle',
      name: 'Sea Turtle',
      title: 'Coastal Explorer',
      country: 'Malaysia',
      culturalOrigin: 'Pahang, Malaysia',
      eligibleLocation: 'Cherating Turtle Sanctuary, Pahang',
      latitude: 4.1496257,
      longitude: 103.4088509,
      rarity: CreatureRarity.rare,
      imageAsset: 'assets/icons/hunt/malaysia/sea turtle.png',
      lore: 'Meet this little swimmer at the sanctuary. Keep away from nesting areas and follow the visitor signs.',
    ),
    const CulturalCreature(
      id: 'c_wau',
      name: 'Wau Bulan',
      title: 'Moon Kite',
      country: 'Malaysia',
      culturalOrigin: 'Kelantan, Malaysia',
      eligibleLocation: 'Wau Kite Museum, Geting, Tumpat',
      latitude: 6.2156727,
      longitude: 102.1266054,
      rarity: CreatureRarity.rare,
      imageAsset: 'assets/icons/hunt/malaysia/wau_bulan.png',
      lore: 'The curved tail of this traditional Kelantan kite resembles a crescent moon. Look for the intricate floral patterns on its wings.',
    ),
  ];
}
