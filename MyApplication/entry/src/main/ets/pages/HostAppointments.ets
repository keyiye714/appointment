import { router } from '@kit.ArkUI';
import { NetworkService } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';
import { statusText, statusColor } from '../utils/AppointmentStatus';

/**
 * 受访人的「访客记录」页签，从 HostPage 里拆出来。
 * 首页只留「待我确认」——那是要动手的；这里全是已经处理完的历史，只读。
 */
@Component
export struct HostAppointments {
  /** MainPage 每次切页签就 +1，用来触发重新拉取 */
  @Prop @Watch('onTick') tick: number = 0;

  @State allList: Appointment[] = [];
  /** 一屏 20 条，多的点「加载更多」 */
  @State limit: number = 20;

  async aboutToAppear() {
    await this.loadList();
  }

  onTick() {
    this.loadList();
  }

  async loadList() {
    const res = await NetworkService.getHostAll();
    this.allList = res.ok && res.data ? res.data : [];
    // 轮询会反复走这里，limit 不能重置，否则「加载更多」10 秒后被折回去
  }

  openDetail(id: number) {
    const params: Record<string, number> = { 'id': id };
    router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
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
            ForEach(this.allList.slice(0, this.limit), (item: Appointment) => {
              Column({ space: 10 }) {
                Row() {
                  Text(item.visitorName || '未知访客')
                    .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(statusText(item.status))
                    .fontSize(12)
                    .padding({ left: 10, right: 10, top: 3, bottom: 3 })
                    .borderRadius(12).backgroundColor('#F1F3F5')
                    .fontColor(statusColor(item.status))
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                Text('来访时间：' + (item.visitDate || '') + ' ' + (item.visitTimeStart || '')
                  + ' - ' + (item.visitTimeEnd || ''))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                Text('访问区域：' + (item.areaName || '-'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                Text('来访事由：' + (item.visitReason || '无'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                if (item.rejectReason) {
                  Text('拒绝理由：' + item.rejectReason)
                    .fontSize(13).fontColor('#D32F2F').width('100%')
                }

                Text('查看详情 ›')
                  .fontSize(13).fontColor('#007DFF').width('100%').textAlign(TextAlign.End)
                  .onClick(() => this.openDetail(item.id || 0))
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
            })

            if (this.allList.length > this.limit) {
              Button('加载更多（还有 ' + (this.allList.length - this.limit) + ' 条）')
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
