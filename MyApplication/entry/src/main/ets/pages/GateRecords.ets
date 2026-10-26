import { NetworkService, AccessRecord } from '../utils/NetworkService';

/**
 * 门卫的「进出记录」页签，从 GatePage 里拆出来。
 * 首页留给核销动作本身，记录翻查是另一件事。
 */
@Component
export struct GateRecords {
  /** MainPage 每次切页签就 +1，用来触发重新拉取 */
  @Prop @Watch('onTick') tick: number = 0;

  @State records: AccessRecord[] = [];

  async aboutToAppear() {
    await this.loadList();
  }

  onTick() {
    this.loadList();
  }

  async loadList() {
    const res = await NetworkService.getGateRecords();
    this.records = res.ok && res.data ? res.data : [];
  }

  fmt(t: string): string {
    if (!t) {
      return '-';
    }
    return t.replace('T', ' ').substring(0, 16);
  }

  statusText(status: string): string {
    if (status === 'INSIDE') return '校内';
    if (status === 'EXITED') return '已离校';
    if (status === 'OVERDUE') return '超时未离校';
    return status || '-';
  }

  statusColor(status: string): string {
    if (status === 'INSIDE') return '#007DFF';
    if (status === 'OVERDUE') return '#D32F2F';
    return '#8E8E93';
  }

  build() {
    Column() {
      Scroll() {
        Column({ space: 16 }) {
          if (this.records.length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D1D1D6'])
              Text('暂无进出记录').fontColor('#8E8E93')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.records, (item: AccessRecord) => {
              Column({ space: 6 }) {
                Row() {
                  Text('预约 #' + item.appointmentId)
                    .fontSize(15).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(this.statusText(item.status))
                    .fontSize(12).fontColor(this.statusColor(item.status))
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                Text('进校：' + this.fmt(item.enterTime) + '　离校：' + this.fmt(item.exitTime))
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('门岗：' + (item.gateName || '-') + '　操作员：' + (item.operatorName || '-'))
                  .fontSize(12).fontColor('#8E8E93').width('100%')
              }
              .width('100%').padding(14).backgroundColor(Color.White).borderRadius(14)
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
