/**
 * ProposalStudioController
 * Apex controller for the Sunly Proposal Studio LWC.
 * Handles file storage (PDF/JSON), aerial image retrieval,
 * proposal status updates, and Scanifly JSON parsing.
 */
public with sharing class ProposalStudioController {

    /**
     * Save a file (PDF or JSON) as a ContentDocument linked to an Opportunity.
     * @param opportunityId - The Opportunity record ID
     * @param base64Data    - File content as base64 string
     * @param filename      - Desired filename (e.g. "proposal.pdf")
     * @param fileType      - 'pdf' or 'json'
     * @return ContentDocumentId of the created file
     */
    @AuraEnabled
    public static String saveFile(String opportunityId, String base64Data, String filename, String fileType) {
        // Create ContentVersion (automatically creates ContentDocument)
        ContentVersion cv = new ContentVersion();
        cv.Title = filename;
        cv.PathOnClient = filename;
        cv.VersionData = EncodingUtil.base64Decode(base64Data);
        cv.FirstPublishLocationId = opportunityId; // auto-links to Opportunity
        cv.Description = 'Sunly Proposal Studio — ' + fileType.toUpperCase();
        insert cv;

        // Query the ContentDocumentId
        ContentVersion inserted = [
            SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1
        ];

        // If it's a PDF, update proposal fields on the Opportunity
        if (fileType == 'pdf') {
            Opportunity opp = new Opportunity(Id = opportunityId);
            opp.Proposal_Generated_Date__c = DateTime.now();
            opp.Proposal_Status__c = 'Draft';
            update opp;
        }

        return inserted.ContentDocumentId;
    }

    /**
     * Get all proposal files (PDFs and JSONs) attached to an Opportunity.
     * Returns them sorted by created date descending (newest first).
     */
    @AuraEnabled(cacheable=true)
    public static List<ProposalFile> getProposalFiles(String opportunityId) {
        List<ProposalFile> results = new List<ProposalFile>();

        // Query ContentDocumentLinks for this Opportunity
        List<ContentDocumentLink> links = [
            SELECT ContentDocumentId, ContentDocument.Title,
                   ContentDocument.FileExtension, ContentDocument.ContentSize,
                   ContentDocument.CreatedDate, ContentDocument.LatestPublishedVersionId,
                   ContentDocument.Description
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :opportunityId
            AND (ContentDocument.FileExtension = 'pdf' OR ContentDocument.FileExtension = 'json')
            AND ContentDocument.Description LIKE 'Sunly Proposal Studio%'
            ORDER BY ContentDocument.CreatedDate DESC
            LIMIT 50
        ];

        for (ContentDocumentLink link : links) {
            ProposalFile pf = new ProposalFile();
            pf.documentId = link.ContentDocumentId;
            pf.versionId = link.ContentDocument.LatestPublishedVersionId;
            pf.title = link.ContentDocument.Title;
            pf.fileExtension = link.ContentDocument.FileExtension;
            pf.fileSize = link.ContentDocument.ContentSize;
            pf.createdDate = link.ContentDocument.CreatedDate;
            pf.isPdf = link.ContentDocument.FileExtension == 'pdf';
            pf.isJson = link.ContentDocument.FileExtension == 'json';
            results.add(pf);
        }

        return results;
    }

    /**
     * Get the aerial/design image for an Opportunity.
     * Checks: 1) Aerial_Image_URL__c field, 2) attached image files.
     * Returns base64 data URI or URL string.
     */
    @AuraEnabled(cacheable=true)
    public static String getAerialImage(String opportunityId) {
        // First check the URL field
        Opportunity opp = [
            SELECT Aerial_Image_URL__c FROM Opportunity WHERE Id = :opportunityId LIMIT 1
        ];
        if (String.isNotBlank(opp.Aerial_Image_URL__c)) {
            return opp.Aerial_Image_URL__c;
        }

        // Fallback: look for attached image files
        List<ContentDocumentLink> links = [
            SELECT ContentDocumentId, ContentDocument.LatestPublishedVersionId,
                   ContentDocument.FileExtension
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :opportunityId
            AND ContentDocument.FileExtension IN ('png', 'jpg', 'jpeg', 'webp')
            ORDER BY ContentDocument.CreatedDate DESC
            LIMIT 1
        ];

        if (!links.isEmpty()) {
            // Return a URL that the iframe can load
            return '/sfc/servlet.shepherd/version/download/' +
                   links[0].ContentDocument.LatestPublishedVersionId;
        }

        return null;
    }

    /**
     * Get the most recent saved project JSON for restoring studio state.
     */
    @AuraEnabled(cacheable=true)
    public static String getSavedProject(String opportunityId) {
        List<ContentDocumentLink> links = [
            SELECT ContentDocument.LatestPublishedVersionId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :opportunityId
            AND ContentDocument.FileExtension = 'json'
            AND ContentDocument.Description LIKE 'Sunly Proposal Studio%'
            ORDER BY ContentDocument.CreatedDate DESC
            LIMIT 1
        ];

        if (links.isEmpty()) return null;

        ContentVersion cv = [
            SELECT VersionData FROM ContentVersion
            WHERE Id = :links[0].ContentDocument.LatestPublishedVersionId
            LIMIT 1
        ];

        return cv.VersionData.toString();
    }

    /**
     * Update proposal status on the Opportunity.
     */
    @AuraEnabled
    public static void updateProposalStatus(String opportunityId, String status) {
        Opportunity opp = new Opportunity(Id = opportunityId);
        opp.Proposal_Status__c = status;
        if (status == 'Sent') {
            // Keep the generated date as-is, just update status
        }
        update opp;
    }

    /**
     * Delete a proposal file (ContentDocument).
     */
    @AuraEnabled
    public static void deleteProposalFile(String documentId) {
        ContentDocument doc = [SELECT Id FROM ContentDocument WHERE Id = :documentId LIMIT 1];
        delete doc;
    }

    /**
     * Parse a Scanifly JSON string and update Opportunity fields.
     * Used by both the LWC and the Apex trigger.
     */
    @AuraEnabled
    public static void parseScaniflyJson(String opportunityId, String jsonString) {
        Map<String, Object> data = (Map<String, Object>) JSON.deserializeUntyped(jsonString);

        Opportunity opp = new Opportunity(Id = opportunityId);

        if (data.containsKey('Actual System Size (kW)'))
            opp.System_Size_kW__c = toDecimal(data.get('Actual System Size (kW)'));
        if (data.containsKey('System Size (kW)') && opp.System_Size_kW__c == null)
            opp.System_Size_kW__c = toDecimal(data.get('System Size (kW)'));
        if (data.containsKey('Estimated Yearly Production (kWh)'))
            opp.Yearly_Production_kWh__c = toDecimal(data.get('Estimated Yearly Production (kWh)'));
        if (data.containsKey('Target Offset (%)'))
            opp.Offset_Percent__c = toDecimal(data.get('Target Offset (%)'));
        if (data.containsKey('Gross System Cost'))
            opp.Gross_Cost__c = toDecimal(data.get('Gross System Cost'));
        if (data.containsKey('Net System Cost'))
            opp.Net_Cost__c = toDecimal(data.get('Net System Cost'));
        if (data.containsKey('Total Incentives'))
            opp.Total_Incentives__c = toDecimal(data.get('Total Incentives'));
        if (data.containsKey('Monthly Loan Payment'))
            opp.Monthly_Payment__c = toDecimal(data.get('Monthly Loan Payment'));
        if (data.containsKey('25 Year Savings'))
            opp.Savings_25yr__c = toDecimal(data.get('25 Year Savings'));
        if (data.containsKey('ROI Percent (%)'))
            opp.ROI_Percent__c = toDecimal(data.get('ROI Percent (%)'));
        if (data.containsKey('Customer Name'))
            opp.Name = String.valueOf(data.get('Customer Name')) + ' — Solar Proposal';

        update opp;
    }

    // Helper: safely convert Object to Decimal
    private static Decimal toDecimal(Object val) {
        if (val == null) return null;
        if (val instanceof Decimal) return (Decimal) val;
        if (val instanceof Integer) return Decimal.valueOf((Integer) val);
        if (val instanceof Long) return Decimal.valueOf((Long) val);
        if (val instanceof Double) return Decimal.valueOf((Double) val);
        try {
            return Decimal.valueOf(String.valueOf(val).replaceAll('[^0-9.\\-]', ''));
        } catch (Exception e) {
            return null;
        }
    }

    /**
     * Wrapper class for proposal file metadata.
     */
    public class ProposalFile {
        @AuraEnabled public String documentId;
        @AuraEnabled public String versionId;
        @AuraEnabled public String title;
        @AuraEnabled public String fileExtension;
        @AuraEnabled public Integer fileSize;
        @AuraEnabled public DateTime createdDate;
        @AuraEnabled public Boolean isPdf;
        @AuraEnabled public Boolean isJson;
    }
}
