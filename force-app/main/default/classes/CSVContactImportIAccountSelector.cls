public interface CSVContactImportIAccountSelector {
    List<Account> selectByNames(Set<String> names);
}
