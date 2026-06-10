import { LightningElement, api, wire, track } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { refreshApex } from 'lightning/uiRecordApi';
import STATIC_RESOURCE from '@salesforce/resourceUrl/SunlyProposalStudio';

// Apex methods
import saveFile from '@salesforce/apex/ProposalStudioController.saveFile';
import getProposalFiles from '@salesforce/apex/ProposalStudioController.getProposalFiles';
import getAerialImage from '@salesforce/apex/ProposalStudioController.getAerialImage';
import getSavedProject from '@salesforce/apex/ProposalStudioController.getSavedProject';
import updateProposalStatus from '@salesforce/apex/ProposalStudioController.updateProposalStatus';

// Opportunity fields
import OPP_NAME from '@salesforce/schema/Opportunity.Name';
import ACCOUNT_NAME from '@salesforce/schema/Opportunity.Account.Name';
import SYSTEM_SIZE from '@salesforce/schema/Opportunity.System_Size_kW__c';
import YEARLY_PROD from '@salesforce/schema/Opportunity.Yearly_Production_kWh__c';
import OFFSET_PCT from '@salesforce/schema/Opportunity.Offset_Percent__c';
import GROSS_COST from '@salesforce/schema/Opportunity.Gross_Cost__c';
import NET_COST from '@salesforce/schema/Opportunity.Net_Cost__c';
import TOTAL_INCENTIVES from '@salesforce/schema/Opportunity.Total_Incentives__c';
import MONTHLY_PAYMENT from '@salesforce/schema/Opportunity.Monthly_Payment__c';
import SAVINGS_25YR from '@salesforce/schema/Opportunity.Savings_25yr__c';
import ROI_PCT from '@salesforce/schema/Opportunity.ROI_Percent__c';
import AERIAL_URL from '@salesforce/schema/Opportunity.Aerial_Image_URL__c';
import PROPOSAL_DATE from '@salesforce/schema/Opportunity.Proposal_Generated_Date__c';
import PROPOSAL_STATUS from '@salesforce/schema/Opportunity.Proposal_Status__c';
import SCANIFLY_ID from '@salesforce/schema/Opportunity.Scanifly_Project_ID__c';

// Territory — map from a standard or custom field
// Update this import if your org uses a different field for territory/region
import OPP_TERRITORY from '@salesforce/schema/Opportunity.Province__c';

const OPP_FIELDS = [
    OPP_NAME, ACCOUNT_NAME,
    SYSTEM_SIZE, YEARLY_PROD, OFFSET_PCT,
    GROSS_COST, NET_COST, TOTAL_INCENTIVES,
    MONTHLY_PAYMENT, SAVINGS_25YR, ROI_PCT,
    AERIAL_URL, PROPOSAL_DATE, PROPOSAL_STATUS,
    SCANIFLY_ID
];

// Territory field may not exist in every org — handle gracefully
const TERRITORY_FIELDS = [];
try { TERRITORY_FIELDS.push(OPP_TERRITORY); } catch(e) { /* skip if not available */ }

export default class ProposalStudio extends NavigationMixin(LightningElement) {
    @api recordId;
    @track isLoading = true;
    @track proposalFiles = [];
    @track studioReady = false;

    // Cached wire results for refresh
    _wiredOppResult;
    _wiredFilesResult;

    // ═══ COMPUTED PROPERTIES ═══

    get studioUrl() {
        return STATIC_RESOURCE;
    }

    get opportunityName() {
        return this._oppData ? getFieldValue(this._oppData, OPP_NAME) : 'Loading...';
    }

    get accountName() {
        return this._oppData ? getFieldValue(this._oppData, ACCOUNT_NAME) || '' : '';
    }

    get territory() {
        if (!this._oppData) return 'Prince Edward Island';
        // Try territory field first, then fall back to a mapping or default
        let terr = null;
        try { terr = getFieldValue(this._oppData, OPP_TERRITORY); } catch(e) { /* skip */ }
        return terr || 'Prince Edward Island';
    }

    get proposalStatus() {
        return this._oppData ? getFieldValue(this._oppData, PROPOSAL_STATUS) : null;
    }

    get proposalDate() {
        return this._oppData ? getFieldValue(this._oppData, PROPOSAL_DATE) : null;
    }

    get formattedDate() {
        if (!this.proposalDate) return '';
        const d = new Date(this.proposalDate);
        return d.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric', hour: '2-digit', minute: '2-digit' });
    }

    get statusBadgeClass() {
        const s = (this.proposalStatus || '').toLowerCase();
        return `badge-${s}`;
    }

    get isSentDisabled() {
        return this.proposalStatus !== 'Draft';
    }

    get hasProposalFiles() {
        return this.proposalFiles && this.proposalFiles.length > 0;
    }

    // ═══ WIRE ADAPTERS ═══

    @wire(getRecord, { recordId: '$recordId', fields: OPP_FIELDS })
    wiredOpportunity(result) {
        this._wiredOppResult = result;
        if (result.data) {
            this._oppData = result.data;
        } else if (result.error) {
            console.error('Error loading Opportunity:', result.error);
        }
    }

    @wire(getProposalFiles, { opportunityId: '$recordId' })
    wiredFiles(result) {
        this._wiredFilesResult = result;
        if (result.data) {
            this.proposalFiles = result.data.map(f => ({
                ...f,
                iconName: f.isPdf ? 'doctype:pdf' : 'doctype:unknown',
                formattedDate: new Date(f.createdDate).toLocaleDateString('en-US', { month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit' }),
                formattedSize: this.formatFileSize(f.fileSize)
            }));
        }
    }

    // ═══ LIFECYCLE ═══

    connectedCallback() {
        // Listen for postMessage from the iframe
        this._messageHandler = this.handleMessage.bind(this);
        window.addEventListener('message', this._messageHandler);
    }

    disconnectedCallback() {
        window.removeEventListener('message', this._messageHandler);
    }

    // ═══ IFRAME COMMUNICATION ═══

    handleIframeLoad() {
        // iframe has loaded — wait for SFDC_READY signal from the studio
        console.log('ProposalStudio: iframe loaded, waiting for SFDC_READY...');
    }

    handleMessage(event) {
        if (!event.data || !event.data.type) return;
        // Only handle messages starting with SFDC_
        if (!event.data.type.startsWith('SFDC_')) return;

        switch (event.data.type) {
            case 'SFDC_READY':
                this.handleStudioReady();
                break;
            case 'SFDC_SAVE_PDF':
                this.handleSavePdf(event.data.payload);
                break;
            case 'SFDC_SAVE_PROJECT':
                this.handleSaveProject(event.data.payload);
                break;
            default:
                console.log('ProposalStudio: unknown message type', event.data.type);
        }
    }

    async handleStudioReady() {
        console.log('ProposalStudio: Studio is ready, sending Opportunity data...');
        this.studioReady = true;

        // Build the data payload from Opportunity fields
        const payload = this.buildDataPayload();

        // Check for saved project to restore
        try {
            const savedJson = await getSavedProject({ opportunityId: this.recordId });
            if (savedJson) {
                payload.savedProjectJson = savedJson;
            }
        } catch (e) {
            console.warn('No saved project found:', e);
        }

        // Check for aerial image
        try {
            const aerialUrl = await getAerialImage({ opportunityId: this.recordId });
            if (aerialUrl) {
                payload.aerialImageUrl = aerialUrl;
            }
        } catch (e) {
            console.warn('No aerial image found:', e);
        }

        // Send data to the iframe
        this.postToStudio('SFDC_LOAD_DATA', payload);
        this.isLoading = false;
    }

    buildDataPayload() {
        const data = this._oppData;
        if (!data) return { territory: 'Prince Edward Island' };

        const gfv = (field) => getFieldValue(data, field);

        // Map Opportunity fields to the studio's expected JSON keys
        // (matching buildD() in sunly_studio.html)
        const payload = {
            territory: this.territory,
            'Customer Name': gfv(OPP_NAME) || '',
            'Customer Address': '', // Could come from Account or Contact
        };

        // Only include non-null numeric fields
        if (gfv(SYSTEM_SIZE)) payload['Actual System Size (kW)'] = gfv(SYSTEM_SIZE);
        if (gfv(YEARLY_PROD)) payload['Estimated Yearly Production (kWh)'] = gfv(YEARLY_PROD);
        if (gfv(OFFSET_PCT)) payload['Target Offset (%)'] = gfv(OFFSET_PCT);
        if (gfv(GROSS_COST)) payload['Gross System Cost'] = gfv(GROSS_COST);
        if (gfv(NET_COST)) payload['Net System Cost'] = gfv(NET_COST);
        if (gfv(TOTAL_INCENTIVES)) payload['Total Incentives'] = gfv(TOTAL_INCENTIVES);
        if (gfv(MONTHLY_PAYMENT)) payload['Monthly Loan Payment'] = gfv(MONTHLY_PAYMENT);
        if (gfv(SAVINGS_25YR)) payload['25 Year Savings'] = gfv(SAVINGS_25YR);
        if (gfv(ROI_PCT)) payload['ROI Percent (%)'] = gfv(ROI_PCT);
        if (gfv(AERIAL_URL)) payload.aerialImageUrl = gfv(AERIAL_URL);

        return payload;
    }

    postToStudio(type, payload) {
        const iframe = this.template.querySelector('.studio-iframe');
        if (iframe && iframe.contentWindow) {
            iframe.contentWindow.postMessage({ type, payload }, '*');
        }
    }

    // ═══ SAVE HANDLERS ═══

    async handleSavePdf(payload) {
        try {
            this.showToast('Saving PDF to Salesforce...', '', 'info');

            await saveFile({
                opportunityId: this.recordId,
                base64Data: payload.base64,
                filename: payload.filename,
                fileType: 'pdf'
            });

            this.showToast('Proposal PDF Saved', 'The PDF has been saved to this Opportunity.', 'success');

            // Refresh file list and Opportunity data
            this.refreshAllData();
        } catch (error) {
            console.error('Error saving PDF:', error);
            this.showToast('Error Saving PDF', error.body?.message || 'Unknown error', 'error');
        }
    }

    async handleSaveProject(payload) {
        try {
            await saveFile({
                opportunityId: this.recordId,
                base64Data: btoa(payload.json),
                filename: payload.filename,
                fileType: 'json'
            });

            this.showToast('Project Saved', 'Studio state saved. You can resume editing later.', 'success');
            this.refreshAllData();
        } catch (error) {
            console.error('Error saving project:', error);
            this.showToast('Error Saving Project', error.body?.message || 'Unknown error', 'error');
        }
    }

    // ═══ BUTTON HANDLERS ═══

    async handleMarkSent() {
        try {
            await updateProposalStatus({
                opportunityId: this.recordId,
                status: 'Sent'
            });
            this.showToast('Status Updated', 'Proposal marked as Sent.', 'success');
            this.refreshAllData();
        } catch (error) {
            this.showToast('Error', error.body?.message || 'Failed to update status', 'error');
        }
    }

    handleRefreshData() {
        this.isLoading = true;
        this.refreshAllData();
        // Re-send data to studio
        if (this.studioReady) {
            setTimeout(() => {
                this.handleStudioReady();
            }, 500);
        }
    }

    handlePreviewFile(event) {
        const docId = event.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'standard__namedPage',
            attributes: {
                pageName: 'filePreview'
            },
            state: {
                selectedRecordId: docId
            }
        });
    }

    handleDownloadFile(event) {
        const versionId = event.currentTarget.dataset.id;
        const url = `/sfc/servlet.shepherd/version/download/${versionId}`;
        window.open(url, '_blank');
    }

    async handleRestoreProject(event) {
        const versionId = event.currentTarget.dataset.id;
        try {
            // We need to fetch the file content — use getSavedProject which returns the latest
            // For specific version restore, we'd need another Apex method
            // For now, restore the latest saved project
            const savedJson = await getSavedProject({ opportunityId: this.recordId });
            if (savedJson) {
                this.postToStudio('SFDC_LOAD_PROJECT', savedJson);
                this.showToast('Project Restored', 'Previous studio state loaded.', 'success');
            }
        } catch (error) {
            this.showToast('Error', 'Failed to restore project', 'error');
        }
    }

    // ═══ UTILITIES ═══

    refreshAllData() {
        if (this._wiredOppResult) {
            refreshApex(this._wiredOppResult);
        }
        if (this._wiredFilesResult) {
            refreshApex(this._wiredFilesResult);
        }
    }

    formatFileSize(bytes) {
        if (!bytes) return '0 B';
        if (bytes < 1024) return bytes + ' B';
        if (bytes < 1048576) return (bytes / 1024).toFixed(1) + ' KB';
        return (bytes / 1048576).toFixed(1) + ' MB';
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
