public with sharing class CSVContactImportCampaignSelector implements CSVContactImportICampaignSelector {

    public List<Campaign> selectByNames(Set<String> names) {
        if (names.isEmpty()) {
            return new List<Campaign>();
        }

        return [
            SELECT Id, Name
            FROM Campaign
            WHERE Name IN :names
            WITH USER_MODE
        ];
    }
}
