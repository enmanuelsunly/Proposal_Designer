/**
 * ScaniflyJsonTrigger
 * When a JSON file with "scanifly" or "ai_context" in the title is attached
 * to an Opportunity, automatically parse it and populate custom fields.
 */
trigger ScaniflyJsonTrigger on ContentDocumentLink (after insert) {
    Set<Id> contentDocIds = new Set<Id>();
    Map<Id, Id> docToOpportunity = new Map<Id, Id>();

    for (ContentDocumentLink cdl : Trigger.new) {
        // Only process if linked to an Opportunity
        String linkedEntityId = String.valueOf(cdl.LinkedEntityId);
        if (linkedEntityId.startsWith('006')) { // Opportunity prefix
            contentDocIds.add(cdl.ContentDocumentId);
            docToOpportunity.put(cdl.ContentDocumentId, cdl.LinkedEntityId);
        }
    }

    if (contentDocIds.isEmpty()) return;

    // Query the content documents to check file names
    List<ContentDocument> docs = [
        SELECT Id, Title, FileExtension, LatestPublishedVersionId
        FROM ContentDocument
        WHERE Id IN :contentDocIds
        AND FileExtension = 'json'
        AND (Title LIKE '%scanifly%' OR Title LIKE '%ai_context%'
             OR Title LIKE '%Scanifly%' OR Title LIKE '%AI_Context%')
    ];

    if (docs.isEmpty()) return;

    // Query the actual file content
    Set<Id> versionIds = new Set<Id>();
    Map<Id, Id> versionToOpp = new Map<Id, Id>();
    for (ContentDocument doc : docs) {
        versionIds.add(doc.LatestPublishedVersionId);
        versionToOpp.put(doc.LatestPublishedVersionId, docToOpportunity.get(doc.Id));
    }

    List<ContentVersion> versions = [
        SELECT Id, VersionData FROM ContentVersion WHERE Id IN :versionIds
    ];

    for (ContentVersion cv : versions) {
        Id oppId = versionToOpp.get(cv.Id);
        if (oppId == null) continue;

        try {
            String jsonString = cv.VersionData.toString();
            ProposalStudioController.parseScaniflyJson(oppId, jsonString);
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR,
                'ScaniflyJsonTrigger: Failed to parse JSON for Opportunity ' + oppId + ': ' + e.getMessage());
        }
    }
}
