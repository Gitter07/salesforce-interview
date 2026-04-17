public interface CSVContactImportICampaignSelector {
    List<Campaign> selectByNames(Set<String> names);
}
