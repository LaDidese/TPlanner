/// Dati di riferimento per i moduli: fusi orari e valute più comuni.
///
/// Per ora è un elenco fisso. Più avanti si potrà usare l'elenco completo
/// dei fusi IANA e delle valute ISO 4217.
library;

/// Fuso orario predefinito per un nuovo viaggio.
const defaultTimeZone = 'Europe/Rome';

/// Valuta predefinita per un nuovo viaggio.
const defaultCurrency = 'EUR';

/// Fusi orari IANA più usati per i viaggi.
const commonTimeZones = <String>[
  'Europe/Rome',
  'Europe/London',
  'Europe/Lisbon',
  'Europe/Paris',
  'Europe/Berlin',
  'Europe/Madrid',
  'Europe/Athens',
  'Europe/Istanbul',
  'Africa/Cairo',
  'Africa/Johannesburg',
  'Asia/Dubai',
  'Asia/Kolkata',
  'Asia/Bangkok',
  'Asia/Singapore',
  'Asia/Hong_Kong',
  'Asia/Shanghai',
  'Asia/Seoul',
  'Asia/Tokyo',
  'Australia/Perth',
  'Australia/Sydney',
  'Pacific/Auckland',
  'Pacific/Honolulu',
  'America/Los_Angeles',
  'America/Denver',
  'America/Chicago',
  'America/New_York',
  'America/Mexico_City',
  'America/Sao_Paulo',
  'America/Buenos_Aires',
  'UTC',
];

/// Valute ISO 4217 più usate per i viaggi.
const commonCurrencies = <String>[
  'EUR',
  'USD',
  'GBP',
  'CHF',
  'JPY',
  'CNY',
  'KRW',
  'THB',
  'SGD',
  'HKD',
  'INR',
  'AED',
  'TRY',
  'EGP',
  'ZAR',
  'AUD',
  'NZD',
  'CAD',
  'MXN',
  'BRL',
  'ARS',
];
