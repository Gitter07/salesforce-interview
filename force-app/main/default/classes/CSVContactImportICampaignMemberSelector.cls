public interface CSVContactImportICampaignMemberSelector {
    List<CampaignMember> selectByContactIds(Set<Id> contactIds);
}
