public with sharing class CSVContactImportParser {

    private static final Map<String, String> HEADER_ALIAS_MAP = new Map<String, String>{
        'title'           => 'title',
        'salutation'      => 'title',
        'first name'      => 'firstname',
        'firstname'       => 'firstname',
        'last name'       => 'lastname',
        'lastname'        => 'lastname',
        'surname'         => 'lastname',
        'email address'   => 'email',
        'email'           => 'email',
        'mobile number'   => 'mobile',
        'mobile'          => 'mobile',
        'phone'           => 'mobile',
        'company name'    => 'company',
        'company'         => 'company',
        'organisation'    => 'company',
        'organization'    => 'company',
        'campaign name'   => 'campaignname',
        'campaign'        => 'campaignname',
        'event name'      => 'campaignname',
        'event'           => 'campaignname',
        'start date'      => 'startdate',
        'event start'     => 'startdate',
        'campaign start'  => 'startdate',
        'end date'        => 'enddate',
        'event end'       => 'enddate',
        'campaign end'    => 'enddate',
        'type'            => 'campaigntype',
        'campaign type'   => 'campaigntype',
        'event type'      => 'campaigntype'
    };

    /**
     * Parses a CSV string into maps keyed by normalised canonical field names.
     * Handles quoted fields and Windows/Mac/Unix line endings.
     */
    public static List<Map<String, String>> parse(String csv) {
        List<Map<String, String>> records = new List<Map<String, String>>();
        if (String.isBlank(csv)) {
            return records;
        }

        csv = csv.replace('\r\n', '\n').replace('\r', '\n');
        List<String> lines = csv.split('\n');
        if (lines.size() < 2) {
            return records;
        }

        List<String> canonicalHeaders = canonicaliseHeaders(splitCSVLine(lines[0]));
        for (Integer i = 1; i < lines.size(); i++) {
            String line = lines[i].trim();
            if (String.isBlank(line)) {
                continue;
            }

            List<String> values = splitCSVLine(line);
            Map<String, String> row = new Map<String, String>();
            for (Integer j = 0; j < canonicalHeaders.size(); j++) {
                row.put(canonicalHeaders[j], j < values.size() ? values[j].trim() : '');
            }
            records.add(row);
        }

        return records;
    }

    private static List<String> canonicaliseHeaders(List<String> rawHeaders) {
        List<String> canonicalHeaders = new List<String>();
        for (String header : rawHeaders) {
            String normalised = header.trim().toLowerCase();
            canonicalHeaders.add(
                HEADER_ALIAS_MAP.containsKey(normalised) ? HEADER_ALIAS_MAP.get(normalised) : normalised
            );
        }
        return canonicalHeaders;
    }

    @TestVisible
    private static List<String> splitCSVLine(String line) {
        List<String> fields = new List<String>();
        String field = '';
        Boolean inQuotes = false;

        for (Integer i = 0; i < line.length(); i++) {
            String ch = line.substring(i, i + 1);
            if (ch == '"') {
                if (inQuotes && i + 1 < line.length() && line.substring(i + 1, i + 2) == '"') {
                    field += '"';
                    i++;
                } else {
                    inQuotes = !inQuotes;
                }
            } else if (ch == ',' && !inQuotes) {
                fields.add(field);
                field = '';
            } else {
                field += ch;
            }
        }

        fields.add(field);
        return fields;
    }
}
