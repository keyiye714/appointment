import { router } from '@kit.ArkUI';
import { NetworkService, ExceptionTicket } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';
import { SearchBar, inDateRange } from './SearchBar';

/**
 * 异常工单。管理员工作台点「异常工单」进来。
 * 工单有三个来源：受访人拒绝访客（自动生成）、门岗上报、超时未离校（定时任务生成）。
 */
@Entry
@Component
struct AdminTicketPage {
  @State tickets: ExceptionTicket[] = [];
  @State handlingId: number = 0;
  @State handleNote: string = '';
  /** 查询：关键字 + 上报日期区间 */
  @State keyword: string = '';
  @State dateFrom: string = '';
  @State dateTo: string = '';

  /** 实时刷新定时器，-1 表示没开 */
  private pollTimer: number = -1;

  async aboutToAppear() {
    await this.load();
    this.pollTimer = setInterval(() => { this.load(); }, 10000);
  }

  aboutToDisappear() {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  onPageShow() {
    this.load();
  }

  async load() {
    const res = await NetworkService.getExceptions();
    this.tickets = res.ok && res.data ? res.data : [];
  }

  /** 拉黑影响访客之后所有预约，先确认一次 */
  private confirmBlacklist(id: number) {
    this.getUIContext().showAlertDialog({
      title: '拉入黑名单？',
      message: '拉黑后该访客无法再提交预约，需要到黑名单页手动移除。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '确认拉黑',
        fontColor: '#D32F2F',
        action: () => { this.handle(id, 'BLACKLIST'); }
      }
    });
  }

  /** action: RESOLVE 只处理 / WARN 警告访客 / BLACKLIST 拉黑 */
  async handle(id: number, action: string) {
    const res = await NetworkService.handleException(id, this.handleNote, action);
    if (!res.ok) {
      this.getUIContext().showAlertDialog({ message: res.message });
      return;
    }
    this.handlingId = 0;
    this.handleNote = '';
    this.getUIContext().showAlertDialog({ message: res.message });
    await this.load();
  }

  typeText(type: string): string {
    if (type === 'HOST_REJECT') return '受访人拒绝';
    if (type === 'OVERDUE') return '超时未离校';
    if (type === 'GATE_DENIED') return '门岗上报';
    if (type === 'HOST_REPORT') return '受访人上报';
    return type || '其他';
  }

  fmt(t: string): string {
    if (!t) {
      return '-';
    }
    return t.replace('T', ' ').substring(0, 16);
  }

  /** 关键字模糊匹配：类型、描述、上报人、处理备注、处理人、日期 */
  filtered(): ExceptionTicket[] {
    const k = this.keyword.trim();
    return this.tickets.filter((t: ExceptionTicket) => {
      const hit = !k ||
        this.typeText(t.type).includes(k) ||
        (t.description || '').includes(k) ||
        (t.reporter || '').includes(k) ||
        (t.handleNote || '').includes(k) ||
        (t.handler || '').includes(k) ||
        (t.createdAt || '').includes(k);
      return hit && inDateRange((t.createdAt || '').substring(0, 10), this.dateFrom, this.dateTo);
    });
  }

  build() {
    Column() {
      PageHeader({ title: '异常工单' })

      Scroll() {
        Column({ space: 16 }) {
          SearchBar({
            keyword: this.keyword,
            dateFrom: this.dateFrom,
            dateTo: this.dateTo,
            placeholder: '搜索类型 / 描述 / 上报人 / 日期',
            matched: this.filtered().length,
            onKeyword: (v: string) => this.keyword = v,
            onDateFrom: (v: string) => this.dateFrom = v,
            onDateTo: (v: string) => this.dateTo = v
          })

          if (this.filtered().length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.checkmark_shield')).fontSize(50).fontColor(['#D1D1D6'])
              Text(this.keyword || this.dateFrom || this.dateTo
                ? '没有匹配的工单' : '暂无异常工单').fontColor('#8E8E93')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.filtered(), (t: ExceptionTicket) => {
              Column({ space: 10 }) {
                Row() {
                  Text(this.typeText(t.type))
                    .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(t.status === 'PENDING' ? '待处理' : '已处理')
                    .fontSize(12)
                    .fontColor(t.status === 'PENDING' ? '#D32F2F' : '#00B578')
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                Text(t.description || '无描述')
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('上报人：' + (t.reporter || '-') + '　' + this.fmt(t.createdAt))
                  .fontSize(12).fontColor('#8E8E93').width('100%')
                // 门卫上报时带了通行码就有预约 id，点一下直达那条预约
                if (t.appointmentId) {
                  Text('查看预约详情 ›')
                    .fontSize(13).fontColor('#007DFF').width('100%')
                    .onClick(() => {
                      const params: Record<string, number> = { 'id': t.appointmentId };
                      router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
                    })
                }
                if (t.handleNote) {
                  Text('处理备注：' + t.handleNote)
                    .fontSize(12).fontColor('#00B578').width('100%')
                }
                if (t.status !== 'PENDING' && (t.handler || t.handledAt)) {
                  Text('处理人：' + (t.handler || '-') + (t.handledAt ? '　' + this.fmt(t.handledAt) : ''))
                    .fontSize(12).fontColor('#8E8E93').width('100%')
                }

                if (t.status === 'PENDING') {
                  Divider().color('#F1F3F5')
                  if (this.handlingId === t.id) {
                    TextInput({ placeholder: '处理备注 / 拉黑或警告的理由', text: this.handleNote })
                      .onChange((v: string) => this.handleNote = v)
                      .backgroundColor('#F7F7F7')
                    if (t.appointmentId) {
                      Row({ space: 10 }) {
                        Button('拉入黑名单')
                          .fontSize(14).height(40).layoutWeight(1)
                          .backgroundColor('#D32F2F')
                          .onClick(() => this.confirmBlacklist(t.id || 0))
                        Button('发出警告')
                          .fontSize(14).height(40).layoutWeight(1)
                          .backgroundColor('#FF9500')
                          .onClick(() => this.handle(t.id || 0, 'WARN'))
                      }
                      .width('100%')
                    } else {
                      Text('这条工单没关联预约，定位不到访客，只能直接处理')
                        .fontSize(12).fontColor('#8E8E93').width('100%')
                    }
                    Row({ space: 12 }) {
                      Button('仅处理')
                        .fontSize(14).height(40).layoutWeight(1)
                        .onClick(() => this.handle(t.id || 0, 'RESOLVE'))
                      Button('取消').fontSize(14).height(40).layoutWeight(1)
                        .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                        .onClick(() => { this.handlingId = 0; this.handleNote = ''; })
                    }
                    .width('100%')
                  } else {
                    Button('处理')
                      .width('100%').height(40).fontSize(14)
                      .onClick(() => this.handlingId = t.id || 0)
                  }
                }
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
            })
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
