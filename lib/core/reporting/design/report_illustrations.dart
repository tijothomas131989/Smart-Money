import '../domain/report_models.dart';

/// 17 unique, cohesive, crisp vector SVG illustrations — one dedicated artwork
/// for every Smart Money report type, sharing the exact same navy/gold/white
/// lighting style, perspective, stroke weight, and composition.
class ReportIllustrations {
  ReportIllustrations._();

  static String svgFor(ReportType type, {required String accentHex}) {
    final body = switch (type) {
      // 01. Financial dashboard with growing wealth graph
      ReportType.completeStatement =>
        '''
        <rect x="14" y="14" width="92" height="58" rx="7" fill="#16345C" stroke="$accentHex" stroke-width="1.8"/>
        <rect x="20" y="21" width="24" height="14" rx="3" fill="#0B1F3A"/>
        <rect x="24" y="25" width="14" height="2.6" rx="1.3" fill="$accentHex"/>
        <rect x="24" y="30" width="9" height="2" rx="1" fill="#94A3B8"/>
        <rect x="49" y="21" width="24" height="14" rx="3" fill="#0B1F3A"/>
        <rect x="53" y="25" width="14" height="2.6" rx="1.3" fill="#22C55E"/>
        <rect x="53" y="30" width="10" height="2" rx="1" fill="#94A3B8"/>
        <rect x="78" y="21" width="22" height="14" rx="3" fill="#0B1F3A"/>
        <rect x="82" y="25" width="13" height="2.6" rx="1.3" fill="#38BDF8"/>
        <rect x="20" y="40" width="80" height="26" rx="3" fill="#0B1F3A"/>
        <path d="M26 60 L40 53 L53 56 L68 46 L81 49 L94 42" fill="none" stroke="#22C55E" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
        <circle cx="94" cy="42" r="3" fill="$accentHex"/>
        <rect x="28" y="61" width="6" height="3" fill="#38BDF8" opacity="0.6"/>
        <rect x="40" y="57" width="6" height="7" fill="#38BDF8" opacity="0.7"/>
        <rect x="52" y="59" width="6" height="5" fill="#38BDF8" opacity="0.7"/>
        <rect x="64" y="52" width="6" height="12" fill="$accentHex" opacity="0.9"/>
        <rect x="76" y="54" width="6" height="10" fill="#22C55E" opacity="0.85"/>
      ''',

      // 02. Wallet with incoming currency and upward arrow
      ReportType.income =>
        '''
        <rect x="18" y="28" width="68" height="42" rx="7" fill="#16345C" stroke="$accentHex" stroke-width="1.8"/>
        <rect x="58" y="43" width="32" height="14" rx="5" fill="#0B1F3A" stroke="$accentHex" stroke-width="1.5"/>
        <circle cx="67" cy="50" r="3" fill="#C9A227"/>
        <circle cx="88" cy="24" r="14" fill="#15803D" stroke="#FFFFFF" stroke-width="1.5"/>
        <path d="M88 31 L88 18 M83 23 L88 17 L93 23" fill="none" stroke="#FFFFFF" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
        <rect x="30" y="19" width="30" height="12" rx="2" fill="#22C55E" transform="rotate(-10 45 25)"/>
        <circle cx="45" cy="24" r="3.5" fill="#0B1F3A" opacity="0.35"/>
      ''',

      // 03. Shopping basket with expense breakdown bars
      ReportType.expense =>
        '''
        <path d="M24 38 L86 38 L78 68 L32 68 Z" fill="#16345C" stroke="$accentHex" stroke-width="1.8" stroke-linejoin="round"/>
        <path d="M36 38 L46 20 M74 38 L64 20" fill="none" stroke="#C9A227" stroke-width="2.4" stroke-linecap="round"/>
        <rect x="20" y="34" width="70" height="6" rx="3" fill="$accentHex"/>
        <rect x="42" y="46" width="6" height="15" rx="2" fill="#FCA5A5"/>
        <rect x="52" y="42" width="6" height="19" rx="2" fill="$accentHex"/>
        <rect x="62" y="50" width="6" height="11" rx="2" fill="#C9A227"/>
        <circle cx="91" cy="27" r="12" fill="#DC2626" stroke="#FFFFFF" stroke-width="1.5"/>
        <path d="M91 21 L91 33 M86 28 L91 33 L96 28" fill="none" stroke="#FFFFFF" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>
      ''',

      // 04. Ledger document with financial activity lines
      ReportType.transactionHistory =>
        '''
        <rect x="22" y="11" width="58" height="64" rx="5" fill="#FFFFFF" stroke="$accentHex" stroke-width="1.8"/>
        <rect x="22" y="11" width="58" height="12" rx="4" fill="#16345C"/>
        <rect x="29" y="16" width="24" height="3" rx="1.5" fill="#C9A227"/>
        <rect x="29" y="30" width="28" height="3" rx="1.5" fill="#0B1F3A"/>
        <rect x="62" y="30" width="12" height="3" rx="1.5" fill="#15803D"/>
        <rect x="29" y="39" width="26" height="3" rx="1.5" fill="#64748B"/>
        <rect x="62" y="39" width="12" height="3" rx="1.5" fill="#DC2626"/>
        <rect x="29" y="48" width="28" height="3" rx="1.5" fill="#64748B"/>
        <rect x="62" y="48" width="12" height="3" rx="1.5" fill="#2563EB"/>
        <rect x="29" y="57" width="24" height="3" rx="1.5" fill="#64748B"/>
        <rect x="62" y="57" width="12" height="3" rx="1.5" fill="#15803D"/>
        <circle cx="88" cy="54" r="14" fill="#16345C" stroke="#C9A227" stroke-width="1.6"/>
        <path d="M82 51 L94 51 M91 48 L94 51 L91 54 M94 57 L82 57 M85 54 L82 57 L85 60" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
      ''',

      // 05. Bank vault with digital payment cards
      ReportType.account =>
        '''
        <rect x="16" y="16" width="54" height="54" rx="8" fill="#16345C" stroke="$accentHex" stroke-width="1.8"/>
        <circle cx="43" cy="43" r="16" fill="#0B1F3A" stroke="#C9A227" stroke-width="2"/>
        <circle cx="43" cy="43" r="5" fill="#C9A227"/>
        <line x1="43" y1="27" x2="43" y2="33" stroke="#FFFFFF" stroke-width="2"/>
        <line x1="43" y1="53" x2="43" y2="59" stroke="#FFFFFF" stroke-width="2"/>
        <line x1="27" y1="43" x2="33" y2="43" stroke="#FFFFFF" stroke-width="2"/>
        <line x1="53" y1="43" x2="59" y2="43" stroke="#FFFFFF" stroke-width="2"/>
        <rect x="56" y="39" width="46" height="29" rx="5" fill="$accentHex" stroke="#FFFFFF" stroke-width="1.5"/>
        <rect x="56" y="45" width="46" height="6" fill="#0B1F3A"/>
        <rect x="62" y="57" width="12" height="6" rx="1.5" fill="#C9A227"/>
        <circle cx="91" cy="59" r="3" fill="#FFFFFF" opacity="0.8"/>
      ''',

      // 06. Multiple people sharing balanced purchase allocation
      ReportType.sharedExpenses =>
        '''
        <circle cx="60" cy="24" r="9" fill="#C9A227"/>
        <path d="M44 44 Q60 35 76 44" fill="none" stroke="#C9A227" stroke-width="5" stroke-linecap="round"/>
        <circle cx="30" cy="40" r="8" fill="$accentHex"/>
        <path d="M16 62 Q30 53 44 62" fill="none" stroke="$accentHex" stroke-width="4.5" stroke-linecap="round"/>
        <circle cx="90" cy="40" r="8" fill="#15803D"/>
        <path d="M76 62 Q90 53 104 62" fill="none" stroke="#15803D" stroke-width="4.5" stroke-linecap="round"/>
        <line x1="40" y1="46" x2="52" y2="34" stroke="#FFFFFF" stroke-width="1.6" stroke-dasharray="3 2"/>
        <line x1="80" y1="46" x2="68" y2="34" stroke="#FFFFFF" stroke-width="1.6" stroke-dasharray="3 2"/>
        <rect x="46" y="54" width="28" height="16" rx="4" fill="#16345C" stroke="#FFFFFF" stroke-width="1.4"/>
        <rect x="52" y="60" width="16" height="3" rx="1.5" fill="#C9A227"/>
      ''',

      // 07. Connected people with settlement checkmark
      ReportType.settlements =>
        '''
        <circle cx="28" cy="34" r="11" fill="#16345C" stroke="$accentHex" stroke-width="2"/>
        <circle cx="28" cy="31" r="4" fill="#FFFFFF"/>
        <path d="M20 42 Q28 36 36 42" fill="#FFFFFF"/>
        <circle cx="92" cy="34" r="11" fill="#16345C" stroke="#C9A227" stroke-width="2"/>
        <circle cx="92" cy="31" r="4" fill="#FFFFFF"/>
        <path d="M84 42 Q92 36 100 42" fill="#FFFFFF"/>
        <path d="M40 31 L78 31 M73 26 L79 31 L73 36" fill="none" stroke="#22C55E" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>
        <path d="M80 41 L42 41 M47 36 L41 41 L47 46" fill="none" stroke="$accentHex" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>
        <circle cx="60" cy="60" r="12" fill="#15803D" stroke="#FFFFFF" stroke-width="1.6"/>
        <path d="M54 60 L58 64 L66 55" fill="none" stroke="#FFFFFF" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
      ''',

      // 08. Investment portfolio with rising market graph
      ReportType.investment =>
        '''
        <rect x="16" y="14" width="88" height="58" rx="7" fill="#16345C" stroke="$accentHex" stroke-width="1.8"/>
        <rect x="25" y="48" width="11" height="16" rx="2" fill="#38BDF8"/>
        <rect x="42" y="40" width="11" height="24" rx="2" fill="$accentHex"/>
        <rect x="59" y="32" width="11" height="32" rx="2" fill="#22C55E"/>
        <rect x="76" y="23" width="11" height="41" rx="2" fill="#C9A227"/>
        <path d="M26 42 L47 33 L64 26 L86 19" fill="none" stroke="#FFFFFF" stroke-width="2.2" stroke-linecap="round"/>
        <polygon points="86,19 80,19 84,25" fill="#FFFFFF"/>
        <circle cx="96" cy="22" r="5" fill="#22C55E"/>
      ''',

      // 09. Loan agreement document with repayment calendar
      ReportType.loan =>
        '''
        <rect x="16" y="12" width="50" height="62" rx="4" fill="#FFFFFF" stroke="$accentHex" stroke-width="1.8"/>
        <rect x="22" y="19" width="28" height="4" rx="2" fill="#0B1F3A"/>
        <rect x="22" y="28" width="36" height="2.6" rx="1.3" fill="#94A3B8"/>
        <rect x="22" y="35" width="32" height="2.6" rx="1.3" fill="#94A3B8"/>
        <rect x="22" y="42" width="36" height="2.6" rx="1.3" fill="#94A3B8"/>
        <path d="M24 58 Q34 52 44 59 Q50 61 56 54" fill="none" stroke="$accentHex" stroke-width="2"/>
        <rect x="56" y="30" width="48" height="42" rx="5" fill="#16345C" stroke="#C9A227" stroke-width="1.6"/>
        <rect x="56" y="30" width="48" height="11" rx="4" fill="$accentHex"/>
        <rect x="64" y="47" width="8" height="6" rx="1" fill="#FFFFFF" opacity="0.8"/>
        <rect x="76" y="47" width="8" height="6" rx="1" fill="#C9A227"/>
        <rect x="88" y="47" width="8" height="6" rx="1" fill="#FFFFFF" opacity="0.8"/>
        <rect x="64" y="57" width="8" height="6" rx="1" fill="#FFFFFF" opacity="0.8"/>
        <rect x="76" y="57" width="8" height="6" rx="1" fill="#FFFFFF" opacity="0.8"/>
        <rect x="88" y="57" width="8" height="6" rx="1" fill="#22C55E"/>
      ''',

      // 10. Product boxes, shopping bag & magnifying glass
      ReportType.productIntelligence =>
        '''
        <rect x="18" y="30" width="36" height="40" rx="4" fill="#16345C" stroke="$accentHex" stroke-width="1.8"/>
        <path d="M27 30 C27 18 45 18 45 30" fill="none" stroke="#C9A227" stroke-width="2.4"/>
        <rect x="44" y="44" width="26" height="26" rx="3" fill="$accentHex" stroke="#FFFFFF" stroke-width="1.4"/>
        <line x1="44" y1="53" x2="70" y2="53" stroke="#FFFFFF" stroke-width="1.5"/>
        <circle cx="80" cy="34" r="16" fill="#0B1F3A" stroke="#C9A227" stroke-width="2.4"/>
        <circle cx="80" cy="34" r="10" fill="$accentHex" opacity="0.35"/>
        <line x1="91" y1="45" x2="103" y2="57" stroke="#C9A227" stroke-width="4" stroke-linecap="round"/>
      ''',

      // 11. Personal financial profile card
      ReportType.individualProfile =>
        '''
        <rect x="14" y="16" width="92" height="54" rx="7" fill="#16345C" stroke="$accentHex" stroke-width="1.8"/>
        <circle cx="37" cy="40" r="13" fill="$accentHex" stroke="#C9A227" stroke-width="1.8"/>
        <circle cx="37" cy="36" r="4.5" fill="#FFFFFF"/>
        <path d="M28 47 Q37 40 46 47" fill="#FFFFFF"/>
        <rect x="57" y="28" width="38" height="4" rx="2" fill="#C9A227"/>
        <rect x="57" y="37" width="32" height="3" rx="1.5" fill="#FFFFFF" opacity="0.8"/>
        <rect x="57" y="45" width="36" height="3" rx="1.5" fill="#94A3B8"/>
        <rect x="57" y="54" width="22" height="8" rx="3" fill="#22C55E"/>
        <rect x="83" y="54" width="14" height="8" rx="3" fill="#38BDF8"/>
      ''',

      // 12. Modern home with household financial emblem
      ReportType.household =>
        '''
        <polygon points="60,12 18,40 102,40" fill="$accentHex" stroke="#FFFFFF" stroke-width="1.6" stroke-linejoin="round"/>
        <rect x="28" y="40" width="64" height="34" rx="3" fill="#16345C" stroke="#C9A227" stroke-width="1.8"/>
        <rect x="52" y="50" width="16" height="24" rx="2" fill="#0B1F3A" stroke="#C9A227" stroke-width="1.4"/>
        <rect x="34" y="48" width="12" height="10" rx="1.5" fill="#38BDF8"/>
        <rect x="74" y="48" width="12" height="10" rx="1.5" fill="#22C55E"/>
        <circle cx="60" cy="29" r="6" fill="#C9A227"/>
        <circle cx="60" cy="29" r="2.5" fill="#0B1F3A"/>
      ''',

      // 13. Segmented analytical donut chart
      ReportType.categoryAnalysis =>
        '''
        <circle cx="48" cy="43" r="24" fill="none" stroke="#16345C" stroke-width="12"/>
        <path d="M48 19 A24 24 0 0 1 72 43" fill="none" stroke="$accentHex" stroke-width="12"/>
        <path d="M72 43 A24 24 0 0 1 48 67" fill="none" stroke="#C9A227" stroke-width="12"/>
        <path d="M48 67 A24 24 0 0 1 26 52" fill="none" stroke="#22C55E" stroke-width="12"/>
        <circle cx="48" cy="43" r="10" fill="#0B1F3A"/>
        <rect x="82" y="25" width="22" height="5" rx="2" fill="$accentHex"/>
        <rect x="82" y="36" width="18" height="5" rx="2" fill="#C9A227"/>
        <rect x="82" y="47" width="20" height="5" rx="2" fill="#22C55E"/>
        <rect x="82" y="58" width="14" height="5" rx="2" fill="#38BDF8"/>
      ''',

      // 14. Verified audit document with shield & checkmark
      ReportType.financialAudit =>
        '''
        <rect x="18" y="12" width="52" height="62" rx="5" fill="#FFFFFF" stroke="#C9A227" stroke-width="1.8"/>
        <rect x="26" y="22" width="32" height="3.5" rx="1.7" fill="#0B1F3A"/>
        <rect x="26" y="32" width="36" height="2.6" rx="1.3" fill="#94A3B8"/>
        <rect x="26" y="40" width="30" height="2.6" rx="1.3" fill="#94A3B8"/>
        <rect x="26" y="48" width="34" height="2.6" rx="1.3" fill="#94A3B8"/>
        <rect x="26" y="56" width="22" height="2.6" rx="1.3" fill="#94A3B8"/>
        <path d="M80 18 L102 26 L100 48 Q95 62 80 70 Q65 62 60 48 L58 26 Z" fill="#16345C" stroke="$accentHex" stroke-width="2" stroke-linejoin="round"/>
        <path d="M71 44 L78 51 L91 36" fill="none" stroke="#22C55E" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round"/>
      ''',

      // 15. Global currency exchange globe
      ReportType.currencyFx =>
        '''
        <circle cx="60" cy="43" r="25" fill="#16345C" stroke="$accentHex" stroke-width="2"/>
        <ellipse cx="60" cy="43" rx="12" ry="25" fill="none" stroke="#C9A227" stroke-width="1.4"/>
        <line x1="35" y1="43" x2="85" y2="43" stroke="#C9A227" stroke-width="1.4"/>
        <line x1="39" y1="30" x2="81" y2="30" stroke="#94A3B8" stroke-width="1"/>
        <line x1="39" y1="56" x2="81" y2="56" stroke="#94A3B8" stroke-width="1"/>
        <circle cx="24" cy="24" r="10" fill="$accentHex" stroke="#FFFFFF" stroke-width="1.4"/>
        <path d="M27 20 A4.5 4.5 0 1 0 27 28 M19 22.8 L26 22.8 M19 25.2 L26 25.2" fill="none" stroke="#FFFFFF" stroke-width="1.5" stroke-linecap="round"/>
        <circle cx="96" cy="24" r="10" fill="#15803D" stroke="#FFFFFF" stroke-width="1.4"/>
        <path d="M96 18 L96 30 M99 21 C99 19.6 93 19.6 93 21.8 C93 24 99 24 99 26.2 C99 28.4 93 28.4 93 27" fill="none" stroke="#FFFFFF" stroke-width="1.5" stroke-linecap="round"/>
        <circle cx="94" cy="63" r="10" fill="#C9A227" stroke="#FFFFFF" stroke-width="1.4"/>
        <path d="M97 60 C95 58 92 59.5 92 62.5 L92 67 L98 67 M90 63.5 L96 63.5" fill="none" stroke="#0B1F3A" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
      ''',

      // 16. Savings vault with growing coin stack
      ReportType.savingsCashFlow =>
        '''
        <rect x="18" y="46" width="22" height="22" rx="4" fill="#16345C" stroke="$accentHex" stroke-width="1.6"/>
        <ellipse cx="29" cy="46" rx="11" ry="4" fill="#C9A227"/>
        <rect x="46" y="34" width="22" height="34" rx="4" fill="#16345C" stroke="$accentHex" stroke-width="1.6"/>
        <ellipse cx="57" cy="34" rx="11" ry="4" fill="#C9A227"/>
        <rect x="74" y="20" width="22" height="48" rx="4" fill="#16345C" stroke="$accentHex" stroke-width="1.6"/>
        <ellipse cx="85" cy="20" rx="11" ry="4" fill="#C9A227"/>
        <path d="M26 36 L55 24 L85 11" fill="none" stroke="#22C55E" stroke-width="2.6" stroke-linecap="round"/>
        <polygon points="86,10 78,10 83,17" fill="#22C55E"/>
      ''',

      // 17. Custom intelligent analytics dashboard
      ReportType.customStatement =>
        '''
        <rect x="14" y="14" width="92" height="58" rx="7" fill="#16345C" stroke="#C9A227" stroke-width="1.8"/>
        <rect x="22" y="22" width="34" height="20" rx="3" fill="#0B1F3A" stroke="$accentHex" stroke-width="1.2"/>
        <path d="M26 37 L35 30 L42 34 L52 26" fill="none" stroke="#22C55E" stroke-width="2" stroke-linecap="round"/>
        <rect x="62" y="22" width="36" height="20" rx="3" fill="#0B1F3A" stroke="#C9A227" stroke-width="1.2"/>
        <circle cx="80" cy="32" r="7" fill="none" stroke="#C9A227" stroke-width="3"/>
        <rect x="22" y="48" width="76" height="16" rx="3" fill="#0B1F3A"/>
        <line x1="28" y1="53" x2="66" y2="53" stroke="#94A3B8" stroke-width="2" stroke-linecap="round"/>
        <circle cx="52" cy="53" r="3" fill="#C9A227"/>
        <line x1="28" y1="59" x2="66" y2="59" stroke="#94A3B8" stroke-width="2" stroke-linecap="round"/>
        <circle cx="40" cy="59" r="3" fill="#38BDF8"/>
        <rect x="74" y="52" width="18" height="8" rx="2" fill="$accentHex"/>
      ''',
    };

    return '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 84" width="120" height="84">
      <defs>
        <radialGradient id="glow" cx="50%" cy="50%" r="55%">
          <stop offset="0%" stop-color="$accentHex" stop-opacity="0.22"/>
          <stop offset="100%" stop-color="#0B1F3A" stop-opacity="0"/>
        </radialGradient>
      </defs>
      <rect x="0" y="0" width="120" height="84" rx="10" fill="url(#glow)"/>
      $body
    </svg>''';
  }
}
