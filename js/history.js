/**
 * HealthCare AI - History & Records Component Logic
 */

function renderPatientHistory(containerId = 'patient-records-container') {
  const container = document.getElementById(containerId);
  if (!container || typeof getSubmittedRecords !== 'function') return;

  const records = getSubmittedRecords();

  if (records.length === 0) {
    container.innerHTML = `
      <div class="text-center py-16 bg-white rounded-2xl border border-slate-200 p-8 shadow-sm">
        <div class="w-16 h-16 rounded-2xl bg-sky-50 text-sky-500 flex items-center justify-center mx-auto text-3xl mb-4">
          <i class="fa-solid fa-folder-open"></i>
        </div>
        <h3 class="text-lg font-bold text-slate-800">Kho lưu trữ hiện chưa có dữ liệu</h3>
        <p class="text-sm text-slate-500 mt-1 max-w-md mx-auto">
          Hệ thống chỉ hiển thị những ca bệnh thực sự được xác nhận. Hãy thực hiện lượt tự đánh giá đầu tiên của bạn để lưu lại lịch sử theo dõi sức khỏe.
        </p>
        <a href="assessment.html" class="mt-5 px-5 py-2.5 rounded-xl bg-sky-600 hover:bg-sky-700 text-white text-sm font-bold shadow transition active:scale-95 inline-flex items-center gap-2">
          <i class="fa-solid fa-heart-pulse"></i> Tự đánh giá ngay
        </a>
      </div>
    `;
    return;
  }

  container.innerHTML = records.map(rec => {
    const isSymptom = (rec.assessmentType || rec.assessment_type) === 'symptom_screening';
    const sev = rec.symptomSeverity ?? rec.symptom_severity ?? 0;
    const prob = rec.riskProb ?? rec.risk_probability;
    const lvl = rec.riskLevel || rec.risk_level || '';
    const isHigh = isSymptom ? sev === 2 : (prob >= 0.65 || lvl.includes('cao'));
    const isMod = isSymptom ? sev === 1 : (!isHigh && (prob >= 0.35 || lvl.includes('trung')));
    const badge = isHigh ? 'badge-high' : isMod ? 'badge-mod' : 'badge-low';
    const borderColor = isHigh ? 'border-red-200' : isMod ? 'border-amber-200' : 'border-emerald-200';
    const badgeText = isSymptom ? lvl : `${lvl} (${((prob || 0) * 100).toFixed(1)}%)`;

    const metricsHtml = isSymptom ? `
          <div>
            <span class="text-slate-400">Huyết áp đo:</span>
            <div class="font-bold text-slate-800 text-sm mt-0.5">Chưa đo</div>
          </div>
          <div>
            <span class="text-slate-400">Thể trạng BMI:</span>
            <div class="font-bold text-slate-800 text-sm mt-0.5">${rec.bmi || '--'} kg/m²</div>
          </div>
          <div>
            <span class="text-slate-400">Tuổi:</span>
            <div class="font-bold text-slate-800 text-sm mt-0.5">${rec.age || '--'} tuổi</div>
          </div>
          <div>
            <span class="text-slate-400">Điểm sàng lọc:</span>
            <div class="font-bold text-slate-800 text-sm mt-0.5">${rec.symptomScore ?? rec.symptom_score ?? 0} điểm</div>
          </div>` : `
          <div>
            <span class="text-slate-400">Huyết áp đo:</span>
            <div class="font-bold text-slate-800 text-sm mt-0.5">${rec.bp} mmHg</div>
          </div>
          <div>
            <span class="text-slate-400">Thể trạng BMI:</span>
            <div class="font-bold text-slate-800 text-sm mt-0.5">${rec.bmi} kg/m²</div>
          </div>
          <div>
            <span class="text-slate-400">Cholesterol:</span>
            <div class="font-bold text-slate-800 text-sm mt-0.5">Mức ${rec.chol || rec.cholesterol || 1}</div>
          </div>
          <div>
            <span class="text-slate-400">Đường huyết:</span>
            <div class="font-bold text-slate-800 text-sm mt-0.5">Mức ${rec.gluc || 1}</div>
          </div>`;

    return `
      <div onclick="openRecordDetailModal('${rec.id}')" class="cursor-pointer bg-white rounded-2xl border ${borderColor} p-5 sm:p-6 shadow-sm hover:shadow-md transition">
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2 border-b border-slate-100 pb-3 mb-3">
          <div class="flex items-center gap-3">
            <div class="w-10 h-10 rounded-xl bg-sky-50 text-sky-600 flex items-center justify-center font-bold text-lg">
              <i class="fa-regular fa-calendar-check"></i>
            </div>
            <div>
              <div class="text-sm font-bold text-slate-900">Ngày khám: ${rec.date || rec.created_at}</div>
              <div class="text-xs text-slate-400">${isSymptom ? 'Sàng lọc triệu chứng • Firebase Sync' : 'Kho lưu trữ an toàn'}</div>
            </div>
          </div>
          <div class="flex items-center gap-3">
            <span class="px-3 py-1 rounded-full text-xs font-bold ${badge}">
              ${badgeText}
            </span>
            <button onclick="event.stopPropagation(); deleteSubmittedRecord(${rec.id}, () => renderPatientHistory('${containerId}'))" title="Xóa bản ghi này" class="text-slate-300 hover:text-red-500 transition p-1">
              <i class="fa-solid fa-trash-can"></i>
            </button>
          </div>
        </div>
        <div class="grid grid-cols-2 sm:grid-cols-4 gap-3 text-xs mb-3 bg-slate-50 p-3 rounded-xl">
          ${metricsHtml}
        </div>
        <p class="text-xs text-slate-600 bg-sky-50/50 p-3 rounded-lg border border-sky-100/50">
          <b>Lời khuyên chuyên môn:</b> ${rec.recommendation}
        </p>
        <div class="mt-2.5 text-right text-xs font-bold text-sky-600">
          Xem chi tiết <i class="fa-solid fa-chevron-right ml-0.5 text-[10px]"></i>
        </div>
      </div>
    `;
  }).join('');
}

function renderDoctorHistory(containerId = 'doctor-records-container') {
  const container = document.getElementById(containerId);
  if (!container || typeof getSubmittedRecords !== 'function') return;

  const records = getSubmittedRecords();

  if (records.length === 0) {
    container.innerHTML = `
      <div class="text-center py-16 p-8">
        <div class="w-16 h-16 rounded-2xl bg-slate-100 text-slate-400 flex items-center justify-center mx-auto text-3xl mb-4">
          <i class="fa-solid fa-folder-closed"></i>
        </div>
        <h3 class="text-lg font-bold text-slate-800">Chưa có bệnh án nào trong kho lưu trữ</h3>
        <p class="text-sm text-slate-500 mt-1 max-w-md mx-auto">
          Khi bác sĩ thực hiện hội chẩn và bấm "Lưu hồ sơ", thông tin bệnh án cùng phân tích XAI sẽ được lưu lại tại đây.
        </p>
        <a href="doctor.html" class="mt-5 px-5 py-2.5 rounded-xl bg-sky-600 hover:bg-sky-700 text-white text-sm font-bold shadow transition active:scale-95 inline-flex items-center gap-2">
          <i class="fa-solid fa-stethoscope"></i> Khám ca mới
        </a>
      </div>
    `;
    return;
  }

  container.innerHTML = `
    <div class="overflow-x-auto">
      <table class="w-full text-left border-collapse text-sm">
        <thead>
          <tr class="bg-slate-50 border-b border-slate-200 text-xs font-bold text-slate-500">
            <th class="py-3.5 px-4">Tên bệnh nhân</th>
            <th class="py-3.5 px-4">Ngày khám</th>
            <th class="py-3.5 px-4">Phân tầng rủi ro</th>
            <th class="py-3.5 px-4">Huyết áp</th>
            <th class="py-3.5 px-4">BMI</th>
            <th class="py-3.5 px-4">Khuyến nghị & phác đồ</th>
            <th class="py-3.5 px-4 text-center">Thao tác</th>
          </tr>
        </thead>
        <tbody class="divide-y divide-slate-100">
          ${records.map(r => {
            const isSymptom = (r.assessmentType || r.assessment_type) === 'symptom_screening';
            const sev = r.symptomSeverity ?? r.symptom_severity ?? 0;
            const prob = r.riskProb ?? r.risk_probability;
            const lvl = r.riskLevel || r.risk_level || '';
            const isHigh = isSymptom ? sev === 2 : (prob >= 0.65 || lvl.includes('cao'));
            const isMod = isSymptom ? sev === 1 : (!isHigh && (prob >= 0.35 || lvl.includes('trung')));
            const badge = isHigh ? 'badge-high' : isMod ? 'badge-mod' : 'badge-low';
            const badgeText = isSymptom ? lvl : `${lvl} (${((prob || 0) * 100).toFixed(1)}%)`;
            return `
              <tr onclick="openRecordDetailModal('${r.id}')" class="cursor-pointer hover:bg-sky-50/60 transition">
                <td class="py-3 px-4 font-bold text-slate-900">
                  <i class="fa-solid fa-user-circle text-slate-400 mr-1.5"></i> ${r.patientName || r.patient_name || 'Bệnh nhân'}
                </td>
                <td class="py-3 px-4 text-xs text-slate-500">${r.date || r.created_at}</td>
                <td class="py-3 px-4">
                  <span class="px-2.5 py-1 rounded-full text-xs font-bold ${badge}">
                    ${badgeText}
                  </span>
                </td>
                <td class="py-3 px-4 font-semibold text-slate-800">${isSymptom ? 'Chưa đo' : r.bp}</td>
                <td class="py-3 px-4 font-semibold text-slate-800">${r.bmi}</td>
                <td class="py-3 px-4 text-xs text-slate-600 max-w-xs truncate" title="${r.recommendation}">
                  ${r.recommendation}
                </td>
                <td class="py-3 px-4 text-center">
                  <button onclick="event.stopPropagation(); deleteSubmittedRecord(${r.id}, () => renderDoctorHistory('${containerId}'))" class="text-slate-300 hover:text-red-500 transition p-1" title="Xóa bệnh án này">
                    <i class="fa-solid fa-trash-can"></i>
                  </button>
                </td>
              </tr>
            `;
          }).join('')}
        </tbody>
      </table>
    </div>
  `;
}

function openRecordDetailModal(id) {
  if (typeof getSubmittedRecords !== 'function') return;
  const rec = getSubmittedRecords().find(x => String(x.id) === String(id));
  if (!rec) return;

  const isSymptom = (rec.assessmentType || rec.assessment_type) === 'symptom_screening';
  const sev = rec.symptomSeverity ?? rec.symptom_severity ?? 0;
  const prob = rec.riskProb ?? rec.risk_probability;
  const lvl = rec.riskLevel || rec.risk_level || '';
  const isHigh = isSymptom ? sev === 2 : (prob >= 0.65 || lvl.includes('cao'));
  const isMod = isSymptom ? sev === 1 : (!isHigh && (prob >= 0.35 || lvl.includes('trung')));
  const boxTone = isHigh ? 'bg-red-50 border-red-200 text-red-900' : isMod ? 'bg-amber-50 border-amber-200 text-amber-900' : 'bg-emerald-50 border-emerald-200 text-emerald-900';
  const factors = rec.symptomFactors || rec.symptom_factors || [];
  const yesNo = v => (v == 1 || v === true) ? 'Có' : 'Không';

  const existing = document.getElementById('record-detail-modal');
  if (existing) existing.remove();

  const modal = document.createElement('div');
  modal.id = 'record-detail-modal';
  modal.className = 'fixed inset-0 z-50 flex items-center justify-center bg-slate-900/50 p-4';
  modal.onclick = (e) => { if (e.target === modal) modal.remove(); };
  modal.innerHTML = `
    <div class="bg-white rounded-2xl max-w-lg w-full max-h-[90vh] overflow-y-auto shadow-2xl border border-slate-200">
      <div class="flex items-start justify-between p-5 border-b border-slate-100">
        <div>
          <h3 class="text-lg font-extrabold text-slate-900">${isSymptom ? 'Chi tiết sàng lọc triệu chứng' : 'Chi tiết lần đánh giá'}</h3>
          <p class="text-xs text-slate-500 mt-0.5">${rec.patientName || rec.patient_name || 'Bệnh nhân'} • Ngày khám: ${rec.date || rec.created_at}</p>
        </div>
        <button onclick="document.getElementById('record-detail-modal')?.remove()" class="text-slate-400 hover:text-slate-700 text-lg px-1">
          <i class="fa-solid fa-xmark"></i>
        </button>
      </div>
      <div class="p-5 space-y-4">
        <div class="p-4 rounded-xl border text-center ${boxTone}">
          <div class="text-3xl font-black">${isSymptom ? `${rec.symptomScore ?? rec.symptom_score ?? 0} điểm` : `${((prob || 0) * 100).toFixed(1)}%`}</div>
          <div class="text-sm font-bold mt-1">${lvl}</div>
        </div>
        <div class="bg-slate-50 rounded-xl border border-slate-200 p-3.5 text-xs space-y-2">
          <div class="flex justify-between"><span class="text-slate-500">Huyết áp:</span><b>${isSymptom ? 'Chưa đo' : `${rec.bp} mmHg`}</b></div>
          <div class="flex justify-between"><span class="text-slate-500">Chỉ số BMI:</span><b>${rec.bmi || '--'} kg/m²</b></div>
          ${!isSymptom ? `<div class="flex justify-between"><span class="text-slate-500">Cholesterol:</span><b>Mức ${rec.chol || rec.cholesterol || 1}</b></div>
          <div class="flex justify-between"><span class="text-slate-500">Đường huyết (Glucose):</span><b>Mức ${rec.gluc || 1}</b></div>` : ''}
          <div class="flex justify-between"><span class="text-slate-500">Hút thuốc / Rượu bia / Vận động:</span><b>${yesNo(rec.smoke)} / ${yesNo(rec.alco)} / ${yesNo(rec.active)}</b></div>
        </div>
        ${isSymptom && Array.isArray(factors) && factors.length > 0 ? `
        <div class="bg-slate-50 rounded-xl border border-slate-200 p-3.5 text-xs">
          <div class="font-bold text-slate-700 mb-1.5">Dấu hiệu & yếu tố đã ghi nhận:</div>
          <ul class="list-disc pl-5 space-y-1 text-slate-600">${factors.map(f => `<li>${f}</li>`).join('')}</ul>
        </div>` : ''}
        <div class="bg-sky-50 border border-sky-200 rounded-xl p-3.5 text-xs text-slate-800 leading-relaxed">
          <div class="font-bold text-sky-900 mb-1">Khuyến nghị theo dõi:</div>
          ${rec.recommendation || ''}
        </div>
      </div>
      <div class="p-4 border-t border-slate-100 flex justify-end">
        <button onclick="document.getElementById('record-detail-modal')?.remove()" class="px-5 py-2 rounded-xl bg-sky-600 hover:bg-sky-700 text-white text-xs font-bold">Đóng</button>
      </div>
    </div>
  `;
  document.body.appendChild(modal);
}
