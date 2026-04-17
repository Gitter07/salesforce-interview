public with sharing class CSVContactImportAccountSelector implements CSVContactImportIAccountSelector {

    public List<Account> selectByNames(Set<String> names) {
        if (names.isEmpty()) {
            return new List<Account>();
        }

        return [
            SELECT Id, Name
            FROM Account
            WHERE Name IN :names
            WITH USER_MODE
        ];
    }
}
