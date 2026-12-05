import '../models/account_model.dart';

class BrandSpec {
  const BrandSpec({
    required this.key,
    required this.name,
    required this.hexColor,
    required this.defaultCategory,
    this.defaultKind = AccountKind.general,
    required this.keywords,
    this.svgBody,
    this.shortMark,
  });

  final String key;
  final String name;
  final int hexColor;
  final AccountCategory defaultCategory;
  final AccountKind defaultKind;
  final List<String> keywords;

  /// Clean inner SVG elements inside a `0 0 24 24` viewBox, rendered crisp offline.
  final String? svgBody;

  /// Crisp 2-3 char vector typographic mark when a brand uses a wordmark (e.g. BCA, BRI, OVO).
  final String? shortMark;

  String? get fullSvg {
    if (svgBody == null) return null;
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">$svgBody</svg>';
  }
}

/// 100% Offline Vector Brand Logo Catalog (zero external favicon leaks).
/// Covers global consumer accounts, developer/cloud API providers, and Indonesian services.
class BrandCatalog {
  static const List<BrandSpec> all = <BrandSpec>[
    // --- Email & Core Identities ---
    BrandSpec(
      key: 'google',
      name: 'Google',
      hexColor: 0xFF4285F4,
      defaultCategory: AccountCategory.email,
      keywords: <String>['google', 'gmail', 'accounts.google.com', 'youtube'],
      svgBody:
          '<path fill="#4285F4" d="M21.6 12.23c0-.71-.06-1.4-.18-2.05H12v3.88h5.38a4.6 4.6 0 0 1-2 3.02v2.5h3.24c1.89-1.74 2.98-4.3 2.98-7.35z"/>'
          '<path fill="#34A853" d="M12 22c2.7 0 4.96-.9 6.62-2.42l-3.24-2.5c-.9.6-2.04.96-3.38.96-2.6 0-4.8-1.76-5.59-4.12H3.07v2.58A9.99 9.99 0 0 0 12 22z"/>'
          '<path fill="#FBBC05" d="M6.41 13.92a5.98 5.98 0 0 1 0-3.84V7.5H3.07a9.99 9.99 0 0 0 0 9l3.34-2.58z"/>'
          '<path fill="#EA4335" d="M12 5.96c1.47 0 2.79.5 3.82 1.5l2.87-2.87C16.95 2.98 14.7 2 12 2A9.99 9.99 0 0 0 3.07 7.5l3.34 2.58C7.2 7.72 9.4 5.96 12 5.96z"/>',
    ),
    BrandSpec(
      key: 'microsoft',
      name: 'Microsoft',
      hexColor: 0xFF0078D4,
      defaultCategory: AccountCategory.email,
      keywords: <String>['microsoft', 'outlook', 'hotmail', 'live.com', 'office', 'azure'],
      svgBody:
          '<rect x="3" y="3" width="8.5" height="8.5" fill="#F25022"/>'
          '<rect x="12.5" y="3" width="8.5" height="8.5" fill="#7FBA00"/>'
          '<rect x="3" y="12.5" width="8.5" height="8.5" fill="#00A4EF"/>'
          '<rect x="12.5" y="12.5" width="8.5" height="8.5" fill="#FFB900"/>',
    ),
    BrandSpec(
      key: 'apple',
      name: 'Apple',
      hexColor: 0xFF1D1D1F,
      defaultCategory: AccountCategory.email,
      keywords: <String>['apple', 'icloud', 'appleid'],
      svgBody:
          '<path fill="#FFFFFF" d="M16.36 12.64c.02 2.26 1.98 3.01 2 3.02-.02.05-.31 1.07-1.03 2.12-.62.91-1.27 1.81-2.29 1.83-.99.02-1.32-.59-2.46-.59-1.14 0-1.5.57-2.44.61-.98.04-1.73-.98-2.36-1.88-1.28-1.85-2.26-5.23-.94-7.52.65-1.14 1.82-1.86 3.09-1.88.96-.02 1.87.65 2.46.65.59 0 1.7-.8 2.86-.68.49.02 1.85.2 2.73 1.48-.07.04-1.63.95-1.62 2.84zM14.5 6.9c.52-.63.87-1.51.77-2.4-.75.03-1.66.5-2.2 1.13-.48.55-.9 1.45-.79 2.31.84.06 1.7-.42 2.22-1.04z"/>',
    ),
    BrandSpec(
      key: 'proton',
      name: 'Proton',
      hexColor: 0xFF6D4AFF,
      defaultCategory: AccountCategory.email,
      keywords: <String>['proton', 'protonmail', 'proton.me'],
      svgBody:
          '<path fill="#FFFFFF" d="M6 4h6.8a5.2 5.2 0 0 1 0 10.4H9.6V20H6V4zm3.6 3.2v4h3.2a2 2 0 1 0 0-4H9.6z"/>',
    ),

    // --- Social & Messaging ---
    BrandSpec(
      key: 'facebook',
      name: 'Facebook',
      hexColor: 0xFF1877F2,
      defaultCategory: AccountCategory.social,
      keywords: <String>['facebook', 'fb.com', 'meta'],
      svgBody:
          '<path fill="#FFFFFF" d="M14.5 13.2h2.4l.4-2.8h-2.8V8.6c0-.8.4-1.6 1.7-1.6H17V4.5s-1.1-.2-2.2-.2c-2.3 0-3.8 1.4-3.8 3.9v2.2H8.5v2.8H11V20h3.5v-6.8z"/>',
    ),
    BrandSpec(
      key: 'instagram',
      name: 'Instagram',
      hexColor: 0xFFE1306C,
      defaultCategory: AccountCategory.social,
      keywords: <String>['instagram', 'ig', 'threads'],
      svgBody:
          '<rect x="4" y="4" width="16" height="16" rx="4.5" fill="none" stroke="#FFFFFF" stroke-width="2"/>'
          '<circle cx="12" cy="12" r="3.6" fill="none" stroke="#FFFFFF" stroke-width="2"/>'
          '<circle cx="16.6" cy="7.4" r="1.1" fill="#FFFFFF"/>',
    ),
    BrandSpec(
      key: 'x',
      name: 'X (Twitter)',
      hexColor: 0xFF14171A,
      defaultCategory: AccountCategory.social,
      keywords: <String>['x.com', 'twitter', 'tweet'],
      svgBody:
          '<path fill="#FFFFFF" d="M17.53 4h2.6l-5.69 6.5L21.14 20h-5.24l-4.1-5.37L7.1 20H4.5l6.08-6.95L4.18 4h5.38l3.71 4.9L17.53 4zm-.91 14.44h1.44L8.75 5.48H7.2l9.42 12.96z"/>',
    ),
    BrandSpec(
      key: 'tiktok',
      name: 'TikTok',
      hexColor: 0xFF161823,
      defaultCategory: AccountCategory.social,
      keywords: <String>['tiktok'],
      svgBody:
          '<path fill="#FFFFFF" d="M15.8 4c.4 1.9 1.7 3.3 3.6 3.6v2.6a6.4 6.4 0 0 1-3.5-1.1v5.3a5.4 5.4 0 1 1-4.7-5.3v2.7a2.7 2.7 0 1 0 2 2.6V4h2.6z"/>',
    ),
    BrandSpec(
      key: 'whatsapp',
      name: 'WhatsApp',
      hexColor: 0xFF25D366,
      defaultCategory: AccountCategory.social,
      keywords: <String>['whatsapp', 'wa'],
      svgBody:
          '<path fill="#FFFFFF" d="M12 4a8 8 0 0 0-6.9 12l-1 3.7 3.8-1A8 8 0 1 0 12 4zm4.4 11.3c-.2.5-1.1 1-1.5 1.1-.4.1-.9.1-1.5-.1-.4-.1-.9-.3-1.6-.6a10.4 10.4 0 0 1-3.6-3.2c-.3-.4-.9-1.2-.9-2.2 0-1 .5-1.5.7-1.7.2-.2.5-.3.7-.3h.5c.2 0 .4 0 .5.4l.7 1.7c.1.2.1.3 0 .5l-.4.5c-.1.1-.3.3-.1.6.2.3.8 1.3 1.7 2.1 1.2 1 2.1 1.3 2.4 1.5.3.1.5.1.6-.1l.6-.8c.2-.2.4-.2.6-.1l1.6.8c.2.1.4.2.4.4 0 .2 0 .7-.2 1.2z"/>',
    ),
    BrandSpec(
      key: 'telegram',
      name: 'Telegram',
      hexColor: 0xFF229ED9,
      defaultCategory: AccountCategory.social,
      keywords: <String>['telegram', 't.me'],
      svgBody:
          '<path fill="#FFFFFF" d="M19.8 5.3 4.3 11.3c-1 .4-1 1-.2 1.3l4 1.2 9.2-5.8c.4-.3.8-.1.5.2l-7.5 6.8-.3 4.1c.4 0 .6-.2.9-.4l2-1.9 4.1 3c.8.4 1.3.2 1.5-.7l2.6-12.4c.3-1-.4-1.5-1.3-1.4z"/>',
    ),
    BrandSpec(
      key: 'discord',
      name: 'Discord',
      hexColor: 0xFF5865F2,
      defaultCategory: AccountCategory.social,
      keywords: <String>['discord'],
      svgBody:
          '<path fill="#FFFFFF" d="M18.9 6.4A14.5 14.5 0 0 0 15.3 5l-.4.9a13.3 13.3 0 0 0-5.8 0L8.7 5a14.5 14.5 0 0 0-3.6 1.4C2.8 9.8 2.2 13.1 2.5 16.4A14.7 14.7 0 0 0 7 18.7l.9-1.5c-.5-.2-1-.4-1.5-.7l.4-.3a10.4 10.4 0 0 0 10.4 0l.4.3c-.5.3-1 .5-1.5.7l.9 1.5a14.7 14.7 0 0 0 4.5-2.3c.4-3.8-.6-7.1-2.6-10zM9.2 14.4c-.9 0-1.6-.8-1.6-1.8s.7-1.8 1.6-1.8 1.6.8 1.6 1.8-.7 1.8-1.6 1.8zm5.6 0c-.9 0-1.6-.8-1.6-1.8s.7-1.8 1.6-1.8 1.6.8 1.6 1.8-.7 1.8-1.6 1.8z"/>',
    ),
    BrandSpec(
      key: 'linkedin',
      name: 'LinkedIn',
      hexColor: 0xFF0A66C2,
      defaultCategory: AccountCategory.work,
      keywords: <String>['linkedin'],
      svgBody:
          '<path fill="#FFFFFF" d="M6.8 8.5a1.8 1.8 0 1 1 0-3.6 1.8 1.8 0 0 1 0 3.6zM5.3 10h3v9h-3v-9zm4.9 0h2.9v1.2h.1c.4-.8 1.4-1.5 2.9-1.5 3.1 0 3.7 2 3.7 4.7V19h-3v-4.1c0-1 0-2.2-1.4-2.2s-1.6 1.1-1.6 2.1V19h-3v-9z"/>',
    ),
    BrandSpec(
      key: 'reddit',
      name: 'Reddit',
      hexColor: 0xFFFF4500,
      defaultCategory: AccountCategory.social,
      keywords: <String>['reddit'],
      svgBody:
          '<circle cx="12" cy="13.2" r="6" fill="#FFFFFF"/>'
          '<circle cx="9.8" cy="12.6" r="1.1" fill="#FF4500"/>'
          '<circle cx="14.2" cy="12.6" r="1.1" fill="#FF4500"/>'
          '<path d="M9.6 15.4c1.3.9 3.5.9 4.8 0" stroke="#FF4500" stroke-width="1.4" fill="none" stroke-linecap="round"/>'
          '<path d="M12 7.2 13.4 4l2.8.6" stroke="#FFFFFF" stroke-width="1.5" fill="none" stroke-linecap="round"/>',
    ),

    // --- Developer, Cloud & API Key Providers ---
    BrandSpec(
      key: 'github',
      name: 'GitHub',
      hexColor: 0xFF24292F,
      defaultCategory: AccountCategory.developer,
      keywords: <String>['github', 'gh', 'pat'],
      svgBody:
          '<path fill="#FFFFFF" d="M12 3a9 9 0 0 0-2.85 17.54c.45.08.62-.2.62-.44v-1.54c-2.5.54-3.03-1.2-3.03-1.2-.41-1.04-1-1.32-1-1.32-.82-.56.06-.55.06-.55.9.06 1.38.93 1.38.93.8 1.38 2.11.98 2.63.75.08-.58.31-.98.57-1.2-2-.23-4.1-1-4.1-4.45 0-.98.35-1.78.93-2.41-.1-.23-.4-1.15.09-2.39 0 0 .75-.24 2.47.92a8.6 8.6 0 0 1 4.5 0c1.72-1.16 2.47-.92 2.47-.92.49 1.24.19 2.16.09 2.39.58.63.93 1.43.93 2.41 0 3.46-2.1 4.22-4.11 4.44.32.28.61.83.61 1.67v2.47c0 .24.16.53.62.44A9 9 0 0 0 12 3z"/>',
    ),
    BrandSpec(
      key: 'gitlab',
      name: 'GitLab',
      hexColor: 0xFFFC6D26,
      defaultCategory: AccountCategory.developer,
      keywords: <String>['gitlab'],
      svgBody:
          '<path fill="#FFFFFF" d="m12 19.5 3.3-10.2H8.7L12 19.5zm-7.5-10.2L3.5 12.4c-.2.5 0 1.1.5 1.4L12 19.5 4.5 9.3zm4.2 0H4.5L6.3 3.8c.2-.6 1-.6 1.2 0l1.2 5.5zm10.8 0 1 3.1c.2.5 0 1.1-.5 1.4L12 19.5l7.5-10.2zm-4.2 0h4.2l-1.8-5.5c-.2-.6-1-.6-1.2 0l-1.2 5.5z"/>',
    ),
    BrandSpec(
      key: 'openai',
      name: 'OpenAI',
      hexColor: 0xFF10A37F,
      defaultCategory: AccountCategory.developer,
      defaultKind: AccountKind.apiKey,
      keywords: <String>['openai', 'chatgpt', 'gpt'],
      svgBody:
          '<circle cx="12" cy="12" r="5.5" fill="none" stroke="#FFFFFF" stroke-width="2"/>'
          '<path d="M12 3.5v4M19.4 7.7l-3.5 2M19.4 16.3l-3.5-2M12 20.5v-4M4.6 16.3l3.5-2M4.6 7.7l3.5 2" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>',
    ),
    BrandSpec(
      key: 'gemini',
      name: 'Gemini / Google AI',
      hexColor: 0xFF1A73E8,
      defaultCategory: AccountCategory.developer,
      defaultKind: AccountKind.apiKey,
      keywords: <String>['gemini', 'aistudio', 'vertex', 'gcp', 'google cloud'],
      svgBody:
          '<path fill="#FFFFFF" d="M12 3c.6 4.6 4.4 8.4 9 9-4.6.6-8.4 4.4-9 9-.6-4.6-4.4-8.4-9-9 4.6-.6 8.4-4.4 9-9z"/>',
    ),
    BrandSpec(
      key: 'anthropic',
      name: 'Anthropic / Claude',
      hexColor: 0xFFD97757,
      defaultCategory: AccountCategory.developer,
      defaultKind: AccountKind.apiKey,
      keywords: <String>['anthropic', 'claude'],
      svgBody:
          '<path fill="#FFFFFF" d="M14.1 5h2.4L21 19h-2.5l-3.2-10.3L12.1 19H9.7l4.4-14zM7.5 5h2.5l4.4 14h-2.5l-.9-3H5.5l-.9 3H2.1L7.5 5zm.8 3.6L6.3 13.8h3.9L8.3 8.6z"/>',
    ),
    BrandSpec(
      key: 'supabase',
      name: 'Supabase',
      hexColor: 0xFF1C8656,
      defaultCategory: AccountCategory.developer,
      defaultKind: AccountKind.apiKey,
      keywords: <String>['supabase'],
      svgBody:
          '<path fill="#FFFFFF" d="M13.2 20.4c-.5.6-1.5.3-1.5-.5V13h6.6c.8 0 1.3.9.8 1.5l-5.9 5.9zM10.8 3.6c.5-.6 1.5-.3 1.5.5V11H5.7c-.8 0-1.3-.9-.8-1.5l5.9-5.9z"/>',
    ),
    BrandSpec(
      key: 'vercel',
      name: 'Vercel',
      hexColor: 0xFF111111,
      defaultCategory: AccountCategory.developer,
      defaultKind: AccountKind.apiKey,
      keywords: <String>['vercel', 'nextjs'],
      svgBody: '<path fill="#FFFFFF" d="M12 4.5 20.5 19h-17L12 4.5z"/>',
    ),
    BrandSpec(
      key: 'cloudflare',
      name: 'Cloudflare',
      hexColor: 0xFFF38020,
      defaultCategory: AccountCategory.developer,
      defaultKind: AccountKind.apiKey,
      keywords: <String>['cloudflare', 'cf', 'r2', 'workers'],
      svgBody:
          '<path fill="#FFFFFF" d="M17.5 15.5H6.8a3.2 3.2 0 0 1-.4-6.4 4.8 4.8 0 0 1 9.2-1.4 3.6 3.6 0 0 1 1.9 7.8z"/>',
    ),
    BrandSpec(
      key: 'aws',
      name: 'AWS',
      hexColor: 0xFF232F3E,
      defaultCategory: AccountCategory.developer,
      defaultKind: AccountKind.apiKey,
      keywords: <String>['aws', 'amazon web services', 's3', 'iam'],
      shortMark: 'AWS',
    ),
    BrandSpec(
      key: 'firebase',
      name: 'Firebase',
      hexColor: 0xFFF57C00,
      defaultCategory: AccountCategory.developer,
      defaultKind: AccountKind.apiKey,
      keywords: <String>['firebase'],
      svgBody:
          '<path fill="#FFFFFF" d="M5.5 17.8 7.7 4.4c.1-.5.8-.6 1-.2l2.4 4.5 1.8-3.4c.2-.4.8-.4 1 0L18.5 17.8 12 21.2l-6.5-3.4z"/>',
    ),
    BrandSpec(
      key: 'stripe',
      name: 'Stripe',
      hexColor: 0xFF635BFF,
      defaultCategory: AccountCategory.developer,
      defaultKind: AccountKind.apiKey,
      keywords: <String>['stripe'],
      svgBody:
          '<path fill="#FFFFFF" d="M11.3 9.2c0-.7.6-1 1.5-1 1.3 0 3 .4 4.3 1.1V5.6A11.4 11.4 0 0 0 12.8 4.8c-3.5 0-5.8 1.8-5.8 4.8 0 4.7 6.5 4 6.5 6 0 .8-.7 1.1-1.7 1.1-1.5 0-3.4-.6-4.9-1.4v3.8c1.7.7 3.3 1.1 4.9 1.1 3.6 0 6.1-1.8 6.1-4.8-.1-5.1-6.6-4.2-6.6-6.2z"/>',
    ),

    // --- Finance, Indonesian Banks & E-Wallets ---
    BrandSpec(
      key: 'bca',
      name: 'BCA',
      hexColor: 0xFF005BAA,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['bca', 'klikbca', 'mybca', 'tahapan'],
      shortMark: 'BCA',
    ),
    BrandSpec(
      key: 'mandiri',
      name: 'Bank Mandiri / Livin',
      hexColor: 0xFF003D79,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['mandiri', 'livin'],
      shortMark: 'MDR',
    ),
    BrandSpec(
      key: 'bri',
      name: 'BRI / BRImo',
      hexColor: 0xFF00529C,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['bri', 'brimo'],
      shortMark: 'BRI',
    ),
    BrandSpec(
      key: 'bni',
      name: 'BNI / wondr',
      hexColor: 0xFFF15A23,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['bni', 'wondr'],
      shortMark: 'BNI',
    ),
    BrandSpec(
      key: 'bsi',
      name: 'BSI',
      hexColor: 0xFF00A39D,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['bsi', 'syariah indonesia', 'byond'],
      shortMark: 'BSI',
    ),
    BrandSpec(
      key: 'seabank',
      name: 'SeaBank',
      hexColor: 0xFFFF5722,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['seabank'],
      shortMark: 'SEA',
    ),
    BrandSpec(
      key: 'jago',
      name: 'Bank Jago',
      hexColor: 0xFFD97706,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['jago', 'bank jago'],
      shortMark: 'JGO',
    ),
    BrandSpec(
      key: 'gopay',
      name: 'GoPay / Gojek',
      hexColor: 0xFF00AED6,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['gopay', 'gojek', 'goto'],
      svgBody:
          '<circle cx="12" cy="12" r="6.5" fill="none" stroke="#FFFFFF" stroke-width="2.4"/>'
          '<circle cx="12" cy="12" r="2.2" fill="#FFFFFF"/>',
    ),
    BrandSpec(
      key: 'ovo',
      name: 'OVO',
      hexColor: 0xFF4C3494,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['ovo'],
      shortMark: 'OVO',
    ),
    BrandSpec(
      key: 'dana',
      name: 'DANA',
      hexColor: 0xFF118EEA,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['dana'],
      shortMark: 'DNA',
    ),
    BrandSpec(
      key: 'paypal',
      name: 'PayPal',
      hexColor: 0xFF003087,
      defaultCategory: AccountCategory.finance,
      defaultKind: AccountKind.finance,
      keywords: <String>['paypal'],
      svgBody:
          '<path fill="#FFFFFF" d="M8.2 4h6c2.8 0 4.6 1.4 4.2 4.2-.4 3-2.5 4.5-5.4 4.5h-2l-.9 5.3H6.5L8.2 4zm3.2 6h1.6c1.4 0 2.3-.7 2.5-2 .2-1.2-.6-1.8-2-1.8h-1.5l-.6 3.8z"/>',
    ),

    // --- Shopping, Gaming, Media & Public Services ---
    BrandSpec(
      key: 'shopee',
      name: 'Shopee',
      hexColor: 0xFFEE4D2D,
      defaultCategory: AccountCategory.shopping,
      keywords: <String>['shopee', 'shopeepay'],
      svgBody:
          '<path fill="#FFFFFF" d="M9 8V7a3 3 0 0 1 6 0v1h3.2l-.9 11.2a1.5 1.5 0 0 1-1.5 1.3H8.2a1.5 1.5 0 0 1-1.5-1.3L5.8 8H9zm1.6 0h2.8V7a1.4 1.4 0 0 0-2.8 0v1zm1.4 3c-1.5 0-2.5.7-2.5 1.8 0 1 .8 1.5 2.2 1.9 1.1.3 1.4.6 1.4 1s-.5.8-1.3.8a3.4 3.4 0 0 1-2-.7l-.7 1.1c.7.5 1.7.8 2.7.8 1.7 0 2.8-.8 2.8-2 0-1.1-.8-1.6-2.3-2-1-.3-1.3-.5-1.3-.9 0-.4.4-.7 1.1-.7.7 0 1.3.2 1.8.5l.6-1.1c-.6-.3-1.5-.5-2.5-.5z"/>',
    ),
    BrandSpec(
      key: 'tokopedia',
      name: 'Tokopedia',
      hexColor: 0xFF03AC0E,
      defaultCategory: AccountCategory.shopping,
      keywords: <String>['tokopedia', 'tokped'],
      shortMark: 'TKP',
    ),
    BrandSpec(
      key: 'steam',
      name: 'Steam',
      hexColor: 0xFF171A21,
      defaultCategory: AccountCategory.gaming,
      keywords: <String>['steam', 'valve'],
      svgBody:
          '<circle cx="15.5" cy="9" r="3.2" fill="none" stroke="#FFFFFF" stroke-width="2"/>'
          '<circle cx="15.5" cy="9" r="1.2" fill="#FFFFFF"/>'
          '<circle cx="8.5" cy="15.5" r="2.4" fill="none" stroke="#FFFFFF" stroke-width="1.8"/>'
          '<path d="M4 13.5 8.5 15.5l5.2-4.2" stroke="#FFFFFF" stroke-width="2" fill="none" stroke-linecap="round"/>',
    ),
    BrandSpec(
      key: 'epic',
      name: 'Epic Games',
      hexColor: 0xFF2A2A2A,
      defaultCategory: AccountCategory.gaming,
      keywords: <String>['epic', 'epicgames'],
      shortMark: 'EPC',
    ),
    BrandSpec(
      key: 'riot',
      name: 'Riot Games',
      hexColor: 0xFFD32936,
      defaultCategory: AccountCategory.gaming,
      keywords: <String>['riot', 'valorant', 'league'],
      shortMark: 'RIO',
    ),
    BrandSpec(
      key: 'hoyoverse',
      name: 'HoYoverse',
      hexColor: 0xFF3B5BDB,
      defaultCategory: AccountCategory.gaming,
      keywords: <String>['hoyoverse', 'genshin', 'honkai', 'zzz'],
      shortMark: 'HYV',
    ),
    BrandSpec(
      key: 'spotify',
      name: 'Spotify',
      hexColor: 0xFF1DB954,
      defaultCategory: AccountCategory.entertainment,
      keywords: <String>['spotify'],
      svgBody:
          '<path d="M6.5 9.5c3.6-1.1 7.8-.9 11 1M7.3 13c3-.8 6.4-.6 9.1.8M8.2 16.2c2.3-.6 4.9-.4 7 .7" stroke="#FFFFFF" stroke-width="1.9" fill="none" stroke-linecap="round"/>',
    ),
    BrandSpec(
      key: 'netflix',
      name: 'Netflix',
      hexColor: 0xFFE50914,
      defaultCategory: AccountCategory.entertainment,
      keywords: <String>['netflix'],
      svgBody:
          '<path fill="#FFFFFF" d="M7 4h3.1l3.9 9.8V4H17v16h-3.1L10 10.2V20H7V4z"/>',
    ),
    BrandSpec(
      key: 'bpjs',
      name: 'BPJS',
      hexColor: 0xFF008C45,
      defaultCategory: AccountCategory.government,
      keywords: <String>['bpjs', 'jkn', 'ketenagakerjaan'],
      shortMark: 'BPJ',
    ),
    BrandSpec(
      key: 'pajak',
      name: 'DJP / Coretax Pajak',
      hexColor: 0xFF1D3557,
      defaultCategory: AccountCategory.government,
      keywords: <String>['pajak', 'djp', 'coretax', 'npwp', 'efin'],
      shortMark: 'DJP',
    ),
  ];

  static final Map<String, BrandSpec> _byKey = <String, BrandSpec>{
    for (final b in all) b.key: b,
  };

  static BrandSpec? byKey(String? key) {
    if (key == null || key.isEmpty) return null;
    return _byKey[key];
  }

  /// Automatically resolves the best-matching brand from service name or URL.
  static BrandSpec? detect(String serviceName, [String url = '']) {
    final hay = '${serviceName.toLowerCase().trim()} ${url.toLowerCase().trim()}';
    if (hay.trim().isEmpty) return null;

    for (final spec in all) {
      if (hay == spec.key || hay.contains(spec.name.toLowerCase())) {
        return spec;
      }
      for (final kw in spec.keywords) {
        if (kw.length <= 3) {
          final wordMatch = RegExp('(^|[^a-z0-9])${RegExp.escape(kw)}([^a-z0-9]|\$)');
          if (wordMatch.hasMatch(hay)) return spec;
        } else if (hay.contains(kw)) {
          return spec;
        }
      }
    }
    return null;
  }
}
