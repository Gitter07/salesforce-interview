public with sharing class CSVContactImportController {

    /**
     * Main entry point called from the LWC.
     * Campaign details (name, start date, end date, type) are embedded in the CSV rows.
     * Each row may belong to a different campaign; contacts are linked as CampaignMembers
     * to whichever campaign is named in their row.
     *
     * @param csvContent Raw CSV string (read client-side).
     */
    @AuraEnabled
    public static ImportResult importContacts(String csvContent) {
        return new CSVContactImportService().importContacts(csvContent);
    }

    public class ImportResult {
        @AuraEnabled public Boolean      success              = false;
        @AuraEnabled public String       message              = '';
        @AuraEnabled public Integer      created              = 0;
        @AuraEnabled public Integer      updated              = 0;
        @AuraEnabled public Integer      campaignsProcessed   = 0;
        @AuraEnabled public Integer      campaignsCreated     = 0;
        @AuraEnabled public Integer      campaignMembersAdded = 0;
        @AuraEnabled public List<String> rowErrors            = new List<String>();
    }
}
