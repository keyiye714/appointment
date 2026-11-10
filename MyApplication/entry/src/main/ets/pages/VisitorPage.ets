import { AnnouncementBoard } from './AnnouncementBoard';
import { VisitorAlertBanner } from './VisitorAlertBanner';

/**
 * 访客首页 = 公告栏。管理员发布的校园通知都在这儿（闭校、暂停来访之类）。
 * 发起预约挪到底部导航单独一个页签，个人信息统计挪到「我的 → 我的数据」。
 */
@Component
export struct VisitorPage {
  /** MainPage 切页签时 +1，公告跟着重拉 */
  @Prop tick: number = 0;

  build() {
    Scroll() {
      Column({ space: 18 }) {
        // 拉黑 / 警告的醒目提醒，压在最顶上保证第一眼看到
        VisitorAlertBanner({ tick: this.tick })

        Row({ space: 8 }) {
          Text('提示').fontSize(11).fontColor('#6B6B72')
            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
            .backgroundColor('#E8EAED').borderRadius(5)
          Text('发起预约：底部「预约」→「发起预约」').fontSize(12).fontColor('#6B6B72')
        }
        .width('100%').padding(12).backgroundColor('#F4F5F7').borderRadius(12)

        AnnouncementBoard({ tick: this.tick, showEmpty: true })
      }
      .width('92%').padding({ top: 16, bottom: 40 })
    }
    .width('100%').height('100%').align(Alignment.Top)
  }
}
