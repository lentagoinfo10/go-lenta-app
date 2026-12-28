# GO LENTA API

JSON in both directions. All times in ISO 8601 UTC. Report days use Asia/Almaty.
Admin and app servers listen on loopback at ports 8790 and 8791 respectively.

## Content

The seed file and GET /api/app/config share this shape. The mobile client receives
only visible entries. Stable IDs use ASCII letters, digits, hyphens and underscores.
All fields listed below are required unless noted. Empty arrays are valid.

```json
{
  "revision": 1,
  "products": [
    {
      "id":"fab-style","category":3,"title":"Комплект STYLE","titleKk":"STYLE жиынтығы",
      "price":3790,"oldPrice":7390,"image":"assets/img/fabric-style.webp",
      "visible":true,"includes":["Лента"],"includesKk":["Лента"],
      "gifts":[],"giftsKk":[],"note":"","noteKk":""
    }
  ],
  "promos":[
    {
      "id":"home-1","placement":"home","title":"Скидки","titleKk":"Жеңілдіктер",
      "subtitle":"До 51%","subtitleKk":"51% дейін","badge":"-51%","badgeKk":"-51%",
      "image":"assets/img/hero-golenta-2.webp","visible":true
    }
  ],
  "settings":{
    "whatsapp":"77020041465","address":"Адрес","addressKk":"Мекенжай",
    "hours":"Ежедневно","hoursKk":"Күн сайын","flatPrice":990,"scarfPrice":990
  }
}
```

Categories 0 = 9–11, 1 = 4th grade, 2 = satin, 3 = fabric, 4 = other accessory,
5 = bells, 6 = bows incl butterfly, 7 = epaulettes. All current products and
accessories are included. oldPrice equals price for no discount. Amounts are
positive integer KZT. Images are either assets/img/file.webp (served on both
servers at /assets/img/file.webp) or /uploads/hash.ext. Promo image can be empty.
Promo placement is home or promo. Home excludes the unchanging first cover,
which the app always prepends. Display order follows array order.

## App events

POST /api/app/events on 8791 only. Returns {"ok":true}. Maximum 100 events per request.
Deduplicate event IDs. No personal details, free text, device IDs or phone numbers.

```json
{"installId":"32hexchars","events":[
  {"id":"32hexchars","type":"open","at":"2026-12-28T09:00:00.000Z","lang":"kk","version":"1.1.3+11","itemId":"","quantity":0,"amount":0}
]}
```

Both IDs are random 32 lowercase hex characters. Types: open (cold launch),
designer (enter designer), view (product/accessory), whatsapp (order chat opened).
lang is kk or ru. itemId is product ID or design-flat / design-scarf for custom
designs. itemId, quantity and amount default to empty string / zero. For whatsapp
use total amount and total quantity. These are inquiries, not paid orders.

## Admin port 8790

The frontend lives in public/ (index.html at /). Serve Manrope at /assets/fonts/Manrope.ttf
from Flutter assets and Lucide at /vendor/lucide.min.js from admin/node_modules/lucide/dist/umd/lucide.min.js.
Use same origin JSON, session cookies, no CORS. Errors have {"error":"message"}.
Return HTTP 401 for unauthorized, 409 for revision conflict.

* GET /api/session → {"authenticated":true} or false
* POST /api/login {"password":"..."} → {"ok":true}
* POST /api/logout {} → {"ok":true}
* POST /api/password {"currentPassword":"...","newPassword":"..."} → {"ok":true} retain current session
* GET /api/config → complete content object including hidden entries
* PUT /api/config → takes complete object with current revision, returns complete updated object with incremented revision
* GET /api/images → {"images":["assets/img/...","/uploads/..."]} containing available images
* POST /api/images → raw binary PNG/JPEG/WebP, Content-Type image/* as appropriate, max 5MB, returns {"image":"/uploads/..."}
* GET /api/stats?days=7 (or 14 or 30) → object described below
* PATCH /api/inquiries/:id {"status":"new|processing|done|cancelled"} → {"ok":true}

```json
{
  "totalUsers":0,"newUsers":0,"activeUsers":0,"opens":0,"views":0,"designers":0,"whatsapp":0,
  "daily":[{"date":"2026-12-28","newUsers":0,"activeUsers":0,"opens":0,"views":0,"designers":0,"whatsapp":0}],
  "users":[{"id":"first12hex","firstSeen":"ISO","lastSeen":"ISO","opens":1,"lang":"kk","version":"1.1.3+11"}],
  "popular":[{"itemId":"fab-style","views":4,"whatsapp":1}],
  "inquiries":[{"id":"eventId","at":"ISO","itemId":"fab-style","quantity":1,"amount":3790,"status":"new"}],
  "recent":[{"type":"open","at":"ISO","itemId":"","userId":"first12hex"}]
}
```

daily is ascending, zero-filled including today. totalUsers, users, inquiries are
all time. Other metrics use the selected period. users and inquiries newest first.
recent contains the latest 20 events. Identifiers in admin responses are shortened
to 12 characters except inquiry ids. Stats arrays must be present even when empty.
