import { AnnouncementBoard } from './AnnouncementBoard';

/**
 * 受访人首页 = 公告栏，和访客首页一致。
 * 原来这里的「待我确认」「最近处理记录」「异常上报」都搬到「访客记录」页签了——
 * 首页只留让人先看到通知的地方，要办的事在对应页签里。
 */
@Component
export struct HostPage {
  /** MainPage 切页签时 +1，公告跟着重拉 */
  @Prop tick: number = 0;

  build() {
    Scroll() {
      Column({ space: 18 }) {
        Row({ space: 8 }) {
          Text('提示').fontSize(11).fontColor('#6B6B72')
            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
            .backgroundColor('#E8EAED').borderRadius(5)
          Text('有人来访：底部「访客记录」里确认或拒绝').fontSize(12).fontColor('#6B6B72')
        }
        .width('100%').padding(12).backgroundColor('#F4F5F7').borderRadius(12)

        AnnouncementBoard({ tick: this.tick, showEmpty: true })
      }
      .width('92%').padding({ top: 16, bottom: 40 })
    }
    .width('100%').height('100%').align(Alignment.Top)
  }
}
