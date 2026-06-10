# Sunly Proposal Studio — Salesforce Deployment Guide

## What's Already Done (by Claude)

| # | File | Status |
|---|------|--------|
| 1 | `sunly_studio.html` — postMessage bridge added | DONE |
| 2 | `sfdx-project.json` | DONE |
| 3 | 13 custom field XMLs on Opportunity | DONE |
| 4 | `ProposalStudioController.cls` + meta | DONE |
| 5 | `ProposalStudioControllerTest.cls` + meta | DONE |
| 6 | `ScaniflyJsonTrigger.trigger` + meta | DONE |
| 7 | `proposalStudio.html` / `.js` / `.css` / `.js-meta.xml` | DONE |
| 8 | `Sunly_Proposal_Studio.permissionset-meta.xml` | DONE |
| 9 | `SunlyProposalStudio.resource-meta.xml` | DONE |

## What YOU Need to Do

### Prerequisites

1. **Install Salesforce CLI** (if not installed):
   ```
   npm install -g @salesforce/cli
   ```
   Verify: `sf --version`

2. **Authenticate to your Salesforce org**:
   ```
   sf org login web --alias sunly-org --instance-url https://login.salesforce.com
   ```
   This opens a browser — log in with your Salesforce admin credentials.

---

### Step 1: Copy the Static Resource

The studio HTML file needs to be placed as a Static Resource.

```powershell
# From the salesforce directory:
copy "..\sunly_studio.html" "force-app\main\default\staticresources\SunlyProposalStudio.resource"
```

That's it — the `.resource-meta.xml` is already created. Salesforce treats the
`.resource` file as the static resource content.

> **Important:** Every time you update `sunly_studio.html`, re-copy it and redeploy
> the static resource.

---

### Step 2: Handle the Territory Field Import

The LWC imports `Opportunity.Territory2.Name` for auto-detecting territory.
Your org may use a different field. Open `proposalStudio.js` and find this line:

```javascript
import OPP_TERRITORY from '@salesforce/schema/Opportunity.Territory2.Name';
```

**If your org uses Territory Management 2.0** — leave as-is.

**If your org uses a custom field** (e.g., `Region__c` or `Territory__c`):
```javascript
import OPP_TERRITORY from '@salesforce/schema/Opportunity.Territory__c';
```

**If your org has no territory field** — comment out that import and the
`TERRITORY_FIELDS` line, and hard-code the territory in `buildDataPayload()`.

---

### Step 3: Deploy Everything

Deploy in this order (dependencies matter):

```bash
cd "C:\Users\Enmanuel\Documents\Proposal Template\Docs\salesforce"

# 1. Deploy custom fields first
sf project deploy start --source-dir force-app/main/default/objects --target-org sunly-org --wait 10

# 2. Deploy static resource
sf project deploy start --source-dir force-app/main/default/staticresources --target-org sunly-org --wait 10

# 3. Deploy Apex classes (controller + test)
sf project deploy start --source-dir force-app/main/default/classes --target-org sunly-org --wait 10

# 4. Deploy Apex trigger
sf project deploy start --source-dir force-app/main/default/triggers --target-org sunly-org --wait 10

# 5. Deploy LWC
sf project deploy start --source-dir force-app/main/default/lwc --target-org sunly-org --wait 10

# 6. Deploy permission set
sf project deploy start --source-dir force-app/main/default/permissionsets --target-org sunly-org --wait 10
```

**Or deploy everything at once** (if you're confident):
```bash
sf project deploy start --source-dir force-app/main/default --target-org sunly-org --wait 10
```

---

### Step 4: Run Tests (required for production)

```bash
sf apex run test --class-names ProposalStudioControllerTest --target-org sunly-org --result-format human --wait 10
```

All 9 tests should pass. You need 75%+ code coverage for production deployment.

---

### Step 5: Add the Studio Tab to the Opportunity Record Page

This must be done in Salesforce Setup (not via CLI):

1. Go to **Setup > Object Manager > Opportunity > Lightning Record Pages**
2. Open your current Opportunity Record Page (or create a new one)
3. Click **Edit** (opens Lightning App Builder)
4. In the page layout, click the **+ Add Tab** button in the tab bar
5. Name the new tab: **Proposal Studio**
6. Drag the **proposalStudio** custom component from the left panel into the new tab
7. Click **Save** then **Activate** (choose Org Default or App Default)

> **Alternative**: If you want to create a brand new record page via CLI, you'll
> need to export your current flexipage first:
> ```bash
> sf project retrieve start --metadata FlexiPage:Opportunity_Record_Page --target-org sunly-org
> ```
> Then add the proposalStudio component to the XML and redeploy.

---

### Step 6: Assign the Permission Set

```bash
# Assign to yourself
sf org assign permset --name Sunly_Proposal_Studio --target-org sunly-org

# Assign to another user
sf org assign permset --name Sunly_Proposal_Studio --target-org sunly-org --on-behalf-of user@company.com
```

---

### Step 7: Create the Scanifly Data Entry Flow (in Salesforce Setup)

This is a Screen Flow that needs to be built in Flow Builder:

1. Go to **Setup > Flows > New Flow > Screen Flow**
2. Add a **Screen** element with these input fields:
   - System Size (kW) — Number
   - Yearly Production (kWh) — Number
   - Offset (%) — Number
   - Gross Cost — Currency
   - Net Cost — Currency
   - Total Incentives — Currency
   - Monthly Payment — Currency
   - 25-Year Savings — Currency
   - ROI (%) — Number
   - Scanifly Project ID — Text
3. Add an **Update Records** element:
   - Record: Use the `recordId` input variable (from the flow URL)
   - Object: Opportunity
   - Map each screen field to the corresponding custom field
4. Save as "Scanifly Data Entry"
5. Add it as an Action button on the Opportunity page layout:
   - Go to **Object Manager > Opportunity > Buttons, Links, and Actions**
   - Create a **Flow Action** pointing to "Scanifly Data Entry"
   - Add it to the Opportunity page layout

---

### Step 8: Create the Proposal Ready Notification Flow

1. Go to **Setup > Flows > New Flow > Record-Triggered Flow**
2. Object: **Opportunity**
3. Trigger: **A record is updated**
4. Entry Conditions:
   - `Proposal_Status__c` Equals `Draft`
   - AND `Proposal_Status__c` Is Changed = True
5. Add a **Custom Notification** action:
   - Title: "New Proposal Draft Ready"
   - Body: "A proposal has been generated for {!$Record.Name}"
   - Recipient: `{!$Record.OwnerId}`
   - Target: the Opportunity record
6. Save and Activate

> **Note:** You need to create a Custom Notification Type first:
> Setup > Custom Notifications > New > Name: "Proposal Update", Desktop + Mobile

---

### Step 9: Test End-to-End

1. Open any Opportunity in Salesforce
2. Fill in at least `System_Size_kW__c` and `Yearly_Production_kWh__c`
3. Click the **Proposal Studio** tab
4. The studio should load in the iframe with data pre-populated
5. Design the proposal, then click **Export > Export All — PDF**
6. The PDF should:
   - Download locally (browser download)
   - Save to Salesforce as a ContentDocument on the Opportunity
   - Update `Proposal_Status__c` to "Draft"
   - Update `Proposal_Generated_Date__c` to now
7. Click **Save** (💾) — the project JSON should save to Salesforce
8. Refresh the page — the Proposal History section should show your files
9. Close and reopen the tab — the studio should restore your last saved state

---

## Troubleshooting

### "Cannot read properties of undefined" in LWC
The territory import may be failing. See Step 2 above.

### iframe shows blank
Check browser console. The Static Resource URL should resolve to
`/resource/SunlyProposalStudio`. If not, verify the resource deployed:
```bash
sf data query --query "SELECT Name, ContentType FROM StaticResource WHERE Name='SunlyProposalStudio'" --target-org sunly-org
```

### CDN scripts blocked (jsPDF, html2canvas)
Your Salesforce org's CSP (Content Security Policy) may need updating:
1. Setup > CSP Trusted Sites
2. Add: `https://cdnjs.cloudflare.com` (Scripts)
3. Add: `https://fonts.googleapis.com` (Styles)
4. Add: `https://fonts.gstatic.com` (Fonts)

### PDF export fails but works standalone
This likely means the iframe sandbox is too restrictive. The LWC template
already includes `allow-scripts allow-same-origin allow-downloads allow-popups`.
If you still have issues, check Salesforce's embedded iframe CSP settings.

### Test class fails
Run this to see details:
```bash
sf apex run test --class-names ProposalStudioControllerTest --target-org sunly-org --result-format json --code-coverage
```

---

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│ Salesforce Lightning Record Page (Opportunity)                  │
│                                                                 │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │ proposalStudio LWC                                       │  │
│  │                                                           │  │
│  │  ┌─ Header Bar ──────────────────────────────────────┐   │  │
│  │  │ Opp Name | Account | Territory | Status | Actions │   │  │
│  │  └───────────────────────────────────────────────────┘   │  │
│  │                                                           │  │
│  │  ┌─ iframe ──────────────────────────────────────────┐   │  │
│  │  │                                                    │   │  │
│  │  │  SunlyProposalStudio.resource (Static Resource)   │   │  │
│  │  │  ┌──────────────────────────────────────────────┐ │   │  │
│  │  │  │  sunly_studio.html                           │ │   │  │
│  │  │  │  (vanilla JS, 18 base64 images, CDN libs)   │ │   │  │
│  │  │  │                                              │ │   │  │
│  │  │  │  + postMessage bridge (sfBridge IIFE)        │ │   │  │
│  │  │  └──────────────────────────────────────────────┘ │   │  │
│  │  │         ▲                    │                     │   │  │
│  │  └─────────│────────────────────│─────────────────────┘   │  │
│  │            │ postMessage        │ postMessage              │  │
│  │            │ SFDC_LOAD_DATA     │ SFDC_SAVE_PDF            │  │
│  │            │ SFDC_LOAD_PROJECT  │ SFDC_SAVE_PROJECT        │  │
│  │            │                    ▼                          │  │
│  │  ┌─ LWC JS Controller ──────────────────────────────┐    │  │
│  │  │ @wire getRecord(Opportunity) → builds payload     │    │  │
│  │  │ Apex: saveFile() → ContentDocument                │    │  │
│  │  │ Apex: getProposalFiles() → history list           │    │  │
│  │  │ Apex: getSavedProject() → restore state           │    │  │
│  │  └───────────────────────────────────────────────────┘    │  │
│  │                                                           │  │
│  │  ┌─ Proposal History ───────────────────────────────┐    │  │
│  │  │ PDF  15_Falcon_proposal.pdf   May 16 · 2.1 MB   │    │  │
│  │  │ JSON 15_Falcon_project.json   May 16 · 48 KB    │    │  │
│  │  └───────────────────────────────────────────────────┘    │  │
│  └───────────────────────────────────────────────────────────┘  │
│                                                                 │
│  ┌─ Apex Trigger ───────────────────────────────────────────┐  │
│  │ ScaniflyJsonTrigger: auto-parses .json files on upload   │  │
│  │ → populates Opportunity custom fields automatically      │  │
│  └───────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

## File Inventory (26 files total)

```
salesforce/
├── sfdx-project.json
├── DEPLOYMENT_GUIDE.md
└── force-app/main/default/
    ├── staticresources/
    │   ├── SunlyProposalStudio.resource          ← YOU copy this (Step 1)
    │   └── SunlyProposalStudio.resource-meta.xml ✓
    ├── lwc/proposalStudio/
    │   ├── proposalStudio.html                   ✓
    │   ├── proposalStudio.js                     ✓
    │   ├── proposalStudio.css                    ✓
    │   └── proposalStudio.js-meta.xml            ✓
    ├── classes/
    │   ├── ProposalStudioController.cls           ✓
    │   ├── ProposalStudioController.cls-meta.xml  ✓
    │   ├── ProposalStudioControllerTest.cls       ✓
    │   └── ProposalStudioControllerTest.cls-meta.xml ✓
    ├── triggers/
    │   ├── ScaniflyJsonTrigger.trigger            ✓
    │   └── ScaniflyJsonTrigger.trigger-meta.xml   ✓
    ├── objects/Opportunity/fields/
    │   ├── Scanifly_Project_ID__c.field-meta.xml  ✓
    │   ├── System_Size_kW__c.field-meta.xml       ✓
    │   ├── Yearly_Production_kWh__c.field-meta.xml ✓
    │   ├── Offset_Percent__c.field-meta.xml       ✓
    │   ├── Gross_Cost__c.field-meta.xml           ✓
    │   ├── Net_Cost__c.field-meta.xml             ✓
    │   ├── Total_Incentives__c.field-meta.xml     ✓
    │   ├── Monthly_Payment__c.field-meta.xml      ✓
    │   ├── Savings_25yr__c.field-meta.xml         ✓
    │   ├── ROI_Percent__c.field-meta.xml          ✓
    │   ├── Aerial_Image_URL__c.field-meta.xml     ✓
    │   ├── Proposal_Generated_Date__c.field-meta.xml ✓
    │   └── Proposal_Status__c.field-meta.xml      ✓
    └── permissionsets/
        └── Sunly_Proposal_Studio.permissionset-meta.xml ✓
```
