import { nowISO } from './util.mjs';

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

export function defaultDishes() {
  const counters = {};
  return MENU_CARD.map(([name, categoryId, diet]) => {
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
    whatsapp: process.env.PUBLIC_WHATSAPP_NUMBER || '919620795869',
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
