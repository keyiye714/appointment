/**
 * 预约状态的显示文案与配色。
 * 原来 HostPage 和 VisitorAppointments 各写了一份，后端加了 EXPIRED（超时作废）、
 * NO_SHOW（未到访）两个状态后要改好几处，索性收到一起。
 */

export function statusText(status: string | undefined): string {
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

export function statusColor(status: string | undefined): string {
  if (status === 'APPROVED' || status === 'FINISHED') return '#00B578';
  if (status === 'INSIDE') return '#007DFF';
  if (status === 'OVERDUE') return '#D32F2F';
  if (status === 'REJECTED_HOST' || status === 'REJECTED_ADMIN') return '#D32F2F';
  if (status === 'EXPIRED' || status === 'NO_SHOW') return '#8E8E93';
  return '#FF9500';
}
