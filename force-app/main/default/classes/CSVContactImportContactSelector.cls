public with sharing class CSVContactImportContactSelector implements CSVContactImportIContactSelector {

    public List<Contact> selectByEmails(Set<String> emails) {
        if (emails.isEmpty()) {
            return new List<Contact>();
        }

        return [
            SELECT Id, Email
            FROM Contact
            WHERE Email IN :emails
            WITH USER_MODE
        ];
    }
}
