import 'dart0:io';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize local Hive database for offline storage
  await Hive.initFlutter();
  await Hive.openBox('settingsBox');
  await Hive.openBox('kukuFarmRecordsBox');

  runApp(
    ChangeNotifierProvider(
      create: (_) => AppSettingsNotifier(),
      child: const KukuFarmApp(),
    ),
  );
}

// ==========================================
// 1. STATE MANAGEMENT (THEMES, FONTS, LANG)
// ==========================================
class AppSettingsNotifier extends ChangeNotifier {
  final Box _box = Hive.box('settingsBox');

  String get themeMode => _box.get('themeMode', defaultValue: 'green');
  String get fontChoice => _box.get('fontChoice', defaultValue: 'sans');
  String get language => _box.get('language', defaultValue: 'en');
  String? get profileImagePath => _box.get('profileImagePath');

  void setTheme(String mode) {
    _box.put('themeMode', mode);
    notifyListeners();
  }

  void setFont(String font) {
    _box.put('fontChoice', font);
    notifyListeners();
  }

  void setLanguage(String lang) {
    _box.put('language', lang);
    notifyListeners();
  }

  void setProfileImage(String path) {
    _box.put('profileImagePath', path);
    notifyListeners();
  }

  // Dynamic Font Selector
  TextStyle getSelectedFont({double? fontSize, FontWeight? fontWeight, Color? color}) {
    switch (fontChoice) {
      case 'serif':
        return GoogleFonts.merriweather(fontSize: fontSize, fontWeight: fontWeight, color: color);
      case 'mono':
        return GoogleFonts.firaCode(fontSize: fontSize, fontWeight: fontWeight, color: color);
      case 'sans':
      default:
        return GoogleFonts.inter(fontSize: fontSize, fontWeight: fontWeight, color: color);
    }
  }

  // Visual Themes
  ThemeData get currentTheme {
    switch (themeMode) {
      case 'dark':
        return ThemeData.dark().copyWith(
          scaffoldBackgroundColor: const Color(0xFF0F172A),
          cardColor: const Color(0xFF1E293B),
          primaryColor: const Color(0xFF38BDF8),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF38BDF8),
            secondary: Color(0xFF818CF8),
            surface: Color(0xFF1E293B),
          ),
        );
      case 'light':
        return ThemeData.light().copyWith(
          scaffoldBackgroundColor: const Color(0xFFF1F5F9),
          cardColor: Colors.white,
          primaryColor: const Color(0xFF059669),
          colorScheme: const ColorScheme.light(
            primary: Color(0xFF059669),
            secondary: Color(0xFF10B981),
            surface: Colors.white,
          ),
        );
      case 'green':
      default:
        return ThemeData.dark().copyWith(
          scaffoldBackgroundColor: const Color(0xFF022C22),
          cardColor: const Color(0xFF064E3B),
          primaryColor: const Color(0xFF34D399),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF34D399),
            secondary: Color(0xFF059669),
            surface: Color(0xFF064E3B),
          ),
        );
    }
  }
}

// ==========================================
// 2. MAIN APP ENTRY POINT
// ==========================================
class KukuFarmApp extends StatelessWidget {
  const KukuFarmApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<AppSettingsNotifier>(context);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'KukuFarm',
      theme: settings.currentTheme,
      home: const HomeScreen(),
    );
  }
}

// ==========================================
// 3. KUKUFARM HOME SCREEN
// ==========================================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _picker = ImagePicker();

  // Overview inputs
  final _arrivalDateController = TextEditingController();
  final _totalChicksController = TextEditingController();

  // Days 1 to 42 Daily Inputs
  final List<TextEditingController> _mortalityControllers = List.generate(42, (_) => TextEditingController());
  final List<TextEditingController> _feedControllers = List.generate(42, (_) => TextEditingController());

  // Feed Bags & Costs
  final _starterBags = TextEditingController(); final _starterCost = TextEditingController();
  final _growerBags = TextEditingController(); final _growerCost = TextEditingController();
  final _finisherPelletsBags = TextEditingController(); final _finisherPelletsCost = TextEditingController();
  final _finisherMashBags = TextEditingController(); final _finisherMashCost = TextEditingController();

  // Heating & Litter Supplies
  final _briquettesBags = TextEditingController(); final _briquettesCost = TextEditingController();
  final _charcoalBags = TextEditingController(); final _charcoalCost = TextEditingController();
  final _sawdustBags = TextEditingController(); final _sawdustCost = TextEditingController();

  // Utilities & Extras
  final _electricityController = TextEditingController();
  final List<TextEditingController> _vitaminsControllers = List.generate(4, (_) => TextEditingController());

  int _liveMortalitySum = 0;
  double _liveFeedSum = 0.0;

  @override
  void initState() {
    super.initState();
    // Re-calculate totals live as the user edits days 1 to 42
    for (int i = 0; i < 42; i++) {
      _mortalityControllers[i].addListener(_recalculateTotals);
      _feedControllers[i].addListener(_recalculateTotals);
    }
  }

  void _recalculateTotals() {
    int mortSum = 0;
    double feedSum = 0.0;
    for (int i = 0; i < 42; i++) {
      mortSum += int.tryParse(_mortalityControllers[i].text) ?? 0;
      feedSum += double.tryParse(_feedControllers[i].text) ?? 0.0;
    }
    setState(() {
      _liveMortalitySum = mortSum;
      _liveFeedSum = feedSum;
    });
  }

  Future<void> _pickProfileImage(AppSettingsNotifier settings) async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      settings.setProfileImage(image.path);
    }
  }

  void _saveKukuFarmRecord() {
    final box = Hive.box('kukuFarmRecordsBox');

    final recordPayload = {
      'arrivalDate': _arrivalDateController.text,
      'totalChicks': _totalChicksController.text,
      'calculatedTotalMortality': _liveMortalitySum,
      'calculatedTotalFeedKg': _liveFeedSum,
      'dailyMortality': _mortalityControllers.map((c) => c.text).toList(),
      'dailyFeed': _feedControllers.map((c) => c.text).toList(),
      'starterBags': _starterBags.text,
      'starterCost': _starterCost.text,
      'growerBags': _growerBags.text,
      'growerCost': _growerCost.text,
      'finisherPelletsBags': _finisherPelletsBags.text,
      'finisherPelletsCost': _finisherPelletsCost.text,
      'finisherMashBags': _finisherMashBags.text,
      'finisherMashCost': _finisherMashCost.text,
      'briquettesBags': _briquettesBags.text,
      'briquettesCost': _briquettesCost.text,
      'charcoalBags': _charcoalBags.text,
      'charcoalCost': _charcoalCost.text,
      'sawdustBags': _sawdustBags.text,
      'sawdustCost': _sawdustCost.text,
      'vitamins': _vitaminsControllers.map((c) => c.text).toList(),
      'electricity': _electricityController.text,
      'timestamp': DateTime.now().toIso8601String(),
    };

    box.add(recordPayload);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).primaryColor,
        content: const Text(
          'KukuFarm Record Saved Locally!',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<AppSettingsNotifier>(context);
    final isEn = settings.language == 'en';
    final primaryColor = Theme.of(context).primaryColor;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: Row(
          children: [
            Icon(Icons.egg_alt_rounded, color: primaryColor),
            const SizedBox(width: 8),
            Text(
              'KukuFarm',
              style: settings.getSelectedFont(fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: Icon(Icons.tune_rounded, color: primaryColor),
              onPressed: () => _openSettingsModal(context, settings),
            ),
          )
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            
            // FARMER PROFILE & BATCH OVERVIEW CARD
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: primaryColor.withOpacity(0.3), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _pickProfileImage(settings),
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: primaryColor.withOpacity(0.2),
                          backgroundImage: settings.profileImagePath != null
                              ? FileImage(File(settings.profileImagePath!))
                              : null,
                          child: settings.profileImagePath == null
                              ? Icon(Icons.person_rounded, size: 36, color: primaryColor)
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: primaryColor,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.camera_alt, size: 12, color: Colors.black),
                          ),
                        )
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEn ? 'KukuFarm Batch Tracker' : 'Ufuatiliaji wa Kuku',
                          style: settings.getSelectedFont(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: primaryColor.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${isEn ? "Dead" : "Vifo"}: $_liveMortalitySum',
                                style: settings.getSelectedFont(fontSize: 11, fontWeight: FontWeight.bold, color: primaryColor),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: primaryColor.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${isEn ? "Feed" : "Chakula"}: ${_liveFeedSum.toStringAsFixed(1)} kg',
                                style: settings.getSelectedFont(fontSize: 11, fontWeight: FontWeight.bold, color: primaryColor),
                              ),
                            ),
                          ],
                        )
                      ],
                    ),
                  )
                ],
              ),
            ),
            const SizedBox(height: 16),

            // GENERAL INFORMATION CARD
            _buildSectionLabel(isEn ? 'Arrival Overview' : 'Taarifa za Kuwasili', settings),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Row(
                  children: [
                    Expanded(child: _buildInputField(_arrivalDateController, isEn ? 'Arrival Date' : 'Tarehe ya Kuwasili', settings)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildInputField(_totalChicksController, isEn ? 'Total Chicks' : 'Jumla ya Kuku', settings, isNum: true)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // DAYS 1 TO 42 COLUMN TABLE LIST
            _buildSectionLabel(isEn ? 'Daily Records (Days 1 to 42)' : 'Orodha ya Siku (1 hadi 42)', settings),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  children: [
                    // Column Header
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          SizedBox(width: 60, child: Text(isEn ? 'Day' : 'Siku', style: settings.getSelectedFont(fontWeight: FontWeight.bold, fontSize: 12))),
                          Expanded(child: Text(isEn ? 'Mortality / Day' : 'Vifo Kwa Siku', style: settings.getSelectedFont(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.center)),
                          const SizedBox(width: 8),
                          Expanded(child: Text(isEn ? 'Feed Intake (Kg)' : 'Chakula (Kg)', style: settings.getSelectedFont(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.center)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Scrollable 1 to 42 Column List
                    SizedBox(
                      height: 300,
                      child: ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: 42,
                        itemBuilder: (context, index) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3.0),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 60,
                                  child: Text('Day ${index + 1}', style: settings.getSelectedFont(fontSize: 12, fontWeight: FontWeight.w600)),
                                ),
                                Expanded(child: _buildInputField(_mortalityControllers[index], '0', settings, isNum: true)),
                                const SizedBox(width: 8),
                                Expanded(child: _buildInputField(_feedControllers[index], '0.0', settings, isNum: true)),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // FEED CONSUMPTION & COST SECTION
            _buildSectionLabel(isEn ? 'Feed Usage & Cost' : 'Chakula na Gharama', settings),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  children: [
                    _buildCostRow('Starter Crumbs', _starterBags, _starterCost, settings),
                    _buildCostRow('Grower Pellets', _growerBags, _growerCost, settings),
                    _buildCostRow('Finisher Pellets', _finisherPelletsBags, _finisherPelletsCost, settings),
                    _buildCostRow('Finisher Mash', _finisherMashBags, _finisherMashCost, settings),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // HEATING & LITTER MANAGEMENT SECTION
            _buildSectionLabel(isEn ? 'Heating & Litter Supplies' : 'Joto na Maranda', settings),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  children: [
                    _buildCostRow('Briquettes', _briquettesBags, _briquettesCost, settings),
                    _buildCostRow('Charcoal', _charcoalBags, _charcoalCost, settings),
                    _buildCostRow('Sawdust', _sawdustBags, _sawdustCost, settings),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // VITAMINS & UTILITIES SECTION
            _buildSectionLabel(isEn ? 'Vitamins & Utilities' : 'Vitamini na Umeme', settings),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  children: [
                    ...List.generate(4, (index) => Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: _buildInputField(_vitaminsControllers[index], '${isEn ? "Vitamin" : "Vitamini"} #${index + 1}', settings),
                    )),
                    const Divider(height: 20),
                    _buildInputField(_electricityController, isEn ? 'Electricity Bill (KSH)'
