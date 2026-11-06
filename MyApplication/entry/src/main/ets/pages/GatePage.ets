import { AnnouncementBoard } from './AnnouncementBoard';

/**
 * 门卫首页 = 公告栏，和访客 / 受访人一致。
 * 核销动作本身搬到「进出记录」页签了——那里本来就放着谁进谁出的记录，
 * 核销完紧接着就能在下面看到这条记录，比来回切页签顺。
 */
@Component
export struct GatePage {
  /** MainPage 切页签时 +1，公告跟着重拉 */
  @Prop tick: number = 0;

  build() {
    Scroll() {
      Column({ space: 18 }) {
        Row({ space: 8 }) {
          Text('提示').fontSize(11).fontColor('#6B6B72')
            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
            .backgroundColor('#E8EAED').borderRadius(5)
          Text('核销通行码请到底部「进出记录」').fontSize(12).fontColor('#6B6B72')
        }
        .width('100%').padding(12).backgroundColor('#F4F5F7').borderRadius(12)

        AnnouncementBoard({ tick: this.tick, showEmpty: true })
      }
      .width('92%').padding({ top: 16, bottom: 40 })
    }
    .width('100%').height('100%').align(Alignment.Top)
  }
}
