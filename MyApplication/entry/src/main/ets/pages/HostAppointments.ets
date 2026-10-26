import { NetworkService } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';

/**
 * 受访人的「访客记录」页签，从 HostPage 里拆出来。
 * 首页只留「待我确认」——那是要动手的；这里全是已经处理完的历史，只读。
 */
@Component
export struct HostAppointments {
  /** MainPage 每次切页签就 +1，用来触发重新拉取 */
  @Prop @Watch('onTick') tick: number = 0;

  @State allList: Appointment[] = [];

  async aboutToAppear() {
    await this.loadList();
  }

  onTick() {
    this.loadList();
  }

  async loadList() {
    const res = await NetworkService.getHostAll();
    this.allList = res.ok && res.data ? res.data : [];
  }

  statusText(status: string | undefined): string {
    if (status === 'PENDING_HOST') return '待我确认';
    if (status === 'PENDING_ADMIN') return '待管理员审批';
    if (status === 'APPROVED') return '已通过';
    if (status === 'INSIDE') return '访客在校内';
    if (status === 'FINISHED') return '已完成';
    if (status === 'REJECTED_HOST') return '我已拒绝';
    if (status === 'REJECTED_ADMIN') return '管理员未通过';
    if (status === 'CANCELLED') return '访客已取消';
    return status || '未知';
  }

  statusColor(status: string | undefined): string {
    if (status === 'APPROVED' || status === 'FINISHED') return '#00B578';
    if (status === 'INSIDE') return '#007DFF';
    if (status === 'REJECTED_HOST' || status === 'REJECTED_ADMIN') return '#D32F2F';
    return '#FF9500';
  }

  build() {
    Column() {
      Scroll() {
        Column({ space: 16 }) {
          if (this.allList.length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D1D1D6'])
              Text('暂无访客记录').fontColor('#8E8E93')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.allList, (item: Appointment) => {
              Column({ space: 10 }) {
                Row() {
                  Text(item.visitorName || '未知访客')
                    .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(this.statusText(item.status))
                    .fontSize(12)
                    .padding({ left: 10, right: 10, top: 3, bottom: 3 })
                    .borderRadius(12).backgroundColor('#F1F3F5')
                    .fontColor(this.statusColor(item.status))
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                Text('来访时间：' + (item.visitDate || '') + ' ' + (item.visitTimeStart || '')
                  + ' - ' + (item.visitTimeEnd || ''))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                Text('来访事由：' + (item.visitReason || '无'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                if (item.rejectReason) {
                  Text('拒绝理由：' + item.rejectReason)
                    .fontSize(13).fontColor('#D32F2F').width('100%')
                }
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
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
