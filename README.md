# Sunly Proposal Studio

A fully interactive, browser-based solar proposal designer for **Sunly Energy**. Built as a single HTML file with vanilla JS — no build step, no npm, no frameworks. Deployable standalone or embedded inside **Salesforce** via Lightning Web Component.

![Sunly](https://img.shields.io/badge/Sunly-Energy-F9C017?style=flat-square)
![License](https://img.shields.io/badge/license-proprietary-1B2A3B?style=flat-square)
![Vanilla JS](https://img.shields.io/badge/stack-Vanilla%20JS-333?style=flat-square)
![Salesforce](https://img.shields.io/badge/Salesforce-LWC-00A1E0?style=flat-square)

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Architecture](#architecture)
- [File Structure](#file-structure)
- [Standalone Usage](#standalone-usage)
- [Salesforce Integration](#salesforce-integration)
  - [Architecture Decision](#architecture-decision)
  - [PostMessage Bridge](#postmessage-bridge)
  - [Deployment Guide](#deployment-guide)
  - [Troubleshooting](#troubleshooting)
- [Templates](#templates)
- [Technical Details](#technical-details)
- [Bug Fixes & Changelog](#bug-fixes--changelog)

---

## Overview

Sunly Proposal Studio is a design tool that allows sales reps to create professional, branded solar proposals. Reps import customer data (from Scanifly JSON or Salesforce fields), customize the proposal visually on a canvas editor, and export as high-quality PDF.

**Key constraints:**
- Single HTML file (~1.47 MB) with all 18 brand assets embedded as base64
- Zero external dependencies at runtime (CDN libs loaded dynamically)
- Works offline once loaded
- No build step — open the HTML file and go

---

## Features

### Canvas Editor
- Full zoom/pan viewport with CSS transforms
- Click-to-place text/images, drag-to-draw shapes
- Multi-select with marquee selection
- Snap-to-grid alignment
- Undo/redo history stack
- Keyboard shortcuts (V=select, H=hand, Delete, Ctrl+Z/Y/D/S)

### Templates
| Template | Pages | Description |
|----------|-------|-------------|
| **Sunly 2025** (default) | 12 | Full branded proposal with navy/yellow theme, wave decorators, signature blocks |
| **Minimal Light** | 8 | Clean, modern minimalist design with white backgrounds, subtle borders, golden accents |
| **Blank** | 1 | Empty canvas for custom designs |

### Interactive Pages
- **Rising Cost of Power** (Page 3) — territory-specific rate tables with number input to adjust projected inflation rate. Rate table and chart update in real-time. Controls are automatically hidden on PDF export.

### Territory System
Six Canadian territories with locked historical rates and projected defaults:
- Prince Edward Island (17.23¢, 2.1% projected)
- New Brunswick (13.88¢, 2.5%)
- Nova Scotia (16.62¢, 2.3%)
- Ontario (13.00¢, 2.8%)
- Alberta (17.50¢, 3.0%)
- British Columbia (11.50¢, 1.9%)

### Export
- **PDF** — All pages or selected pages, 3× render scale, PNG format (lossless)
- **PNG** — Current page at 1×, 2×, or 3× resolution
- **ZIP** — All pages as individual PNGs
- **Project JSON** — Save/load full editor state

### Design Tools
- Text elements with inline editing, font selection, variable insertion
- Rectangle, circle, and line shapes with color/border controls
- Image upload with drag-and-drop
- Layer ordering (bring to front/send to back)
- Element properties panel (position, size, rotation, opacity)

### Variable System
Template variables (`{{customer_name}}`, `{{system_size_kw}}`, etc.) are replaced with actual data from JSON import or Salesforce fields.

---

## Architecture

```
┌─────────────────────────────────────────────────────┐
│                 sunly_studio.html                    │
│                                                     │
│  ┌─ CSS ──────────────────────────────────────────┐ │
│  │ ~350 lines: topbar, sidebars, canvas, overlays │ │
│  └────────────────────────────────────────────────┘ │
│                                                     │
│  ┌─ HTML ─────────────────────────────────────────┐ │
│  │ Template overlay, topbar, left sidebar (pages  │ │
│  │ + add panel), canvas area, right sidebar       │ │
│  │ (properties), float toolbar, context menu      │ │
│  └────────────────────────────────────────────────┘ │
│                                                     │
│  ┌─ JavaScript ──────────────────────────────────┐  │
│  │ Global state: S = {}                          │  │
│  │ Base64 images: I = { sunly_logo, ... } (×18)  │  │
│  │                                                │  │
│  │ Core systems:                                  │  │
│  │ • renderAllPages() → DOM rendering             │  │
│  │ • renderEl() → element rendering               │  │
│  │ • renderThumbs() → sidebar thumbnails          │  │
│  │ • setupCanvasEvents() → mouse/touch handlers   │  │
│  │ • fitScreen() → viewport fitting               │  │
│  │                                                │  │
│  │ Templates:                                     │  │
│  │ • buildSunlyTemplate() → 12 pages              │  │
│  │ • buildMinimalTemplate() → 8 pages             │  │
│  │                                                │  │
│  │ Export:                                        │  │
│  │ • renderPageToCanvas() → html2canvas (3×)      │  │
│  │ • exportAllPDF() → jsPDF + PNG format          │  │
│  │ • exportCurrentPNG() → direct canvas export    │  │
│  │                                                │  │
│  │ Salesforce bridge:                             │  │
│  │ • postMessage listener (SFDC_LOAD_DATA, etc.)  │  │
│  │ • Auto-disabled when not in iframe             │  │
│  └────────────────────────────────────────────────┘  │
│                                                     │
│  CDN Dependencies:                                  │
│  • jsPDF 2.5.1                                      │
│  • html2canvas 1.4.1                                │
│  • JSZip 3.10.1                                     │
│  • Google Fonts (DM Serif Display + DM Sans)        │
└─────────────────────────────────────────────────────┘
```

---

## File Structure

```
sunly-proposal-studio/
├── README.md                          ← This file
├── .gitignore
├── sunly_studio.html                  ← The main application (standalone)
├── sunly_proposal_v6.html             ← Previous version (reference)
├── PEI Residential Proposal.pdf       ← Sample output
├── project_summary.md                 ← Project notes
│
└── salesforce/                        ← Salesforce deployment package
    ├── sfdx-project.json
    ├── DEPLOYMENT_GUIDE.md
    └── force-app/main/default/
        ├── staticresources/
        │   ├── SunlyProposalStudio.resource          ← Copy of sunly_studio.html
        │   └── SunlyProposalStudio.resource-meta.xml
        ├── lwc/proposalStudio/
        │   ├── proposalStudio.html                   ← LWC template (iframe + history)
        │   ├── proposalStudio.js                     ← LWC controller (data bridge)
        │   ├── proposalStudio.css                    ← LWC styles
        │   └── proposalStudio.js-meta.xml            ← Component config
        ├── classes/
        │   ├── ProposalStudioController.cls           ← Apex: file CRUD, status updates
        │   ├── ProposalStudioController.cls-meta.xml
        │   ├── ProposalStudioControllerTest.cls       ← Apex tests (9 tests, 75%+ coverage)
        │   └── ProposalStudioControllerTest.cls-meta.xml
        ├── triggers/
        │   ├── ScaniflyJsonTrigger.trigger             ← Auto-parse Scanifly JSON uploads
        │   └── ScaniflyJsonTrigger.trigger-meta.xml
        ├── objects/Opportunity/fields/
        │   ├── Scanifly_Project_ID__c.field-meta.xml   (Text 100)
        │   ├── System_Size_kW__c.field-meta.xml        (Number 8,2)
        │   ├── Yearly_Production_kWh__c.field-meta.xml (Number 10,0)
        │   ├── Offset_Percent__c.field-meta.xml        (Percent 5,1)
        │   ├── Gross_Cost__c.field-meta.xml            (Currency 10,2)
        │   ├── Net_Cost__c.field-meta.xml              (Currency 10,2)
        │   ├── Total_Incentives__c.field-meta.xml      (Currency 10,2)
        │   ├── Monthly_Payment__c.field-meta.xml       (Currency 8,2)
        │   ├── Savings_25yr__c.field-meta.xml          (Currency 10,2)
        │   ├── ROI_Percent__c.field-meta.xml           (Percent 5,1)
        │   ├── Aerial_Image_URL__c.field-meta.xml      (URL 255)
        │   ├── Proposal_Generated_Date__c.field-meta.xml (DateTime)
        │   └── Proposal_Status__c.field-meta.xml       (Picklist: Draft/Sent/Approved/Expired)
        └── permissionsets/
            └── Sunly_Proposal_Studio.permissionset-meta.xml
```

---

## Standalone Usage

### Quick Start
1. Open `sunly_studio.html` in any modern browser
2. Select a template (Sunly 2025, Minimal Light, or Blank)
3. Choose your territory
4. Click "Open in Studio"
5. Design your proposal
6. Export as PDF

### JSON Data Import
Click the 📂 button → load a Scanifly JSON export. The studio maps these fields automatically:

| JSON Key | Maps To |
|----------|---------|
| `Customer Name` | Cover page name, filename |
| `Customer Address` | Cover page address, filename |
| `Actual System Size (kW)` | System size displays |
| `Estimated Yearly Production (kWh)` | Production displays |
| `Target Offset (%)` | Offset percentage |
| `Gross System Cost` | Investment page |
| `Net System Cost` | Investment page |
| `Total Incentives` | Incentives display |
| `Monthly Loan Payment` | Monthly payment display |
| `ROI Percent (%)` | ROI display |
| `25 Year Savings` | Savings display |

### Keyboard Shortcuts
| Key | Action |
|-----|--------|
| `V` | Select tool |
| `H` | Hand/pan tool |
| `Delete` | Delete selected |
| `Ctrl+Z` | Undo |
| `Ctrl+Y` | Redo |
| `Ctrl+D` | Duplicate |
| `Ctrl+A` | Select all |
| `Ctrl+S` | Save project |
| `Escape` | Deselect / exit mode |
| Arrow keys | Nudge selected (1px) |
| Shift+Arrow | Nudge selected (10px) |
| Scroll wheel | Zoom in/out |

### Local Development Server
```bash
cd "Proposal Template/Docs"
python3 -m http.server 8765
# Open http://localhost:8765/sunly_studio.html
```

---

## Salesforce Integration

### Architecture Decision

**Option A: iframe + Static Resource** was chosen over Option B (native LWC conversion).

| Factor | iframe (chosen) | Native LWC |
|--------|----------------|------------|
| DOM calls (159×) | Work as-is | Broken by Shadow DOM |
| Inline handlers (130×) | Work as-is | Prohibited by CSP |
| Global state (`S = {}`) | Works in iframe | Impossible in LWC |
| CDN scripts | Load normally | Blocked by Locker Service |
| File size (1.47 MB) | One upload | Dozens of split files |
| JS refactoring | Zero changes | 3,000+ lines rewritten |

### PostMessage Bridge

The studio HTML includes a self-contained bridge (IIFE at bottom of script) that activates only when loaded inside an iframe. In standalone mode, it's completely inert.

#### Inbound Events (LWC → iframe)

**`SFDC_LOAD_DATA`** — Send Opportunity data to pre-populate the studio
```javascript
{
  type: 'SFDC_LOAD_DATA',
  payload: {
    'Customer Name': 'John Smith',
    'Customer Address': '15 Falcon Drive',
    'Actual System Size (kW)': 12.4,
    'Estimated Yearly Production (kWh)': 14200,
    'Target Offset (%)': 98,
    'Gross System Cost': 32000,
    'Net System Cost': 22400,
    'Total Incentives': 9600,
    'Monthly Loan Payment': 142,
    'ROI Percent (%)': 14.2,
    '25 Year Savings': 48000,
    territory: 'Nova Scotia',
    aerialImageUrl: 'https://...',
    savedProjectJson: '...',       // optional: restore previous session
    template: 'sunly'              // optional: 'sunly' | 'minimal' | 'blank'
  }
}
```

**`SFDC_LOAD_PROJECT`** — Restore a previously saved project
```javascript
{
  type: 'SFDC_LOAD_PROJECT',
  payload: '{"pages":[...],"idCtr":5,...}'  // project JSON string
}
```

#### Outbound Events (iframe → LWC)

**`SFDC_READY`** — Studio finished loading, ready to receive data
```javascript
{ type: 'SFDC_READY' }
```

**`SFDC_SAVE_PDF`** — User exported a PDF
```javascript
{
  type: 'SFDC_SAVE_PDF',
  payload: {
    base64: '...PDF as base64...',
    filename: '15_Falcon_Drive_proposal.pdf'
  }
}
```

**`SFDC_SAVE_PROJECT`** — User saved the project
```javascript
{
  type: 'SFDC_SAVE_PROJECT',
  payload: {
    json: '...project JSON string...',
    filename: '15_Falcon_Drive_project.json'
  }
}
```

### Deployment Guide

#### Prerequisites
- Salesforce CLI: `npm install -g @salesforce/cli`
- Authenticated org: `sf org login web --alias sunly-org`

#### Step 1: Copy Static Resource
```powershell
copy sunly_studio.html salesforce\force-app\main\default\staticresources\SunlyProposalStudio.resource
```

#### Step 2: Verify Territory Field
```powershell
sf sobject describe --sobject Opportunity --target-org sunly --json | findstr /i "territory region province"
```
Update the import in `proposalStudio.js` line 34 to match your org's field. Our org uses `Province__c`.

#### Step 3: Deploy (in order)
```powershell
cd salesforce

# 1. Custom fields
sf project deploy start --source-dir force-app/main/default/objects --target-org sunly --wait 10

# 2. Static resource
sf project deploy start --source-dir force-app/main/default/staticresources --target-org sunly --wait 10

# 3. Apex classes (controller + tests)
sf project deploy start --source-dir force-app/main/default/classes --target-org sunly --wait 10

# 4. Apex trigger
sf project deploy start --source-dir force-app/main/default/triggers --target-org sunly --wait 10

# 5. LWC
sf project deploy start --source-dir force-app/main/default/lwc --target-org sunly --wait 10

# 6. Permission set
sf project deploy start --source-dir force-app/main/default/permissionsets --target-org sunly --wait 10
```

#### Step 4: Run Tests
```powershell
sf apex run test --class-names ProposalStudioControllerTest --target-org sunly --result-format human --wait 10
```
Expected: 76/76 passing (9 ProposalStudio tests + 67 existing org tests).

#### Step 5: Assign Permission Set
```powershell
sf org assign permset --name Sunly_Proposal_Studio --target-org sunly
```

#### Step 6: Add Studio Tab (Salesforce UI)
1. Open any Opportunity → Gear icon → **Edit Page**
2. **Add Tab** → label "Proposal Studio"
3. Drag **proposalStudio** component into the tab
4. **Save** → **Activate** → **Org Default**

#### Step 7: Create Flows (Salesforce UI)

**Flow 1 — Scanifly Data Entry** (Screen Flow)
- Triggered from action button on Opportunity
- Screen with fields: System Size, Production, Offset, Costs, etc.
- Update Records element maps screen fields to Opportunity `__c` fields

**Flow 2 — Proposal Ready Notification** (Record-Triggered Flow)
- Triggers when `Proposal_Status__c` changes to "Draft"
- Sends Custom Notification to Opportunity Owner
- Requires Custom Notification Type: "Proposal Update" (Desktop + Mobile)

#### Step 8: CSP Trusted Sites (if CDN blocked)
Setup → CSP Trusted Sites → add:
- `https://cdnjs.cloudflare.com` (Scripts)
- `https://fonts.googleapis.com` (Styles)
- `https://fonts.gstatic.com` (Fonts)

### Troubleshooting

| Problem | Cause | Fix |
|---------|-------|-----|
| Test fails: `REQUIRED_FIELD_MISSING: How_did_you_hear_about_us__c` | Org has required field on Account | Added `How_did_you_hear_about_us__c = 'Referral'` to test Account inserts |
| Trigger fails: `Variable does not exist: ProposalStudioController` | Controller not deployed yet | Deploy classes before triggers |
| LWC fails: `Invalid reference Opportunity.Contact__r.Name` | Custom lookup doesn't exist in org | Removed unused import |
| LWC fails: `Invalid reference Opportunity.Territory2.Name` | Org doesn't use Territory Management | Changed import to `Opportunity.Province__c` |
| Static Resource: `Expected source files` | `.resource` file not copied | Re-run the copy command in Step 1 |
| `InvalidProjectWorkspaceError` | Wrong working directory | `cd` into the `salesforce/` folder first |
| iframe blank | Static resource not found | Verify with: `sf data query --query "SELECT Name FROM StaticResource WHERE Name='SunlyProposalStudio'"` |
| CDN scripts blocked | Salesforce CSP | Add trusted sites (Step 8) |

---

## Templates

### Sunly 2025 (12 pages)
1. **Cover** — Customer name, address, system stats, branded wave
2. **Our Story** — Company mission, stats (3,900+ homes, 4.8 stars)
3. **Rising Cost of Power** — Interactive rate table + inflation chart
4. **How Solar Works** — 4-step flow diagram
5. **Net-Metering** — Daily usage diagrams + annual chart
6. **Why Sunly** — 6 benefit cards
7. **Your System** — System specs, aerial image placeholder
8. **Incentives** — Territory-specific incentive breakdown
9. **Investment** — Cost breakdown, ROI, payback
10. **Environmental** — CO2 savings, trees equivalent
11. **Next Steps** — 4-step process
12. **Thank You** — Contact information

### Minimal Light (8 pages)
1. **Cover** — Clean centered layout, subtle gradient bar
2. **Our Story** — Stats in bordered cards
3. **Rising Cost** — Side-by-side table + chart
4. **Solar Works** — Flow diagram + net-metering cards
5. **Why Solar** — 2×3 benefit grid
6. **Your System** — Stats bar + aerial placeholder
7. **Investment** — Navy accent cards for key financials
8. **Next Steps** — Clean numbered steps

---

## Technical Details

### State Management
All state lives in a global `S` object:
```javascript
S = {
  pages: [],        // Array of page objects
  cur: 0,           // Current page index
  idCtr: 0,         // Auto-increment ID counter
  zoom: 1,          // Viewport zoom level
  panX: 0, panY: 0, // Viewport pan offset
  sel: [],          // Selected element IDs
  tool: 'select',   // Current tool: 'select' | 'hand' | 'place'
  territory: '...', // Active territory
  jsonData: {},     // Imported customer data
  aerialSrc: '',    // Aerial image data URI
  hist: [],         // Undo history
  histIdx: -1,      // Current history position
  grid: false,      // Grid visibility
  snap: true,       // Snap-to-grid
  territoryRates: {}, // Rate data per territory
}
```

### Page Object Structure
```javascript
{
  id: 1,
  w: 794,           // Width in px (A4 at 96 DPI)
  h: 1123,          // Height in px
  bg: '#ffffff',
  name: 'Cover',
  htmlContent: '...', // Full HTML for template pages
  els: [],           // Design elements (text, shape, image)
  edits: {},         // User edits to htmlContent elements
}
```

### Rendering Pipeline
1. `renderAllPages()` — rebuilds `#canvas-viewport` DOM from `S.pages`
2. For each page: creates `#pc-{id}` div → injects `htmlContent` → renders `els` → adds grid/selection overlays
3. `setupRisingPages()` — wires up interactive rate tables (called inside `renderAllPages`)
4. `renderThumbs()` — clones page DOMs into sidebar (IDs stripped to prevent duplicates)

### PDF Export Pipeline
1. Clone the page DOM → position off-screen
2. Strip `.sel-box`, `.marquee`, `.pg-grid`, `.rising-controls` from clone
3. `html2canvas(clone, { scale: 3 })` → renders to canvas at 3× resolution
4. `canvas.toDataURL('image/png')` → lossless PNG (no JPEG artifacts)
5. `jsPDF.addImage(png, 'PNG', ...)` → adds to PDF with `'FAST'` compression
6. `doc.save(filename)` → browser download

### Brand Assets (18 base64 images)
All embedded in the `I = {}` object:
`sunly_logo`, `sunly_logo_white`, `wave_yellow`, `wave_navy`, `wave_stone`, `stamp_badge`, `flow_4step`, `daily_excess`, `daily_partial`, `daily_night`, `annual_chart`, `dollar_icon`, `co2_icon`, `tree_icon`, `house_icon`, `lightning_icon`, `shield_icon`, `sun_icon`

### Colors
```css
--cream:      #faf8f4    /* Background */
--stone:      #f0ece4    /* Secondary bg */
--navy:       #1B2A3B    /* Primary dark */
--yellow:     #F9C017    /* Accent */
--warm-white: #fffcf8    /* Cards/panels */
--ink:        #1a1a1a    /* Text */
--muted:      #8c8480    /* Secondary text */
```

### Fonts
- **DM Serif Display** — Headings (serif, elegant)
- **DM Sans** — Body text (sans-serif, clean)

---

## Bug Fixes & Changelog

### Critical: Canvas Not Rendering Elements (Duplicate DOM IDs)
- **Root cause:** `renderThumbs()` called `pc.cloneNode(true)` which deep-cloned page canvases including their `id` attributes. Thumbnail clones appeared earlier in the DOM, so `getElementById('pc-1')` returned the thumbnail instead of the actual canvas.
- **Fix:** Strip all IDs from thumbnail clones:
  ```javascript
  clone.removeAttribute('id');
  clone.querySelectorAll('[id]').forEach(el => el.removeAttribute('id'));
  ```

### Blank Template Rendering Failure
- **Root cause:** `startWithTemplate()` called `addBlankPage()` which internally called `renderAllPages()`, `renderThumbs()`, and `pushHist()`. Then `startWithTemplate()` called them AGAIN. Additionally, `fitScreen()` computed bad zoom values when called before browser layout was complete.
- **Fix:** Replaced `addBlankPage()` call with inline data setup (matching the Sunly template pattern). Wrapped `fitScreen()` in `requestAnimationFrame`. Added dimension guard in `fitScreen()` for zero-width containers.

### fitScreen() Zero-Width Guard
- **Root cause:** If `canvas-area` had 0 width (narrow viewport or pre-layout), zoom clamped to 0.1 making pages nearly invisible.
- **Fix:** Added guard: `if (rect.width < 100 || rect.height < 100) { setTimeout(fitScreen, 50); return; }`

### Rate Input Not Clickable
- **Root cause:** Canvas mousedown handler treated clicks inside `htmlContent` pages as "canvas clicks" and started marquee selection, preventing the number input from receiving focus.
- **Fix:** Added early return for form elements: `if (e.target.closest('input,select,textarea,button,.rising-controls')) return;`

### Topbar Overflow
- **Root cause:** Too many individual buttons/controls in the topbar, requiring ~1300px+ width.
- **Fix:** Consolidated file operations (save, load, templates, shortcuts) into single `⋯` dropdown. Grouped tools visually with `.tb-group` class. Reduced gaps/padding. Minimum width now 626px.

### Dropdown Menus Hidden
- **Root cause:** `#topbar` had `overflow: hidden` which clipped absolutely-positioned dropdown menus.
- **Fix:** Removed `overflow: hidden` (no longer needed since topbar fits at 626px minimum).

### PDF Quality
- **Root cause:** `html2canvas` rendered at 2× scale with JPEG compression at 0.92 quality.
- **Fix:** Increased to 3× scale. Switched from JPEG to PNG (lossless). Used `'FAST'` compression in jsPDF for reasonable file size.

### Lock Icons in Rate Table
- **Fix:** Removed `🔒` emoji from `renderRateTable()`. Locked rates are now indicated only by bold weight and darker color.

### setupRisingPages Finding Thumbnail Clones
- **Root cause:** `document.querySelectorAll('[data-rising-page]')` found elements in both the main canvas and sidebar thumbnails.
- **Fix:** Changed to scope within viewport only: `document.getElementById('canvas-viewport').querySelectorAll('[data-rising-page]')`

---

## Salesforce Apex Controller API

### `ProposalStudioController.cls`

| Method | Type | Parameters | Returns | Description |
|--------|------|------------|---------|-------------|
| `saveFile` | `@AuraEnabled` | `opportunityId, base64Data, filename, fileType` | `String` (ContentDocumentId) | Creates ContentDocument + link. If PDF, stamps `Proposal_Status__c = 'Draft'` |
| `getProposalFiles` | `@AuraEnabled(cacheable=true)` | `opportunityId` | `List<ProposalFile>` | All proposal PDFs/JSONs, newest first |
| `getAerialImage` | `@AuraEnabled(cacheable=true)` | `opportunityId` | `String` (URL or null) | Checks `Aerial_Image_URL__c` then attached images |
| `getSavedProject` | `@AuraEnabled(cacheable=true)` | `opportunityId` | `String` (JSON or null) | Most recent saved project JSON |
| `updateProposalStatus` | `@AuraEnabled` | `opportunityId, status` | `void` | Updates picklist field |
| `deleteProposalFile` | `@AuraEnabled` | `documentId` | `void` | Deletes a ContentDocument |
| `parseScaniflyJson` | `@AuraEnabled` | `opportunityId, jsonString` | `void` | Parses JSON and updates Opportunity fields |

### `ScaniflyJsonTrigger.trigger`
- Fires `after insert` on `ContentDocumentLink`
- Checks if linked entity is an Opportunity
- Checks if file is `.json` with title containing "scanifly" or "ai_context"
- Calls `ProposalStudioController.parseScaniflyJson()` to auto-populate fields

---

## License

Proprietary — Sunly Energy Inc. Internal use only.
