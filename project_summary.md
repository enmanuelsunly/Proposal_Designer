# Sunly Proposal Generator — Full Project Summary
**Project:** Sunly Energy — Proprietary Solar Proposal Designer  
**Developer:** Enmanuel Mateo (Site Inspector / Salesforce Dev)  
**Duration:** Multi-session, April 2026  
**Stack:** Vanilla HTML/CSS/JS · Python (image processing) · Node.js (API bridge)

---

## Goal

Replace Scanifly's $4/API-call proposal system with a fully proprietary, browser-based proposal generator that:
- Non-technical users (territory owners, sales reps) can use with zero coding
- Auto-fills customer/system data from a Scanifly JSON export
- Matches Sunly's exact brand design (navy, yellow, wave footer)
- Exports clean PDFs
- Evolves into a Canva-like editor for full design control
- Eventually integrates with Salesforce

---

## Phase Roadmap

| Phase | Status | Description |
|-------|--------|-------------|
| Phase 1 | ✅ Done | JSON upload + manual image upload, auto-fill form |
| Phase 2 (PDF Template) | ❌ Removed | PDF text replacement — abandoned due to browser canvas taint restrictions blocking PDF export |
| Phase 3 | ✅ Done | Block editor (click-to-edit, properties panel) |
| Phase 4 | 🔲 Pending | Scanifly webhook + Salesforce LWC integration |

---

## Final Deliverables

### 1. `sunly_studio.html` — Unified Proposal Studio (PRIMARY FILE)
The main deliverable. A single HTML file combining the proposal generator + full Canva-like editor.

**Features:**
- Template selector on open (choose territory + template: Sunly 2025, Minimal Light, Blank)
- All 12 Sunly proposal pages pre-built as editable elements
- Full design editor: text, shapes, images, backgrounds, SVG
- Click-to-select with resize handles (8-point) + rotation handle
- Layer panel, alignment tools, bring-to-front/send-to-back
- Keyboard shortcuts: Ctrl+Z undo, Ctrl+D duplicate, Delete, arrow nudge
- 50-step undo/redo history
- Upload Scanifly JSON → variables inject across all pages instantly
- Upload aerial/design image → populates Your System page
- Territory selector updates `{{territory}}` live
- Export: all pages PDF, selected pages PDF, PNG 1×/2×/3×, all pages ZIP
- Save/Load project as JSON

### 2. `sunly_proposal_v6.html` — Earlier proposal generator
Phase 1 builder with sidebar form, JSON upload, aerial image upload, and Phase 3 block editor. Superseded by `sunly_studio.html` but functional.

### 3. `PEI_Proposal_Placeholders.pdf` — PDF template with injected placeholders
The original Sunly PDF (17 pages) with `[customer_name]`, `[system_size_kw]`, `[net_cost]` etc. overlaid at exact coordinates using Python/reportlab, plus a new Page 8B (aerial image placeholder).

### 4. `sunly-api/server.js` — Node.js API bridge
Express server that proxies Scanifly API calls (avoids CORS), for future Phase 4.

---

## All Assets Processed

| File | Description |
|------|-------------|
| `sunly_logo_t.png` | Sunly logo, black background removed (ImageMagick fuzz removal) |
| `sunly_icon_t.png` | Sun icon, background removed, resized 80×80 |
| `network2.png` | Network of Excellence / efficiencyPEI logo |
| `chamber2.png` | Greater Charlottetown Chamber of Commerce logo |
| `baeumler2.png` | Baeumler Approved logo |
| `p6_map2.png` | PEI install map (clean version) |
| `p6_location.png`, `p6_grid.png`, `p6_co2.png`, `p6_people.png` | Environmental impact icons |
| `p7_solar_house.png`, `p7_warranty.png`, `p7_engineer.png`, `p7_monitoring.png` | Turnkey solution icons |
| `annual_chart.png`, `daily_excess.png`, `daily_partial.png`, `daily_night.png`, `flow_4step.png` | Net metering diagrams |

All 18 images embedded as base64 in `sunly_studio.html` — no external dependencies.

---

## Proposal Pages Built (12 total)

1. **Cover** — Territory name, customer name/address, system size, annual production, offset %, Bryan Baeumler quote
2. **Our Story** — Company history, stat badges (3,900+, 4.8 stars, 46MW), partner logos
3. **Rising Cost of Power** — Electricity rate table (yellow header, rows 1–30), inflation/usage section, chart
4. **Solar System Work / Net Metering** — Flow diagram, daily/annual net metering visuals
5. **Reasons To Go Solar** — Yellow border box with inflation table, 5 reasons, Baeumler quote
6. **More Reasons** — PEI install map, positive effects icons
7. **Full Turnkey Solution** — 5-step process table, warranty items
8. **Your System** — Stats box (kW, kWh, offset, savings), aerial image placeholder
9. **Your Investment** — Pricing table, equipment list, incentives box
10. **Promotions** — GHG loan 6 months offer, Double Referral Bonus with form fields
11. **Next Steps** — Cash vs Greener Homes Loan payment schedules side by side
12. **Assumptions** — Disclaimer, warranty, equipment, projected energy cost

---

## Variables System

All `{{variable}}` placeholders auto-fill from the Scanifly JSON export:

| Variable | Scanifly JSON Key |
|----------|-------------------|
| `{{customer_name}}` | Customer Name |
| `{{customer_address}}` | Customer Address |
| `{{system_size_kw}}` | Actual System Size (kW) |
| `{{yearly_production_kwh}}` | Estimated Yearly Production (kWh) |
| `{{offset_percent}}` | Target Offset (%) |
| `{{net_cost}}` | Net System Cost |
| `{{gross_cost}}` | Gross System Cost |
| `{{incentives}}` | Total Incentives |
| `{{monthly_payment}}` | Monthly Loan Payment |
| `{{savings_25yr}}` | 25 Year Savings |
| `{{roi_percent}}` | ROI Percent (%) |
| `{{territory}}` | set by territory selector |
| `{{today_date}}` | auto-generated |
| `{{advisor_name}}` | manual input |

**Aerial image** is NOT in the JSON — must be uploaded separately (one click export from Scanifly).

---

## Troubleshooting Log

### T1 — PDF Export White Pages (multiple attempts)
**Root cause:** PDF.js marks its rendering canvas as "tainted" (browser security). `toDataURL()` and `toBlob()` silently return blank data on tainted canvases.  
**Fix attempts:** pdf-lib (failed — can't parse pypdf-generated PDFs), jsPDF (failed — same taint issue), html2pdf (failed — images not loaded in time), `.slice(0)` buffer copy (failed — buffer already detached by then), base64 storage (correct approach but canvas still tainted).  
**Final fix:** Two-canvas pipeline — PDF.js renders to its own canvas (tainted), then `createImageBitmap()` copies the visual data to a fresh clean canvas (untainted), which can be read by `toDataURL()`. **Phase 2 was still abandoned** due to cumulative complexity.

### T2 — ArrayBuffer Detached Error
**Root cause:** PDF.js uses transferable objects — passing an `ArrayBuffer` to the worker transfers ownership, detaching the original. Subsequent calls fail.  
**Fix:** Store PDF as base64 string on upload. Reconstruct fresh `Uint8Array` via `atob()` on every `getDocument()` call. Base64 strings are never transferred/detached.

### T3 — `p2RenderedCanvases already declared`
**Root cause:** Variable declared twice with `let` — once at the top-level state block and again inside the download function from an earlier version.  
**Fix:** Removed the duplicate declaration.

### T4 — `switchMode is not defined`
**Root cause:** The duplicate `let` declaration crashed the entire script block before any function definitions were reached — so `switchMode` was never defined.  
**Fix:** Removing the duplicate declaration resolved both errors simultaneously.

### T5 — Phase 2 white space too large
**Root cause:** `#p2-panel` div was placed **outside** `#app-body` in the HTML, so it rendered below the app instead of inside it.  
**Fix:** Moved `#p2-panel` inside `#app-body`, added `flex:1` on mode switch.

### T6 — PDF placeholder replacement (reportlab)
**Root cause:** `canvas.Canvas` object doesn't have `moveTo` method — that's on `Path` objects.  
**Fix:** Used `c.beginPath()` → `c.curveTo()` → `c.drawPath()` pattern for wave shapes.

---

## UI Design

**Theme:** Warm Editorial / Premium Print  
**Fonts:** DM Serif Display (headings, italic) + DM Sans (body, UI)  
**Colors:** Cream `#faf8f4` · Stone `#f0ece4` · Navy `#1B2A3B` · Yellow `#F9C017` · Warm White `#fffcf8`  
**Proposal pages:** White pages, DM Serif Display headings, navy/yellow, wave footer  
**Studio UI:** Light cream sidebar, warm-white properties panel, stone canvas background

---

## API / Backend

### Scanifly API Notes
- Base URL: `https://api.portal.scanifly.com/api/v1`
- Auth: `?access_token=YOUR_TOKEN` (get from Settings → Access Tokens)
- Image URLs expire in 24 hours — not suitable for storage
- Aerial image NOT included in JSON export — API or manual screenshot required
- Webhooks available (Zapier integration) — recommended for Phase 4 to avoid per-call cost

### Node.js Bridge (`sunly-api/server.js`)
```
GET /projects              → list all projects
GET /projects/:id          → single project (customer info)
GET /projects/:id/designs  → list designs
GET /projects/:id/designs/:designId        → design data
GET /projects/:id/designs/:designId/layout → layout export
```
Setup: `npm install`, create `.env` with `SCANIFLY_TOKEN=your_token`, `npm start`

---

## Phase 4 Plan (Salesforce)

1. Deploy Node.js server to Railway/Render (~$5/month)
2. Set up Scanifly webhook (Zapier: Project Created → POST to server)
3. Server stores data in Supabase (free tier) — eliminates $4/call cost
4. Build Salesforce LWC that calls your server with Opportunity ID
5. LWC renders proposal preview inside Experience Cloud
6. Sales rep clicks "Generate PDF" → downloads finished proposal

---

## Files Reference

| File | Location | Purpose |
|------|----------|---------|
| `sunly_studio.html` | outputs | **PRIMARY** — unified studio, use this |
| `sunly_proposal_v6.html` | outputs | Previous version — superseded |
| `PEI_Proposal_Placeholders.pdf` | outputs | PDF template with overlaid placeholders |
| `sunly-api/server.js` | outputs | Node.js Scanifly API bridge |
| `sunly-api/package.json` | outputs | npm config |
| `sunly-api/README.md` | outputs | Setup instructions |

---

## Cost Analysis

| Option | Monthly Cost | Notes |
|--------|-------------|-------|
| PandaDoc API | ~$800+/month (200 proposals × $4) | Negotiable with volume |
| Proprietary (current) | $0 | JSON export is free |
| Phase 4 with webhooks | ~$5/month | Server hosting only, no per-call |
| Phase 4 with API calls | ~$5/month + API cost | Only if webhook isn't available |

**Recommendation:** Phase 1 (current) = $0 operational cost. Phase 4 with webhooks = ~$5/month forever regardless of proposal volume.
