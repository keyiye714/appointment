import { router } from '@kit.ArkUI';
import { NetworkService } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

/**
 * 出示动态通行码。单独一页，不跟预约列表挤在一起：
 * 列表每 10 秒自动重拉一次，码嵌在列表里一刷新页面就跳回顶部，
 * 访客看着就像「码显示一次就没了」。全屏展示，门卫扫码也方便。
 */
@Entry
@Component
struct CredentialPage {
  @State code: string = '';
  @State left: number = 0;
  @State qr: string = '';
  @State tip: string = '正在获取通行码...';
  /** 换码没成功、正在重试。别把这个 5 秒重试间隔当成刷新倒计时显示出去 */
  @State retrying: boolean = false;
  private apptId: number = 0;
  private timerId: number = -1;
  /** 正在换码：防止倒计时归零后每秒发一串并发请求 */
  private refreshing: boolean = false;

  aboutToAppear() {
    const params = router.getParams() as Record<string, number>;
    this.apptId = params ? (params['id'] || 0) : 0;
    this.load();
  }

  aboutToDisappear() {
    this.stopTimer();
  }

  async load() {
    const res = await NetworkService.getCredential(this.apptId);
    if (!res.ok || !res.data) {
      this.tip = res.message;
      return;
    }
    this.code = res.data.code;
    this.left = res.data.secondsLeft;
    this.tip = '';
    // 二维码里装的就是这 6 位码，码换了图也得跟着换，否则扫出来是过期的
    this.qr = await NetworkService.getCredentialQrcode(this.apptId);
    this.startTimer();
  }

  startTimer() {
    this.stopTimer();
    this.timerId = setInterval(() => {
      if (this.left > 0) {
        this.left--;
        return;
      }
      this.refresh();
    }, 1000);
  }

  /** 倒计时带分钟显示，不然走到 59 秒时看着像「60 秒一轮」 */
  private leftText(): string {
    const m = Math.floor(this.left / 60);
    const s = this.left % 60;
    return m > 0 ? m + ' 分 ' + s + ' 秒' : s + ' 秒';
  }

  /**
   * 换下一个时间片的码。换码失败绝不能把已有的码和二维码清掉——
   * 访客还没核销，页面一空就等于「进不去了」。
   */
  async refresh() {
    if (this.refreshing) {
      return;
    }
    this.refreshing = true;
    try {
      const res = await NetworkService.getCredential(this.apptId);
      if (res.ok && res.data) {
        this.code = res.data.code;
        this.left = res.data.secondsLeft;
        this.retrying = false;
        const qr = await NetworkService.getCredentialQrcode(this.apptId);
        if (qr) {
          this.qr = qr;
        }
      } else {
        // 网络抖动或刚好撞上后端忙：5 秒后再试，旧码继续展示
        this.left = 5;
        this.retrying = true;
        if (this.code === '') {
          this.tip = res.message;
        }
      }
    } finally {
      this.refreshing = false;
    }
  }

  stopTimer() {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  build() {
    Column() {
      PageHeader({ title: '通行码' })

      Column({ space: 18 }) {
        if (this.tip) {
          Text(this.tip).fontSize(15).fontColor('#8E8E93').margin({ top: 120 })
        } else {
          Text('动态通行码').fontSize(14).fontColor('#8E8E93')
          Text(this.code)
            .fontSize(64).fontWeight(FontWeight.Bold)
            .fontColor('#007DFF').letterSpacing(8)
          Text(this.retrying ? '连不上服务器，正在重试…'
            : (this.left > 0 ? this.leftText() + '后自动换码' : '正在换码…'))
            .fontSize(14).fontColor('#8E8E93')
          if (this.qr) {
            Image(this.qr).width(260).height(260).margin({ top: 10 })
          }
          Text('请门卫扫码核销，或直接报上面这 6 位数字')
            .fontSize(13).fontColor('#8E8E93')
          Text('每 5 分钟自动换一次，截图转发出去也会过期')
            .fontSize(12).fontColor('#C7C7CC')
        }
      }
      .width('100%').padding({ top: 40, bottom: 40 })
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
