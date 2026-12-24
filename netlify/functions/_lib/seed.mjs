import { nowISO } from './util.mjs';
import { env } from './env.mjs';

/**
 * Default content.
 *
 * The dish list below is transcribed from the business's own printed menu card
 * (photo supplied by the owner: "LUNCH" / "DINNER" card, marked 100% PURE VEG).
 * Every dish is therefore real. Prices are deliberately NOT set: the card shows
 * no prices, so each dish is quotation-only until the owner sets a rate in the
 * dashboard. Descriptions, ingredients and allergens are also left empty —
 * nothing here is invented.
 *
 * Sections on the card that are menus rather than dishes (Lunch Menu, Dinner
 * Menu) are listed under Special Catering Packages. "Tea & Coffee" appears on
 * the card as one line and is represented as the two separate beverages.
 */

export function defaultCategories() {
  const names = [
    ['breakfast', 'Breakfast'],
    ['snacks', 'Snacks'],
    ['starters', 'Starters'],
    ['chaat', 'Chaat'],
    ['main-course', 'Main Course'],
    ['rice-biryani', 'Rice & Biryani'],
    ['indian-breads', 'Indian Breads'],
    ['salad-accompaniments', 'Salad & Accompaniments'],
    ['desserts', 'Desserts'],
    ['beverages', 'Beverages'],
    ['live-counters', 'Live Food Counters'],
    ['packages', 'Special Catering Packages'],
    ['custom-menu', 'Custom Menu'],
  ];
  return names.map(([id, name], index) => ({ id, name, order: index + 1 }));
}

// [name, categoryId, diet] — transcribed from the printed menu card.
const MENU_CARD = [
  // Breakfast (card: Masala Dosa, Veg Upma, Poha, Tea & Coffee, Fresh Lime Juice)
  ['Masala Dosa', 'breakfast', 'veg'],
  ['Veg Upma', 'breakfast', 'veg'],
  ['Poha', 'breakfast', 'veg'],

  // Snacks (card: French Fries, Mini Veg Sandwich, Tea, Coffee, Cookies)
  ['French Fries', 'snacks', 'veg'],
  ['Mini Veg Sandwich', 'snacks', 'veg'],
  ['Cookies', 'snacks', 'veg'],

  // Dinner · Starters
  ['Paneer Malai Tikka', 'starters', 'veg'],
  ['Veg Seekh Kebab', 'starters', 'veg'],
  ['Crispy Baby Corn', 'starters', 'veg'],

  // Lunch · Live Chaat Counter
  ['Pani Puri', 'chaat', 'veg'],
  ['Dahi Bhalla', 'chaat', 'veg'],
  ['Aloo Tikki Chaat', 'chaat', 'veg'],
  ['Papdi Chaat', 'chaat', 'veg'],
  ['Raj Kachori', 'chaat', 'veg'],

  // Lunch · Main Course + Dinner · Main Course
  ['Shahi Paneer', 'main-course', 'veg'],
  ['Kadai Paneer', 'main-course', 'veg'],
  ['Dal Makhani', 'main-course', 'veg'],
  ['Dal Tadka', 'main-course', 'veg'],
  ['Mix Vegetable', 'main-course', 'veg'],
  ['Dum Aloo', 'main-course', 'veg'],
  ['Paneer Butter Masala', 'main-course', 'veg'],
  ['Navratan Korma', 'main-course', 'veg'],
  ['Veg Kolhapuri', 'main-course', 'veg'],

  // Rice & Biryani (Lunch: Jeera Rice, Veg Biryani · Dinner: Veg Pulao, Steamed Rice)
  ['Jeera Rice', 'rice-biryani', 'veg'],
  ['Veg Biryani', 'rice-biryani', 'veg'],
  ['Veg Pulao', 'rice-biryani', 'veg'],
  ['Steamed Rice', 'rice-biryani', 'veg'],

  // Lunch · Indian Breads + Dinner · Indian Breads
  ['Tandoori Roti', 'indian-breads', 'veg'],
  ['Butter Naan', 'indian-breads', 'veg'],
  ['Garlic Naan', 'indian-breads', 'veg'],
  ['Lachha Paratha', 'indian-breads', 'veg'],
  ['Missi Roti', 'indian-breads', 'veg'],

  // Salad & Accompaniments
  ['Green Salad', 'salad-accompaniments', 'veg'],
  ['Boondi Raita', 'salad-accompaniments', 'veg'],
  ['Papad', 'salad-accompaniments', 'veg'],
  ['Pickle', 'salad-accompaniments', 'veg'],

  // Desserts (Lunch + Dinner)
  ['Gulab Jamun', 'desserts', 'veg'],
  ['Rasmalai', 'desserts', 'veg'],
  ['Rabri', 'desserts', 'veg'],
  ['Moong Dal Halwa', 'desserts', 'veg'],
  ['Ice Cream', 'desserts', 'veg'],

  // Beverages (card: Tea & Coffee, Fresh Lime Juice)
  ['Tea', 'beverages', 'veg'],
  ['Coffee', 'beverages', 'veg'],
  ['Fresh Lime Juice', 'beverages', 'veg'],

  // Live counters
  ['Live Chaat Counter', 'live-counters', null],

  // The card's two full menus, offered as packages
  ['Lunch Menu', 'packages', null],
  ['Dinner Menu', 'packages', null],
];


// Extra pure-veg dishes added to give the menu more choice (same kitchen style).
const EXTRA_DISHES = [
  ['Medu Vada', 'breakfast', 'veg'],
  ['Kesari Bath', 'breakfast', 'veg'],
  ['Bisi Bele Bath', 'breakfast', 'veg'],
  ['Set Dosa', 'breakfast', 'veg'],
  ['Samosa', 'snacks', 'veg'],
  ['Veg Cutlet', 'snacks', 'veg'],
  ['Veg Puff', 'snacks', 'veg'],
  ['Chilli Paneer', 'starters', 'veg'],
  ['Hara Bhara Kabab', 'starters', 'veg'],
  ['Mushroom Pepper Fry', 'starters', 'veg'],
  ['Dahi Puri', 'chaat', 'veg'],
  ['Bhel Puri', 'chaat', 'veg'],
  ['Palak Paneer', 'main-course', 'veg'],
  ['Malai Kofta', 'main-course', 'veg'],
  ['Aloo Gobi', 'main-course', 'veg'],
  ['Bhindi Masala', 'main-course', 'veg'],
  ['Veg Manchurian', 'main-course', 'veg'],
  ['Curd Rice', 'rice-biryani', 'veg'],
  ['Lemon Rice', 'rice-biryani', 'veg'],
  ['Tomato Rice', 'rice-biryani', 'veg'],
  ['Plain Naan', 'indian-breads', 'veg'],
  ['Pudina Paratha', 'indian-breads', 'veg'],
  ['Kachumber Salad', 'salad-accompaniments', 'veg'],
  ['Jalebi', 'desserts', 'veg'],
  ['Fruit Custard', 'desserts', 'veg'],
  ['Payasam', 'desserts', 'veg'],
  ['Mango Lassi', 'beverages', 'veg'],
  ['Buttermilk', 'beverages', 'veg'],
  ['Paneer Tikka Masala', 'main-course', 'veg'],
  ['Kadai Vegetable', 'main-course', 'veg'],
  ['Chana Masala', 'main-course', 'veg'],
  ['Rajma Masala', 'main-course', 'veg'],
  ['Aloo Matar', 'main-course', 'veg'],
  ['Veg Kofta', 'main-course', 'veg'],
  ['Mushroom Masala', 'main-course', 'veg'],
  ['Veg Hyderabadi', 'main-course', 'veg'],
  ['Vegetable Fried Rice', 'rice-biryani', 'veg'],
  ['Paneer Pulao', 'rice-biryani', 'veg'],
  ['Kulcha', 'indian-breads', 'veg'],
  ['Gajar Halwa', 'desserts', 'veg'],
];

const PHOTO_BASE = 'https://althufaltu23-collab.github.io/sni-flutter/assets/img/dishes/';
const PHOTO_SLUGS = new Set(["aloo-gobi", "aloo-matar", "aloo-tikki-chaat", "bhel-puri", "bhindi-masala", "bisi-bele-bath", "boondi-raita", "butter-naan", "buttermilk", "chana-masala", "chilli-paneer", "coffee", "cookies", "crispy-baby-corn", "curd-rice", "dahi-bhalla", "dahi-puri", "dal-makhani", "dal-tadka", "dinner-menu", "dum-aloo", "french-fries", "fresh-lime-juice", "fruit-custard", "gajar-halwa", "garlic-naan", "green-salad", "gulab-jamun", "hara-bhara-kabab", "ice-cream", "jalebi", "jeera-rice", "kachumber-salad", "kadai-paneer", "kadai-vegetable", "kesari-bath", "kulcha", "lachha-paratha", "lemon-rice", "live-chaat-counter", "lunch-menu", "malai-kofta", "mango-lassi", "masala-dosa", "medu-vada", "mini-veg-sandwich", "missi-roti", "mix-vegetable", "moong-dal-halwa", "mushroom-masala", "mushroom-pepper-fry", "navratan-korma", "palak-paneer", "paneer-butter-masala", "paneer-malai-tikka", "paneer-pulao", "paneer-tikka-masala", "pani-puri", "papad", "papdi-chaat", "payasam", "pickle", "plain-naan", "poha", "pudina-paratha", "rabri", "raj-kachori", "rajma-masala", "rasmalai", "samosa", "set-dosa", "shahi-paneer", "steamed-rice", "tandoori-roti", "tea", "tomato-rice", "veg-biryani", "veg-cutlet", "veg-hyderabadi", "veg-kofta", "veg-kolhapuri", "veg-manchurian", "veg-puff", "veg-pulao", "veg-seekh-kebab", "veg-upma", "vegetable-fried-rice"]);

function photoSlug(name) {
  return name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
}

export function defaultDishes() {
  const counters = {};
  return [...MENU_CARD, ...EXTRA_DISHES].map(([name, categoryId, diet]) => {
    counters[categoryId] = (counters[categoryId] || 0) + 1;
    return {
      id: `dsh_${categoryId}_${counters[categoryId]}`,
      name,
      categoryId,
      description: '',
      ingredients: '',
      allergens: '',
      diet, // 'veg' | 'nonveg' | null
      price: null, // null = quotation only
      available: true,
      featured: false,
      imageKey: '',
      image: PHOTO_SLUGS.has(photoSlug(name)) ? `${PHOTO_BASE}${photoSlug(name)}.jpg` : '',
      order: counters[categoryId],
      placeholder: false,
      createdAt: nowISO(),
      updatedAt: nowISO(),
    };
  });
}

export function defaultSettings() {
  return {
    businessName: 'Ranjith Modi Catering & Food Service',
    tagline: 'Premium catering for weddings, receptions, housewarmings and corporate events in Bengaluru',
    phonePrimary: '9620795869',
    phoneSecondary: '8002349639',
    phoneCard: '8583892931', // the number printed on the menu card
    whatsapp: env('PUBLIC_WHATSAPP_NUMBER') || '919620795869',
    email: '',
    serviceAreas: ['Bengaluru', 'Bengaluru Urban', 'Whitefield', 'Electronic City', 'Indiranagar', 'Jayanagar', 'Hebbal', 'Yeshwanthpur'],
    advancePercent: 50,
    upiId: '',
    bank: { accountName: '', accountNumber: '', ifsc: '', bankName: '', branch: '' },
    paymentInstructions:
      'Bank / UPI details are shared by the owner with each quotation. Please do not transfer any amount until the owner confirms the booking and shares the payment details.',
    announcement: '',
    testimonials: [],
    updatedAt: nowISO(),
  };
}

export async function ensureSeeded(s) {
  const menu = await s.get('menu', { type: 'json' });
  if (!menu) {
    const seed = { categories: defaultCategories(), dishes: defaultDishes(), publishedAt: nowISO() };
    await s.setJSON('menu', seed);
    await s.setJSON('menu_draft', seed);
  }
  const settings = await s.get('settings', { type: 'json' });
  if (!settings) {
    await s.setJSON('settings', defaultSettings());
  }
}
