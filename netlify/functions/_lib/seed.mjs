import { nowISO } from './util.mjs';

/**
 * Default content.
 *
 * IMPORTANT: every dish below is a PLACEHOLDER that the owner replaces from
 * the dashboard. Prices, ingredients and allergen information are deliberately
 * left empty - the business must supply its own. Nothing here is invented
 * business data.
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
    ['desserts', 'Desserts'],
    ['beverages', 'Beverages'],
    ['live-counters', 'Live Food Counters'],
    ['packages', 'Special Catering Packages'],
    ['custom-menu', 'Custom Menu'],
  ];
  return names.map(([id, name], index) => ({ id, name, order: index + 1, placeholder: true }));
}

const RAW_DISHES = [
  ['Idli', 'breakfast', 'veg'],
  ['Medu Vada', 'breakfast', 'veg'],
  ['Pongal', 'breakfast', 'veg'],
  ['Masala Dosa', 'breakfast', 'veg'],
  ['Poori Saagu', 'breakfast', 'veg'],
  ['Vegetable Cutlet', 'snacks', 'veg'],
  ['Samosa', 'snacks', 'veg'],
  ['Chicken Puff', 'snacks', 'nonveg'],
  ['Paneer Tikka', 'starters', 'veg'],
  ['Gobi Manchurian', 'starters', 'veg'],
  ['Chicken Kebab', 'starters', 'nonveg'],
  ['Pani Puri', 'chaat', 'veg'],
  ['Bhel Puri', 'chaat', 'veg'],
  ['Sev Puri', 'chaat', 'veg'],
  ['Paneer Butter Masala', 'main-course', 'veg'],
  ['Dal Tadka', 'main-course', 'veg'],
  ['Vegetable Kurma', 'main-course', 'veg'],
  ['Chicken Curry', 'main-course', 'nonveg'],
  ['Mutton Curry', 'main-course', 'nonveg'],
  ['Fish Fry', 'main-course', 'nonveg'],
  ['Vegetable Biryani', 'rice-biryani', 'veg'],
  ['Hyderabadi Chicken Biryani', 'rice-biryani', 'nonveg'],
  ['Jeera Rice', 'rice-biryani', 'veg'],
  ['Curd Rice', 'rice-biryani', 'veg'],
  ['Chapati', 'indian-breads', 'veg'],
  ['Butter Naan', 'indian-breads', 'veg'],
  ['Tandoori Roti', 'indian-breads', 'veg'],
  ['Gulab Jamun', 'desserts', 'veg'],
  ['Rasmalai', 'desserts', 'veg'],
  ['Gajar Halwa', 'desserts', 'veg'],
  ['Filter Coffee', 'beverages', 'veg'],
  ['Masala Tea', 'beverages', 'veg'],
  ['Fresh Lime Soda', 'beverages', 'veg'],
  ['Buttermilk', 'beverages', 'veg'],
  ['Live Dosa Counter', 'live-counters', null],
  ['Live Chaat Counter', 'live-counters', null],
  ['Live Pasta Counter', 'live-counters', null],
  ['Wedding Catering Package', 'packages', null],
  ['Corporate Lunch Package', 'packages', null],
  ['Housewarming Catering Package', 'packages', null],
  ['Custom Menu Consultation', 'custom-menu', null],
];

export function defaultDishes() {
  const counters = {};
  return RAW_DISHES.map(([name, categoryId, diet]) => {
    counters[categoryId] = (counters[categoryId] || 0) + 1;
    return {
      id: `dsh_${categoryId}_${counters[categoryId]}`,
      name,
      categoryId,
      description: '',
      ingredients: '',
      allergens: '',
      diet, // 'veg' | 'nonveg' | null (not applicable / to be set by owner)
      price: null, // null = quotation only
      available: true,
      featured: false,
      imageKey: '',
      order: counters[categoryId],
      placeholder: true,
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
