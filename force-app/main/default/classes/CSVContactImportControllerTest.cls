@IsTest
private class CSVContactImportControllerTest {

    private class MockContext {
        fflib_ApexMocks mocks;
        CSVContactImportIAccountSelector accountSelector;
        CSVContactImportICampaignSelector campaignSelector;
        CSVContactImportIContactSelector contactSelector;
        CSVContactImportICampaignMemberSelector campaignMemberSelector;
        FakeUnitOfWork unitOfWork;
        CSVContactImportService service;
    }

    private class FakeUnitOfWork implements CSVContactImportIUnitOfWork {
        List<Account> accountInserts = new List<Account>();
        List<Campaign> campaignInserts = new List<Campaign>();
        List<Contact> contactUpserts = new List<Contact>();
        List<CampaignMember> campaignMemberInserts = new List<CampaignMember>();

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
            for (Integer i = 0; i < accountInserts.size(); i++) {
                if (accountInserts[i].Id == null) {
                    accountInserts[i].Id = fakeId('001', i + 1);
                }
            }
        }

        public void commitCampaignInserts() {
            for (Integer i = 0; i < campaignInserts.size(); i++) {
                if (campaignInserts[i].Id == null) {
                    campaignInserts[i].Id = fakeId('701', i + 1);
                }
            }
        }

        public void commitContactUpserts() {
            for (Integer i = 0; i < contactUpserts.size(); i++) {
                if (contactUpserts[i].Id == null) {
                    contactUpserts[i].Id = fakeId('003', i + 1);
                }
            }
        }

        public void commitCampaignMemberInserts() {
            for (Integer i = 0; i < campaignMemberInserts.size(); i++) {
                if (campaignMemberInserts[i].Id == null) {
                    campaignMemberInserts[i].Id = fakeId('00v', i + 1);
                }
            }
        }
    }

    private static String buildCSV(List<List<String>> rows) {
        String header = 'Title,First Name,Last Name,Email Address,Mobile Number,Company Name,Campaign Name,Start Date,End Date,Type\n';
        List<String> lines = new List<String>();
        for (List<String> row : rows) {
            lines.add(String.join(row, ','));
        }
        return header + String.join(lines, '\n');
    }

    private static String csvDate(Integer daysFromToday) {
        return String.valueOf(Date.today().addDays(daysFromToday));
    }

    private static MockContext buildMockContext() {
        return buildMockContext(
            new List<Account>(),
            new List<Campaign>(),
            new List<Contact>(),
            new List<CampaignMember>()
        );
    }

    private static MockContext buildMockContext(
        List<Account> accounts,
        List<Campaign> campaigns,
        List<Contact> contacts,
        List<CampaignMember> campaignMembers
    ) {
        MockContext context = new MockContext();
        context.mocks = new fflib_ApexMocks();
        context.accountSelector = (CSVContactImportIAccountSelector) context.mocks.mock(CSVContactImportIAccountSelector.class);
        context.campaignSelector = (CSVContactImportICampaignSelector) context.mocks.mock(CSVContactImportICampaignSelector.class);
        context.contactSelector = (CSVContactImportIContactSelector) context.mocks.mock(CSVContactImportIContactSelector.class);
        context.campaignMemberSelector = (CSVContactImportICampaignMemberSelector) context.mocks.mock(
            CSVContactImportICampaignMemberSelector.class
        );
        context.unitOfWork = new FakeUnitOfWork();

        context.mocks.startStubbing();
        context.mocks.when(context.accountSelector.selectByNames((Set<String>) fflib_Match.anyObject())).thenReturn(accounts);
        context.mocks.when(context.campaignSelector.selectByNames((Set<String>) fflib_Match.anyObject())).thenReturn(campaigns);
        context.mocks.when(context.contactSelector.selectByEmails((Set<String>) fflib_Match.anyObject())).thenReturn(contacts);
        context.mocks.when(context.campaignMemberSelector.selectByContactIds((Set<Id>) fflib_Match.anyObject())).thenReturn(campaignMembers);
        context.mocks.stopStubbing();

        context.service = new CSVContactImportService(
            context.accountSelector,
            context.campaignSelector,
            context.contactSelector,
            context.campaignMemberSelector,
            context.unitOfWork
        );
        return context;
    }

    private static Id fakeId(String prefix, Integer seed) {
        return (Id) (prefix + String.valueOf(seed).leftPad(12, '0'));
    }

    @IsTest
    static void testHappyPath_createsContactCampaignAndMember() {
        MockContext context = buildMockContext();
        String csv = buildCSV(new List<List<String>>{
            new List<String>{ 'Mr.','John','Smith','john@example.com','0412345678','Acme Corp','Summer Conf',csvDate(10),csvDate(12),'Conference' }
        });

        Test.startTest();
        CSVContactImportController.ImportResult result = context.service.importContacts(csv);
        Test.stopTest();

        System.assert(result.success, result.message);
        System.assertEquals(1, result.created);
        System.assertEquals(0, result.updated);
        System.assertEquals(1, result.campaignsCreated);
        System.assertEquals(1, result.campaignsProcessed);
        System.assertEquals(1, result.campaignMembersAdded);
        System.assertEquals(0, result.rowErrors.size());

        System.assertEquals(1, context.unitOfWork.accountInserts.size());
        System.assertEquals('Acme Corp', context.unitOfWork.accountInserts[0].Name);

        System.assertEquals(1, context.unitOfWork.campaignInserts.size());
        System.assertEquals('Summer Conf', context.unitOfWork.campaignInserts[0].Name);
        System.assertEquals(Date.today().addDays(10), context.unitOfWork.campaignInserts[0].StartDate);
        System.assertEquals(Date.today().addDays(12), context.unitOfWork.campaignInserts[0].EndDate);
        System.assertEquals('Conference', context.unitOfWork.campaignInserts[0].Type);

        System.assertEquals(1, context.unitOfWork.contactUpserts.size());
        Contact contactRecord = context.unitOfWork.contactUpserts[0];
        System.assertEquals('Mr.', contactRecord.Salutation);
        System.assertEquals('John', contactRecord.FirstName);
        System.assertEquals('Smith', contactRecord.LastName);
        System.assertEquals('john@example.com', contactRecord.Email);
        System.assertEquals('0412345678', contactRecord.MobilePhone);
        System.assertEquals(context.unitOfWork.accountInserts[0].Id, contactRecord.AccountId);

        System.assertEquals(1, context.unitOfWork.campaignMemberInserts.size());
        System.assertEquals(contactRecord.Id, context.unitOfWork.campaignMemberInserts[0].ContactId);
        System.assertEquals(context.unitOfWork.campaignInserts[0].Id, context.unitOfWork.campaignMemberInserts[0].CampaignId);
        System.assertEquals('Responded', context.unitOfWork.campaignMemberInserts[0].Status);

        ((CSVContactImportIAccountSelector) context.mocks.verify(context.accountSelector, 1))
            .selectByNames((Set<String>) fflib_Match.anyObject());
        ((CSVContactImportICampaignSelector) context.mocks.verify(context.campaignSelector, 1))
            .selectByNames((Set<String>) fflib_Match.anyObject());
        ((CSVContactImportIContactSelector) context.mocks.verify(context.contactSelector, 1))
            .selectByEmails((Set<String>) fflib_Match.anyObject());
        ((CSVContactImportICampaignMemberSelector) context.mocks.verify(context.campaignMemberSelector, 1))
            .selectByContactIds((Set<Id>) fflib_Match.anyObject());
    }

    @IsTest
    static void testMultipleRowsMultipleCampaigns() {
        MockContext context = buildMockContext();
        String csv = buildCSV(new List<List<String>>{
            new List<String>{ 'Ms.','Alice','Brown','alice@example.com','0411111111','Alpha Ltd','Event A',csvDate(20),csvDate(21),'Webinar' },
            new List<String>{ 'Dr.','Bob','Jones','bob@example.com','0422222222','Beta Inc','Event B',csvDate(30),csvDate(31),'Seminar' },
            new List<String>{ '','Carol','Williams','carol@example.com','','Alpha Ltd','Event A',csvDate(20),csvDate(21),'Webinar' }
        });

        Test.startTest();
        CSVContactImportController.ImportResult result = context.service.importContacts(csv);
        Test.stopTest();

        System.assert(result.success, result.message);
        System.assertEquals(3, result.created);
        System.assertEquals(2, result.campaignsCreated, 'Two distinct campaigns');
        System.assertEquals(3, result.campaignMembersAdded);
        System.assertEquals(2, context.unitOfWork.accountInserts.size(), 'Alpha Ltd reused');
        System.assertEquals(2, context.unitOfWork.campaignInserts.size());
        System.assertEquals(3, context.unitOfWork.contactUpserts.size());
        System.assertEquals(3, context.unitOfWork.campaignMemberInserts.size());
    }

    @IsTest
    static void testDuplicateEmail_updatesExistingContact() {
        Contact existing = new Contact(
            Id = fakeId('003', 50),
            FirstName = 'Old',
            LastName = 'Name',
            Email = 'existing@example.com',
            AccountId = fakeId('001', 50)
        );
        MockContext context = buildMockContext(
            new List<Account>(),
            new List<Campaign>(),
            new List<Contact>{ existing },
            new List<CampaignMember>()
        );
        String csv = buildCSV(new List<List<String>>{
            new List<String>{ 'Mr.','New','Name','existing@example.com','0499999999','New Corp','Conf 2025',csvDate(40),csvDate(41),'Conference' }
        });

        Test.startTest();
        CSVContactImportController.ImportResult result = context.service.importContacts(csv);
        Test.stopTest();

        System.assert(result.success, result.message);
        System.assertEquals(0, result.created);
        System.assertEquals(1, result.updated);
        System.assertEquals(1, result.campaignMembersAdded);
        System.assertEquals(1, context.unitOfWork.contactUpserts.size());
        System.assertEquals(existing.Id, context.unitOfWork.contactUpserts[0].Id);
        System.assertEquals('New', context.unitOfWork.contactUpserts[0].FirstName);
        System.assertEquals('0499999999', context.unitOfWork.contactUpserts[0].MobilePhone);
    }

    @IsTest
    static void testRowWithNoCampaign_createsContactOnly() {
        MockContext context = buildMockContext();
        String csv = buildCSV(new List<List<String>>{
            new List<String>{ '','Jane','Doe','jane@example.com','','Solo Inc','','','','' }
        });

        Test.startTest();
        CSVContactImportController.ImportResult result = context.service.importContacts(csv);
        Test.stopTest();

        System.assert(result.success, result.message);
        System.assertEquals(1, result.created);
        System.assertEquals(0, result.campaignsCreated);
        System.assertEquals(0, result.campaignMembersAdded);
        System.assertEquals(1, context.unitOfWork.accountInserts.size());
        System.assertEquals(0, context.unitOfWork.campaignInserts.size());
        System.assertEquals(1, context.unitOfWork.contactUpserts.size());
        System.assertEquals(0, context.unitOfWork.campaignMemberInserts.size());
    }

    @IsTest
    static void testMissingLastName_skipsRow() {
        MockContext context = buildMockContext();
        String csv = buildCSV(new List<List<String>>{
            new List<String>{ 'Mr.','NoSurname','','no@example.com','','Corp','Event',csvDate(50),csvDate(51),'Other' },
            new List<String>{ '','Valid','Person','valid@example.com','','','','','','' }
        });

        Test.startTest();
        CSVContactImportController.ImportResult result = context.service.importContacts(csv);
        Test.stopTest();

        System.assert(result.success, result.message);
        System.assertEquals(1, result.created);
        System.assertEquals(1, result.rowErrors.size());
        System.assertEquals(1, context.unitOfWork.contactUpserts.size());
    }

    @IsTest
    static void testEmptyCSV_returnsEarlyWithMessage() {
        Test.startTest();
        CSVContactImportController.ImportResult result = CSVContactImportController.importContacts('');
        Test.stopTest();

        System.assertEquals(false, result.success);
        System.assertEquals(0, result.created);
        System.assertEquals('No data rows found in the CSV file.', result.message);
    }

    @IsTest
    static void testHeadersOnly_returnsNoRows() {
        MockContext context = buildMockContext();
        String csv = 'Title,First Name,Last Name,Email Address,Mobile Number,Company Name,Campaign Name,Start Date,End Date,Type\n';

        Test.startTest();
        CSVContactImportController.ImportResult result = context.service.importContacts(csv);
        Test.stopTest();

        System.assertEquals(false, result.success);
        System.assertEquals(0, result.created);
        System.assertEquals('No data rows found in the CSV file.', result.message);
    }

    @IsTest
    static void testQuotedFields_parsedCorrectly() {
        MockContext context = buildMockContext();
        String csv = 'Title,First Name,Last Name,Email Address,Mobile Number,Company Name,Campaign Name,Start Date,End Date,Type\n'
            + 'Ms.,Emma,Taylor,emma@example.com,0455555555,"Smith, Jones & Partners","Annual Gala, 2025","'
            + csvDate(60)
            + '","'
            + csvDate(61)
            + '","Other"\n';

        Test.startTest();
        CSVContactImportController.ImportResult result = context.service.importContacts(csv);
        Test.stopTest();

        System.assert(result.success, result.message);
        System.assertEquals(1, result.created);
        System.assertEquals('Smith, Jones & Partners', context.unitOfWork.accountInserts[0].Name);
        System.assertEquals('Annual Gala, 2025', context.unitOfWork.campaignInserts[0].Name);
    }

    @IsTest
    static void testAlternateHeaders_resolvedCorrectly() {
        MockContext context = buildMockContext();
        String csv = 'Salutation,Firstname,Surname,Email,Phone,Company,Event Name,Event Start,Event End,Event Type\n'
            + 'Dr.,David,Lee,david@example.com,0466666666,Lee Consulting,Tech Summit,'
            + csvDate(70)
            + ','
            + csvDate(72)
            + ',Conference\n';

        Test.startTest();
        CSVContactImportController.ImportResult result = context.service.importContacts(csv);
        Test.stopTest();

        System.assert(result.success, result.message);
        System.assertEquals(1, result.created);
        System.assertEquals('Dr.', context.unitOfWork.contactUpserts[0].Salutation);
        System.assertEquals('Tech Summit', context.unitOfWork.campaignInserts[0].Name);
    }

    @IsTest
    static void testExistingCampaignMember_notDuplicated() {
        Id campaignId = fakeId('701', 70);
        Id contactId = fakeId('003', 70);
        Campaign existingCampaign = new Campaign(Id = campaignId, Name = 'Existing Conf', IsActive = true);
        Contact existingContact = new Contact(Id = contactId, FirstName = 'Re', LastName = 'Member', Email = 'remem@example.com');
        CampaignMember existingMember = new CampaignMember(CampaignId = campaignId, ContactId = contactId, Status = 'Sent');
        MockContext context = buildMockContext(
            new List<Account>{ new Account(Id = fakeId('001', 70), Name = 'Dup Corp') },
            new List<Campaign>{ existingCampaign },
            new List<Contact>{ existingContact },
            new List<CampaignMember>{ existingMember }
        );
        String csv = buildCSV(new List<List<String>>{
            new List<String>{ '','Re','Member','remem@example.com','','Dup Corp','Existing Conf',csvDate(80),csvDate(81),'Conference' }
        });

        Test.startTest();
        CSVContactImportController.ImportResult result = context.service.importContacts(csv);
        Test.stopTest();

        System.assert(result.success, result.message);
        System.assertEquals(0, result.campaignMembersAdded, 'Should not duplicate CampaignMember');
        System.assertEquals(0, context.unitOfWork.campaignMemberInserts.size());
    }

    @IsTest
    static void testExistingCampaign_usedNotDuplicated() {
        Campaign existingCampaign = new Campaign(Id = fakeId('701', 80), Name = 'Pre-existing Event', IsActive = true, Type = 'Webinar');
        MockContext context = buildMockContext(
            new List<Account>(),
            new List<Campaign>{ existingCampaign },
            new List<Contact>(),
            new List<CampaignMember>()
        );
        String csv = buildCSV(new List<List<String>>{
            new List<String>{ '','Sam','Green','sam@example.com','','','Pre-existing Event',csvDate(90),csvDate(91),'Webinar' }
        });

        Test.startTest();
        CSVContactImportController.ImportResult result = context.service.importContacts(csv);
        Test.stopTest();

        System.assert(result.success, result.message);
        System.assertEquals(0, result.campaignsCreated, 'Existing campaign should not be re-created');
        System.assertEquals(1, result.campaignsProcessed);
        System.assertEquals(1, result.campaignMembersAdded);
        System.assertEquals(0, context.unitOfWork.campaignInserts.size());
        System.assertEquals(existingCampaign.Id, context.unitOfWork.campaignMemberInserts[0].CampaignId);
    }
}
