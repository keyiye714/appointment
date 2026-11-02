import { router } from '@kit.ArkUI';
import { NetworkService, AppNotification } from '../utils/NetworkService';
import { VisitorPage } from './VisitorPage';
import { VisitorAppointments } from './VisitorAppointments';
import { HostPage } from './HostPage';
import { HostAppointments } from './HostAppointments';
import { AdminPage } from './AdminPage';
import { GatePage } from './GatePage';
import { GateRecords } from './GateRecords';
import { Appointment } from '../models/Appointment';
import { MetricCell } from './MetricCell';

/**
 * 登录后的主壳。四种角色共用同一个底部导航栏，只有首页的内容按角色不同——
 * 学生看「谁要来找我」，访客看「我要去找谁」，门卫看核销，管理员看审批。
 * 第二个页签是各角色的「记录」：访客是我的预约，受访人是访客记录，
 * 门卫是进出记录；管理员没有这类内容，所以少一个页签。
 * 顶栏也在这里统一给，各角色页只管内容。
 */
@Entry
@Component
struct MainPage {
  @State currentIndex: number = 0;
  @State role: string = AppStorage.get<string>('userRole') || 'VISITOR';
  @State realName: string = AppStorage.get<string>('realName') || '';
  @State account: string = AppStorage.get<string>('currentVisitorName') || '';
  @State building: string = AppStorage.get<string>('dormBuilding') || '';
  @State room: string = AppStorage.get<string>('dormRoom') || '';
  @State notices: AppNotification[] = [];
  /** 「我的」页里的修改密码表单 */
  @State changingPwd: boolean = false;
  @State oldPwd: string = '';
  @State newPwd: string = '';
  /** 「我的」页的数据概览，按角色拉不同接口 */
  @State statA: number = 0;
  @State statB: number = 0;
  @State statC: number = 0;
  /**
   * 每次切页签 +1，传给记录页触发重新拉取。
   * 记录页的数据会被首页那个组件改动（提交预约、确认访客、核销），
   * 但两边互不认识，只能靠切页签这个时机刷一下。
   */
  @State refreshTick: number = 0;

  /** 实时刷新定时器，-1 表示没开 */
  private pollTimer: number = -1;

  aboutToAppear(): void {
    this.loadNotices();
    this.startPolling();
  }

  aboutToDisappear(): void {
    this.stopPolling();
  }

  /**
   * 各角色的「实时提醒」都靠这里：后端没有推送通道，客户端每 10 秒拉一次消息，
   * 同时把 refreshTick 往前推，让首页和记录页的列表跟着重拉——
   * 受访人能看到新投递的预约，访客能看到审批结果，门卫能看到新的进出记录。
   * ponytail: 10 秒轮询，要真正的服务器推送就换 WebSocket。
   */
  private startPolling() {
    this.stopPolling();
    this.pollTimer = setInterval(() => {
      this.loadNotices();
      this.refreshTick++;
    }, 10000);
  }

  private stopPolling() {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  /**
   * 从子页面（审批 / 工单 / 名册…）返回时会走这里。
   * 管理员刚处理完工单，工作台的数字得跟着变，不然还显示旧值。
   * @Component 上的 onPageShow 不生效，只有 @Entry 页面才有，所以在这儿统一广播。
   */
  onPageShow(): void {
    this.refreshTick++;
    this.startPolling();
  }

  /** 跳到子页面时停掉，别在后台白耗请求；返回时 onPageShow 再开 */
  onPageHide(): void {
    this.stopPolling();
  }

  async loadNotices() {
    const res = await NetworkService.getNotifications();
    if (res.ok && res.data) {
      this.notices = res.data;
    }
  }

  /**
   * 「我的」页那三个数字。各角色能拿到的接口不一样，就地算，
   * 不为了这一块再给后端加汇总接口。
   */
  async loadProfileStats() {
    if (this.role === 'VISITOR') {
      const res = await NetworkService.getMyAppointments();
      if (res.ok && res.data) {
        const list: Appointment[] = res.data;
        this.statA = list.length;
        this.statB = list.filter((a: Appointment) => a.status === 'APPROVED' || a.status === 'INSIDE').length;
        this.statC = list.filter((a: Appointment) => a.status === 'FINISHED').length;
      }
    } else if (this.role === 'HOST') {
      const res = await NetworkService.getHostAll();
      if (res.ok && res.data) {
        const list: Appointment[] = res.data;
        this.statA = list.filter((a: Appointment) => a.status === 'PENDING_HOST').length;
        this.statB = list.filter((a: Appointment) =>
          a.status === 'PENDING_ADMIN' || a.status === 'APPROVED' || a.status === 'INSIDE').length;
        this.statC = list.filter((a: Appointment) => a.status === 'FINISHED').length;
      }
    } else if (this.role === 'GUARD') {
      const res = await NetworkService.getGateOverview();
      if (res.ok && res.data) {
        this.statA = res.data.todayEnter;
        this.statB = res.data.todayExit;
        this.statC = res.data.insideCount;
      }
    } else {
      const res = await NetworkService.getAdminStats();
      if (res.ok && res.data) {
        this.statA = res.data.overview.totalAppointments;
        this.statB = res.data.overview.pendingAdmin;
        this.statC = res.data.overview.openTickets;
      }
    }
  }

  private statLabels(): string[] {
    if (this.role === 'HOST') {
      return ['待我确认', '已通过', '已完成'];
    }
    if (this.role === 'GUARD') {
      return ['今日进校', '今日离校', '校内访客'];
    }
    if (this.role === 'ADMIN') {
      return ['全部预约', '待终审', '待处理工单'];
    }
    return ['累计预约', '可通行', '已完成'];
  }

  private roleHint(): string {
    if (this.role === 'HOST') {
      return '访客提交预约后需要你先确认，确认后由管理员终审。';
    }
    if (this.role === 'GUARD') {
      return '核销访客通行码，登记进出校，上报现场异常。';
    }
    if (this.role === 'ADMIN') {
      return '负责预约终审、名册与区域维护、异常工单处理。';
    }
    return '你可以发起来访预约，预约通过后凭动态通行码进校。';
  }

  private unreadCount(): number {
    return this.notices.filter((n: AppNotification) => !n.read).length;
  }

  /** 点开即已读。后端没有未读数接口，标完直接重拉列表 */
  async markRead(n: AppNotification) {
    if (n.read) {
      return;
    }
    const res = await NetworkService.markNoticeRead(n.id);
    if (res.ok) {
      await this.loadNotices();
    }
  }

  async markAllRead() {
    const unread = this.notices.filter((n: AppNotification) => !n.read);
    for (const n of unread) {
      await NetworkService.markNoticeRead(n.id);
    }
    await this.loadNotices();
  }

  async submitChangePwd() {
    if (!this.oldPwd || !this.newPwd) {
      this.getUIContext().showAlertDialog({ message: '原密码和新密码都不能为空' });
      return;
    }
    if (this.newPwd.length < 6) {
      this.getUIContext().showAlertDialog({ message: '新密码至少 6 位' });
      return;
    }
    const res = await NetworkService.changePassword(this.oldPwd, this.newPwd);
    if (res.ok) {
      // 后端改密后会把当前 token 吊销，本地也得清掉再回登录页
      this.oldPwd = '';
      this.newPwd = '';
      this.changingPwd = false;
      AppStorage.delete('token');
      AppStorage.delete('userRole');
      router.replaceUrl({ url: 'pages/LoginPage' });
    } else {
      this.getUIContext().showAlertDialog({ message: res.message });
    }
  }

  async doLogout() {
    await NetworkService.logout();
    AppStorage.delete('token');
    AppStorage.delete('userRole');
    router.replaceUrl({ url: 'pages/LoginPage' });
  }

  private roleText(): string {
    if (this.role === 'ADMIN') return '管理员';
    if (this.role === 'GUARD') return '门卫';
    if (this.role === 'HOST') return '受访人';
    return '访客';
  }

  private homeTitle(): string {
    if (this.role === 'ADMIN') return '管理后台';
    if (this.role === 'GUARD') return '门岗核销';
    if (this.role === 'HOST') return '来访确认';
    return '访客预约';
  }

  /** 只有管理员没有「记录」页签，页签索引得跟着角色算，不能写死 */
  private hasRecordTab(): boolean {
    return this.role !== 'ADMIN';
  }

  private recordTitle(): string {
    if (this.role === 'HOST') return '访客记录';
    if (this.role === 'GUARD') return '进出记录';
    return '我的预约';
  }

  private tabTitle(): string {
    if (this.currentIndex === 0) return this.homeTitle();
    if (this.hasRecordTab() && this.currentIndex === 1) return this.recordTitle();
    return this.currentIndex === (this.hasRecordTab() ? 2 : 1) ? '消息通知' : '我的';
  }

  /** 「消息」页签的下标，同样跟着角色算 */
  private noticeIndex(): number {
    return this.hasRecordTab() ? 2 : 1;
  }

  private profileIndex(): number {
    return this.noticeIndex() + 1;
  }

  /** 后端给的是 2026-10-24T14:30:00，界面上只留到分钟 */
  private shortTime(t: string): string {
    if (!t) return '';
    return t.replace('T', ' ').substring(0, 16);
  }

  build() {
    Column() {
      // 顶栏
      Column({ space: 2 }) {
        Text(this.tabTitle()).fontSize(22).fontWeight(FontWeight.Bold).fontColor('#18181A')
        Text(this.realName + ' · ' + this.roleText()).fontSize(12).fontColor('#8E8E93')
      }
      .width('92%').alignItems(HorizontalAlign.Start).margin({ top: 44, bottom: 10 })

      Tabs({ barPosition: BarPosition.End, index: this.currentIndex }) {
        TabContent() {
          this.HomeTab()
        }.tabBar('首页')

        // 记录页签按角色换内容；管理员没这类东西，就不给这个页签
        if (this.role === 'VISITOR') {
          TabContent() {
            VisitorAppointments({ tick: this.refreshTick })
          }.tabBar('我的预约')
        } else if (this.role === 'HOST') {
          TabContent() {
            HostAppointments({ tick: this.refreshTick })
          }.tabBar('访客记录')
        } else if (this.role === 'GUARD') {
          TabContent() {
            GateRecords({ tick: this.refreshTick })
          }.tabBar('进出记录')
        }

        TabContent() {
          this.NoticeTab()
        }.tabBar(this.NoticeTabBar())

        TabContent() {
          this.ProfileTab()
        }.tabBar('我的')
      }
      .barHeight(56)
      .barMode(BarMode.Fixed)
      .scrollable(false)
      .layoutWeight(1)
      .onChange((index: number) => {
        this.currentIndex = index;
        this.refreshTick++;
        // 消息只在进页面时拉过一次，不在这儿补一下的话，
        // 别人刚发来的通知要重启 App 才看得到
        if (index === this.noticeIndex()) {
          this.loadNotices();
        }
        // 预约 / 核销随时会变，进「我的」时重新算一次概览
        if (index === this.profileIndex()) {
          this.loadProfileStats();
        }
      })
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }

  @Builder
  HomeTab() {
    if (this.role === 'ADMIN') {
      AdminPage({ tick: this.refreshTick })
    } else if (this.role === 'GUARD') {
      GatePage({ tick: this.refreshTick })
    } else if (this.role === 'HOST') {
      HostPage({ tick: this.refreshTick })
    } else {
      VisitorPage({ tick: this.refreshTick })
    }
  }

  @Builder
  NoticeTabBar() {
    Column() {
      Badge({
        value: this.unreadCount() > 0 ? this.unreadCount().toString() : '',
        position: BadgePosition.RightTop,
        style: { badgeSize: 14, fontSize: 9, badgeColor: '#FF3B30' }
      }) {
        Text('消息').fontSize(14).fontColor('#5E5E66')
      }
    }
    .width('100%').height('100%').justifyContent(FlexAlign.Center)
  }

  @Builder
  NoticeTab() {
    Column() {
      if (this.notices.length === 0) {
        Column({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D1D1D6'])
          Text('暂无消息').fontColor('#8E8E93')
          Text('预约进展、审批结果、异常处理都会推到这里').fontSize(12).fontColor('#C7C7CC')
        }
        .width('100%').padding(40)
      } else {
        Scroll() {
          Column({ space: 12 }) {
            Row() {
              Text('共 ' + this.notices.length + ' 条，' + this.unreadCount() + ' 条未读')
                .fontSize(12).fontColor('#8E8E93').layoutWeight(1)
              if (this.unreadCount() > 0) {
                Text('全部已读').fontSize(12).fontColor('#007DFF')
                  .onClick(() => this.markAllRead())
              }
            }
            .width('100%')

            ForEach(this.notices, (n: AppNotification) => {
              Column({ space: 6 }) {
                Row({ space: 6 }) {
                  if (!n.read) {
                    Circle({ width: 7, height: 7 }).fill('#FF3B30')
                  }
                  Text(n.title).fontSize(15).fontWeight(FontWeight.Bold).fontColor('#18181A')
                    .layoutWeight(1)
                  Text(this.shortTime(n.createdAt)).fontSize(12).fontColor('#8E8E93')
                }
                .width('100%')

                Text(n.content).fontSize(13).fontColor(n.read ? '#8E8E93' : '#5E5E66').width('100%')
              }
              .width('100%').padding(16)
              .backgroundColor(n.read ? Color.White : '#F0F6FF')
              .borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
              .onClick(() => this.markRead(n))
            }, (n: AppNotification) => n.id.toString() + (n.read ? 'r' : 'u'))
          }
          .width('92%').padding({ bottom: 30 })
        }
        .width('100%').layoutWeight(1).align(Alignment.Top)
      }
    }
    .width('100%').height('100%')
  }

  @Builder
  ProfileTab() {
    Scroll() {
      Column({ space: 16 }) {
        Column({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.person')).fontSize(46).fontColor(['#007DFF'])
          Text(this.realName || this.account).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#18181A')
          Text(this.roleText())
            .fontSize(12).padding({ left: 12, right: 12, top: 4, bottom: 4 })
            .borderRadius(12).backgroundColor('#EAF3FF').fontColor('#007DFF')
        }
        .width('100%').padding(24).backgroundColor(Color.White).borderRadius(20)

        // ---------- 我的数据 ----------
        Column({ space: 10 }) {
          Text('我的数据').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
          Row() {
            MetricCell({ label: this.statLabels()[0], value: this.statA.toString(), color: '#007DFF', pad: 6 })
            MetricCell({ label: this.statLabels()[1], value: this.statB.toString(), color: '#00B578', pad: 6 })
            MetricCell({ label: this.statLabels()[2], value: this.statC.toString(), color: '#8E8E93', pad: 6 })
          }
          .width('100%')
        }
        .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
        .alignItems(HorizontalAlign.Start)

        Column() {
          this.InfoRow('登录账号', this.account)
          Divider().color('#F1F3F5')
          this.InfoRow('角色', this.roleText())
          if (this.building) {
            Divider().color('#F1F3F5')
            this.InfoRow('楼栋 / 房间', this.building + ' ' + this.room)
          }
        }
        .width('100%').padding({ left: 16, right: 16 }).backgroundColor(Color.White).borderRadius(20)

        // ---------- 修改密码 ----------
        if (this.changingPwd) {
          Column({ space: 12 }) {
            Text('修改登录密码').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            TextInput({ placeholder: '原密码', text: this.oldPwd })
              .type(InputType.Password)
              .onChange((v: string) => this.oldPwd = v)
              .backgroundColor('#F7F7F7')
            TextInput({ placeholder: '新密码（至少 6 位）', text: this.newPwd })
              .type(InputType.Password)
              .onChange((v: string) => this.newPwd = v)
              .backgroundColor('#F7F7F7')
            Row({ space: 12 }) {
              Button('确认修改').fontSize(14).height(40).layoutWeight(1)
                .onClick(() => this.submitChangePwd())
              Button('取消').fontSize(14).height(40).layoutWeight(1)
                .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                .onClick(() => { this.changingPwd = false; this.oldPwd = ''; this.newPwd = ''; })
            }
            .width('100%')
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
          .alignItems(HorizontalAlign.Start)
        } else {
          Button('修改登录密码')
            .width('100%').height(48).fontSize(15)
            .backgroundColor(Color.White).fontColor('#007DFF').borderRadius(24)
            .onClick(() => this.changingPwd = true)
        }

        Button('退出登录')
          .width('100%').height(50).backgroundColor(Color.White).fontColor('#FF3B30')
          .borderRadius(24)
          .onClick(() => this.doLogout())

        // ---------- 使用说明（放最底部，别把操作按钮挤出首屏） ----------
        Column({ space: 10 }) {
          Text('使用说明').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
          Text(this.roleHint()).fontSize(13).fontColor('#5E5E66').width('100%')
          Divider().color('#F1F3F5')
          Text('· 预约需受访人确认、管理员审批，通过后方可进校').fontSize(12).fontColor('#8E8E93').width('100%')
          Text('· 动态通行码每 60 秒刷新，请勿截图转发他人').fontSize(12).fontColor('#8E8E93').width('100%')
          Text('· 离校时请到门岗核销，超时未离校会产生异常提醒').fontSize(12).fontColor('#8E8E93').width('100%')
          Divider().color('#F1F3F5')
          this.InfoRow('系统版本', 'v1.0.0')
        }
        .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
        .alignItems(HorizontalAlign.Start)
      }
      .width('92%').padding({ bottom: 30 })
    }
    .width('100%').height('100%').align(Alignment.Top)
  }

  @Builder
  InfoRow(label: string, value: string) {
    Row() {
      Text(label).fontSize(14).fontColor('#8E8E93')
      Text(value).fontSize(14).fontColor('#18181A')
    }
    .width('100%').padding({ top: 14, bottom: 14 })
    .justifyContent(FlexAlign.SpaceBetween)
  }
}
