public with sharing class CSVContactImportService {

    private static final Map<String, String> SALUTATION_MAP = new Map<String, String>{
        'mr'   => 'Mr.',
        'mr.'  => 'Mr.',
        'mrs'  => 'Mrs.',
        'mrs.' => 'Mrs.',
        'ms'   => 'Ms.',
        'ms.'  => 'Ms.',
        'dr'   => 'Dr.',
        'dr.'  => 'Dr.',
        'prof' => 'Prof.'
    };

    private CSVContactImportIAccountSelector accountSelector;
    private CSVContactImportICampaignSelector campaignSelector;
    private CSVContactImportIContactSelector contactSelector;
    private CSVContactImportICampaignMemberSelector campaignMemberSelector;
    private CSVContactImportIUnitOfWork unitOfWork;

    public CSVContactImportService() {
        this.accountSelector = new CSVContactImportAccountSelector();
        this.campaignSelector = new CSVContactImportCampaignSelector();
        this.contactSelector = new CSVContactImportContactSelector();
        this.campaignMemberSelector = new CSVContactImportCampaignMemberSelector();
        this.unitOfWork = new CSVContactImportUnitOfWork();
    }

    @TestVisible
    private CSVContactImportService(
        CSVContactImportIAccountSelector accountSelector,
        CSVContactImportICampaignSelector campaignSelector,
        CSVContactImportIContactSelector contactSelector,
        CSVContactImportICampaignMemberSelector campaignMemberSelector,
        CSVContactImportIUnitOfWork unitOfWork
    ) {
        this.accountSelector = accountSelector;
        this.campaignSelector = campaignSelector;
        this.contactSelector = contactSelector;
        this.campaignMemberSelector = campaignMemberSelector;
        this.unitOfWork = unitOfWork;
    }

    public CSVContactImportController.ImportResult importContacts(String csvContent) {
        CSVContactImportController.ImportResult result = new CSVContactImportController.ImportResult();

        try {
            List<Map<String, String>> rows = CSVContactImportParser.parse(csvContent);

            if (rows.isEmpty()) {
                result.message = 'No data rows found in the CSV file.';
                return result;
            }

            Set<String> companyNames = collectCompanyNames(rows);
            Set<String> emails = collectEmails(rows);

            Map<String, Id> accountIdByName = resolveAccounts(companyNames);
            Map<String, Id> campaignIdByName = resolveCampaigns(rows, result);
            Map<String, Contact> existingByEmail = selectExistingContactsByEmail(emails);

            List<Contact> contactsToUpsert = new List<Contact>();
            List<String> rowCampaignNames = new List<String>();
            buildContacts(rows, existingByEmail, accountIdByName, result, contactsToUpsert, rowCampaignNames);

            unitOfWork.registerUpsertContacts(contactsToUpsert);
            unitOfWork.commitContactUpserts();

            result.campaignMembersAdded = addCampaignMembersPerRow(
                contactsToUpsert,
                rowCampaignNames,
                campaignIdByName
            );

            result.success = true;
            result.message = String.format(
                'Import complete: {0} contact(s) created, {1} updated, {2} campaign(s) processed, {3} campaign member(s) added, {4} row error(s).',
                new List<Object>{
                    result.created, result.updated,
                    result.campaignsProcessed, result.campaignMembersAdded,
                    result.rowErrors.size()
                }
            );
        } catch (Exception e) {
            result.success = false;
            result.message = 'Import failed: ' + e.getMessage();
        }

        return result;
    }

    private Set<String> collectCompanyNames(List<Map<String, String>> rows) {
        Set<String> companyNames = new Set<String>();
        for (Map<String, String> row : rows) {
            String company = safeGet(row, 'company');
            if (!String.isBlank(company)) {
                companyNames.add(company);
            }
        }
        return companyNames;
    }

    private Set<String> collectEmails(List<Map<String, String>> rows) {
        Set<String> emails = new Set<String>();
        for (Map<String, String> row : rows) {
            String email = safeGet(row, 'email');
            if (!String.isBlank(email)) {
                emails.add(email.toLowerCase());
            }
        }
        return emails;
    }

    private Map<String, Id> resolveAccounts(Set<String> names) {
        Map<String, Id> idByName = new Map<String, Id>();
        if (names.isEmpty()) {
            return idByName;
        }

        for (Account accountRecord : accountSelector.selectByNames(names)) {
            idByName.put(accountRecord.Name, accountRecord.Id);
        }

        List<Account> accountsToInsert = new List<Account>();
        for (String name : names) {
            if (!idByName.containsKey(name)) {
                accountsToInsert.add(new Account(Name = name));
            }
        }

        unitOfWork.registerNewAccounts(accountsToInsert);
        unitOfWork.commitAccountInserts();

        for (Account accountRecord : accountsToInsert) {
            idByName.put(accountRecord.Name, accountRecord.Id);
        }

        return idByName;
    }

    private Map<String, Id> resolveCampaigns(
        List<Map<String, String>> rows,
        CSVContactImportController.ImportResult result
    ) {
        Map<String, Map<String, String>> campaignDataByName = collectCampaignDataByName(rows);
        if (campaignDataByName.isEmpty()) {
            return new Map<String, Id>();
        }

        Map<String, Id> idByName = new Map<String, Id>();
        for (Campaign campaignRecord : campaignSelector.selectByNames(campaignDataByName.keySet())) {
            idByName.put(campaignRecord.Name, campaignRecord.Id);
        }

        List<Campaign> campaignsToInsert = new List<Campaign>();
        for (String name : campaignDataByName.keySet()) {
            if (!idByName.containsKey(name)) {
                campaignsToInsert.add(buildCampaign(name, campaignDataByName.get(name)));
            }
        }

        unitOfWork.registerNewCampaigns(campaignsToInsert);
        unitOfWork.commitCampaignInserts();

        for (Campaign campaignRecord : campaignsToInsert) {
            idByName.put(campaignRecord.Name, campaignRecord.Id);
        }

        result.campaignsCreated += campaignsToInsert.size();
        result.campaignsProcessed = idByName.size();
        return idByName;
    }

    private Map<String, Map<String, String>> collectCampaignDataByName(List<Map<String, String>> rows) {
        Map<String, Map<String, String>> campaignDataByName = new Map<String, Map<String, String>>();
        for (Map<String, String> row : rows) {
            String name = safeGet(row, 'campaignname');
            if (!String.isBlank(name) && !campaignDataByName.containsKey(name)) {
                campaignDataByName.put(name, row);
            }
        }
        return campaignDataByName;
    }

    private Campaign buildCampaign(String name, Map<String, String> data) {
        Campaign campaignRecord = new Campaign(Name = name, IsActive = true);
        String startDate = safeGet(data, 'startdate');
        String endDate = safeGet(data, 'enddate');
        String campaignType = safeGet(data, 'campaigntype');

        try {
            if (!String.isBlank(startDate)) {
                campaignRecord.StartDate = Date.valueOf(startDate);
            }
        } catch (Exception e) {
        }

        try {
            if (!String.isBlank(endDate)) {
                campaignRecord.EndDate = Date.valueOf(endDate);
            }
        } catch (Exception e) {
        }

        if (!String.isBlank(campaignType)) {
            campaignRecord.Type = campaignType;
        }

        return campaignRecord;
    }

    private Map<String, Contact> selectExistingContactsByEmail(Set<String> emails) {
        Map<String, Contact> existingByEmail = new Map<String, Contact>();
        if (emails.isEmpty()) {
            return existingByEmail;
        }

        for (Contact contactRecord : contactSelector.selectByEmails(emails)) {
            existingByEmail.put(contactRecord.Email.toLowerCase(), contactRecord);
        }

        return existingByEmail;
    }

    private void buildContacts(
        List<Map<String, String>> rows,
        Map<String, Contact> existingByEmail,
        Map<String, Id> accountIdByName,
        CSVContactImportController.ImportResult result,
        List<Contact> contactsToUpsert,
        List<String> rowCampaignNames
    ) {
        for (Map<String, String> row : rows) {
            String lastName = safeGet(row, 'lastname');
            String firstName = safeGet(row, 'firstname');
            String email = safeGet(row, 'email');
            String title = safeGet(row, 'title');
            String mobile = safeGet(row, 'mobile');
            String company = safeGet(row, 'company');
            String campaign = safeGet(row, 'campaignname');

            if (String.isBlank(lastName)) {
                result.rowErrors.add('Skipped - Last Name is required. Row data: ' + row);
                continue;
            }

            Contact contactRecord = resolveContact(email, existingByEmail, result);
            contactRecord.LastName = lastName;
            contactRecord.FirstName = String.isBlank(firstName) ? null : firstName;
            contactRecord.Email = String.isBlank(email) ? null : email;
            contactRecord.MobilePhone = String.isBlank(mobile) ? null : mobile;
            contactRecord.Salutation = normalizeSalutation(title);

            if (!String.isBlank(company) && accountIdByName.containsKey(company)) {
                contactRecord.AccountId = accountIdByName.get(company);
            }

            contactsToUpsert.add(contactRecord);
            rowCampaignNames.add(campaign);
        }
    }

    private Contact resolveContact(
        String email,
        Map<String, Contact> existingByEmail,
        CSVContactImportController.ImportResult result
    ) {
        if (!String.isBlank(email) && existingByEmail.containsKey(email.toLowerCase())) {
            result.updated++;
            return existingByEmail.get(email.toLowerCase());
        }

        result.created++;
        return new Contact();
    }

    private String normalizeSalutation(String title) {
        if (String.isBlank(title)) {
            return null;
        }

        String key = title.toLowerCase();
        return SALUTATION_MAP.containsKey(key) ? SALUTATION_MAP.get(key) : null;
    }

    private Integer addCampaignMembersPerRow(
        List<Contact> contacts,
        List<String> campaignNames,
        Map<String, Id> campaignIdByName
    ) {
        Map<Id, Set<Id>> campaignIdsByContactId = new Map<Id, Set<Id>>();

        for (Integer i = 0; i < contacts.size(); i++) {
            String campaignName = campaignNames[i];
            if (
                !String.isBlank(campaignName) &&
                campaignIdByName.containsKey(campaignName) &&
                contacts[i].Id != null
            ) {
                Id contactId = contacts[i].Id;
                if (!campaignIdsByContactId.containsKey(contactId)) {
                    campaignIdsByContactId.put(contactId, new Set<Id>());
                }
                campaignIdsByContactId.get(contactId).add(campaignIdByName.get(campaignName));
            }
        }

        if (campaignIdsByContactId.isEmpty()) {
            return 0;
        }

        Set<String> existingKeys = new Set<String>();
        for (CampaignMember campaignMember : campaignMemberSelector.selectByContactIds(campaignIdsByContactId.keySet())) {
            existingKeys.add(buildCampaignMemberKey(campaignMember.ContactId, campaignMember.CampaignId));
        }

        List<CampaignMember> membersToInsert = new List<CampaignMember>();
        for (Id contactId : campaignIdsByContactId.keySet()) {
            for (Id campaignId : campaignIdsByContactId.get(contactId)) {
                String key = buildCampaignMemberKey(contactId, campaignId);
                if (!existingKeys.contains(key)) {
                    existingKeys.add(key);
                    membersToInsert.add(new CampaignMember(
                        ContactId = contactId,
                        CampaignId = campaignId,
                        Status = 'Responded'
                    ));
                }
            }
        }

        unitOfWork.registerNewCampaignMembers(membersToInsert);
        unitOfWork.commitCampaignMemberInserts();
        return membersToInsert.size();
    }

    private String buildCampaignMemberKey(Id contactId, Id campaignId) {
        return String.valueOf(contactId) + '_' + String.valueOf(campaignId);
    }

    private String safeGet(Map<String, String> row, String key) {
        String val = row.get(key);
        return String.isBlank(val) ? '' : val.trim();
    }
}
