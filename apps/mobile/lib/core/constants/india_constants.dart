/// Indian states & union territories (sorted alphabetically) and default +91 phone helpers.
const List<String> kIndianStates = <String>[
  'Andaman and Nicobar Islands',
  'Andhra Pradesh',
  'Arunachal Pradesh',
  'Assam',
  'Bihar',
  'Chandigarh',
  'Chhattisgarh',
  'Dadra and Nagar Haveli and Daman and Diu',
  'Delhi',
  'Goa',
  'Gujarat',
  'Haryana',
  'Himachal Pradesh',
  'Jammu and Kashmir',
  'Jharkhand',
  'Karnataka',
  'Kerala',
  'Ladakh',
  'Lakshadweep',
  'Madhya Pradesh',
  'Maharashtra',
  'Manipur',
  'Meghalaya',
  'Mizoram',
  'Nagaland',
  'Odisha',
  'Puducherry',
  'Punjab',
  'Rajasthan',
  'Sikkim',
  'Tamil Nadu',
  'Telangana',
  'Tripura',
  'Uttar Pradesh',
  'Uttarakhand',
  'West Bengal',
];

const String kDefaultIndiaPhonePrefix = '+91 ';

/// Pre-fills a phone TextEditingController with "+91 " by default.
String initialIndiaPhoneText([String? existing]) {
  final trimmed = (existing ?? '').trim();
  if (trimmed.isEmpty) return kDefaultIndiaPhonePrefix;
  final digits = trimmed.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty || digits == '91') return kDefaultIndiaPhonePrefix;
  if (digits.length == 10) return '+91 $digits';
  if (digits.length == 12 && digits.startsWith('91')) {
    return '+91 ${digits.substring(2)}';
  }
  return trimmed.startsWith('+') ? trimmed : '+91 $trimmed';
}

/// Normalizes a phone input value before sending to the backend.
/// Returns empty string when only "+91" was left with no subscriber digits.
String normalizeIndiaPhoneForSave(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final digits = trimmed.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty || (trimmed.startsWith('+') && digits == '91')) {
    return '';
  }
  if (digits.length == 10) return '+91 $digits';
  if (digits.length == 12 && digits.startsWith('91')) {
    return '+91 ${digits.substring(2)}';
  }
  return trimmed.startsWith('+') ? trimmed : '+91 $digits';
}
