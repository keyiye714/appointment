import { NetworkService, ExceptionTicket } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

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

  async handle(id: number) {
    const res = await NetworkService.handleException(id, this.handleNote || '已处理');
    this.handlingId = 0;
    this.handleNote = '';
    this.getUIContext().showAlertDialog({ message: res.ok ? '已处理' : res.message });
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

  build() {
    Column() {
      PageHeader({ title: '异常工单' })

      Scroll() {
        Column({ space: 16 }) {
          if (this.tickets.length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.checkmark_shield')).fontSize(50).fontColor(['#D1D1D6'])
              Text('暂无异常工单').fontColor('#8E8E93')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.tickets, (t: ExceptionTicket) => {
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
                    TextInput({ placeholder: '处理备注', text: this.handleNote })
                      .onChange((v: string) => this.handleNote = v)
                      .backgroundColor('#F7F7F7')
                    Row({ space: 12 }) {
                      Button('提交').fontSize(14).height(40).layoutWeight(1)
                        .onClick(() => this.handle(t.id || 0))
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
