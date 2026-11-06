import { AnnouncementBoard } from './AnnouncementBoard';

/**
 * 管理员首页 = 公告栏，和访客 / 受访人 / 门卫一致。
 * 原来的概览数字搬到了「我的 → 我的数据」，功能入口搬到了「工作台」页签。
 */
@Component
export struct AdminPage {
  /** MainPage 切页签时 +1，公告跟着重拉 */
  @Prop tick: number = 0;

  build() {
    Scroll() {
      Column({ space: 18 }) {
        Row({ space: 8 }) {
          Text('提示').fontSize(11).fontColor('#6B6B72')
            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
            .backgroundColor('#E8EAED').borderRadius(5)
          Text('审批、工单、名册等入口在底部「工作台」').fontSize(12).fontColor('#6B6B72')
        }
        .width('100%').padding(12).backgroundColor('#F4F5F7').borderRadius(12)

        AnnouncementBoard({ tick: this.tick, showEmpty: true })
      }
      .width('92%').padding({ top: 16, bottom: 40 })
    }
    .width('100%').height('100%').align(Alignment.Top)
  }
}
