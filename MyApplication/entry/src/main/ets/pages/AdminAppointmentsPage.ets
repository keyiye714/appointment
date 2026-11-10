import { router } from '@kit.ArkUI';
import { NetworkService } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';
import { PageHeader } from './PageHeader';
import { statusText, statusColor } from '../utils/AppointmentStatus';
import { SearchBar, inDateRange } from './SearchBar';

/**
 * 全部预约 + 通行凭证发放。管理员工作台点「全部预约」进来。
 * 规格把「通行凭证发放」算作管理员职责：访客手机没电、扫码扫不出来的时候，
 * 得由管理员在后台把动态码调出来念给门卫。所以这里也能出示通行码。
 */
@Entry
@Component
struct AdminAppointmentsPage {
  @State list: Appointment[] = [];
  @State loading: boolean = true;
  /** 空串 = 全部状态 */
  @State statusFilter: string = '';
  /** 一屏先渲染 20 条，多了点「加载更多」，避免一次铺几百个卡片 */
  @State limit: number = 20;
  /** 查询：关键字 + 来访日期区间 */
  @State keyword: string = '';
  @State dateFrom: string = '';
  @State dateTo: string = '';

  /** 正在展示动态码的预约 id，0 表示没在展示 */
  @State credentialFor: number = 0;
  @State credentialCode: string = '';
  @State credentialLeft: number = 0;
  @State credentialQr: string = '';
  private timerId: number = -1;
  /** 实时刷新定时器，-1 表示没开 */
  private pollTimer: number = -1;

  private filters: string[] = ['', 'PENDING_HOST', 'PENDING_ADMIN', 'APPROVED', 'INSIDE', 'FINISHED',
    'REJECTED_HOST', 'REJECTED_ADMIN', 'CANCELLED', 'EXPIRED', 'NO_SHOW'];

  async aboutToAppear() {
    // 从「数据统计」点状态条形图进来时会带 status，直接定位到该筛选
    const params = router.getParams() as Record<string, string>;
    if (params && params['status']) {
      this.statusFilter = params['status'];
    }
    await this.load();
    this.pollTimer = setInterval(() => { this.load(); }, 10000);
  }

  onPageShow() {
    this.load();
  }

  openDetail(id: number) {
    const params: Record<string, number> = { 'id': id };
    router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
  }

  openCreate() {
    const params: Record<string, boolean> = { 'create': true };
    router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
  }

  aboutToDisappear() {
    this.stopTimer();
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  async load() {
    const res = await NetworkService.getAllAppointments(this.statusFilter);
    this.list = res.ok && res.data ? res.data : [];
    // 轮询会反复走这里，limit 不能重置，否则用户点了「加载更多」10 秒后被折回去
    this.loading = false;
  }

  /** 关键字模糊匹配 + 来访日期区间 */
  filtered(): Appointment[] {
    const k = this.keyword.trim();
    return this.list.filter((a: Appointment) => {
      const hit = !k ||
        (a.visitorName || '').includes(k) ||
        (a.hostName || '').includes(k) ||
        (a.visitReason || '').includes(k) ||
        (a.visitDate || '').includes(k) ||
        (a.areaName || '').includes(k) ||
        (a.visitorPhone || '').includes(k) ||
        statusText(a.status, a.visitDate).includes(k);
      return hit && inDateRange(a.visitDate || '', this.dateFrom, this.dateTo);
    });
  }

  visible(): Appointment[] {
    return this.filtered().slice(0, this.limit);
  }

  async switchFilter(status: string) {
    this.statusFilter = status;
    this.closeCredential();
    await this.load();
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
      this.credentialQr = await NetworkService.getCredentialQrcode(this.credentialFor);
    }
  }

  /** 倒计时带分钟显示，不然走到 59 秒时看着像「60 秒一轮」 */
  private credentialLeftText(): string {
    const m = Math.floor(this.credentialLeft / 60);
    const s = this.credentialLeft % 60;
    return m > 0 ? m + ' 分 ' + s + ' 秒' : s + ' 秒';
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

  /** 「已通过」和「在校内」才发得出码，其它状态后端也不给 */
  canIssue(status: string | undefined): boolean {
    return status === 'APPROVED' || status === 'INSIDE';
  }

  build() {
    Column() {
      PageHeader({ title: '全部预约' })

      Scroll() {
        Column({ space: 16 }) {
          // ---------- 状态筛选 ----------
          // 【演示隐藏】胶囊导航暂不展示，恢复时取消注释即可
          // Scroll() {
          //   Row({ space: 8 }) {
          //     ForEach(this.filters, (f: string) => {
          //       Text(f ? statusText(f) : '全部')
          //         .fontSize(13)
          //         .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          //         .borderRadius(16)
          //         .backgroundColor(this.statusFilter === f ? '#007DFF' : Color.White)
          //         .fontColor(this.statusFilter === f ? Color.White : '#5E5E66')
          //         .onClick(() => this.switchFilter(f))
          //     }, (f: string) => f ? f : 'all')
          //   }
          // }
          // .scrollable(ScrollDirection.Horizontal)
          // .width('100%')

          Text('共 ' + this.list.length + ' 条。点「出示通行码」可以把动态码调出来念给门卫——'
            + '访客手机没电时用得上。')
            .fontSize(12).fontColor('#8E8E93').width('100%')

          SearchBar({
            keyword: this.keyword,
            dateFrom: this.dateFrom,
            dateTo: this.dateTo,
            placeholder: '搜索访客 / 受访人 / 事由 / 日期',
            matched: this.filtered().length,
            onKeyword: (v: string) => this.keyword = v,
            onDateFrom: (v: string) => this.dateFrom = v,
            onDateTo: (v: string) => this.dateTo = v
          })

          Button('+ 新增预约')
            .width('100%').height(46).fontSize(15)
            .backgroundColor('#E8F1FF').fontColor('#007DFF').borderRadius(23)
            .onClick(() => this.openCreate())

          if (this.loading) {
            Text('加载中...').fontSize(14).fontColor('#8E8E93').padding(30)
          } else if (this.filtered().length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D1D1D6'])
              Text('没有匹配的预约单').fontColor('#8E8E93')
              Text('换个关键字或时间区间试试').fontSize(12).fontColor('#C7C7CC')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.visible(), (item: Appointment) => {
              Column({ space: 10 }) {
                Row() {
                  Text(item.visitorName || '未知访客')
                    .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(statusText(item.status, item.visitDate))
                    .fontSize(12)
                    .padding({ left: 10, right: 10, top: 3, bottom: 3 })
                    .borderRadius(12).backgroundColor('#F1F3F5')
                    .fontColor(statusColor(item.status, item.visitDate))
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                Text('受访人：' + (item.hostName || '-') + '（' + (item.dormBuilding || '')
                  + ' ' + (item.dormRoom || '') + '）')
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('来访时间：' + (item.visitDate || '') + ' ' + (item.visitTimeStart || '')
                  + ' - ' + (item.visitTimeEnd || ''))
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('访问区域：' + (item.areaName || '-'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('来访事由：' + (item.visitReason || '无'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('访客手机号：' + (item.visitorPhone || '-'))
                  .fontSize(12).fontColor('#8E8E93').width('100%')

                if (item.rejectReason) {
                  Text('拒绝理由：' + item.rejectReason)
                    .fontSize(13).fontColor('#D32F2F').width('100%')
                }

                Text('查看详情 / 编辑 ›')
                  .fontSize(13).fontColor('#007DFF').width('100%').textAlign(TextAlign.End)
                  .onClick(() => this.openDetail(item.id || 0))

                if (this.canIssue(item.status)) {
                  Divider().color('#F1F3F5')
                  if (this.credentialFor === item.id) {
                    Column({ space: 6 }) {
                      Text('动态通行码').fontSize(13).fontColor('#8E8E93')
                      Text(this.credentialCode)
                        .fontSize(40).fontWeight(FontWeight.Bold)
                        .fontColor('#007DFF').letterSpacing(6)
                      Text(this.credentialLeftText() + '后自动换码')
                        .fontSize(12).fontColor('#8E8E93')
                      if (this.credentialQr) {
                        Image(this.credentialQr).width(180).height(180).margin({ top: 6 })
                      }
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
            }, (item: Appointment) => (item.id || 0).toString() + (item.status || ''))

            if (this.filtered().length > this.limit) {
              Button('加载更多（还有 ' + (this.filtered().length - this.limit) + ' 条）')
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
