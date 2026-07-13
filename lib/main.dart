import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
      ],
      child: const DentalApp(),
    ),
  );
}

class DentalApp extends StatelessWidget {
  const DentalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ApexDental - Premium Clinic SaaS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F1923),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF0D9488),
          secondary: Color(0xFF14B8A6),
          surface: Color(0xFF1A2634),
          error: Color(0xFFF43F5E),
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFF1A2634),
          elevation: 4,
          margin: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        ),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(fontFamily: 'Outfit', fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white),
          headlineMedium: TextStyle(fontFamily: 'Outfit', fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
          bodyLarge: TextStyle(fontFamily: 'Inter', fontSize: 16, color: Color(0xFFE2E8F0)),
          bodyMedium: TextStyle(fontFamily: 'Inter', fontSize: 14, color: Color(0xFF94A3B8)),
        ),
      ),
      home: const AuthWrapper(),
    );
  }
}

// ==========================================
// PREMIUM INTERACTIVE HOVER WIDGET
// ==========================================
class AnimatedPremiumCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scaleFactor;
  final Color? borderColor;

  const AnimatedPremiumCard({
    super.key,
    required this.child,
    this.onTap,
    this.scaleFactor = 1.02,
    this.borderColor,
  });

  @override
  State<AnimatedPremiumCard> createState() => _AnimatedPremiumCardState();
}

class _AnimatedPremiumCardState extends State<AnimatedPremiumCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    const defaultBorder = Color(0xFF243040);
    final hoverBorder = widget.borderColor ?? const Color(0xFF14B8A6);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _isHovered ? widget.scaleFactor : 1.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          child: Material(
            color: const Color(0xFF1A2634),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: _isHovered ? hoverBorder : defaultBorder,
                width: 1.5,
              ),
            ),
            elevation: _isHovered ? 12 : 4,
            shadowColor: _isHovered
                ? (widget.borderColor ?? const Color(0xFF0D9488)).withValues(alpha: 0.3)
                : Colors.black.withValues(alpha: 0.4),
            clipBehavior: Clip.antiAlias,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

// ==========================================
// SHARED BUTTON STYLE
// ==========================================
ButtonStyle tealButtonStyle({EdgeInsets? padding}) {
  return ElevatedButton.styleFrom(
    backgroundColor: const Color(0xFF0D9488),
    foregroundColor: Colors.white,
    padding: padding ?? const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
  );
}

ButtonStyle dangerButtonStyle() {
  return ElevatedButton.styleFrom(
    backgroundColor: const Color(0xFFF43F5E),
    foregroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  );
}

ButtonStyle secondaryButtonStyle() {
  return ElevatedButton.styleFrom(
    backgroundColor: const Color(0xFF1A2634),
    foregroundColor: const Color(0xFF14B8A6),
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    side: const BorderSide(color: Color(0xFF243040)),
  );
}

// ==========================================
// STATE MANAGEMENT & API SERVICE
// ==========================================
class AppState extends ChangeNotifier {
  String apiUrl = 'http://localhost:5000';
  String wsUrl = 'ws://localhost:5000';
  
  String? token;
  Map<String, dynamic>? user;
  WebSocketChannel? _wsChannel;
  List<Map<String, dynamic>> alerts = [];

  // Super Admin Data
  List<dynamic> tenants = [];
  List<dynamic> subscriptions = [];

  // Tenant/Hospital Configurations
  Map<String, dynamic>? hospitalConfig;
  List<dynamic> branches = [];
  List<dynamic> departments = [];
  List<dynamic> services = [];
  List<dynamic> doctors = [];
  List<dynamic> staffList = [];

  // Live Queue & Scheduling
  List<dynamic> dailyQueue = [];
  List<dynamic> slots = [];
  List<dynamic> patientAppointments = [];

  // Billing
  List<dynamic> revenueBySvc = [];
  List<dynamic> revenueByDoc = [];
  List<dynamic> revenueOverTime = [];

  // Patient profile
  Map<String, dynamic>? patientProfile;
  List<dynamic> clinicalHistory = [];

  // Doctor requests
  List<dynamic> doctorLeaveRequests = [];
  List<dynamic> doctorCancelRequests = [];

  // Admin requests
  List<dynamic> adminLeaveRequests = [];
  List<dynamic> adminCancelRequests = [];
  List<dynamic> adminPatients = [];
  List<dynamic> inventory = [];

  AppState() {
    _loadSession();
  }

  Future<void> _loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString('jwt_token');
    final userStr = prefs.getString('user_data');
    if (userStr != null) {
      user = jsonDecode(userStr);
      _initWebSocket();
      fetchDashboardData();
    }
    notifyListeners();
  }

  Future<void> _saveSession(String jwtToken, Map<String, dynamic> userData) async {
    final prefs = await SharedPreferences.getInstance();
    token = jwtToken;
    user = userData;
    await prefs.setString('jwt_token', jwtToken);
    await prefs.setString('user_data', jsonEncode(userData));
    _initWebSocket();
    fetchDashboardData();
    notifyListeners();
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
    await prefs.remove('user_data');
    token = null;
    user = null;
    _wsChannel?.sink.close();
    _wsChannel = null;
    alerts.clear();
    notifyListeners();
  }

  void setUrls(String api, String ws) {
    apiUrl = api;
    wsUrl = ws;
    notifyListeners();
  }

  void _initWebSocket() {
    if (_wsChannel != null) _wsChannel!.sink.close();
    try {
      _wsChannel = WebSocketChannel.connect(Uri.parse(wsUrl));
      _wsChannel!.stream.listen((message) {
        final data = jsonDecode(message);
        _handleWebSocketMessage(data);
      }, onError: (e) {
        print("WS connection error: $e");
      });
    } catch (e) {
      print("WS failed to connect: $e");
    }
  }

  void _handleWebSocketMessage(Map<String, dynamic> data) {
    if (data['tenantId'] != null && data['tenantId'] != user?['tenantId']) {
      return;
    }

    if (data['type'] == 'DELAY_UPDATED') {
      alerts.insert(0, {
        'title': 'Doctor Running Late',
        'message': 'Your doctor is delayed by ${data['delayMinutes']} minutes.',
        'time': DateTime.now().toLocal()
      });
      fetchDashboardData();
    } else if (data['type'] == 'PATIENT_CHECKED_IN' || data['type'] == 'BOOKING_CANCELLED' || data['type'] == 'BOOKING_CREATED') {
      fetchDashboardData();
    }
    notifyListeners();
  }

  void dismissAlert(int index) {
    alerts.removeAt(index);
    notifyListeners();
  }

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
    if (user != null && user!['tenantId'] != null) 'x-tenant-id': user!['tenantId'],
  };

  // Login - supports email or phone
  Future<bool> login(String identifier, String password, String subdomain) async {
    try {
      final res = await http.post(
        Uri.parse('$apiUrl/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'identifier': identifier, 'password': password, 'subdomain': subdomain}),
      );
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        await _saveSession(body['token'], body['user']);
        return true;
      }
      return false;
    } catch (e) {
      print(e);
      return false;
    }
  }

  // Register Patient
  Future<Map<String, dynamic>> registerPatient({
    required String tenantId,
    String? email,
    required String password,
    required String firstName,
    required String lastName,
    required String phone,
    required String medicalHistory,
    required List<String> allergies,
    required String insuranceProvider,
    required String insurancePolicy,
    required Map<String, dynamic> customFields,
  }) async {
    try {
      final res = await http.post(
        Uri.parse('$apiUrl/api/auth/register-patient'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'tenantId': tenantId,
          'email': email ?? '',
          'password': password,
          'firstName': firstName,
          'lastName': lastName,
          'phone': phone,
          'medicalHistory': medicalHistory,
          'allergies': allergies,
          'insuranceProvider': insuranceProvider,
          'insurancePolicy': insurancePolicy,
          'customFields': customFields
        }),
      );
      return jsonDecode(res.body);
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  // Fetch Dashboard items based on Roles
  Future<void> fetchDashboardData() async {
    if (token == null || user == null) return;

    if (user!['role'] == 'super_admin') {
      await fetchSuperAdminData();
    } else if (user!['role'] == 'hospital_admin') {
      await fetchHospitalAdminData();
      await fetchQueue();
      await fetchBillingReports();
      await fetchAdminRequests();
      await fetchAdminPatients();
      await fetchInventory();
    } else if (user!['role'] == 'doctor') {
      await fetchQueue();
      await fetchHospitalAdminData();
      await fetchDoctorRequests();
      await fetchInventory();
    } else if (user!['role'] == 'staff') {
      await fetchQueue();
      await fetchHospitalAdminData();
      await fetchInventory();
    } else if (user!['role'] == 'patient') {
      await fetchPatientAppointments();
      await fetchHospitalAdminData();
      await fetchPatientProfile();
      await fetchClinicalHistory();
    }
  }

  Future<void> fetchSuperAdminData() async {
    try {
      final resHosp = await http.get(Uri.parse('$apiUrl/api/super/hospitals'), headers: _headers);
      final resSubs = await http.get(Uri.parse('$apiUrl/api/super/subscriptions'), headers: _headers);
      if (resHosp.statusCode == 200) tenants = jsonDecode(resHosp.body);
      if (resSubs.statusCode == 200) subscriptions = jsonDecode(resSubs.body);
      notifyListeners();
    } catch (e) {
      print(e);
    }
  }

  Future<bool> createHospital(String name, String subdomain, String subscriptionId) async {
    try {
      final res = await http.post(
        Uri.parse('$apiUrl/api/super/hospitals'),
        headers: _headers,
        body: jsonEncode({'name': name, 'subdomain': subdomain, 'subscriptionId': subscriptionId}),
      );
      if (res.statusCode == 201) { fetchSuperAdminData(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<void> fetchHospitalAdminData() async {
    try {
      final confRes = await http.get(Uri.parse('$apiUrl/api/tenant/config'), headers: _headers);
      final branchRes = await http.get(Uri.parse('$apiUrl/api/tenant/branches'), headers: _headers);
      final deptRes = await http.get(Uri.parse('$apiUrl/api/tenant/departments'), headers: _headers);
      final svcRes = await http.get(Uri.parse('$apiUrl/api/tenant/services'), headers: _headers);
      final docRes = await http.get(Uri.parse('$apiUrl/api/tenant/doctors'), headers: _headers);
      final staffRes = await http.get(Uri.parse('$apiUrl/api/tenant/staff'), headers: _headers);

      if (confRes.statusCode == 200) hospitalConfig = jsonDecode(confRes.body);
      if (branchRes.statusCode == 200) branches = jsonDecode(branchRes.body);
      if (deptRes.statusCode == 200) departments = jsonDecode(deptRes.body);
      if (svcRes.statusCode == 200) services = jsonDecode(svcRes.body);
      if (docRes.statusCode == 200) doctors = jsonDecode(docRes.body);
      if (staffRes.statusCode == 200) staffList = jsonDecode(staffRes.body);
      notifyListeners();
    } catch (e) { print(e); }
  }

  Future<bool> updateHospitalConfig(List<dynamic> dynamicFields, Map<String, dynamic> settings) async {
    try {
      final res = await http.put(Uri.parse('$apiUrl/api/tenant/config'), headers: _headers,
        body: jsonEncode({'customRegistrationConfig': dynamicFields, 'settings': settings}));
      if (res.statusCode == 200) { fetchHospitalAdminData(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> addBranch(String name, String address, String phone) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/tenant/branches'), headers: _headers,
        body: jsonEncode({'name': name, 'address': address, 'phone': phone}));
      if (res.statusCode == 201) { fetchHospitalAdminData(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> addService(String name, String departmentId, int duration, double price, String insCode) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/tenant/services'), headers: _headers,
        body: jsonEncode({'name': name, 'departmentId': departmentId, 'durationMinutes': duration, 'price': price, 'insuranceCode': insCode}));
      if (res.statusCode == 201) { fetchHospitalAdminData(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> addDoctor(String email, String password, String firstName, String lastName, String specialization, String bio, List<Map<String, dynamic>> schedules) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/tenant/doctors'), headers: _headers,
        body: jsonEncode({'email': email, 'password': password, 'firstName': firstName, 'lastName': lastName,
          'specialization': specialization, 'bio': bio, 'schedules': schedules}));
      if (res.statusCode == 201) { fetchHospitalAdminData(); return true; }
      return false;
    } catch (e) { return false; }
  }

  // Queue Operations
  Future<void> fetchQueue() async {
    try {
      final res = await http.get(Uri.parse('$apiUrl/api/clinic/queue'), headers: _headers);
      if (res.statusCode == 200) { dailyQueue = jsonDecode(res.body); notifyListeners(); }
    } catch (e) { print(e); }
  }

  Future<bool> checkInPatient(String appointmentId) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/clinic/checkin'), headers: _headers,
        body: jsonEncode({'appointmentId': appointmentId}));
      if (res.statusCode == 200) { fetchQueue(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> declareDoctorDelay(String doctorId, int delayMinutes) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/clinic/doctor/delay'), headers: _headers,
        body: jsonEncode({'doctorId': doctorId, 'delayMinutes': delayMinutes}));
      if (res.statusCode == 200) { fetchQueue(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> startConsultation(String appointmentId) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/clinic/start-consultation'), headers: _headers,
        body: jsonEncode({'appointmentId': appointmentId}));
      return res.statusCode == 200;
    } catch (e) { return false; }
  }

  Future<bool> completeTreatment({required String appointmentId, required String diagnosis, required String notes, required List<Map<String, dynamic>> medications}) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/clinic/complete-treatment'), headers: _headers,
        body: jsonEncode({'appointmentId': appointmentId, 'diagnosis': diagnosis, 'procedureNotes': notes, 'medications': medications}));
      if (res.statusCode == 200) { fetchQueue(); return true; }
      return false;
    } catch (e) { return false; }
  }

  // Booking & Slots
  Future<void> fetchAvailableSlots(String doctorId, String branchId, String date) async {
    try {
      final res = await http.get(
        Uri.parse('$apiUrl/api/booking/slots?doctorId=$doctorId&branchId=$branchId&date=$date'),
        headers: _headers);
      if (res.statusCode == 200) { slots = jsonDecode(res.body); notifyListeners(); }
    } catch (e) { print(e); }
  }

  Future<Map<String, dynamic>> bookAppointment({required String doctorId, required String branchId, required String serviceId, required String scheduledDate, required String startTime}) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/booking/book'), headers: _headers,
        body: jsonEncode({'patientProfileId': user!['profileId'], 'doctorId': doctorId, 'branchId': branchId, 'serviceId': serviceId, 'scheduledDate': scheduledDate, 'scheduledStartTime': startTime}));
      if (res.statusCode == 201) {
        fetchPatientAppointments();
        return {'success': true, 'data': jsonDecode(res.body)};
      } else {
        return {'success': false, 'error': jsonDecode(res.body)['error']};
      }
    } catch (e) { return {'success': false, 'error': e.toString()}; }
  }

  Future<bool> cancelAppointment(String appointmentId, String reason) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/booking/cancel'), headers: _headers,
        body: jsonEncode({'appointmentId': appointmentId, 'reason': reason}));
      if (res.statusCode == 200) { fetchPatientAppointments(); fetchQueue(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<void> fetchPatientAppointments() async {
    try {
      final res = await http.get(Uri.parse('$apiUrl/api/patient/appointments'), headers: _headers);
      if (res.statusCode == 200) { patientAppointments = jsonDecode(res.body); notifyListeners(); }
    } catch (e) { print(e); }
  }

  // Patient Profile
  Future<void> fetchPatientProfile() async {
    try {
      final res = await http.get(Uri.parse('$apiUrl/api/patient/profile'), headers: _headers);
      if (res.statusCode == 200) { patientProfile = jsonDecode(res.body); notifyListeners(); }
    } catch (e) { print(e); }
  }

  Future<bool> updatePatientProfile(Map<String, dynamic> data) async {
    try {
      final res = await http.put(Uri.parse('$apiUrl/api/patient/profile'), headers: _headers, body: jsonEncode(data));
      if (res.statusCode == 200) { fetchPatientProfile(); return true; }
      return false;
    } catch (e) { return false; }
  }

  // Clinical History
  Future<void> fetchClinicalHistory() async {
    try {
      final res = await http.get(Uri.parse('$apiUrl/api/patient/clinical-history'), headers: _headers);
      if (res.statusCode == 200) { clinicalHistory = jsonDecode(res.body); notifyListeners(); }
    } catch (e) { print(e); }
  }

  // Doctor Requests
  Future<bool> requestDoctorLeave(String date, String reason) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/doctor/leave-request'), headers: _headers,
        body: jsonEncode({'leaveDate': date, 'reason': reason}));
      if (res.statusCode == 201) { fetchDoctorRequests(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> requestCancelAppointment(String appointmentId, String reason) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/doctor/cancel-request'), headers: _headers,
        body: jsonEncode({'appointmentId': appointmentId, 'reason': reason}));
      if (res.statusCode == 201) { fetchDoctorRequests(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<void> fetchDoctorRequests() async {
    try {
      final res = await http.get(Uri.parse('$apiUrl/api/doctor/my-requests'), headers: _headers);
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        doctorLeaveRequests = body['leaveRequests'];
        doctorCancelRequests = body['cancelRequests'];
        notifyListeners();
      }
    } catch (e) { print(e); }
  }

  // Admin Requests
  Future<void> fetchAdminRequests() async {
    try {
      final lRes = await http.get(Uri.parse('$apiUrl/api/admin/leave-requests'), headers: _headers);
      final cRes = await http.get(Uri.parse('$apiUrl/api/admin/cancel-requests'), headers: _headers);
      if (lRes.statusCode == 200) adminLeaveRequests = jsonDecode(lRes.body);
      if (cRes.statusCode == 200) adminCancelRequests = jsonDecode(cRes.body);
      notifyListeners();
    } catch (e) { print(e); }
  }

  Future<bool> handleLeaveRequest(String id, String status) async {
    try {
      final res = await http.put(Uri.parse('$apiUrl/api/admin/leave-requests/$id'), headers: _headers,
        body: jsonEncode({'status': status}));
      if (res.statusCode == 200) { fetchAdminRequests(); fetchQueue(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> handleCancelRequest(String id, String status) async {
    try {
      final res = await http.put(Uri.parse('$apiUrl/api/admin/cancel-requests/$id'), headers: _headers,
        body: jsonEncode({'status': status}));
      if (res.statusCode == 200) { fetchAdminRequests(); fetchQueue(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> adminCancelAppointment(String appointmentId, String reason) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/admin/cancel-appointment'), headers: _headers,
        body: jsonEncode({'appointmentId': appointmentId, 'reason': reason}));
      if (res.statusCode == 200) { fetchQueue(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<void> fetchAdminPatients() async {
    try {
      final res = await http.get(Uri.parse('$apiUrl/api/admin/patients'), headers: _headers);
      if (res.statusCode == 200) { adminPatients = jsonDecode(res.body); notifyListeners(); }
    } catch (e) { print(e); }
  }

  Future<void> fetchInventory() async {
    try {
      final res = await http.get(Uri.parse('$apiUrl/api/inventory'), headers: _headers);
      if (res.statusCode == 200) { inventory = jsonDecode(res.body); notifyListeners(); }
    } catch (e) { print(e); }
  }

  Future<bool> addInventoryItem(String name, int quantity, int minStock, double price, String category) async {
    try {
      final res = await http.post(
        Uri.parse('$apiUrl/api/inventory'),
        headers: _headers,
        body: jsonEncode({'name': name, 'quantity': quantity, 'minStockLevel': minStock, 'pricePerUnit': price, 'category': category}),
      );
      if (res.statusCode == 201) { await fetchInventory(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> updateInventoryItem(String id, Map<String, dynamic> data) async {
    try {
      final res = await http.put(Uri.parse('$apiUrl/api/inventory/$id'), headers: _headers, body: jsonEncode(data));
      if (res.statusCode == 200) { await fetchInventory(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> deleteInventoryItem(String id) async {
    try {
      final res = await http.delete(Uri.parse('$apiUrl/api/inventory/$id'), headers: _headers);
      if (res.statusCode == 200) { await fetchInventory(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> consumeInventory(List<Map<String, dynamic>> items) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/inventory/consume'), headers: _headers, body: jsonEncode({'items': items}));
      if (res.statusCode == 200) { await fetchInventory(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<bool> adminCreatePatient(Map<String, dynamic> data) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/admin/create-patient'), headers: _headers, body: jsonEncode(data));
      if (res.statusCode == 201) { await fetchAdminPatients(); return true; }
      return false;
    } catch (e) { return false; }
  }

  // Invoice & Payments
  Future<Map<String, dynamic>?> fetchInvoice(String appointmentId) async {
    try {
      final res = await http.get(Uri.parse('$apiUrl/api/billing/invoice/$appointmentId'), headers: _headers);
      if (res.statusCode == 200) return jsonDecode(res.body);
      return null;
    } catch (e) { return null; }
  }

  Future<bool> recordPayment({required String invoiceId, required double amount, required String method, bool isInsurance = false, double? insuranceApproved}) async {
    try {
      final res = await http.post(Uri.parse('$apiUrl/api/billing/pay'), headers: _headers,
        body: jsonEncode({'invoiceId': invoiceId, 'paymentMethod': method, 'amountPaid': amount, 'isInsuranceClaim': isInsurance, 'insuranceApprovedAmount': insuranceApproved}));
      if (res.statusCode == 200) { fetchQueue(); fetchBillingReports(); return true; }
      return false;
    } catch (e) { return false; }
  }

  Future<void> fetchBillingReports() async {
    try {
      final res = await http.get(Uri.parse('$apiUrl/api/billing/report?range=daily'), headers: _headers);
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        revenueBySvc = body['revenueByService'];
        revenueByDoc = body['revenueByDoctor'];
        revenueOverTime = body['revenueOverTime'];
        notifyListeners();
      }
    } catch (e) { print(e); }
  }
}

// ==========================================
// ROUTER WRAPPER
// ==========================================
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context);
    Widget activeScreen;
    if (state.token == null) {
      activeScreen = const LoginScreen();
    } else {
      switch (state.user?['role']) {
        case 'super_admin':
          activeScreen = const SuperAdminDashboard();
          break;
        case 'hospital_admin':
          activeScreen = const HospitalAdminDashboard();
          break;
        case 'doctor':
        case 'staff':
          activeScreen = const DoctorStaffDashboard();
          break;
        case 'patient':
          activeScreen = const PatientDashboard();
          break;
        default:
          activeScreen = const LoginScreen();
      }
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      switchInCurve: Curves.easeInOutCubic,
      switchOutCurve: Curves.easeInOutCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.0, 0.04), end: Offset.zero).animate(animation),
            child: child,
          ),
        );
      },
      child: activeScreen,
    );
  }
}

// ==========================================
// LOGIN SCREEN - Staff (Email) / Patient (Phone) toggle
// ==========================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  final _subdomainController = TextEditingController(text: 'apex');
  final _apiController = TextEditingController(text: 'http://localhost:5000');
  bool _loading = false;
  String? _error;
  bool _isPatientLogin = true; // Default to patient login

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context, listen: false);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 450),
            padding: const EdgeInsets.all(32),
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF1A2634),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF243040), width: 1.5),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 20, offset: const Offset(0, 10))
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.health_and_safety, color: Color(0xFF14B8A6), size: 40),
                      const SizedBox(width: 12),
                      Text('APEX DENTAL', style: Theme.of(context).textTheme.headlineMedium),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('Multi-Tenant Dental Care & Revenue Panel', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF94A3B8))),
                  const SizedBox(height: 24),
                  // Login type toggle
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1923),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() { _isPatientLogin = true; _identifierController.clear(); _error = null; }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: _isPatientLogin ? const Color(0xFF0D9488) : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.person, size: 18, color: _isPatientLogin ? Colors.white : Colors.grey),
                                  const SizedBox(width: 6),
                                  Text('Patient', style: TextStyle(fontWeight: FontWeight.bold, color: _isPatientLogin ? Colors.white : Colors.grey)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() { _isPatientLogin = false; _identifierController.clear(); _error = null; }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: !_isPatientLogin ? const Color(0xFF0D9488) : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.admin_panel_settings, size: 18, color: !_isPatientLogin ? Colors.white : Colors.grey),
                                  const SizedBox(width: 6),
                                  Text('Staff / Admin', style: TextStyle(fontWeight: FontWeight.bold, color: !_isPatientLogin ? Colors.white : Colors.grey)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                      ),
                      child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (!_isPatientLogin) ...[
                    TextField(
                      controller: _subdomainController,
                      decoration: const InputDecoration(
                        labelText: 'Hospital Subdomain',
                        prefixIcon: Icon(Icons.domain),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: _identifierController,
                    keyboardType: _isPatientLogin ? TextInputType.phone : TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: _isPatientLogin ? 'Phone Number' : 'Email Address',
                      prefixIcon: Icon(_isPatientLogin ? Icons.phone : Icons.email),
                      border: const OutlineInputBorder(),
                      hintText: _isPatientLogin ? 'e.g. 456-789-0123' : 'e.g. admin@apex.com',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      prefixIcon: Icon(Icons.lock),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Material(
                    color: Colors.transparent,
                    child: ExpansionTile(
                      title: const Text('API Connection settings', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      children: [
                        TextField(
                          controller: _apiController,
                          decoration: const InputDecoration(labelText: 'API Base URL', border: OutlineInputBorder()),
                          onChanged: (val) { state.setUrls(val, val.replaceAll('http', 'ws')); },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _loading ? null : () async {
                      setState(() { _loading = true; _error = null; });
                      state.setUrls(_apiController.text, _apiController.text.replaceAll('http', 'ws'));
                      bool ok = await state.login(
                        _identifierController.text,
                        _passwordController.text,
                        _isPatientLogin ? '' : _subdomainController.text,
                      );
                      if (!ok) {
                        setState(() { _error = 'Invalid credentials. Please check and try again.'; });
                      }
                      setState(() { _loading = false; });
                    },
                    style: tealButtonStyle(padding: const EdgeInsets.symmetric(vertical: 16)),
                    child: _loading
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Sign In', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () { Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientRegisterScreen())); },
                    child: const Text('New Patient? Create an Account', style: TextStyle(color: Color(0xFF14B8A6))),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// PATIENT REGISTRATION SCREEN
// ==========================================
class PatientRegisterScreen extends StatefulWidget {
  const PatientRegisterScreen({super.key});
  @override
  State<PatientRegisterScreen> createState() => _PatientRegisterScreenState();
}

class _PatientRegisterScreenState extends State<PatientRegisterScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _firstController = TextEditingController();
  final _lastController = TextEditingController();
  final _phoneController = TextEditingController();
  final _medHistoryController = TextEditingController();
  final _allergiesController = TextEditingController();
  final _insuranceProviderController = TextEditingController();
  final _insurancePolicyController = TextEditingController();

  final _tenantId = '223ee451-b0e2-4f36-9b55-6677889900aa';
  bool _loading = false;
  String? _error;
  List<dynamic> _customFieldsConfig = [];
  final Map<String, dynamic> _customInputs = {};

  @override
  void initState() {
    super.initState();
    _loadCustomFields();
  }

  Future<void> _loadCustomFields() async {
    try {
      final state = Provider.of<AppState>(context, listen: false);
      final res = await http.get(Uri.parse('${state.apiUrl}/api/tenant/config/public?tenantId=$_tenantId'));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        setState(() {
          _customFieldsConfig = body['custom_registration_config'] ?? [];
          for (var field in _customFieldsConfig) {
            if (field['type'] == 'boolean') {
              _customInputs[field['id']] = false;
            } else if (field['type'] == 'dropdown') {
              _customInputs[field['id']] = (field['options'] as List).first;
            } else {
              _customInputs[field['id']] = '';
            }
          }
        });
      }
    } catch (e) { print(e); }
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context, listen: false);
    return Scaffold(
      appBar: AppBar(title: const Text('Patient Registration'), backgroundColor: const Color(0xFF1A2634)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 600),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF1A2634),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFF243040)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Join Apex Dental Care', style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                if (_error != null) ...[
                  Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                    child: Text(_error!, style: const TextStyle(color: Colors.redAccent))),
                  const SizedBox(height: 12),
                ],
                TextField(controller: _firstController, decoration: const InputDecoration(labelText: 'First Name *', prefixIcon: Icon(Icons.person))),
                const SizedBox(height: 12),
                TextField(controller: _lastController, decoration: const InputDecoration(labelText: 'Last Name *', prefixIcon: Icon(Icons.person_outline))),
                const SizedBox(height: 12),
                TextField(controller: _phoneController, decoration: const InputDecoration(labelText: 'Phone Number * (used for login)', prefixIcon: Icon(Icons.phone)),
                  keyboardType: TextInputType.phone),
                const SizedBox(height: 12),
                TextField(controller: _emailController, decoration: const InputDecoration(labelText: 'Email Address (optional)', prefixIcon: Icon(Icons.email))),
                const SizedBox(height: 12),
                TextField(controller: _passwordController, obscureText: true, decoration: const InputDecoration(labelText: 'Password *', prefixIcon: Icon(Icons.lock))),
                const SizedBox(height: 24),
                const Text('Medical & Insurance Info', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF14B8A6))),
                const Divider(color: Color(0xFF243040)),
                TextField(controller: _medHistoryController, decoration: const InputDecoration(labelText: 'Medical History Notes')),
                const SizedBox(height: 12),
                TextField(controller: _allergiesController, decoration: const InputDecoration(labelText: 'Allergies (comma separated)')),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: TextField(controller: _insuranceProviderController, decoration: const InputDecoration(labelText: 'Insurance Provider'))),
                  const SizedBox(width: 12),
                  Expanded(child: TextField(controller: _insurancePolicyController, decoration: const InputDecoration(labelText: 'Policy Number'))),
                ]),
                const SizedBox(height: 24),
                if (_customFieldsConfig.isNotEmpty) ...[
                  const Text('Clinic Questionnaire', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF14B8A6))),
                  const Divider(color: Color(0xFF243040)),
                  ..._customFieldsConfig.map((field) {
                    final id = field['id'];
                    final label = field['label'];
                    final type = field['type'];
                    final required = field['required'] ?? false;
                    if (type == 'boolean') {
                      return SwitchListTile(title: Text('$label ${required ? "*" : ""}'), value: _customInputs[id] ?? false, activeColor: const Color(0xFF14B8A6),
                        onChanged: (val) { setState(() { _customInputs[id] = val; }); });
                    } else if (type == 'dropdown') {
                      final opts = (field['options'] as List).map((e) => e.toString()).toList();
                      return Padding(padding: const EdgeInsets.symmetric(vertical: 8.0),
                        child: DropdownButtonFormField<String>(value: _customInputs[id],
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          dropdownColor: const Color(0xFF1A2634),
                          decoration: InputDecoration(labelText: '$label ${required ? "*" : ""}'),
                          items: opts.map((opt) => DropdownMenuItem(value: opt, child: Text(opt, style: const TextStyle(color: Colors.white)))).toList(),
                          onChanged: (val) { setState(() { _customInputs[id] = val; }); }));
                    } else {
                      return Padding(padding: const EdgeInsets.symmetric(vertical: 8.0),
                        child: TextField(decoration: InputDecoration(labelText: '$label ${required ? "*" : ""}'),
                          onChanged: (val) { _customInputs[id] = val; }));
                    }
                  }),
                ],
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: _loading ? null : () async {
                    if (_firstController.text.isEmpty || _lastController.text.isEmpty || _phoneController.text.isEmpty || _passwordController.text.isEmpty) {
                      setState(() { _error = 'First name, last name, phone, and password are required.'; });
                      return;
                    }
                    setState(() { _loading = true; _error = null; });
                    final allergiesList = _allergiesController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
                    final res = await state.registerPatient(
                      tenantId: _tenantId, email: _emailController.text, password: _passwordController.text,
                      firstName: _firstController.text, lastName: _lastController.text, phone: _phoneController.text,
                      medicalHistory: _medHistoryController.text, allergies: allergiesList,
                      insuranceProvider: _insuranceProviderController.text, insurancePolicy: _insurancePolicyController.text,
                      customFields: _customInputs);
                    setState(() { _loading = false; });
                    if (res['error'] != null) {
                      setState(() { _error = res['error']; });
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Account Created! Please login with your phone number.')));
                      Navigator.pop(context);
                    }
                  },
                  style: tealButtonStyle(padding: const EdgeInsets.symmetric(vertical: 16)),
                  child: _loading ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Create Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// SUPER ADMIN DASHBOARD
// ==========================================
class SuperAdminDashboard extends StatefulWidget {
  const SuperAdminDashboard({super.key});
  @override
  State<SuperAdminDashboard> createState() => _SuperAdminDashboardState();
}

class _SuperAdminDashboardState extends State<SuperAdminDashboard> {
  final _hospNameController = TextEditingController();
  final _hospSubController = TextEditingController();
  String? _selectedSubId;

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Super Admin Central Controls'), backgroundColor: const Color(0xFF1A2634),
        actions: [IconButton(icon: const Icon(Icons.logout), onPressed: () => state.logout())]),
      body: Row(children: [
        Expanded(flex: 2, child: Container(padding: const EdgeInsets.all(24), color: const Color(0xFF1A2634),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Create New Clinic', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
            const SizedBox(height: 16),
            TextField(controller: _hospNameController, decoration: const InputDecoration(labelText: 'Clinic Name')),
            const SizedBox(height: 12),
            TextField(controller: _hospSubController, decoration: const InputDecoration(labelText: 'Subdomain')),
            const SizedBox(height: 12),
             DropdownButtonFormField<String>(value: _selectedSubId,
              hint: const Text('Select Subscription', style: TextStyle(color: Colors.white70)),
              style: const TextStyle(color: Colors.white, fontSize: 14),
              dropdownColor: const Color(0xFF1A2634),
              items: state.subscriptions.map((sub) => DropdownMenuItem<String>(value: sub['id'].toString(), child: Text('${sub['name']} (₹${sub['monthly_price']}/mo)', style: const TextStyle(color: Colors.white)))).toList(),
              onChanged: (val) { setState(() { _selectedSubId = val; }); }),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () async {
                if (_hospNameController.text.isNotEmpty && _hospSubController.text.isNotEmpty && _selectedSubId != null) {
                  bool success = await state.createHospital(_hospNameController.text, _hospSubController.text, _selectedSubId!);
                  if (success) { _hospNameController.clear(); _hospSubController.clear();
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Clinic created!'))); }
                }
              },
              style: tealButtonStyle(),
              child: const Text('Create Tenant'),
            ),
          ]))),
        Expanded(flex: 3, child: Container(padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Active Hospital Contracts', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Expanded(child: ListView.builder(itemCount: state.tenants.length, itemBuilder: (context, index) {
              final tenant = state.tenants[index];
              return AnimatedPremiumCard(borderColor: const Color(0xFF0D9488),
                child: ListTile(
                  leading: const Icon(Icons.local_hospital, color: Color(0xFF14B8A6)),
                  title: Text(tenant['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Subdomain: ${tenant['subdomain']} | Tier: ${tenant['subscription_name']}'),
                  trailing: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: const Color(0xFF06B6D4).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(5)),
                    child: Text(tenant['subscription_status'].toString().toUpperCase(), style: const TextStyle(color: Color(0xFF06B6D4), fontSize: 10))),
                ));
            }))
          ])))
      ]),
    );
  }
}

// ==========================================
// HOSPITAL ADMIN DASHBOARD
// ==========================================
class HospitalAdminDashboard extends StatefulWidget {
  const HospitalAdminDashboard({super.key});
  @override
  State<HospitalAdminDashboard> createState() => _HospitalAdminDashboardState();
}

class _HospitalAdminDashboardState extends State<HospitalAdminDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _bName = TextEditingController();
  final _bAddr = TextEditingController();
  final _bPhone = TextEditingController();
  final _sName = TextEditingController();
  final _sDuration = TextEditingController(text: '30');
  final _sPrice = TextEditingController(text: '100');
  final _sInsCode = TextEditingController();
  String? _selectedDeptId;
  final _dEmail = TextEditingController();
  final _dPass = TextEditingController();
  final _dFirst = TextEditingController();
  final _dLast = TextEditingController();
  final _dSpecial = TextEditingController();
  final _dBio = TextEditingController();
  final List<Map<String, dynamic>> _workingConfigList = [];
  final _customFieldLabelController = TextEditingController();
  String _customFieldType = 'text';
  bool _customFieldRequired = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = Provider.of<AppState>(context, listen: false);
      if (state.hospitalConfig != null) {
        _workingConfigList.addAll(List<Map<String, dynamic>>.from(state.hospitalConfig!['custom_registration_config'] ?? []));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Admin Portal - ${state.hospitalConfig?['name'] ?? "Dental Clinic"}'),
        backgroundColor: const Color(0xFF1A2634),
        bottom: TabBar(controller: _tabController, indicatorColor: const Color(0xFF14B8A6), isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.business), text: 'Branches'),
            Tab(icon: Icon(Icons.medical_services), text: 'Services'),
            Tab(icon: Icon(Icons.people), text: 'Doctors & Staff'),
            Tab(icon: Icon(Icons.settings), text: 'Patient Intake'),
            Tab(icon: Icon(Icons.approval), text: 'Requests'),
            Tab(icon: Icon(Icons.inventory_2), text: 'Inventory'),
            Tab(icon: Icon(Icons.analytics), text: 'Revenue'),
          ]),
        actions: [IconButton(icon: const Icon(Icons.logout), onPressed: () => state.logout())],
      ),
      body: TabBarView(controller: _tabController, children: [
        _buildBranchesTab(state),
        _buildServicesTab(state),
        _buildDoctorsTab(state),
        _buildCustomFieldsTab(state),
        _buildRequestsTab(state),
        _buildInventoryTab(state),
        _buildRevenueTab(state),
      ]),
    );
  }

  Widget _buildBranchesTab(AppState state) {
    return Row(children: [
      Expanded(flex: 2, child: AnimatedPremiumCard(borderColor: const Color(0xFF14B8A6),
        child: Padding(padding: const EdgeInsets.all(16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Add Branch', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
          const SizedBox(height: 12),
          TextField(controller: _bName, decoration: const InputDecoration(labelText: 'Branch Name')),
          TextField(controller: _bAddr, decoration: const InputDecoration(labelText: 'Address')),
          TextField(controller: _bPhone, decoration: const InputDecoration(labelText: 'Phone Number')),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: () async {
            if (_bName.text.isNotEmpty && _bAddr.text.isNotEmpty) {
              await state.addBranch(_bName.text, _bAddr.text, _bPhone.text);
              _bName.clear(); _bAddr.clear(); _bPhone.clear();
            }
          }, style: tealButtonStyle(), child: const Text('Save Branch')),
        ])))),
      Expanded(flex: 3, child: Padding(padding: const EdgeInsets.all(16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Clinic Branches', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Expanded(child: ListView.builder(itemCount: state.branches.length, itemBuilder: (context, index) {
          final b = state.branches[index];
          return ListTile(leading: const Icon(Icons.location_on, color: Color(0xFF14B8A6)), title: Text(b['name']), subtitle: Text(b['address']));
        }))
      ])))
    ]);
  }

  Widget _buildServicesTab(AppState state) {
    return Row(children: [
      Expanded(flex: 2, child: AnimatedPremiumCard(borderColor: const Color(0xFF14B8A6),
        child: Padding(padding: const EdgeInsets.all(16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Add Service', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
          const SizedBox(height: 12),
          TextField(controller: _sName, decoration: const InputDecoration(labelText: 'Service Name')),
          TextField(controller: _sDuration, decoration: const InputDecoration(labelText: 'Duration (min)')),
          TextField(controller: _sPrice, decoration: const InputDecoration(labelText: 'Price (₹)')),
          TextField(controller: _sInsCode, decoration: const InputDecoration(labelText: 'Insurance Code')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(value: _selectedDeptId,
            hint: const Text('Department', style: TextStyle(color: Colors.white70)),
            style: const TextStyle(color: Colors.white, fontSize: 14),
            dropdownColor: const Color(0xFF1A2634),
            items: state.departments.map((dept) => DropdownMenuItem<String>(value: dept['id'].toString(), child: Text(dept['name'], style: const TextStyle(color: Colors.white)))).toList(),
            onChanged: (val) { setState(() { _selectedDeptId = val; }); }),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: () async {
            if (_sName.text.isNotEmpty && _sPrice.text.isNotEmpty && _selectedDeptId != null) {
              await state.addService(_sName.text, _selectedDeptId!, int.parse(_sDuration.text), double.parse(_sPrice.text), _sInsCode.text);
              _sName.clear(); _sInsCode.clear();
            }
          }, style: tealButtonStyle(), child: const Text('Save Service')),
        ])))),
      Expanded(flex: 3, child: Padding(padding: const EdgeInsets.all(16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Services Offered', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Expanded(child: ListView.builder(itemCount: state.services.length, itemBuilder: (context, index) {
          final s = state.services[index];
          return ListTile(leading: const Icon(Icons.check_circle, color: Color(0xFF14B8A6)), title: Text(s['name']),
            subtitle: Text('${s['duration_minutes']} min | Code: ${s['insurance_code'] ?? "N/A"}'),
            trailing: Text('\$${s['price']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)));
        }))
      ])))
    ]);
  }

  Widget _buildDoctorsTab(AppState state) {
    return Row(children: [
      Expanded(flex: 2, child: AnimatedPremiumCard(borderColor: const Color(0xFF14B8A6),
        child: SingleChildScrollView(padding: const EdgeInsets.all(16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Add Doctor', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
          const SizedBox(height: 12),
          TextField(controller: _dFirst, decoration: const InputDecoration(labelText: 'First Name')),
          TextField(controller: _dLast, decoration: const InputDecoration(labelText: 'Last Name')),
          TextField(controller: _dEmail, decoration: const InputDecoration(labelText: 'Email')),
          TextField(controller: _dPass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
          TextField(controller: _dSpecial, decoration: const InputDecoration(labelText: 'Specialization')),
          TextField(controller: _dBio, decoration: const InputDecoration(labelText: 'Bio')),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: () async {
            if (_dFirst.text.isNotEmpty && _dEmail.text.isNotEmpty && _dPass.text.isNotEmpty) {
              final List<Map<String, dynamic>> defaultSchedules = [];
              if (state.branches.isNotEmpty) {
                final branchId = state.branches.first['id'];
                for (int i = 1; i <= 5; i++) {
                  defaultSchedules.add({'branchId': branchId, 'dayOfWeek': i, 'startTime': '09:00:00', 'endTime': '17:00:00', 'bufferTime': 10});
                }
              }
              await state.addDoctor(_dEmail.text, _dPass.text, _dFirst.text, _dLast.text, _dSpecial.text, _dBio.text, defaultSchedules);
              _dFirst.clear(); _dLast.clear(); _dEmail.clear(); _dPass.clear(); _dSpecial.clear(); _dBio.clear();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Doctor added!')));
            }
          }, style: tealButtonStyle(), child: const Text('Save Doctor')),
        ])))),
      Expanded(flex: 3, child: Padding(padding: const EdgeInsets.all(16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Medical Staff', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Expanded(child: ListView.builder(itemCount: state.doctors.length, itemBuilder: (context, index) {
          final doc = state.doctors[index];
          return ListTile(leading: const CircleAvatar(backgroundColor: Color(0xFF0D9488), child: Icon(Icons.person, color: Colors.white)),
            title: Text('Dr. ${doc['first_name']} ${doc['last_name']}'), subtitle: Text(doc['specialization'] ?? 'Dentist'));
        }))
      ])))
    ]);
  }

  Widget _buildCustomFieldsTab(AppState state) {
    return Row(children: [
      Expanded(flex: 2, child: AnimatedPremiumCard(borderColor: const Color(0xFF14B8A6),
        child: Padding(padding: const EdgeInsets.all(16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Add Intake Question', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
          const SizedBox(height: 12),
          TextField(controller: _customFieldLabelController, decoration: const InputDecoration(labelText: 'Question Label')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(value: _customFieldType,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            dropdownColor: const Color(0xFF1A2634),
            items: const [
              DropdownMenuItem(value: 'text', child: Text('Text', style: TextStyle(color: Colors.white))),
              DropdownMenuItem(value: 'boolean', child: Text('Yes/No', style: TextStyle(color: Colors.white))),
              DropdownMenuItem(value: 'dropdown', child: Text('Dropdown', style: TextStyle(color: Colors.white))),
            ],
            onChanged: (val) { setState(() { _customFieldType = val!; }); }),
          const SizedBox(height: 12),
          SwitchListTile(title: const Text('Required?'), value: _customFieldRequired,
            onChanged: (val) { setState(() { _customFieldRequired = val; }); }),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: () {
            if (_customFieldLabelController.text.isNotEmpty) {
              final id = _customFieldLabelController.text.toLowerCase().replaceAll(' ', '_');
              setState(() {
                final newField = <String, dynamic>{'id': id, 'label': _customFieldLabelController.text, 'type': _customFieldType, 'required': _customFieldRequired};
                if (_customFieldType == 'dropdown') { newField['options'] = ['None', 'Basic', 'Intermediate', 'Severe']; }
                _workingConfigList.add(newField);
                _customFieldLabelController.clear(); _customFieldRequired = false;
              });
            }
          }, style: secondaryButtonStyle(), child: const Text('Add to Form')),
          const Spacer(),
          ElevatedButton(onPressed: () async {
            bool ok = await state.updateHospitalConfig(_workingConfigList, state.hospitalConfig?['settings'] ?? {});
            if (ok) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Configuration saved!'))); }
          }, style: tealButtonStyle(padding: const EdgeInsets.symmetric(vertical: 16)),
            child: const Text('Save Configuration')),
        ])))),
      Expanded(flex: 3, child: Padding(padding: const EdgeInsets.all(16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Form Preview', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Expanded(child: ListView.builder(itemCount: _workingConfigList.length, itemBuilder: (context, index) {
          final field = _workingConfigList[index];
          return ListTile(leading: const Icon(Icons.dynamic_form, color: Color(0xFF14B8A6)), title: Text(field['label']),
            subtitle: Text('Type: ${field['type']} | Required: ${field['required'] ? "Yes" : "No"}'),
            trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.redAccent), onPressed: () { setState(() { _workingConfigList.removeAt(index); }); }));
        }))
      ])))
    ]);
  }

  // NEW: Admin Requests & Approvals Tab
  Widget _buildRequestsTab(AppState state) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Queue management - admin can cancel any appointment
        const Text('Today\'s Queue — Admin Controls', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
        const SizedBox(height: 12),
        if (state.dailyQueue.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('No appointments today.', style: TextStyle(color: Colors.grey)))
        else
          ...state.dailyQueue.where((a) => a['status'] != 'cancelled' && a['status'] != 'completed').map((appt) {
            return AnimatedPremiumCard(child: ListTile(
              leading: const Icon(Icons.event, color: Color(0xFF14B8A6)),
              title: Text('${appt['first_name']} ${appt['last_name']}'),
              subtitle: Text('${appt['service_name']} | ${appt['scheduled_start_time']} | Status: ${appt['status']}'),
              trailing: ElevatedButton(
                onPressed: () async {
                  final reason = await _showReasonDialog('Cancel Appointment');
                  if (reason != null) {
                    await state.adminCancelAppointment(appt['id'], reason);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Appointment cancelled')));
                  }
                },
                style: dangerButtonStyle(),
                child: const Text('Cancel'),
              ),
            ));
          }),
        const SizedBox(height: 32),
        // Doctor leave requests
        const Text('Doctor Leave Requests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
        const SizedBox(height: 12),
        if (state.adminLeaveRequests.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('No leave requests.', style: TextStyle(color: Colors.grey)))
        else
          ...state.adminLeaveRequests.map((req) {
            final isPending = req['status'] == 'pending';
            return AnimatedPremiumCard(
              borderColor: isPending ? Colors.orange : (req['status'] == 'approved' ? Colors.green : Colors.red),
              child: ListTile(
                leading: Icon(Icons.calendar_month, color: isPending ? Colors.orange : (req['status'] == 'approved' ? Colors.green : Colors.red)),
                title: Text('Dr. ${req['doc_first']} ${req['doc_last']}'),
                subtitle: Text('Date: ${req['leave_date'].toString().split('T')[0]} | Reason: ${req['reason'] ?? 'N/A'}\nStatus: ${req['status'].toString().toUpperCase()}'),
                isThreeLine: true,
                trailing: isPending ? Row(mainAxisSize: MainAxisSize.min, children: [
                  ElevatedButton(onPressed: () async {
                    await state.handleLeaveRequest(req['id'], 'approved');
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Leave approved. Appointments cancelled & patients notified.')));
                  }, style: tealButtonStyle(), child: const Text('Approve')),
                  const SizedBox(width: 8),
                  ElevatedButton(onPressed: () async {
                    await state.handleLeaveRequest(req['id'], 'rejected');
                  }, style: dangerButtonStyle(), child: const Text('Reject')),
                ]) : Text(req['status'].toString().toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, color: req['status'] == 'approved' ? Colors.green : Colors.red)),
              ),
            );
          }),
        const SizedBox(height: 32),
        // Doctor cancellation requests
        const Text('Doctor Cancel Requests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
        const SizedBox(height: 12),
        if (state.adminCancelRequests.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('No cancellation requests.', style: TextStyle(color: Colors.grey)))
        else
          ...state.adminCancelRequests.map((req) {
            final isPending = req['status'] == 'pending';
            return AnimatedPremiumCard(
              borderColor: isPending ? Colors.orange : (req['status'] == 'approved' ? Colors.green : Colors.red),
              child: ListTile(
                leading: Icon(Icons.cancel, color: isPending ? Colors.orange : Colors.red),
                title: Text('Dr. ${req['doc_first']} ${req['doc_last']} → ${req['patient_first']} ${req['patient_last']}'),
                subtitle: Text('${req['service_name']} on ${req['scheduled_date'].toString().split('T')[0]}\nReason: ${req['reason']}\nStatus: ${req['status'].toString().toUpperCase()}'),
                isThreeLine: true,
                trailing: isPending ? Row(mainAxisSize: MainAxisSize.min, children: [
                  ElevatedButton(onPressed: () async { await state.handleCancelRequest(req['id'], 'approved');
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cancellation approved')));
                  }, style: tealButtonStyle(), child: const Text('Approve')),
                  const SizedBox(width: 8),
                  ElevatedButton(onPressed: () async { await state.handleCancelRequest(req['id'], 'rejected'); },
                    style: dangerButtonStyle(), child: const Text('Reject')),
                ]) : null,
              ),
            );
          }),
        const SizedBox(height: 32),
        // Patient list
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Registered Patients', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
            ElevatedButton.icon(
              onPressed: () => _showAddPatientDialog(state),
              icon: const Icon(Icons.person_add, size: 16),
              label: const Text('Add Patient'),
              style: tealButtonStyle(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...state.adminPatients.map((p) => AnimatedPremiumCard(child: ListTile(
          leading: const CircleAvatar(backgroundColor: Color(0xFF0D9488), child: Icon(Icons.person, color: Colors.white)),
          title: Text('${p['first_name']} ${p['last_name']}'),
          subtitle: Text('Phone: ${p['phone'] ?? 'N/A'} | Email: ${p['email'] ?? 'N/A'} | Appointments: ${p['total_appointments']}'),
          trailing: Text(p['insurance_provider'] ?? 'No Insurance', style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ))),
      ]),
    );
  }

  void _showAddPatientDialog(AppState state) {
    final firstController = TextEditingController();
    final lastController = TextEditingController();
    final phoneController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    final medController = TextEditingController();
    final insuranceProvController = TextEditingController();
    final insurancePolicyController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Patient Account'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: firstController, decoration: const InputDecoration(labelText: 'First Name *')),
              const SizedBox(height: 8),
              TextField(controller: lastController, decoration: const InputDecoration(labelText: 'Last Name *')),
              const SizedBox(height: 8),
              TextField(controller: phoneController, decoration: const InputDecoration(labelText: 'Phone Number *'), keyboardType: TextInputType.phone),
              const SizedBox(height: 8),
              TextField(controller: emailController, decoration: const InputDecoration(labelText: 'Email Address (optional)')),
              const SizedBox(height: 8),
              TextField(controller: passwordController, decoration: const InputDecoration(labelText: 'Password (optional, default: password123)'), obscureText: true),
              const SizedBox(height: 8),
              TextField(controller: medController, decoration: const InputDecoration(labelText: 'Medical History Summary')),
              const SizedBox(height: 8),
              TextField(controller: insuranceProvController, decoration: const InputDecoration(labelText: 'Insurance Provider')),
              const SizedBox(height: 8),
              TextField(controller: insurancePolicyController, decoration: const InputDecoration(labelText: 'Insurance Policy Number')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (firstController.text.isEmpty || lastController.text.isEmpty || phoneController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('First Name, Last Name, and Phone are required.')));
                return;
              }
              final pwd = passwordController.text.isEmpty ? 'password123' : passwordController.text;
              final success = await state.adminCreatePatient({
                'firstName': firstController.text,
                'lastName': lastController.text,
                'phone': phoneController.text,
                'email': emailController.text,
                'password': pwd,
                'medicalHistory': medController.text,
                'insuranceProvider': insuranceProvController.text,
                'insurancePolicy': insurancePolicyController.text,
              });
              Navigator.pop(ctx);
              if (success) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('Patient registered successfully! Password: $pwd'),
                  backgroundColor: Colors.green,
                ));
              } else {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to register patient.')));
              }
            },
            style: tealButtonStyle(),
            child: const Text('Register'),
          )
        ],
      ),
    );
  }

  Future<String?> _showReasonDialog(String title) async {
    final controller = TextEditingController();
    return showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'Reason')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, controller.text.isEmpty ? 'Admin decision' : controller.text),
          style: tealButtonStyle(), child: const Text('Confirm')),
      ],
    ));
  }

  Widget _buildRevenueTab(AppState state) {
    return Padding(padding: const EdgeInsets.all(24.0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Revenue Dashboard', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
      const SizedBox(height: 24),
      Row(children: [
        Expanded(child: _buildMetricCard('Total Revenue', '\$${state.revenueOverTime.fold<double>(0.0, (acc, item) => acc + double.parse(item['revenue'].toString()))}', Icons.attach_money)),
        Expanded(child: _buildMetricCard('Service Categories', '${state.revenueBySvc.length}', Icons.medical_services)),
        Expanded(child: _buildMetricCard('Top Doctor', state.revenueByDoc.isNotEmpty ? 'Dr. ${state.revenueByDoc.first['last_name']}' : 'N/A', Icons.star)),
      ]),
      const SizedBox(height: 32),
      Expanded(child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Revenue by Service', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Expanded(child: ListView.builder(itemCount: state.revenueBySvc.length, itemBuilder: (context, index) {
            final item = state.revenueBySvc[index];
            return AnimatedPremiumCard(child: ListTile(title: Text(item['service_name']),
              trailing: Text('\$${item['total_revenue']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF14B8A6)))));
          }))
        ])),
        const SizedBox(width: 24),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Revenue by Doctor', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Expanded(child: ListView.builder(itemCount: state.revenueByDoc.length, itemBuilder: (context, index) {
            final item = state.revenueByDoc[index];
            return AnimatedPremiumCard(child: ListTile(title: Text('Dr. ${item['first_name']} ${item['last_name']}'),
              trailing: Text('\$${item['total_revenue']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF14B8A6)))));
          }))
        ])),
      ]))
    ]));
  }

  Widget _buildInventoryTab(AppState state) {
    final lowStockItems = state.inventory.where((item) => (item['quantity'] as int) <= (item['min_stock_level'] as int)).toList();
    
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (lowStockItems.isNotEmpty) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF7F1D1D),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.warning, color: Colors.white),
                      SizedBox(width: 8),
                      Text('LOW STOCK ALERT', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...lowStockItems.map((item) => Text(
                    '• ${item['name']} is low on stock (${item['quantity']} left, minimum level is ${item['min_stock_level']})',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  )),
                ],
              ),
            ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Inventory Stock Control', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
              ElevatedButton.icon(
                onPressed: () => _showAddInventoryItemDialog(state),
                icon: const Icon(Icons.add_box),
                label: const Text('Add Stock Item'),
                style: tealButtonStyle(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: state.inventory.isEmpty
                ? const Center(child: Text('No items in inventory. Add one above!'))
                : ListView.builder(
                    itemCount: state.inventory.length,
                    itemBuilder: (context, index) {
                      final item = state.inventory[index];
                      final bool isLow = (item['quantity'] as int) <= (item['min_stock_level'] as int);
                      
                      return AnimatedPremiumCard(
                        borderColor: isLow ? Colors.redAccent : const Color(0xFF243040),
                        child: ListTile(
                          title: Row(
                            children: [
                              Text(item['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0D9488).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  item['category'] ?? 'General',
                                  style: const TextStyle(color: Color(0xFF14B8A6), fontSize: 10),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            'Unit Price: ₹${item['price_per_unit'] ?? "0.00"} | Min Level: ${item['min_stock_level']}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove, color: Colors.grey),
                                onPressed: (item['quantity'] as int) > 0
                                    ? () => state.updateInventoryItem(item['id'], {'quantity': (item['quantity'] as int) - 1})
                                    : null,
                              ),
                              Text(
                                '${item['quantity']}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: isLow ? Colors.redAccent : Colors.white,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add, color: Color(0xFF14B8A6)),
                                onPressed: () => state.updateInventoryItem(item['id'], {'quantity': (item['quantity'] as int) + 1}),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.edit, color: Colors.blueAccent, size: 20),
                                onPressed: () => _showEditInventoryItemDialog(state, item),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.redAccent, size: 20),
                                onPressed: () => state.deleteInventoryItem(item['id']),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showAddInventoryItemDialog(AppState state) {
    final name = TextEditingController();
    final quantity = TextEditingController(text: '10');
    final minStock = TextEditingController(text: '5');
    final price = TextEditingController(text: '0.00');
    final category = TextEditingController(text: 'Clinical Supplies');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Inventory Item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Item Name *')),
            TextField(controller: category, decoration: const InputDecoration(labelText: 'Category')),
            TextField(controller: quantity, decoration: const InputDecoration(labelText: 'Initial Quantity *'), keyboardType: TextInputType.number),
            TextField(controller: minStock, decoration: const InputDecoration(labelText: 'Min Alert Stock Level'), keyboardType: TextInputType.number),
            TextField(controller: price, decoration: const InputDecoration(labelText: 'Price Per Unit (₹)'), keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (name.text.isEmpty || quantity.text.isEmpty) return;
              await state.addInventoryItem(
                name.text,
                int.parse(quantity.text),
                int.parse(minStock.text),
                double.parse(price.text),
                category.text,
              );
              Navigator.pop(ctx);
            },
            style: tealButtonStyle(),
            child: const Text('Add Item'),
          ),
        ],
      ),
    );
  }

  void _showEditInventoryItemDialog(AppState state, Map<String, dynamic> item) {
    final name = TextEditingController(text: item['name'] ?? '');
    final minStock = TextEditingController(text: '${item['min_stock_level'] ?? 5}');
    final price = TextEditingController(text: '${item['price_per_unit'] ?? 0.00}');
    final category = TextEditingController(text: item['category'] ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Inventory Item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Item Name')),
            TextField(controller: category, decoration: const InputDecoration(labelText: 'Category')),
            TextField(controller: minStock, decoration: const InputDecoration(labelText: 'Min Alert Stock Level'), keyboardType: TextInputType.number),
            TextField(controller: price, decoration: const InputDecoration(labelText: 'Price Per Unit (₹)'), keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              await state.updateInventoryItem(item['id'], {
                'name': name.text,
                'minStockLevel': int.parse(minStock.text),
                'pricePerUnit': double.parse(price.text),
                'category': category.text,
              });
              Navigator.pop(ctx);
            },
            style: tealButtonStyle(),
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String title, String val, IconData icon) {
    return AnimatedPremiumCard(borderColor: const Color(0xFF0D9488),
      child: Padding(padding: const EdgeInsets.all(20.0), child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF14B8A6).withValues(alpha: 0.1), child: Icon(icon, color: const Color(0xFF14B8A6))),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 4),
          Text(val, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
        ]))
      ])));
  }
}

// ==========================================
// DOCTOR / STAFF DASHBOARD
// ==========================================
class DoctorStaffDashboard extends StatefulWidget {
  const DoctorStaffDashboard({super.key});
  @override
  State<DoctorStaffDashboard> createState() => _DoctorStaffDashboardState();
}

class _DoctorStaffDashboardState extends State<DoctorStaffDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _diagnosisController = TextEditingController();
  final _notesController = TextEditingController();
  final _medName = TextEditingController();
  final _medDosage = TextEditingController();
  final _medFreq = TextEditingController();
  final _medDur = TextEditingController();
  final List<Map<String, dynamic>> _currentMeds = [];
  int _delaySliderVal = 15;

  // Leave request
  DateTime _leaveDate = DateTime.now().add(const Duration(days: 1));
  final _leaveReasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final state = Provider.of<AppState>(context, listen: false);
    final isDoctor = state.user?['role'] == 'doctor';
    _tabController = TabController(length: isDoctor ? 3 : 2, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context);
    final isDoctor = state.user?['role'] == 'doctor';
    return Scaffold(
      appBar: AppBar(
        title: Text('${isDoctor ? "Dr." : ""} ${state.user?['firstName'] ?? "Staff"} — Operations'),
        backgroundColor: const Color(0xFF1A2634),
        bottom: TabBar(controller: _tabController, indicatorColor: const Color(0xFF14B8A6),
          tabs: [
            const Tab(icon: Icon(Icons.people), text: 'Today\'s Queue'),
            const Tab(icon: Icon(Icons.attach_money), text: 'Billing'),
            if (isDoctor) const Tab(icon: Icon(Icons.event_busy), text: 'Leave & Requests'),
          ]),
        actions: [IconButton(icon: const Icon(Icons.logout), onPressed: () => state.logout())],
      ),
      body: TabBarView(controller: _tabController, children: [
        _buildQueueTab(state),
        _buildBillingTab(state),
        if (isDoctor) _buildLeaveRequestsTab(state),
      ]),
    );
  }

  Widget _buildQueueTab(AppState state) {
    return Column(children: [
      Container(padding: const EdgeInsets.all(16), color: const Color(0xFF1A2634),
        child: Row(children: [
          const Icon(Icons.warning, color: Color(0xFFF59E0B)),
          const SizedBox(width: 12),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Declare Delays', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('Alerts patients automatically', style: TextStyle(fontSize: 12, color: Colors.grey)),
          ])),
          DropdownButton<int>(value: _delaySliderVal,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            dropdownColor: const Color(0xFF1A2634),
            items: [10, 15, 30, 45, 60].map((val) => DropdownMenuItem(value: val, child: Text('+$val min', style: const TextStyle(color: Colors.white)))).toList(),
            onChanged: (val) { setState(() { _delaySliderVal = val!; }); }),
          const SizedBox(width: 16),
          ElevatedButton(onPressed: () async {
            final doctorId = state.doctors.isNotEmpty ? state.doctors.first['id'] : '99999999-9999-9999-9999-999999999999';
            await state.declareDoctorDelay(doctorId, _delaySliderVal);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delay of $_delaySliderVal min published')));
          }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706), foregroundColor: Colors.white),
            child: const Text('Publish Delay')),
        ])),
      Expanded(child: state.dailyQueue.isEmpty
        ? const Center(child: Text('No appointments today'))
        : ListView.builder(itemCount: state.dailyQueue.length, itemBuilder: (context, index) {
          final appt = state.dailyQueue[index];
          final status = appt['status'].toString();
          final delay = appt['delay_minutes'] ?? 0;
          return AnimatedPremiumCard(borderColor: _getStatusColor(status),
            child: ListTile(
              leading: CircleAvatar(backgroundColor: _getStatusColor(status),
                child: Text((appt['token_number'] ?? (index + 1)).toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
              title: Text('${appt['first_name']} ${appt['last_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${appt['service_name']} | ${appt['scheduled_start_time']}${delay > 0 ? " (Delayed: +$delay min)" : ""}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (status == 'confirmed')
                  ElevatedButton(onPressed: () => state.checkInPatient(appt['id']), style: tealButtonStyle(), child: const Text('Check In')),
                if (status == 'checked_in')
                  ElevatedButton(onPressed: () async { await state.startConsultation(appt['id']); _showTreatmentDialog(state, appt['id']); },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, foregroundColor: Colors.white), child: const Text('Start Treatment')),
                if (status == 'in_consultation')
                  ElevatedButton(onPressed: () => _showTreatmentDialog(state, appt['id']),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.indigoAccent, foregroundColor: Colors.white), child: const Text('Resume Notes')),
                const SizedBox(width: 8),
                Text(status.toUpperCase(), style: TextStyle(color: _getStatusColor(status), fontWeight: FontWeight.bold, fontSize: 11)),
              ]),
            ));
        }))
    ]);
  }

  Widget _buildBillingTab(AppState state) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(padding: EdgeInsets.all(16.0), child: Text('Pending Payments', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      Expanded(child: ListView.builder(itemCount: state.dailyQueue.length, itemBuilder: (context, index) {
        final appt = state.dailyQueue[index];
        final status = appt['status'].toString();
        if (status != 'billing_pending' && status != 'completed') return const SizedBox.shrink();
        return AnimatedPremiumCard(borderColor: const Color(0xFF14B8A6),
          child: ListTile(leading: const Icon(Icons.receipt, color: Color(0xFF14B8A6)),
            title: Text('${appt['first_name']} ${appt['last_name']}'),
            subtitle: Text('Service: ${appt['service_name']}'),
            trailing: ElevatedButton(onPressed: () => _showInvoiceSettlementDialog(state, appt['id']),
              style: tealButtonStyle(), child: Text(status == 'completed' ? 'View Receipt' : 'Collect Payment'))));
      }))
    ]);
  }

  // NEW: Doctor Leave & Cancel Requests Tab
  Widget _buildLeaveRequestsTab(AppState state) {
    return SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Leave request form
      const Text('Request Leave', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
      const SizedBox(height: 12),
      AnimatedPremiumCard(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListTile(title: Text('Leave Date: ${DateFormat('yyyy-MM-dd').format(_leaveDate)}'), trailing: const Icon(Icons.date_range),
          onTap: () async {
            final picked = await showDatePicker(context: context, initialDate: _leaveDate, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)));
            if (picked != null) setState(() { _leaveDate = picked; });
          }),
        TextField(controller: _leaveReasonController, decoration: const InputDecoration(labelText: 'Reason for leave')),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: () async {
          bool ok = await state.requestDoctorLeave(DateFormat('yyyy-MM-dd').format(_leaveDate), _leaveReasonController.text);
          if (ok) { _leaveReasonController.clear(); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Leave request sent to admin'))); }
        }, style: tealButtonStyle(), child: const Text('Submit Leave Request')),
      ]))),
      const SizedBox(height: 24),
      // Cancel appointment request
      const Text('Request Appointment Cancellation', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
      const SizedBox(height: 12),
      if (state.dailyQueue.where((a) => a['status'] == 'confirmed' || a['status'] == 'checked_in').isEmpty)
        const Padding(padding: EdgeInsets.all(16), child: Text('No cancellable appointments.', style: TextStyle(color: Colors.grey)))
      else
        ...state.dailyQueue.where((a) => a['status'] == 'confirmed' || a['status'] == 'checked_in').map((appt) {
          return AnimatedPremiumCard(child: ListTile(
            leading: const Icon(Icons.event, color: Color(0xFF14B8A6)),
            title: Text('${appt['first_name']} ${appt['last_name']}'),
            subtitle: Text('${appt['service_name']} at ${appt['scheduled_start_time']}'),
            trailing: ElevatedButton(onPressed: () async {
              final reason = await _showReasonDialog('Cancel Reason');
              if (reason != null) {
                bool ok = await state.requestCancelAppointment(appt['id'], reason);
                if (ok) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cancel request sent to admin')));
              }
            }, style: dangerButtonStyle(), child: const Text('Request Cancel')),
          ));
        }),
      const SizedBox(height: 24),
      // Status of requests
      const Text('My Request History', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
      const SizedBox(height: 12),
      if (state.doctorLeaveRequests.isEmpty && state.doctorCancelRequests.isEmpty)
        const Padding(padding: EdgeInsets.all(16), child: Text('No requests yet.', style: TextStyle(color: Colors.grey)))
      else ...[
        ...state.doctorLeaveRequests.map((r) => ListTile(
          leading: Icon(Icons.calendar_month, color: r['status'] == 'pending' ? Colors.orange : (r['status'] == 'approved' ? Colors.green : Colors.red)),
          title: Text('Leave: ${r['leave_date'].toString().split('T')[0]}'),
          subtitle: Text('Reason: ${r['reason'] ?? 'N/A'}'),
          trailing: Text(r['status'].toString().toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, color: r['status'] == 'approved' ? Colors.green : (r['status'] == 'rejected' ? Colors.red : Colors.orange))),
        )),
        ...state.doctorCancelRequests.map((r) => ListTile(
          leading: Icon(Icons.cancel, color: r['status'] == 'pending' ? Colors.orange : (r['status'] == 'approved' ? Colors.green : Colors.red)),
          title: Text('Cancel: ${r['patient_first']} ${r['patient_last']} - ${r['service_name']}'),
          subtitle: Text('Reason: ${r['reason']}'),
          trailing: Text(r['status'].toString().toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, color: r['status'] == 'approved' ? Colors.green : (r['status'] == 'rejected' ? Colors.red : Colors.orange))),
        )),
      ],
    ]));
  }

  Future<String?> _showReasonDialog(String title) async {
    final controller = TextEditingController();
    return showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'Reason')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, controller.text.isEmpty ? 'Doctor decision' : controller.text),
          style: tealButtonStyle(), child: const Text('Submit')),
      ],
    ));
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'confirmed': return Colors.blue;
      case 'checked_in': return Colors.orange;
      case 'in_consultation': return Colors.purple;
      case 'billing_pending': return const Color(0xFFF59E0B);
      case 'completed': return const Color(0xFF06B6D4);
      case 'cancelled': return Colors.red;
      default: return Colors.grey;
    }
  }

  final Map<String, int> _consumedQuantities = {};

  void _showTreatmentDialog(AppState state, String appointmentId) {
    _consumedQuantities.clear();
    showDialog(context: context, builder: (context) {
      return StatefulBuilder(builder: (context, setModalState) {
        return AlertDialog(title: const Text('Clinical Notes'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: _diagnosisController, decoration: const InputDecoration(labelText: 'Diagnosis *')),
            TextField(controller: _notesController, decoration: const InputDecoration(labelText: 'Procedure Notes')),
            const SizedBox(height: 16),
            const Text('Prescriptions', style: TextStyle(fontWeight: FontWeight.bold)),
            ..._currentMeds.map((med) => ListTile(title: Text(med['name']),
              subtitle: Text('${med['dosage']} | ${med['frequency']} for ${med['duration']}'),
              trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.redAccent), onPressed: () { setModalState(() { _currentMeds.remove(med); }); }))),
            Row(children: [
              Expanded(child: TextField(controller: _medName, decoration: const InputDecoration(labelText: 'Medication'))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _medDosage, decoration: const InputDecoration(labelText: 'Dosage'))),
            ]),
            Row(children: [
              Expanded(child: TextField(controller: _medFreq, decoration: const InputDecoration(labelText: 'Frequency'))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _medDur, decoration: const InputDecoration(labelText: 'Duration'))),
            ]),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: () {
              if (_medName.text.isNotEmpty) {
                setModalState(() { _currentMeds.add({'name': _medName.text, 'dosage': _medDosage.text, 'frequency': _medFreq.text, 'duration': _medDur.text});
                  _medName.clear(); _medDosage.clear(); _medFreq.clear(); _medDur.clear(); });
              }
            }, style: secondaryButtonStyle(), child: const Text('Add Medication')),
            const SizedBox(height: 16),
            const Text('Consume Inventory Supplies', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (state.inventory.isEmpty)
              const Text('No inventory items found.', style: TextStyle(color: Colors.grey, fontSize: 12))
            else
              ...state.inventory.map((item) {
                final itemId = item['id'].toString();
                final int currentQty = item['quantity'] as int;
                final int selectedQty = _consumedQuantities[itemId] ?? 0;
                
                return Row(
                  children: [
                    Expanded(child: Text('${item['name']} (Stock: $currentQty)', style: const TextStyle(fontSize: 13))),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline, color: Colors.grey, size: 18),
                      onPressed: selectedQty > 0 ? () => setModalState(() => _consumedQuantities[itemId] = selectedQty - 1) : null,
                    ),
                    Text('$selectedQty', style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, color: Color(0xFF14B8A6), size: 18),
                      onPressed: selectedQty < currentQty ? () => setModalState(() => _consumedQuantities[itemId] = selectedQty + 1) : null,
                    ),
                  ],
                );
              }),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(onPressed: () async {
              if (_diagnosisController.text.isNotEmpty) {
                await state.completeTreatment(appointmentId: appointmentId, diagnosis: _diagnosisController.text, notes: _notesController.text, medications: _currentMeds);
                
                final List<Map<String, dynamic>> consumedList = [];
                _consumedQuantities.forEach((itemId, qty) {
                  if (qty > 0) {
                    consumedList.add({'id': itemId, 'quantity': qty});
                  }
                });
                if (consumedList.isNotEmpty) {
                  await state.consumeInventory(consumedList);
                }
                
                _diagnosisController.clear(); _notesController.clear(); _currentMeds.clear();
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Treatment completed and inventory updated!')));
              }
            }, style: tealButtonStyle(), child: const Text('Complete Treatment')),
          ]);
      });
    });
  }

  void _showInvoiceSettlementDialog(AppState state, String appointmentId) async {
    final invoiceData = await state.fetchInvoice(appointmentId);
    if (invoiceData == null) return;
    final invoice = invoiceData['invoice'];
    final items = invoiceData['items'] as List;

    showDialog(context: context, builder: (context) {
      return StatefulBuilder(builder: (context, setModalState) {
        final double balance = double.parse(invoice['total'].toString()) - double.parse(invoice['amount_paid'].toString());
        return AlertDialog(title: const Text('Payment Settlement'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Invoice: ${invoice['id'].toString().substring(0, 8)}'),
            const SizedBox(height: 12),
            const Text('Procedures:', style: TextStyle(fontWeight: FontWeight.bold)),
            ...items.map((it) => Text('• ${it['service_name']}: \$${it['total_price']}')),
            const Divider(),
            Text('Total: \$${invoice['total']}'),
            Text('Paid: \$${invoice['amount_paid']}', style: const TextStyle(color: Color(0xFF06B6D4))),
            Text('Balance: \$${balance.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            if (invoice['payment_status'] != 'paid') ...[
              Wrap(spacing: 8, children: [
                ElevatedButton(onPressed: () async { await state.recordPayment(invoiceId: invoice['id'], amount: balance, method: 'cash'); Navigator.pop(context); },
                  style: tealButtonStyle(), child: const Text('Pay Cash/Card')),
                ElevatedButton(onPressed: () async { await state.recordPayment(invoiceId: invoice['id'], amount: balance, method: 'insurance', isInsurance: true); Navigator.pop(context); },
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, foregroundColor: Colors.white), child: const Text('Insurance Claim')),
              ]),
            ] else ...[
              const Text('✓ Invoice Settled', style: TextStyle(color: Color(0xFF06B6D4), fontWeight: FontWeight.bold)),
            ]
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))]);
      });
    });
  }
}

// ==========================================
// PATIENT DASHBOARD
// ==========================================
class PatientDashboard extends StatefulWidget {
  const PatientDashboard({super.key});
  @override
  State<PatientDashboard> createState() => _PatientDashboardState();
}

class _PatientDashboardState extends State<PatientDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String? _bookBranchId;
  String? _bookServiceId;
  String? _bookDoctorId;
  DateTime _bookDate = DateTime.now();
  String? _bookSlot;
  String? _bookSlotDoctorId; // doctor ID from selected slot (for "any doctor" mode)

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Welcome, ${state.user?['firstName'] ?? "Patient"}'),
        backgroundColor: const Color(0xFF1A2634),
        bottom: TabBar(controller: _tabController, indicatorColor: const Color(0xFF14B8A6),
          tabs: const [
            Tab(icon: Icon(Icons.event), text: 'My Bookings'),
            Tab(icon: Icon(Icons.add_task), text: 'Book Appointment'),
            Tab(icon: Icon(Icons.history), text: 'Medical History'),
            Tab(icon: Icon(Icons.person), text: 'Profile'),
          ]),
        actions: [IconButton(icon: const Icon(Icons.logout), onPressed: () => state.logout())],
      ),
      body: Stack(children: [
        TabBarView(controller: _tabController, children: [
          _buildBookingsListTab(state),
          _buildBookingSelectorTab(state),
          _buildClinicalHistoryTab(state),
          _buildProfileTab(state),
        ]),
        if (state.alerts.isNotEmpty)
          Positioned(top: 16, left: 16, right: 16,
            child: Card(color: const Color(0xFFB45309),
              child: Material(color: Colors.transparent,
                child: ListTile(leading: const Icon(Icons.warning_amber, color: Colors.white),
                  title: Text(state.alerts.first['title']),
                  subtitle: Text(state.alerts.first['message']),
                  trailing: IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => state.dismissAlert(0)))))),
      ]),
    );
  }

  Widget _buildBookingsListTab(AppState state) {
    return Padding(padding: const EdgeInsets.all(16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Your Appointments', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      Expanded(child: state.patientAppointments.isEmpty
        ? const Center(child: Text('No appointments yet. Book one from the "Book Appointment" tab!'))
        : ListView.builder(itemCount: state.patientAppointments.length, itemBuilder: (context, index) {
          final appt = state.patientAppointments[index];
          final dateStr = appt['scheduled_date'].toString().split('T')[0];
          final status = appt['status'].toString();
          final delay = appt['delay_minutes'] ?? 0;
          return AnimatedPremiumCard(borderColor: const Color(0xFF0D9488),
            child: ListTile(leading: const Icon(Icons.calendar_today, color: Color(0xFF14B8A6)),
              title: Text(appt['service_name']),
              subtitle: Text('Dr. ${appt['doc_first']} ${appt['doc_last']} | $dateStr at ${appt['scheduled_start_time']}${delay > 0 ? "\nDelay: +$delay min" : ""}'),
              isThreeLine: delay > 0,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: _statusColor(status).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
                  child: Text(status.toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, color: _statusColor(status), fontSize: 11))),
                if (status == 'confirmed' || status == 'requested') ...[
                  const SizedBox(width: 12),
                  TextButton(onPressed: () async {
                    await state.cancelAppointment(appt['id'], 'Cancelled by Patient');
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Appointment cancelled.')));
                  }, child: const Text('Cancel', style: TextStyle(color: Colors.redAccent))),
                ]
              ])));
        }))
    ]));
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'confirmed': return Colors.blue;
      case 'checked_in': return Colors.orange;
      case 'in_consultation': return Colors.purple;
      case 'billing_pending': return const Color(0xFFF59E0B);
      case 'completed': return const Color(0xFF06B6D4);
      case 'cancelled': return Colors.red;
      default: return Colors.grey;
    }
  }

  Widget _buildBookingSelectorTab(AppState state) {
    return SingleChildScrollView(padding: const EdgeInsets.all(24.0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Book Your Appointment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
      const SizedBox(height: 16),
      // Branch
      DropdownButtonFormField<String>(value: _bookBranchId,
        hint: const Text('Select Branch / Location', style: TextStyle(color: Colors.white70)),
        style: const TextStyle(color: Colors.white, fontSize: 14),
        dropdownColor: const Color(0xFF1A2634),
        items: state.branches.map((b) => DropdownMenuItem<String>(value: b['id'].toString(), child: Text(b['name'], style: const TextStyle(color: Colors.white)))).toList(),
        onChanged: (val) { setState(() { _bookBranchId = val; _bookSlot = null; }); _autoFetchSlots(state); }),
      const SizedBox(height: 12),
      // Service
      DropdownButtonFormField<String>(value: _bookServiceId,
        hint: const Text('Select Service', style: TextStyle(color: Colors.white70)),
        style: const TextStyle(color: Colors.white, fontSize: 14),
        dropdownColor: const Color(0xFF1A2634),
        items: state.services.map((s) => DropdownMenuItem<String>(value: s['id'].toString(), child: Text('${s['name']} (₹${s['price']})', style: const TextStyle(color: Colors.white)))).toList(),
        onChanged: (val) { setState(() { _bookServiceId = val; _bookSlot = null; }); }),
      const SizedBox(height: 12),
      // Doctor — with "Any Available" default
      DropdownButtonFormField<String>(value: _bookDoctorId,
        hint: const Text('Select Doctor', style: TextStyle(color: Colors.white70)),
        style: const TextStyle(color: Colors.white, fontSize: 14),
        dropdownColor: const Color(0xFF1A2634),
        items: [
          const DropdownMenuItem<String>(value: 'any', child: Text('🩺 Any Available Doctor (Recommended)', style: TextStyle(color: Colors.white))),
          ...state.doctors.map((d) => DropdownMenuItem<String>(value: d['id'].toString(), child: Text('Dr. ${d['first_name']} ${d['last_name']}', style: const TextStyle(color: Colors.white)))),
        ],
        onChanged: (val) { setState(() { _bookDoctorId = val; _bookSlot = null; }); _autoFetchSlots(state); }),
      const SizedBox(height: 16),
      // Date
      ListTile(
        title: Text('Date: ${DateFormat('EEEE, MMM d, yyyy').format(_bookDate)}'),
        trailing: const Icon(Icons.date_range, color: Color(0xFF14B8A6)),
        onTap: () async {
          final picked = await showDatePicker(context: context, initialDate: _bookDate, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 30)));
          if (picked != null) { setState(() { _bookDate = picked; _bookSlot = null; }); _autoFetchSlots(state); }
        }),
      const SizedBox(height: 16),
      // Slots display
      if (state.slots.isNotEmpty) ...[
        const Text('Available Time Slots', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        const Text('🟢 Available  🔴 Taken', style: TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: state.slots.map((s) {
          final bool avail = s['available'];
          final String time = s['startTime'];
          final String docName = s['doctorName'] ?? '';
          final String docId = s['doctorId'] ?? '';
          final bool selected = _bookSlot == time && _bookSlotDoctorId == docId;

          return Tooltip(
            message: avail ? '$docName — Available' : '$docName — TAKEN (not bookable)',
            child: ChoiceChip(
              label: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(time, style: TextStyle(fontWeight: FontWeight.bold, color: avail ? (selected ? Colors.white : null) : Colors.red.withValues(alpha: 0.6))),
                if (_bookDoctorId == 'any') Text(docName, style: TextStyle(fontSize: 10, color: avail ? Colors.grey : Colors.red.withValues(alpha: 0.4))),
              ]),
              selected: selected,
              selectedColor: const Color(0xFF0D9488),
              backgroundColor: avail ? const Color(0xFF1A2634) : Colors.red.withValues(alpha: 0.1),
              onSelected: avail ? (val) { setState(() { _bookSlot = val ? time : null; _bookSlotDoctorId = val ? docId : null; }); }
                : (_) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('⚠️ This slot is already taken. Please choose a different time.'), backgroundColor: Colors.red)); },
            ),
          );
        }).toList()),
      ] else if (_bookBranchId != null && _bookDoctorId != null) ...[
        const Padding(padding: EdgeInsets.all(24), child: Text('No slots available for this selection. Try a different date or doctor.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))),
      ],
      const SizedBox(height: 32),
      ElevatedButton(
        onPressed: (_bookSlot == null || _bookServiceId == null || _bookBranchId == null) ? null
          : () async {
              final doctorId = _bookSlotDoctorId ?? _bookDoctorId!;
              final res = await state.bookAppointment(doctorId: doctorId, branchId: _bookBranchId!, serviceId: _bookServiceId!,
                scheduledDate: DateFormat('yyyy-MM-dd').format(_bookDate), startTime: _bookSlot!);
              if (res['success'] == true) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✓ Appointment booked successfully!')));
                setState(() { _bookSlot = null; _bookSlotDoctorId = null; });
                _tabController.animateTo(0);
              } else {
                showDialog(context: context, builder: (ctx) => AlertDialog(
                  title: const Text('Booking Failed'),
                  content: Text(res['error'] ?? 'Could not book. The slot may have been taken.'),
                  actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
                ));
              }
            },
        style: tealButtonStyle(padding: const EdgeInsets.symmetric(vertical: 16)),
        child: const Text('Book Appointment', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
    ]));
  }

  void _autoFetchSlots(AppState state) {
    if (_bookDoctorId != null && _bookBranchId != null) {
      state.fetchAvailableSlots(_bookDoctorId!, _bookBranchId!, DateFormat('yyyy-MM-dd').format(_bookDate));
    }
  }

  // NEW: Clinical History with real data
  Widget _buildClinicalHistoryTab(AppState state) {
    if (state.clinicalHistory.isEmpty) {
      return const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.history, size: 64, color: Color(0xFF243040)),
        SizedBox(height: 16),
        Text('No clinical records yet.', style: TextStyle(color: Colors.grey, fontSize: 16)),
        Text('Records will appear after your first completed appointment.', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
      ]));
    }
    return ListView.builder(padding: const EdgeInsets.all(16), itemCount: state.clinicalHistory.length, itemBuilder: (context, index) {
      final record = state.clinicalHistory[index];
      final date = record['scheduled_date']?.toString().split('T')[0] ?? '';
      final medications = record['medications'];
      List<dynamic> medList = [];
      if (medications != null) {
        if (medications is String) { try { medList = jsonDecode(medications); } catch (_) {} }
        else if (medications is List) { medList = medications; }
      }
      return AnimatedPremiumCard(borderColor: const Color(0xFF0D9488),
        child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.medical_information, color: Color(0xFF14B8A6)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(record['service_name'] ?? 'Treatment', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Text('Dr. ${record['doc_first']} ${record['doc_last']} | $date', style: const TextStyle(color: Colors.grey)),
            ])),
          ]),
          const Divider(color: Color(0xFF243040)),
          Text('Diagnosis: ${record['diagnosis']}', style: const TextStyle(fontSize: 14)),
          if (record['procedure_notes'] != null && record['procedure_notes'].toString().isNotEmpty)
            Text('Notes: ${record['procedure_notes']}', style: const TextStyle(color: Colors.grey)),
          if (medList.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Prescriptions:', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
            ...medList.map((med) => Text('• ${med['name']} — ${med['dosage']} ${med['frequency']} for ${med['duration']}', style: const TextStyle(fontSize: 13))),
          ],
        ])));
    });
  }

  // NEW: Patient Profile Tab
  Widget _buildProfileTab(AppState state) {
    if (state.patientProfile == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return _ProfileEditor(profile: state.patientProfile!, state: state);
  }
}

// Extracted as separate stateful widget to manage its own controllers
class _ProfileEditor extends StatefulWidget {
  final Map<String, dynamic> profile;
  final AppState state;
  const _ProfileEditor({required this.profile, required this.state});
  @override
  State<_ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<_ProfileEditor> {
  late TextEditingController _firstName;
  late TextEditingController _lastName;
  late TextEditingController _email;
  late TextEditingController _phone;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _firstName = TextEditingController(text: widget.profile['first_name'] ?? '');
    _lastName = TextEditingController(text: widget.profile['last_name'] ?? '');
    _email = TextEditingController(text: widget.profile['email'] ?? '');
    _phone = TextEditingController(text: widget.profile['phone'] ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24),
      child: Container(constraints: const BoxConstraints(maxWidth: 500), padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: const Color(0xFF1A2634), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFF243040))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircleAvatar(radius: 36, backgroundColor: Color(0xFF0D9488), child: Icon(Icons.person, size: 40, color: Colors.white)),
          ]),
          const SizedBox(height: 16),
          const Text('Edit Your Profile', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 24),
          TextField(controller: _firstName, decoration: const InputDecoration(labelText: 'First Name', prefixIcon: Icon(Icons.person))),
          const SizedBox(height: 12),
          TextField(controller: _lastName, decoration: const InputDecoration(labelText: 'Last Name', prefixIcon: Icon(Icons.person_outline))),
          const SizedBox(height: 12),
          TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email))),
          const SizedBox(height: 12),
          TextField(controller: _phone, decoration: const InputDecoration(labelText: 'Phone', prefixIcon: Icon(Icons.phone))),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _saving ? null : () async {
              setState(() { _saving = true; });
              bool ok = await widget.state.updatePatientProfile({
                'firstName': _firstName.text, 'lastName': _lastName.text, 'email': _email.text, 'phone': _phone.text,
              });
              setState(() { _saving = false; });
              if (ok) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated!'))); }
            },
            style: tealButtonStyle(padding: const EdgeInsets.symmetric(vertical: 16)),
            child: _saving ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Save Changes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 16),
          if (widget.profile['insurance_provider'] != null && widget.profile['insurance_provider'].toString().isNotEmpty)
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFF0F1923), borderRadius: BorderRadius.circular(8)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Insurance', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF14B8A6))),
                Text('Provider: ${widget.profile['insurance_provider']}'),
                Text('Policy: ${widget.profile['insurance_policy_number']}'),
              ])),
        ]))));
  }
}
