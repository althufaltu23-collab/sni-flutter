#!/usr/bin/env python3
"""Fetch a real, freely licensed photo for each dish from Wikipedia/Wikimedia.

Each dish is matched to a Wikipedia article; the article's lead image is
downloaded, resized and saved to /scratch/work/photos/<slug>.jpg.
Attribution (article title + file page) is written to photos/credits.json.

Run: python3 tools/fetch_dish_photos.py
"""
import json, os, re, time, urllib.request, urllib.parse

OUT = "/scratch/work/photos"
UA = "RMCWebsiteBuilder/1.0 (catering site build; contact 917028675737@phone.sarvam.ai)"

MAP = {
    "Masala Dosa": "Dosa (food)", "Veg Upma": "Upma", "Poha": "Poha",
    "French Fries": "French fries", "Mini Veg Sandwich": "Sandwich", "Cookies": "Cookie",
    "Paneer Malai Tikka": "Paneer tikka", "Veg Seekh Kebab": "Seekh kebab", "Crispy Baby Corn": "Baby corn",
    "Pani Puri": "Panipuri", "Dahi Bhalla": "Dahi vada", "Aloo Tikki Chaat": "Aloo tikki",
    "Papdi Chaat": "Papri chaat", "Raj Kachori": "Kachori",
    "Shahi Paneer": "Shahi paneer", "Kadai Paneer": "Kadai paneer", "Dal Makhani": "Dal makhani",
    "Dal Tadka": "Dal", "Mix Vegetable": "Sabzi", "Dum Aloo": "Dum aloo",
    "Paneer Butter Masala": "Paneer butter masala", "Navratan Korma": "Navratan korma",
    "Veg Kolhapuri": "Kolhapuri", "Jeera Rice": "Jeera rice", "Veg Biryani": "Biryani",
    "Veg Pulao": "Pilaf", "Steamed Rice": "White rice",
    "Tandoori Roti": "Roti", "Butter Naan": "Naan", "Garlic Naan": "Naan",
    "Lachha Paratha": "Paratha", "Missi Roti": "Missi roti",
    "Green Salad": "Salad", "Boondi Raita": "Raita", "Papad": "Papadum", "Pickle": "Indian pickle",
    "Gulab Jamun": "Gulab jamun", "Rasmalai": "Ras malai", "Rabri": "Rabri",
    "Moong Dal Halwa": "Halva", "Ice Cream": "Ice cream",
    "Tea": "Masala chai", "Coffee": "Coffee", "Fresh Lime Juice": "Nimbu pani",
    "Medu Vada": "Medu vada", "Kesari Bath": "Kesari bat", "Bisi Bele Bath": "Bisi bele bath",
    "Set Dosa": "Dosa (food)", "Samosa": "Samosa", "Veg Cutlet": "Cutlet", "Veg Puff": "Veg puff",
    "Chilli Paneer": "Chilli paneer", "Hara Bhara Kabab": "Hara bhara kabab",
    "Mushroom Pepper Fry": "Mushroom pepper fry", "Dahi Puri": "Dahi puri", "Bhel Puri": "Bhelpuri",
    "Palak Paneer": "Palak paneer", "Malai Kofta": "Malai kofta", "Aloo Gobi": "Aloo gobi",
    "Bhindi Masala": "Bhindi masala", "Veg Manchurian": "Manchurian (food)", "Curd Rice": "Curd rice",
    "Lemon Rice": "Lemon rice", "Tomato Rice": "Tomato rice", "Plain Naan": "Naan",
    "Pudina Paratha": "Paratha", "Kachumber Salad": "Kachumber", "Jalebi": "Jalebi",
    "Fruit Custard": "Custard", "Payasam": "Payasam", "Mango Lassi": "Lassi", "Buttermilk": "Chaas",
}


def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=25) as r:
        return r.read()


def summary(title):
    url = "https://en.wikipedia.org/api/rest_v1/page/summary/" + urllib.parse.quote(title.replace(" ", "_"))
    try:
        return json.loads(get(url))
    except Exception:
        return None


credits = {}
for name, title in MAP.items():
    dest = os.path.join(OUT, slug(name) + ".jpg")
    if os.path.exists(dest) and os.path.getsize(dest) > 5000:
        continue
    data = summary(title)
    if not data:
        print("no summary", name, title); continue
    thumb = (data.get("thumbnail") or {}).get("source")
    if not thumb:
        print("no image", name, title); continue
    try:
        raw = get(thumb)
        open(dest, "wb").write(raw)
        credits[slug(name)] = {"dish": name, "article": data.get("title"), "page": data.get("content_urls", {}).get("desktop", {}).get("page"), "image": thumb}
        print("ok", name, len(raw))
    except Exception as e:
        print("fail", name, e)
    time.sleep(0.2)

json.dump(credits, open(os.path.join(OUT, "credits.json"), "w"), indent=1)
print("done", len(os.listdir(OUT)))
