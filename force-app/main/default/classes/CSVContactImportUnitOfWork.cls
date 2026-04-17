public with sharing class CSVContactImportUnitOfWork implements CSVContactImportIUnitOfWork {

    private List<Account> accountInserts = new List<Account>();
    private List<Campaign> campaignInserts = new List<Campaign>();
    private List<Contact> contactUpserts = new List<Contact>();
    private List<CampaignMember> campaignMemberInserts = new List<CampaignMember>();

    public void registerNewAccounts(List<Account> records) {
        accountInserts.addAll(records);
    }

    public void registerNewCampaigns(List<Campaign> records) {
        campaignInserts.addAll(records);
    }

    public void registerUpsertContacts(List<Contact> records) {
        contactUpserts.addAll(records);
    }

    public void registerNewCampaignMembers(List<CampaignMember> records) {
        campaignMemberInserts.addAll(records);
    }

    public void commitAccountInserts() {
        if (!accountInserts.isEmpty()) {
            insert as user accountInserts;
            accountInserts.clear();
        }
    }

    public void commitCampaignInserts() {
        if (!campaignInserts.isEmpty()) {
            insert as user campaignInserts;
            campaignInserts.clear();
        }
    }

    public void commitContactUpserts() {
        if (!contactUpserts.isEmpty()) {
            upsert as user contactUpserts;
            contactUpserts.clear();
        }
    }

    public void commitCampaignMemberInserts() {
        if (!campaignMemberInserts.isEmpty()) {
            insert as user campaignMemberInserts;
            campaignMemberInserts.clear();
        }
    }
}
