public with sharing class CSVContactImportCampaignMemberSelector implements CSVContactImportICampaignMemberSelector {

    public List<CampaignMember> selectByContactIds(Set<Id> contactIds) {
        if (contactIds.isEmpty()) {
            return new List<CampaignMember>();
        }

        return [
            SELECT ContactId, CampaignId
            FROM CampaignMember
            WHERE ContactId IN :contactIds
            WITH USER_MODE
        ];
    }
}
