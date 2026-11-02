import { router } from '@kit.ArkUI';
import { NetworkService } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';
import { statusText, statusColor } from '../utils/AppointmentStatus';

/**
 * 访客的「我的预约」页签，从 VisitorPage 里拆出来。
 * 拆的理由：预约列表和「发起新预约」不是一回事——原来提交完得往下滚
 * 才能看见自己刚提交的那条，动态通行码更是埋在列表最底下。
 */
@Component
export struct VisitorAppointments {
  /**
   * MainPage 每次切页签就 +1，靠它触发重新拉取。
   * 提交预约发生在「首页」那个组件里，这边收不到通知，只能切过来时刷。
   */
  @Prop @Watch('onTick') tick: number = 0;

  @State myList: Appointment[] = [];
  /** 一屏 20 条，多的点「加载更多」 */
  @State limit: number = 20;

  /** 正在展示动态码的预约 id，0 表示没在展示 */
  @State credentialFor: number = 0;
  @State credentialCode: string = '';
  @State credentialLeft: number = 0;
  /** 动态码的二维码，data: URI。码一变这张图也要跟着换 */
  @State credentialQr: string = '';
  private timerId: number = -1;

  async aboutToAppear() {
    await this.loadMyList();
  }

  aboutToDisappear() {
    this.stopTimer();
  }

  onTick() {
    this.loadMyList();
  }

  async loadMyList() {
    const res = await NetworkService.getMyAppointments();
    this.myList = res.ok && res.data ? res.data : [];
    // 轮询会反复走这里，limit 不能重置，否则「加载更多」10 秒后被折回去
  }

  openDetail(id: number) {
    const params: Record<string, number> = { 'id': id };
    router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
  }

  // ---------- 动态通行码 ----------

  async showCredential(id: number) {
    const res = await NetworkService.getCredential(id);
    if (!res.ok || !res.data) {
      this.getUIContext().showAlertDialog({ message: res.message });
      return;
    }
    this.credentialFor = id;
    this.credentialCode = res.data.code;
    this.credentialLeft = res.data.secondsLeft;
    this.credentialQr = await NetworkService.getCredentialQrcode(id);
    this.startTimer();
  }

  startTimer() {
    this.stopTimer();
    this.timerId = setInterval(() => {
      if (this.credentialFor === 0) {
        return;
      }
      this.credentialLeft--;
      if (this.credentialLeft <= 0) {
        this.refreshCredential();
      }
    }, 1000);
  }

  async refreshCredential() {
    const res = await NetworkService.getCredential(this.credentialFor);
    if (res.ok && res.data) {
      this.credentialCode = res.data.code;
      this.credentialLeft = res.data.secondsLeft;
      // 二维码里装的就是这 6 位码，得跟着一起换，不然扫出来是过期的
      this.credentialQr = await NetworkService.getCredentialQrcode(this.credentialFor);
    }
  }

  stopTimer() {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  closeCredential() {
    this.stopTimer();
    this.credentialFor = 0;
    this.credentialQr = '';
  }

  build() {
    Column() {
      Scroll() {
        Column({ space: 16 }) {
          if (this.myList.length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D1D1D6'])
              Text('暂无预约记录').fontColor('#8E8E93')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.myList.slice(0, this.limit), (item: Appointment) => {
              Column({ space: 10 }) {
                Row() {
                  Text(item.hostName || '未知受访人')
                    .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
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

                // 已通过 / 已进校才能出示通行码
                if (item.status === 'APPROVED' || item.status === 'INSIDE') {
                  Divider().color('#F1F3F5')
                  if (this.credentialFor === item.id) {
                    Column({ space: 6 }) {
                      Text('动态通行码').fontSize(13).fontColor('#8E8E93')
                      Text(this.credentialCode)
                        .fontSize(40).fontWeight(FontWeight.Bold)
                        .fontColor('#007DFF').letterSpacing(6)
                      Text(this.credentialLeft + ' 秒后自动刷新')
                        .fontSize(12).fontColor('#8E8E93')
                      // 门卫扫这个就不用输数字了。码一变图也跟着变，截图转发出去照样会过期
                      if (this.credentialQr) {
                        Image(this.credentialQr)
                          .width(180).height(180)
                          .margin({ top: 6 })
                      }
                      Text('请门卫扫码核销，或直接报上面这 6 位数字')
                        .fontSize(12).fontColor('#8E8E93')
                      Button('收起')
                        .fontSize(12).height(32).backgroundColor('#F1F3F5').fontColor('#5E5E66')
                        .onClick(() => this.closeCredential())
                    }
                    .width('100%').padding(14).backgroundColor('#F0F6FF').borderRadius(12)
                  } else {
                    Button('出示通行码')
                      .width('100%').height(40).fontSize(14)
                      .backgroundColor('#007DFF')
                      .onClick(() => this.showCredential(item.id || 0))
                  }
                }
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
            })

            if (this.myList.length > this.limit) {
              Button('加载更多（还有 ' + (this.myList.length - this.limit) + ' 条）')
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
