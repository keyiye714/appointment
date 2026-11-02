import { router } from '@kit.ArkUI';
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
  /** 一屏 20 条，多的点「加载更多」 */
  @State limit: number = 20;

  async aboutToAppear() {
    await this.loadList();
  }

  onTick() {
    this.loadList();
  }

  async loadList() {
    const res = await NetworkService.getGateRecords();
    this.records = res.ok && res.data ? res.data : [];
    // 轮询会反复走这里，limit 不能重置，否则「加载更多」10 秒后被折回去
  }

  fmt(t: string): string {
    if (!t) {
      return '-';
    }
    return t.replace('T', ' ').substring(0, 16);
  }

  openDetail(appointmentId: number) {
    if (!appointmentId) {
      return;
    }
    const params: Record<string, number> = { 'id': appointmentId };
    router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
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
            ForEach(this.records.slice(0, this.limit), (item: AccessRecord) => {
              Column({ space: 6 }) {
                Row() {
                  Text(item.visitorName || ('预约 #' + item.appointmentId))
                    .fontSize(15).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(this.statusText(item.status))
                    .fontSize(12).fontColor(this.statusColor(item.status))
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                Text('受访人：' + (item.hostName || '-') + '　区域：' + (item.areaName || '-'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('预约时段：' + (item.visitDate || '-') + ' ' + (item.visitTimeStart || '-')
                  + ' - ' + (item.visitTimeEnd || '-'))
                  .fontSize(12).fontColor('#8E8E93').width('100%')
                Text('进校：' + this.fmt(item.enterTime) + '　离校：' + this.fmt(item.exitTime))
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('门岗：' + (item.gateName || '-') + '　操作员：' + (item.operatorName || '-'))
                  .fontSize(12).fontColor('#8E8E93').width('100%')

                Text('查看预约详情 ›')
                  .fontSize(13).fontColor('#007DFF').width('100%').textAlign(TextAlign.End)
                  .onClick(() => this.openDetail(item.appointmentId))
              }
              .width('100%').padding(14).backgroundColor(Color.White).borderRadius(14)
              .alignItems(HorizontalAlign.Start)
            }, (item: AccessRecord) => item.id.toString() + item.status + (item.exitTime || ''))

            if (this.records.length > this.limit) {
              Button('加载更多（还有 ' + (this.records.length - this.limit) + ' 条）')
                .width('100%').height(44).fontSize(14)
                .backgroundColor(Color.White).fontColor('#007DFF')
                .onClick(() => this.limit += 20)
            }
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
