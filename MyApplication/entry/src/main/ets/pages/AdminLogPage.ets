import { NetworkService, VisitLogItem } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';
import { SearchBar, inDateRange } from './SearchBar';

/**
 * 操作日志。管理员工作台点「操作日志」进来。
 * 规格第 6 节要求管理员的操作全部留痕：审批、工单处置、名册增删、
 * 区域增删改、账号封禁、黑名单增删、手动触发定时任务都记在这里。
 * 注意跟门卫的「进出记录」不是一回事——那个记访客进出，这个记谁在系统里干了什么。
 */
@Entry
@Component
struct AdminLogPage {
  @State logs: VisitLogItem[] = [];
  @State loading: boolean = true;
  @State operationFilter: string = '';
  /** 查询：关键字 + 操作日期区间 */
  @State keyword: string = '';
  @State dateFrom: string = '';
  @State dateTo: string = '';

  /** 关键字模糊匹配：操作类型、详情、操作人、时间 */
  filtered(): VisitLogItem[] {
    const k = this.keyword.trim();
    return this.logs.filter((log: VisitLogItem) => {
      const hit = !k ||
        this.opText(log.operation).includes(k) ||
        (log.detail || '').includes(k) ||
        (log.operator || '').includes(k) ||
        (log.logTime || '').includes(k);
      return hit && inDateRange((log.logTime || '').substring(0, 10), this.dateFrom, this.dateTo);
    });
  }

  /** 常见操作类型，点一下就是筛选 */
  private operations: string[] = [
    'APPROVE', 'REJECT', 'TICKET_HANDLE', 'ROSTER_ADD', 'ROSTER_REMOVE',
    'AREA_ADD', 'AREA_UPDATE', 'AREA_DELETE', 'BLACKLIST_ADD', 'BLACKLIST_REMOVE',
    'USER_CREATE', 'USER_DISABLE', 'USER_ENABLE', 'HOST_REPORT',
    'AUTO_EXPIRE', 'NO_SHOW', 'SCHEDULE'
  ];

  async aboutToAppear() {
    await this.load();
  }

  async load() {
    const res = await NetworkService.getLogs(this.operationFilter);
    this.logs = res.ok && res.data ? res.data : [];
    this.loading = false;
  }

  async switchFilter(op: string) {
    this.operationFilter = op;
    await this.load();
  }

  opText(op: string): string {
    if (op === 'APPROVE') return '审批通过';
    if (op === 'REJECT') return '审批拒绝';
    if (op === 'TICKET_HANDLE') return '工单处置';
    if (op === 'ROSTER_ADD') return '名册新增';
    if (op === 'ROSTER_REMOVE') return '名册移除';
    if (op === 'AREA_ADD') return '新增区域';
    if (op === 'AREA_UPDATE') return '修改区域';
    if (op === 'AREA_DELETE') return '删除区域';
    if (op === 'BLACKLIST_ADD') return '拉黑';
    if (op === 'BLACKLIST_REMOVE') return '移出黑名单';
    if (op === 'USER_CREATE') return '新建账号';
    if (op === 'USER_DISABLE') return '封禁账号';
    if (op === 'USER_ENABLE') return '解封账号';
    if (op === 'HOST_REPORT') return '受访人上报';
    if (op === 'AUTO_EXPIRE') return '超时作废';
    if (op === 'NO_SHOW') return '未到访';
    if (op === 'SCHEDULE') return '定时任务';
    return op || '未知操作';
  }

  opColor(op: string): string {
    if (op === 'REJECT' || op === 'AREA_DELETE' || op === 'ROSTER_REMOVE'
      || op === 'BLACKLIST_ADD' || op === 'USER_DISABLE' || op === 'AUTO_EXPIRE'
      || op === 'NO_SHOW') {
      return '#D32F2F';
    }
    if (op === 'APPROVE' || op === 'USER_ENABLE' || op === 'BLACKLIST_REMOVE') return '#00B578';
    return '#007DFF';
  }

  /** 后端给的是 2026-10-26T14:03:11，界面上把 T 换成空格就够了 */
  timeText(t: string): string {
    return t ? t.replace('T', ' ').substring(0, 19) : '';
  }

  build() {
    Column() {
      PageHeader({ title: '操作日志' })

      Scroll() {
        Column({ space: 16 }) {
          // ---------- 操作类型筛选 ----------
          Scroll() {
            Row({ space: 8 }) {
              Text('全部')
                .fontSize(13)
                .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                .borderRadius(16)
                .backgroundColor(this.operationFilter === '' ? '#007DFF' : Color.White)
                .fontColor(this.operationFilter === '' ? Color.White : '#5E5E66')
                .onClick(() => this.switchFilter(''))

              ForEach(this.operations, (op: string) => {
                Text(this.opText(op))
                  .fontSize(13)
                  .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                  .borderRadius(16)
                  .backgroundColor(this.operationFilter === op ? '#007DFF' : Color.White)
                  .fontColor(this.operationFilter === op ? Color.White : '#5E5E66')
                  .onClick(() => this.switchFilter(op))
              }, (op: string) => op)
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .width('100%')

          Text('共 ' + this.logs.length + ' 条记录。操作人显示 SYSTEM 的是定时任务自动触发的，'
            + '不是人为操作。')
            .fontSize(12).fontColor('#8E8E93').width('100%')

          SearchBar({
            keyword: this.keyword,
            dateFrom: this.dateFrom,
            dateTo: this.dateTo,
            placeholder: '搜索操作 / 详情 / 操作人 / 日期',
            matched: this.filtered().length,
            onKeyword: (v: string) => this.keyword = v,
            onDateFrom: (v: string) => this.dateFrom = v,
            onDateTo: (v: string) => this.dateTo = v
          })

          if (this.loading) {
            Text('加载中...').fontSize(14).fontColor('#8E8E93').padding(30)
          } else if (this.filtered().length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.clock')).fontSize(50).fontColor(['#D1D1D6'])
              Text(this.keyword || this.dateFrom || this.dateTo
                ? '没有匹配的日志' : '还没有日志记录').fontColor('#8E8E93')
              Text('管理员做过的操作会自动记在这里').fontSize(12).fontColor('#C7C7CC')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.filtered(), (log: VisitLogItem) => {
              Column({ space: 6 }) {
                Row({ space: 10 }) {
                  Text(this.opText(log.operation))
                    .fontSize(12).fontColor(this.opColor(log.operation))
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                    .borderRadius(10).backgroundColor('#F1F3F5')
                  Text(this.timeText(log.logTime))
                    .fontSize(12).fontColor('#8E8E93').layoutWeight(1)
                    .textAlign(TextAlign.End)
                }
                .width('100%')

                Text(log.detail ? log.detail : '（无详情）')
                  .fontSize(14).fontColor('#18181A').width('100%')

                Text('操作人：' + (log.operator ? log.operator : '-')
                  + (log.appointmentId ? '　关联预约 #' + log.appointmentId : ''))
                  .fontSize(12).fontColor('#8E8E93').width('100%')
              }
              .width('100%').padding(14).backgroundColor(Color.White).borderRadius(14)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 4, color: '#08000000', offsetX: 0, offsetY: 2 })
            }, (log: VisitLogItem) => log.id.toString())
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
