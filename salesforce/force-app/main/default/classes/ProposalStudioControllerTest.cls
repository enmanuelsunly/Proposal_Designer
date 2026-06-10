/**
 * ProposalStudioControllerTest
 * Test class for ProposalStudioController.
 * Required: 75% code coverage minimum for production deployment.
 */
@isTest
private class ProposalStudioControllerTest {

    @TestSetup
    static void setupTestData() {
        // Create a test Opportunity
        Account acc = new Account(Name = 'Test Solar Customer', How_did_you_hear_about_us__c = 'Referral');
        insert acc;

        Opportunity opp = new Opportunity(
            Name = 'Test Solar Proposal',
            AccountId = acc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            System_Size_kW__c = 12.4,
            Yearly_Production_kWh__c = 14200,
            Offset_Percent__c = 98,
            Gross_Cost__c = 32000,
            Net_Cost__c = 22400,
            Total_Incentives__c = 9600,
            Monthly_Payment__c = 142,
            Savings_25yr__c = 48000,
            ROI_Percent__c = 14.2,
            Aerial_Image_URL__c = 'https://example.com/aerial.png'
        );
        insert opp;
    }

    static Opportunity getTestOpp() {
        return [SELECT Id FROM Opportunity WHERE Name = 'Test Solar Proposal' LIMIT 1];
    }

    @isTest
    static void testSaveFilePdf() {
        Opportunity opp = getTestOpp();
        String base64 = EncodingUtil.base64Encode(Blob.valueOf('fake pdf content'));

        Test.startTest();
        String docId = ProposalStudioController.saveFile(
            opp.Id, base64, 'test_proposal.pdf', 'pdf'
        );
        Test.stopTest();

        System.assertNotEquals(null, docId, 'ContentDocumentId should be returned');

        // Verify Opportunity was updated
        Opportunity updated = [SELECT Proposal_Status__c, Proposal_Generated_Date__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals('Draft', updated.Proposal_Status__c);
        System.assertNotEquals(null, updated.Proposal_Generated_Date__c);
    }

    @isTest
    static void testSaveFileJson() {
        Opportunity opp = getTestOpp();
        String base64 = EncodingUtil.base64Encode(Blob.valueOf('{"pages":[]}'));

        Test.startTest();
        String docId = ProposalStudioController.saveFile(
            opp.Id, base64, 'test_project.json', 'json'
        );
        Test.stopTest();

        System.assertNotEquals(null, docId);
    }

    @isTest
    static void testGetProposalFiles() {
        Opportunity opp = getTestOpp();

        // Create a test file
        ContentVersion cv = new ContentVersion(
            Title = 'test_proposal.pdf',
            PathOnClient = 'test_proposal.pdf',
            VersionData = Blob.valueOf('fake pdf'),
            FirstPublishLocationId = opp.Id,
            Description = 'Sunly Proposal Studio — PDF'
        );
        insert cv;

        Test.startTest();
        List<ProposalStudioController.ProposalFile> files =
            ProposalStudioController.getProposalFiles(opp.Id);
        Test.stopTest();

        System.assert(files.size() > 0, 'Should find at least one proposal file');
        System.assertEquals(true, files[0].isPdf);
    }

    @isTest
    static void testGetAerialImageFromField() {
        Opportunity opp = getTestOpp();

        Test.startTest();
        String url = ProposalStudioController.getAerialImage(opp.Id);
        Test.stopTest();

        System.assertEquals('https://example.com/aerial.png', url);
    }

    @isTest
    static void testGetAerialImageFromFile() {
        // Create Opp without aerial URL
        Account acc = new Account(Name = 'No Aerial Account', How_did_you_hear_about_us__c = 'Referral');
        insert acc;
        Opportunity opp = new Opportunity(
            Name = 'No Aerial Opp', AccountId = acc.Id,
            StageName = 'Prospecting', CloseDate = Date.today().addDays(30)
        );
        insert opp;

        // Attach an image file
        ContentVersion cv = new ContentVersion(
            Title = 'aerial_design.png',
            PathOnClient = 'aerial_design.png',
            VersionData = Blob.valueOf('fake image'),
            FirstPublishLocationId = opp.Id
        );
        insert cv;

        Test.startTest();
        String result = ProposalStudioController.getAerialImage(opp.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Should find the attached image');
        System.assert(result.contains('/sfc/servlet.shepherd/'), 'Should return a download URL');
    }

    @isTest
    static void testGetSavedProject() {
        Opportunity opp = getTestOpp();

        // Save a project file
        ContentVersion cv = new ContentVersion(
            Title = 'test_project.json',
            PathOnClient = 'test_project.json',
            VersionData = Blob.valueOf('{"pages":[],"idCtr":0}'),
            FirstPublishLocationId = opp.Id,
            Description = 'Sunly Proposal Studio — JSON'
        );
        insert cv;

        Test.startTest();
        String json = ProposalStudioController.getSavedProject(opp.Id);
        Test.stopTest();

        System.assertNotEquals(null, json, 'Should return the saved project JSON');
        System.assert(json.contains('pages'), 'JSON should contain pages');
    }

    @isTest
    static void testGetSavedProjectEmpty() {
        Opportunity opp = getTestOpp();

        Test.startTest();
        String json = ProposalStudioController.getSavedProject(opp.Id);
        Test.stopTest();

        System.assertEquals(null, json, 'Should return null when no project saved');
    }

    @isTest
    static void testUpdateProposalStatus() {
        Opportunity opp = getTestOpp();

        Test.startTest();
        ProposalStudioController.updateProposalStatus(opp.Id, 'Sent');
        Test.stopTest();

        Opportunity updated = [SELECT Proposal_Status__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals('Sent', updated.Proposal_Status__c);
    }

    @isTest
    static void testParseScaniflyJson() {
        Opportunity opp = getTestOpp();

        String scaniflyJson = '{"Actual System Size (kW)": 15.6, "Estimated Yearly Production (kWh)": 18000, "Target Offset (%)": 105, "Gross System Cost": 40000, "Net System Cost": 28000, "Total Incentives": 12000, "Monthly Loan Payment": 185, "25 Year Savings": 62000, "ROI Percent (%)": 18.5, "Customer Name": "Jane Doe"}';

        Test.startTest();
        ProposalStudioController.parseScaniflyJson(opp.Id, scaniflyJson);
        Test.stopTest();

        Opportunity updated = [
            SELECT System_Size_kW__c, Yearly_Production_kWh__c, Gross_Cost__c, Total_Incentives__c
            FROM Opportunity WHERE Id = :opp.Id
        ];
        System.assertEquals(15.6, updated.System_Size_kW__c);
        System.assertEquals(18000, updated.Yearly_Production_kWh__c);
        System.assertEquals(40000, updated.Gross_Cost__c);
        System.assertEquals(12000, updated.Total_Incentives__c);
    }

    @isTest
    static void testDeleteProposalFile() {
        Opportunity opp = getTestOpp();

        ContentVersion cv = new ContentVersion(
            Title = 'to_delete.pdf',
            PathOnClient = 'to_delete.pdf',
            VersionData = Blob.valueOf('delete me'),
            FirstPublishLocationId = opp.Id,
            Description = 'Sunly Proposal Studio — PDF'
        );
        insert cv;

        ContentVersion inserted = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];

        Test.startTest();
        ProposalStudioController.deleteProposalFile(inserted.ContentDocumentId);
        Test.stopTest();

        List<ContentDocument> remaining = [SELECT Id FROM ContentDocument WHERE Id = :inserted.ContentDocumentId];
        System.assertEquals(0, remaining.size(), 'File should be deleted');
    }
}
