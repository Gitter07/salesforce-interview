public interface CSVContactImportIUnitOfWork {
    void registerNewAccounts(List<Account> records);
    void registerNewCampaigns(List<Campaign> records);
    void registerUpsertContacts(List<Contact> records);
    void registerNewCampaignMembers(List<CampaignMember> records);
    void commitAccountInserts();
    void commitCampaignInserts();
    void commitContactUpserts();
    void commitCampaignMemberInserts();
}
