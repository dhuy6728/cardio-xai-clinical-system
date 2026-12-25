import 'package:flutter/material.dart';
import '../models/patient.dart';
import '../services/api_service.dart';

class AssessmentScreen extends StatefulWidget {
  final String apiHost;
  final Map<String, dynamic>? user;

  const AssessmentScreen({
    super.key,
    required this.apiHost,
    this.user,
  });

  @override
  State<AssessmentScreen> createState() => _AssessmentScreenState();
}

class _AssessmentScreenState extends State<AssessmentScreen> {
  final _formKey = GlobalKey<FormState>();

  // Input Controllers: Hoàn toàn trống, không nhập sẵn dữ liệu
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _apHiController = TextEditingController();
  final _apLoController = TextEditingController();
  final _nameController = TextEditingController();

  int _gender = 2; // 2: Nam, 1: Nữ
  int? _cholesterol; // Để trống, yêu cầu người dùng chọn
  int? _gluc; // Để trống, yêu cầu người dùng chọn
  bool _usedEstimatedBiochem = false;

  // Chế độ sàng lọc bằng triệu chứng khi bệnh nhân chưa có máy đo huyết áp
  bool _symptomMode = false;
  bool _symChestPain = false;
  bool _symShortBreath = false;
  bool _symDizziness = false;
  bool _symPalpitation = false;
  bool _symFamilyHistory = false;
  Map<String, dynamic>? _symptomTriageResult;
  bool _smoke = false;
  bool _alco = false;
  bool _active = false;

  bool _isLoading = false;
  FullAnalysisResult? _analysisResult;

  bool get _isDoctor => (widget.user?['role'] ?? 'patient') == 'doctor';

  String get _effectiveName {
    if (_isDoctor) {
      final name = _nameController.text.trim();
      return name.isNotEmpty ? name : 'Bệnh nhân';
    }
    return widget.user?['full_name'] ?? 'Bệnh nhân';
  }

  // Tính BMI động khi người dùng nhập chiều cao và cân nặng
  double? get _calculatedBmi {
    final h = double.tryParse(_heightController.text.trim());
    final w = double.tryParse(_weightController.text.trim());
    if (h != null && w != null && h > 0 && w > 0) {
      final val = w / ((h / 100) * (h / 100));
      return double.parse(val.toStringAsFixed(1));
    }
    return null;
  }

  @override
  void dispose() {
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _apHiController.dispose();
    _apLoController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submitAnalysis() async {
    // Ẩn bàn phím
    FocusManager.instance.primaryFocus?.unfocus();

    if (_formKey.currentState != null && !_formKey.currentState!.validate()) {
      return;
    }

    if (!_isDoctor && _symptomMode) {
      _runSymptomScreening();
      return;
    }

    if (_cholesterol == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn mức Cholesterol toàn phần'),
          backgroundColor: Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_gluc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn mức Đường huyết đói'),
          backgroundColor: Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final age = double.tryParse(_ageController.text.trim()) ?? 45.0;
      final height = double.tryParse(_heightController.text.trim()) ?? 165.0;
      final weight = double.tryParse(_weightController.text.trim()) ?? 65.0;
      final apHi = int.tryParse(_apHiController.text.trim()) ?? 120;
      final apLo = int.tryParse(_apLoController.text.trim()) ?? 80;

      final isEstimatedBiochem = (_cholesterol == 0 || _gluc == 0);
      final effectiveChol = (_cholesterol == 0) ? 1 : _cholesterol!;
      final effectiveGluc = (_gluc == 0) ? 1 : _gluc!;

      final input = PatientInput(
        age: age,
        gender: _gender,
        height: height,
        weight: weight,
        apHi: apHi,
        apLo: apLo,
        cholesterol: effectiveChol,
        gluc: effectiveGluc,
        smoke: _smoke ? 1 : 0,
        alco: _alco ? 1 : 0,
        active: _active ? 1 : 0,
        patientName: _effectiveName,
        userId: widget.user?['id'],
      );

      final result = await ApiService.analyzePatient(input, customHost: widget.apiHost);

      setState(() {
        _analysisResult = result;
        _symptomTriageResult = null;
        _usedEstimatedBiochem = isEstimatedBiochem;
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isDoctor
                ? 'Đã phân tích lâm sàng và lưu vào kho lưu trữ!'
                : 'Đã đánh giá và lưu vào kho lưu trữ sức khỏe của bạn!'),
            backgroundColor: const Color(0xFF16A34A),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi phân tích: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Widget _buildBmiBadge() {
    final bmi = _calculatedBmi;
    if (bmi == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
        child: const Text(
          'BMI: --',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFF64748B),
          ),
        ),
      );
    }

    final isObese = bmi >= 25.0;
    final isOverweight = bmi >= 23.0 && bmi < 25.0;
    final statusText = isObese ? 'Béo phì' : (isOverweight ? 'Thừa cân' : 'Bình thường');
    final bgColor = isObese ? Colors.red.shade50 : (isOverweight ? Colors.amber.shade50 : Colors.green.shade50);
    final textColor = isObese ? Colors.red.shade800 : (isOverweight ? Colors.amber.shade900 : Colors.green.shade800);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: textColor.withOpacity(0.3)),
      ),
      child: Text(
        'BMI: $bmi ($statusText)',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = _isDoctor ? const Color(0xFF0F4C81) : const Color(0xFF0284C7);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: themeColor,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isDoctor ? 'Hội chẩn lâm sàng (Bác sĩ)' : 'Tự đánh giá nguy cơ tim mạch',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
            ),
            Text(
              _isDoctor ? 'Hỗ trợ quyết định y khoa minh bạch XAI' : 'Theo dõi chỉ số và phòng ngừa biến cố',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        behavior: HitTestBehavior.translucent,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          // Đảm bảo khoảng cách cuộn dưới cùng để nút bấm không bao giờ bị che khuất bởi navigation bar
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 80),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Thông tin người dùng (Bệnh nhân)
              if (!_isDoctor)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.person, color: Color(0xFF0284C7), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.user?['full_name'] ?? 'Bệnh nhân',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Kết quả sẽ tự động lưu vào kho lưu trữ cá nhân',
                              style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              // Thẻ Form Nhập Liệu
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header phần 1
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                _isDoctor ? 'Thông tin ca bệnh' : 'Thể trạng và sức khỏe',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: themeColor),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildBmiBadge(),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Nhập tên bệnh nhân (Chỉ hiển thị cho Bác sĩ)
                        if (_isDoctor) ...[
                          TextFormField(
                            controller: _nameController,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: 'Họ và tên bệnh nhân khám',
                              hintText: 'Nhập họ và tên bệnh nhân',
                              prefixIcon: const Icon(Icons.person_outline, size: 20),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: themeColor, width: 1.5)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            ),
                            validator: (val) {
                              if (_isDoctor && (val == null || val.trim().isEmpty)) {
                                return 'Vui lòng nhập họ và tên bệnh nhân';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Hàng 1: Tuổi & Giới tính (Cân đối 2 cột hoàn hảo)
                        Row(
                          children: [
                            // Ô nhập tuổi
                            Expanded(
                              child: TextFormField(
                                controller: _ageController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: 'Tuổi',
                                  hintText: 'Nhập số tuổi',
                                  prefixIcon: const Icon(Icons.cake_outlined, size: 18),
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: themeColor, width: 1.5)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return 'Vui lòng nhập tuổi';
                                  final num = int.tryParse(v.trim());
                                  if (num == null || num < 10 || num > 120) return 'Từ 10 đến 120';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Chọn giới tính
                            Expanded(
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                                        onTap: () => setState(() => _gender = 2),
                                        child: Container(
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: _gender == 2 ? themeColor.withOpacity(0.12) : Colors.transparent,
                                            borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                                          ),
                                          child: Text(
                                            'Nam',
                                            style: TextStyle(
                                              fontWeight: _gender == 2 ? FontWeight.bold : FontWeight.w500,
                                              color: _gender == 2 ? themeColor : const Color(0xFF64748B),
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(width: 1, color: const Color(0xFFE2E8F0)),
                                    Expanded(
                                      child: InkWell(
                                        borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
                                        onTap: () => setState(() => _gender = 1),
                                        child: Container(
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: _gender == 1 ? themeColor.withOpacity(0.12) : Colors.transparent,
                                            borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
                                          ),
                                          child: Text(
                                            'Nữ',
                                            style: TextStyle(
                                              fontWeight: _gender == 1 ? FontWeight.bold : FontWeight.w500,
                                              color: _gender == 1 ? themeColor : const Color(0xFF64748B),
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Hàng 2: Chiều cao & Cân nặng (Cân đối 2 cột)
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _heightController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: 'Chiều cao (cm)',
                                  hintText: 'Nhập chiều cao',
                                  prefixIcon: const Icon(Icons.height, size: 18),
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: themeColor, width: 1.5)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                onChanged: (_) => setState(() {}),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return 'Vui lòng nhập chiều cao';
                                  final val = double.tryParse(v.trim());
                                  if (val == null || val < 50 || val > 250) return 'Từ 50 - 250 cm';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _weightController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: 'Cân nặng (kg)',
                                  hintText: 'Nhập cân nặng',
                                  prefixIcon: const Icon(Icons.monitor_weight_outlined, size: 18),
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: themeColor, width: 1.5)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                onChanged: (_) => setState(() {}),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return 'Vui lòng nhập cân nặng';
                                  final val = double.tryParse(v.trim());
                                  if (val == null || val < 20 || val > 300) return 'Từ 20 - 300 kg';
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),
                        const Divider(height: 1),
                        const SizedBox(height: 14),

                        // Header phần 2: Huyết áp & Sinh hóa (hoặc Triệu chứng)
                        Text(
                          _symptomMode && !_isDoctor
                              ? 'Khảo sát triệu chứng & tiền sử'
                              : 'Huyết áp & chỉ số sinh hóa',
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: themeColor),
                        ),
                        if (!_isDoctor) ...[
                          const SizedBox(height: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              setState(() {
                                _symptomMode = !_symptomMode;
                                _analysisResult = null;
                                _symptomTriageResult = null;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: _symptomMode ? const Color(0xFFE0F2FE) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _symptomMode ? themeColor : const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _symptomMode ? Icons.check_box : Icons.check_box_outline_blank,
                                    size: 18,
                                    color: _symptomMode ? themeColor : const Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      'Tôi chưa có máy đo huyết áp (Sàng lọc bằng triệu chứng)',
                                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),

                        if (!_isDoctor && _symptomMode) ...[
                          _buildSymptomOption(
                            title: 'Đau thắt / tức nặng vùng ngực (đặc biệt khi gắng sức)',
                            value: _symChestPain,
                            themeColor: themeColor,
                            onChanged: (v) => setState(() => _symChestPain = v),
                          ),
                          _buildSymptomOption(
                            title: 'Khó thở, hụt hơi khi đi lại nhanh hoặc khi nằm',
                            value: _symShortBreath,
                            themeColor: themeColor,
                            onChanged: (v) => setState(() => _symShortBreath = v),
                          ),
                          _buildSymptomOption(
                            title: 'Hoa mắt, chóng mặt hoặc đau đầu vùng gáy thường xuyên',
                            value: _symDizziness,
                            themeColor: themeColor,
                            onChanged: (v) => setState(() => _symDizziness = v),
                          ),
                          _buildSymptomOption(
                            title: 'Hồi hộp, tim đập nhanh hoặc bỏ nhịp bất thường',
                            value: _symPalpitation,
                            themeColor: themeColor,
                            onChanged: (v) => setState(() => _symPalpitation = v),
                          ),
                          _buildSymptomOption(
                            title: 'Tiền sử gia đình bệnh tim sớm hoặc từng báo tăng huyết áp',
                            value: _symFamilyHistory,
                            themeColor: themeColor,
                            onChanged: (v) => setState(() => _symFamilyHistory = v),
                          ),
                          const SizedBox(height: 4),
                        ] else ...[
                          // Hàng 3: Huyết áp tâm thu & Huyết áp tâm trương (Đồng đều chiều cao)
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _apHiController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: 'HA Tâm thu (mmHg)',
                                  hintText: 'Chỉ số tối đa',
                                  prefixIcon: const Icon(Icons.speed_outlined, size: 18),
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: themeColor, width: 1.5)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return 'Vui lòng nhập HA tối đa';
                                  final val = int.tryParse(v.trim());
                                  if (val == null || val < 60 || val > 260) return 'Từ 60 - 260';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _apLoController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: 'HA Tâm trương (mmHg)',
                                  hintText: 'Chỉ số tối thiểu',
                                  prefixIcon: const Icon(Icons.speed_outlined, size: 18),
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: themeColor, width: 1.5)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return 'Vui lòng nhập HA tối thiểu';
                                  final val = int.tryParse(v.trim());
                                  if (val == null || val < 40 || val > 180) return 'Từ 40 - 180';
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Dropdown Cholesterol
                        DropdownButtonFormField<int>(
                          value: _cholesterol,
                          isDense: true,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Cholesterol toàn phần',
                            hintText: 'Chọn mức cholesterol',
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: themeColor, width: 1.5)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          items: [
                            if (!_isDoctor)
                              const DropdownMenuItem(
                                value: 0,
                                child: Text(
                                  'Chưa xét nghiệm (Ước lượng mức nền)',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Color(0xFF475569)),
                                ),
                              ),
                            const DropdownMenuItem(value: 1, child: Text('Mức 1: Bình thường (< 5.2 mmol/L)', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13))),
                            const DropdownMenuItem(value: 2, child: Text('Mức 2: Hơi cao (5.2 - 6.2 mmol/L)', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13))),
                            const DropdownMenuItem(value: 3, child: Text('Mức 3: Rất cao (> 6.2 mmol/L)', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13))),
                          ],
                          onChanged: (v) => setState(() => _cholesterol = v),
                        ),
                        const SizedBox(height: 12),

                        // Dropdown Glucose
                        DropdownButtonFormField<int>(
                          value: _gluc,
                          isDense: true,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Đường huyết đói (Glucose)',
                            hintText: 'Chọn mức đường huyết',
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: themeColor, width: 1.5)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          items: [
                            if (!_isDoctor)
                              const DropdownMenuItem(
                                value: 0,
                                child: Text(
                                  'Chưa xét nghiệm (Ước lượng mức nền)',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Color(0xFF475569)),
                                ),
                              ),
                            const DropdownMenuItem(value: 1, child: Text('Mức 1: Bình thường (< 5.6 mmol/L)', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13))),
                            const DropdownMenuItem(value: 2, child: Text('Mức 2: Tiền ĐTĐ (5.6 - 6.9 mmol/L)', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13))),
                            const DropdownMenuItem(value: 3, child: Text('Mức 3: Đái tháo đường (≥ 7.0 mmol/L)', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13))),
                          ],
                          onChanged: (v) => setState(() => _gluc = v),
                        ),
                        ],
                        const SizedBox(height: 14),

                        // Lối sống & Thói quen (Cân đối 3 mục nằm gọn 1 hàng)
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Lối sống & thói quen',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildLifestyleChip(
                                      label: 'Hút thuốc',
                                      isSelected: _smoke,
                                      themeColor: themeColor,
                                      onTap: () => setState(() => _smoke = !_smoke),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _buildLifestyleChip(
                                      label: 'Rượu bia',
                                      isSelected: _alco,
                                      themeColor: themeColor,
                                      onTap: () => setState(() => _alco = !_alco),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _buildLifestyleChip(
                                      label: 'Vận động',
                                      isSelected: _active,
                                      themeColor: themeColor,
                                      onTap: () => setState(() => _active = !_active),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Nút Gửi Phân Tích & Lưu Kho
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton.icon(
                            icon: _isLoading
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : const Icon(Icons.analytics_outlined, size: 20),
                            label: Text(
                              _isDoctor
                                  ? 'Phân tích lâm sàng & lưu kho lưu trữ'
                                  : (_symptomMode ? 'Sàng lọc triệu chứng tim mạch' : 'Đánh giá nguy cơ & lưu kho lưu trữ'),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: themeColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: _isLoading ? null : _submitAnalysis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Kết quả sàng lọc triệu chứng hoặc phân tích AI (Hiển thị sau khi submit)
              if (_symptomTriageResult != null) ...[
                const SizedBox(height: 18),
                _buildSymptomResultCard(_symptomTriageResult!),
              ],
              if (_analysisResult != null) ...[
                const SizedBox(height: 18),
                _buildResultCard(_analysisResult!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLifestyleChip({
    required String label,
    required bool isSelected,
    required Color themeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? themeColor.withOpacity(0.12) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? themeColor : const Color(0xFFCBD5E1),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? Icons.check_circle : Icons.circle_outlined,
              size: 15,
              color: isSelected ? themeColor : const Color(0xFF94A3B8),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? themeColor : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _runSymptomScreening() {
    final age = double.tryParse(_ageController.text.trim()) ?? 45.0;
    final height = double.tryParse(_heightController.text.trim()) ?? 165.0;
    final weight = double.tryParse(_weightController.text.trim()) ?? 65.0;
    final hM = height / 100.0;
    final bmi = hM > 0 ? weight / (hM * hM) : 22.0;

    int score = 0;
    final List<String> notedFactors = [];

    if (_symChestPain) {
      score += 2;
      notedFactors.add('Đau tức / nặng vùng ngực');
    }
    if (_symShortBreath) {
      score += 2;
      notedFactors.add('Khó thở, hụt hơi khi gắng sức/nằm');
    }
    if (_symDizziness) {
      score += 1;
      notedFactors.add('Hoa mắt, chóng mặt hoặc đau đầu vùng gáy');
    }
    if (_symPalpitation) {
      score += 1;
      notedFactors.add('Hồi hộp, tim đập nhanh/loạn nhịp');
    }
    if (_symFamilyHistory) {
      score += 1;
      notedFactors.add('Tiền sử gia đình bệnh tim / từng tăng huyết áp');
    }

    if (age >= 55) {
      score += 1;
      notedFactors.add('Tuổi từ 55 trở lên (${age.toInt()} tuổi)');
    }
    if (bmi >= 25.0) {
      score += 1;
      notedFactors.add('Thể trạng thừa cân/béo phì (BMI ${bmi.toStringAsFixed(1)})');
    }
    if (_smoke) {
      score += 1;
      notedFactors.add('Đang hút thuốc lá');
    }
    if (!_active) {
      score += 1;
      notedFactors.add('Ít vận động thể lực');
    }

    String level;
    String advice;
    int severity; // 2: high, 1: mod, 0: low
    if ((_symChestPain && _symShortBreath) || score >= 5) {
      severity = 2;
      level = 'Cảnh báo cao — Cần đi khám sớm';
      advice = 'Bạn có nhiều triệu chứng/yếu tố cảnh báo tim mạch quan trọng. Hãy đến cơ sở y tế gần nhất để đo huyết áp, điện tâm đồ (ECG) và kiểm tra chuyên khoa Tim mạch sớm.';
    } else if (score >= 2) {
      severity = 1;
      level = 'Cảnh báo trung bình — Nên đo huyết áp';
      advice = 'Bạn có một số dấu hiệu hoặc yếu tố nguy cơ cần lưu ý. Bạn nên ghé nhà thuốc/trạm y tế để đo huyết áp chuẩn xác và quay lại nhập số đo để AI phân tích chi tiết.';
    } else {
      severity = 0;
      level = 'Triệu chứng hiện tại thấp';
      advice = 'Chưa ghi nhận triệu chứng tim mạch đáng lo ngại. Hãy tiếp tục duy trì lối sống lành mạnh và kiểm tra huyết áp định kỳ 6 tháng/lần.';
    }

    setState(() {
      _analysisResult = null;
      _symptomTriageResult = {
        'severity': severity,
        'level': level,
        'score': score,
        'bmi': bmi.toStringAsFixed(1),
        'factors': notedFactors,
        'advice': advice,
      };
    });

    // Lưu vào bộ nhớ đệm cục bộ & đồng bộ lên Firebase Cloud Firestore
    ApiService.saveSymptomScreeningRecord(
      patientName: _effectiveName,
      age: age.toInt(),
      gender: _gender,
      height: height,
      weight: weight,
      bmi: bmi.toStringAsFixed(1),
      smoke: _smoke ? 1 : 0,
      alco: _alco ? 1 : 0,
      active: _active ? 1 : 0,
      severity: severity,
      score: score,
      level: level,
      factors: notedFactors,
      advice: advice,
      userId: widget.user?['id'],
    );

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã hoàn tất sàng lọc triệu chứng và lưu vào kho lưu trữ!'),
        backgroundColor: Color(0xFF16A34A),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildSymptomOption({
    required String title,
    required bool value,
    required Color themeColor,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onChanged(!value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: value ? themeColor.withOpacity(0.08) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: value ? themeColor : const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Icon(
                value ? Icons.check_box : Icons.check_box_outline_blank,
                size: 18,
                color: value ? themeColor : const Color(0xFF64748B),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: value ? FontWeight.w600 : FontWeight.w500,
                    color: const Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSymptomResultCard(Map<String, dynamic> res) {
    final severity = res['severity'] as int;
    final badgeColor = severity == 2 ? Colors.red : (severity == 1 ? Colors.orange : Colors.green);
    final factors = (res['factors'] as List<String>);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: badgeColor.shade300, width: 1.2),
      ),
      color: badgeColor.shade50.withOpacity(0.45),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Kết quả sàng lọc triệu chứng',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    res['level'] as String,
                    style: TextStyle(color: badgeColor.shade900, fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 16, color: Color(0xFFB45309)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Kết quả này dựa trên bảng khảo sát triệu chứng & thói quen (không sử dụng mô hình AI dự báo % do chưa có số đo huyết áp).',
                      style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E), height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
            if (factors.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Các dấu hiệu & yếu tố đã ghi nhận:',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 6),
              ...factors.map((f) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('• ', style: TextStyle(color: badgeColor.shade700, fontWeight: FontWeight.bold)),
                        Expanded(child: Text(f, style: const TextStyle(fontSize: 12, color: Color(0xFF334155)))),
                      ],
                    ),
                  )),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                res['advice'] as String,
                style: const TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF1E293B)),
              ),
            ),
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(Icons.check_circle, size: 16, color: Color(0xFF16A34A)),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Đã tự động lưu vào kho lưu trữ & đồng bộ Firebase.',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF166534), fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(FullAnalysisResult res) {
    final pred = res.prediction;
    final prob = pred.riskProbability;
    final isHigh = prob >= 0.65;
    final isMod = prob >= 0.35 && prob < 0.65;

    final badgeColor = isHigh ? Colors.red : (isMod ? Colors.orange : Colors.green);
    final badgeText = isHigh ? "Nguy cơ cao" : (isMod ? "Nguy cơ trung bình" : "Nguy cơ thấp (An toàn)");

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: badgeColor.shade300, width: 1.2),
      ),
      color: badgeColor.shade50.withOpacity(0.4),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Kết quả đánh giá nguy cơ',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(color: badgeColor.shade900, fontWeight: FontWeight.bold, fontSize: 11.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                '${(prob * 100).toStringAsFixed(1)}%',
                style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: badgeColor.shade800),
              ),
            ),
            Center(
              child: Text(
                'Xác suất bệnh tim mạch (Mô hình AI)',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ),
            if (_usedEstimatedBiochem) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 16, color: Color(0xFFB45309)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Chế độ sàng lọc sơ bộ: Bạn chưa nhập đủ chỉ số xét nghiệm sinh hóa (Cholesterol/Glucose), hệ thống đang ước lượng theo mức nền dựa trên tuổi, huyết áp, thể trạng và lối sống.',
                        style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E), height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                pred.recommendation,
                style: const TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF1E293B)),
              ),
            ),
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(Icons.check_circle, size: 16, color: Color(0xFF16A34A)),
                SizedBox(width: 6),
                Text(
                  'Đã tự động lưu vào kho lưu trữ của hệ thống.',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF166534), fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
