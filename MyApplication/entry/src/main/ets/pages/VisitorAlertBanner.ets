import { NetworkService, AppNotification } from '../utils/NetworkService';

/**
 * 访客端顶部的醒目异常提醒，两种：
 * - 被拉黑：红底白字横幅常驻，写明原因；「发起新预约」页提交会被后端拦下
 * - 收到警告（管理员处理工单发出）：橙色横幅，展示最新一条未读警告
 * 状态变化靠 MainPage 的 tick 重新拉，10 秒轮询兜底。
 */
@Component
export struct VisitorAlertBanner {
  @Prop @Watch('onTick') tick: number = 0;
  /** 告诉父组件拉黑状态，「发起新预约」用它禁用提交 */
  onStatus: (blocked: boolean, reason: string) => void = () => {};

  @State blocked: boolean = false;
  @State reason: string = '';
  @State warning: AppNotification | undefined = undefined;

  private pollTimer: number = -1;

  aboutToAppear(): void {
    this.load();
    this.pollTimer = setInterval((): void => {
      this.load();
    }, 10000);
  }

  aboutToDisappear(): void {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  onTick(): void {
    this.load();
  }

  async load(): Promise<void> {
    const st = await NetworkService.getMyBlacklistStatus();
    if (st.ok && st.data) {
      this.blocked = st.data.blocked;
      this.reason = st.data.reason;
    } else {
      this.blocked = false;
      this.reason = '';
    }
    this.onStatus(this.blocked, this.reason);

    // 没被拉黑才看警告；拉黑本身已是最高级提醒，别让两条叠一起抢眼球
    if (!this.blocked) {
      const ns = await NetworkService.getNotifications();
      const list: AppNotification[] = ns.ok && ns.data ? ns.data : [];
      this.warning = list.find((n: AppNotification) =>
        n.type === 'EXCEPTION' && !n.read
        && (n.title || '').includes('警告'));
    } else {
      this.warning = undefined;
    }
  }

  build() {
    Column({ space: 12 }) {
      if (this.blocked) {
        Row({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.exclamationmark_triangle_fill'))
            .fontSize(26).fontColor(['#FFFFFF'])
          Column({ space: 3 }) {
            Text('账号异常，无法预约')
              .fontSize(15).fontWeight(FontWeight.Bold).fontColor(Color.White)
            Text('因「' + (this.reason || '存在异常记录') + '」已被列入黑名单'
              + '，不能提交预约，请联系管理员处理')
              .fontSize(12).fontColor(Color.White).opacity(0.92)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%').padding(14)
        .backgroundColor('#D32F2F').borderRadius(14)
        .alignItems(VerticalAlign.Top)
        .shadow({ radius: 8, color: '#40D32F2F', offsetX: 0, offsetY: 3 })
      } else if (this.warning) {
        Row({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.exclamationmark_triangle_fill'))
            .fontSize(24).fontColor(['#E65100'])
          Column({ space: 3 }) {
            Text('您收到一条管理员警告')
              .fontSize(15).fontWeight(FontWeight.Bold).fontColor('#E65100')
            Text(this.warning.content || '')
              .fontSize(12).fontColor('#A05A1B')
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%').padding(14)
        .backgroundColor('#FFF3E0').borderRadius(14)
        .border({ width: 1, color: { top: '#FFB74D', right: '#FFB74D', bottom: '#FFB74D', left: '#FFB74D' } })
        .alignItems(VerticalAlign.Top)
      }
    }
    .width('100%')
  }
}
