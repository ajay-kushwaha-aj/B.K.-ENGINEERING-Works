import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final localeProvider = StateNotifierProvider<LocaleNotifier, String>((ref) {
  return LocaleNotifier();
});

class LocaleNotifier extends StateNotifier<String> {
  LocaleNotifier() : super('hi') {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('bk_app_locale');
    if (saved == 'en' || saved == 'hi') {
      state = saved!;
    }
  }

  Future<void> setLocale(String lang) async {
    state = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bk_app_locale', lang);
  }

  Future<void> toggle() async {
    await setLocale(state == 'hi' ? 'en' : 'hi');
  }
}

class AppStrings {
  final String lang;
  const AppStrings(this.lang);

  bool get isHi => lang == 'hi';

  String t(String en, String hi) => isHi ? hi : en;

  // Brand & Common
  String get appTitle => t('B.K. Engineering Works', 'बी.के. इंजीनियरिंग वर्क्स');
  String get tagline => t(
        'Industrial Erection, Piping & Structural Fabrication',
        'इंडस्ट्रियल इरेक्शन, पाइपिंग और स्ट्रक्चरल फैब्रिकेशन',
      );
  String get loadingErp => t('Loading B.K. Engineering ERP...', 'बी.के. इंजीनियरिंग ERP लोड हो रहा है...');
  String get retry => t('Retry', 'पुनः प्रयास करें');
  String get cancel => t('Cancel', 'रद्द करें');
  String get save => t('Save', 'सहेजें');
  String get edit => t('Edit', 'संपादित करें');
  String get remove => t('Remove', 'हटाएँ');
  String get clear => t('Clear', 'साफ़ करें');
  String get viewAll => t('View All', 'सभी देखें');
  String get search => t('Search', 'खोजें');

  // Navigation
  String get navHome => t('Home', 'होम');
  String get navAttendance => t('Attendance', 'हाज़िरी');
  String get navInvoices => t('Invoices', 'इनवॉइस');
  String get navOps => t('Site Ops', 'साइट काम');
  String get navMore => t('More', 'मेनू');

  String get titleAttendance => t('Daily Attendance', 'रोज़ की हाज़िरी');
  String get titleInvoices => t('Invoices & Billing', 'इनवॉइस और बिलिंग');
  String get titleOps => t('Site Operations', 'साइट का काम');
  String get titleMore => t('Account & Menu', 'मेरा खाता व मेनू');
  String get pressBackAgain => t('Press back again to exit app', 'बाहर निकलने के लिए फिर से बैक दबाएँ');

  // Onboarding
  String get skip => t('Skip', 'छोड़ें');
  String get next => t('Next', 'आगे बढ़ें');
  String get getStarted => t('Get Started', 'शुरू करें');
  String get ob1Tag => t('Workforce Attendance', 'कर्मचारी उपस्थिति');
  String get ob1Title => t('Mark Site Attendance in Seconds', 'सेकंडों में साइट की उपस्थिति लगाएँ');
  String get ob1Sub => t(
        'Record daily attendance, bulk mark all workers present, log overtime hours, and sync in real time with the Web ERP.',
        'दैनिक उपस्थिति दर्ज करें, एक क्लिक में सभी को उपस्थित चिह्नित करें, ओवरटाइम जोड़ें और वेबसाइट के साथ रियल-टाइम सिंक करें।',
      );
  String get ob2Tag => t('Payroll & Certificates', 'वेतन और प्रमाण पत्र');
  String get ob2Title => t('Instant Salary Slips & QR Certificates', 'तुरंत सैलरी स्लिप और QR सर्टिफिकेट');
  String get ob2Sub => t(
        'Calculate monthly wages from attendance logs and generate A4 PDFs with QR verification, ready to share on WhatsApp.',
        'उपस्थिति के आधार पर मासिक वेतन की गणना करें और QR सत्यापन के साथ A4 PDF बनाकर WhatsApp पर शेयर करें।',
      );
  String get ob3Tag => t('Field Operations', 'साइट संचालन');
  String get ob3Title => t('Site Materials, BOQ & Approvals', 'साइट सामग्री, माप और स्वीकृति');
  String get ob3Sub => t(
        'Submit material requests from site, log BOQ measurements, track expenses, and approve requests instantaneously.',
        'साइट से सामग्री की माँग भेजें, BOQ माप दर्ज करें, खर्च ट्रैक करें और तुरंत स्वीकृति प्राप्त करें।',
      );

  // Auth / Login
  String get signInTitle => t('Sign in to Mobile ERP', 'मोबाइल ERP में साइन इन करें');
  String get signInSub => t('Synced in real-time with B.K. Engineering Web Portal', 'बी.के. इंजीनियरिंग वेब पोर्टल से रियल-टाइम सिंक');
  String get emailLabel => t('Email Address', 'ईमेल पता');
  String get enterEmail => t('Enter email', 'ईमेल दर्ज करें');
  String get passwordLabel => t('Password', 'पासवर्ड');
  String get enterPassword => t('Enter password', 'पासवर्ड दर्ज करें');
  String get rememberPassword => t('Remember password', 'पासवर्ड याद रखें');
  String get forgotPassword => t('Forgot password?', 'पासवर्ड भूल गए?');
  String get signIn => t('Sign In', 'साइन इन करें');
  String get resetPassword => t('Reset Password', 'पासवर्ड रीसेट करें');
  String get resetPasswordSub => t('Enter your registered email to receive a password recovery link.', 'पासवर्ड रीसेट लिंक पाने के लिए अपना पंजीकृत ईमेल दर्ज करें।');
  String get sendResetLink => t('Send Reset Link', 'रीसेट लिंक भेजें');
  String get enterValidEmail => t('Enter a valid email', 'सही ईमेल दर्ज करें');
  String get minPassword => t('Minimum 6 characters required', 'कम से कम 6 अक्षर का पासवर्ड डालें');

  // Dashboard
  String get welcome => t('Welcome', 'नमस्ते');
  String get liveSync => t('Live Sync', 'लाइव सिंक');
  String get admin => t('Admin', 'एडमिन');
  String get siteManager => t('Site Mgr', 'साइट मैनेजर');
  String get todaysAttendance => t("Today's Attendance", 'आज की हाज़िरी');
  String get workersOnSite => t('Workers on site', 'साइट पर वर्कर');
  String get activeSites => t('Active Sites', 'चालू साइट्स');
  String get erectionPiping => t('Erection & piping', 'इरेक्शन और पाइपिंग');
  String get monthlyRevenue => t('Monthly Revenue', 'मासिक बिलिंग');
  String get currentBilling => t('Current billing', 'इस महीने का बिल');
  String get pendingInvoices => t('Pending Invoices', 'बकाया बिल');
  String get awaitingPayment => t('Awaiting payment', 'पेमेंट बाकी');
  String get quickActions => t('Quick Actions', 'जल्दी काम करें');
  String get markAttendance => t('Mark Attendance', 'हाज़िरी लगाएँ');
  String get salarySlips => t('Salary Slips', 'सैलरी स्लिप');
  String get certificates => t('Certificates', 'प्रमाण पत्र');
  String get employees => t('Employees', 'सभी वर्कर');
  String get pendingApprovals => t('Pending Approvals', 'मंज़ूरी बाकी');
  String get reject => t('Reject', 'रद्द करें');
  String get approve => t('Approve', 'मंज़ूर करें');
  String get addSite => t('Add Site', 'साइट जोड़ें');
  String get addNewSite => t('Add New Site', 'नई साइट जोड़ें');
  String get siteName => t('Site Name *', 'साइट का नाम *');
  String get location => t('Location', 'जगह / पता');
  String get contract => t('Contract', 'कॉन्ट्रैक्ट');
  String get saveSite => t('Save Site', 'साइट सहेजें');
  String get noSitesAdded => t('No sites added yet', 'अभी कोई साइट नहीं जुड़ी है');
  String get tapAddSite => t('Tap Add Site to register your first location', 'पहली साइट जोड़ने के लिए साइट जोड़ें दबाएँ');
  String get pendingMaterialReqs => t('Material Requests', 'सामान की माँग');
  String get awaitingApproval => t('Pending approval', 'मंज़ूरी बाकी');
  String get todaySiteSpend => t("Today's Site Spend", 'आज का साइट खर्चा');
  String get expensesAndKharchi => t('Expenses & Kharchi', 'खर्चा और खर्ची');

  // Attendance (Rural-First)
  String get allPresent => t('Mark All Present', 'सबको हाज़िर करें');
  String get allSites => t('All Sites', 'सभी साइट्स');
  String get searchName => t('Search worker name...', 'वर्कर का नाम खोजें...');
  String get present => t('P (Present)', 'P (हाज़िर)');
  String get absent => t('A (Absent)', 'A (गैरहाज़िर)');
  String get halfDay => t('H (Half Day)', 'H (आधा दिन)');
  String get overtimeHours => t('Overtime', 'ओवरटाइम');
  String get offlinePending => t('offline entries saved', 'एंट्री ऑफ़लाइन सेव हैं');
  String get offlineModeBanner => t('Offline Mode', 'ऑफ़लाइन मोड');
  String get syncNow => t('Sync Now', 'अभी सिंक करें');
  String get noActiveWorkers => t('No active workers on this site', 'इस साइट पर कोई वर्कर नहीं है');
  String get addWorkersPrompt => t('Ask Admin to assign workers to this site.', 'इस साइट पर वर्कर जोड़ने के लिए एडमिन से बोलें।');
  String get attendanceCleared => t('Attendance cleared', 'हाज़िरी हटा दी गई');
  String get shiftDay => t('Day', 'दिन (Day)');
  String get shiftNight => t('Night', 'रात (Night)');
  String get whatsappSummary => t('WhatsApp Report', 'WhatsApp रिपोर्ट');
  String get callWorker => t('Call', 'कॉल करें');
  String get selectSitePrompt => t('Select a site first', 'पहले साइट चुनें');
  String confirmBulkTitle(String siteName, int count) => t(
        'Mark $count workers present at $siteName?',
        'क्या आप $siteName के $count वर्कर को हाज़िर करना चाहते हैं?',
      );

  // Workers & Detail
  String get employeesDirectory => t('Employees Directory', 'कर्मचारी सूची');
  String get addWorker => t('Add Worker', 'कर्मचारी जोड़ें');
  String get addEmployee => t('Add Employee', 'नया कर्मचारी जोड़ें');
  String get fullName => t('Full Name', 'पूरा नाम');
  String get designation => t('Designation (e.g. Welder, Fitter)', 'पद (जैसे वेल्डर, फिटर)');
  String get phone => t('Phone Number', 'फ़ोन नंबर');
  String get salaryType => t('Salary Type', 'वेतन प्रकार');
  String get basicWage => t('Basic Wage (₹)', 'मूल वेतन (₹)');
  String get saveEmployee => t('Save Employee', 'कर्मचारी सहेजें');
  String get searchEmployees => t('Search employees...', 'कर्मचारी खोजें...');
  String get earnedSalaryToday => t('Earned Salary (As of Today)', 'आज तक की अर्जित सैलरी');
  String get overtime => t('Overtime', 'ओवरटाइम');
  String get baseWageEarned => t('Base Wage Earned', 'कुल मूल वेतन');
  String get overtimePay => t('Overtime Pay', 'ओवरटाइम वेतन');
  String get generateSlipMonth => t('Generate Salary Slip for This Month', 'इस माह की सैलरी स्लिप बनाएँ');
  String get employeeDetails => t('Employee Details', 'कर्मचारी विवरण');
  String get editWorkerDetails => t('Edit Worker Details', 'कर्मचारी विवरण संपादित करें');
  String get saveWorkerDetails => t('Save Worker Details', 'विवरण सहेजें');
  String get workAttendanceLog => t('Work & Attendance Log', 'कार्य और उपस्थिति लॉग');
  String get removeWorkerTitle => t('Remove Worker?', 'कर्मचारी हटाएँ?');

  // Invoices
  String get totalBilled => t('Total Billed', 'कुल बिलिंग');
  String get pendingSettlement => t('Pending Settlement', 'बकाया भुगतान');
  String get createInvoice => t('Create Invoice', 'इनवॉइस बनाएँ');
  String get createGstInvoice => t('Create GST Invoice', 'GST इनवॉइस बनाएँ');
  String get searchInvoices => t('Search invoice # or customer...', 'इनवॉइस नंबर या ग्राहक खोजें...');
  String get pay => t('Pay', 'भुगतान');
  String get recordPayment => t('Record Payment', 'भुगतान दर्ज करें');
  String get amountReceived => t('Amount Received (₹)', 'प्राप्त राशि (₹)');
  String get paymentMode => t('Payment Mode', 'भुगतान का तरीका');
  String get savePayment => t('Save Payment', 'भुगतान सहेजें');
  String get customerDetails => t('Customer Details', 'ग्राहक विवरण');
  String get newCustomer => t('New Customer', 'नया ग्राहक');
  String get selectCustomer => t('Select Customer', 'ग्राहक चुनें');
  String get addItem => t('Add Item', 'आइटम जोड़ें');
  String get lineItems => t('Line Items', 'आइटम सूची');
  String get taxSummary => t('Tax & Total Summary', 'टैक्स और कुल योग');
  String get grandTotal => t('Grand Total', 'कुल योग');
  String get generateSaveInvoice => t('Generate & Save Invoice', 'इनवॉइस बनाएँ और सहेजें');

  // Payroll & Certificates
  String get newSlip => t('New Slip', 'नई स्लिप');
  String get generateSalarySlip => t('Generate Salary Slip', 'सैलरी स्लिप बनाएँ');
  String get markPaid => t('Mark Paid', 'भुगतान करें');
  String get experienceCerts => t('Experience Certificates', 'अनुभव प्रमाण पत्र');
  String get issueCert => t('Issue Cert', 'प्रमाण पत्र जारी करें');
  String get issueExpCert => t('Issue Experience Certificate', 'अनुभव प्रमाण पत्र जारी करें');
  String get currentlyWorking => t('Currently Working', 'वर्तमान में कार्यरत');
  String get generateIssueCert => t('Generate & Issue Certificate', 'प्रमाण पत्र बनाएँ और जारी करें');

  // Site Ops (4 Tabs: Advances, Materials, Expenses, DPR/BOQ)
  String get tabAdvances => t('Kharchi', 'खर्ची');
  String get tabMaterials => t('Materials', 'सामान');
  String get tabExpenses => t('Expenses', 'खर्चा');
  String get tabProgress => t('Work / BOQ', 'काम व फोटो');
  String get tabMeasurements => t('BOQ Measure', 'काम की नाप (BOQ)');
  String get giveAdvance => t('Give Kharchi / Advance', 'खर्ची / एडवांस दें');
  String get saveAdvance => t('Save Kharchi', 'खर्ची सहेजें');
  String get requestMaterial => t('Request Material', 'सामान मँगवाएँ');
  String get submitMaterialReq => t('Send Material Request', 'सामान की माँग भेजें');
  String get logExpense => t('Site Expense', 'साइट खर्चा लिखें');
  String get saveExpense => t('Save Expense', 'खर्चा सहेजें');
  String get addProgressPhoto => t("Today's Work (Photo)", 'आज का काम (फोटो)');
  String get saveProgress => t('Save Daily Progress', 'आज का काम सहेजें');
  String get addMeasurement => t('Add BOQ Measurement', 'काम की नाप (BOQ) जोड़ें');
  String get statusPending => t('Pending', 'पेंडिंग');
  String get statusApproved => t('Approved', 'मंज़ूर');
  String get statusRejected => t('Rejected', 'रद्द');
  String get addBillPhoto => t('Add Bill Photo', 'बिल की फोटो जोड़ें');
  String get addSitePhoto => t('Take / Pick Work Photo', 'काम की फोटो लें');
  String get cameraLabel => t('Camera', 'कैमरा');
  String get galleryLabel => t('Gallery', 'गैलरी');
  String get transferSite => t('Transfer Site', 'साइट बदलें');
  String get unsettledAdvances => t('Unsettled Kharchi / Advance', 'बकाया खर्ची / एडवांस');

  // More & Profile
  String get workforceBilling => t('Workforce & Billing', 'कर्मचारी और बिलिंग');
  String get preferencesAccount => t('Preferences & Account', 'सेटिंग्स और खाता');
  String get darkMode => t('Dark Mode', 'डार्क मोड');
  String get appLanguage => t('App Language', 'ऐप की भाषा');
  String get appTour => t('App Tour & Onboarding', 'ऐप परिचय (Onboarding)');
  String get appTourSub => t('View feature walkthrough', 'ऐप की जानकारी देखें');
  String get signOut => t('Sign Out', 'लॉग आउट');
  String get editProfile => t('Edit Profile', 'प्रोफ़ाइल संपादित करें');
  String get saveChanges => t('Save Changes', 'बदलाव सहेजें');

  // User Access & Roles
  String get userAccess => t('User Access & Roles', 'यूज़र एक्सेस और रोल');
  String get userAccessSub => t('Assign login email, password & role for supervisors', 'साइट मैनेजर/सुपरवाइजर को लॉगिन एक्सेस और रोल दें');
  String get grantAccess => t('Grant Access', 'एक्सेस दें');
  String get grantLoginAccess => t('Grant Login Access', 'नया लॉगिन एक्सेस दें');
  String get selectRole => t('Assign Role', 'रोल चुनें');
  String get roleSiteManager => t('Site Manager / Supervisor', 'साइट मैनेजर / सुपरवाइजर');
  String get roleAdmin => t('Admin (Full Access)', 'एडमिन (पूर्ण अधिकार)');
  String get searchUsers => t('Search users by name or email...', 'नाम या ईमेल से यूज़र खोजें...');
  String get accessGranted => t('Login access granted!', 'लॉगिन एक्सेस सफलतापूर्वक दे दिया गया!');
  String get activeStatus => t('Active', 'सक्रिय');
  String get inactiveStatus => t('Inactive', 'निष्क्रिय');
  String get removeUser => t('Remove Access', 'एक्सेस हटाएँ');
  String get removeUserConfirm => t('Remove login access for this user?', 'क्या आप इस यूज़र का लॉगिन एक्सेस हटाना चाहते हैं?');

  // Visual Help Banners
  String get showGuide => t('Show Guide', 'गाइड देखें');
  String get guideDashboardTitle => t('Quick Site Guide', 'त्वरित कार्य गाइड');
  String get guideDashboardDesc => t(
        'Mark daily attendance, add new sites, approve material requests, and view live ERP metrics in one tap.',
        'दैनिक उपस्थिति लगाएँ, नई साइट जोड़ें, सामग्री माँग स्वीकृत करें और लाइव ERP डेटा एक टैप में देखें।',
      );
  String get guideAttendanceTitle => t('How to Mark Attendance', 'उपस्थिति कैसे लगाएँ?');
  String get guideAttendanceDesc => t(
        'Tap Green (P) = Present, Red (A) = Absent, Amber (H) = Half Day. Use + / - to add overtime hours.',
        'हरा (P) = उपस्थित, लाल (A) = अनुपस्थित, पीला (H) = आधा दिन। ओवरटाइम के लिए + / - दबाएँ।',
      );
  String get guideInvoicesTitle => t('GST Billing & PDF Share', 'GST बिल और PDF शेयर');
  String get guideInvoicesDesc => t(
        'Tap "+ Create Invoice" to build an item-wise GST bill, record payments, and share A4 PDF on WhatsApp.',
        '"+ नया इनवॉइस" दबाकर आइटम-वार GST बिल बनाएँ, भुगतान दर्ज करें और WhatsApp पर A4 PDF भेजें।',
      );

  // First-Install Interactive App Tour
  String get tourDone => t('Got It', 'समझ गया');
  String get tourBack => t('Back', 'पीछे');
  String tourStep(int current, int total) => t('Step $current of $total', 'चरण $current / $total');

  String get tour1Title => t('Welcome to Home Dashboard', 'होम डैशबोर्ड में स्वागत है');
  String get tour1Desc => t(
        'See live attendance counts, active sites, monthly billing, quick actions, and pending approvals in one glance.',
        'यहाँ से आज की उपस्थिति, सक्रिय साइटें, मासिक बिलिंग, त्वरित कार्य और पेंडिंग स्वीकृतियाँ एक नज़र में देखें।',
      );
  String get tour2Title => t('Mark Daily Attendance', 'दैनिक उपस्थिति लगाएँ');
  String get tour2Desc => t(
        'Tap here to mark workers Present (P), Absent (A), Half Day (H), or add overtime — synced live with the web.',
        'यहाँ से एक टैप में वर्कर को उपस्थित (P), अनुपस्थित (A), आधा दिन (H) और ओवरटाइम दर्ज करें — वेबसाइट के साथ लाइव सिंक।',
      );
  String get tour3Title => t('GST Invoices & Billing', 'GST इनवॉइस और बिलिंग');
  String get tour3Desc => t(
        'Create item-wise GST Tax Invoices, track payments, and share professional A4 PDFs directly on WhatsApp.',
        'आइटम-वार GST बिल बनाएँ, भुगतान दर्ज करें और सीधे WhatsApp पर A4 PDF शेयर करें।',
      );
  String get tour4Title => t('Site Operations & Materials', 'साइट कार्य और सामग्री');
  String get tour4Desc => t(
        'Submit site material requests, log BOQ measurements, and record daily site expenses anytime.',
        'साइट से सामग्री की माँग भेजें, BOQ माप दर्ज करें और दैनिक साइट खर्च यहीं से ट्रैक करें।',
      );
  String get tour5Title => t('Menu, Payroll & User Access', 'मेनू, वेतन और यूज़र एक्सेस');
  String get tour5Desc => t(
        'Add workers, generate Salary Slips & QR Certificates, switch language (Hindi/EN), or grant supervisor login access.',
        'कर्मचारी जोड़ें, सैलरी स्लिप व QR सर्टिफिकेट बनाएँ, भाषा (हिन्दी/EN) बदलें और सुपरवाइजर को लॉगिन एक्सेस दें।',
      );

  // About App
  String get aboutApp => t('About App', 'ऐप के बारे में');
  String get aboutAppSub => t('Version & developer info', 'वर्जन और डेवलपर जानकारी');
  String get designedByLabel => t('Designed & Developed by', 'डिज़ाइन एवं डेवलप');
  String get versionLabel => t('Version', 'वर्जन');

  // Phone/Email Login & Site-Wise Access
  String get emailOrPhoneLabel => t('Email or Phone Number', 'ईमेल या फ़ोन नंबर');
  String get enterEmailOrPhone => t('Enter email or 10-digit phone', 'ईमेल या 10 अंकों का फ़ोन नंबर दर्ज करें');
  String get enterValidEmailOrPhone => t('Enter a valid email or 10-digit phone number', 'सही ईमेल या 10 अंकों का फ़ोन नंबर डालें');
  String get assignSites => t('Assign Site(s)', 'साइट चुनें (जिम्मेदारी)');
  String get allRoles => t('All', 'सभी');
  String get mySiteDetails => t('My Assigned Site Details', 'मेरी साइट का विवरण');
  String get siteDetails => t('Site Details', 'साइट विवरण');
  String get employeesOnSite => t('Employees on Site', 'साइट के कर्मचारी');
  String get addEmployeeToSite => t('Add / Assign Employee', 'साइट पर कर्मचारी जोड़ें');
  String get assignExistingWorker => t('Assign Existing Employee', 'मौजूदा कर्मचारी चुनें');
  String get removeFromSite => t('Remove from Site', 'साइट से हटाएँ');
  String get unassigned => t('Unassigned', 'अनअसाइंड');
  String get allSitesLabel => t('All Sites', 'सभी साइटें');

  // Contractor Site Command Center (Tools, Attendance, Salary)
  String get toolsAndMaterials => t('Tools & Materials', 'टूल्स और सामग्री');
  String get allocateToolMaterial => t('Allocate Tool / Material', 'टूल / सामग्री भेजें');
  String get returnToStock => t('Return to Stock', 'स्टॉक में वापस लें');
  String get employeesAndSalary => t('Employees & Salary', 'कर्मचारी और वेतन');
  String get siteSummaryTab => t('Site Summary', 'साइट सारांश');
  String get monthEarnedLabel => t('Month Salary', 'माह का वेतन');
  String get transferSuccess => t('Worker site updated', 'वर्कर की साइट बदल दी गई');
}
