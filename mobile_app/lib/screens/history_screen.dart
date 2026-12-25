import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/firebase_service.dart';

class HistoryScreen extends StatefulWidget {
  final String apiHost;
  final Map<String, dynamic>? user;

  const HistoryScreen({
    super.key,
    required this.apiHost,
    this.user,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<Map<String, dynamic>>> _historyFuture;

  bool get _isDoctor => (widget.user?['role'] ?? 'patient') == 'doctor';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  void _loadHistory() {
    setState(() {
      _historyFuture = ApiService.fetchHistory(
        customHost: widget.apiHost,
      );
    });
  }

  Future<void> _deleteRecord(dynamic id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Bạn có chắc chắn muốn xóa hồ sơ này khỏi kho lưu trữ? Dữ liệu trên Firebase sẽ được đồng bộ ngay lập tức.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseService.deleteAssessmentRecord(id.toString());
      _loadHistory();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã xóa hồ sơ khỏi kho lưu trữ thành công!'),
            backgroundColor: Color(0xFF16A34A),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = _isDoctor ? const Color(0xFF0F4C81) : const Color(0xFF0284C7);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: themeColor,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isDoctor ? 'Kho lưu trữ bệnh án' : 'Kho lưu trữ sức khỏe',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
            Text(
              _isDoctor ? 'Danh sách bệnh nhân & hồ sơ lâm sàng (Firebase Sync)' : 'Lịch sử ngày khám & tình trạng nguy cơ (Firebase Sync)',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Làm mới kho lưu trữ',
            onPressed: _loadHistory,
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _historyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.cloud_off, size: 54, color: Colors.redAccent),
                    const SizedBox(height: 14),
                    Text(
                      'Không thể kết nối đến Kho lưu trữ:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, color: Colors.black87),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử kết nối lại'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: themeColor,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _loadHistory,
                    ),
                  ],
                ),
              ),
            );
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.folder_open, size: 54, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text(
                    _isDoctor
                        ? 'Chưa có hồ sơ bệnh án nào trong Kho lưu trữ.'
                        : 'Bạn chưa có lần chẩn đoán nào trong Kho lưu trữ.\nHãy vào mục "Chẩn đoán" để bắt đầu.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ],
              ),
            );
          }

          final records = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async => _loadHistory(),
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: records.length,
              itemBuilder: (context, index) {
                final r = records[index];
                final isSymptom = r['assessment_type'] == 'symptom_screening';
                final double? riskProb = r['risk_probability'] is num
                    ? (r['risk_probability'] as num).toDouble()
                    : null;
                final int severity = isSymptom
                    ? ((r['symptom_severity'] is num) ? (r['symptom_severity'] as num).toInt() : 0)
                    : 0;

                final bool isHigh = isSymptom ? severity == 2 : (riskProb ?? 0) >= 0.65;
                final bool isMod = isSymptom ? severity == 1 : ((riskProb ?? 0) >= 0.35 && (riskProb ?? 0) < 0.65);

                final badgeColor = isHigh ? Colors.red : (isMod ? Colors.orange : Colors.green);
                final statusText = isSymptom
                    ? (r['risk_level']?.toString() ?? 'Sàng lọc triệu chứng')
                    : (isHigh ? "Nguy cơ cao" : (isMod ? "Nguy cơ trung bình" : "Nguy cơ thấp (An toàn)"));
                final badgeLabel = isSymptom
                    ? statusText
                    : '$statusText (${((riskProb ?? 0) * 100).toStringAsFixed(1)}%)';

                final dateStr = r['created_at'] != null
                    ? r['created_at'].toString().replaceFirst('T', ' ').split('.').first
                    : 'Gần đây';

                return Card(
                  elevation: 0,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  margin: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _showRecordDetail(context, r),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Icon(
                                      _isDoctor ? Icons.person : Icons.calendar_today,
                                      size: 16,
                                      color: themeColor,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _isDoctor
                                            ? '${r['patient_name'] ?? 'Bệnh nhân'} (#${r['id']})'
                                            : 'Ngày khám: $dateStr',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: Color(0xFF0F172A),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(
                                  color: badgeColor.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  badgeLabel,
                                  style: TextStyle(
                                    color: badgeColor.shade900,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                                tooltip: 'Xóa hồ sơ',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => _deleteRecord(r['id']),
                              ),
                            ],
                          ),

                          if (_isDoctor) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Thời gian khám: $dateStr',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            ),
                          ],

                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFF1F5F9)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: isSymptom
                                  ? [
                                      _buildMiniMetric('Huyết áp', 'Chưa đo'),
                                      _buildMiniMetric('BMI', '${r['bmi'] ?? '--'} kg/m²'),
                                      _buildMiniMetric('Tuổi', '${r['age'] ?? '--'} tuổi'),
                                      _buildMiniMetric('Sàng lọc', '${r['symptom_score'] ?? 0} điểm'),
                                    ]
                                  : [
                                      _buildMiniMetric('Huyết áp', '${r['ap_hi']}/${r['ap_lo']} mmHg'),
                                      _buildMiniMetric('BMI', '${r['bmi'] ?? '--'} kg/m²'),
                                      _buildMiniMetric('Tuổi', '${r['age']} tuổi'),
                                      _buildMiniMetric('Cholesterol', 'Mức ${r['cholesterol']}'),
                                    ],
                            ),
                          ),

                          if (r['recommendation'] != null && r['recommendation'].toString().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              '💡 ${r['recommendation']}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.35),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                'Xem chi tiết',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: themeColor,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(Icons.chevron_right, size: 16, color: themeColor),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _showRecordDetail(BuildContext context, Map<String, dynamic> r) {
    final themeColor = _isDoctor ? const Color(0xFF0F4C81) : const Color(0xFF0284C7);
    final isSymptom = r['assessment_type'] == 'symptom_screening';
    final double? riskProb = r['risk_probability'] is num
        ? (r['risk_probability'] as num).toDouble()
        : null;
    final int severity = isSymptom
        ? ((r['symptom_severity'] is num) ? (r['symptom_severity'] as num).toInt() : 0)
        : 0;
    final bool isHigh = isSymptom ? severity == 2 : (riskProb ?? 0) >= 0.65;
    final bool isMod = isSymptom ? severity == 1 : ((riskProb ?? 0) >= 0.35 && (riskProb ?? 0) < 0.65);
    final badgeColor = isHigh ? Colors.red : (isMod ? Colors.orange : Colors.green);
    final statusText = isSymptom
        ? (r['risk_level']?.toString() ?? 'Sàng lọc triệu chứng')
        : (isHigh ? 'Nguy cơ cao' : (isMod ? 'Nguy cơ trung bình' : 'Nguy cơ thấp (An toàn)'));
    final dateStr = r['created_at'] != null
        ? r['created_at'].toString().replaceFirst('T', ' ').split('.').first
        : 'Gần đây';
    final List<String> factors = (r['symptom_factors'] is List)
        ? (r['symptom_factors'] as List).map((e) => e.toString()).toList()
        : [];

    String yesNo(dynamic v) => (v == 1 || v == true) ? 'Có' : 'Không';
    String cholLabel(dynamic v) {
      if (v == 1) return 'Mức 1 (Bình thường)';
      if (v == 2) return 'Mức 2 (Hơi cao)';
      if (v == 3) return 'Mức 3 (Rất cao)';
      return 'Chưa xét nghiệm';
    }
    String glucLabel(dynamic v) {
      if (v == 1) return 'Mức 1 (Bình thường)';
      if (v == 2) return 'Mức 2 (Tiền ĐTĐ)';
      if (v == 3) return 'Mức 3 (Đái tháo đường)';
      return 'Chưa xét nghiệm';
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (_, scrollController) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isDoctor
                              ? '${r['patient_name'] ?? 'Bệnh nhân'} (#${r['id']})'
                              : (isSymptom ? 'Chi tiết sàng lọc triệu chứng' : 'Chi tiết lần đánh giá'),
                          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                        ),
                        const SizedBox(height: 2),
                        Text('Ngày khám: $dateStr', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Color(0xFF64748B)),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(18),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: badgeColor.shade50,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: badgeColor.shade200),
                    ),
                    child: Column(
                      children: [
                        Text(
                          isSymptom
                              ? '${r['symptom_score'] ?? 0} điểm'
                              : '${((riskProb ?? 0) * 100).toStringAsFixed(1)}%',
                          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: badgeColor.shade800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          statusText,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: badgeColor.shade900),
                        ),
                        if (isSymptom) ...[
                          const SizedBox(height: 6),
                          const Text(
                            'Kết quả dựa trên khảo sát triệu chứng & thói quen (chưa có số đo huyết áp).',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Chỉ số đã ghi nhận', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        _buildDetailRow('Huyết áp', isSymptom ? 'Chưa đo' : '${r['ap_hi']}/${r['ap_lo']} mmHg'),
                        _buildDetailRow('Chỉ số BMI', '${r['bmi'] ?? '--'} kg/m²'),
                        _buildDetailRow('Tuổi', '${r['age'] ?? '--'} tuổi'),
                        if (!isSymptom) ...[
                          _buildDetailRow('Cholesterol', cholLabel(r['cholesterol'])),
                          _buildDetailRow('Đường huyết (Glucose)', glucLabel(r['gluc'])),
                        ],
                        _buildDetailRow('Hút thuốc lá', yesNo(r['smoke'])),
                        _buildDetailRow('Uống rượu bia', yesNo(r['alco'])),
                        _buildDetailRow('Vận động thể lực', yesNo(r['active']), isLast: true),
                      ],
                    ),
                  ),
                  if (isSymptom && factors.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('Dấu hiệu & yếu tố đã ghi nhận', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: factors
                            .map((f) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('• ', style: TextStyle(fontWeight: FontWeight.bold, color: badgeColor.shade700)),
                                      Expanded(child: Text(f, style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E293B)))),
                                    ],
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                  ],
                  if (r['recommendation'] != null && r['recommendation'].toString().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('Khuyến nghị theo dõi', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Text(
                        r['recommendation'].toString(),
                        style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF1E293B)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                      label: const Text('Xóa hồ sơ', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.redAccent),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _deleteRecord(r['id']);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: themeColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Đóng', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isLast = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: isLast ? null : const Border(bottom: BorderSide(color: Color(0xFFE2E8F0), width: 0.7)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniMetric(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
      ],
    );
  }
}
