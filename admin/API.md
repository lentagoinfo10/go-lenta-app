# GO LENTA API

JSON in both directions. All times in ISO 8601 UTC. Report days use Asia/Almaty.
Local admin and app servers use loopback ports 8790 and 8791 respectively.
The hosted panel serves both on https://go-lenta-admin.vercel.app with
separate route and cookie checks. Mobile routes start with /api/app/.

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

* GET /api/session → {"authenticated":true} or false. Staff sessions also carry worker=true.
* POST /api/login {"password":"...","name":"..."} → {"ok":true}. Omit name for the administrator.
* POST /api/logout {} → {"ok":true}
* POST /api/password {"currentPassword":"...","newPassword":"..."} → {"ok":true} retain current session
* GET /api/config → complete content object including hidden entries
* PUT /api/config → takes complete object with current revision, returns complete updated object with incremented revision
* GET /api/images → {"images":["assets/img/...","/uploads/..."]} containing available images
* POST /api/images → raw binary PNG/JPEG/WebP, Content-Type image/* as appropriate, max 4 MiB online, returns {"image":"/uploads/..."}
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

## Application settings and orders

The public config can include a `studio` object. Its fields, roles, order stages,
and price calculation are defined in [public/schema.js](public/schema.js). The
mobile client receives published values only. Do not put secrets in the config.
Products use their stable IDs. Custom designs use `design-flat` or `design-scarf`.

On the private port, GET /api/studio returns the profile, role-specific data
and the draft version. PUT /api/studio takes `{version, data, publish}`, where
data is the full configuration including its revision. Publishing requires
administrator access. POST /api/restore takes `{id, revision, version}` and
restores a snapshot into the draft. Conflicting edits return 409.

* POST /api/worker adds a worker with name, role and password. Passing
  `{name, remove:true}` revokes access.
* POST /api/fonts accepts binary TTF or OTF up to 4 MiB.
* GET /api/orders lists CRM orders with fields filtered by role. POST adds a
  manual order. PATCH requires an id and version with the editable fields
  for that role. GET /api/preview?id=... returns the preview separately.

On the mobile port, POST /api/app/activity updates the last installation state
and POST /api/app/journey records form stages and banner clicks. Keep customer
details out of these endpoints. With CRM enabled the client separately requests
consent before POST /api/app/orders. This request includes the customer's
contact and design details. The server recalculates the total from the published
revision, item, quantity, promo code, selections and delivery price. The client
reuses the same order id to retry after a lost response.

See [README.md](README.md) for configuration and deployment.
