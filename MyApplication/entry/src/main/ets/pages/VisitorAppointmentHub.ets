import { VisitorAppointments } from './VisitorAppointments';
import { VisitorNewAppointment } from './VisitorNewAppointment';

/**
 * 访客的「预约」页签：底下分「预约记录 / 发起预约」两块。
 * 原来这俩各占一个底部页签，五个页签太挤，合并成一个。
 */
@Component
export struct VisitorAppointmentHub {
  /** MainPage 切页签时 +1，两个子页各自跟着重拉 */
  @Prop tick: number = 0;
  /** 0 = 发起预约，1 = 预约记录 */
  @State sub: number = 0;

  @Builder
  Segment(label: string, idx: number) {
    Text(label)
      .fontSize(14)
      .fontWeight(this.sub === idx ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(this.sub === idx ? '#18181A' : '#8E8E93')
      .textAlign(TextAlign.Center)
      .layoutWeight(1).height(34).borderRadius(9)
      .backgroundColor(this.sub === idx ? Color.White : Color.Transparent)
      .shadow(this.sub === idx ? { radius: 6, color: '#12000000', offsetX: 0, offsetY: 2 } : undefined)
      .onClick(() => {
        this.sub = idx;
      })
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 4 }) {
        this.Segment('发起预约', 0)
        this.Segment('预约记录', 1)
      }
      .width('92%').padding(3).backgroundColor('#EDEFF2').borderRadius(12)
      .margin({ top: 2 })

      Column() {
        if (this.sub === 0) {
          VisitorNewAppointment({ tick: this.tick })
        } else {
          VisitorAppointments({ tick: this.tick })
        }
      }
      .width('100%').layoutWeight(1)
    }
    .width('100%').height('100%')
  }
}
