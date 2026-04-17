public interface CSVContactImportIContactSelector {
    List<Contact> selectByEmails(Set<String> emails);
}
