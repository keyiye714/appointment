/**
 * 预约状态的显示文案与配色。
 * 原来 HostPage 和 VisitorAppointments 各写了一份，后端加了 EXPIRED（超时作废）、
 * NO_SHOW（未到访）两个状态后要改好几处，索性收到一起。
 */

function todayStr(): string {
  const d = new Date();
  const m = (d.getMonth() + 1).toString().padStart(2, '0');
  const day = d.getDate().toString().padStart(2, '0');
  return `${d.getFullYear()}-${m}-${day}`;
}

export function statusText(status: string | undefined, visitDate?: string): string {
  // 日期已经过去、流程还没走完的，一律按过期显示。
  // 昨天那条还挂「已通过」，看着就像约到了过去，容易误会。
  if (visitDate && visitDate < todayStr()) {
    const open: string[] = ['PENDING_HOST', 'PENDING_ADMIN', 'APPROVED', 'NO_SHOW', 'EXPIRED'];
    if (status && open.indexOf(status) >= 0) {
      return '已过期';
    }
  }
  if (status === 'PENDING_HOST') return '待受访人确认';
  if (status === 'PENDING_ADMIN') return '待管理员审批';
  if (status === 'APPROVED') return '已通过';
  if (status === 'INSIDE') return '访客在校内';
  if (status === 'OVERDUE') return '超时未离校';
  if (status === 'FINISHED') return '已完成';
  if (status === 'REJECTED_HOST') return '受访人拒绝';
  if (status === 'REJECTED_ADMIN') return '管理员未通过';
  if (status === 'CANCELLED') return '已取消';
  if (status === 'EXPIRED') return '超时作废';
  if (status === 'NO_SHOW') return '未到访';
  return status || '未知';
}

export function statusColor(status: string | undefined, visitDate?: string): string {
  if (visitDate && visitDate < todayStr()) {
    const open: string[] = ['PENDING_HOST', 'PENDING_ADMIN', 'APPROVED', 'NO_SHOW', 'EXPIRED'];
    if (status && open.indexOf(status) >= 0) {
      return '#8E8E93';
    }
  }
  if (status === 'APPROVED' || status === 'FINISHED') return '#00B578';
  if (status === 'INSIDE') return '#007DFF';
  if (status === 'OVERDUE') return '#D32F2F';
  if (status === 'REJECTED_HOST' || status === 'REJECTED_ADMIN') return '#D32F2F';
  if (status === 'EXPIRED' || status === 'NO_SHOW') return '#8E8E93';
  return '#FF9500';
}
